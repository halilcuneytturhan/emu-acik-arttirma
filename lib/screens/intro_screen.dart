import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';
import '../widgets/common.dart';
import '../widgets/sprites.dart';

/// Açılış ekranı: EmuEzan'daki açılış yaklaşımının bu uygulamaya uyarlaması.
/// Önce EMU harfleri, ardından altın kemer çizgisi soldan sağa tamamlanır,
/// "Açık Artırma" yazısı EMU harfleriyle hemen hemen aynı anda belirir; altında ince bir yükleme çubuğu
/// uygulama verileri hazırlanırken dolar. Animasyonlar kapalıysa logo sabit
/// gösterilir; hazırlık takılırsa en geç 6 sn'de ana ekrana geçilir.
/// Katmanlar orijinal logonun piksellerinden üretilmiştir
/// (tool/make_logo_assets.py), logo yeniden çizilmez.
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
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
      _anim = true;
      _maybeFinish();
    } else if (!_c.isAnimating && _c.value == 0) {
      _c.forward();
    }
  }

  void _maybeFinish() {
    if (_done || !_warm || !_anim || !mounted) return;
    _done = true;
    _safety?.cancel();
    // Çubuk %100'e dolmuş hâliyle kısa bir an görünsün, sonra geçilsin.
    setState(() {});
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      if (mounted) widget.onFinished();
    });
  }

  @override
  void dispose() {
    _safety?.cancel();
    _c.dispose();
    super.dispose();
  }

  double _phase(double t, double a, double b, [Curve c = Curves.easeOutCubic]) =>
      c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final w = (size.shortestSide * 0.52).clamp(150.0, 260.0);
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
        child: Center(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              final emu = _phase(t, 0, .32);
              final arc = _phase(t, .26, .66, Curves.easeInOutCubic);
              final word = _phase(t, .12, .40);
              final bar = _done || (_warm && _anim) ? 1.0 : Curves.easeOutCubic.transform(t) * 0.92;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    label: 'Emu Açık Artırma',
                    image: true,
                    child: SizedBox(
                      width: w,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Opacity(
                            opacity: emu,
                            child: Transform.scale(
                              scale: 0.9 + 0.1 * emu + 0.04 * arc * (1 - arc) * 4,
                              child: EmuLogo(size: w * 0.5),
                            ),
                          ),
                          SizedBox(height: w * 0.08),
                          Opacity(
                            opacity: word,
                            child: Transform.translate(
                              offset: Offset(0, 10 * (1 - word)),
                              child: FittedBox(child: PixelText('EMU AÇIK ARTIRMA', height: w * 0.12)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 36),
                  _Bar(width: w * 0.62, value: bar),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.width, required this.value});
  final double width, value;

  @override
  Widget build(BuildContext context) {
    const height = 3.0;
    return Semantics(
      label: 'Yükleniyor',
      value: '${(value * 100).round()}%',
      child: SizedBox(
        width: width,
        height: height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(height),
          child: ColoredBox(
            color: Colors.white.withValues(alpha: 0.12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: AnimatedFractionallySizedBox(
                duration: const Duration(milliseconds: 200),
                widthFactor: value.clamp(0.0, 1.0),
                heightFactor: 1,
                child: const DecoratedBox(
                  decoration: BoxDecoration(gradient: LinearGradient(colors: [EmuColors.goldDeep, EmuColors.gold])),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
