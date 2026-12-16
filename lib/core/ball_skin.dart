import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import '../l10n/lang.dart';

import '../app/config.dart';
import 'wallet.dart';

/// Futbol topu görünümü: elmasla alınır, maçta top bu desenle çizilir.
class BallSkin {
  const BallSkin(this.id, this.name, this.price, this.light, this.dark, this.patch, {this.glow});
  final String id, name;
  final int price;
  final Color light, dark, patch;
  final Color? glow;
}

const ballSkins = <BallSkin>[
  BallSkin('classic', 'Klasik', 0, Colors.white, Color(0xFFC9CDD4), Color(0xFF1A1D22)),
  BallSkin('turkiye', 'Ay Yıldız', 50, Color(0xFFFF4B4B), Color(0xFFB71C1C), Colors.white),
  BallSkin('gold', 'Altın', 100, Color(0xFFFFF0B3), Color(0xFFC9961A), Color(0xFF7A5200), glow: Color(0xFFFFD54F)),
  BallSkin('fire', 'Ateş', 80, Color(0xFFFFD180), Color(0xFFFF5722), Color(0xFF8B1A00), glow: Color(0xFFFF7043)),
  BallSkin('neon', 'Neon', 80, Color(0xFFB9FFE0), Color(0xFF00C853), Color(0xFF003D1F), glow: Color(0xFF39FF9E)),
  BallSkin('galaxy', 'Galaksi', 120, Color(0xFFB39DDB), Color(0xFF311B92), Color(0xFFFFFFFF), glow: Color(0xFF7C4DFF)),
];

abstract final class BallSkinStore {
  static const _ownKey = 'ball_owned', _selKey = 'ball_sel';

  static Set<String> get owned {
    final raw = AppSettings.instance.prefs.getString(_ownKey);
    return {'classic', if (raw != null) ...(jsonDecode(raw) as List).cast<String>()};
  }

  static bool owns(String id) => owned.contains(id);

  static BallSkin get selected {
    final id = AppSettings.instance.prefs.getString(_selKey) ?? 'classic';
    return ballSkins.firstWhere((e) => e.id == id && owns(e.id), orElse: () => ballSkins.first);
  }

  static void select(String id) {
    if (!owns(id)) return;
    AppSettings.instance.prefs.setString(_selKey, id);
    Wallet.instance.touch();
  }

  static bool buy(BallSkin b) {
    final w = Wallet.instance;
    if (owns(b.id) || w.gems < b.price) return false;
    w.addGems(-b.price);
    AppSettings.instance.prefs.setString(_ownKey, jsonEncode([...owned.where((e) => e != 'classic'), b.id]));
    select(b.id);
    return true;
  }
}

/// Topu [b] merkezli, [r] yarıçaplı, [spin] dönüşüyle çizer.
void paintBallSkin(Canvas canvas, Offset b, double r, double spin, BallSkin s) {
  if (s.glow != null) {
    canvas.drawCircle(b, r * 1.7, Paint()..color = s.glow!.withValues(alpha: 0.35)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.8));
  }
  canvas.drawCircle(
    b,
    r,
    Paint()
      ..shader = RadialGradient(center: const Alignment(-0.35, -0.4), colors: [s.light, s.dark]).createShader(Rect.fromCircle(center: b, radius: r)),
  );
  final p = Paint()..color = s.patch;
  if (s.id == 'turkiye') {
    // Ay yıldız
    final c = b + Offset(cos(spin), sin(spin)) * r * 0.15;
    canvas.drawCircle(c, r * 0.42, p);
    canvas.drawCircle(c + Offset(r * 0.12, 0), r * 0.34, Paint()..color = s.light);
    final star = Path();
    final sc = c + Offset(r * 0.42, 0);
    for (var i = 0; i < 10; i++) {
      final a = -pi / 2 + i * pi / 5;
      final rr = i.isEven ? r * 0.18 : r * 0.08;
      final pt = sc + Offset(cos(a), sin(a)) * rr;
      i == 0 ? star.moveTo(pt.dx, pt.dy) : star.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(star..close(), p);
    return;
  }
  if (s.id == 'galaxy') {
    final rnd = Random(3);
    for (var i = 0; i < 9; i++) {
      final a = spin + rnd.nextDouble() * 2 * pi;
      final d = rnd.nextDouble() * r * 0.8;
      canvas.drawCircle(b + Offset(cos(a), sin(a)) * d, r * (0.04 + rnd.nextDouble() * 0.05), p);
    }
    return;
  }
  // Futbol topu: ortada beşgen, çevresinde kenara taşan beşgenler ve dikiş çizgileri.
  canvas.save();
  canvas.clipPath(Path()..addOval(Rect.fromCircle(center: b, radius: r)));
  Path pent(Offset c, double rad, double rot) {
    final path = Path();
    for (var i = 0; i < 5; i++) {
      final a = rot + i * 2 * pi / 5 - pi / 2;
      final pt = c + Offset(cos(a), sin(a)) * rad;
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    return path..close();
  }

  final off = Offset(cos(spin), sin(spin)) * r * 0.18; // dönüş hissi
  final c0 = b + off;
  final seam = Paint()
    ..color = s.patch.withValues(alpha: 0.55)
    ..style = PaintingStyle.stroke
    ..strokeWidth = max(0.6, r * 0.05);
  canvas.drawPath(pent(c0, r * 0.3, spin), p);
  for (var i = 0; i < 5; i++) {
    final a = spin + i * 2 * pi / 5 - pi / 2;
    final inner = c0 + Offset(cos(a), sin(a)) * r * 0.3;
    final outer = c0 + Offset(cos(a), sin(a)) * r * 0.62;
    canvas.drawLine(inner, outer, seam);
    final oc = c0 + Offset(cos(a + pi / 5), sin(a + pi / 5)) * r * 0.95;
    canvas.drawPath(pent(oc, r * 0.27, spin + pi / 5 + i * 2 * pi / 5), p);
  }
  canvas.restore();
  // Parlama
  canvas.drawCircle(b + Offset(-r * 0.35, -r * 0.4), r * 0.18, Paint()..color = Colors.white.withValues(alpha: 0.35));
}
