import 'dart:math';

import 'package:flutter/material.dart';

import '../core/outfit.dart';

/// Karakterin kolları ve giydiği parçalar. Ölçüler gövde yarıçapına ([r]) göre
/// hesaplanır; her boyutta aynı oranda görünür.
class OutfitPainter {
  OutfitPainter(this.canvas, this.c0, this.r, this.line, this.t);
  final Canvas canvas;
  final Offset c0;
  final double r;
  final Color line;
  final double t;

  Paint _f(Color c) => Paint()..color = c;
  Paint _o([double k = 0.1]) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = r * k
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..color = line;

  /// Hacim veren dikey geçiş: üstte açık, altta koyu.
  Paint _shade(Color c, Path p) => Paint()
    ..shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color.lerp(c, Colors.white, 0.22)!, c, Color.lerp(c, Colors.black, 0.22)!],
    ).createShader(p.getBounds());

  /// Elin merkezi (k = -1 sol, 1 sağ).
  Offset hand(double k) => _hand(c0, r, k);

  static Offset _hand(Offset c0, double r, double k) => c0 + Offset(k * r * 1.5, r * 0.98);

  static Offset _shoulder(Offset c0, double r, double k) => c0 + Offset(k * r * 0.86, r * 0.02);

  /// Kolun dış hattı: gövdenin içinden başlar, yana ve aşağı iner, ucu
  /// yuvarlak. Gövdeyle birleştirilip tek parça çizilir; omuzda dikiş olmaz.
  static Path armPath(Offset c0, double r, double k) {
    final sh = _shoulder(c0, r, k);
    final h = _hand(c0, r, k);
    final d = h - sh;
    final len = d.distance;
    final w0 = r * 0.21, w1 = r * 0.21; // düz, insan kolu gibi
    final local = Path()
      ..moveTo(-w0, 0)
      ..arcToPoint(Offset(w0, 0), radius: Radius.circular(w0))
      ..lineTo(w1, len)
      ..arcToPoint(Offset(-w1, len), radius: Radius.circular(w1))
      ..close();
    final a = atan2(d.dy, d.dx) - pi / 2;
    final m = Matrix4.identity()
      ..translateByDouble(sh.dx, sh.dy, 0, 1)
      ..rotateZ(a);
    return local.transform(m.storage);
  }

  /// Kolun gövdeye bakan iç kenarı: kolun alt yarısında ince bir çizgi
  /// (kolun gövdeden ayrıldığını belli eder).
  void armCrease() {}


  /// Çıplak ayak: gövdenin altından çıkan kısa, tombul bacak.
  void foot(Rect f, double k, Color body) {
    final col = Color.lerp(body, Colors.black, 0.1)!;
    final leg = RRect.fromRectAndCorners(
      Rect.fromLTRB(f.center.dx - f.width * 0.36, f.top - f.height * 0.9, f.center.dx + f.width * 0.36, f.bottom),
      bottomLeft: Radius.circular(f.width * 0.3), bottomRight: Radius.circular(f.width * 0.3),
      topLeft: Radius.circular(f.width * 0.1), topRight: Radius.circular(f.width * 0.1),
    );
    canvas.drawRRect(leg, Paint()
      ..shader = LinearGradient(colors: [Color.lerp(body, Colors.white, 0.15)!, col, Color.lerp(body, Colors.black, 0.25)!], stops: const [0, 0.5, 1])
          .createShader(leg.outerRect));
    // Taban yastığı ve parmak çizgileri
    final pad = Rect.fromCenter(center: Offset(leg.center.dx, leg.bottom - f.height * 0.18), width: leg.width * 0.62, height: f.height * 0.22);
    canvas.drawOval(pad, _f(Color.lerp(body, Colors.white, 0.35)!.withValues(alpha: 0.7)));
    for (final x in [-0.17, 0.17]) {
      canvas.drawLine(Offset(leg.center.dx + x * leg.width, leg.bottom - f.height * 0.02), Offset(leg.center.dx + x * leg.width, leg.bottom - f.height * 0.2), _o(0.04));
    }
    canvas.drawRRect(leg, _o(0.08));
  }

  /// El ucu detayı: parmak çizgileri ve parlama (kolun uç noktasında).
  void handDetail(Color body) {
    for (final k in [-1.0, 1.0]) {
      final h = hand(k);
      final d = h - _shoulder(c0, r, k);
      final u = d / d.distance;
      final n = Offset(-u.dy, u.dx);
      final tip = h + u * (r * 0.21);
      for (final s in [-0.08, 0.08]) {
        canvas.drawLine(tip + n * (r * s) - u * (r * 0.02), tip + n * (r * s) - u * (r * 0.13), _o(0.04));
      }
      canvas.drawCircle(h - n * (r * 0.08 * k) - u * (r * 0.05), r * 0.05, _f(Colors.white.withValues(alpha: 0.3)));
    }
  }

  /// Kesik çizgi (dikiş).
  void stitch(Path p, Color col, [double k = 0.025]) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * k
      ..strokeCap = StrokeCap.round
      ..color = col;
    for (final m in p.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += r * 0.1) {
        canvas.drawPath(m.extractPath(d, min(d + r * 0.05, m.length)), paint);
      }
    }
  }

  // ---------------- Ayakkabı ----------------
  /// [f]: ayağın kapladığı dikdörtgen, [k]: hangi ayak.
  void shoe(OutfitItem i, Rect f, double k) {
    final col = Color(i.color), acc = Color(i.accent);
    final h = f.height;
    // Bütün ayakkabılar aynı boyda; modeller yalnız desenle ayrılır.
    final upper = Rect.fromLTRB(f.left, f.top - h * 0.2, f.right, f.bottom - h * 0.14);
    final upperR = RRect.fromRectAndCorners(upper,
        topLeft: Radius.circular(h * 0.6), topRight: Radius.circular(h * 0.6),
        bottomLeft: Radius.circular(h * 0.2), bottomRight: Radius.circular(h * 0.2));
    final sole = RRect.fromRectAndRadius(Rect.fromLTRB(f.left - h * 0.08, f.bottom - h * 0.34, f.right + h * 0.08, f.bottom + h * 0.08), Radius.circular(h * 0.2));
    final soleCol = switch (i.style) {
      'check' || 'star' => const Color(0xFFF4EBD8),
      'high' => const Color(0xFFF7F7F7),
      'boot' => const Color(0xFF3A2414),
      _ => const Color(0xFFFFFFFF),
    };
    // Gölge
    canvas.drawOval(Rect.fromCenter(center: Offset(f.center.dx, f.bottom + h * 0.1), width: f.width * 1.1, height: h * 0.22), _f(const Color(0x33000000)));
    canvas.drawRRect(upperR, _f(col));
    canvas.save();
    canvas.clipRRect(upperR);
    // Burun kapağı (açık ton)
    canvas.drawOval(Rect.fromCenter(center: Offset(f.center.dx, upper.bottom), width: f.width * 0.9, height: h * 0.55), _f(Color.lerp(col, Colors.white, 0.18)!));
    switch (i.style) {
      case 'wing': // yandan kıvrılan kanat çizgisi
        final p = Path()
          ..moveTo(f.left + f.width * 0.12, f.bottom - h * 0.32)
          ..quadraticBezierTo(f.center.dx, f.bottom - h * 0.05, f.right - f.width * 0.05, f.top - h * 0.05)
          ..quadraticBezierTo(f.center.dx + f.width * 0.05, f.bottom - h * 0.36, f.left + f.width * 0.12, f.bottom - h * 0.32);
        canvas.drawPath(p, _f(acc));
      case 'star': // yıldız yaması, altın topuk, eskitme lekeleri
        canvas.drawRect(Rect.fromLTWH(k < 0 ? upper.right - f.width * 0.2 : upper.left, upper.top, f.width * 0.2, upper.height), _f(acc));
        _star(canvas, Offset(f.center.dx + k * f.width * 0.06, upper.center.dy + h * 0.04), h * 0.3, acc);
        for (final d in [const Offset(-0.3, -0.05), const Offset(0.22, 0.2), const Offset(0.05, -0.3)]) {
          canvas.drawCircle(upper.center + Offset(d.dx * f.width, d.dy * h), h * 0.07, _f(const Color(0x44776655)));
        }
      case 'stripe': // iki çapraz şerit
        for (var s = 0; s < 2; s++) {
          final x = f.center.dx + (s - 0.5) * f.width * 0.24;
          canvas.drawLine(Offset(x - f.width * 0.1, upper.bottom), Offset(x + f.width * 0.08, upper.top), Paint()
            ..strokeWidth = f.width * 0.09
            ..color = acc);
        }
        // Topuk etiketi
        canvas.drawRect(Rect.fromLTWH(k < 0 ? upper.right - f.width * 0.12 : upper.left, upper.top, f.width * 0.12, upper.height), _f(acc));
      case 'check': // dama deseni (yanlarda), düz burun
        const n = 5;
        final cw = f.width / n;
        for (var a = 0; a < n; a++) {
          for (var b = 0; b < 3; b++) {
            if ((a + b).isEven) canvas.drawRect(Rect.fromLTWH(f.left + a * cw, upper.top + b * cw, cw, cw), _f(acc));
          }
        }
      case 'boot': // bot: dikişli burun, bilekte kıvrık yaka
        canvas.drawRect(Rect.fromLTRB(f.left, upper.top, f.right, upper.top + h * 0.25), _f(acc));
        canvas.drawArc(Rect.fromCenter(center: Offset(f.center.dx, upper.bottom), width: f.width * 0.8, height: h * 0.7), pi, pi, false,
            _o(0.025)..color = Color.lerp(col, Colors.white, 0.35)!);
      case 'light': // ışıklı: yanda neon şimşek
        canvas.drawPath(
          Path()
            ..moveTo(f.left + f.width * 0.1, upper.center.dy + h * 0.1)
            ..lineTo(f.center.dx - f.width * 0.12, upper.center.dy + h * 0.32)
            ..lineTo(f.center.dx + f.width * 0.1, upper.center.dy + h * 0.02)
            ..lineTo(f.right - f.width * 0.06, upper.center.dy + h * 0.26),
          _o(0.07)..color = acc,
        );
      case 'skate': // paten: renkli yaka ve kayış
        canvas.drawRect(Rect.fromLTRB(f.left, upper.top, f.right, upper.top + h * 0.22), _f(acc));
        canvas.drawRect(Rect.fromLTRB(f.left, upper.center.dy + h * 0.1, f.right, upper.center.dy + h * 0.26), _f(acc));
      case 'cleat': // krampon: iki ince şerit
        for (final x in [-0.3, 0.3]) {
          canvas.drawLine(Offset(f.center.dx + x * f.width - f.width * 0.06, upper.bottom), Offset(f.center.dx + x * f.width + f.width * 0.06, upper.top), Paint()
            ..strokeWidth = f.width * 0.08
            ..color = acc);
        }
      case 'rain': // çizme: parlak lastik, koyu ağız
        canvas.drawRect(Rect.fromLTRB(f.left, upper.top, f.right, upper.top + h * 0.2), _f(acc));
        canvas.drawLine(Offset(f.left + f.width * 0.2, upper.top + h * 0.4), Offset(f.left + f.width * 0.2, upper.center.dy + h * 0.22), _o(0.05)..color = Colors.white70);
      case 'flame': // burundan yükselen alevler
        for (final (g, cc) in [(1.0, acc), (0.6, const Color(0xFFFFD84A))]) {
          final fl = Path()..moveTo(f.left, upper.bottom);
          for (var q = 0; q < 4; q++) {
            final x0 = f.left + f.width * q / 4;
            fl
              ..lineTo(x0 + f.width * 0.13, upper.bottom - upper.height * (q.isEven ? 0.85 : 0.6) * g)
              ..lineTo(x0 + f.width * 0.25, upper.bottom - upper.height * 0.25 * g);
          }
          canvas.drawPath(fl..lineTo(f.right, upper.bottom)..close(), _f(cc));
        }
      case 'high': // bilekli: beyaz burun, bilek yuvarlağı
        canvas.drawRect(Rect.fromLTRB(f.left, f.bottom - h * 0.58, f.right, f.bottom), _f(acc));
        canvas.drawCircle(Offset(k < 0 ? upper.right - f.width * 0.2 : upper.left + f.width * 0.2, upper.top + upper.height * 0.32), h * 0.15, _f(acc));
        canvas.drawCircle(Offset(k < 0 ? upper.right - f.width * 0.2 : upper.left + f.width * 0.2, upper.top + upper.height * 0.32), h * 0.15, _o(0.03));
    }
    // Bağcıklar: dilin üstünde çapraz çizgiler
    if (!const {'check', 'boot', 'rain', 'bunny', 'flame'}.contains(i.style)) {
      final lx = f.center.dx, top = upper.top + h * 0.12;
      final lace = Paint()
        ..strokeWidth = r * 0.035
        ..strokeCap = StrokeCap.round
        ..color = i.style == 'high' ? const Color(0xFFF7F7F7) : const Color(0xFFFFFFFF);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(lx, top + h * 0.2), width: f.width * 0.32, height: h * 0.5), Radius.circular(h * 0.1)), _f(Color.lerp(col, Colors.black, 0.15)!));
      for (var q = 0; q < 3; q++) {
        final y = top + h * (0.04 + q * 0.15);
        canvas.drawLine(Offset(lx - f.width * 0.13, y), Offset(lx + f.width * 0.13, y + h * 0.06), lace);
      }
    }
    canvas.restore();
    // Yaka dikişi
    stitch(Path()
      ..moveTo(upper.left + h * 0.2, upper.top + h * 0.22)
      ..quadraticBezierTo(upper.center.dx, upper.top + h * 0.05, upper.right - h * 0.2, upper.top + h * 0.22), Color.lerp(col, Colors.black, 0.3)!, 0.018);
    canvas.drawRRect(upperR, _o(0.07));
    // Taban: şeritli
    canvas.drawRRect(sole, _f(soleCol));
    canvas.drawLine(Offset(sole.left + h * 0.12, sole.center.dy + h * 0.02), Offset(sole.right - h * 0.12, sole.center.dy + h * 0.02), Paint()
      ..strokeWidth = r * 0.025
      ..color = i.style == 'high' ? const Color(0xFFC8283A) : const Color(0x33000000));
    canvas.drawRRect(sole, _o(0.06));
    switch (i.style) {
      case 'light': // taban ışıkları sırayla yanar
        for (var q = 0; q < 5; q++) {
          final on = 0.45 + 0.55 * (0.5 + 0.5 * sin(t * 2 * pi * 2 + q * 1.2));
          canvas.drawCircle(Offset(sole.left + sole.width * (q + 0.5) / 5, sole.center.dy), h * 0.09, _f(Color.lerp(const Color(0xFF20222E), acc, on)!));
        }
      case 'skate':
        for (final x in [-0.3, 0.3]) {
          final wh = Offset(f.center.dx + x * f.width, sole.bottom + h * 0.06);
          canvas.drawCircle(wh, h * 0.17, _f(acc));
          canvas.drawCircle(wh, h * 0.17, _o(0.05));
          canvas.drawCircle(wh, h * 0.05, _f(Colors.white));
        }
      case 'cleat':
        for (final x in [-0.34, 0.0, 0.34]) {
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(f.center.dx + x * f.width, sole.bottom + h * 0.04), width: h * 0.16, height: h * 0.16), Radius.circular(h * 0.04)), _f(acc));
        }
      case 'bunny': // kulaklar ve yüz
        for (final e in [-1.0, 1.0]) {
          final ear = Rect.fromCenter(center: Offset(f.center.dx + e * f.width * 0.2, upper.top - h * 0.12), width: f.width * 0.2, height: h * 0.72);
          canvas.drawOval(ear, _f(col));
          canvas.drawOval(ear.deflate(ear.width * 0.28), _f(acc));
          canvas.drawOval(ear, _o(0.05));
          canvas.drawCircle(Offset(f.center.dx + e * f.width * 0.17, upper.center.dy), h * 0.07, _f(const Color(0xFF2A1A24)));
        }
        canvas.drawCircle(Offset(f.center.dx, upper.center.dy + h * 0.14), h * 0.06, _f(acc));
    }
  }

  void _flower(Offset p, double s, Color petal, Color mid) {
    for (var k = 0; k < 5; k++) {
      final a = -pi / 2 + k * 2 * pi / 5;
      canvas.drawCircle(p + Offset(cos(a), sin(a)) * s * 0.6, s * 0.48, _f(petal));
    }
    canvas.drawCircle(p, s * 0.38, _f(mid));
  }

  // ---------------- Kolye ----------------
  void necklace(OutfitItem i) {
    final col = Color(i.color), acc = Color(i.accent);
    // Boynun iki yanından inen U: üstte gövde kenarına yakın, altta göğüste.
    final a = c0 + Offset(-r * 0.9, r * 0.28), b = c0 + Offset(r * 0.9, r * 0.28);
    final bottom = c0.dy + r * 0.98;
    final c1 = Offset(a.dx + r * 0.08, bottom), c2 = Offset(b.dx - r * 0.08, bottom);
    Offset at(double u) {
      final v = 1 - u;
      return a * (v * v * v) + c1 * (3 * v * v * u) + c2 * (3 * v * u * u) + b * (u * u * u);
    }

    final path = Path()
      ..moveTo(a.dx, a.dy)
      ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, b.dx, b.dy);
    switch (i.style) {
      case 'scarf': // çizgili atkı: boyunda sargı, önde sarkan uç
        final wrap = Path()
          ..moveTo(c0.dx - r * 1.0, c0.dy + r * 0.3)
          ..quadraticBezierTo(c0.dx, c0.dy + r * 0.82, c0.dx + r * 1.0, c0.dy + r * 0.3)
          ..lineTo(c0.dx + r * 1.04, c0.dy + r * 0.56)
          ..quadraticBezierTo(c0.dx, c0.dy + r * 1.12, c0.dx - r * 1.04, c0.dy + r * 0.56)
          ..close();
        final tail = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(c0.dx + r * 0.22, c0.dy + r * 0.72, r * 0.34, r * 0.6), Radius.circular(r * 0.05)));
        for (final (shape, vertical) in [(tail, false), (wrap, true)]) {
          canvas.drawPath(shape, _f(col));
          canvas.save();
          canvas.clipPath(shape);
          final bb = shape.getBounds();
          if (vertical) {
            for (var x = bb.left + r * 0.12; x < bb.right; x += r * 0.4) {
              canvas.drawRect(Rect.fromLTWH(x, bb.top, r * 0.18, bb.height), _f(acc));
            }
          } else {
            for (var y = bb.top + r * 0.26; y < bb.bottom; y += r * 0.2) {
              canvas.drawRect(Rect.fromLTWH(bb.left, y, bb.width, r * 0.1), _f(acc));
            }
          }
          canvas.restore();
          canvas.drawPath(shape, _o(0.05));
        }
        return;
      case 'bandana': // üçgen fular, puantiyeli
        final tri = Path()
          ..moveTo(c0.dx - r * 0.98, c0.dy + r * 0.32)
          ..quadraticBezierTo(c0.dx, c0.dy + r * 0.62, c0.dx + r * 0.98, c0.dy + r * 0.32)
          ..quadraticBezierTo(c0.dx + r * 0.5, c0.dy + r * 0.9, c0.dx, c0.dy + r * 1.12)
          ..quadraticBezierTo(c0.dx - r * 0.5, c0.dy + r * 0.9, c0.dx - r * 0.98, c0.dy + r * 0.32)
          ..close();
        canvas.drawPath(tri, _f(col));
        for (final d in const [Offset(-0.55, 0.62), Offset(-0.2, 0.66), Offset(0.2, 0.66), Offset(0.55, 0.62), Offset(-0.3, 0.84), Offset(0, 0.88), Offset(0.3, 0.84), Offset(0, 1.02)]) {
          canvas.drawCircle(c0 + d * r, r * 0.04, _f(acc));
        }
        canvas.drawPath(tri, _o(0.05));
        return;
      case 'tie':
        final m = c0 + Offset(0, r * 0.5);
        final body = Path()..addPolygon([m + Offset(-r * 0.08, r * 0.1), m + Offset(r * 0.08, r * 0.1), m + Offset(r * 0.18, r * 0.62), m + Offset(0, r * 0.8), m + Offset(-r * 0.18, r * 0.62)], true);
        canvas.drawPath(body, _f(col));
        canvas.save();
        canvas.clipPath(body);
        for (var q = 0; q < 5; q++) {
          canvas.drawLine(m + Offset(-r * 0.25, r * (0.3 + q * 0.16)), m + Offset(r * 0.25, r * (0.12 + q * 0.16)), _o(0.04)..color = acc);
        }
        canvas.restore();
        canvas.drawPath(body, _o(0.045));
        final knot = Path()..addPolygon([m + Offset(-r * 0.14, -r * 0.06), m + Offset(r * 0.14, -r * 0.06), m + Offset(r * 0.08, r * 0.12), m + Offset(-r * 0.08, r * 0.12)], true);
        canvas.drawPath(knot, _f(Color.lerp(col, Colors.black, 0.15)!));
        canvas.drawPath(knot, _o(0.045));
        return;
      case 'lei':
        for (var k = 0; k <= 11; k++) {
          _flower(at(k / 11), r * 0.13, [col, const Color(0xFFFF8FB8), Colors.white][k % 3], acc);
        }
        return;
      case 'heart' || 'gem': // ince zincir, ucunda taş
        canvas.drawPath(path, _o(0.045)..color = acc);
        final m = at(0.5) + Offset(0, r * 0.17);
        final shape = i.style == 'heart' ? _heart(m, r * 0.24) : (Path()..addPolygon([m + Offset(-r * 0.13, -r * 0.15), m + Offset(r * 0.13, -r * 0.15), m + Offset(r * 0.23, -r * 0.03), m + Offset(0, r * 0.22), m + Offset(-r * 0.23, -r * 0.03)], true));
        canvas.drawPath(shape, _f(col));
        if (i.style == 'gem') {
          final cut = _o(0.02)..color = Colors.white;
          canvas.drawLine(m + Offset(-r * 0.23, -r * 0.03), m + Offset(r * 0.23, -r * 0.03), cut);
          canvas.drawLine(m + Offset(-r * 0.08, -r * 0.03), m + Offset(0, r * 0.22), cut);
          canvas.drawLine(m + Offset(r * 0.08, -r * 0.03), m + Offset(0, r * 0.22), cut);
        }
        canvas.drawPath(shape, _o(0.04));
        canvas.drawCircle(m + Offset(-r * 0.08, -r * 0.08), r * 0.035, _f(Colors.white));
        return;
    }
    // Arkadan gelen kısım: uçlarda gövdeye giren gölgeli kısa parça
    for (final e in [a, b]) {
      canvas.drawCircle(e, r * 0.05, _f(Color.lerp(acc, Colors.black, 0.3)!));
    }
    switch (i.style) {
      case 'pearl':
        const n = 18;
        for (var k = 0; k <= n; k++) {
          final p = at(k / n);
          final big = (k - n / 2).abs() < 1.5;
          final rr = r * (big ? 0.085 : 0.065);
          canvas.drawCircle(p + Offset(0, r * 0.015), rr, _f(const Color(0x33000000)));
          canvas.drawCircle(p, rr, _f(col));
          canvas.drawCircle(p, rr, _o(0.022)..color = acc);
          canvas.drawCircle(p + Offset(-rr * 0.35, -rr * 0.35), rr * 0.32, _f(Colors.white));
        }
      case 'bowtie':
        final m = c0 + Offset(0, r * 0.55);
        for (final k in [-1.0, 1.0]) {
          final wing = Path()
            ..moveTo(m.dx, m.dy)
            ..lineTo(m.dx + k * r * 0.34, m.dy - r * 0.2)
            ..quadraticBezierTo(m.dx + k * r * 0.42, m.dy, m.dx + k * r * 0.34, m.dy + r * 0.2)
            ..close();
          canvas.drawPath(wing, _f(col));
          canvas.drawLine(m + Offset(k * r * 0.12, -r * 0.06), m + Offset(k * r * 0.26, -r * 0.1), _o(0.025)..color = acc);
          canvas.drawPath(wing, _o(0.05));
        }
        final knot = RRect.fromRectAndRadius(Rect.fromCenter(center: m, width: r * 0.16, height: r * 0.2), Radius.circular(r * 0.05));
        canvas.drawRRect(knot, _f(acc));
        canvas.drawRRect(knot, _o(0.05));
      default: // halkalı zincir (madalyonda da)
        canvas.drawPath(path, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.12
          ..color = Color.lerp(acc, Colors.black, 0.2)!);
        const n = 20;
        for (var k = 0; k < n; k++) {
          final p = at((k + 0.5) / n);
          final q = at((k + 1) / n) - at(k / n);
          canvas.save();
          canvas.translate(p.dx, p.dy);
          canvas.rotate(atan2(q.dy, q.dx) + (k.isEven ? 0.5 : -0.5));
          final link = Rect.fromCenter(center: Offset.zero, width: r * 0.13, height: r * 0.085);
          canvas.drawOval(link, _f(col));
          canvas.drawOval(link, _o(0.018)..color = acc);
          canvas.drawCircle(Offset(-r * 0.02, -r * 0.015), r * 0.014, _f(Colors.white.withValues(alpha: 0.8)));
          canvas.restore();
        }
        if (i.style == 'medal') {
          final m = at(0.5) + Offset(0, r * 0.2);
          canvas.drawLine(at(0.5), m, _o(0.04)..color = acc);
          canvas.drawCircle(m + Offset(0, r * 0.02), r * 0.21, _f(const Color(0x33000000)));
          canvas.drawCircle(m, r * 0.21, _f(acc));
          canvas.drawCircle(m, r * 0.17, _f(col));
          _star(canvas, m, r * 0.11, acc);
          canvas.drawCircle(m + Offset(-r * 0.07, -r * 0.08), r * 0.035, _f(Colors.white.withValues(alpha: 0.8)));
        }
    }
  }

  // ---------------- Saat ----------------
  /// Sağ bilekte (izleyenin sağı).
  void watch(OutfitItem i, {Offset? at}) {
    final col = Color(i.color), acc = Color(i.accent);
    final h = at ?? hand(1);
    // Bilek: kolun ucundan biraz yukarıda, kola dik kayış.
    final d = h - _shoulder(c0, r, 1);
    final u = d / d.distance;
    final wrist = h - u * (r * 0.26);
    canvas.save();
    canvas.translate(wrist.dx, wrist.dy);
    canvas.rotate(atan2(u.dy, u.dx) - pi / 2);
    final bw = r * 0.5, bh = r * 0.18;
    final metal = const {'gold', 'diver', 'square', 'moon', 'rainbow'}.contains(i.style);
    final band = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: bw, height: bh), Radius.circular(r * 0.05));
    final strap = switch (i.style) {
      'classic' || 'skeleton' => const Color(0xFF5A3A22), // deri kayış
      'sport' => col,
      _ => col,
    };
    canvas.drawRRect(band, _f(strap));
    canvas.save();
    canvas.clipRRect(band);
    if (metal) {
      // Bilezik baklaları
      for (var x = -bw / 2; x < bw / 2; x += r * 0.08) {
        canvas.drawLine(Offset(x, -bh / 2), Offset(x, bh / 2), _o(0.015)..color = Color.lerp(col, Colors.black, 0.35)!);
      }
      canvas.drawRect(Rect.fromLTWH(-bw / 2, -bh * 0.12, bw, bh * 0.24), _f(Color.lerp(col, Colors.white, 0.3)!));
    } else if (i.style == 'classic') {
      for (final x in [-bw * 0.32, -bw * 0.22]) {
        canvas.drawCircle(Offset(x, 0), r * 0.018, _f(const Color(0xFF2A1A10)));
      }
    } else {
      for (final x in [-bw * 0.34, -bw * 0.24, bw * 0.28]) {
        canvas.drawCircle(Offset(x, 0), r * 0.02, _f(Color.lerp(col, Colors.black, 0.4)!));
      }
    }
    canvas.restore();
    canvas.drawRRect(band, _o(0.03));
    final cr = i.style == 'classic' ? r * 0.14 : r * 0.165;
    // Kurma kolu (sağda)
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cr * 1.08, 0), width: cr * 0.32, height: cr * 0.4), Radius.circular(cr * 0.08)),
        _f(i.style == 'sport' ? Color.lerp(col, Colors.white, 0.3)! : col));
    if (i.style == 'sport') {
      final face = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: cr * 2, height: cr * 2.3), Radius.circular(cr * 0.5));
      canvas.drawRRect(face, _f(col));
      canvas.drawRRect(face.deflate(cr * 0.28), _f(const Color(0xFF0E1A22)));
      // Ekranda saat ve nabız çizgisi
      final tp = Paint()
        ..strokeWidth = cr * 0.12
        ..strokeCap = StrokeCap.round
        ..color = acc;
      canvas.drawLine(Offset(-cr * 0.45, -cr * 0.25), Offset(cr * 0.45, -cr * 0.25), tp);
      final pulse = Path()
        ..moveTo(-cr * 0.5, cr * 0.3)
        ..lineTo(-cr * 0.15, cr * 0.3)
        ..lineTo(0, cr * 0.05)
        ..lineTo(cr * 0.15, cr * 0.5)
        ..lineTo(cr * 0.5, cr * 0.3);
      canvas.drawPath(pulse, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cr * 0.1
        ..color = const Color(0xFFFF6B8A));
      canvas.drawRRect(face, _o(0.03));
    } else if (i.style == 'square' || i.style == 'digital') {
      final box = Rect.fromCenter(center: Offset.zero, width: cr * 2.1, height: cr * (i.style == 'square' ? 2.1 : 1.8));
      final face = RRect.fromRectAndRadius(box, Radius.circular(cr * 0.25));
      canvas.drawRRect(face, _f(col));
      final dial = RRect.fromRectAndRadius(box.deflate(cr * 0.26), Radius.circular(cr * 0.12));
      canvas.drawRRect(dial, _f(acc));
      if (i.style == 'digital') {
        // Ekranda 10:08
        final ink = Paint()
          ..strokeWidth = cr * 0.13
          ..strokeCap = StrokeCap.square
          ..color = const Color(0xFF1E2A1A);
        canvas.drawLine(Offset(-cr * 0.55, -cr * 0.25), Offset(-cr * 0.55, cr * 0.25), ink);
        canvas.drawRect(Rect.fromLTRB(-cr * 0.35, -cr * 0.25, -cr * 0.12, cr * 0.25), Paint()..style = PaintingStyle.stroke..strokeWidth = cr * 0.12..color = ink.color);
        canvas.drawCircle(Offset(cr * 0.05, -cr * 0.12), cr * 0.06, ink);
        canvas.drawCircle(Offset(cr * 0.05, cr * 0.14), cr * 0.06, ink);
        canvas.drawRect(Rect.fromLTRB(cr * 0.24, -cr * 0.25, cr * 0.54, cr * 0.25), Paint()..style = PaintingStyle.stroke..strokeWidth = cr * 0.12..color = ink.color);
        canvas.drawLine(Offset(cr * 0.24, 0), Offset(cr * 0.54, 0), ink);
      } else {
        for (final d in const [Offset(0, -0.6), Offset(0, 0.6), Offset(-0.6, 0), Offset(0.6, 0)]) {
          canvas.drawCircle(d * cr, cr * 0.08, _f(col));
        }
        final hp = _o()..strokeWidth = cr * 0.13..color = col;
        canvas.drawLine(Offset.zero, Offset(0, -cr * 0.5), hp);
        canvas.drawLine(Offset.zero, Offset(cr * 0.36, cr * 0.12), hp);
      }
      canvas.drawRRect(face, _o(0.03));
    } else {
      // Kasa ve çerçeve
      canvas.drawCircle(Offset(0, cr * 0.08), cr, _f(const Color(0x33000000)));
      canvas.drawCircle(Offset.zero, cr, _f(col));
      if (i.style == 'gold') {
        for (var k = 0; k < 16; k++) {
          final a = k * pi / 8;
          canvas.drawCircle(Offset(cos(a), sin(a)) * cr * 0.9, cr * 0.09, _f(Color.lerp(col, Colors.white, 0.4)!));
        }
      }
      if (i.style == 'diver') {
        canvas.drawCircle(Offset.zero, cr * 0.95, _f(const Color(0xFF1E2A4A)));
        for (var k = 0; k < 12; k++) {
          final a = k * pi / 6;
          canvas.drawLine(Offset(cos(a), sin(a)) * cr * 0.78, Offset(cos(a), sin(a)) * cr * 0.92, _o(0.02)..color = Colors.white70);
        }
        canvas.drawCircle(Offset(0, -cr * 0.85), cr * 0.08, _f(const Color(0xFFFFE27A)));
      }
      if (i.style == 'rainbow') {
        for (var k = 0; k < 14; k++) {
          final a = k * pi / 7;
          canvas.drawCircle(Offset(cos(a), sin(a)) * cr * 0.9, cr * 0.17, _f(HSVColor.fromAHSV(1, k * 360 / 14, 0.75, 1).toColor()));
        }
      }
      final dial = cr * (i.style == 'diver' ? 0.7 : 0.76);
      canvas.drawCircle(Offset.zero, dial, _f(i.style == 'chrono' ? const Color(0xFFF7F4EA) : acc));
      switch (i.style) {
        case 'chrono': // üç küçük kadran, kırmızı çerçeve
          canvas.drawCircle(Offset.zero, dial, _o(0.03)..color = acc);
          for (final d in const [Offset(-0.36, 0.05), Offset(0.36, 0.05), Offset(0, 0.4)]) {
            canvas.drawCircle(d * dial, dial * 0.24, _f(const Color(0xFF2A2A32)));
          }
        case 'moon': // hilal ve yıldızlar
          canvas.drawCircle(Offset(-dial * 0.3, dial * 0.32), dial * 0.32, _f(const Color(0xFFFFE27A)));
          canvas.drawCircle(Offset(-dial * 0.16, dial * 0.24), dial * 0.28, _f(acc));
          for (final d in const [Offset(0.45, 0.4), Offset(0.2, 0.62), Offset(-0.45, -0.35)]) {
            canvas.drawCircle(d * dial, dial * 0.06, _f(Colors.white));
          }
        case 'skeleton': // görünen çarklar
          for (final (d, s) in const [(Offset(-0.3, 0.28), 0.36), (Offset(0.34, 0.3), 0.27), (Offset(0.1, -0.4), 0.3)]) {
            canvas.drawCircle(d * dial, dial * s, _o(0.035)..color = col);
            for (var k = 0; k < 3; k++) {
              final v = Offset(cos(k * pi / 3), sin(k * pi / 3)) * dial * s;
              canvas.drawLine(d * dial - v, d * dial + v, _o(0.014)..color = const Color(0xFFF2C14E));
            }
          }
      }
      // Saat işaretleri
      final mk = i.style == 'classic' || i.style == 'chrono' ? const Color(0xFF8C6A40) : Colors.white;
      for (var k = 0; k < 12; k++) {
        final a = k * pi / 6;
        final big = k % 3 == 0;
        canvas.drawLine(Offset(cos(a), sin(a)) * dial * (big ? 0.62 : 0.72), Offset(cos(a), sin(a)) * dial * 0.88, Paint()
          ..strokeWidth = cr * (big ? 0.1 : 0.05)
          ..color = mk);
      }
      // Akrep ve yelkovan
      final hp = Paint()
        ..strokeWidth = cr * 0.12
        ..strokeCap = StrokeCap.round
        ..color = i.style == 'classic' || i.style == 'chrono' ? const Color(0xFF2A2A30) : Colors.white;
      canvas.drawLine(Offset.zero, Offset(0, -dial * 0.72), hp);
      canvas.drawLine(Offset.zero, Offset(dial * 0.5, dial * 0.12), hp);
      canvas.drawCircle(Offset.zero, cr * 0.09, _f(i.style == 'classic' ? const Color(0xFF2A2A30) : col));
      // Cam parlaması
      canvas.drawCircle(Offset(-dial * 0.35, -dial * 0.35), dial * 0.22, _f(Colors.white.withValues(alpha: 0.35)));
      canvas.drawCircle(Offset.zero, cr, _o(0.03));
    }
    canvas.restore();
  }

  // ---------------- Şapka ----------------
  void hat(OutfitItem i) {
    final col = Color(i.color), acc = Color(i.accent);
    final top = c0.dy - r;
    switch (i.style) {
      case 'cap': // düz siperlikli: tepe + öne bakan düz siperlik + siperlikte çıkartma
        final crown = Rect.fromCenter(center: Offset(c0.dx, top + r * 0.32), width: r * 1.62, height: r * 1.1);
        final dome = Path()
          ..moveTo(crown.left, crown.center.dy + r * 0.12)
          ..arcTo(crown, pi, pi, false)
          ..lineTo(crown.right, crown.center.dy + r * 0.12)
          ..close();
        canvas.drawPath(dome, Paint()
          ..shader = RadialGradient(center: const Alignment(-0.4, -0.6), colors: [Color.lerp(col, Colors.white, 0.3)!, col, Color.lerp(col, Colors.black, 0.3)!], stops: const [0, 0.55, 1])
              .createShader(crown));
        // Panel dikişleri ve havalandırma delikleri
        for (final x in [-0.42, 0.42]) {
          stitch(Path()
            ..moveTo(c0.dx + x * r * 0.25, crown.top + r * 0.05)
            ..quadraticBezierTo(c0.dx + x * r * 1.0, crown.top + r * 0.2, c0.dx + x * r * 1.3, crown.center.dy + r * 0.08), Color.lerp(col, Colors.white, 0.3)!);
          canvas.drawCircle(Offset(c0.dx + x * r * 0.9, crown.top + r * 0.28), r * 0.03, _f(Color.lerp(col, Colors.black, 0.4)!));
        }
        canvas.drawPath(dome, _o(0.07));
        // Ön panel dikişi ve tepe düğmesi
        canvas.drawLine(Offset(c0.dx, crown.top + r * 0.04), Offset(c0.dx, crown.center.dy + r * 0.1), _o(0.03)..color = Color.lerp(col, Colors.white, 0.25)!);
        canvas.drawCircle(Offset(c0.dx, crown.top + r * 0.02), r * 0.06, _f(col));
        // Düz siperlik
        final brim = RRect.fromRectAndRadius(
          Rect.fromLTWH(crown.left - r * 0.08, crown.center.dy + r * 0.06, crown.width + r * 0.16, r * 0.2),
          Radius.circular(r * 0.05),
        );
        canvas.drawRRect(brim, _f(Color.lerp(col, Colors.black, 0.15)!));
        // Siperlik dikişleri (paralel)
        for (var q = 1; q <= 2; q++) {
          stitch(Path()
            ..moveTo(brim.left + r * 0.1, brim.top + brim.height * q / 3)
            ..lineTo(brim.right - r * 0.1, brim.top + brim.height * q / 3), Color.lerp(col, Colors.white, 0.25)!, 0.018);
        }
        canvas.drawRRect(brim, _o(0.06));
        // Siperlikteki yuvarlak etiket (parlak)
        final st = Offset(brim.left + brim.width * 0.72, brim.center.dy);
        canvas.drawCircle(st, r * 0.075, _f(acc));
        canvas.drawCircle(st, r * 0.045, _f(Color.lerp(acc, Colors.white, 0.5)!));
        canvas.drawCircle(st, r * 0.075, _o(0.015));
        // Ön logo yerine basit nakış
        _star(canvas, Offset(c0.dx + r * 0.22, crown.center.dy - r * 0.1), r * 0.13, acc);
      case 'crown': // taç
        final base = top + r * 0.32;
        final cw = r * 1.2;
        final p = Path()..moveTo(c0.dx - cw / 2, base);
        for (var k = 0; k < 5; k++) {
          final x0 = c0.dx - cw / 2 + cw * k / 4;
          if (k > 0) p.lineTo(x0 - cw / 8, base - r * 0.3);
          p.lineTo(x0, base - (k.isEven ? r * 0.55 : r * 0.42));
        }
        p
          ..lineTo(c0.dx + cw / 2, base)
          ..close();
        canvas.drawPath(p, Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(col, Colors.white, 0.45)!, col, Color.lerp(col, Colors.black, 0.25)!],
          ).createShader(p.getBounds()));
        final band = Rect.fromLTWH(c0.dx - cw / 2, base - r * 0.16, cw, r * 0.16);
        canvas.drawRect(band, _f(Color.lerp(col, Colors.black, 0.12)!));
        // Bant üstünde inci sırası
        for (var q = 0; q < 9; q++) {
          canvas.drawCircle(Offset(band.left + band.width * (q + 0.5) / 9, band.top + r * 0.02), r * 0.022, _f(Colors.white.withValues(alpha: 0.85)));
        }
        // Dikey parlama
        canvas.drawLine(Offset(c0.dx - cw * 0.3, base - r * 0.3), Offset(c0.dx - cw * 0.3, base - r * 0.04), _o(0.04)..color = Colors.white.withValues(alpha: 0.5));
        canvas.drawPath(p, _o(0.06));
        for (var k = 0; k < 5; k++) {
          final x0 = c0.dx - cw / 2 + cw * k / 4;
          canvas.drawCircle(Offset(x0, base - (k.isEven ? r * 0.55 : r * 0.42)), r * 0.06, _f(Color.lerp(col, Colors.white, 0.4)!));
        }
        for (final (x, g) in [(-0.3, const Color(0xFF3FA9F5)), (0.0, acc), (0.3, const Color(0xFF3FD07A))]) {
          final gp = Offset(c0.dx + x * cw, base - r * 0.08);
          // Elmas kesimli taş: koyu kenar, parlak yüz, ışık noktası
          final gem = Path()
            ..moveTo(gp.dx, gp.dy - r * 0.075)
            ..lineTo(gp.dx + r * 0.065, gp.dy)
            ..lineTo(gp.dx, gp.dy + r * 0.075)
            ..lineTo(gp.dx - r * 0.065, gp.dy)
            ..close();
          canvas.drawPath(gem, _f(Color.lerp(g, Colors.black, 0.25)!));
          canvas.drawPath(Path()
            ..moveTo(gp.dx, gp.dy - r * 0.075)
            ..lineTo(gp.dx + r * 0.065, gp.dy)
            ..lineTo(gp.dx, gp.dy)
            ..close(), _f(Color.lerp(g, Colors.white, 0.35)!));
          canvas.drawCircle(gp + Offset(-r * 0.02, -r * 0.025), r * 0.014, _f(Colors.white));
          canvas.drawPath(gem, _o(0.015));
        }
      case 'cowboy':
        final brim = Path()
          ..moveTo(c0.dx - r * 1.2, top + r * 0.2)
          ..quadraticBezierTo(c0.dx - r * 0.95, top + r * 0.66, c0.dx, top + r * 0.62)
          ..quadraticBezierTo(c0.dx + r * 0.95, top + r * 0.66, c0.dx + r * 1.2, top + r * 0.2)
          ..quadraticBezierTo(c0.dx + r * 0.7, top + r * 0.4, c0.dx, top + r * 0.36)
          ..quadraticBezierTo(c0.dx - r * 0.7, top + r * 0.4, c0.dx - r * 1.2, top + r * 0.2)
          ..close();
        final dome = Path()
          ..moveTo(c0.dx - r * 0.64, top + r * 0.44)
          ..lineTo(c0.dx - r * 0.5, top - r * 0.3)
          ..quadraticBezierTo(c0.dx - r * 0.26, top - r * 0.52, c0.dx, top - r * 0.28)
          ..quadraticBezierTo(c0.dx + r * 0.26, top - r * 0.52, c0.dx + r * 0.5, top - r * 0.3)
          ..lineTo(c0.dx + r * 0.64, top + r * 0.44)
          ..close();
        canvas.drawPath(dome, _shade(col, dome));
        canvas.save();
        canvas.clipPath(dome);
        canvas.drawRect(Rect.fromLTWH(c0.dx - r, top + r * 0.2, r * 2, r * 0.13), _f(Color.lerp(col, Colors.black, 0.55)!));
        canvas.restore();
        canvas.drawPath(dome, _o(0.06));
        canvas.drawPath(brim, _shade(col, brim));
        canvas.drawPath(brim, _o(0.06));
        _star(canvas, Offset(c0.dx, top + r * 0.26), r * 0.13, acc);
      case 'tophat':
        final body = Path()..addPolygon([Offset(c0.dx - r * 0.6, top - r * 0.66), Offset(c0.dx + r * 0.6, top - r * 0.66), Offset(c0.dx + r * 0.52, top + r * 0.4), Offset(c0.dx - r * 0.52, top + r * 0.4)], true);
        final brim = Rect.fromCenter(center: Offset(c0.dx, top + r * 0.38), width: r * 1.9, height: r * 0.32);
        canvas.drawOval(brim, _f(Color.lerp(col, Colors.black, 0.2)!));
        canvas.drawOval(brim, _o(0.06));
        canvas.drawPath(body, _shade(col, body));
        canvas.drawRect(Rect.fromLTWH(c0.dx - r * 0.53, top + r * 0.1, r * 1.06, r * 0.22), _f(acc));
        canvas.drawLine(Offset(c0.dx - r * 0.4, top - r * 0.5), Offset(c0.dx - r * 0.36, top), _o(0.05)..color = Colors.white30);
        canvas.drawPath(body, _o(0.06));
      case 'party' || 'santa' || 'wizard':
        final santa = i.style == 'santa', wiz = i.style == 'wizard';
        final half = r * (santa ? 0.8 : (wiz ? 0.7 : 0.5));
        final baseY = top + r * (santa ? 0.36 : (wiz ? 0.36 : 0.16));
        final tip = santa ? Offset(c0.dx + r * 0.95, top + r * 0.02) : Offset(c0.dx + (wiz ? r * 0.16 : 0), top - r * (wiz ? 0.92 : 0.78));
        final cone = Path()..moveTo(c0.dx - half, baseY);
        if (santa) {
          cone
            ..quadraticBezierTo(c0.dx - r * 0.5, top - r * 0.7, c0.dx + r * 0.3, top - r * 0.55)
            ..quadraticBezierTo(c0.dx + r * 0.85, top - r * 0.45, tip.dx, tip.dy)
            ..quadraticBezierTo(c0.dx + r * 0.6, top - r * 0.2, c0.dx + half, baseY);
        } else {
          cone
            ..quadraticBezierTo(c0.dx - half * 0.35, top - r * 0.2, tip.dx, tip.dy)
            ..quadraticBezierTo(c0.dx + half * 0.45, top - r * 0.2, c0.dx + half, baseY);
        }
        cone.close();
        if (wiz) {
          final brim = Rect.fromCenter(center: Offset(c0.dx, baseY), width: r * 2.2, height: r * 0.36);
          canvas.drawOval(brim, _f(Color.lerp(col, Colors.black, 0.25)!));
          canvas.drawOval(brim, _o(0.06));
        }
        canvas.drawPath(cone, _shade(col, cone));
        canvas.save();
        canvas.clipPath(cone);
        if (i.style == 'party') {
          for (var q = 0; q < 4; q++) {
            canvas.drawLine(Offset(c0.dx - r * 0.6, baseY - r * (q * 0.28 - 0.1)), Offset(c0.dx + r * 0.6, baseY - r * (q * 0.28 + 0.16)), _o(0.09)..color = q.isEven ? acc : const Color(0xFF6CE0FF));
          }
        }
        if (wiz) {
          _star(canvas, Offset(c0.dx - r * 0.18, top - r * 0.02), r * 0.13, acc);
          _star(canvas, Offset(c0.dx + r * 0.2, top - r * 0.22), r * 0.1, acc);
          _star(canvas, Offset(c0.dx + r * 0.06, top - r * 0.52), r * 0.07, acc);
          canvas.drawRect(Rect.fromLTWH(c0.dx - r, baseY - r * 0.16, r * 2, r * 0.16), _f(acc));
        }
        canvas.restore();
        canvas.drawPath(cone, _o(0.06));
        if (santa) {
          final cuff = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c0.dx, baseY), width: r * 1.84, height: r * 0.3), Radius.circular(r * 0.15));
          canvas.drawRRect(cuff, _f(acc));
          canvas.drawRRect(cuff, _o(0.06));
        }
        if (!wiz) {
          canvas.drawCircle(tip, r * 0.15, _f(acc));
          canvas.drawCircle(tip, r * 0.15, _o(0.05));
        }
      case 'beret':
        canvas.save();
        canvas.translate(c0.dx - r * 0.1, top + r * 0.12);
        canvas.rotate(-0.16);
        final b = Path()..addOval(Rect.fromCenter(center: Offset.zero, width: r * 1.8, height: r * 0.72));
        canvas.drawLine(Offset(0, -r * 0.32), Offset(r * 0.06, -r * 0.5), _o(0.09));
        canvas.drawPath(b, _shade(col, b));
        canvas.drawPath(b, _o(0.06));
        final rim = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(r * 0.1, r * 0.3), width: r * 1.3, height: r * 0.16), Radius.circular(r * 0.08));
        canvas.drawRRect(rim, _f(acc));
        canvas.drawRRect(rim, _o(0.05));
        canvas.restore();
      case 'phones':
        final arc = Rect.fromCenter(center: Offset(c0.dx, c0.dy - r * 0.12), width: r * 2.12, height: r * 2.12);
        canvas.drawArc(arc, pi, pi, false, _o(0.24));
        canvas.drawArc(arc, pi, pi, false, _o(0.14)..color = col);
        canvas.drawArc(arc, pi * 1.3, pi * 0.4, false, _o(0.05)..color = acc);
        for (final k in [-1.0, 1.0]) {
          final cup = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c0.dx + k * r * 1.06, c0.dy - r * 0.02), width: r * 0.36, height: r * 0.62), Radius.circular(r * 0.16));
          canvas.drawRRect(cup, _f(col));
          canvas.drawRRect(cup, _o(0.06));
          canvas.drawRRect(cup.deflate(r * 0.1), _f(acc));
        }
      case 'grad':
        final cap = Path()..addRect(Rect.fromLTRB(c0.dx - r * 0.62, top + r * 0.0, c0.dx + r * 0.62, top + r * 0.4));
        canvas.drawPath(cap, _f(Color.lerp(col, Colors.black, 0.2)!));
        canvas.drawPath(cap, _o(0.06));
        final m = Offset(c0.dx, top - r * 0.04);
        final board = Path()..addPolygon([m + Offset(-r * 1.1, 0), m + Offset(0, -r * 0.4), m + Offset(r * 1.1, 0), m + Offset(0, r * 0.4)], true);
        canvas.drawPath(board, _shade(col, board));
        canvas.drawPath(board, _o(0.06));
        final e = m + Offset(r * 0.8, r * 0.52);
        canvas.drawPath(Path()
          ..moveTo(m.dx, m.dy)
          ..lineTo(m.dx + r * 0.8, m.dy + r * 0.1)
          ..lineTo(e.dx, e.dy), _o(0.05)..color = acc);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: e + Offset(0, r * 0.08), width: r * 0.14, height: r * 0.24), Radius.circular(r * 0.04)), _f(acc));
        canvas.drawCircle(m, r * 0.07, _f(acc));
      case 'pirate':
        final hatP = Path()
          ..moveTo(c0.dx - r * 1.2, top + r * 0.36)
          ..quadraticBezierTo(c0.dx - r * 0.75, top - r * 0.1, c0.dx - r * 0.5, top - r * 0.32)
          ..quadraticBezierTo(c0.dx, top - r * 0.78, c0.dx + r * 0.5, top - r * 0.32)
          ..quadraticBezierTo(c0.dx + r * 0.75, top - r * 0.1, c0.dx + r * 1.2, top + r * 0.36)
          ..quadraticBezierTo(c0.dx, top + r * 0.62, c0.dx - r * 1.2, top + r * 0.36)
          ..close();
        canvas.drawPath(hatP, _shade(col, hatP));
        canvas.drawPath(Path()
          ..moveTo(c0.dx - r * 1.08, top + r * 0.32)
          ..quadraticBezierTo(c0.dx, top + r * 0.54, c0.dx + r * 1.08, top + r * 0.32), _o(0.06)..color = const Color(0xFFF2C14E));
        canvas.drawPath(hatP, _o(0.06));
        final sk = Offset(c0.dx, top - r * 0.12);
        for (final k in [-1.0, 1.0]) {
          canvas.drawLine(sk + Offset(-k * r * 0.26, r * 0.32), sk + Offset(k * r * 0.26, r * 0.06), _o(0.07)..color = acc);
        }
        canvas.drawCircle(sk, r * 0.18, _f(acc));
        canvas.drawRect(Rect.fromCenter(center: sk + Offset(0, r * 0.18), width: r * 0.2, height: r * 0.12), _f(acc));
        for (final k in [-1.0, 1.0]) {
          canvas.drawCircle(sk + Offset(k * r * 0.07, r * 0.02), r * 0.045, _f(col));
        }
      case 'chef':
        final puff = [
          for (final (x, yy, s) in [(-0.45, -0.28, 0.36), (0.45, -0.28, 0.36), (0.0, -0.42, 0.42), (0.0, -0.1, 0.45)])
            Path()..addOval(Rect.fromCircle(center: Offset(c0.dx + x * r, top + yy * r), radius: s * r)),
        ].reduce((a, b) => Path.combine(PathOperation.union, a, b));
        canvas.drawPath(puff, _f(col));
        for (final x in [-0.25, 0.05, 0.32]) {
          canvas.drawLine(Offset(c0.dx + x * r, top - r * 0.3), Offset(c0.dx + x * r * 0.8, top + r * 0.1), _o(0.035)..color = acc);
        }
        canvas.drawPath(puff, _o(0.06));
        final band = RRect.fromRectAndRadius(Rect.fromLTRB(c0.dx - r * 0.66, top + r * 0.08, c0.dx + r * 0.66, top + r * 0.42), Radius.circular(r * 0.08));
        canvas.drawRRect(band, _f(col));
        canvas.drawRRect(band, _o(0.06));
      case 'flowers':
        const petals = [0xFFFF8FB8, 0xFFFFFFFF, 0xFFC9A2FF, 0xFFFF7A6A];
        Offset pos(int k) {
          final a = pi + pi * (k + 0.6) / 8.2;
          return Offset(c0.dx + cos(a) * r * 0.92, top + r * 0.56 + sin(a) * r * 0.5);
        }
        for (var k = 0; k < 8; k++) {
          for (final d in [-1.0, 1.0]) {
            canvas.drawOval(Rect.fromCenter(center: pos(k) + Offset(d * r * 0.13, r * 0.08), width: r * 0.2, height: r * 0.11), _f(const Color(0xFF4FA85A)));
          }
        }
        for (var k = 0; k < 8; k++) {
          _flower(pos(k), r * (k.isEven ? 0.17 : 0.14), Color(petals[k % 4]), acc);
        }
      case 'halo':
        final ringR = Rect.fromCenter(center: Offset(c0.dx, top - r * 0.3 + sin(t * 2 * pi) * r * 0.04), width: r * 1.3, height: r * 0.38);
        canvas.drawOval(ringR, _o(0.3)..color = col.withValues(alpha: 0.25));
        canvas.drawOval(ringR, _o(0.15)..color = col);
        canvas.drawOval(ringR, _o(0.05)..color = acc);
      case 'horns' || 'viking':
        final vik = i.style == 'viking';
        for (final k in [-1.0, 1.0]) {
          final b0 = Offset(c0.dx + k * r * (vik ? 0.72 : 0.42), top + r * (vik ? 0.16 : 0.2));
          final horn = Path()
            ..moveTo(b0.dx - k * r * 0.16, b0.dy)
            ..quadraticBezierTo(b0.dx + k * r * (vik ? 0.42 : 0.05), b0.dy - r * 0.12, b0.dx + k * r * (vik ? 0.5 : 0.36), b0.dy - r * (vik ? 0.72 : 0.62))
            ..quadraticBezierTo(b0.dx + k * r * (vik ? 0.74 : 0.42), b0.dy + r * 0.0, b0.dx + k * r * 0.12, b0.dy + r * 0.2)
            ..close();
          canvas.drawPath(horn, _shade(vik ? acc : col, horn));
          canvas.drawPath(horn, _o(0.06));
        }
        if (vik) {
          final b = Rect.fromCenter(center: Offset(c0.dx, top + r * 0.36), width: r * 1.64, height: r * 1.1);
          final dome = Path()
            ..moveTo(b.left, b.center.dy + r * 0.08)
            ..arcTo(b, pi, pi, false)
            ..close();
          canvas.drawPath(dome, _shade(col, dome));
          canvas.drawRect(Rect.fromCenter(center: Offset(c0.dx, b.top + r * 0.3), width: r * 0.2, height: r * 0.56), _f(const Color(0xFFC9962E)));
          canvas.drawPath(dome, _o(0.06));
          final band = RRect.fromRectAndRadius(Rect.fromLTWH(b.left - r * 0.03, b.center.dy - r * 0.08, b.width + r * 0.06, r * 0.2), Radius.circular(r * 0.05));
          canvas.drawRRect(band, _f(const Color(0xFFC9962E)));
          canvas.drawRRect(band, _o(0.05));
          for (var q = 0; q < 6; q++) {
            canvas.drawCircle(Offset(band.left + band.width * (q + 0.5) / 6, band.center.dy), r * 0.035, _f(const Color(0xFFFFE9A8)));
          }
        }
      case 'fedora':
        final crown = Rect.fromCenter(center: Offset(c0.dx, top + r * 0.12), width: r * 1.25, height: r * 0.95);
        final brim = Rect.fromCenter(center: Offset(c0.dx, top + r * 0.5), width: r * 2.2, height: r * 0.34);
        canvas.drawOval(brim, _f(Color.lerp(col, Colors.black, 0.15)!));
        canvas.drawOval(brim, _o(0.06));
        final dome = Path()
          ..moveTo(crown.left, top + r * 0.52)
          ..lineTo(crown.left + r * 0.05, crown.top + r * 0.2)
          ..quadraticBezierTo(c0.dx - r * 0.2, crown.top - r * 0.05, c0.dx, crown.top + r * 0.14)
          ..quadraticBezierTo(c0.dx + r * 0.2, crown.top - r * 0.05, crown.right - r * 0.05, crown.top + r * 0.2)
          ..lineTo(crown.right, top + r * 0.52)
          ..close();
        canvas.drawPath(dome, _f(col));
        canvas.drawRect(Rect.fromLTWH(crown.left + r * 0.02, top + r * 0.3, crown.width - r * 0.04, r * 0.16), _f(acc));
        canvas.drawPath(dome, _o(0.06));
      case 'beanie':
        final b = Rect.fromCenter(center: Offset(c0.dx, top + r * 0.3), width: r * 1.7, height: r * 1.15);
        final dome = Path()
          ..moveTo(b.left, b.center.dy + r * 0.1)
          ..arcTo(b, pi, pi, false)
          ..close();
        canvas.drawPath(dome, _f(col));
        canvas.save();
        canvas.clipPath(dome);
        for (var k = -4; k <= 4; k++) {
          canvas.drawLine(Offset(c0.dx + k * r * 0.18, b.top), Offset(c0.dx + k * r * 0.18, b.bottom), _o(0.025)..color = Color.lerp(col, Colors.black, 0.18)!);
        }
        canvas.restore();
        canvas.drawPath(dome, _o(0.07));
        final cuff = RRect.fromRectAndRadius(Rect.fromLTWH(b.left - r * 0.04, b.center.dy - r * 0.08, b.width + r * 0.08, r * 0.26), Radius.circular(r * 0.1));
        canvas.drawRRect(cuff, _f(Color.lerp(col, Colors.black, 0.12)!));
        canvas.drawRRect(cuff, _o(0.06));
        final pom = Offset(c0.dx, b.top - r * 0.08);
        canvas.drawCircle(pom, r * 0.17, _f(acc));
        canvas.drawCircle(pom, r * 0.17, _o(0.05));
      case 'bucket':
        final b = Rect.fromCenter(center: Offset(c0.dx, top + r * 0.3), width: r * 1.5, height: r * 0.95);
        final dome = Path()
          ..moveTo(b.left, b.center.dy + r * 0.12)
          ..arcTo(b, pi, pi, false)
          ..lineTo(b.right, b.center.dy + r * 0.12)
          ..close();
        final brim = Path()
          ..moveTo(b.left - r * 0.3, b.center.dy + r * 0.32)
          ..quadraticBezierTo(c0.dx, b.center.dy + r * 0.05, b.right + r * 0.3, b.center.dy + r * 0.32)
          ..lineTo(b.right + r * 0.05, b.center.dy + r * 0.08)
          ..lineTo(b.left - r * 0.05, b.center.dy + r * 0.08)
          ..close();
        canvas.drawPath(brim, _f(Color.lerp(col, Colors.black, 0.08)!));
        canvas.drawPath(brim, _o(0.06));
        canvas.drawPath(dome, _f(col));
        canvas.drawPath(dome, _o(0.07));
        canvas.drawRect(Rect.fromLTWH(b.left + r * 0.02, b.center.dy - r * 0.02, b.width - r * 0.04, r * 0.12), _f(acc));
    }
  }

  // ---------------- Gözlük ----------------
  void glasses(OutfitItem i) {
    final col = Color(i.color), acc = Color(i.accent);
    final y = c0.dy - r * 0.12;
    final frame = _o(0.06)..color = col;
    final lens = <Rect>[for (final k in [-1.0, 1.0]) Rect.fromCenter(center: Offset(c0.dx + k * r * 0.42, y), width: r * 0.52, height: r * 0.44)];
    // Kollar (yana)
    for (final k in [-1.0, 1.0]) {
      canvas.drawLine(Offset(c0.dx + k * r * 0.68, y - r * 0.08), Offset(c0.dx + k * r * 1.0, y - r * 0.16), frame);
    }
    switch (i.style) {
      case 'visor': // tek parça spor vizör
        final v = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c0.dx, y), width: r * 1.5, height: r * 0.4), Radius.circular(r * 0.2));
        canvas.drawRRect(v, Paint()
          ..shader = LinearGradient(colors: [col, acc]).createShader(v.outerRect));
        canvas.drawLine(Offset(v.left + r * 0.2, v.top + r * 0.1), Offset(v.left + r * 0.55, v.top + r * 0.1), Paint()
          ..strokeWidth = r * 0.05
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.6));
        canvas.drawRRect(v, _o(0.05));
        return;
      case 'ski': // kalın kenarlı kayak gözlüğü ve bandı
        canvas.drawLine(Offset(c0.dx - r * 1.0, y), Offset(c0.dx + r * 1.0, y), _o(0.16)..color = Color.lerp(col, Colors.black, 0.35)!);
        final v = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c0.dx, y), width: r * 1.56, height: r * 0.62), Radius.circular(r * 0.26));
        canvas.drawRRect(v, _f(col));
        final glass = v.deflate(r * 0.09);
        canvas.drawRRect(glass, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [const Color(0xFFFF7AC8), acc, const Color(0xFF35C8F0)]).createShader(glass.outerRect));
        canvas.drawLine(Offset(glass.left + r * 0.24, glass.top + r * 0.12), Offset(glass.left + r * 0.6, glass.top + r * 0.12), _o(0.05)..color = Colors.white70);
        canvas.drawRRect(v, _o(0.05));
        return;
      case 'pixel': // basamaklı piksel gözlük
        final u = r * 0.11;
        final x0 = c0.dx - u * 7;
        void px(int x, int yy, int w, Color cc) => canvas.drawRect(Rect.fromLTWH(x0 + x * u, y - u * 2 + yy * u, w * u + 0.3, u + 0.3), _f(cc));
        px(0, 0, 14, col);
        for (final k in [1, 8]) {
          px(k, 1, 5, col);
          px(k + 1, 2, 4, col);
          px(k + 2, 3, 2, col);
          px(k + 1, 1, 1, acc);
          px(k + 2, 2, 1, acc);
        }
        return;
      case 'heart':
        for (final l in lens) {
          final hp = _heart(l.center, r * 0.27);
          canvas.drawPath(hp, _f(acc));
          canvas.drawPath(hp, _o(0.07)..color = col);
          canvas.drawCircle(l.center + Offset(-r * 0.1, -r * 0.1), r * 0.035, _f(Colors.white));
        }
      case 'cinema': // karton 3B gözlük: kırmızı ve mavi cam
        for (final (k, l) in lens.indexed) {
          canvas.drawRect(l.inflate(r * 0.03), _f(col));
          canvas.drawRect(l.deflate(r * 0.06), _f((k == 0 ? acc : const Color(0xFF2E8BFF)).withValues(alpha: 0.9)));
          canvas.drawRect(l.inflate(r * 0.03), _o(0.03));
        }
      case 'cat': // yukarı kalkık köşeli
        for (final (n, l) in lens.indexed) {
          final k = n == 0 ? -1.0 : 1.0;
          final p = Path()
            ..moveTo(l.center.dx - k * r * 0.24, l.top + r * 0.06)
            ..lineTo(l.center.dx + k * r * 0.36, l.top - r * 0.12)
            ..quadraticBezierTo(l.center.dx + k * r * 0.3, l.bottom + r * 0.02, l.center.dx, l.bottom)
            ..quadraticBezierTo(l.center.dx - k * r * 0.26, l.bottom - r * 0.02, l.center.dx - k * r * 0.24, l.top + r * 0.06)
            ..close();
          canvas.drawPath(p, _f(acc.withValues(alpha: 0.55)));
          canvas.drawPath(p, _o(0.075)..color = col);
        }
      case 'star':
        for (final l in lens) {
          _star(canvas, l.center, r * 0.33, col);
          _star(canvas, l.center, r * 0.2, acc.withValues(alpha: 0.7));
        }
      case 'round':
        for (final l in lens) {
          canvas.drawCircle(l.center, r * 0.23, _f(acc));
          canvas.drawCircle(l.center, r * 0.23, frame);
        }
      case 'aviator':
        for (final l in lens) {
          final p = Path()
            ..moveTo(l.left, l.top)
            ..lineTo(l.right, l.top)
            ..quadraticBezierTo(l.right + r * 0.02, l.bottom, l.center.dx, l.bottom + r * 0.04)
            ..quadraticBezierTo(l.left - r * 0.02, l.bottom, l.left, l.top)
            ..close();
          canvas.drawPath(p, _f(acc.withValues(alpha: 0.9)));
          canvas.drawPath(p, frame);
          canvas.drawLine(l.topLeft + Offset(r * 0.08, r * 0.08), l.topLeft + Offset(r * 0.2, r * 0.08), _o(0.03)..color = Colors.white70);
        }
        canvas.drawLine(Offset(c0.dx - r * 0.16, y - r * 0.2), Offset(c0.dx + r * 0.16, y - r * 0.2), frame);
      default: // sun: kalın siyah çerçeve, koyu cam
        for (final l in lens) {
          final rr = RRect.fromRectAndRadius(l, Radius.circular(r * 0.12));
          canvas.drawRRect(rr, _f(acc));
          canvas.drawRRect(rr, _o(0.08)..color = col);
          canvas.drawLine(l.topLeft + Offset(r * 0.1, r * 0.1), l.topLeft + Offset(r * 0.22, r * 0.1), _o(0.035)..color = Colors.white54);
        }
    }
    // Köprü
    canvas.drawLine(Offset(c0.dx - r * 0.16, y - r * 0.04), Offset(c0.dx + r * 0.16, y - r * 0.04), frame);
  }

  static Path _heart(Offset p, double s) => Path()
    ..moveTo(p.dx, p.dy + s * 0.85)
    ..cubicTo(p.dx - s * 1.5, p.dy - s * 0.1, p.dx - s * 0.75, p.dy - s * 1.15, p.dx, p.dy - s * 0.4)
    ..cubicTo(p.dx + s * 0.75, p.dy - s * 1.15, p.dx + s * 1.5, p.dy - s * 0.1, p.dx, p.dy + s * 0.85)
    ..close();

  static void _star(Canvas canvas, Offset c, double s, Color col) {
    final p = Path();
    for (var k = 0; k < 10; k++) {
      final a = -pi / 2 + k * pi / 5;
      final rr = k.isEven ? s : s * 0.45;
      final q = c + Offset(cos(a), sin(a)) * rr;
      k == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
    }
    canvas.drawPath(p..close(), Paint()..color = col);
  }
}
