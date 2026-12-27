import 'package:flutter/foundation.dart';
import 'dart:async';
import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'backend.dart';

/// Çevrimiçi futbol maçında iki telefon arasındaki canlı bağlantı.
///
/// Maçı tek telefon yönetir ([host], küçük koltuk numarası): fiziği o çalıştırır
/// ve saniyede ~20 kez sahanın durumunu gönderir. Misafir yalnızca kendi
/// joystick/tuş girdisini yollar ve gelen durumu çizer. Böylece skor iki
/// telefonda da aynıdır. Supabase Realtime "broadcast" kanalı kullanılır
/// (veritabanına yazılmaz).
class MatchLink {
  MatchLink({required this.matchId, required this.host, this.realtime, this.lane = '', this.base = 0});

  /// Turnuvada aynı odanın maçları: her maçın kendi kanalı ([lane]) ve
  /// sunucudaki sonuç sırası ([base]) vardır.
  final String lane;
  final int base;

  /// Testlerde sahte sunucu; yoksa uygulamanın kendi bağlantısı.
  final RealtimeClient? realtime;
  RealtimeClient get _rt => realtime ?? Backend.instance.client.realtime;

  final String matchId;
  final bool host;

  /// Bu basışa özgü kimlik: eski maçın gecikmiş mesajları yeni maça karışmaz.
  final String _nonce = Random().nextInt(1 << 31).toRadixString(36);
  String? _peerNonce;

  RealtimeChannel? _ch;
  Timer? _hello, _ping, _reopen;
  bool _closed = false;

  /// İki taraf da hazır, maç başladı.
  bool started = false;

  /// Karşı taraftan en son mesajın zamanı (kopukluğu anlamak için).
  DateTime lastPeer = DateTime.now();

  /// Gidiş-dönüş gecikmesi (ms); henüz ölçülmediyse null.
  int? rtt;

  /// Kanal bağlı mı (kendi internetimiz).
  bool connected = false;

  /// Kaçıncı maç (rövanşlarda artar). Eski maçın durumu yeni maça karışmaz.
  int round = 0;

  /// Rövanş isteği: ben / rakip.
  bool myRematch = false, peerRematch = false;

  /// Misafir: hostun gönderdiği son saha durumu.
  void Function(Map<String, dynamic> state)? onState;

  /// Rövanş başladı (iki taraf da istedi): ekran maçı sıfırlasın.
  void Function()? onRematch;

  /// Rakip emoji gönderdi.
  void Function(String emoji)? onEmoji;

  /// Rakip maçı duraklattı (true) ya da devam ettirdi (false).
  void Function(bool paused)? onPause;

  /// Durum değişti (başladı / koptu / rövanş isteği): ekran yeniden çizilsin.
  void Function()? onChange;

  /// Host: misafirin son girdisi.
  Map<String, dynamic> input = const {};

  Duration get silence => DateTime.now().difference(lastPeer);

  /// Kısa kopukluk: yeniden bağlanmayı bekliyoruz.
  bool get peerLost => started && !_peerBye && silence > const Duration(seconds: 4);

  /// Uzun kopukluk: maç bu telefonda bırakılır.
  bool get peerGone => started && (_peerBye || silence > const Duration(seconds: 30));

  /// Rakibin dönmesi için kalan saniye.
  int get lostLeft => max(0, 30 - silence.inSeconds);

  /// Rakip maçtan kendi isteğiyle çıktı.
  bool _peerBye = false;

  /// Bağlantının açıldığı an (rakip beklemesinin süresi için).
  DateTime _openedAt = DateTime.now();

  /// Rakip bu kadar sürede gelmezse maç hükmen biter.
  static const waitLimit = Duration(seconds: 30);

  /// Rakip hâlâ gelmedi ve bekleme süresi doldu.
  bool get waitedTooLong => !started && DateTime.now().difference(_openedAt) > waitLimit;

  /// Beklemenin kalan saniyesi (ekranda göstermek için).
  int get waitLeft => max(0, waitLimit.inSeconds - DateTime.now().difference(_openedAt).inSeconds);

  /// Maçın kesin sonucunu sunucuya bildirir ve sunucudakini döndürür (benim
  /// puanım önce). İlk bildirilen kalıcıdır; iki telefon da aynısını görür.
  /// İnternet yoksa null.
  Future<(int, int, String)?> settle(int mine, int theirs, String reason) async {
    try {
      final r = await Backend.instance.rpc('settle_game', {
        'p_match': matchId,
        'p_round': base + round,
        'p_host': host ? mine : theirs,
        'p_guest': host ? theirs : mine,
        'p_reason': reason,
      });
      final h = (r['host'] as num?)?.toInt(), g = (r['guest'] as num?)?.toInt();
      if (h == null || g == null) return null;
      return (host ? h : g, host ? g : h, r['reason'] as String? ?? reason);
    } catch (e) {
      debugPrint('match_link settle: $e');
      return null;
    }
  }

  Future<void> open() async {
    _openedAt = DateTime.now();
    if (realtime == null) await Backend.instance.ensureSession();
    _subscribe();
    // Karşı taraf sonradan girerse de görsün diye "buradayım" tekrarlanır.
    _hello = Timer.periodic(const Duration(milliseconds: 700), (_) {
      if (!started) _sayHello();
    });
    _ping = Timer.periodic(const Duration(seconds: 2), (_) {
      if (started) _send('ping', {'t': DateTime.now().millisecondsSinceEpoch});
    });
  }

  void _subscribe() {
    if (_closed) return;
    final ch = _rt.channel('fb:$matchId$lane', const RealtimeChannelConfig(self: false));
    _ch = ch;
    bool mine(Map<String, dynamic> p) {
      if (p['n'] != _peerNonce) return false;
      lastPeer = DateTime.now();
      return true;
    }

    ch
        .onBroadcast(event: 'hello', callback: _onHello)
        .onBroadcast(event: 'start', callback: _onStart)
        .onBroadcast(
          event: 'state',
          callback: (p) {
            if (host || !mine(p) || (p['r'] as num?)?.toInt() != round) return;
            onState?.call(p);
          },
        )
        .onBroadcast(
          event: 'input',
          callback: (p) {
            if (!host || !mine(p) || (p['r'] as num?)?.toInt() != round) return;
            input = p;
          },
        )
        .onBroadcast(
          event: 'ping',
          callback: (p) {
            if (mine(p)) _send('pong', {'t': p['t']});
          },
        )
        .onBroadcast(
          event: 'pong',
          callback: (p) {
            if (!mine(p)) return;
            final t = (p['t'] as num?)?.toInt();
            if (t != null) rtt = DateTime.now().millisecondsSinceEpoch - t;
            onChange?.call();
          },
        )
        .onBroadcast(
          event: 'emoji',
          callback: (p) {
            if (mine(p) && p['e'] is String) onEmoji?.call(p['e'] as String);
          },
        )
        .onBroadcast(
          event: 'pause',
          callback: (p) {
            if (mine(p) && (p['r'] as num?)?.toInt() == round) onPause?.call(p['p'] == true);
          },
        )
        .onBroadcast(
          event: 'bye',
          callback: (p) {
            if (!mine(p)) return;
            _peerBye = true;
            onChange?.call();
          },
        )
        .onBroadcast(event: 'rematch', callback: _onRematch)
        .onBroadcast(
          event: 'restart',
          callback: (p) {
            if (host || !mine(p)) return;
            final r = (p['r'] as num?)?.toInt() ?? round;
            if (r <= round) return;
            _beginRound(r);
          },
        )
        .subscribe((status, _) {
          // Yenisi açılırken kapatılan eski kanalın haberi yeni kanalı kapatmasın.
          if (!identical(_ch, ch)) return;
          final ok = status == RealtimeSubscribeStatus.subscribed;
          if (ok != connected) {
            connected = ok;
            onChange?.call();
          }
          if (ok) {
            _sayHello();
          } else if (status != RealtimeSubscribeStatus.subscribed && !_closed) {
            _scheduleReopen();
          }
        });
  }

  /// Kanal koparsa birkaç saniyede bir yeniden abone olunur. Kimlikler
  /// korunduğu için maç kaldığı yerden sürer.
  void _scheduleReopen() {
    if (_reopen?.isActive ?? false) return;
    _reopen = Timer(const Duration(seconds: 2), () async {
      final old = _ch;
      _ch = null;
      if (old != null) {
        try {
          await _rt.removeChannel(old);
        } catch (e) {
          debugPrint('match_link: $e');
        }
      }
      _subscribe();
    });
  }

  void _sayHello() => _send('hello', {'host': host});

  void _onHello(Map<String, dynamic> p) {
    if (p['host'] == host) return; // aynı rolde iki telefon: yok say
    if (!host) return;
    if (!started) {
      _peerNonce = p['n'] as String?;
      started = true;
      lastPeer = DateTime.now();
      onChange?.call();
    }
    // "start" kaybolduysa misafir selam vermeye devam eder: yeniden gönder.
    if (p['n'] == _peerNonce) _send('start', {'to': _peerNonce, 'r': round});
  }

  void _onStart(Map<String, dynamic> p) {
    if (host || started || p['to'] != _nonce) return;
    _peerNonce = p['n'] as String?;
    round = (p['r'] as num?)?.toInt() ?? 0;
    started = true;
    lastPeer = DateTime.now();
    onChange?.call();
  }

  // ---- rövanş ----

  /// Rövanş iste. İki taraf da isteyince host yeni maçı başlatır.
  void requestRematch() {
    myRematch = true;
    _send('rematch', {'r': round});
    _maybeRestart();
    onChange?.call();
  }

  void _onRematch(Map<String, dynamic> p) {
    if (p['n'] != _peerNonce || (p['r'] as num?)?.toInt() != round) return;
    lastPeer = DateTime.now();
    peerRematch = true;
    _maybeRestart();
    onChange?.call();
  }

  void _maybeRestart() {
    if (!host || !myRematch || !peerRematch) return;
    final r = round + 1;
    _beginRound(r);
    // Misafir kaçırmasın diye birkaç kez gönderilir (yinelenenler yok sayılır).
    for (var i = 0; i < 3; i++) {
      Timer(Duration(milliseconds: 300 * i), () => _send('restart', {'r': r}));
    }
  }

  void _beginRound(int r) {
    round = r;
    myRematch = peerRematch = false;
    input = const {};
    onRematch?.call();
    onChange?.call();
  }

  void sendEmoji(String e) => _send('emoji', {'e': e});
  /// Maçtan çıkıyorum: rakip boşuna beklemez.
  void sendBye() => _send('bye', const {});
  void sendPause(bool paused) => _send('pause', {'p': paused, 'r': round});

  /// 'n' (gönderen) ve 'r' (tur) bağlantının kendi alanlarıdır; oyunlar
  /// kullanırsa değerleri ezilir.
  static bool _free(Map<String, dynamic> m) => !m.containsKey('n') && !m.containsKey('r');
  void sendState(Map<String, dynamic> s) {
    assert(_free(s), "'n' ve 'r' ayrılmış alanlar");
    _send('state', {...s, 'r': round});
  }

  void sendInput(Map<String, dynamic> i) {
    assert(_free(i), "'n' ve 'r' ayrılmış alanlar");
    _send('input', {...i, 'r': round});
  }


  void _send(String event, Map<String, dynamic> payload) {
    final ch = _ch;
    if (ch == null || _closed) return;
    unawaited(ch.sendBroadcastMessage(event: event, payload: {...payload, 'n': _nonce}).catchError((_) => ChannelResponse.error));
  }

  Future<void> close() async {
    _closed = true;
    _hello?.cancel();
    _ping?.cancel();
    _reopen?.cancel();
    final ch = _ch;
    _ch = null;
    if (ch != null) await _rt.removeChannel(ch);
  }
}
