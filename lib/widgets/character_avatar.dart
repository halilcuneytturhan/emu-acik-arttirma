import 'dart:math';

import 'package:flutter/material.dart';

import '../app/fonts.dart';
import '../core/wallet.dart';

/// Yuvarlak, tatlı karakter: büyük gözler, pembe yanaklar, türüne göre
/// kulak/aksesuar. Tamamen vektörel çizilir.
class CharacterAvatar extends StatelessWidget {
  const CharacterAvatar(this.character, {super.key, this.size = 64, this.locked = false});
  final EmuCharacter character;
  final double size;
  final bool locked;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(size: Size.square(size), painter: _CharPainter(character, locked)),
      );
}

class _CharPainter extends CustomPainter {
  _CharPainter(this.c, this.locked);
  final EmuCharacter c;
  final bool locked;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final body = locked ? const Color(0xFF3A3742) : Color(c.body);
    final belly = locked ? const Color(0xFF4A4752) : Color(c.belly);
    final dark = Color.lerp(body, Colors.black, 0.35)!;
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.035
      ..color = Color.lerp(body, Colors.black, 0.55)!;
    final fill = Paint()..color = body;
    final center = Offset(w / 2, w * 0.58);
    final r = w * 0.36;

    // Gölge
    canvas.drawOval(Rect.fromCenter(center: Offset(w / 2, w * 0.95), width: w * 0.6, height: w * 0.08),
        Paint()..color = const Color(0x40000000));

    // Kulak / aksesuar (gövdenin arkası)
    void ear(Path p) {
      canvas.drawPath(p, fill);
      canvas.drawPath(p, outline);
    }

    switch (c.kind) {
      case 'cat':
        for (final sx in [-1.0, 1.0]) {
          ear(Path()
            ..moveTo(w / 2 + sx * r * 0.85, center.dy - r * 0.45)
            ..lineTo(w / 2 + sx * r * 0.8, center.dy - r * 1.25)
            ..lineTo(w / 2 + sx * r * 0.2, center.dy - r * 0.85)
            ..close());
        }
      case 'bear':
        for (final sx in [-1.0, 1.0]) {
          final o = Offset(w / 2 + sx * r * 0.72, center.dy - r * 0.8);
          canvas.drawCircle(o, r * 0.32, fill);
          canvas.drawCircle(o, r * 0.32, outline);
          canvas.drawCircle(o, r * 0.16, Paint()..color = belly);
        }
      case 'bunny':
        for (final sx in [-1.0, 1.0]) {
          final rect = Rect.fromCenter(
              center: Offset(w / 2 + sx * r * 0.4, center.dy - r * 1.25), width: r * 0.42, height: r * 1.1);
          canvas.drawOval(rect, fill);
          canvas.drawOval(rect, outline);
          canvas.drawOval(rect.deflate(r * 0.1), Paint()..color = const Color(0xFFFFC2D1));
        }
      case 'frog':
        for (final sx in [-1.0, 1.0]) {
          final o = Offset(w / 2 + sx * r * 0.5, center.dy - r * 0.85);
          canvas.drawCircle(o, r * 0.34, fill);
          canvas.drawCircle(o, r * 0.34, outline);
        }
      case 'chick':
        final tuft = Path()
          ..moveTo(w / 2, center.dy - r * 0.95)
          ..quadraticBezierTo(w / 2 - r * 0.3, center.dy - r * 1.45, w / 2 - r * 0.05, center.dy - r * 1.35)
          ..quadraticBezierTo(w / 2 + r * 0.1, center.dy - r * 1.6, w / 2 + r * 0.2, center.dy - r * 1.0);
        ear(tuft);
      case 'alien':
        for (final sx in [-1.0, 1.0]) {
          final top = Offset(w / 2 + sx * r * 0.55, center.dy - r * 1.35);
          canvas.drawLine(Offset(w / 2 + sx * r * 0.3, center.dy - r * 0.8), top, outline);
          canvas.drawCircle(top, r * 0.13, Paint()..color = const Color(0xFFFF7AB6));
        }
      case 'robot':
        final top = Offset(w / 2, center.dy - r * 1.4);
        canvas.drawLine(Offset(w / 2, center.dy - r * 0.9), top, outline);
        canvas.drawCircle(top, r * 0.14, Paint()..color = const Color(0xFFFF5A5A));
      case 'roket':
        final fin = Path()
          ..moveTo(w / 2 - r * 0.35, center.dy - r * 0.85)
          ..lineTo(w / 2, center.dy - r * 1.5)
          ..lineTo(w / 2 + r * 0.35, center.dy - r * 0.85)
          ..close();
        canvas.drawPath(fin, Paint()..color = const Color(0xFFFF6B6B));
        canvas.drawPath(fin, outline);
    }

    // Gövde (hafif yayvan, sevimli damla)
    final bodyRect = Rect.fromCenter(center: center, width: r * 2.1, height: r * 1.95);
    canvas.drawOval(
      bodyRect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.5),
          radius: 0.9,
          colors: [Color.lerp(body, Colors.white, 0.35)!, body, dark],
          stops: const [0, 0.6, 1],
        ).createShader(bodyRect),
    );
    canvas.drawOval(bodyRect, outline);
    // Karın
    canvas.drawOval(
        Rect.fromCenter(center: center + Offset(0, r * 0.45), width: r * 1.2, height: r * 0.85), Paint()..color = belly);

    if (locked) {
      final tp = TextPainter(
        text: TextSpan(text: '?', style: TextStyle(fontSize: r, fontWeight: FontWeight.w900, color: const Color(0xFF8A8792), fontFamily: AppFonts.family)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2 + r * 0.2));
      return;
    }

    // Gözler
    final eyeY = center.dy - r * 0.18;
    for (final sx in [-1.0, 1.0]) {
      final e = Offset(w / 2 + sx * r * 0.42, eyeY);
      if (c.kind == 'robot') {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: e, width: r * 0.36, height: r * 0.3), Radius.circular(r * 0.06)),
            Paint()..color = const Color(0xFF1C2B3A));
        canvas.drawCircle(e, r * 0.08, Paint()..color = const Color(0xFF6CF0FF));
        continue;
      }
      canvas.drawOval(Rect.fromCenter(center: e, width: r * 0.3, height: r * 0.38), Paint()..color = const Color(0xFF1E1A24));
      canvas.drawCircle(e + Offset(-r * 0.05, -r * 0.08), r * 0.075, Paint()..color = Colors.white);
      canvas.drawCircle(e + Offset(r * 0.06, r * 0.07), r * 0.035, Paint()..color = Colors.white);
    }
    // Yanaklar
    for (final sx in [-1.0, 1.0]) {
      canvas.drawOval(
          Rect.fromCenter(center: Offset(w / 2 + sx * r * 0.72, eyeY + r * 0.32), width: r * 0.3, height: r * 0.17),
          Paint()..color = const Color(0x66FF6F91));
    }
    // Ağız
    final mouthY = eyeY + r * 0.32;
    if (c.kind == 'chick') {
      final beak = Path()
        ..moveTo(w / 2 - r * 0.14, mouthY - r * 0.04)
        ..lineTo(w / 2 + r * 0.14, mouthY - r * 0.04)
        ..lineTo(w / 2, mouthY + r * 0.14)
        ..close();
      canvas.drawPath(beak, Paint()..color = const Color(0xFFFF9A3C));
    } else {
      final m = Path()
        ..moveTo(w / 2 - r * 0.14, mouthY)
        ..quadraticBezierTo(w / 2 - r * 0.07, mouthY + r * 0.12, w / 2, mouthY)
        ..quadraticBezierTo(w / 2 + r * 0.07, mouthY + r * 0.12, w / 2 + r * 0.14, mouthY);
      canvas.drawPath(
          m,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = w * 0.028
            ..color = const Color(0xFF1E1A24));
    }

    // Taç (Efsane)
    if (c.kind == 'crown') {
      final top = center.dy - r * 0.95;
      final crown = Path()..moveTo(w / 2 - r * 0.5, top);
      for (var k = 0; k <= 4; k++) {
        final x = w / 2 - r * 0.5 + k * r * 0.25;
        crown.lineTo(x, top - (k.isEven ? r * 0.45 : r * 0.2));
      }
      crown
        ..lineTo(w / 2 + r * 0.5, top)
        ..close();
      canvas.drawPath(crown, Paint()..color = const Color(0xFFFFD447));
      canvas.drawPath(crown, outline);
      canvas.drawCircle(Offset(w / 2, top - r * 0.12), r * 0.07, Paint()..color = const Color(0xFFE5484D));
    }
    // Gece: küçük yıldız parıltıları
    if (c.id == 'gece') {
      final star = Paint()..color = const Color(0xFFFFF2B0);
      for (final o in [Offset(-0.7, -0.9), Offset(0.8, -0.6), Offset(0.55, 0.75)]) {
        final p = Offset(w / 2 + o.dx * r, center.dy + o.dy * r);
        for (var k = 0; k < 4; k++) {
          final a = k * pi / 2;
          canvas.drawLine(p, p + Offset(cos(a), sin(a)) * r * 0.1, star..strokeWidth = w * 0.02);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_CharPainter o) => o.c != c || o.locked != locked;
}
