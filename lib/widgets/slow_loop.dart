import 'package:flutter/animation.dart';
import 'package:flutter/scheduler.dart';

/// Süs animasyonları için döngü (ısınmayı azaltır).
///
/// `AnimationController(...)..repeat()` ekranın her yenilemesinde (60/120 Hz)
/// dinleyicileri tetikler ve parıltı, dalga gibi süsler sürekli yeniden çizilir.
/// [SlowLoop] aynı 0→1 döngüsünü verir ama saniyede en çok [fps] kez bildirir;
/// aradaki karelerde hiçbir şey yeniden çizilmez. Ticker kullandığı için ekran
/// görünmezken (başka sayfa açıkken) kendiliğinden durur.
class SlowLoop extends Animation<double> with AnimationLocalListenersMixin, AnimationLocalStatusListenersMixin {
  SlowLoop({required TickerProvider vsync, required this.duration, this.reverse = false, this.fps = 30}) {
    _ticker = vsync.createTicker(_tick)..start();
  }

  final Duration duration;
  final bool reverse;
  final int fps;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _value = 0;

  void _tick(Duration elapsed) {
    // %10 pay: vsync aralığı birkaç µs oynar; tam sınır bazen bir kare daha
    // bekletip düzensiz akışa (takılma) yol açar.
    if (elapsed - _last < Duration(microseconds: 900000 ~/ fps)) return;
    _last = elapsed;
    final t = (elapsed.inMicroseconds / duration.inMicroseconds);
    if (reverse) {
      final p = t % 2;
      _value = p <= 1 ? p : 2 - p;
    } else {
      _value = t % 1;
    }
    notifyListeners();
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
    _ticker.dispose();
    clearListeners();
    clearStatusListeners();
  }
}
