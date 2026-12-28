import 'dart:async';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart' as ja;

import '../app/config.dart';
import '../app/music.dart';
import '../app/sfx.dart';
import '../l10n/test_env_stub.dart' if (dart.library.io) '../l10n/test_env_io.dart';

/// Stadyum sesleri: hafif, düz bir tribün uğultusu; gole yakın vuruşta,
/// golde ve yenilen golde aynı kalabalık kabarır (`tool/ses/muzik.py`). Aynı
/// anda tek tribün tepkisi çalar, sesler üst üste binmez. Düdük ve vuruş
/// sesleri gerçek kayıttır (`tool/ses/arttirma.py`). Ses kapalıysa ya da eklenti yoksa sessizce devre dışı kalır.
class MatchAudio {
  ja.AudioPlayer? _bed;
  final Map<String, AudioPool> _pools = {};
  bool _dead = false;
  double _bedVol = 0;
  DateTime _bedAt = DateTime(0);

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
      if (crowd && !inFlutterTest) {
        // Boşluksuz döngü için just_audio: başa dönerken kesilme duyulmaz.
        final bed = ja.AudioPlayer(handleInterruptions: false, handleAudioSessionActivation: false);
        await bed.setAsset('assets/sfx/crowd_loop.wav');
        await bed.setLoopMode(ja.LoopMode.one);
        await bed.setVolume(0);
        if (_closed) {
          await bed.dispose();
          return;
        }
        _bed = bed;
        unawaited(bed.play().then((_) {}, onError: (_) {}));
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
    // Hep hafif: top kaleye gelince de yalnız azıcık yükselir, yavaşça.
    final target = 0.09 + 0.05 * v.clamp(0.0, 1.0);
    final now = DateTime.now();
    if ((target - _bedVol).abs() < 0.004 || now.difference(_bedAt).inMilliseconds < 80) return;
    _bedAt = now;
    _bedVol += (target - _bedVol) * 0.08;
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

  /// Tribün tepkileri: süre (ms) ve önem. Biri çalarken yenisi başlamaz;
  /// daha önemlisi (gol) gelirse çalan susar, yerini ona bırakır.
  static const _crowd = {'ooh': (1800, 0), 'applause': (2600, 1), 'groan': (2200, 1), 'goal': (3600, 2)};
  DateTime _crowdUntil = DateTime(0);
  int _crowdRank = 0;
  Future<void> Function()? _crowdStop;

  /// [key] şimdi çalabilir mi? Tribün tepkisiyse sırayı da tutar.
  @visibleForTesting
  bool takeCrowd(String key, DateTime now) {
    final c = _crowd[key];
    if (c == null) return true;
    if (now.isBefore(_crowdUntil) && c.$2 <= _crowdRank) return false;
    _crowdUntil = now.add(Duration(milliseconds: c.$1));
    _crowdRank = c.$2;
    return true;
  }

  void play(String key, {double volume = 1}) {
    if (!_on) return;
    final p = _pools[key];
    if (p == null) return;
    final now = DateTime.now(), last = _playedAt[key];
    if (last != null && now.difference(last).inMilliseconds < 60) return;
    if (!takeCrowd(key, now)) return;
    _playedAt[key] = now;
    final crowd = _crowd.containsKey(key);
    if (crowd) {
      final stop = _crowdStop;
      _crowdStop = null;
      if (stop != null) unawaited(stop().then((_) {}, onError: (_) {}));
    }
    unawaited(
      p.start(volume: volume * (crowd ? 0.4 : 0.5) * Sfx.level.value).then((stop) {
        if (crowd) _crowdStop = stop;
      }, onError: (_) {}),
    );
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
