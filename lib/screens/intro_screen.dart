import '../widgets/character_avatar.dart';
import '../core/wallet.dart';
import '../l10n/lang.dart';
import '../l10n/test_env_stub.dart' if (dart.library.io) '../l10n/test_env_io.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dart:math' as math;

import '../app/sfx.dart';
import '../app/theme.dart';
import '../widgets/salon.dart' show PerdeOverlay;
import '../widgets/sprites.dart' show Sprite;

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

class _IntroScreenState extends State<IntroScreen> with TickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  // Logonun arkasında yavaşça dönen kategori halkası.
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 40))..repeat();
  bool _warm = false, _anim = false, _done = false, _started = false;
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
    } else if (!_started) {
      _started = true;
      _start();
    }
  }

  /// Ses hazırsa animasyonla aynı anda başlar; yetişmezse animasyon beklemez
  /// ve geç kalan ses hiç çalmaz (notalar harekete uymazdı).
  Future<void> _start() async {
    if (!inFlutterTest) {
      await Sfx.instance.prepareSplash().timeout(const Duration(milliseconds: 500), onTimeout: () {});
    }
    if (!mounted || _done) return;
    Sfx.instance.splash();
    _c.forward();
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
    _spin.dispose();
    super.dispose();
  }

  double _phase(double t, double a, double b, [Curve c = Curves.easeOutCubic]) =>
      c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final w = (size.shortestSide * 0.42).clamp(130.0, 210.0);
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
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Ana ekrandaki kadife perde; görsel hazır olunca belirir.
            const Positioned.fill(child: RepaintBoundary(child: PerdeOverlay())),
            const Positioned.fill(child: CustomPaint(painter: _Stars())),
            AnimatedBuilder(
              animation: Listenable.merge([_c, _spin]),
              builder: (context, _) {
                final d = size.shortestSide * 1.02;
                final show = _phase(_c.value, .05, .45);
                return Opacity(
                  opacity: show,
                  child: Transform.scale(
                    scale: 0.92 + 0.08 * show,
                    child: Transform.rotate(
                      angle: _spin.value * 2 * math.pi,
                      child: SizedBox(width: d, height: d, child: const RepaintBoundary(child: _Ring())),
                    ),
                  ),
                );
              },
            ),
            Center(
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
                    label: L('Emu Açık Artırma'),
                    image: true,
                    child: SizedBox(
                      width: w,
                      child: AspectRatio(
                        aspectRatio: 406 / 395,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Opacity(
                              opacity: emu,
                              child: Transform.scale(
                                scale: 0.94 + 0.06 * emu,
                                child: Image.asset('assets/branding/logo_layer_emu.png', fit: BoxFit.contain),
                              ),
                            ),
                            ClipRect(
                              clipper: _Wipe(arc),
                              child: Image.asset('assets/branding/logo_layer_arc.png', fit: BoxFit.contain),
                            ),
                            Opacity(
                              opacity: word,
                              child: Transform.translate(
                                offset: Offset(0, 10 * (1 - word)),
                                child: Image.asset('assets/branding/logo_layer_word.png', fit: BoxFit.contain),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Oyunun karakterleri logonun altında sırayla zıplayarak belirir.
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < _crew.length; i++)
                        Builder(builder: (context) {
                          final k = _phase(t, .48 + i * .1, .62 + i * .1, Curves.easeOutBack);
                          return Opacity(
                            opacity: k.clamp(0.0, 1.0),
                            child: Transform.translate(
                              offset: Offset(0, 18 * (1 - k)),
                              child: Padding(
                                padding: EdgeInsets.symmetric(horizontal: w * 0.01),
                                child: CharacterAvatar(_crew[i], size: w * (i == 2 ? 0.22 : 0.17), aura: false),
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _Bar(width: w * 0.62, value: bar),
                ],
              );
            },
          ),
        ),
          ],
        ),
      ),
    );
  }
}

final _crew = [
  for (final id in ['pamuk', 'vrak', 'kral', 'zibo', 'kizil']) characters.firstWhere((c) => c.id == id),
];

class _Wipe extends CustomClipper<Rect> {
  _Wipe(this.t);
  final double t;
  @override
  Rect getClip(Size s) => Rect.fromLTWH(0, 0, s.width * t, s.height);
  @override
  bool shouldReclip(_Wipe o) => o.t != t;
}

class _Bar extends StatelessWidget {
  const _Bar({required this.width, required this.value});
  final double width, value;

  @override
  Widget build(BuildContext context) {
    const height = 3.0;
    return Semantics(
      label: L('Yükleniyor'),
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


/// Dönen halka: iki ince çember, çentikler ve aralarda oyunun kategori simgeleri.
class _Ring extends StatelessWidget {
  const _Ring();
  static const _icons = ['ball', 'paw', 'crown', 'rocket', 'mask', 'trophy', 'bolt', 'car', 'cupcake', 'globe', 'mic', 'house'];

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final d = c.maxWidth;
        final r = d * 0.42;
        final icon = d * 0.07;
        return Stack(children: [
          const Positioned.fill(child: CustomPaint(painter: _RingPainter())),
          for (var i = 0; i < _icons.length; i++)
            Positioned(
              left: d / 2 + r * math.cos(i * 2 * math.pi / _icons.length - math.pi / 2) - icon / 2,
              top: d / 2 + r * math.sin(i * 2 * math.pi / _icons.length - math.pi / 2) - icon / 2,
              child: Opacity(
                opacity: 0.55,
                child: Transform.rotate(
                  angle: i * 2 * math.pi / _icons.length,
                  child: Sprite(_icons[i], size: icon, shadow: false),
                ),
              ),
            ),
        ]);
      });
}

class _RingPainter extends CustomPainter {
  const _RingPainter();
  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = EmuColors.gold.withValues(alpha: 0.28)
      ..strokeWidth = 1.2;
    final outer = s.width * 0.48, inner = s.width * 0.36;
    canvas.drawCircle(c, outer, line);
    canvas.drawCircle(c, inner, line);
    canvas.drawCircle(c, outer + 8, line..color = EmuColors.gold.withValues(alpha: 0.12));
    line.color = EmuColors.gold.withValues(alpha: 0.28);
    // 12 bölme çizgisi (simgelerin arasında) ve küçük çentikler.
    for (var i = 0; i < 72; i++) {
      final a = i * 2 * math.pi / 72 - math.pi / 2;
      final big = i % 6 == 3;
      final r0 = big ? inner : outer - (i.isEven ? 7 : 4);
      final dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + dir * r0, c + dir * outer, line);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => false;
}

/// Zemine serpiştirilmiş sabit, soluk yıldızlar.
class _Stars extends CustomPainter {
  const _Stars();
  @override
  void paint(Canvas canvas, Size s) {
    final rnd = math.Random(7);
    final p = Paint();
    for (var i = 0; i < 60; i++) {
      p.color = Colors.white.withValues(alpha: 0.15 + rnd.nextDouble() * 0.35);
      canvas.drawCircle(Offset(rnd.nextDouble() * s.width, rnd.nextDouble() * s.height), 0.8 + rnd.nextDouble() * 1.4, p);
    }
  }

  @override
  bool shouldRepaint(_Stars old) => false;
}
