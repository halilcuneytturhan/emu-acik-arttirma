import 'dart:math';

import 'package:flutter/material.dart';

import '../core/goal_fx.dart';

/// Kazanınca bir kez oynayan kutlama: mağazadan seçili gol efekti, yoksa konfeti (yaklaşık 3,5 sn), sonra kendini kaldırır.
/// Dokunmayı engellemez; "hareketi azalt" açıksa çizilmez.
class ConfettiRain extends StatefulWidget {
  const ConfettiRain({super.key, this.colors = const [Color(0xFFFFD54A), Color(0xFFE8345E), Color(0xFF38C6F4), Color(0xFF4CD483), Color(0xFFB07CFF), Colors.white]});
  final List<Color> colors;

  @override
  State<ConfettiRain> createState() => _ConfettiRainState();
}

class _ConfettiRainState extends State<ConfettiRain> with SingleTickerProviderStateMixin {
  late final GoalFx _fx = GoalFxStore.selected;
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3500))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox();
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) => _c.isCompleted ? const SizedBox() : CustomPaint(size: Size.infinite, painter: _fx.kind == 'confetti' ? _ConfettiPainter(_c.value, widget.colors) : GoalFxPainter(_fx, _c.value)),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t, this.colors);
  final double t;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size s) {
    final r = Random(5);
    final p = Paint();
    for (var i = 0; i < 90; i++) {
      final delay = r.nextDouble() * 0.35, speed = 1.0 + r.nextDouble() * 0.7;
      final x0 = r.nextDouble(), sway = 10 + r.nextDouble() * 22, spin = 4 + r.nextDouble() * 9;
      final w = 5 + r.nextDouble() * 5, phase = r.nextDouble() * 2 * pi;
      final u = (t - delay) / (1 - delay) * speed;
      if (u <= 0 || u >= 1.1) continue;
      final fade = (1 - t) < 0.2 ? (1 - t) / 0.2 : 1.0;
      p.color = colors[i % colors.length].withValues(alpha: fade);
      canvas.save();
      canvas.translate(x0 * s.width + sin(u * 7 + phase) * sway, u * (s.height + 40) - 20);
      canvas.rotate(phase + u * spin);
      // Dönerken incelip kalınlaşır: kâğıt parçası gibi.
      canvas.scale(1, 0.25 + 0.75 * cos(u * spin * 1.7 + phase).abs());
      i % 4 == 0
          ? canvas.drawCircle(Offset.zero, w * 0.55, p)
          : canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: w, height: w * 1.5), p);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter o) => o.t != t;
}
