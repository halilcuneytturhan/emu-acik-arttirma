import 'dart:math';

import 'package:flutter/material.dart';

import '../sports/motor_game.dart' show RoadShape, VehicleKind, VehicleLook;
import 'creatures.dart';
import 'view3d.dart';

/// Aracın kutulardan kurulu 3 boyutlu modeli. Ölçüler üstten görünüşteki
/// çizimle aynı birimde ([u]): genişlik ≈ 9u, boy ≈ 16u; burun -y yönünde.
void addVehicle3d(Mesh3D m, Offset p, double heading, double u, VehicleLook v, {double boost = 0, double time = 0}) {
  final fwd = Offset(cos(heading), sin(heading)), right = Offset(-sin(heading), cos(heading));
  final parts = <(double, void Function())>[];
  (double, double, double) pt(double x, double y, double z) {
    final q = p + right * (x * u) - fwd * (y * u);
    return (q.dx, q.dy, z * u);
  }

  // Kutu: sol, ön, sağ, arka, alt ve üst; [t] üst yüzün daralması (sol/sağ, ön, arka)
  void b(double l, double f, double r, double k, double z0, double z1, Color c, {(double, double, double) t = (0, 0, 0), Color? top}) {
    final o = pt((l + r) / 2, (f + k) / 2, 0);
    parts.add((
      m.cam.depthXY(o.$1, o.$2, (z0 + z1) / 2 * u),
      () => m.hexa(
        [pt(l, f, z0), pt(r, f, z0), pt(r, k, z0), pt(l, k, z0)],
        [pt(l + t.$1, f + t.$2, z1), pt(r - t.$1, f + t.$2, z1), pt(r - t.$1, k - t.$3, z1), pt(l + t.$1, k - t.$3, z1)],
        c,
        top: top,
      ),
    ));
  }

  const tyre = Color(0xFF1B1B20), carbon = Color(0xFF24242B), glass = Color(0xFF2C4258);
  void wheels(double xf, double xr, double yf, double yr, double w, double h) {
    for (final s in [-1.0, 1.0]) {
      b(s * xf - w / 2, yf - h / 2, s * xf + w / 2, yf + h / 2, 0, h, tyre, t: (0, h * 0.2, h * 0.2), top: const Color(0xFF34343C));
      b(s * xr - w / 2, yr - h / 2, s * xr + w / 2, yr + h / 2, 0, h, tyre, t: (0, h * 0.2, h * 0.2), top: const Color(0xFF34343C));
    }
  }

  void helmet(double y, double z, [double r = 0.95]) {
    b(-r, y - r, r, y + r, z, z + r * 0.9, v.helmet, t: (0, 0, 0));
    b(-r, y - r, r, y + r, z + r * 0.9, z + r * 1.25, v.helmetStripe);
    b(-r, y - r, r, y + r, z + r * 1.25, z + r * 1.9, v.helmet, t: (r * 0.35, r * 0.35, r * 0.35));
  }

  m.poly([pt(-4.6, -8, 0.05), pt(5.2, -8, 0.05), pt(5.2, 8.6, 0.05), pt(-4.6, 8.6, 0.05)], const Color(0x55000000));
  if (boost > 0) {
    final l = 12 + sin(time * 40) * 1.6;
    b(-1.0, 8, 1.0, l, 1.4, 2.8, const Color(0xCCFFB13A), t: (0.7, 0, 1.2));
    b(-0.5, 8, 0.5, l - 1.6, 1.7, 2.5, const Color(0xFFFFF4B0));
  }
  switch (v.type) {
    case VehicleKind.moto:
      for (final y in [-4.6, 4.6]) {
        b(-0.6, y - 1.9, 0.6, y + 1.9, 0, 3.8, tyre, t: (0.1, 0.9, 0.9), top: const Color(0xFF34343C));
      }
      b(-1.1, -4.2, 1.1, 4.4, 2.0, 4.4, v.body, t: (0.3, 0.8, 0.4));
      b(-1.3, -5.0, 1.3, -2.4, 3.6, 5.8, v.accent, t: (0.5, 1.2, 0.2));
      b(-0.9, 3.0, 0.9, 6.4, 4.4, 5.4, v.accent, t: (0.2, 0.2, 0.8));
      // Sürücü öne yatmış
      for (final s in [-1.0, 1.0]) {
        b(s * 1.5 - 0.5, -0.6, s * 1.5 + 0.5, 2.6, 2.2, 4.8, v.accent);
        b(s * 1.6 - 0.4, -3.4, s * 1.6 + 0.4, -0.6, 5.0, 5.9, v.body);
      }
      b(-1.4, -1.2, 1.4, 2.8, 4.6, 7.2, v.body, t: (0.2, 0.4, 1.4));
      helmet(-1.6, 6.8, 1.15);
    case VehicleKind.f1 || VehicleKind.classic:
      final old = v.type == VehicleKind.classic;
      wheels(3.7, 3.8, -4.4, 4.2, old ? 1.4 : 2.1, 3.4);
      b(-0.8, -8.2, 0.8, -3.2, 0.9, 2.2, v.body, t: (0.2, 0.6, 0));
      b(-1.5, -3.2, 1.5, 6.2, 0.8, 3.0, v.body, t: (0.2, 0.2, 0.8));
      if (old) {
        b(-1.2, -7.6, 1.2, -7.0, 0.9, 2.3, const Color(0xFFC9CED6));
        b(-1.0, 1.4, 1.0, 5.6, 3.0, 4.0, v.accent, t: (0.4, 0.2, 1.2));
      } else {
        for (final s in [-1.0, 1.0]) {
          b(s * 2.2 - 0.8, -1.4, s * 2.2 + 0.8, 3.4, 0.6, 2.6, v.body, t: (0.2, 0.4, 0.8), top: v.accent);
          b(s * 4.5 - 0.2, -8.6, s * 4.5 + 0.2, -6.9, 0.3, 1.6, carbon);
          b(s * 3.6 - 0.2, 5.8, s * 3.6 + 0.2, 8.0, 2.2, 5.6, carbon);
        }
        b(-4.4, -8.5, 4.4, -7.1, 0.5, 0.9, v.accent);
        b(-0.7, 0.9, 0.7, 5.0, 3.0, 4.9, v.body, t: (0.25, 0.3, 2.2));
        b(-0.4, 6.0, 0.4, 6.8, 2.0, 4.8, carbon);
        b(-3.4, 6.0, 3.4, 7.8, 4.7, 5.3, v.accent);
        b(-0.4, 7.4, 0.4, 7.9, 1.6, 2.4, const Color(0xFFFF3A30));
      }
      helmet(-0.6, 2.9);
    case VehicleKind.craft:
      b(-1.3, -7.4, 1.3, 6.4, 1.6, 3.6, v.body, t: (0.4, 2.6, 0.6));
      b(-4.6, -1.0, 4.6, 3.6, 1.9, 2.5, v.accent, t: (1.2, 1.4, 0));
      b(-0.9, -3.0, 0.9, 0.4, 3.5, 4.7, glass, t: (0.3, 0.9, 0.6));
      b(-0.25, 3.6, 0.25, 6.4, 3.4, 6.2, v.accent, t: (0, 1.4, 0));
      for (final s in [-1.0, 1.0]) {
        b(s * 1.0 - 0.6, 6.2, s * 1.0 + 0.6, 7.6, 1.8, 3.0, const Color(0xFFFFB13A));
      }
    case VehicleKind.rally || VehicleKind.road:
      final rally = v.type == VehicleKind.rally;
      final shape = rally ? RoadShape.hatch : v.shape;
      bool has(String k) => v.feats.contains(k);
      // boy, yarı genişlik, bel ve tavan yüksekliği, kabin başı/sonu, cam eğimi
      final (len, hw, belt, roof, cf, ck, rake) = switch (shape) {
        RoadShape.sport => (14.0, 3.3, 2.9, 4.7, -2.2, 4.2, 2.2),
        RoadShape.suv => (14.0, 3.4, 4.2, 7.2, -2.8, 6.2, has('boxy') ? 0.5 : 1.3),
        RoadShape.sedan => (14.6, 3.2, 3.4, 5.7, -2.6, 4.4, 1.7),
        RoadShape.hatch => (12.6, 3.2, 3.4, 5.8, -2.4, 5.6, 1.6),
        RoadShape.round => (11.6, 3.0, 3.4, 6.0, -2.8, 4.4, 1.8),
        RoadShape.luxury => (16.0, 3.4, 4.0, 6.5, -1.8, 5.4, 1.3),
        RoadShape.fins => (15.6, 3.3, 3.2, 5.3, -1.8, 3.8, 1.6),
        RoadShape.roadster => (12.8, 3.0, 2.9, 3.9, -0.8, 1.6, 0.5),
      };
      final h = len / 2, ground = shape == RoadShape.suv || rally ? 1.3 : 0.8;
      wheels(hw - 0.3, hw - 0.3, -h * 0.62, h * 0.6, 1.3, shape == RoadShape.suv ? 3.6 : 3.0);
      final nose = has('boxy') || shape == RoadShape.suv ? 0.3 : 1.0;
      b(-hw, -h, hw, h, ground, belt * 0.72, v.body, t: (0, 0.1, 0.1));
      b(-hw, -h + 0.1, hw, h - 0.1, belt * 0.72, belt, v.body, t: (0.3, nose, 0.5));
      if (shape == RoadShape.roadster) {
        b(-hw + 0.4, cf - 0.6, hw - 0.4, cf, belt, belt + 1.3, glass, t: (0.3, 0.5, 0));
        b(-hw + 0.5, cf + 0.2, hw - 0.5, ck + 1.2, belt, belt + 0.15, carbon);
        helmet(cf + 1.6, belt + 0.1);
      } else {
        b(-hw + 0.3, cf, hw - 0.3, ck, belt, roof - 0.35, glass, t: (0.45, rake, rake * 0.8));
        b(-hw + 0.75, cf + rake, hw - 0.75, ck - rake * 0.8, roof - 0.35, roof, has('whiteroof') ? const Color(0xFFF4F4F4) : (has('glassroof') ? glass : v.body));
      }
      if (v.stripe || rally) {
        b(-0.6, -h + 1.2, 0.6, cf - 0.1, belt, belt + 0.08, rally ? v.accent : const Color(0xFFF4F4F4));
      }
      for (final s in [-1.0, 1.0]) {
        b(s * (hw - 0.9) - 0.6, -h - 0.08, s * (hw - 0.9) + 0.6, -h + 0.3, belt * 0.5, belt * 0.72, const Color(0xFFFFF4C0));
        b(s * (hw - 0.8) - 0.6, h - 0.3, s * (hw - 0.8) + 0.6, h + 0.08, belt * 0.55, belt * 0.8, const Color(0xFFFF3A30));
        if (shape == RoadShape.fins) b(s * (hw - 0.25) - 0.2, h - 4, s * (hw - 0.25) + 0.2, h, belt, belt + 1.3, v.body, t: (0, 3, 0));
      }
      if (has('wing') || rally) {
        for (final s in [-1.0, 1.0]) {
          b(s * 2.2 - 0.15, h - 1.4, s * 2.2 + 0.15, h - 0.6, belt, belt + 1.4, carbon);
        }
        b(-hw + 0.2, h - 1.6, hw - 0.2, h - 0.2, belt + 1.4, belt + 1.75, rally ? v.accent : v.body);
      }
      if (has('spare')) b(-1.3, h, 1.3, h + 0.8, belt * 0.6, belt * 0.6 + 2.8, tyre);
  }
  parts.sort((a, b) => b.$1.compareTo(a.$1));
  for (final (_, d) in parts) {
    d();
  }
}

/// Çam / yuvarlak ağaç.
void addTree3d(Mesh3D m, Offset p, double s, {bool pine = false, bool snow = false}) {
  void cone(double r, double z0, double z1, double top, Color c) => m.hexa(
    [(p.dx - r, p.dy - r, z0), (p.dx + r, p.dy - r, z0), (p.dx + r, p.dy + r, z0), (p.dx - r, p.dy + r, z0)],
    [(p.dx - top, p.dy - top, z1), (p.dx + top, p.dy - top, z1), (p.dx + top, p.dy + top, z1), (p.dx - top, p.dy + top, z1)],
    c,
  );
  m.poly([for (var i = 0; i < 8; i++) (p.dx + s * (0.25 + cos(i * pi / 4)), p.dy + s * (0.15 + sin(i * pi / 4)), 0.02)], const Color(0x2A000000));
  cone(s * 0.18, 0, s, s * 0.16, const Color(0xFF5A3E28));
  if (pine) {
    for (var i = 0; i < 3; i++) {
      cone(s * (0.95 - i * 0.22), s * (0.7 + i * 0.85), s * (2.0 + i * 0.85), s * 0.1, i == 2 && snow ? const Color(0xFFF2F6FA) : const Color(0xFF2E7D4F));
    }
  } else {
    cone(s * 0.7, s * 0.8, s * 1.4, s * 0.95, const Color(0xFF2A6E38));
    cone(s * 0.95, s * 1.4, s * 2.0, s * 0.85, const Color(0xFF348246));
    cone(s * 0.85, s * 2.0, s * 2.6, s * 0.4, const Color(0xFF3F9552));
  }
}

const _legged = {CreatureKind.feline, CreatureKind.canine, CreatureKind.horse, CreatureKind.antelope, CreatureKind.ostrich, CreatureKind.rabbit, CreatureKind.bear, CreatureKind.elephant};

/// Hayvana hacim verir: üstten çizim, alttan üste kat kat (altta koyu) dizilir.
/// [u] gövde ölçüsü (saha birimi), [z] gövdenin altı.
void paintCreature3d(Canvas canvas, Cam3D cam, Offset p, Offset dir, double u, CreatureLook look, double phase, {double? z, bool shadow = true}) {
  final k = u * look.size;
  final legs = _legged.contains(look.kind) && z == null;
  final base = z ?? (legs ? k * 2.6 : k * 0.4);
  if (shadow) {
    cam.decal(canvas, p, () => canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: k * 5 * groundRes, height: k * 5 * groundRes), Paint()..color = const Color(0x40000000)), z: 0.02);
  }
  if (legs) {
    final n = Offset(-dir.dy, dir.dx);
    final long = look.kind == CreatureKind.ostrich ? 0.0 : k * 1.7;
    final col = Color.lerp(look.body, Colors.black, 0.3)!;
    for (final (a, s, ph) in [(1.0, -1.0, 0.0), (1.0, 1.0, pi), (-1.0, -1.0, pi), (-1.0, 1.0, 0.0)]) {
      final hip = p + dir * (long * a) + n * (s * k * 0.8);
      final foot = hip + dir * (sin(phase + ph) * k * 1.4);
      line3d(canvas, cam, hip, base + k * 0.4, foot, max(0.0, cos(phase + ph)) * k * 0.6, k * 0.8, col);
    }
  }
  const n = 5;
  final h = k * (look.flies || look.kind == CreatureKind.ray ? 0.8 : 2.0);
  for (var i = 0; i < n; i++) {
    final t = i / (n - 1);
    final layer = i == n - 1
        ? look
        : CreatureLook(look.kind, Color.lerp(look.body, Colors.black, 0.42 - t * 0.3)!, Color.lerp(look.accent, Colors.black, 0.42 - t * 0.3)!, pattern: look.pattern, size: look.size, wings: look.wings, bill: look.bill);
    cam.decal(canvas, p, () => paintCreature(canvas, Offset.zero, dir, u * groundRes, layer, phase, shadow: false), z: base + h * t);
  }
}
