import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../l10n/test_env_stub.dart' if (dart.library.io) '../l10n/test_env_io.dart';
import 'config.dart';

/// Oyun ses ve dokunsal geri bildirimleri. Sesler gerçek
/// kayıtlardır (`tool/ses/arttirma.py`, kaynaklar `tool/ses/KAYNAK.md`). Ses eklentisi yoksa (test, desteklenmeyen
/// platform) sessizce devre dışı kalır; oyun akışı sese hiç bağlı değildir.
class Sfx {
  Sfx._();
  static final instance = Sfx._();

  /// Testlerde ses eklentisini hiç başlatmamak için.
  static bool disabled = false;

  /// Ayarlardaki efekt sesi, 0..1 (0 = kapalı). Maç sesleri de buna uyar.
  static final ValueNotifier<double> level = ValueNotifier<double>(_readLevel())..addListener(_saveLevel);

  static double _readLevel() {
    try {
      return (AppSettings.instance.prefs.getDouble('sfx_volume') ?? 1.0).clamp(0.0, 1.0);
    } catch (_) {
      return 1.0;
    }
  }

  static Timer? _saveTimer;
  static void _saveLevel() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 300), () {
      try {
        AppSettings.instance.prefs.setDouble('sfx_volume', level.value);
      } catch (_) {}
    });
  }

  final Map<String, AudioPool> _pools = {};
  bool _failed = false;
  Future<void>? _loading;

  static const _files = {
    'toss': ('sfx/coin_toss.wav', 6),
    'land': ('sfx/coin_land.wav', 6),
    'done': ('sfx/timer_done.wav', 2),
    'win': ('sfx/win.wav', 1),
    'gavel': ('sfx/gavel.wav', 1),
    'intro': ('sfx/intro.wav', 1),
    'count_3': ('sfx/count_3.wav', 1),
    'count_2': ('sfx/count_2.wav', 1),
    'count_1': ('sfx/count_1.wav', 1),
    'go': ('sfx/go.wav', 1),
    'turn': ('sfx/turn.wav', 2),
    'warn': ('sfx/warn.wav', 1),
    'tick': ('sfx/tick.wav', 3),
    'tick_hi': ('sfx/tick_hi.wav', 3),
  };

  bool get _soundOn {
    try {
      return AppSettings.instance.sound && level.value > 0;
    } catch (_) {
      return false;
    }
  }

  bool get _hapticsOn {
    try {
      return AppSettings.instance.haptics;
    } catch (_) {
      return false;
    }
  }

  /// Havuzları önceden yükler; ilk dokunuşta gecikme olmasın.
  Future<void> warmUp() => _loading ??= _load();

  Future<void> _load() async {
    if (_failed || disabled) return;
    try {
      for (final e in _files.entries) {
        _pools[e.key] = await AudioPool.createFromAsset(path: e.value.$1, maxPlayers: e.value.$2, minPlayers: 1);
      }
    } catch (e) {
      _failed = true;
      if (kDebugMode) debugPrint('Sfx devre dışı: $e');
    }
  }

  void _play(String key, {double volume = 1}) {
    if (!_soundOn || _failed || disabled) return;
    final p = _pools[key];
    if (p == null) {
      unawaited(warmUp());
      return;
    }
    unawaited(p.start(volume: volume * level.value).then((_) {}, onError: (_) {}));
  }

  AudioPlayer? _splash;
  Future<void>? _splashLoad;

  /// Açılış ekranının melodisini önceden yükler (`tool/make_splash_sound.py`).
  Future<void> prepareSplash() => _splashLoad ??= () async {
    if (disabled || inFlutterTest || !_soundOn) return;
    try {
      final p = AudioPlayer();
      await p.setReleaseMode(ReleaseMode.stop);
      await p.setSource(AssetSource('sfx/acilis.m4a'));
      _splash = p;
    } catch (e) {
      if (kDebugMode) debugPrint('Açılış sesi yok: $e');
    }
  }();

  /// Melodiyi bir kez çalar; bitince çalar kapatılır. Logo hareketlerine
  /// uyduğu için yalnız animasyonla aynı anda başlatılır.
  void splash() {
    final p = _splash;
    _splash = null;
    if (p == null) return;
    unawaited(() async {
      try {
        await p.setVolume(0.65 * level.value);
        await p.resume();
        await Future<void>.delayed(const Duration(seconds: 6));
      } catch (_) {}
      try {
        await p.dispose();
      } catch (_) {}
    }());
  }

  /// Artı butonu: para fırlatma.
  void toss() {
    _play('toss', volume: 0.7);
    if (_hapticsOn) HapticFeedback.lightImpact();
  }

  /// Para masaya düştü.
  void land() => _play('land', volume: 0.5);

  /// Kum saati bitti.
  void timerDone() {
    _play('done', volume: 0.6);
    if (_hapticsOn) HapticFeedback.selectionClick();
  }

  /// Bütçe sınırı / geçersiz teklif uyarısı.
  void deny() {
    if (_hapticsOn) HapticFeedback.heavyImpact();
  }

  /// Açık artırma tokmağı (ürün kazanıldı).
  void gavel() {
    _play('gavel', volume: 1);
    if (_hapticsOn) HapticFeedback.heavyImpact();
  }

  /// Fotoğraf gelirken çalan kısa müzik (`tool/ses/muzik.py`).
  void intro() => _play('intro', volume: 0.5);

  /// Maç başı geri sayımı: 3, 2, 1 basamak basamak çıkar, 0 = BAŞLA akoru.
  void countdown(int n) {
    _play(n <= 0 ? 'go' : 'count_${n.clamp(1, 3)}', volume: 0.55);
    if (_hapticsOn) n <= 0 ? HapticFeedback.mediumImpact() : HapticFeedback.selectionClick();
  }

  /// Sıra başka oyuncuya geçti.
  void turn() => _play('turn', volume: 0.35);

  /// Süre bitmek üzere.
  void warn() {
    _play('warn', volume: 0.4);
    if (_hapticsOn) HapticFeedback.selectionClick();
  }

  /// Süre azalıyor: saat tıkırtısı; [urgent] son anlarda daha tiz ve titreşimli.
  void tick({bool urgent = false}) {
    _play(urgent ? 'tick_hi' : 'tick', volume: urgent ? 0.75 : 0.5);
    if (urgent && _hapticsOn) HapticFeedback.selectionClick();
  }

  /// Tur kazanıldı.
  void win() {
    _play('win', volume: 0.8);
    if (_hapticsOn) HapticFeedback.mediumImpact();
  }
}
