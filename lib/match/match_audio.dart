import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../app/config.dart';
import '../app/music.dart';
import '../app/sfx.dart';

/// Stadyum sesleri: sürekli tribün uğultusu (top kaleye yaklaştıkça
/// yükselir), gole yakın vuruşta "Ooo", golde coşku, yenilen golde
/// hayal kırıklığı, düdük ve vuruş sesi. Sesler `tool/make_crowd_sfx.py` ile
/// sentezlenir. Ses kapalıysa ya da eklenti yoksa sessizce devre dışı kalır.
class MatchAudio {
  AudioPlayer? _bed;
  final Map<String, AudioPool> _pools = {};
  bool _dead = false;
  double _bedVol = 0;

  static const _files = {
    'ooh': ('sfx/crowd_ooh.wav', 2),
    'goal': ('sfx/crowd_goal.wav', 1),
    'groan': ('sfx/crowd_groan.wav', 1),
    'whistle': ('sfx/whistle.wav', 1),
    'whistle_end': ('sfx/whistle_end.wav', 1),
    'kick': ('sfx/kick.wav', 4),
    'dribble': ('sfx/dribble.wav', 3),
    'swish': ('sfx/swish.wav', 1),
    'rim': ('sfx/rim.wav', 2),
    'buzzer': ('sfx/buzzer.wav', 1),
    'racket': ('sfx/racket.wav', 3),
    'bounce_tennis': ('sfx/bounce_tennis.wav', 3),
    'applause': ('sfx/applause.wav', 1),
    'rev': ('sfx/rev.wav', 2),
    'beep': ('sfx/beep.wav', 2),
    'beep_go': ('sfx/beep_go.wav', 1),
    'crash': ('sfx/crash.wav', 2),
    'skid': ('sfx/skid.wav', 2),
    'punch': ('sfx/punch.wav', 3),
    'punch_heavy': ('sfx/punch_heavy.wav', 2),
    'block': ('sfx/block.wav', 2),
    'bell': ('sfx/bell.wav', 1),
    'gun': ('sfx/gun.wav', 1),
    'step': ('sfx/step.wav', 4),
    'hurdle': ('sfx/hurdle.wav', 2),
    'splash': ('sfx/splash.wav', 2),
    'stroke': ('sfx/stroke.wav', 4),
  };

  bool get _on {
    if (Sfx.disabled || _dead) return false;
    try {
      return AppSettings.instance.sound && Sfx.level.value > 0;
    } catch (_) {
      return false;
    }
  }

  Future<void> start() async {
    // Maçın kendi tribün/efekt sesleri var; arka plan müziği susar.
    Music.instance.stop();
    if (!_on) return;
    try {
      final bed = AudioPlayer();
      _bed = bed;
      await bed.setReleaseMode(ReleaseMode.loop);
      await bed.setVolume(0.0);
      await bed.play(AssetSource('sfx/crowd_loop.wav'));
      for (final e in _files.entries) {
        _pools[e.key] = await AudioPool.createFromAsset(path: e.value.$1, maxPlayers: e.value.$2, minPlayers: 1);
      }
    } catch (e) {
      _dead = true;
      if (kDebugMode) debugPrint('Maç sesi devre dışı: $e');
    }
  }

  /// Tribün coşkusu 0..1 (top kaleye yakınken yüksek).
  void intensity(double v) {
    final bed = _bed;
    if (bed == null || !_on) return;
    final target = 0.10 + 0.20 * v.clamp(0.0, 1.0); // tribün arka planda kalsın
    if ((target - _bedVol).abs() < 0.03) return;
    _bedVol += (target - _bedVol) * 0.25;
    unawaited(bed.setVolume(_bedVol * Sfx.level.value).then((_) {}, onError: (_) {}));
  }

  AudioPlayer? _engine;
  double _engineVol = -1;

  /// Pistteki motor uğultusu (döngü). [engine] ile ses ve devir ayarlanır.
  Future<void> startEngine() async {
    if (!_on) return;
    try {
      final e = AudioPlayer();
      _engine = e;
      await e.setReleaseMode(ReleaseMode.loop);
      await e.setVolume(0.0);
      await e.play(AssetSource('sfx/engine_loop.wav'));
    } catch (e) {
      debugPrint('match_audio: $e');
    }
  }

  /// Motor sesi 0..1 (senin aracının hızı).
  void engine(double v) {
    final e = _engine;
    if (e == null || !_on) return;
    final vol = 0.12 + 0.3 * v.clamp(0.0, 1.0);
    if ((vol - _engineVol).abs() < 0.03) return;
    _engineVol = vol;
    unawaited(e.setVolume(vol * Sfx.level.value).then((_) {}, onError: (_) {}));
    unawaited(e.setPlaybackRate(0.8 + 0.5 * v.clamp(0.0, 1.0)).then((_) {}, onError: (_) {}));
  }

  void play(String key, {double volume = 1}) {
    if (!_on) return;
    final p = _pools[key];
    if (p == null) return;
    unawaited(p.start(volume: volume * 0.5 * Sfx.level.value).then((_) {}, onError: (_) {}));
  }

  Future<void> dispose() async {
    final bed = _bed;
    _bed = null;
    final eng = _engine;
    _engine = null;
    try {
      await eng?.stop();
      await eng?.dispose();
      await bed?.stop();
      await bed?.dispose();
      for (final p in _pools.values) {
        await p.dispose();
      }
    } catch (e) {
      debugPrint('match_audio: $e');
    }
  }
}
