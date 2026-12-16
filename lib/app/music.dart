import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../l10n/test_env_stub.dart' if (dart.library.io) '../l10n/test_env_io.dart';
import 'config.dart';
import 'sfx.dart';

/// Arka plan müzikleri. Her parça kısa, dikişsiz dönen bir loop'tur
/// (`assets/music/`): ana menü, lobi ve açık artırma anı.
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

  static const _volume = {
    MusicTrack.menu: 0.45,
    MusicTrack.lobby: 0.40,
    MusicTrack.auction: 0.32, // teklif ve tokmak sesleri öne çıksın
  };

  static const _file = {
    MusicTrack.menu: 'ana_menu_loop',
    MusicTrack.lobby: 'lobi_loop',
    MusicTrack.auction: 'acik_artirma_loop',
  };

  /// Ayarlardaki "Müzik" anahtarı.
  late final ValueNotifier<bool> enabled = ValueNotifier<bool>(_readPref())..addListener(_onToggle);

  AudioPlayer? _player;
  bool _dead = false;
  bool _observing = false;
  bool _appPaused = false;
  MusicTrack _wanted = MusicTrack.none;
  MusicTrack _loaded = MusicTrack.none;
  bool _playing = false;
  Future<void> _queue = Future.value();
  Timer? _fade;

  bool _readPref() {
    try {
      return AppSettings.instance.prefs.getBool('music') ?? true;
    } catch (_) {
      return true;
    }
  }

  void _onToggle() {
    try {
      AppSettings.instance.prefs.setBool('music', enabled.value);
    } catch (_) {}
    _schedule();
  }

  bool get _off => disabled || Sfx.disabled || _dead || inFlutterTest;

  /// iOS ve Android'de m4a/ogg; ogg Android'de daha temiz döner.
  String _asset(MusicTrack t) {
    final ext = !kIsWeb && defaultTargetPlatform == TargetPlatform.android ? 'ogg' : 'm4a';
    return 'music/${_file[t]}.$ext';
  }

  /// [track] çalsın ([MusicTrack.none] müziği durdurur).
  void play(MusicTrack track) {
    if (_off) return;
    if (!_observing) {
      _observing = true;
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

  Future<void> _apply() async {
    final target = (!enabled.value || _appPaused) ? MusicTrack.none : _wanted;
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
        await p.setVolume(0);
        _current = 0;
        await p.resume();
        _playing = true;
      }
      await _fadeTo(p, _volume[target]!, const Duration(milliseconds: 500));
      return;
    }
    if (_playing) {
      await _fadeTo(p, 0, const Duration(milliseconds: 300));
      await p.stop();
      _playing = false;
    }
    await p.setVolume(0);
    _current = 0;
    await p.play(AssetSource(_asset(target)), volume: 0);
    _loaded = target;
    _playing = true;
    await _fadeTo(p, _volume[target]!, const Duration(milliseconds: 600));
  }

  Future<AudioPlayer> _create() async {
    final p = AudioPlayer(playerId: 'emu_music');
    await p.setReleaseMode(ReleaseMode.loop);
    return p;
  }

  double _current = 0;
  Completer<void>? _fadeDone;

  Future<void> _fadeTo(AudioPlayer p, double to, Duration d) {
    _fade?.cancel();
    final prev = _fadeDone;
    if (prev != null && !prev.isCompleted) prev.complete();
    final from = _current;
    const steps = 10;
    final done = _fadeDone = Completer<void>();
    var i = 0;
    _fade = Timer.periodic(Duration(milliseconds: d.inMilliseconds ~/ steps), (t) {
      i++;
      final v = from + (to - from) * (i / steps);
      _current = v;
      unawaited(p.setVolume(v.clamp(0.0, 1.0)).then((_) {}, onError: (_) {}));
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
