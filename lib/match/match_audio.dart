import 'dart:async';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart' as ja;

import '../app/config.dart';
import '../app/music.dart';
import '../app/sfx.dart';
import '../l10n/test_env_stub.dart' if (dart.library.io) '../l10n/test_env_io.dart';

/// Stadyum sesleri: sürekli tribün uğultusu (top kaleye yaklaştıkça
/// yükselir), gole yakın vuruşta "Ooo", golde coşku, yenilen golde
/// hayal kırıklığı, düdük ve vuruş sesi. Hepsi gerçek
/// kayıttır (`tool/ses/arttirma.py`). Ses kapalıysa ya da eklenti yoksa sessizce devre dışı kalır.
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

  /// [crowd] kapalıysa tribün uğultusu çalmaz (doğada geçen dövüşler).
  Future<void> start({bool crowd = true}) async {
    // Maçın kendi tribün/efekt sesleri var; arka plan müziği susar.
    Music.instance.stop();
    if (!_on) return;
    try {
      if (crowd) {
        final bed = AudioPlayer();
        _bed = bed;
        await bed.setReleaseMode(ReleaseMode.loop);
        await bed.setVolume(0.0);
        await bed.play(AssetSource('sfx/crowd_loop.wav'));
      }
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

  /// Motor sesi: düşük, orta, yüksek devir döngüleri aynı anda döner, hıza göre
  /// sesleri birbirine karışır. Boşluksuz döngü için `just_audio` kullanılır.
  static const _revs = ['engine_low', 'engine_mid', 'engine_high'];
  final _engines = <ja.AudioPlayer>[];
  double _rev = 0, _revSent = -1;
  DateTime _revAt = DateTime(0);

  Future<void> startEngine() async {
    if (!_on || inFlutterTest) return;
    try {
      for (final n in _revs) {
        // Efektler çalınca duraklamasın, sesi de kendi başına yönetmesin.
        final e = ja.AudioPlayer(handleInterruptions: false, handleAudioSessionActivation: false);
        await e.setAsset('assets/sfx/$n.wav');
        await e.setLoopMode(ja.LoopMode.one);
        await e.setVolume(0);
        if (_closed) {
          await e.dispose();
          return;
        }
        _engines.add(e);
        unawaited(e.play().then((_) {}, onError: (_) {}));
      }
    } catch (e) {
      debugPrint('match_audio: $e');
    }
  }

  /// Üç döngünün [v] devrindeki (0..1) payı: komşu ikisi karışır, toplam güç sabit.
  @visibleForTesting
  static List<double> engineMix(double v) {
    final x = v.clamp(0.0, 1.0) * 2;
    return [for (var i = 0; i < 3; i++) (x - i).abs() >= 1 ? 0.0 : cos((x - i).abs() * pi / 2)];
  }

  /// Motor sesi 0..1 (senin aracının hızı). Her karede çağrılır; devir yumuşakça
  /// izlenir ve ses seviyesi en çok saniyede 12 kez yollanır.
  void engine(double v) {
    if (_engines.isEmpty) return;
    _rev += (v.clamp(0.0, 1.0) - _rev) * 0.08;
    final now = DateTime.now();
    if ((_rev - _revSent).abs() < 0.01 || now.difference(_revAt).inMilliseconds < 80) return;
    _revSent = _rev;
    _revAt = now;
    final vol = _on ? (0.10 + 0.14 * _rev) * Sfx.level.value : 0.0;
    final mix = engineMix(_rev);
    for (final (i, e) in _engines.indexed) {
      unawaited(e.setVolume(vol * mix[i]).then((_) {}, onError: (_) {}));
    }
  }

  /// Aynı ses üst üste binip patlama gibi duyulmasın.
  final _playedAt = <String, DateTime>{};
  bool _closed = false;

  void play(String key, {double volume = 1}) {
    if (!_on) return;
    final p = _pools[key];
    if (p == null) return;
    final now = DateTime.now(), last = _playedAt[key];
    if (last != null && now.difference(last).inMilliseconds < 60) return;
    _playedAt[key] = now;
    unawaited(p.start(volume: volume * 0.5 * Sfx.level.value).then((_) {}, onError: (_) {}));
  }

  Future<void> dispose() async {
    final bed = _bed;
    _bed = null;
    _closed = true;
    final engines = List.of(_engines);
    _engines.clear();
    try {
      for (final e in engines) {
        await e.dispose();
      }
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
