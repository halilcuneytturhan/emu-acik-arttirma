import 'dart:math';

import 'package:flutter/material.dart';

import '../sports/motor_game.dart' show VehicleLook;
import 'solid3d.dart';
import 'view3d.dart';

const _black = Color(0xFF17171B), _grey = Color(0xFF8E949C), _light = Color(0xFFF2F1EC), _glass = Color(0xFF2C4256);
const _wood = Color(0xFF8A6238), _red = Color(0xFFE8202A), _lamp = Color(0xFFFFF6D0), _steel = Color(0xFFC2C7CE);

/// Otomobil olmayan araçlar: her biri kendi biçiminde. [v.feats.first] tür.
const craftKinds = {
  'boat', 'sail', 'heli', 'plane', 'sub', 'balloon', 'hover', 'kano', 'unimog', 'snowmobile', 'snowcat', 'amphib', 'dirt', 'atv', 'ebike',
  'camper', 'monster', 'jetski', 'paramotor', 'icebreaker', 'fatbike', 'gyro', 'trackatv', 'catamaran', 'horse', 'dogsled', 'camel',
};

void addCraft3d(Solid3D s, VehicleLook v, double time) => _Craft(s, v, time).draw(v.feats.first);

class _Craft {
  _Craft(this.s, this.v, this.time);
  final Solid3D s;
  final VehicleLook v;
  final double time;
  Color get b => v.body;
  Color get a => v.accent;
  double get spin => time * 9;

  void shadow(double hw, double hl, [double dx = .25, double dy = .25, int alpha = 0x55]) => s.m.poly([
    for (var i = 0; i < 12; i++) s.world((cos(i * pi / 6) * hw * 1.1 + dx, sin(i * pi / 6) * hl * 1.08 + dy, .04)),
  ], Color.fromARGB(alpha, 0, 0, 0));

  /// Deniz araçlarının altındaki su ve köpük izi.
  void water(double hw, double hl) {
    s.m.poly([for (var i = 0; i < 12; i++) s.world((cos(i * pi / 6) * (hw + 1.4), sin(i * pi / 6) * (hl + 1.6) + .8, .03))], const Color(0xAA3E9BD0));
    for (final sd in [-1.0, 1.0]) {
      s.m.poly([for (final (x, y) in [(.3, -hl), (hw + .7, -hl * .1), (hw + 1.1, hl + 1.2), (hw * .7, hl + .6), (hw + .1, 0.0)]) s.world((sd * x, y, .05))], const Color(0xCCEAF6FF));
    }
  }

  /// Oturan ya da ayakta insan: gövde, kol ve kafa.
  void person(double x, double y, double z, Color top, {double lean = 0, double arm = .8, double armY = -.9, bool helmet = true, double bias = .4, double k = 1}) => s.part((x, y, z + 1), () {
    s.loft([(y - .35 * k + lean, .5 * k, z, z + 1.6 * k), (y + .35 * k + lean * .4, .55 * k, z, z + 1.5 * k)], top, x: x, ch: .3);
    for (final sd in [-1.0, 1.0]) {
      s.bar((x + sd * .5 * k, y + lean * .7, z + 1.3 * k), (x + sd * arm * .8 * k, y + armY * k, z + .75 * k), .3 * k, Mesh3D.shade(top, .85));
    }
    if (helmet) {
      s.revolve(2, (x, y + lean * 1.3, z + 2.05 * k), [(-.45 * k, .36 * k), (-.1 * k, .5 * k), (.25 * k, .44 * k), (.5 * k, 0)], v.helmet, n: 8, color: (g, r) => r == 1 ? v.helmetStripe : v.helmet);
    } else {
      s.ball((x, y + lean * 1.3, z + 2.05 * k), .42 * k, const Color(0xFFE0B08A));
      s.revolve(2, (x, y + lean * 1.3, z + 2.2 * k), [(0, .44 * k), (.3 * k, .3 * k), (.34 * k, 0)], v.helmetStripe, n: 8);
    }
  }, bias: bias);

  void plate(double y, double z, [double k = .16]) {
    if (s.fine) s.text('EMU', (-5.5 * k, y, z), (k, 0, 0), (0, 0, -k), _light, (0, 0, z));
  }

  void wheels4(double x, double yf, double yr, double r, double w, Color rim, {int spokes = 5}) {
    for (final sd in [-1.0, 1.0]) {
      s.wheel(sd * x, sd, yf, r, w, rim, spokes: spokes, spin: spin);
      s.wheel(sd * x, sd, yr, r, w, rim, spokes: spokes, spin: spin);
    }
  }

  /// Palet: yanları yuvarlak bant ve içindeki tekerler.
  void track(double x, double sd, double y0, double y1, double h, double w, {double bias = 0}) => s.part((x, (y0 + y1) / 2, h / 2), () {
    final pts = [(y0 + h * .5, 0.0), (y0, h * .5), (y0 + h * .3, h), (y1 - h * .3, h), (y1, h * .5), (y1 - h * .5, 0.0)];
    final inn = (x, (y0 + y1) / 2, h / 2);
    for (final e in [-1.0, 1.0]) {
      s.face([for (final (y, z) in pts) (x + e * w / 2, y, z)], _black, inn);
    }
    for (var i = 0; i < pts.length; i++) {
      final p = pts[i], q = pts[(i + 1) % pts.length];
      const n = 3;
      for (var j = 0; j < n; j++) {
        (double, double) m(double k) => (p.$1 + (q.$1 - p.$1) * k, p.$2 + (q.$2 - p.$2) * k);
        final c = m(j / n), d = m((j + 1) / n);
        s.face([(x - w / 2, c.$1, c.$2), (x + w / 2, c.$1, c.$2), (x + w / 2, d.$1, d.$2), (x - w / 2, d.$1, d.$2)], (i * n + j).isEven ? const Color(0xFF2B2B31) : const Color(0xFF3A3A42), inn);
      }
    }
    for (var i = 0; i < 4; i++) {
      final y = y0 + h * .7 + (y1 - y0 - h * 1.4) * i / 3;
      s.face([for (var j = 0; j < 8; j++) (x + sd * (w / 2 + .03), y + cos(j * pi / 4) * h * .3, h * .42 + sin(j * pi / 4) * h * .3)], _grey, inn);
    }
  }, bias: bias);

  /// İki tekerlekli iskelet için ince teker.
  void thin(double y, double r, double w, Color rim, {int spokes = 10}) => s.part((0, y, r), () {
    s.tread(w / 2, 1, y, r, w);
    for (final sd in [-1.0, 1.0]) {
      s.rim(sd * w / 2, sd, y, r, rim, spokes: spokes, spin: spin, size: .82);
    }
  });

  void rotor(P3 o, double r, int n, double sp, {double w = .5}) => s.part(o, () {
    s.m.poly([for (var i = 0; i < 14; i++) s.world((o.$1 + cos(i * pi / 7) * r, o.$2 + sin(i * pi / 7) * r, o.$3))], const Color(0x22FFFFFF));
    for (var i = 0; i < n; i++) {
      final t = time * sp + i * 2 * pi / n;
      final d = (cos(t), sin(t));
      s.sheet([
        (o.$1 - d.$2 * w / 2, o.$2 + d.$1 * w / 2, o.$3),
        (o.$1 + d.$1 * r - d.$2 * w / 2, o.$2 + d.$2 * r + d.$1 * w / 2, o.$3 + .1),
        (o.$1 + d.$1 * r + d.$2 * w / 2, o.$2 + d.$2 * r - d.$1 * w / 2, o.$3 + .1),
        (o.$1 + d.$2 * w / 2, o.$2 - d.$1 * w / 2, o.$3),
      ], _black);
    }
    s.ball(o, .32, _grey, n: 6);
  }, bias: 1);

  /// Dikey pervane (arkadan iten ya da önden çeken).
  void prop(P3 o, double r, {bool cage = false}) => s.part(o, () {
    s.m.poly([for (var i = 0; i < 14; i++) s.world((o.$1 + cos(i * pi / 7) * r, o.$2, o.$3 + sin(i * pi / 7) * r))], const Color(0x33E6F0FA));
    for (var i = 0; i < 2; i++) {
      final t = time * 30 + i * pi / 2;
      s.bar((o.$1 - cos(t) * r * .95, o.$2, o.$3 - sin(t) * r * .95), (o.$1 + cos(t) * r * .95, o.$2, o.$3 + sin(t) * r * .95), .3, _black);
    }
    if (cage) {
      for (var i = 0; i < 14; i++) {
        final t0 = i * pi / 7, t1 = (i + 1) * pi / 7;
        s.bar((o.$1 + cos(t0) * r, o.$2, o.$3 + sin(t0) * r), (o.$1 + cos(t1) * r, o.$2, o.$3 + sin(t1) * r), .24, a);
      }
    }
  });

  /// Dört ayaklı hayvan. Dönüş: gövde boyunca parçalar, yürüyen bacaklar.
  void beast(double x, double y, double k, Color c, {double leg = 2.2, double len = 2.2, double girth = .75, double neck = 1.6, double neckUp = 1.6, double head = .8, Color? mane, Color? muzzle, bool hump = false, bool dog = false, double ph = 0, Color? hoof}) {
    final z0 = leg * k, l = len * k, g = girth * k;
    for (final (fy, sd, p) in [(-1.0, -1.0, 0.0), (-1.0, 1.0, pi), (1.0, -1.0, pi * .8), (1.0, 1.0, -.2)]) {
      final t = sin(time * (dog ? 16 : 11) + p + ph), hx = x + sd * g * .55, hy = y + fy * l * .72;
      s.part((hx, hy, z0 * .5), () {
        final kn = (hx, hy + t * .5 * k - fy * .1 * k, z0 * .52), ft = (hx, hy + t * 1.0 * k, max(0.0, cos(time * (dog ? 16 : 11) + p + ph)) * .5 * k + .1);
        s.bar((hx, hy, z0 + g * .4), kn, .52 * k, Mesh3D.shade(c, .82));
        s.bar(kn, ft, .34 * k, Mesh3D.shade(c, .72));
        s.ball((ft.$1, ft.$2 - .06 * k, ft.$3 + .06), .24 * k, hoof ?? Mesh3D.shade(c, .5), n: 6);
      });
    }
    s.part((x, y, z0 + g), () {
      s.loft([
        (y - l * 1.06, g * .5, z0 + g * .5, z0 + g * 1.7),
        (y - l * .75, g * .95, z0 + g * .05, z0 + g * 2.05),
        (y - l * .1, g * .92, z0 - g * .02, z0 + g * 1.9),
        (y + l * .55, g * 1.0, z0 + g * .12, z0 + g * 2.05),
        (y + l * .98, g * .6, z0 + g * .5, z0 + g * 1.75),
      ], c, x: x, ch: .4, cb: .4);
      if (hump) s.revolve(2, (x, y - l * .05, z0 + g * 1.7), [(0, g * .95), (g * .8, g * .7), (g * 1.25, 0)], Mesh3D.shade(c, .94), n: 8);
    });
    // Boyun ve baş
    final n0 = (x, y - l * .9, z0 + g * 1.35), n1 = (x, y - l * .9 - neck * k * .75, z0 + g * 1.4 + neckUp * k);
    s.part(((n0.$1), n1.$2, n1.$3), () {
      final hw = g * (dog ? .5 : .42);
      s.loft([(n1.$2 - .1 * k, hw * .8, n1.$3 - .55 * k, n1.$3 + .3 * k), ((n0.$2 + n1.$2) / 2, hw, (n0.$3 + n1.$3) / 2 - .75 * k, (n0.$3 + n1.$3) / 2 + .35 * k), (n0.$2 + .3 * k, hw * 1.3, n0.$3 - .8 * k, n0.$3 + .55 * k)], c, x: x, ch: .3);
      if (mane != null) s.bar((x, n0.$2 + .2 * k, n0.$3 + .7 * k), (x, n1.$2 + .1 * k, n1.$3 + .55 * k), .4 * k, mane);
      final hz = n1.$3 + .1 * k, hl = head * k * 1.5;
      s.loft([(n1.$2 - hl, .24 * k, hz - .5 * k, hz - .05 * k), (n1.$2 - hl * .5, .32 * k, hz - .5 * k, hz + .2 * k), (n1.$2 + .15 * k, .4 * k, hz - .45 * k, hz + .42 * k)], c, x: x, ch: .3, capF: muzzle ?? Mesh3D.shade(c, .6));
      for (final sd in [-1.0, 1.0]) {
        s.sheet([(x + sd * .12 * k, n1.$2, hz + .35 * k), (x + sd * .38 * k, n1.$2, hz + .3 * k), (x + sd * .3 * k, n1.$2 - .05 * k, hz + (dog ? .85 : .8) * k)], Mesh3D.shade(c, .85));
      }
    }, bias: .2);
    // Kuyruk
    final sw = sin(time * 6 + ph) * .3 * k;
    s.part((x, y + l * 1.2, z0 + g), () => dog
        ? s.bar((x, y + l * .95, z0 + g * 1.6), (x + sw, y + l * 1.35, z0 + g * 2.6), .34 * k, mane ?? c)
        : s.bar((x, y + l * .95, z0 + g * 1.6), (x + sw, y + l * 1.35, z0 + g * .1), (hump ? .2 : .45) * k, mane ?? c));
  }

  void draw(String kind) {
    switch (kind) {
      case 'boat':
        water(2.6, 7.5);
        s.part((0, 0, .9), () {
          s.loft([(-7.8, .12, 1.5, 2.3), (-5.4, 1.5, .5, 2.2), (-2, 2.4, .1, 2.0), (3, 2.6, .1, 1.9), (6.4, 2.4, .1, 1.9)], b, ch: .1, cb: .45, color: (bd, g) => bd == 0 ? a : null);
          s.face([(-1.8, .2, 2.05), (1.8, .2, 2.05), (1.9, 6.0, 2.0), (-1.9, 6.0, 2.0)], _wood, (0, 3, 0));
        }, bias: -4);
        s.part((0, -.6, 2.6), () {
          s.sheet([(-1.9, .1, 2.0), (1.9, .1, 2.0), (1.4, .8, 3.3), (-1.4, .8, 3.3)], const Color(0xBB6E93AE));
          s.bar((-1.4, .8, 3.3), (1.4, .8, 3.3), .16, _steel);
        });
        for (final sd in [-1.0, 1.0]) {
          s.box(sd * .95 - .6, 2.6, sd * .95 + .6, 3.2, 1.9, 3.3, _light, t: (.1, .1, 0));
        }
        person(-.95, 2.2, 1.9, a, helmet: false);
        s.box(-1.0, 6.2, 1.0, 7.4, 1.0, 3.0, _black, t: (.2, .1, .3));
        s.part((0, 7.45, 2.2), () => plate(7.45, 2.4, .13));
      case 'kano':
        water(1.2, 7.4);
        s.part((0, 0, .8), () {
          s.loft([(-7.6, .06, 1.1, 2.0), (-5, .8, .35, 1.6), (0, 1.25, .1, 1.35), (5, .8, .35, 1.6), (7.6, .06, 1.1, 2.0)], b, ch: .06, cb: .5);
          s.face([(-.4, -4.6, 1.62), (.4, -4.6, 1.62), (1.0, 0, 1.42), (.4, 4.6, 1.62), (-.4, 4.6, 1.62), (-1.0, 0, 1.42)], const Color(0xFF4A2E18), (0, 0, 0));
        }, bias: -4);
        for (final y in [-2.8, 0.2, 2.9]) {
          s.box(-.95, y, .95, y + .35, 1.3, 1.46, _wood);
        }
        person(0, .6, 1.4, a, helmet: false, armY: -.7);
        final st = sin(time * 5);
        s.part((1.0, -.2, 2.4), () {
          s.bar((-.7, .1, 3.3), (1.9, -.6 + st, .7), .18, _wood);
          s.sheet([(1.7, -.75 + st, .9), (2.1, -.55 + st, .9), (2.4, -.75 + st, -.1), (2.0, -.95 + st, -.1)], _wood);
        }, bias: 1);
      case 'sail':
        water(2.1, 7.4);
        s.part((0, 0, .9), () {
          s.loft([(-7.6, .08, 1.4, 2.2), (-4.5, 1.3, .4, 2.0), (0, 2.1, .1, 1.9), (4.5, 1.9, .1, 1.9), (6.6, 1.4, .3, 2.0)], b, ch: .08, cb: .5, color: (bd, g) => bd == 0 ? a : null);
          s.face([(-1.1, 2.6, 1.98), (1.1, 2.6, 1.98), (1.1, 5.8, 2.0), (-1.1, 5.8, 2.0)], _wood, (0, 3, 0));
        }, bias: -4);
        s.box(-1.0, -2.6, 1.0, 2.2, 1.9, 2.8, _light, t: (.2, .8, .1));
        if (!v.feats.contains('riderless')) person(-.9, 4.6, 1.9, a, helmet: false);
        s.part((0, 0, 9), () {
          s.bar((0, -1.6, 2.4), (0, -1.6, 16.5), .24, _steel);
          s.bar((0, -1.6, 3.6), (1.5, 5.2, 3.5), .24, _steel);
          // Ana yelken: şişkin, beş dilim
          const n = 5;
          P3 pt(double k, double e) => (sin(e * pi) * .9 * (1 - k) + 1.5 * e * (1 - k), -1.55 + e * 6.7 * (1 - k * .96), 3.8 + k * 12.4);
          for (var i = 0; i < n; i++) {
            for (var j = 0; j < 3; j++) {
              s.sheet([pt(i / n, j / 3), pt((i + 1) / n, j / 3), pt((i + 1) / n, (j + 1) / 3), pt(i / n, (j + 1) / 3)], i == 1 ? a : const Color(0xFFF7F3E8));
            }
          }
          // Flok
          s.sheet([(0, -7.3, 2.3), (.9, -3.8, 5.5), (0, -1.7, 13.0)], const Color(0xFFFDFBF2));
          s.sheet([(0, -7.3, 2.3), (.9, -3.8, 5.5), (.7, -1.6, 3.2)], const Color(0xFFFDFBF2));
        }, bias: 1);
      case 'catamaran':
        water(4.2, 7.0);
        for (final sd in [-1.0, 1.0]) {
          s.part((sd * 3.3, 0, .9), () => s.loft([(-7.4, .06, 1.2, 2.2), (-4.5, .55, .3, 2.0), (0, .75, .05, 1.8), (6.6, .65, .1, 1.8)], b, x: sd * 3.3, ch: .15, cb: .4, color: (bd, g) => bd == 0 ? a : null));
        }
        s.box(-3.2, -2.2, 3.2, 5.6, 1.7, 2.1, _light);
        s.part((0, -3.8, 1.8), () => s.sheet([(-2.8, -5.6, 1.7), (2.8, -5.6, 1.7), (2.8, -2.2, 1.8), (-2.8, -2.2, 1.8)], const Color(0xAA4A5560)));
        s.box(-2.3, -1.2, 2.3, 3.4, 2.1, 3.7, _light, t: (.4, 1.0, .3));
        s.part((0, -.4, 3), () => s.face([(-1.9, -.82, 2.7), (1.9, -.82, 2.7), (1.75, -.42, 3.4), (-1.75, -.42, 3.4)], _glass, (0, 2, 2.5)), bias: 1);
        person(1.4, 4.4, 2.1, a, helmet: false);
        s.part((0, 0, 9), () {
          s.bar((0, -.8, 3.6), (0, -.8, 17), .28, _steel);
          for (var i = 0; i < 6; i++) {
            P3 pt(double k, double e) => (sin(e * pi) * .8 * (1 - k) + e * (1 - k), -.7 + e * 6.2 * (1 - k * k * .8), 4.6 + k * 12.2);
            for (var j = 0; j < 2; j++) {
              s.sheet([pt(i / 6, j / 2), pt((i + 1) / 6, j / 2), pt((i + 1) / 6, (j + 1) / 2), pt(i / 6, (j + 1) / 2)], i.isEven ? const Color(0xFFF7F3E8) : Mesh3D.shade(a, 1.2));
            }
          }
          s.sheet([(0, -6.0, 2.2), (1.0, -3, 5.5), (0, -.9, 13.5)], const Color(0xFFFDFBF2));
        }, bias: 1);
      case 'icebreaker':
        water(3.0, 9);
        for (final (x, y, r) in [(-3.8, -7.6, .9), (4.0, -5.8, 1.1), (-4.4, -2.0, .8), (3.4, -9.2, .8), (4.6, 1.5, .7)]) {
          s.box(x - r, y - r, x + r, y + r * .8, 0, .5, const Color(0xFFEAF6FF), t: (.2, .2, .1));
        }
        s.part((0, 0, 2), () => s.loft([(-9.2, .3, 2.8, 4.8), (-7.2, 1.9, 1.0, 4.4), (-3.5, 2.8, .1, 3.9), (4, 2.9, .1, 3.7), (8.4, 2.4, .3, 3.8)], b, ch: .05, cb: .28, color: (bd, g) => bd == 0 ? _black : (bd == 3 ? const Color(0xFF3E6A4A) : null)), bias: -5);
        s.box(-2.2, -3.6, 2.2, .8, 3.8, 6.4, _light, t: (.1, .2, .1));
        s.box(-2.5, -3.2, 2.5, -.6, 6.4, 7.8, _light, t: (.1, .2, .1), bias: .8);
        s.part((0, -3.2, 7.2), () {
          for (final (z, y) in [(7.0, -3.24), (5.2, -3.62)]) {
            s.face([(-2.1, y + .0, z), (2.1, y, z), (2.1, y + .06, z + .5), (-2.1, y + .06, z + .5)], _glass, (0, 0, 6));
          }
          for (final sd in [-1.0, 1.0]) {
            s.face([(sd * 2.46, -3.0, 7.0), (sd * 2.46, -.8, 7.0), (sd * 2.44, -.8, 7.5), (sd * 2.44, -3.0, 7.5)], _glass, (0, -2, 7));
          }
        }, bias: 1.6);
        s.box(-1.0, 1.6, 1.0, 3.4, 3.7, 7.2, a, t: (.1, .2, .1));
        s.box(-1.02, 1.6, 1.02, 3.4, 7.2, 7.8, _black, bias: .6);
        s.part((0, -2, 9), () {
          s.bar((0, -1.8, 7.8), (0, -1.8, 10.8), .3, _steel);
          s.bar((-1, -1.8, 9.9), (1, -1.8, 9.9), .24, _steel);
        }, bias: 1.6);
        s.part((0, 5.8, 5), () {
          s.bar((0, 5.6, 3.7), (0, 5.6, 6.6), .4, const Color(0xFFE8A01C));
          s.bar((0, 5.6, 6.4), (.4, 8.6, 7.2), .3, const Color(0xFFE8A01C));
        });
      case 'jetski':
        water(1.4, 4.6);
        s.part((0, 0, 1), () {
          s.loft([(-4.8, .1, 1.0, 1.8), (-3.4, 1.0, .35, 1.9), (-.6, 1.5, .1, 1.9), (4.0, 1.4, .1, 1.5)], b, ch: .25, cb: .4, color: (bd, g) => bd == 0 ? _black : (bd == 2 ? a : null));
          plate(4.05, 1.3, .12);
        }, bias: -2);
        s.part((0, -1.6, 2.3), () => s.loft([(-3.2, .4, 1.6, 2.1), (-1.8, .8, 1.6, 3.0), (-.6, .55, 1.7, 3.3)], b, ch: .4, color: (bd, g) => bd == 3 ? a : null));
        s.part((0, 1.4, 2.2), () => s.loft([(-.4, .5, 1.6, 2.6), (1.4, .55, 1.5, 2.6), (3.2, .5, 1.4, 2.5)], _black, ch: .3));
        s.part((0, -.8, 3.4), () => s.bar((-1.1, -.6, 3.45), (1.1, -.6, 3.45), .22, _black));
        person(0, 1.0, 2.6, a, lean: -.35, armY: -1.4, arm: 1.2);
        s.part((0, 6, .8), () {
          for (var i = 0; i < 3; i++) {
            final k = (time * 3 + i / 3) % 1;
            s.ball((0, 5 + k * 2.4, .6 + sin(k * pi) * 1.8), .6 - k * .3, const Color(0xFFEAF6FF), n: 6);
          }
        });
      case 'sub':
        s.m.poly([for (var i = 0; i < 12; i++) s.world((cos(i * pi / 6) * 3.6, sin(i * pi / 6) * 8.2, .03))], const Color(0xAA2A7AB4));
        s.part((0, 0, 1.9), () {
          s.revolve(1, (0, 0, 1.9), [(-6.4, 0), (-6.0, .9), (-4.8, 1.6), (-2, 2.0), (2.4, 2.0), (5.0, 1.3), (6.8, .4)], b, n: 12, color: (g, r) => r == 3 && (g == 2 || g == 3) ? Mesh3D.shade(b, .96) : (r == 5 ? a : b));
          for (final sd in [-1.0, 1.0]) {
            for (final y in [-3.2, -.6, 1.8]) {
              s.face([for (var i = 0; i < 8; i++) (sd * 2.06, y + cos(i * pi / 4) * .6, 2.1 + sin(i * pi / 4) * .6)], _steel, (0, y, 2));
              s.face([for (var i = 0; i < 8; i++) (sd * 2.1, y + cos(i * pi / 4) * .42, 2.1 + sin(i * pi / 4) * .42)], const Color(0xFF7CC8E8), (0, y, 2));
            }
          }
        }, bias: -1);
        // Öndeki büyük kubbe cam
        s.part((0, -5.8, 1.9), () => s.revolve(1, (0, -5.6, 1.9), [(-1.4, 0), (-1.0, .8), (-.2, 1.25)], const Color(0xFF7CC8E8), n: 10), bias: .4);
        s.part((0, -.6, 4.2), () {
          s.loft([(-1.9, .5, 3.5, 5.2), (-.8, .95, 3.5, 5.3), (1.0, .7, 3.5, 5.2)], a, ch: .12);
          s.bar((0, -.8, 5.2), (0, -.8, 7.0), .26, _black);
          s.bar((0, -.8, 6.9), (0, -1.5, 6.9), .3, _black);
        }, bias: .6);
        for (final sd in [-1.0, 1.0]) {
          s.part((sd * 1.6, 5.6, 2), () => s.sheet([(sd * .6, 4.8, 1.9), (sd * 2.6, 5.6, 1.9), (sd * 2.6, 6.6, 1.9), (sd * .5, 6.4, 1.9)], a));
        }
        s.part((0, 5.6, 3), () => s.sheet([(0, 4.8, 2.6), (0, 5.8, 4.4), (0, 6.6, 4.4), (0, 6.5, 2.2)], a));
        prop((0, 7.2, 1.9), 1.2);
      case 'heli':
        shadow(2.4, 5, 1.2, 1.0);
        final h = 3.4 + sin(time * 2) * .2;
        s.part((0, 4.6, h + 1.9), () {
          s.revolve(1, (0, 0, h + 1.8), [(1.4, .8), (4.4, .42), (8.2, .22)], b, n: 8);
          s.sheet([(0, 7.2, h + 1.8), (0, 8.4, h + 4.0), (0, 9.0, h + 4.0), (0, 8.4, h + 1.6)], a);
          s.sheet([(-1.2, 7.0, h + 1.8), (1.2, 7.0, h + 1.8), (1.2, 7.7, h + 1.8), (-1.2, 7.7, h + 1.8)], a);
        });
        s.part((.4, 8.2, h + 2), () {
          final t = time * 40;
          s.bar((.3, 8.2 - cos(t) * 1.2, h + 2 - sin(t) * 1.2), (.3, 8.2 + cos(t) * 1.2, h + 2 + sin(t) * 1.2), .22, _black);
        }, bias: .6);
        s.part((0, -.8, h + 1.5), () {
          s.loft([(-4.2, .5, h + .7, h + 1.7), (-3.2, 1.35, h + .2, h + 2.8), (-1.2, 1.75, h, h + 3.4), (1.0, 1.6, h, h + 3.4), (2.4, .8, h + .9, h + 3.0)], b, ch: .34, cb: .25, gloss: .15, color: (bd, g) => g <= 1 && bd >= 1 ? _glass : (g == 2 && bd == 1 ? _glass : (bd == 0 ? a : null)));
        }, bias: .5);
        s.part((0, .2, h + 3.8), () => s.bar((0, .2, h + 3.2), (0, .2, h + 4.4), .4, _black), bias: 1);
        for (final sd in [-1.0, 1.0]) {
          s.part((sd * 1.6, -.4, h - .7), () {
            s.bar((sd * 1.6, -3.4, h - .9), (sd * 1.6, 2.4, h - 1.0), .22, _black);
            s.bar((sd * 1.6, -3.4, h - .9), (sd * 1.6, -3.9, h - .5), .22, _black);
            s.bar((sd * 1.1, -1.8, h + .2), (sd * 1.6, -1.8, h - .95), .2, _black);
            s.bar((sd * 1.1, 1.0, h + .2), (sd * 1.6, 1.0, h - .95), .2, _black);
          });
        }
        rotor((0, .2, h + 4.4), 7.4, 4, 18);
      case 'plane':
        water(2.8, 5);
        for (final sd in [-1.0, 1.0]) {
          s.part((sd * 2.2, .2, .7), () {
            s.loft([(-5.2, .12, .8, 1.3), (-3.6, .6, .15, 1.3), (1.4, .6, .1, 1.2), (4.6, .15, .7, 1.1)], _light, x: sd * 2.2, ch: .3, cb: .3);
            s.bar((sd * 2.2, -2.2, 1.2), (sd * .8, -1.8, 3.0), .2, _steel);
            s.bar((sd * 2.2, 1.4, 1.2), (sd * .8, 1.2, 3.0), .2, _steel);
          });
        }
        s.part((0, .8, 3.6), () {
          s.loft([(-5.0, .75, 2.7, 4.1), (-4.0, .95, 2.5, 4.3), (-2.6, 1.0, 2.5, 5.0), (.6, .95, 2.5, 5.0), (3.4, .5, 3.1, 4.3), (7.0, .16, 3.8, 4.2)], b, ch: .25, color: (bd, g) => (g == 2 && bd >= 1 && bd < 3) || (g == 1 && bd == 3) ? _glass : (bd == 1 ? a : null));
        });
        s.part((0, -1.0, 5.4), () {
          s.boxNow(-8.6, -2.4, 8.6, .4, 5.05, 5.35, b, t: (.4, .3, .1));
          for (final sd in [-1.0, 1.0]) {
            s.bar((sd * 4.6, -1.2, 5.1), (sd * .9, -1.0, 2.8), .2, _steel);
            s.face([(sd * 7.2, -2.1, 5.38), (sd * 8.2, -2.1, 5.38), (sd * 8.2, .3, 5.38), (sd * 7.2, .3, 5.38)], a, (0, 0, 0));
          }
        }, bias: .8);
        s.part((0, 6.2, 4.6), () {
          s.boxNow(-2.8, 5.8, 2.8, 7.1, 4.1, 4.25, b);
          s.sheet([(0, 5.2, 4.2), (0, 6.6, 6.4), (0, 7.4, 6.4), (0, 7.2, 4.0)], a);
        });
        prop((0, -5.3, 3.4), 1.9);
      case 'gyro':
        shadow(2, 4);
        for (final (x, y) in [(0.0, -3.2), (-1.9, 1.8), (1.9, 1.8)]) {
          s.wheel(x + (x == 0 ? .2 : 0), x < 0 ? -1 : 1, y, .7, .4, _steel);
        }
        s.part((0, 1.8, 1.2), () {
          s.bar((-1.8, 1.8, .7), (-.6, 1.2, 1.7), .22, _black);
          s.bar((1.8, 1.8, .7), (.6, 1.2, 1.7), .22, _black);
        });
        s.part((0, -1, 2), () => s.loft([(-4.6, .15, 1.4, 1.9), (-3.4, .75, .9, 2.4), (-1.6, 1.0, .9, 2.7), (.6, .95, .9, 2.8), (2.0, .5, 1.2, 3.2)], b, ch: .3, color: (bd, g) => bd == 0 ? a : null));
        s.part((0, -2.4, 3), () => s.sheet([(-.7, -2.6, 2.5), (.7, -2.6, 2.5), (.5, -1.8, 3.8), (-.5, -1.8, 3.8)], const Color(0xBB6E93AE)));
        person(0, -.4, 2.0, a);
        s.part((0, 1.4, 5), () => s.bar((0, 1.4, 2.8), (0, .8, 6.8), .34, _black), bias: .3);
        prop((0, 2.6, 2.9), 1.8);
        s.part((0, 5, 2), () {
          s.bar((0, 1.8, 1.5), (0, 6.2, 1.7), .26, _black);
          for (final x in [-1.1, 0.0, 1.1]) {
            s.sheet([(x, 5.4, 1.7), (x, 6.0, 3.5), (x, 6.9, 3.5), (x, 6.8, 1.7)], a);
          }
          s.boxNow(-1.2, 5.6, 1.2, 6.8, 1.65, 1.78, b);
        });
        rotor((0, .8, 6.9), 6.8, 2, 14);
      case 'paramotor':
        shadow(1.4, 1.4, 1.5, 1.5);
        final h = 2.6 + sin(time * 2) * .25;
        person(0, 0, h, b, k: 1.25, armY: .1, arm: 1.3);
        s.part((0, .2, h - .6), () {
          for (final sd in [-1.0, 1.0]) {
            s.bar((sd * .35, 0, h), (sd * .4, -1.4, h - .3), .45, _black);
            s.bar((sd * .4, -1.4, h - .3), (sd * .4, -1.8, h - 1.7), .36, _black);
          }
        });
        prop((0, 1.1, h + 1.2), 1.9, cage: true);
        // Kubbe kanat: dilimli renkler
        s.part((0, .4, h + 11), () {
          const n = 9;
          P3 w(double e, double y) => (sin(e) * 8.2, y, h + 3.0 + cos(e) * 8.0);
          for (var i = 0; i < n; i++) {
            final e0 = -1.15 + 2.3 * i / n, e1 = -1.15 + 2.3 * (i + 1) / n;
            final c = [b, _light, a][i % 3];
            s.sheet([w(e0, -1.6), w(e1, -1.6), w(e1, 2.0), w(e0, 2.0)], c);
            s.sheet([w(e0, -1.6), w(e1, -1.6), (w(e1, 0).$1, -1.6, w(e1, 0).$3 + .5), (w(e0, 0).$1, -1.6, w(e0, 0).$3 + .5)], Mesh3D.shade(c, .7));
            s.bar(w(e0, .2), (e0 < 0 ? -.5 : .5, 0, h + 2.2), .05, const Color(0xAA20242A));
          }
        }, bias: 2);
      case 'balloon':
        s.m.poly([for (var i = 0; i < 12; i++) s.world((cos(i * pi / 6) * 3.6 + 1.2, sin(i * pi / 6) * 3.6 + 1.2, .03))], const Color(0x44000000));
        final h = 1.6 + sin(time * 1.4) * .3;
        s.part((0, 0, h + .8), () {
          s.boxNow(-1.2, -1.2, 1.2, 1.2, h, h + 1.5, _wood, t: (-.1, -.1, -.1));
          s.boxNow(-1.35, -1.35, 1.35, 1.35, h + 1.4, h + 1.65, const Color(0xFF5E3E20));
          for (final (x, y) in [(-1.1, -1.1), (1.1, -1.1), (1.1, 1.1), (-1.1, 1.1)]) {
            s.bar((x, y, h + 1.6), (x * 1.1, y * 1.1, h + 4.4), .1, _black);
          }
          s.ball((0, 0, h + 3.4), .4 + sin(time * 20) * .08, const Color(0xFFFFB13A), n: 6);
        });
        person(0, 0, h + .9, a, helmet: false, bias: .1);
        final cols = [b, const Color(0xFFF2C21C), _light, const Color(0xFF1F6FD1)];
        s.part((0, 0, h + 10), () => s.revolve(2, (0, 0, h + 4.4), [(0, 1.5), (2.0, 3.0), (4.4, 4.9), (7.0, 5.5), (9.4, 4.7), (11.2, 2.8), (12, 0)], b, n: 14, color: (g, r) => cols[g % 4]), bias: 1);
      case 'hover':
        shadow(3.6, 6.4);
        s.part((0, 0, 1), () => s.loft([(-6.6, 2.2, .1, 1.7), (-5.2, 3.3, 0, 2.0), (5.0, 3.5, 0, 2.0), (6.4, 2.8, .1, 1.8)], _black, ch: .5, cb: -.02), bias: -4);
        s.part((0, -.6, 2.6), () => s.loft([(-5.0, 1.6, 1.9, 2.4), (-3.6, 2.3, 1.9, 3.0), (4.4, 2.5, 1.9, 2.8)], b, ch: .25, color: (bd, g) => bd == 1 ? a : null), bias: -2);
        s.part((0, -.8, 3.8), () => s.loft([(-3.4, 1.4, 2.8, 3.1), (-2.2, 1.8, 2.8, 4.8), (1.8, 1.8, 2.8, 4.9), (2.4, 1.6, 2.8, 4.4)], _light, ch: .2, color: (bd, g) => g == 0 || bd == 1 ? _glass : null));
        for (final sd in [-1.0, 1.0]) {
          prop((sd * 1.7, 4.6, 4.2), 1.5, cage: true);
          s.part((sd * 1.7, 5.4, 4.2), () => s.sheet([(sd * 1.7, 5.0, 3.0), (sd * 1.7, 5.0, 5.4), (sd * 1.7, 6.0, 5.4), (sd * 1.7, 6.0, 3.0)], a));
        }
      case 'unimog':
        shadow(3.2, 7);
        wheels4(3.2, -4.2, 3.4, 1.75, 1.1, _steel, spokes: 6);
        s.box(-1.4, -6.4, 1.4, 6.6, 1.5, 2.3, _black, bias: -3);
        // Kısa burun + dik kabin
        s.box(-2.3, -7.0, 2.3, -4.6, 2.2, 4.4, b, t: (.2, .5, 0));
        s.box(-3.0, -4.7, 3.0, -1.0, 2.4, 4.6, b);
        s.part((0, -2.8, 5.6), () {
          s.boxNow(-3.0, -4.7, 3.0, -1.0, 4.6, 7.2, b, t: (.3, .7, .1));
          s.face([(-2.6, -4.6, 4.85), (2.6, -4.6, 4.85), (2.4, -4.14, 6.7), (-2.4, -4.14, 6.7)], _glass, (0, -2, 5));
          for (final sd in [-1.0, 1.0]) {
            s.face([(sd * 3.0, -4.1, 4.8), (sd * 3.0, -1.6, 4.8), (sd * 2.8, -1.6, 6.7), (sd * 2.8, -3.7, 6.7)], _glass, (0, -2, 5));
          }
          s.face([(-2.2, -.97, 5.0), (2.2, -.97, 5.0), (2.1, -1.06, 6.6), (-2.1, -1.06, 6.6)], _glass, (0, -2, 5));
        }, bias: .3);
        s.part((0, -7.0, 3.2), () {
          s.face([(-1.6, -7.02, 2.5), (1.6, -7.02, 2.5), (1.5, -6.7, 4.0), (-1.5, -6.7, 4.0)], _black, (0, 0, 3));
          for (final sd in [-1.0, 1.0]) {
            s.ball((sd * 1.9, -6.95, 3.2), .42, _lamp, n: 6);
          }
        }, bias: .3);
        for (final sd in [-1.0, 1.0]) {
          s.box(sd * 2.7 - .6, -6.2, sd * 2.7 + .6, -2.4, 3.6, 3.85, _black, t: (0, .5, .5));
        }
        s.box(-3.1, -.6, 3.1, 6.8, 2.8, 4.6, b);
        s.box(-2.8, -.4, 2.8, 6.5, 4.6, 4.65, const Color(0xFF6B4A2A), bias: .5);
        s.box(-1.6, 1.0, 1.4, 4.2, 4.6, 6.2, _wood, bias: 1);
        s.part((0, 6.9, 3), () {
          plate(6.85, 4.0, .2);
          for (final sd in [-1.0, 1.0]) {
            s.face([(sd * 2.2, 6.86, 2.9), (sd * 2.8, 6.86, 2.9), (sd * 2.8, 6.86, 3.3), (sd * 2.2, 6.86, 3.3)], _red, (0, 0, 3), flat: true);
          }
        }, bias: .5);
      case 'monster':
        shadow(5, 7.4);
        for (final sd in [-1.0, 1.0]) {
          for (final wy in [-4.6, 4.4]) {
            s.wheel(sd * 5.2, sd, wy, 2.9, 2.4, a, spokes: 6, spin: spin, size: .5);
          }
        }
        s.part((0, 0, 3.4), () {
          for (final wy in [-4.6, 4.4]) {
            s.bar((-3, wy, 2.9), (3, wy, 2.9), .6, _steel);
          }
          for (final sd in [-1.0, 1.0]) {
            s.bar((sd * 2, -4.6, 2.9), (sd * 1.4, -1.0, 5.0), .4, a);
            s.bar((sd * 2, 4.4, 2.9), (sd * 1.4, 1.0, 5.0), .4, a);
            s.bar((sd * 2.2, -4.6, 3.0), (sd * 1.6, -4.2, 5.6), .5, const Color(0xFFF2C21C));
            s.bar((sd * 2.2, 4.4, 3.0), (sd * 1.6, 4.2, 5.6), .5, const Color(0xFFF2C21C));
          }
        }, bias: -.5);
        s.part((0, 0, 6), () {
          s.loft([(-7.2, 2.5, 5.0, 6.7), (-6.4, 2.9, 4.8, 7.0), (-2.4, 3.0, 4.8, 7.3), (7.0, 3.0, 4.8, 7.3)], b, ch: .1, color: (bd, g) => bd == 0 ? a : null);
          // Alev deseni
          for (final sd in [-1.0, 1.0]) {
            for (var i = 0; i < 4; i++) {
              s.face([(sd * 3.04, -6.2 + i * 1.3, 5.6), (sd * 3.04, -6.2 + i * 1.3, 6.7), (sd * 3.04, -3.6 + i * 1.6, 6.3)], i.isEven ? const Color(0xFFFFB13A) : const Color(0xFFFF6A1A), (0, 0, 6), flat: true);
            }
          }
          s.face([(-2.2, -7.24, 5.4), (2.2, -7.24, 5.4), (2.2, -7.24, 6.5), (-2.2, -7.24, 6.5)], _black, (0, 0, 6));
          for (final sd in [-1.0, 1.0]) {
            s.face([(sd * 1.5, -7.28, 5.7), (sd * 2.2, -7.28, 5.7), (sd * 2.2, -7.28, 6.3), (sd * 1.5, -7.28, 6.3)], _lamp, (0, 0, 6), flat: true);
            s.face([(sd * 2.4, 7.04, 5.8), (sd * 2.9, 7.04, 5.8), (sd * 2.9, 7.04, 6.9), (sd * 2.4, 7.04, 6.9)], _red, (0, 0, 6), flat: true);
          }
          s.face([(-2.6, 2.4, 7.34), (2.6, 2.4, 7.34), (2.6, 6.7, 7.34), (-2.6, 6.7, 7.34)], _black, (0, 0, 0));
          plate(7.05, 6.6, .24);
        });
        s.part((0, -.2, 8.2), () {
          s.boxNow(-2.7, -2.6, 2.7, 2.0, 7.3, 9.3, b, t: (.5, 1.2, .3));
          s.face([(-2.3, -2.5, 7.5), (2.3, -2.5, 7.5), (2.0, -1.55, 9.0), (-2.0, -1.55, 9.0)], _glass, (0, 0, 8));
          s.face([(-2.2, 1.98, 7.5), (2.2, 1.98, 7.5), (2.0, 1.76, 9.0), (-2.0, 1.76, 9.0)], _glass, (0, 0, 8));
          for (final sd in [-1.0, 1.0]) {
            s.face([(sd * 2.68, -1.9, 7.5), (sd * 2.68, 1.4, 7.5), (sd * 2.3, 1.3, 9.0), (sd * 2.3, -1.2, 9.0)], _glass, (0, 0, 8));
          }
        }, bias: .6);
      case 'camper':
        shadow(3.2, 7.6);
        wheels4(3.1, -4.4, 3.8, 1.35, .9, _steel, spokes: 6);
        s.part((0, -5, 2.6), () => s.loft([(-7.6, 2.4, 1.4, 3.2), (-6.9, 2.8, 1.2, 3.6), (-4.6, 3.0, 1.2, 3.9), (-2.2, 3.0, 1.2, 3.9)], b, ch: .1, color: (bd, g) => bd == 0 ? _black : null));
        s.part((0, -4.0, 4.9), () {
          s.boxNow(-2.9, -5.2, 2.9, -2.2, 3.8, 5.9, b, t: (.3, 1.2, 0));
          s.face([(-2.4, -5.1, 4.0), (2.4, -5.1, 4.0), (2.2, -4.15, 5.7), (-2.2, -4.15, 5.7)], _glass, (0, -2, 4));
          for (final sd in [-1.0, 1.0]) {
            s.face([(sd * 2.88, -4.7, 4.0), (sd * 2.88, -2.6, 4.0), (sd * 2.66, -2.6, 5.6), (sd * 2.66, -4.0, 5.6)], _glass, (0, -2, 4));
          }
        }, bias: .4);
        // Yaşam kabini: sürücünün üstüne uzanan kutu
        s.part((0, 2.4, 4.8), () {
          s.boxNow(-3.2, -2.2, 3.2, 7.4, 1.8, 7.8, _light, t: (.1, 0, .1));
          for (final sd in [-1.0, 1.0]) {
            s.face([(sd * 3.24, -1.9, 3.3), (sd * 3.24, 7.2, 3.3), (sd * 3.24, 7.2, 3.9), (sd * 3.24, -1.9, 3.9)], a, (0, 2, 4));
            for (final (y0, y1) in [(-1.2, 1.4), (3.4, 6.2)]) {
              s.face([(sd * 3.24, y0, 5.0), (sd * 3.24, y1, 5.0), (sd * 3.2, y1, 6.5), (sd * 3.2, y0, 6.5)], _glass, (0, 2, 4));
            }
          }
          s.face([(-1.6, 7.44, 2.2), (.2, 7.44, 2.2), (.2, 7.4, 6.4), (-1.6, 7.4, 6.4)], const Color(0xFFD8D4C6), (0, 2, 4));
          s.face([(-1.3, 7.47, 4.6), (-.1, 7.47, 4.6), (-.1, 7.44, 6.0), (-1.3, 7.44, 6.0)], _glass, (0, 2, 4));
          for (final sd in [-1.0, 1.0]) {
            s.face([(sd * 2.6, 7.46, 2.2), (sd * 3.05, 7.46, 2.2), (sd * 3.05, 7.46, 3.1), (sd * 2.6, 7.46, 3.1)], _red, (0, 2, 4), flat: true);
          }
          plate(7.47, 7.2, .16);
        });
        s.box(-3.2, -5.0, 3.2, -2.1, 6.0, 7.8, _light, t: (.1, .9, 0), bias: .8);
        s.box(-1.2, 1.0, 1.2, 3.4, 7.8, 8.3, _grey, t: (.1, .1, .1), bias: 1);
        s.wheel(1.9, 1, 7.9, .1, .1, _black);
      case 'amphib':
        shadow(3, 6.8);
        for (final sd in [-1.0, 1.0]) {
          for (final wy in [-4.0, -.2, 3.6]) {
            s.wheel(sd * 3.1, sd, wy, 1.4, .9, const Color(0xFF4A5230), spokes: 0, spin: spin);
          }
        }
        // Tekne biçimli gövde
        s.part((0, 0, 2.8), () => s.loft([(-7.6, 1.5, 3.0, 4.2), (-5.6, 2.4, 1.4, 4.4), (-3.4, 2.7, 1.2, 4.4), (5.6, 2.7, 1.2, 4.3), (7.0, 2.4, 2.0, 4.2)], b, ch: .06, cb: .3, color: (bd, g) => g == 3 && bd == 2 ? a : null), bias: -.6);
        s.box(-1.9, -3.2, 1.9, .6, 4.4, 5.9, b, t: (.4, .9, .5));
        s.part((0, -2.8, 5.2), () {
          s.face([(-1.5, -3.0, 4.7), (1.5, -3.0, 4.7), (1.35, -2.5, 5.6), (-1.35, -2.5, 5.6)], _glass, (0, -1, 5));
          for (final sd in [-1.0, 1.0]) {
            s.ball((sd * 1.4, -6.9, 4.4), .34, _lamp, n: 6);
          }
        }, bias: .6);
        s.box(-2.0, 1.6, 2.0, 5.8, 4.3, 4.7, const Color(0xFF4A5230));
        s.part((0, 7.1, 2.6), () {
          for (final sd in [-1.0, 1.0]) {
            s.face([for (var i = 0; i < 8; i++) (sd * 1.2 + cos(i * pi / 4) * .7, 7.06, 2.7 + sin(i * pi / 4) * .7)], _black, (0, 0, 3));
            s.bar((sd * 1.2 - .6, 7.1, 2.7), (sd * 1.2 + .6, 7.1, 2.7), .24, const Color(0xFFC9A04A));
          }
        }, bias: .3);
        s.part((1.6, 1, 7), () => s.bar((1.6, 1.0, 5.4), (1.6, 1.6, 8.6), .1, _black));
      case 'snowcat':
        shadow(3.8, 6);
        for (final sd in [-1.0, 1.0]) {
          track(sd * 3.0, sd, -5.2, 5.2, 2.2, 1.7);
        }
        s.part((0, 0, 3), () => s.loft([(-4.8, 1.9, 1.4, 3.2), (-4.0, 2.4, 1.2, 3.8), (5.2, 2.4, 1.2, 3.8)], b, ch: .1, color: (bd, g) => bd == 0 ? _black : null));
        s.part((0, -1.6, 5.2), () {
          s.boxNow(-2.3, -4.0, 2.3, .8, 3.8, 6.6, b, t: (.3, .5, .1));
          s.face([(-2.0, -3.98, 4.0), (2.0, -3.98, 4.0), (1.85, -3.58, 6.2), (-1.85, -3.58, 6.2)], _glass, (0, -1, 5));
          for (final sd in [-1.0, 1.0]) {
            s.face([(sd * 2.32, -3.5, 4.1), (sd * 2.32, .3, 4.1), (sd * 2.1, .3, 6.2), (sd * 2.1, -3.2, 6.2)], _glass, (0, -1, 5));
          }
          s.face([(-1.8, .83, 4.3), (1.8, .83, 4.3), (1.7, .76, 6.1), (-1.7, .76, 6.1)], _glass, (0, -1, 5));
        }, bias: .4);
        s.box(-1.4, -2.6, 1.4, -1.8, 6.6, 7.0, const Color(0xFFFF9A2A), bias: 1);
        // Ön kar bıçağı ve arka freze
        s.part((0, -6.4, 1.4), () {
          s.sheet([(-3.9, -6.0, .2), (3.9, -6.0, .2), (3.9, -6.5, 2.4), (-3.9, -6.5, 2.4)], const Color(0xFFF2C21C));
          s.bar((-1.4, -6.1, 1.2), (-1.4, -4.6, 1.8), .3, _black);
          s.bar((1.4, -6.1, 1.2), (1.4, -4.6, 1.8), .3, _black);
        });
        s.box(-3.8, 5.8, 3.8, 6.8, .2, 1.2, _grey, t: (.1, .3, .1));
        s.part((0, 5.3, 3), () {
          plate(5.25, 3.3, .22);
          for (final sd in [-1.0, 1.0]) {
            s.face([(sd * 1.7, 5.24, 2.0), (sd * 2.2, 5.24, 2.0), (sd * 2.2, 5.24, 2.5), (sd * 1.7, 5.24, 2.5)], _red, (0, 0, 3), flat: true);
          }
        }, bias: .4);
      case 'snowmobile':
        shadow(1.8, 5);
        track(0, 1, .2, 4.8, 1.3, 1.3);
        for (final sd in [-1.0, 1.0]) {
          s.part((sd * 1.5, -3.4, .3), () {
            s.sheet([(sd * 1.5 - .28, -4.8, .7), (sd * 1.5 + .28, -4.8, .7), (sd * 1.5 + .28, -4.2, .12), (sd * 1.5 - .28, -4.2, .12)], a);
            s.boxNow(sd * 1.5 - .28, -4.2, sd * 1.5 + .28, -1.2, .06, .2, a);
            s.bar((sd * 1.5, -2.8, .2), (sd * .6, -2.4, 1.7), .22, _black);
          });
        }
        s.part((0, -1.4, 1.8), () => s.loft([(-4.2, .4, 1.1, 1.7), (-3.0, 1.0, .8, 2.5), (-1.2, 1.1, .8, 2.9), (.2, .7, .9, 2.4)], b, ch: .35, color: (bd, g) => bd == 0 ? _black : (bd == 2 ? a : null)));
        s.part((0, -2, 3.2), () => s.sheet([(-.75, -2.2, 2.7), (.75, -2.2, 2.7), (.55, -1.4, 3.8), (-.55, -1.4, 3.8)], const Color(0xAA30404E)));
        s.box(-.55, .1, .55, 4.4, 1.4, 2.5, _black, t: (.1, .2, .4));
        s.part((0, 4.5, 2), () => s.face([(-.4, 4.44, 1.6), (.4, 4.44, 1.6), (.4, 4.4, 1.95), (-.4, 4.4, 1.95)], _red, (0, 0, 2), flat: true), bias: .3);
        s.part((0, -.6, 3.2), () => s.bar((-1.1, -.7, 3.2), (1.1, -.7, 3.2), .2, _black));
        person(0, 1.3, 2.5, b, lean: -.3, armY: -1.8, arm: 1.2);
      case 'atv' || 'trackatv':
        shadow(2.4, 4.2);
        if (kind == 'atv') {
          for (final sd in [-1.0, 1.0]) {
            for (final wy in [-2.6, 2.6]) {
              s.wheel(sd * 2.4, sd, wy, 1.25, 1.2, _steel, spokes: 4, spin: spin, size: .5);
            }
          }
        } else {
          for (final sd in [-1.0, 1.0]) {
            for (final wy in [-2.7, 2.7]) {
              track(sd * 2.0, sd, wy - 1.9, wy + 1.9, 2.0, .9);
            }
          }
        }
        s.box(-1.0, -2.8, 1.0, 2.8, 1.0, 2.2, _black);
        for (final sd in [-1.0, 1.0]) {
          for (final wy in [-2.6, 2.6]) {
            s.box(sd > 0 ? .7 : -2.5, wy - 1.4, sd > 0 ? 2.5 : -.7, wy + 1.4, 2.7, 3.0, b, t: (.1, .5, .5), bias: .3);
          }
        }
        s.part((0, -2, 3), () => s.loft([(-3.8, .6, 1.8, 2.7), (-2.8, .95, 1.8, 3.4), (-.8, .7, 1.8, 3.5)], b, ch: .3, color: (bd, g) => bd == 3 ? a : null), bias: .4);
        s.box(-.65, -.7, .65, 2.4, 2.4, 3.3, _black, t: (.1, .3, .1), bias: .4);
        s.part((0, 3.2, 3.4), () {
          for (final y in [2.0, 2.8, 3.6]) {
            s.bar((-1.4, y, 3.4), (1.4, y, 3.4), .14, _black);
          }
          s.bar((-1.4, 2.0, 3.4), (-1.4, 3.6, 3.4), .14, _black);
          s.bar((1.4, 2.0, 3.4), (1.4, 3.6, 3.4), .14, _black);
          s.face([(-.5, 3.7, 2.6), (.5, 3.7, 2.6), (.5, 3.7, 2.9), (-.5, 3.7, 2.9)], _red, (0, 0, 3), flat: true);
        }, bias: .5);
        s.part((0, -1.2, 4), () => s.bar((-1.3, -1.1, 4.0), (1.3, -1.1, 4.0), .22, _black), bias: .5);
        for (final sd in [-1.0, 1.0]) {
          s.part((sd * .9, 0, 2.6), () {
            s.bar((sd * .5, .8, 3.4), (sd * 1.05, -.6, 3.1), .5, _black);
            s.bar((sd * 1.05, -.6, 3.1), (sd * 1.0, -.2, 1.5), .4, _black);
          }, bias: .6);
        }
        person(0, .9, 3.3, a, lean: -.2, armY: -1.8, arm: 1.3, bias: .7);
      case 'dirt':
        shadow(1.0, 4);
        thin(-3.0, 1.5, .6, a, spokes: 12);
        thin(2.9, 1.35, .75, a, spokes: 12);
        s.part((0, -2.4, 2.8), () {
          for (final sd in [-1.0, 1.0]) {
            s.bar((sd * .32, -3.0, 1.5), (sd * .32, -1.9, 4.3), .22, const Color(0xFFC9A04A));
            s.bar((sd * .35, .9, 1.7), (sd * .35, 2.9, 1.35), .26, _steel);
          }
          s.sheet([(-.32, -4.3, 3.5), (.32, -4.3, 3.5), (.32, -2.2, 3.2), (-.32, -2.2, 3.2)], b);
          s.sheet([(-.42, -2.55, 4.4), (.42, -2.55, 4.4), (.34, -2.7, 3.4), (-.34, -2.7, 3.4)], _light);
        });
        s.box(-.45, -1.0, .45, 1.2, 1.2, 2.6, const Color(0xFF55585E), t: (.05, .1, .1));
        s.part((0, -.8, 3.2), () => s.loft([(-2.0, .55, 2.4, 3.7), (-1.0, .75, 2.3, 3.8), (.2, .4, 2.8, 3.7)], b, ch: .2, color: (bd, g) => bd == 1 ? a : null));
        s.part((0, 1.8, 3.6), () => s.loft([(-.1, .34, 3.2, 3.75), (2.4, .3, 3.4, 3.8), (4.0, .22, 3.9, 4.1)], _black, ch: .2, color: (bd, g) => g == 1 ? b : null));
        s.part((.5, 2, 2.6), () => s.revolve(1, (.5, 1.2, 2.7), [(0, .14), (.3, .26), (2.2, .26)], _steel, n: 6));
        s.part((0, -1.8, 4.6), () => s.bar((-1.2, -1.6, 4.5), (1.2, -1.6, 4.5), .2, _black));
        for (final sd in [-1.0, 1.0]) {
          s.part((sd * .7, .4, 3), () {
            s.bar((sd * .4, 1.0, 4.4), (sd * .8, -.3, 3.3), .5, b);
            s.bar((sd * .8, -.3, 3.3), (sd * .65, .4, 1.5), .42, _black);
          }, bias: .4);
        }
        person(0, .8, 4.1, a, lean: -.5, armY: -2.0, arm: 1.3, bias: .5);
      case 'ebike' || 'fatbike':
        final fat = kind == 'fatbike';
        shadow(fat ? 1.0 : .7, 3.6);
        final r = fat ? 1.35 : 1.25, w = fat ? .85 : .34;
        thin(-2.5, r, w, fat ? b : _steel);
        thin(2.5, r, w, fat ? b : _steel);
        s.part((0, 0, 2.4), () {
          s.bar((0, -2.5, r), (0, -1.8, 3.6), fat ? .3 : .24, _black);
          s.bar((0, -1.9, 3.3), (0, .3, 1.2), fat ? .34 : .5, b);
          s.bar((0, -1.8, 3.5), (0, 1.0, 3.0), .26, b);
          s.bar((0, .3, 1.2), (0, 1.2, 3.7), .24, b);
          s.bar((0, 1.0, 3.0), (0, 2.5, r), .2, b);
          s.bar((0, .3, 1.2), (0, 2.5, r), .22, b);
          if (!fat) s.boxNow(-.28, -1.1, .28, .5, 1.3, 2.2, _black, t: (0, -.3, .3));
          s.bar((-1.1, -1.7, 3.9), (1.1, -1.7, 3.9), .18, _black);
          s.boxNow(-.25, .8, .25, 1.8, 3.65, 3.85, _black);
        });
        final t = time * 8;
        for (final (sd, p) in [(-1.0, 0.0), (1.0, pi)]) {
          final f = (sd * .4, .3 + cos(t + p) * .6, 1.2 + sin(t + p) * .6);
          s.part((sd * .4, .4, 2.4), () {
            s.bar((sd * .3, 1.1, 3.9), (sd * .4, -.4 + cos(t + p) * .3, 2.9 + sin(t + p) * .35), .42, _black);
            s.bar((sd * .4, -.4 + cos(t + p) * .3, 2.9 + sin(t + p) * .35), f, .32, const Color(0xFFE0B08A));
          }, bias: .3);
        }
        person(0, .8, 3.8, a, lean: -.55, armY: -2.2, arm: 1.2, bias: .4);
      case 'horse':
        shadow(1.4, 4);
        beast(0, 0, 1.25, b, leg: 2.2, len: 2.4, girth: .98, neck: 1.7, neckUp: 1.05, mane: const Color(0xFF241A14), head: 1.1);
        s.box(-1.2, -.9, 1.2, .9, 4.75, 5.15, const Color(0xFF6A2E1A), t: (.2, .1, .1), bias: .6);
        if (v.feats.contains('riderless')) break; // binicisini sahne çizer
        for (final sd in [-1.0, 1.0]) {
          s.part((sd * 1.2, 0, 4), () {
            s.bar((sd * .8, .1, 5.3), (sd * 1.25, -.6, 4.3), .55, _light);
            s.bar((sd * 1.25, -.6, 4.3), (sd * 1.2, .1, 2.9), .45, _black);
          }, bias: .8);
        }
        person(0, 0, 5.0, a, lean: -.2, armY: -1.4, arm: .8, bias: 1);
      case 'camel':
        shadow(1.6, 7);
        const c = Color(0xFFC99A5E);
        for (final (y, ph) in [(-3.8, 0.0), (4.4, 1.4)]) {
          beast(0, y, 1.0, c, leg: 2.8, len: 2.1, girth: .85, neck: 1.9, neckUp: 1.5, hump: true, ph: ph, head: 1.0);
          // Heybe ve kilim
          s.box(-1.15, y - .9, 1.15, y + .9, 3.3, 4.7, ph == 0 ? a : const Color(0xFFB0302A), t: (.25, .1, .1), bias: .5);
          for (final sd in [-1.0, 1.0]) {
            s.box(sd * 1.35 - .4, y - .7, sd * 1.35 + .4, y + .8, 2.6, 4.0, const Color(0xFF7A5230), t: (.1, .1, .1), bias: .6);
          }
        }
        s.part((0, 0, 4), () => s.bar((0, -1.6, 4.2), (0, 1.0, 5.0), .1, _wood));
        person(0, -3.8, 5.4, _light, helmet: false, armY: -.7, bias: 1);
      case 'dogsled':
        shadow(1.4, 8);
        var i = 0;
        for (final y in [-6.6, -3.9, -1.2]) {
          for (final sd in [-1.0, 1.0]) {
            final c = [const Color(0xFF6E747C), const Color(0xFFE8E6E0), const Color(0xFF4A3A30)][i % 3];
            beast(sd * .85, y, .52, c, leg: 1.9, len: 1.9, girth: .8, neck: 1.1, neckUp: .9, dog: true, ph: i * 1.1, muzzle: _black, mane: _light);
            i++;
          }
        }
        s.part((0, -2.4, 1.1), () => s.bar((0, -7, 1.2), (0, 2.2, 1.0), .1, _red));
        for (final sd in [-1.0, 1.0]) {
          s.part((sd * .9, 4.6, .4), () {
            s.bar((sd * .9, 1.8, .9), (sd * .9, 2.6, .14), .2, _wood);
            s.bar((sd * .9, 2.6, .14), (sd * .9, 7.4, .14), .2, _wood);
            s.bar((sd * .9, 6.0, .2), (sd * .8, 6.2, 3.0), .18, _wood);
          });
        }
        s.box(-1.0, 2.6, 1.0, 5.8, .7, 1.7, b, t: (.05, .3, 0));
        s.part((0, 6.2, 3), () => s.bar((-.8, 6.2, 3.0), (.8, 6.2, 3.0), .2, _wood));
        s.part((0, 7.2, 1), () {
          s.bar((-.35, 7.0, .3), (-.3, 7.0, 1.9), .42, _black);
          s.bar((.35, 7.0, .3), (.3, 7.0, 1.9), .42, _black);
        });
        person(0, 7.0, 1.8, a, helmet: false, armY: -.8);
    }
  }
}
