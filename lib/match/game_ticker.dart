import 'dart:async';

import 'package:flutter/scheduler.dart';

import '../widgets/joy_settings.dart';
import 'match_pause.dart';

/// Isınmayı önleyen oyun döngüsü. Flutter'ın Ticker'ı ekranın her
/// yenilemesinde (60/120 Hz) tüm stadyumu yeniden çizer; telefon bu yüzden
/// ısınır. GameTicker kareyi yine ekran yenilemesine hizalı ama saniyede en
/// çok [JoySettings.fps] kez (varsayılan 30) ister: aradaki yenilemelerde
/// hiç çizim yapılmaz, GPU dinlenir. Duraklatılmış maçta oyun ilerlemez.
class GameTicker {
  GameTicker(this.onTick);
  final void Function(Duration elapsed) onTick;

  Timer? _timer;
  int? _cb;
  Duration? _start;
  bool _active = false;

  bool get isActive => _active;
  bool get isTicking => _active;

  void start() {
    if (_active) return;
    _active = true;
    _start = null;
    _schedule();
  }

  void _schedule() => _cb = SchedulerBinding.instance.scheduleFrameCallback(_frame);

  void _frame(Duration ts) {
    _cb = null;
    if (!_active) return;
    _start ??= ts;
    if (!PausableMatch.paused.value) onTick(ts - _start!);
    if (!_active) return;
    final fps = PausableMatch.paused.value ? 10 : JoySettings.fps;
    // Bir sonraki kareyi aralığın biraz öncesinde iste: istenen yenilemeye denk gelir.
    final wait = 1e6 / fps - 6000;
    if (wait <= 0) {
      _schedule();
    } else {
      _timer = Timer(Duration(microseconds: wait.round()), () {
        _timer = null;
        if (_active) _schedule();
      });
    }
  }

  void stop() {
    _active = false;
    _timer?.cancel();
    _timer = null;
    final id = _cb;
    if (id != null) SchedulerBinding.instance.cancelFrameCallbackWithId(id);
    _cb = null;
  }

  void dispose() => stop();
}
