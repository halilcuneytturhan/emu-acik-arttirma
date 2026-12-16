import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart' as ja;

import '../l10n/test_env_stub.dart' if (dart.library.io) '../l10n/test_env_io.dart';
import 'config.dart';
import 'sfx.dart';

/// Arka plan müzikleri. Her parça kısa, dikişsiz dönen bir loop'tur
/// (`assets/music/`): ana menü, lobi ve açık artırma anı.
///
/// Müzik `just_audio` ile çalar: iOS'ta da Android'de de döngü başa dönerken
/// boşluk olmaz (kısa efektler `audioplayers` ile kalır, bkz. `sfx.dart`).
enum MusicTrack { none, menu, lobby, auction }

/// Ekranların hangi müziği istediğini bilmesi için rota gözlemcisi;
/// `MaterialApp.navigatorObservers` içinde kayıtlıdır.
final musicRoutes = RouteObserver<ModalRoute<dynamic>>();

/// Arka plan müziği çalar. Ekranlar [MusicScreen] ile istedikleri parçayı
/// bildirir; aynı parça zaten çalıyorsa hiçbir şey olmaz, farklıysa kısa bir
/// geçişle değişir. Ses eklentisi yoksa (test, desteklenmeyen platform)
/// sessizce devre dışı kalır.
class Music with WidgetsBindingObserver {
  Music._();
  static final instance = Music._();

  /// Testlerde müzik eklentisini hiç başlatmamak için.
  static bool disabled = false;

  /// Parçaların kendi aralarındaki denge (ayardaki seviye bunun üstüne çarpılır).
  static const _base = {
    MusicTrack.menu: 0.45,
    MusicTrack.lobby: 0.40,
    MusicTrack.auction: 0.32, // teklif ve tokmak sesleri öne çıksın
  };

  static const _file = {
    MusicTrack.menu: 'ana_menu_loop',
    MusicTrack.lobby: 'lobi_loop',
    MusicTrack.auction: 'acik_artirma_loop',
  };

  /// Ayarlardaki müzik sesi, 0..1 (0 = kapalı).
  late final ValueNotifier<double> level = ValueNotifier<double>(_readPref())..addListener(_onLevel);

  ja.AudioPlayer? _player;
  bool _dead = false;
  bool _observing = false;
  bool _appPaused = false;
  MusicTrack _wanted = MusicTrack.none;
  MusicTrack _loaded = MusicTrack.none;
  bool _playing = false;
  Future<void> _queue = Future.value();
  Timer? _fade;
  Completer<void>? _fadeDone;

  /// Geçiş zarfı 0..1; gerçek ses = zarf × parça dengesi × ayar seviyesi.
  double _env = 0;

  double _readPref() {
    try {
      return (AppSettings.instance.prefs.getDouble('music_volume') ?? 0.8).clamp(0.0, 1.0);
    } catch (_) {
      return 0.8;
    }
  }

  Timer? _save;
  bool _wasAudible = true;

  void _onLevel() {
    _save?.cancel();
    _save = Timer(const Duration(milliseconds: 300), () {
      try {
        AppSettings.instance.prefs.setDouble('music_volume', level.value);
      } catch (_) {}
    });
    final audible = level.value > 0;
    if (audible != _wasAudible) {
      _wasAudible = audible;
      _schedule(); // sıfıra inince durur, açılınca yeniden başlar
      return;
    }
    // Kaydırıcı sürüklenirken anında uygula.
    final p = _player;
    if (p != null && _playing) _setVol(p);
  }

  bool get _off => disabled || Sfx.disabled || _dead || inFlutterTest;

  /// iOS'ta m4a, Android'de ogg.
  String _asset(MusicTrack t) {
    final ext = !kIsWeb && defaultTargetPlatform == TargetPlatform.android ? 'ogg' : 'm4a';
    return 'assets/music/${_file[t]}.$ext';
  }

  /// [track] çalsın ([MusicTrack.none] müziği durdurur).
  void play(MusicTrack track) {
    if (_off) return;
    if (!_observing) {
      _observing = true;
      _wasAudible = level.value > 0;
      WidgetsBinding.instance.addObserver(this);
    }
    if (track == _wanted) return;
    _wanted = track;
    _schedule();
  }

  /// Maç gibi kendi sesi olan ekranlarda müziği sustur.
  void stop() => play(MusicTrack.none);

  void _schedule() {
    if (_off) return;
    _queue = _queue.then((_) => _apply()).catchError((Object e) {
      _dead = true;
      if (kDebugMode) debugPrint('Müzik devre dışı: $e');
    });
  }

  void _setVol(ja.AudioPlayer p) {
    final v = (_env * (_base[_loaded] ?? 0) * level.value).clamp(0.0, 1.0);
    unawaited(p.setVolume(v).then((_) {}, onError: (_) {}));
  }

  /// just_audio'da `play()` çalma bitene kadar beklediği için beklenmez.
  void _start(ja.AudioPlayer p) => unawaited(p.play().then((_) {}, onError: (_) {}));

  Future<void> _apply() async {
    final target = (level.value <= 0 || _appPaused) ? MusicTrack.none : _wanted;
    final p = _player ??= await _create();
    if (target == MusicTrack.none) {
      if (_playing) {
        await _fadeTo(p, 0, const Duration(milliseconds: 350));
        await p.pause();
        _playing = false;
      }
      return;
    }
    if (target == _loaded) {
      if (!_playing) {
        _env = 0;
        _setVol(p);
        _start(p);
        _playing = true;
      }
      await _fadeTo(p, 1, const Duration(milliseconds: 500));
      return;
    }
    if (_playing) {
      await _fadeTo(p, 0, const Duration(milliseconds: 300));
      await p.pause();
      _playing = false;
    }
    _env = 0;
    _loaded = target;
    await p.setVolume(0);
    await p.setAsset(_asset(target));
    await p.setLoopMode(ja.LoopMode.one);
    _start(p);
    _playing = true;
    await _fadeTo(p, 1, const Duration(milliseconds: 600));
  }

  Future<ja.AudioPlayer> _create() async => ja.AudioPlayer();

  Future<void> _fadeTo(ja.AudioPlayer p, double to, Duration d) {
    _fade?.cancel();
    final prev = _fadeDone;
    if (prev != null && !prev.isCompleted) prev.complete();
    final from = _env;
    const steps = 10;
    final done = _fadeDone = Completer<void>();
    var i = 0;
    _fade = Timer.periodic(Duration(milliseconds: d.inMilliseconds ~/ steps), (t) {
      i++;
      _env = from + (to - from) * (i / steps);
      _setVol(p);
      if (i >= steps) {
        t.cancel();
        if (!done.isCompleted) done.complete();
      }
    });
    return done.future;
  }

  /// Uygulama arka plana geçince müzik durur, dönünce kaldığı yerden devam eder.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final paused = state == AppLifecycleState.paused || state == AppLifecycleState.hidden || state == AppLifecycleState.detached;
    if (state == AppLifecycleState.resumed || paused) {
      if (paused == _appPaused) return;
      _appPaused = paused;
      _schedule();
    }
  }
}

/// Bir ekranın müziğini belirtir: ekran açıldığında ya da üstündeki ekran
/// kapanıp yeniden görünür olduğunda [musicTrack] çalar.
mixin MusicScreen<T extends StatefulWidget> on State<T> implements RouteAware {
  MusicTrack get musicTrack;

  ModalRoute<dynamic>? _musicRoute;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final r = ModalRoute.of(context);
    if (r != null && r != _musicRoute) {
      if (_musicRoute != null) musicRoutes.unsubscribe(this);
      _musicRoute = r;
      musicRoutes.subscribe(this, r);
    }
  }

  @override
  void dispose() {
    musicRoutes.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPush() => Music.instance.play(musicTrack);

  @override
  void didPopNext() => Music.instance.play(musicTrack);

  @override
  void didPop() {}

  @override
  void didPushNext() {}
}
