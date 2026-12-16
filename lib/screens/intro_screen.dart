import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';

/// Açılış ekranı: logosuz düz zemin; uygulama verileri hazırlanınca ana ekrana geçer.
/// Hazırlık takılırsa en geç 6 sn'de ana ekrana geçilir.
class IntroScreen extends StatefulWidget {
  IntroScreen({super.key, required this.warmUp, required this.onFinished});

  final Future<void> Function() warmUp;
  final VoidCallback onFinished;

  /// Native açılış ekranıyla ve uygulamanın zeminiyle aynı koyu renk;
  /// geçişte renk sıçraması olmaz (EmuEzan'daki gibi).
  static Color get background => EmuColors.page;

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  bool _warm = false, _anim = false, _done = false;
  Timer? _safety;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        _anim = true;
        _maybeFinish();
      }
    });
    _safety = Timer(const Duration(seconds: 6), () {
      _warm = true;
      _anim = true;
      _maybeFinish();
    });
    widget
        .warmUp()
        .catchError((Object e) {
          debugPrint('Açılış hazırlığı hatası: $e');
        })
        .whenComplete(() {
          _warm = true;
          _maybeFinish();
        });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Logo animasyonu yok: düz zemin, hazırlık bitince hemen geçilir.
    _anim = true;
    _maybeFinish();
  }

  void _maybeFinish() {
    if (_done || !_warm || !_anim || !mounted) return;
    _done = true;
    _safety?.cancel();
    // Çubuk %100'e dolmuş hâliyle kısa bir an görünsün, sonra geçilsin.
    setState(() {});
    Future<void>.delayed(const Duration(milliseconds: 100), () {
      if (mounted) widget.onFinished();
    });
  }

  @override
  void dispose() {
    _safety?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      // Zemin ana sayfayla aynı: seçili paletin üst → alt geçişi.
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [appPalette.value.homeTop, appPalette.value.homeBottom],
          ),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}
