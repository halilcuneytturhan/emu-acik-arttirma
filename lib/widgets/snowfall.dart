import 'dart:math';

import 'package:flutter/material.dart';

import 'slow_loop.dart';

/// Yılbaşı dönemi mi (15 Aralık - 10 Ocak)?
bool isSnowSeason([DateTime? now]) {
  final d = now ?? DateTime.now();
  return (d.month == 12 && d.day >= 15) || (d.month == 1 && d.day <= 10);
}

/// Ana ekranın arkasında hafif kar: yılbaşı döneminde görünür. Saniyede 20
/// kare yeter; telefonda "hareketi azalt" açıksa hiç çizilmez.
class Snowfall extends StatefulWidget {
  const Snowfall({super.key});

  @override
  State<Snowfall> createState() => _SnowfallState();
}

class _SnowfallState extends State<Snowfall> with SingleTickerProviderStateMixin {
  late final SlowLoop _c = SlowLoop(vsync: this, duration: const Duration(seconds: 40), fps: 20);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!isSnowSeason() || MediaQuery.disableAnimationsOf(context)) return const SizedBox();
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(animation: _c, builder: (_, _) => CustomPaint(size: Size.infinite, painter: SnowPainter(_c.value))),
      ),
    );
  }
}

class SnowPainter extends CustomPainter {
  SnowPainter(this.t);

  /// 0..1 döngü; her tane tam sayıda tur attığı için dönüşte sıçrama olmaz.
  final double t;

  @override
  void paint(Canvas canvas, Size s) {
    final r = Random(11);
    final p = Paint();
    for (var i = 0; i < 38; i++) {
      final x0 = r.nextDouble(), y0 = r.nextDouble(), size = 1.2 + r.nextDouble() * 2.4;
      final turns = 2 + r.nextInt(3), sway = 1 + r.nextInt(3);
      final y = (y0 + t * turns) % 1;
      final x = x0 * s.width + sin((t * sway * 4 + x0) * 2 * pi) * 14;
      p.color = Colors.white.withValues(alpha: 0.16 + size * 0.1);
      canvas.drawCircle(Offset(x, y * (s.height + 12) - 6), size, p);
    }
  }

  @override
  bool shouldRepaint(SnowPainter o) => o.t != t;
}
