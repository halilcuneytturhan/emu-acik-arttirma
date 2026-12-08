import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../app/theme.dart';

/// EmuAstro `lib/widgets/surface.dart` yüzey dili: tek seferde üretilen
/// gren dokusu ve simli/sedefli kart yüzeyi (Pearl).
class Grain {
  static ui.Image? image;
  static final ready = ValueNotifier<bool>(false);
  static Future<void>? _loading;

  static Future<void> init() => _loading ??= _init();

  static Future<void> _init() async {
    image = await _make(192, 7, 0.11);
    ready.value = true;
  }

  static Future<ui.Image> _make(int n, int seed, double alpha) {
    final r = math.Random(seed);
    final px = Uint8List(n * n * 4);
    for (var i = 0; i < n * n; i++) {
      final v = r.nextDouble();
      final light = v > 0.5;
      final a = ((v - 0.5).abs() * 2);
      final al = (a * a * alpha * 255).round();
      final c = light ? al : 0; // ön-çarpılmış alfa
      px[i * 4] = c;
      px[i * 4 + 1] = c;
      px[i * 4 + 2] = c;
      px[i * 4 + 3] = al;
    }
    final comp = Completer<ui.Image>();
    ui.decodeImageFromPixels(px, n, n, ui.PixelFormat.rgba8888, comp.complete);
    return comp.future;
  }
}

void paintGrain(Canvas canvas, Rect r, {double opacity = 1}) {
  final g = Grain.image;
  if (g == null) return;
  final m = Matrix4.identity()..scaleByDouble(0.5, 0.5, 1, 1);
  canvas.drawRect(
    r,
    Paint()
      ..shader = ImageShader(g, TileMode.repeated, TileMode.repeated, m.storage, filterQuality: FilterQuality.none)
      ..color = Colors.white.withValues(alpha: opacity),
  );
}

/// Simli, sedefli kart yüzeyi (EmuAstro PearlPainter).
class PearlPainter extends CustomPainter {
  PearlPainter(
    this.pal, {
    this.radius = 22,
    this.sheenAt = const Alignment(0.35, 0.1),
    this.sheenSize = 0.6,
    this.shadowBlur = 22,
    this.shadowY = 10,
    this.shadowAlpha = 0.55,
    this.grain = 0.9,
    this.border,
    this.borderWidth = 0,
  }) : super(repaint: Grain.ready);

  final Pal pal;
  final double radius;
  final Alignment sheenAt;
  final double sheenSize, shadowBlur, shadowY, shadowAlpha, grain;
  final Color? border;
  final double borderWidth;

  @override
  void paint(Canvas canvas, Size s) {
    final r = Offset.zero & s;
    final path = Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)));
    if (shadowAlpha > 0) {
      canvas.drawPath(
        path.shift(Offset(0, shadowY)),
        Paint()
          ..color = pal.shadow.withValues(alpha: shadowAlpha)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, shadowBlur),
      );
    }
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [pal.light, pal.base, pal.dark],
          stops: const [0, 0.5, 1],
        ).createShader(r),
    );
    final c = sheenAt.alongSize(s);
    final rad = s.shortestSide * sheenSize + s.longestSide * 0.15;
    void blob(Offset o, double rr, double a, double sx) {
      canvas.save();
      canvas.translate(o.dx, o.dy);
      canvas.rotate(-0.55);
      canvas.scale(sx, 1);
      canvas.drawCircle(
        Offset.zero,
        rr,
        Paint()
          ..shader = RadialGradient(
            colors: [
              pal.sheen.withValues(alpha: a),
              pal.sheen.withValues(alpha: a * 0.45),
              pal.sheen.withValues(alpha: 0),
            ],
            stops: const [0, 0.45, 1],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: rr)),
      );
      canvas.restore();
    }

    blob(c, rad, pal.sheenStrength * 0.9, 1.7);
    blob(c + Offset(rad * 0.45, rad * 0.35), rad * 0.55, pal.sheenStrength * 0.55, 1.3);
    blob(c - Offset(rad * 0.5, rad * 0.1), rad * 0.4, pal.sheenStrength * 0.35, 1.1);
    canvas.drawRect(
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.1, -0.2),
          radius: 1.05,
          colors: [Colors.transparent, pal.dark.withValues(alpha: 0.42)],
          stops: const [0.55, 1],
        ).createShader(r),
    );
    paintGrain(canvas, r, opacity: grain);
    canvas.restore();
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.38),
            Colors.white.withValues(alpha: 0.05),
            Colors.black.withValues(alpha: 0.12),
          ],
        ).createShader(r),
    );
    if (border != null && borderWidth > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(r.deflate(borderWidth / 2), Radius.circular(radius - borderWidth / 2)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = borderWidth
          ..color = border!,
      );
    }
  }

  @override
  bool shouldRepaint(PearlPainter o) =>
      o.pal != pal ||
      o.radius != radius ||
      o.border != border ||
      o.borderWidth != borderWidth ||
      o.shadowAlpha != shadowAlpha;
}

class Pearl extends StatelessWidget {
  const Pearl({
    super.key,
    required this.pal,
    this.radius = 22,
    this.child,
    this.padding = EdgeInsets.zero,
    this.sheenAt = const Alignment(0.35, 0.1),
    this.shadowAlpha = 0.55,
    this.shadowBlur = 22,
    this.shadowY = 10,
    this.border,
    this.borderWidth = 0,
  });

  final Pal pal;
  final double radius;
  final Widget? child;
  final EdgeInsets padding;
  final Alignment sheenAt;
  final double shadowAlpha, shadowBlur, shadowY;
  final Color? border;
  final double borderWidth;

  @override
  Widget build(BuildContext context) => CustomPaint(
    isComplex: true,
    painter: PearlPainter(
      pal,
      radius: radius,
      sheenAt: sheenAt,
      shadowAlpha: shadowAlpha,
      shadowBlur: shadowBlur,
      shadowY: shadowY,
      border: border,
      borderWidth: borderWidth,
    ),
    child: Padding(padding: padding, child: child),
  );
}

/// Sayfa zemini üzerine ince gren (EmuAstro PaperBackground yaklaşımı).
class GrainOverlay extends StatelessWidget {
  const GrainOverlay({super.key, this.opacity = 0.7});
  final double opacity;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(painter: _GrainPainter(opacity), size: Size.infinite),
    ),
  );
}

class _GrainPainter extends CustomPainter {
  _GrainPainter(this.opacity) : super(repaint: Grain.ready);
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) => paintGrain(canvas, Offset.zero & size, opacity: opacity);

  @override
  bool shouldRepaint(_GrainPainter o) => o.opacity != opacity;
}
