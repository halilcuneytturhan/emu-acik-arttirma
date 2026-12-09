import 'dart:math';

import 'package:flutter/material.dart';

import 'kit.dart';
import 'player_look.dart';

const _goldLight = Color(0xFFFFE9A8);

/// Futboldaki oyuncu çiziminin birebir aynısı (bacak, çorap, ayakkabı, şort,
/// kollar, forma, piksel yüz, kontrol oku). Basket, tenis, atletizm aynı
/// boyutta ve aynı tarzda görünsün diye ortak.
///
/// [g] ayak hizası, [u] futbol ölçeği (paintFootballStadium'un döndürdüğü).
/// [hands] verilirse kollar oraya uzanır (top sektirme, raket); verilmezse
/// futboldaki gibi yürüyüşle sallanır. [lift] zıplama yüksekliği (piksel):
/// gölge yerde kalır, beden yükselir. Kafa üstündeki noktayı döndürür.
Offset paintFootballer(
  Canvas canvas,
  Offset g,
  double u, {
  required Kit kit,
  required String? name,
  bool running = false,
  double phase = 0,
  bool ctrl = false,
  bool ring = false,
  double lift = 0,
  (Offset, Offset)? hands,
  Color socks = Colors.white,
  Color shoes = const Color(0xFF111114),
  Color? shorts,
}) {
  final face = faceFor(name);
  final skin = face.look.skinColor;
  final swing = running ? sin(phase) : 0.0;
  final bob = (running ? -sin(phase * 2).abs() * u * 0.12 : 0.0) - lift;

  // Gölge ve seçim halkası (yerde)
  canvas.drawOval(
    Rect.fromCenter(center: g + Offset(0, u * 0.05), width: u * 2.0 * (1 - min(0.4, lift / (u * 8))), height: u * 0.8),
    Paint()..color = const Color(0x55000000),
  );
  if (ctrl || ring) {
    canvas.drawOval(
      Rect.fromCenter(center: g + Offset(0, u * 0.05), width: u * 2.6, height: u * 1.1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = u * (ctrl ? 0.24 : 0.14)
        ..color = ctrl ? _goldLight : Colors.white70,
    );
  }

  final f = g + Offset(0, -lift); // havadaki ayak hizası
  // Bacaklar (çorap + ayakkabı); yürüyüş döngüsü
  final legTop = g.dy - u * 1.05 + bob;
  for (final s in [-1.0, 1.0]) {
    final x = f.dx + s * u * 0.32;
    final up = running ? max(0.0, s * swing) * u * 0.28 : 0.0;
    final fx = x + (running ? s * swing * u * 0.12 : 0);
    canvas.drawRect(Rect.fromLTRB(x - u * 0.17, legTop, x + u * 0.17, f.dy - u * 0.2 - up), Paint()..color = skin);
    canvas.drawRect(Rect.fromLTRB(x - u * 0.19, f.dy - u * 0.55 - up, x + u * 0.19, f.dy - u * 0.18 - up), Paint()..color = socks);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(fx - u * 0.24, f.dy - u * 0.24 - up, fx + u * 0.26, f.dy - up), Radius.circular(u * 0.1)),
      Paint()..color = shoes,
    );
  }

  // Şort
  final shortsRect = Rect.fromLTRB(f.dx - u * 0.62, legTop - u * 0.5, f.dx + u * 0.62, legTop + u * 0.08);
  canvas.drawRRect(RRect.fromRectAndRadius(shortsRect, Radius.circular(u * 0.12)), Paint()..color = shorts ?? kit.secondary);

  // Kollar
  final shirtW = u * 1.75, shirtH = u * 1.25;
  final shirtTop = shortsRect.top - shirtH + u * 0.15;
  final arm = Paint()
    ..color = skin
    ..strokeWidth = u * 0.3
    ..strokeCap = StrokeCap.round;
  for (final s in [-1.0, 1.0]) {
    final sx = f.dx + s * shirtW * 0.44;
    final hand = hands == null
        ? Offset(sx + s * u * 0.12, shirtTop + shirtH * 0.78 + (running ? -s * swing * u * 0.25 : 0))
        : (s < 0 ? hands.$1 : hands.$2);
    canvas.drawLine(Offset(sx, shirtTop + shirtH * 0.38), hand, arm);
  }

  // Forma
  kit.paintShirt(canvas, Rect.fromLTWH(f.dx - shirtW / 2, shirtTop, shirtW, shirtH));

  // Kafa: piksel yüz
  final head = u * 2.1;
  canvas.save();
  canvas.translate(f.dx - head / 2, shirtTop - head * 0.86);
  canvas.scale(head / 13);
  canvas.drawPicture(face.picture);
  canvas.restore();

  final top = Offset(f.dx, shirtTop - head * 0.95);
  if (ctrl) {
    final path = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(top.dx - u * 0.45, top.dy - u * 0.6)
      ..lineTo(top.dx + u * 0.45, top.dy - u * 0.6)
      ..close();
    canvas.drawPath(path, Paint()..color = _goldLight);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFF15110A),
    );
  }
  return top;
}

/// Kollar için omuz noktaları (eller verilecekse referans): sol, sağ.
(Offset, Offset) footballerShoulders(Offset g, double u, {double lift = 0}) {
  final legTop = g.dy - u * 1.05 - lift;
  final shortsTop = legTop - u * 0.5;
  final shirtTop = shortsTop - u * 1.25 + u * 0.15;
  final y = shirtTop + u * 1.25 * 0.38;
  return (Offset(g.dx - u * 1.75 * 0.44, y), Offset(g.dx + u * 1.75 * 0.44, y));
}
