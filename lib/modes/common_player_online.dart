import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/nickname.dart';
import '../core/wallet.dart';
import '../l10n/lang.dart';
import '../online/backend.dart';
import '../online/invite_links.dart';
import '../online/match_link.dart';
import '../online/moderation.dart';
import '../widgets/name_sheet.dart' show playerDisplayName;
import 'common_player.dart';

/// Ortak Oyuncu çevrimiçi: iki telefon [MatchLink] yayın kanalıyla konuşur,
/// veritabanına yazılmaz. Maçı host yönetir; misafir hamlesini yollar.
const _codeChars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

String newDuelCode([Random? rng]) {
  final r = rng ?? Random.secure();
  final s = List.generate(4, (_) => _codeChars[r.nextInt(_codeChars.length)]).join();
  return s + _mark(s);
}

/// Son harf ilk dördünden hesaplanır: normal oda kutusuna yazılan ya da davet
/// bağlantısıyla gelen kodun Ortak Oyuncu odası olduğu böyle anlaşılır.
String _mark(String s) {
  var n = 7;
  for (final c in s.split('')) {
    n = (n * 31 + _codeChars.indexOf(c)) % 9973;
  }
  return _codeChars[n % _codeChars.length];
}

bool isDuelCode(String code) => RegExp(r'^[A-HJ-NP-Z2-9]{5}$').hasMatch(code) && _mark(code.substring(0, 4)) == code[4];

String duelInviteText(String code) =>
    '${Lf('Emu Açık Artırma\'da Ortak Oyuncu kapışmasına gel! Bağlantıya dokun ya da Oyun modu: Ortak Oyuncu › Online › Kodla gir. Kod: {0}', {'0': code})}\n${InviteLinks.webLinkFor(code)}';

MatchLink duelLink(String code, {required bool host}) => MatchLink(matchId: 'ortak1-$code', host: host);

/// Kartvizit: rakibin ekranında görünen ad ve karakter.
Map<String, dynamic> myDuelCard() => {
  'nm': playerDisplayName(),
  'ch': Wallet.instance.selected,
  'id': Backend.instance.available ? Backend.instance.userId ?? '' : '',
};

class DuelRival {
  DuelRival(this.user, this.rawName, this.character);

  /// Ağdan gelen kartvizit; uygunsuz ad gösterilmez.
  factory DuelRival.from(Map<String, dynamic> m) {
    final user = m['id'] is String ? m['id'] as String : '';
    final raw = m['nm'] is String ? (m['nm'] as String).trim() : '';
    final c = m['ch'] is String ? characterById(m['ch'] as String) : null;
    return DuelRival(user, nicknameProblem(raw) == null ? raw : L('Rakip'), c ?? characterForUser(user));
  }
  final String user, rawName;
  final EmuCharacter character;
  String get name => Blocklist.display(user.isEmpty ? null : user, rawName);
}

/// Rastgele rakip arama. Aynı sporu arayan iki telefondan kimliği küçük olan
/// oda kodu önerir, öteki kabul eder; sonra ikisi o kodla bağlanır.
class DuelSeeker {
  DuelSeeker({required this.id, required this.user, required this.send, required this.onMatch, this.blocked, Random? rng})
    : code = newDuelCode(rng);

  final String id, user, code;
  final void Function(String event, Map<String, dynamic> payload) send;
  final void Function(String code, bool host) onMatch;
  final bool Function(String user)? blocked;

  bool done = false;
  String? _offered;
  int _lock = 0;

  /// Saniyede bir çağrılır.
  void tick() {
    if (done) return;
    if (_lock > 0 && --_lock == 0) _offered = null;
    send('seek', {'id': id, 'u': user});
  }

  void receive(String event, Map<String, dynamic> p) {
    if (done) return;
    final from = p['id'];
    if (from is! String || from == id) return;
    switch (event) {
      case 'seek':
        if (_offered != null || id.compareTo(from) > 0 || (blocked?.call('${p['u']}') ?? false)) return;
        _offered = from;
        _lock = 3;
        send('offer', {'id': id, 'u': user, 'to': from, 'c': code});
      case 'offer':
        if (p['to'] != id || _offered != null || p['c'] is! String || (blocked?.call('${p['u']}') ?? false)) return;
        done = true;
        for (var i = 0; i < 3; i++) {
          send('accept', {'id': id, 'to': from, 'c': p['c']});
        }
        onMatch(p['c'] as String, false);
      case 'accept':
        if (p['to'] != id || p['c'] != code) return;
        done = true;
        onMatch(code, true);
    }
  }
}

/// [DuelSeeker]'ı gerçek yayın kanalına bağlar.
class DuelLobby {
  DuelLobby(this.sport, this.onMatch);
  final String sport;
  final void Function(String code, bool host) onMatch;
  RealtimeChannel? _ch;
  Timer? _timer;
  bool _closed = false;

  Future<void> open() async {
    final user = await Backend.instance.ensureSession();
    if (_closed) return;
    final ch = Backend.instance.client.channel('ortak1-lobi:$sport', opts: const RealtimeChannelConfig(self: false));
    _ch = ch;
    final s = DuelSeeker(
      id: newDuelCode() + newDuelCode(),
      user: user,
      blocked: Blocklist.isBlocked,
      onMatch: onMatch,
      send: (e, p) => unawaited(ch.sendBroadcastMessage(event: e, payload: p).catchError((_) => ChannelResponse.error)),
    );
    for (final e in const ['seek', 'offer', 'accept']) {
      ch.onBroadcast(event: e, callback: (p) => s.receive(e, p));
    }
    ch.subscribe((status, _) {
      if (status == RealtimeSubscribeStatus.subscribed) {
        _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => s.tick());
      }
    });
  }

  Future<void> close() async {
    _closed = true;
    _timer?.cancel();
    final ch = _ch;
    _ch = null;
    if (ch == null) return;
    // Son kabul mesajı kanaldan çıksın.
    await Future<void>.delayed(const Duration(milliseconds: 400));
    try {
      await Backend.instance.client.removeChannel(ch);
    } catch (e) {
      debugPrint('duel_lobby: $e');
    }
  }
}

/// Maç sırasında iki telefonu eşler. Ekran saniyede 20 kez [tick] çağırır.
class CommonDuel {
  CommonDuel({required this.link, required this.sport, required this.typed, required this.target, required this.rival, required this.card, Random? rng})
    : _rng = rng ?? Random() {
    _reset();
    link.onState = link.host ? null : _onState;
    link.onRematch = () {
      _reset();
      onRestart?.call();
    };
  }

  final MatchLink link;
  final CommonSport sport;
  final bool typed;
  final int target;
  DuelRival rival;
  final Map<String, dynamic> card;
  final Random _rng;

  late CommonMatch m;
  void Function()? onRestart;

  /// Rakip maçtan çıktı.
  bool peerLeft = false;

  void _reset() {
    m = CommonMatch(sport: sport, typed: typed, target: target, timed: true, rng: _rng);
    _seq = _lastSeq = _acked = 0;
    _pending = null;
    _press.clear();
    _sentStep = -1;
    synced = link.host;
  }

  /// Misafir hostun ilk durumunu aldı mı?
  late bool synced;

  Map<String, dynamic> get _cfg => {'sp': sport.id, 'ty': typed, 'tg': target};

  // ---- host ----
  int _lastSeq = 0, _sentStep = -1, _beat = 0;
  final Map<int, double> _press = {};
  double _grace = 0, _open = 0;

  /// Basış anında karar verilmez: misafirin mesajı yoldaysa ona da şans
  /// tanınır, sonra kendi ekranında daha çabuk basan kazanır.
  void _buzz(int side, double t) {
    if (m.phase != CommonPhase.buzz) return;
    if (_press.isEmpty) _grace = ((link.rtt ?? 200) / 1000 + 0.15).clamp(0.2, 0.7);
    _press.putIfAbsent(side, () => max(0.05, t));
  }

  void _readInput() {
    final i = link.input;
    if (i['bye'] == true) peerLeft = true;
    final q = (i['q'] as num?)?.toInt() ?? 0;
    if (q <= _lastSeq) return;
    _lastSeq = q;
    if ((i['st'] as num?)?.toInt() != m.step) return; // geç kalmış hamle
    final v = i['v'];
    switch (i['a']) {
      case 'pick' when m.picker == 1 && v is num:
        final t = v.toInt();
        if (m.all.any((x) => x.index == t)) m.pick(sport.teams[t]);
      case 'deal' when m.picker == 1 && (m.phase == CommonPhase.pickFirst || m.phase == CommonPhase.pickSecond):
        m.redeal();
        _sentStep = -1;
      case 'buzz' when v is num:
        _buzz(1, v.toDouble());
      case 'choose' when m.turn == 1 && !typed && v is num && v >= 0 && v < m.options.length:
        m.choose(m.options[v.toInt()]);
      case 'type' when m.turn == 1 && typed && v is String:
        m.type(v.length > 60 ? v.substring(0, 60) : v);
    }
  }

  void _sendState() => link.sendState({...card, ..._cfg, ...m.toState(), 'k': _lastSeq});

  // ---- misafir ----
  int _seq = 0, _acked = 0;
  Map<String, dynamic>? _pending;

  void _act(String a, [Object? v]) {
    _pending = {'q': ++_seq, 'a': a, 'v': v, 'st': m.step};
    _sendInput();
  }

  void _sendInput() => link.sendInput({...card, ...?_pending});

  void _onState(Map<String, dynamic> s) {
    if (s['bye'] == true) {
      peerLeft = true;
      return;
    }
    if (s['ph'] == null) return; // host hâlâ bekleme ekranında
    final before = m.step;
    try {
      m.applyFlipped(s);
    } catch (e) {
      debugPrint('common_duel: $e');
      return;
    }
    if (m.phase == CommonPhase.buzz && (before != m.step || !synced)) _open = 0;
    synced = true;
    _acked = (s['k'] as num?)?.toInt() ?? 0;
    if (_pending != null && _acked >= _seq) _pending = null;
  }

  // ---- ortak ----
  void tick(double dt) {
    if (!link.started || peerLeft) return;
    _beat++;
    if (link.host) {
      _readInput();
      if (link.peerLost) return; // rakip kopukken süre işlemez
      final was = m.phase;
      _open += dt;
      if (_press.isNotEmpty) {
        _grace -= dt;
        if (_press.length == 2 || _grace <= 0) {
          final a = _press[0], b = _press[1];
          m.buzz(b == null || (a != null && a <= b) ? 0 : 1);
          _press.clear();
        }
      } else {
        m.tick(dt);
      }
      if (m.phase == CommonPhase.buzz && was != CommonPhase.buzz) _open = 0;
      if (_sentStep != m.step || _beat % 4 == 0) {
        _sentStep = m.step;
        _sendState();
      }
    } else {
      _open += dt;
      if (!link.peerLost) m.left = max(0, m.left - dt); // iki mesaj arası akıcı süre
      if (_beat % (_pending != null ? 2 : 20) == 0) _sendInput();
    }
  }

  void pick(CommonTeam t) => link.host ? m.pick(t) : _act('pick', t.index);
  void redeal() {
    if (!link.host) return _act('deal');
    m.redeal();
    _sentStep = -1;
  }

  void buzz() {
    if (m.phase != CommonPhase.buzz) return;
    link.host ? _buzz(0, _open) : _act('buzz', _open);
  }

  void choose(CommonPlayer p) => link.host ? m.choose(p) : _act('choose', m.options.indexOf(p));
  void type(String s) => link.host ? m.type(s) : _act('type', s);

  void close() {
    link.host ? link.sendState({'bye': true}) : link.sendInput({'bye': true});
    unawaited(link.close());
  }
}
