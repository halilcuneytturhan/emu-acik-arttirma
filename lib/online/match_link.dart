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
  MatchLink({required this.matchId, required this.host});

  final String matchId;
  final bool host;

  /// Bu basışa özgü kimlik: eski maçın gecikmiş mesajları yeni maça karışmaz.
  final String _nonce = Random().nextInt(1 << 31).toRadixString(36);
  String? _peerNonce;

  RealtimeChannel? _ch;
  Timer? _hello;
  bool _closed = false;

  /// İki taraf da hazır, maç başladı.
  bool started = false;

  /// Karşı taraftan en son mesajın zamanı (kopukluğu anlamak için).
  DateTime lastPeer = DateTime.now();

  /// Misafir: hostun gönderdiği son saha durumu.
  void Function(Map<String, dynamic> state)? onState;

  /// Durum değişti (başladı / koptu): ekran yeniden çizilsin.
  void Function()? onChange;

  /// Host: misafirin son girdisi.
  Map<String, dynamic> input = const {};

  bool get peerLost => started && DateTime.now().difference(lastPeer) > const Duration(seconds: 5);

  Future<void> open() async {
    await Backend.instance.ensureSession();
    final ch = Backend.instance.client.channel(
      'fb:$matchId',
      opts: const RealtimeChannelConfig(self: false),
    );
    _ch = ch;
    ch
        .onBroadcast(event: 'hello', callback: _onHello)
        .onBroadcast(event: 'start', callback: _onStart)
        .onBroadcast(
          event: 'state',
          callback: (p) {
            if (host || p['n'] != _peerNonce) return;
            lastPeer = DateTime.now();
            onState?.call(p);
          },
        )
        .onBroadcast(
          event: 'input',
          callback: (p) {
            if (!host || p['n'] != _peerNonce) return;
            lastPeer = DateTime.now();
            input = p;
          },
        )
        .subscribe((status, _) {
          if (status == RealtimeSubscribeStatus.subscribed) _sayHello();
        });
    // Karşı taraf sonradan girerse de görsün diye "buradayım" tekrarlanır.
    _hello = Timer.periodic(const Duration(milliseconds: 700), (_) {
      if (!started) _sayHello();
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
    if (p['n'] == _peerNonce) _send('start', {'to': _peerNonce});
  }

  void _onStart(Map<String, dynamic> p) {
    if (host || started || p['to'] != _nonce) return;
    _peerNonce = p['n'] as String?;
    started = true;
    lastPeer = DateTime.now();
    onChange?.call();
  }

  void sendState(Map<String, dynamic> s) => _send('state', s);
  void sendInput(Map<String, dynamic> i) => _send('input', i);

  void _send(String event, Map<String, dynamic> payload) {
    final ch = _ch;
    if (ch == null || _closed) return;
    unawaited(ch.sendBroadcastMessage(event: event, payload: {...payload, 'n': _nonce}).catchError((_) => ChannelResponse.error));
  }

  Future<void> close() async {
    _closed = true;
    _hello?.cancel();
    final ch = _ch;
    _ch = null;
    if (ch != null) await Backend.instance.client.removeChannel(ch);
  }
}
