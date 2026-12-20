import 'dart:async';

import 'package:flutter/animation.dart';
import 'package:flutter/scheduler.dart';

/// Süs animasyonları için döngü (ısınmayı azaltır).
///
/// `AnimationController(...)..repeat()` ekranın her yenilemesinde (60/120 Hz)
/// dinleyicileri tetikler ve parıltı, dalga gibi süsler sürekli yeniden çizilir.
/// [SlowLoop] aynı 0→1 döngüsünü verir ama saniyede en çok [fps] kez bildirir;
/// aradaki karelerde hiçbir şey yeniden çizilmez. Bildirimden sonra Ticker
/// durur ve bir sonraki kareye kadar ekran yenilemesi İSTEMEZ (Ticker çalıştığı
/// sürece motor her vsync'te kare üretir ve iPhone bütün ekranı yeniden çizer).
/// Ticker kullandığı için ekran görünmezken (başka sayfa açıkken) kendiliğinden durur.
class SlowLoop extends Animation<double> with AnimationLocalListenersMixin, AnimationLocalStatusListenersMixin {
  SlowLoop({required TickerProvider vsync, required this.duration, this.reverse = false, this.fps = 30}) {
    _clock.start();
    _ticker = vsync.createTicker(_tick)..start();
  }

  final Duration duration;
  final bool reverse;
  final int fps;
  late final Ticker _ticker;
  final _clock = Stopwatch();
  Timer? _wait;
  bool _disposed = false;
  double _value = 0;

  void _tick(Duration _) {
    final t = (_clock.elapsedMicroseconds / duration.inMicroseconds);
    if (reverse) {
      final p = t % 2;
      _value = p <= 1 ? p : 2 - p;
    } else {
      _value = t % 1;
    }
    notifyListeners();
    if (fps >= 60) return; // akıcı: ekranın her karesinde (yalnız ekrandaki tek büyük karakter için)
    // Bir sonraki kareye kadar kare isteme: Ticker durur, süre dolunca yeniden başlar.
    _ticker.stop();
    _wait = Timer(Duration(microseconds: 1000000 ~/ fps), () {
      if (!_disposed) _ticker.start();
    });
  }

  @override
  double get value => _value;

  @override
  AnimationStatus get status => AnimationStatus.forward;

  @override
  void didRegisterListener() {}

  @override
  void didUnregisterListener() {}

  void dispose() {
    _disposed = true;
    _wait?.cancel();
    _ticker.dispose();
    clearListeners();
    clearStatusListeners();
  }
}
