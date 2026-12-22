import 'dart:math';

import 'package:flutter/material.dart';

import 'creatures.dart';
import 'view3d.dart';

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
    // Yuvarlak yaprak kümeleri: ışık sol üstten, altı gölgeli
    final far = m.cam.depth(p) > 32, seg = far ? 6 : 8;
    void ball(double x, double y, double z, double r, double tone) {
      const rings = [(0.35, -0.9), (0.92, -0.4), (1.0, 0.1), (0.72, 0.65), (0.12, 0.98)];
      List<(double, double, double)> ring((double, double) q) => [
        for (var i = 0; i < seg; i++) (p.dx + x + cos(i * 2 * pi / seg + x) * r * q.$1, p.dy + y + sin(i * 2 * pi / seg + x) * r * q.$1, z + r * q.$2),
      ];
      var low = ring(rings.first);
      for (var k = 1; k < rings.length; k++) {
        final up = ring(rings[k]), h = (rings[k].$2 + rings[k - 1].$2) / 2;
        for (var i = 0; i < seg; i++) {
          final j = (i + 1) % seg, a = (i + 0.5) * 2 * pi / seg + x;
          final lit = 0.8 + h * 0.22 - cos(a) * 0.1 - sin(a) * 0.05;
          m.poly([low[i], low[j], up[j], up[i]], Mesh3D.shade(const Color(0xFF3B8A48), (lit * tone).clamp(0.45, 1.25)), cull: true);
        }
        low = up;
      }
    }

    ball(0, 0, s * 1.75, s * 0.95, 1);
    if (!far) {
      ball(s * 0.55, s * 0.2, s * 1.45, s * 0.6, 0.92);
      ball(-s * 0.5, s * 0.3, s * 1.5, s * 0.62, 1.02);
      ball(-s * 0.1, -s * 0.2, s * 2.35, s * 0.62, 1.08);
    }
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
