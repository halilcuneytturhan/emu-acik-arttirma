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

  /// Elin merkezi (k = -1 sol, 1 sağ).
  Offset hand(double k) => c0 + Offset(k * r * 1.3, r * 1.0 + sin(t * 2 * pi + (k > 0 ? 0 : pi)) * r * 0.02);

  static Offset _shoulder(Offset c0, double r, double k) => c0 + Offset(k * r * 0.72, r * 0.08);

  /// Kolun dış hattı: gövdenin içinden başlar, yana ve aşağı iner, ucu
  /// yuvarlak. Gövdeyle birleştirilip tek parça çizilir; omuzda dikiş olmaz.
  Path armPath(double k) {
    final sh = _shoulder(c0, r, k);
    final h = hand(k);
    final d = h - sh;
    final len = d.distance;
    final w0 = r * 0.24, w1 = r * 0.27;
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
  void armCrease() {
    for (final k in [-1.0, 1.0]) {
      final sh = _shoulder(c0, r, k);
      final h = hand(k);
      final d = h - sh;
      final n = Offset(-d.dy, d.dx) / d.distance * (k > 0 ? 1 : -1);
      final w1 = r * 0.27;
      final from = sh + d * 0.45 + n * (r * 0.255);
      final to = h + n * w1 * 0.95 - d / d.distance * (r * 0.02);
      canvas.drawLine(from, to, _o(0.075));
    }
  }

  /// Çıplak ayak: gövdenin altından çıkan kısa, tombul bacak.
  void foot(Rect f, double k, Color body) {
    final col = Color.lerp(body, Colors.black, 0.1)!;
    final leg = RRect.fromRectAndCorners(
      Rect.fromLTRB(f.center.dx - f.width * 0.36, f.top - f.height * 0.9, f.center.dx + f.width * 0.36, f.bottom),
      bottomLeft: Radius.circular(f.width * 0.3), bottomRight: Radius.circular(f.width * 0.3),
      topLeft: Radius.circular(f.width * 0.1), topRight: Radius.circular(f.width * 0.1),
    );
    canvas.drawRRect(leg, _f(col));
    canvas.drawRRect(leg, _o(0.08));
  }

  // ---------------- Ayakkabı ----------------
  /// [f]: ayağın kapladığı dikdörtgen, [k]: hangi ayak.
  void shoe(OutfitItem i, Rect f, double k) {
    final col = Color(i.color), acc = Color(i.accent);
    final h = f.height;
    final high = i.style == 'high';
    final upper = Rect.fromLTRB(f.left, f.top - (high ? h * 0.75 : h * 0.15), f.right, f.bottom - h * 0.12);
    final upperR = RRect.fromRectAndCorners(upper,
        topLeft: Radius.circular(h * 0.6), topRight: Radius.circular(h * 0.6),
        bottomLeft: Radius.circular(h * 0.2), bottomRight: Radius.circular(h * 0.2));
    // Taban
    final sole = RRect.fromRectAndRadius(Rect.fromLTRB(f.left - h * 0.06, f.bottom - h * 0.32, f.right + h * 0.06, f.bottom + h * 0.06), Radius.circular(h * 0.18));
    canvas.drawRRect(upperR, _f(col));
    canvas.save();
    canvas.clipRRect(upperR);
    switch (i.style) {
      case 'wing': // yandan kıvrılan kanat çizgisi
        final p = Path()
          ..moveTo(f.left + f.width * 0.18, f.bottom - h * 0.3)
          ..quadraticBezierTo(f.center.dx, f.bottom - h * 0.05, f.right - f.width * 0.08, f.top + h * 0.05)
          ..quadraticBezierTo(f.center.dx + f.width * 0.05, f.bottom - h * 0.32, f.left + f.width * 0.18, f.bottom - h * 0.3);
        canvas.drawPath(p, _f(acc));
      case 'star': // yıldız yaması, altın topuk, eskitme lekeleri
        _star(canvas, Offset(f.center.dx + k * f.width * 0.05, upper.center.dy), h * 0.32, acc);
        canvas.drawRect(Rect.fromLTWH(k < 0 ? upper.right - f.width * 0.18 : upper.left, upper.top, f.width * 0.18, upper.height), _f(acc));
        for (final d in [const Offset(-0.3, -0.1), const Offset(0.25, 0.15)]) {
          canvas.drawCircle(upper.center + Offset(d.dx * f.width, d.dy * h), h * 0.08, _f(const Color(0x55776655)));
        }
      case 'stripe': // iki çapraz şerit
        for (var s = 0; s < 2; s++) {
          final x = f.center.dx + (s - 0.5) * f.width * 0.22;
          canvas.drawLine(Offset(x - f.width * 0.1, upper.bottom), Offset(x + f.width * 0.08, upper.top), Paint()
            ..strokeWidth = f.width * 0.09
            ..color = acc);
        }
      case 'check': // dama deseni
        final n = 4;
        final cw = f.width / n;
        for (var a = 0; a < n; a++) {
          for (var b = 0; b < 3; b++) {
            if ((a + b).isEven) canvas.drawRect(Rect.fromLTWH(f.left + a * cw, upper.top + b * cw, cw, cw), _f(acc));
          }
        }
      case 'high': // bilekli, beyaz burun ve bağcık
        canvas.drawRect(Rect.fromLTRB(f.left, f.bottom - h * 0.6, f.right, f.bottom), _f(acc));
        canvas.drawCircle(Offset(f.center.dx, upper.top + upper.height * 0.35), h * 0.14, _f(acc));
    }
    canvas.restore();
    canvas.drawRRect(upperR, _o(0.07));
    canvas.drawRRect(sole, _f(i.style == 'check' ? const Color(0xFFF4F1E8) : const Color(0xFFFFFFFF)));
    canvas.drawRRect(sole, _o(0.06));
  }

  // ---------------- Kolye ----------------
  void necklace(OutfitItem i) {
    final col = Color(i.color), acc = Color(i.accent);
    // Boynu tam saran: uçlar gövdenin kenarına kadar, ortası göğüste.
    final a = c0 + Offset(-r * 1.02, r * 0.38), b = c0 + Offset(r * 1.02, r * 0.38);
    final mid = c0 + Offset(0, r * 0.92);
    final path = Path()
      ..moveTo(a.dx, a.dy)
      ..quadraticBezierTo(mid.dx, mid.dy + r * 0.12, b.dx, b.dy);
    Offset at(double u) {
      final ctrl = Offset(mid.dx, mid.dy + r * 0.12);
      final p = (1 - u) * (1 - u);
      return Offset(p * a.dx + 2 * (1 - u) * u * ctrl.dx + u * u * b.dx, p * a.dy + 2 * (1 - u) * u * ctrl.dy + u * u * b.dy);
    }

    switch (i.style) {
      case 'pearl':
        for (var k = 0; k <= 16; k++) {
          final p = at(k / 16);
          canvas.drawCircle(p, r * 0.07, _f(col));
          canvas.drawCircle(p, r * 0.07, _o(0.025)..color = acc);
          canvas.drawCircle(p + Offset(-r * 0.02, -r * 0.02), r * 0.022, _f(Colors.white));
        }
      default: // zincir (madalyonda da)
        canvas.drawPath(path, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.11
          ..color = acc);
        canvas.drawPath(path, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.07
          ..color = col);
        for (var k = 1; k < 16; k++) {
          canvas.drawCircle(at(k / 16), r * 0.022, _f(acc));
        }
        if (i.style == 'medal') {
          final m = at(0.5) + Offset(0, r * 0.16);
          canvas.drawCircle(m, r * 0.19, _f(col));
          canvas.drawCircle(m, r * 0.19, _o(0.04)..color = acc);
          _star(canvas, m, r * 0.1, acc);
        }
    }
  }

  // ---------------- Saat ----------------
  /// Sağ bilekte (izleyenin sağı).
  void watch(OutfitItem i, {Offset? at}) {
    final col = Color(i.color), acc = Color(i.accent);
    final h = at ?? hand(1);
    // Bilek: kolun ucundan biraz yukarıda, kola dik bant.
    final d = h - _shoulder(c0, r, 1);
    final u = d / d.distance;
    final wrist = h - u * (r * 0.24);
    canvas.save();
    canvas.translate(wrist.dx, wrist.dy);
    canvas.rotate(atan2(u.dy, u.dx) - pi / 2);
    final band = i.style == 'sport' || i.style == 'diver' ? Color.lerp(col, Colors.black, i.style == 'diver' ? 0.2 : 0)! : col;
    final bandR = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: r * 0.6, height: r * 0.17), Radius.circular(r * 0.05));
    canvas.drawRRect(bandR, _f(band));
    canvas.drawRRect(bandR, _o(0.035));
    final cr = i.style == 'classic' ? r * 0.12 : r * 0.145;
    if (i.style == 'sport') {
      final face = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: cr * 2, height: cr * 2.2), Radius.circular(cr * 0.5));
      canvas.drawRRect(face, _f(col));
      canvas.drawRRect(face.deflate(cr * 0.3), _f(acc));
      canvas.drawRRect(face, _o(0.035));
    } else {
      // Kasa
      canvas.drawCircle(Offset.zero, cr, _f(i.style == 'diver' ? const Color(0xFF2A3346) : col));
      if (i.style == 'gold') {
        // Tırtıklı çerçeve
        for (var k = 0; k < 12; k++) {
          final a = k * pi / 6;
          canvas.drawCircle(Offset(cos(a), sin(a)) * cr * 0.92, cr * 0.12, _f(Color.lerp(col, Colors.white, 0.35)!));
        }
      }
      canvas.drawCircle(Offset.zero, cr * 0.7, _f(acc));
      // Akrepler
      final hp = Paint()
        ..strokeWidth = cr * 0.14
        ..strokeCap = StrokeCap.round
        ..color = i.style == 'classic' ? const Color(0xFF2A2A30) : Colors.white;
      canvas.drawLine(Offset.zero, Offset(0, -cr * 0.5), hp);
      canvas.drawLine(Offset.zero, Offset(cr * 0.38, 0), hp);
      canvas.drawCircle(Offset.zero, cr, _o(0.035));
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
        canvas.drawPath(dome, _f(col));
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
        canvas.drawRRect(brim, _o(0.06));
        // Siperlikteki yuvarlak etiket
        canvas.drawCircle(Offset(brim.left + brim.width * 0.72, brim.center.dy), r * 0.07, _f(acc));
        // Ön logo yerine basit nakış
        _star(canvas, Offset(c0.dx + r * 0.22, crown.center.dy - r * 0.1), r * 0.13, acc);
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
