import 'dart:math';

import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import 'salon.dart';
import 'slow_loop.dart';
import 'turntable.dart' show kaideCiz;

/// Karakter vitrini: tepeden ışık, arkada yavaş dönen ışık huzmeleri ve
/// altta parlayan bir kaide. Karakter düzenleme ve dolap ekranlarında
/// karakteri öne çıkarır.
class CharacterStage extends StatefulWidget {
  const CharacterStage({super.key, required this.child, this.height = 230, this.accent = EmuColors.gold, this.bump});
  final Widget child;

  /// Değişince karakter sevinçle zıplar (yeni parça giyince).
  final Object? bump;
  final double height;
  final Color accent;

  @override
  State<CharacterStage> createState() => _CharacterStageState();
}

class _CharacterStageState extends State<CharacterStage> with TickerProviderStateMixin {
  late final _hop = AnimationController(vsync: this, duration: const Duration(milliseconds: 620));

  @override
  void didUpdateWidget(CharacterStage o) {
    super.didUpdateWidget(o);
    if (o.bump != widget.bump) _hop.forward(from: 0);
  }

  // Yavaş döner: saniyede 15 kare yeter (ısınma ve takılma olmasın).
  late final SlowLoop _c = SlowLoop(vsync: this, duration: const Duration(seconds: 24), fps: 15);

  @override
  void dispose() {
    _c.dispose();
    _hop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: widget.height,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, _) => CustomPaint(painter: _StagePainter(_c.value, widget.accent)),
            ),
          ),
        ),
        Positioned(
          // Ayaklar çizimin dibinden onda bir yukarıda basar.
          bottom: widget.height * (Salon.instance.kaide == null ? .1 : .115),
          child: GestureDetector(
            onTap: () {
              AppSettings.instance.tap();
              _hop.forward(from: 0);
            },
            child: AnimatedBuilder(
              animation: _hop,
              child: widget.child,
              builder: (_, child) {
                final v = _hop.value;
                // Önce çöker, zıplar, inince hafifçe yaylanır.
                final up = v < 0.15 || v > 0.7 ? 0.0 : sin((v - 0.15) / 0.55 * pi);
                final squash = v < 0.15 ? sin(v / 0.15 * pi) * 0.09 : (v > 0.7 ? sin((v - 0.7) / 0.3 * pi) * 0.07 : -up * 0.04);
                return Transform.translate(
                  offset: Offset(0, -up * widget.height * 0.11),
                  child: Transform.scale(alignment: Alignment.bottomCenter, scaleX: 1 + squash, scaleY: 1 - squash, child: child),
                );
              },
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _hop,
              builder: (_, _) => _hop.isAnimating ? CustomPaint(painter: _SparkPainter(_hop.value, widget.accent)) : const SizedBox(),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Zıplayınca çevreye saçılan küçük yıldızlar.
class _SparkPainter extends CustomPainter {
  _SparkPainter(this.t, this.accent);
  final double t;
  final Color accent;

  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height * 0.5);
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6 + 0.2;
      final d = s.height * (0.3 + 0.24 * Curves.easeOut.transform(t) * (i.isEven ? 1 : 0.8));
      final p = c + Offset(cos(a) * d * 1.15, sin(a) * d * 0.9);
      final k = s.height * 0.035 * (1 - t);
      final star = Path()
        ..moveTo(p.dx, p.dy - k)
        ..quadraticBezierTo(p.dx, p.dy, p.dx + k, p.dy)
        ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy + k)
        ..quadraticBezierTo(p.dx, p.dy, p.dx - k, p.dy)
        ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy - k);
      canvas.drawPath(star, Paint()..color = i % 3 == 0 ? Colors.white : accent);
    }
  }

  @override
  bool shouldRepaint(_SparkPainter o) => o.t != t;
}

class _StagePainter extends CustomPainter {
  _StagePainter(this.t, this.accent) : super(repaint: Salon.instance);
  final double t;
  final Color accent;

  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height * 0.5);
    // Arka parıltı
    canvas.drawCircle(
      c,
      s.height * 0.6,
      Paint()
        ..shader = RadialGradient(colors: [accent.withValues(alpha: 0.28), accent.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: c, radius: s.height * 0.6)),
    );
    // Dönen ışık huzmeleri
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(t * 2 * pi);
    for (var k = 0; k < 12; k++) {
      final a = k * pi / 6;
      final p = Path()
        ..moveTo(0, 0)
        ..lineTo(cos(a - 0.08) * s.height, sin(a - 0.08) * s.height)
        ..lineTo(cos(a + 0.08) * s.height, sin(a + 0.08) * s.height)
        ..close();
      canvas.drawPath(
        p,
        Paint()
          ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: 0.09), Colors.white.withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: Offset.zero, radius: s.height)),
      );
    }
    canvas.restore();
    // Kaide
    if (kaideCiz(canvas, Offset(s.width / 2, s.height * .8), s.height * .36, accent, 0)) return;
    final base = Offset(s.width / 2, s.height * 0.9);
    final top = Rect.fromCenter(center: base, width: s.height * 0.95, height: s.height * 0.16);
    final side = Rect.fromLTWH(top.left, base.dy, top.width, s.height * 0.07);
    canvas.drawRect(side, Paint()..color = const Color(0xFF241C38));
    canvas.drawOval(top.shift(Offset(0, side.height)), Paint()..color = const Color(0xFF1A1428));
    canvas.drawRect(side, Paint()
      ..shader = LinearGradient(colors: [const Color(0xFF3A2E5A), const Color(0xFF241C38)], begin: Alignment.topCenter, end: Alignment.bottomCenter)
          .createShader(side));
    // Işık lekesi tablanın biçiminde yayılır (daire kalınca ortada koyu bir top gibi duruyordu);
    // çok koyu karakterde bile taban altın kalır.
    final glow = Color.lerp(accent, const Color(0xFFD9A92E), 0.6)!;
    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.scale(1, top.height / top.width);
    final disc = Rect.fromCircle(center: Offset.zero, radius: top.width / 2);
    canvas.drawOval(
      disc,
      Paint()
        ..shader = RadialGradient(colors: [Color.lerp(glow, Colors.white, 0.35)!, glow, const Color(0xFF6A4A10)], stops: const [0, 0.55, 1])
            .createShader(disc),
    );
    canvas.restore();
    canvas.drawOval(top.deflate(top.height * 0.18), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white.withValues(alpha: 0.45));
  }

  @override
  bool shouldRepaint(_StagePainter o) => o.t != t || o.accent != accent;
}

/// Altın kenarlı koyu panel (bölümler için).
class PremiumPanel extends StatelessWidget {
  const PremiumPanel({super.key, required this.title, required this.child, this.trailing});
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [Color(0xFF221B33), Color(0xFF15111F)], begin: Alignment.topLeft, end: Alignment.bottomRight),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: const Color(0x66F2C14E), width: 1.5),
      boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 4))],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(width: 4, height: 14, color: EmuColors.gold),
            const SizedBox(width: 8),
            Expanded(child: Text(title.toUpperCase(), style: const TextStyle(fontSize: 13, letterSpacing: 1.2, color: EmuColors.gold))),
            ?trailing,
          ],
        ),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );
}
