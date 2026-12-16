import '../l10n/lang.dart';
import 'dart:math';

import 'package:flutter/material.dart';
import 'slow_loop.dart';

/// Yarım kalan maçtan tamamen ayrılma: ekranda dalgalanan beyaz bayrak kalkar.
Future<void> showWhiteFlag(BuildContext context) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    opaque: false,
    barrierDismissible: false,
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (_, _, _) => const _WhiteFlagScreen(),
    transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
  ),
);

class _WhiteFlagScreen extends StatefulWidget {
  const _WhiteFlagScreen();

  @override
  State<_WhiteFlagScreen> createState() => _WhiteFlagScreenState();
}

class _WhiteFlagScreenState extends State<_WhiteFlagScreen> with TickerProviderStateMixin {
  late final _raise = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  late final _wave = SlowLoop(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 2300), () {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  void dispose() {
    _raise.dispose();
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => Navigator.of(context).pop(),
    child: Material(
      color: const Color(0xD90E0D12),
      child: Center(
        child: AnimatedBuilder(
          animation: Listenable.merge([_raise, _wave]),
          builder: (_, _) {
            final up = Curves.easeOutBack.transform(_raise.value);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 220,
                  height: 260,
                  child: CustomPaint(
                    painter: _FlagPainter(raise: up, wave: _wave.value),
                  ),
                ),
                const SizedBox(height: 18),
                Opacity(
                  opacity: _raise.value,
                  child: Column(
                    children: [
                      Text(
                        L('Beyaz bayrak çekildi'),
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                      SizedBox(height: 6),
                      Text(L('Yarım kalan maçtan ayrıldın.'), style: TextStyle(fontSize: 15, color: Color(0xB3FFFFFF))),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

class _FlagPainter extends CustomPainter {
  _FlagPainter({required this.raise, required this.wave});
  final double raise;
  final double wave;

  @override
  void paint(Canvas canvas, Size size) {
    final poleX = size.width * 0.28;
    final bottom = size.height;
    final topFinal = size.height * 0.05;
    final top = bottom - (bottom - topFinal) * raise.clamp(0.0, 1.1);
    // Direk
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(poleX - 4, top, poleX + 4, bottom), const Radius.circular(4)),
      Paint()..color = const Color(0xFFB98A4A),
    );
    canvas.drawCircle(Offset(poleX, top - 4), 7, Paint()..color = const Color(0xFFE6B53A));
    // Dalgalanan bayrak
    const fw = 130.0, fh = 86.0;
    final phase = wave * 2 * pi;
    Offset pt(double u, double v) {
      final amp = 9.0 * u;
      return Offset(poleX + 4 + u * fw, top + 6 + v * fh + sin(phase + u * 5) * amp);
    }

    final path = Path()..moveTo(pt(0, 0).dx, pt(0, 0).dy);
    for (var i = 1; i <= 20; i++) {
      final p = pt(i / 20, 0);
      path.lineTo(p.dx, p.dy);
    }
    for (var i = 20; i >= 0; i--) {
      final p = pt(i / 20, 1);
      path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawShadow(path, Colors.black, 6, false);
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          colors: [Colors.white, const Color(0xFFE9E9EF), Colors.white, const Color(0xFFDCDCE4)],
          stops: const [0, .35, .65, 1],
        ).createShader(Rect.fromLTWH(poleX, top, fw, fh + 20)),
    );
  }

  @override
  bool shouldRepaint(_FlagPainter old) => old.raise != raise || old.wave != wave;
}
