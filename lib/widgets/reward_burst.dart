import 'dart:math';

import 'package:flutter/material.dart';
import 'slow_loop.dart';

import '../l10n/lang.dart';
import 'sprites.dart';

/// Ödül alınınca ekranın ortasında çıkan kutlama: dönen ışınlar, büyüyen
/// simge ve "+10 elmas" yazısı. Dokununca ya da 2,2 sn sonra kapanır.
Future<void> showRewardBurst(BuildContext context, {required String sprite, required String text, String? title}) {
  final nav = Navigator.of(context, rootNavigator: true);
  late final RawDialogRoute<void> route;
  route = RawDialogRoute<void>(
    barrierDismissible: true,
    barrierLabel: 'reward',
    barrierColor: const Color(0xB3000000),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (_, _, _) => GestureDetector(
      onTap: () => closeRoute(nav, route),
      child: _Burst(sprite: sprite, text: text, title: title ?? L('ÖDÜL KAZANDIN!')),
    ),
  );
  Future.delayed(const Duration(milliseconds: 2200), () => closeRoute(nav, route));
  return nav.push(route);
}

/// Yalnız [route]'u kapatır. Süre dolunca üstünde başka bir ekran (ör. yeni
/// açılan maç) varsa `pop` onu kapatırdı; o ekrana dokunulmaz.
void closeRoute(NavigatorState nav, Route<void> route) {
  if (!nav.mounted || !route.isActive) return;
  route.isCurrent ? nav.pop() : nav.removeRoute(route);
}

class _Burst extends StatefulWidget {
  const _Burst({required this.sprite, required this.text, required this.title});
  final String sprite, text, title;

  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final _c = SlowLoop(vsync: this, duration: const Duration(seconds: 6));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 520),
        curve: Curves.elasticOut,
        builder: (_, t, child) => Transform.scale(scale: 0.3 + 0.7 * t, child: child),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.title,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 2, color: Color(0xFFFFD86B), shadows: [Shadow(blurRadius: 12, color: Color(0xAAE6A020))]),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: 220,
              height: 220,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _c,
                    builder: (_, _) => Transform.rotate(angle: _c.value * 2 * pi, child: CustomPaint(size: const Size(220, 220), painter: _Rays())),
                  ),
                  Container(
                    width: 120,
                    height: 120,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [Color(0xFFFFF4C8), Color(0x00FFD86B)]),
                    ),
                  ),
                  Sprite(widget.sprite, size: 96, cells: 16),
                ],
              ),
            ),
            Text(widget.text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(blurRadius: 8)])),
          ],
        ),
      ),
    ),
  );
}

class _Rays extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final p = Paint()..color = const Color(0x55FFD86B);
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + cos(a - 0.12) * size.width / 2, c.dy + sin(a - 0.12) * size.height / 2)
        ..lineTo(c.dx + cos(a + 0.12) * size.width / 2, c.dy + sin(a + 0.12) * size.height / 2)
        ..close();
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(_Rays old) => false;
}
