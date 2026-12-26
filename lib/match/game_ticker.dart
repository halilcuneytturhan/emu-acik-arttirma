
import 'package:flutter/scheduler.dart';

import '../widgets/joy_settings.dart';
import 'match_pause.dart';

/// Isınmayı önleyen oyun döngüsü. Flutter'ın Ticker'ı ekranın her
/// yenilemesinde (60/120 Hz) tüm stadyumu yeniden çizer; telefon bu yüzden
/// ısınır. GameTicker kareyi yine ekran yenilemesine hizalı ama saniyede en
/// çok [JoySettings.fps] kez (varsayılan 60) ister: aradaki yenilemelerde
/// hiç çizim yapılmaz, GPU dinlenir. Duraklatılmış maçta oyun ilerlemez.
class GameTicker {
  GameTicker(this.onTick);
  final void Function(Duration elapsed) onTick;

  int? _cb;
  Duration? _start;
  bool _active = false;

  bool get isActive => _active;
  bool get isTicking => _active;

  void start() {
    if (_active) return;
    _active = true;
    _start = null;
    _last = null;
    _schedule();
  }

  void _schedule() => _cb = SchedulerBinding.instance.scheduleFrameCallback(_frame);

  Duration? _last;

  void _frame(Duration ts) {
    _cb = null;
    if (!_active) return;
    _start ??= ts;
    final fps = PausableMatch.paused.value ? 10 : JoySettings.fps;
    // Kareler ekran yenilemesine (vsync) hizalı: zamanlayıcı yok, çünkü geç
    // uyanan bir Timer bir yenilemeyi kaçırıp 16/33 ms arası takılmaya
    // (kasma) yol açar. Hedef aralık dolmamışsa bu yenilemede çizim yapılmaz.
    final interval = Duration(microseconds: (1e6 / fps * 0.9).round());
    final last = _last;
    if (last == null || ts - last >= interval) {
      _last = ts;
      try {
        if (!PausableMatch.paused.value) onTick(ts - _start!);
      } catch (_) {
        // Tek karedeki hata oyunu dondurmasın: hata bildirilir, döngü sürer.
        if (_active) _schedule();
        rethrow;
      }
    }
    if (_active) _schedule();
  }

  void stop() {
    _active = false;
    final id = _cb;
    if (id != null) SchedulerBinding.instance.cancelFrameCallbackWithId(id);
    _cb = null;
  }

  void dispose() => stop();
}
