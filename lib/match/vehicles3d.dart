import 'dart:math';
import 'dart:ui' show Picture, PictureRecorder;

import 'package:flutter/material.dart';

import '../sports/motor_game.dart' show VehicleKind, VehicleLook;
import 'car_specs.dart';
import 'crafts3d.dart';
import 'solid3d.dart';
import 'view3d.dart';

const _chrome = Color(0xFFDDE2E8), _black = Color(0xFF17171B), _glass = Color(0xFF263747);
const _lamp = Color(0xFFFFF6D0), _red = Color(0xFFE8202A), _amber = Color(0xFFFF9A2A), _white = Color(0xFFF2F1EC);

/// Bir metre kaç araç birimi ([u]) eder.
const _m = 3.0;

/// Aracın 3 boyutlu modeli: gerçek ölçülerden kurulan gövde. [u] birimi üstten
/// görünüşle aynıdır (F1 boyu ≈ 16u); burun [heading] yönündedir.
void addVehicle3d(Mesh3D m, Offset p, double heading, double u, VehicleLook v, {double boost = 0, double time = 0, double speed = 1, double z = 0, double lean = 0, double? spin}) {
  final s = Solid3D(m, p, heading, u, z0: z, roll: lean);
  final spec = v.model == null ? null : carSpecs[v.model];
  spin ??= time * 9 * speed;
  if (spec != null) {
    _car(s, spec, v, spin);
  } else {
    switch (v.type) {
      case VehicleKind.moto:
        _moto(s, v, spin);
      case VehicleKind.classic:
        _oldRacer(s, v, spin);
      case VehicleKind.craft:
        addCraft3d(s, v, time);
      default:
        _f1(s, v, spin);
    }
  }
  if (boost > 0) {
    final l = 10 + sin(time * 40) * 1.6;
    s.part((0, 11, 1.4), () {
      s.revolve(1, (0, 8.2, 1.5), [(0, 0.8), (l * 0.25, 0.9), (l * 0.6, 0)], const Color(0xCCFFB13A), n: 6);
      s.revolve(1, (0, 8.2, 1.5), [(0, 0.4), (l * 0.2, 0.45), (l * 0.4, 0)], const Color(0xFFFFF4B0), n: 6);
    });
  }
  s.flush();
}

/// Aracın yerdeki izi, [addVehicle3d] biriminde (u): burnu, kuyruğu ve yarı eni.
/// Çarpışma bununla hesaplanır; çizim değişirse burası da değişmeli
/// (`test/motor_match_test.dart` çizimle karşılaştırır). Pervane, kanat, balon
/// ve paraşüt diğer araçların üstünden geçtiği için sayılmaz.
({double front, double back, double half}) vehicleFootprint(VehicleLook v) {
  final c = v.model == null ? null : carSpecs[v.model];
  if (c != null) {
    final spare = c.f.contains('spare') ? 0.8 : 0.0;
    return (front: c.l * _m / 2 + 0.15, back: c.l * _m / 2 + 0.2 + spare, half: c.w * _m / 2 + 0.4);
  }
  final (f, b, h) = switch (v.type) {
    VehicleKind.moto => (4.7, 4.7, 1.3),
    VehicleKind.classic => (7.0, 7.7, 3.6),
    VehicleKind.craft => switch (v.feats.first) {
      'boat' => (7.8, 7.8, 2.7),
      'kano' => (7.7, 7.8, 1.8),
      'sail' => (7.7, 7.7, 2.2),
      'catamaran' => (7.5, 7.5, 4.2),
      'icebreaker' => (10.0, 8.7, 3.4),
      'jetski' => (4.8, 7.0, 1.5),
      'sub' => (7.0, 7.4, 2.6),
      'heli' => (4.4, 9.4, 2.0),
      'plane' => (5.5, 7.4, 3.0),
      'gyro' => (4.6, 6.9, 2.0),
      'paramotor' => (2.0, 2.0, 2.0),
      'balloon' => (2.6, 2.6, 2.6),
      'hover' => (6.6, 6.4, 3.6),
      'unimog' => (7.4, 6.9, 3.3),
      'monster' => (7.5, 7.3, 5.3),
      'camper' => (7.7, 8.0, 3.3),
      'amphib' => (7.7, 7.3, 3.1),
      'snowcat' => (6.6, 6.8, 3.9),
      'snowmobile' => (4.8, 4.8, 1.8),
      'atv' => (4.0, 4.0, 2.5),
      'trackatv' => (4.6, 4.6, 2.5),
      'dirt' => (4.5, 4.2, 1.2),
      'ebike' || 'fatbike' => (3.8, 3.8, 1.1),
      'horse' => (6.5, 4.3, 1.5),
      'camel' => (8.8, 7.3, 1.8),
      'dogsled' => (8.6, 7.5, 1.3),
      _ => (7.0, 7.0, 3.2),
    },
    _ => (9.0, 8.8, 4.5),
  };
  return (front: f, back: b, half: h);
}

/// Üstten çizimler hiç değişmez: her görünüm bir kez çizilip saklanır.
final _tops = Expando<Picture>();
const _topU = 10.0;

/// Üstten 2 boyutlu görünüm: aynı modelin tepeden izdüşümü.
void paintVehicleTop(Canvas canvas, double cx, double cy, double u, VehicleLook v) {
  final pic = _tops[v] ??= _recordTop(v);
  canvas.save();
  canvas.translate(cx, cy);
  canvas.scale(u / _topU);
  canvas.drawPicture(pic);
  canvas.restore();
}

Picture _recordTop(VehicleLook v) {
  final r = PictureRecorder();
  final m = Mesh3D(Cam3D(focus: Offset.zero, forward: const Offset(0, -1), pitch: pi / 2, dist: _topU * 300, focal: _topU * 300, center: Offset.zero));
  addVehicle3d(m, Offset.zero, -pi / 2, _topU, v, speed: 0);
  m.flush(Canvas(r));
  return r.endRecording();
}

double _lerp(List<(double, double)> p, double t) {
  if (t <= p.first.$1) return p.first.$2;
  for (var i = 1; i < p.length; i++) {
    if (t <= p[i].$1) {
      final a = p[i - 1], b = p[i];
      return a.$2 + (b.$2 - a.$2) * (t - a.$1) / max(1e-6, b.$1 - a.$1);
    }
  }
  return p.last.$2;
}

void _shadow(Solid3D s, double hw, double hl) {
  // Kenarı yumuşak dursun diye içten dışa üç kat
  for (final (k, c) in const [(1.16, Color(0x26000000)), (1.0, Color(0x33000000)), (.84, Color(0x40000000))]) {
    s.m.poly([
  for (final (x, y) in [(-.75, -1.0), (.75, -1.0), (1.0, -.8), (1.0, .85), (.8, 1.0), (-.8, 1.0), (-1.0, .85), (-1.0, -.8)]) s.world((x * hw * 1.05 * k + 0.25, y * (hl + (k - 1) * hw * 1.6) + 0.25, 0.04)),
    ], c);
  }
}

void _helmet(Solid3D s, VehicleLook v, P3 o, [double r = 0.62]) {
  s.revolve(2, o, [(-r * .9, r * .7), (-r * .2, r), (r * .4, r * .92), (r, 0)], v.helmet, n: 8, color: (seg, ring) => ring == 1 ? v.helmetStripe : v.helmet);
}

/// Numara: 5 piksel yüksekliğinde; [px] pikselin boyu.
void _number(Solid3D s, VehicleLook v, P3 c, P3 r, P3 d, double px, Color col, P3 inside) {
  final t = '${v.number ?? ''}';
  if (t.isEmpty || !s.fine) return;
  final w = (t.length * 4 - 1) / 2;
  s.text(t, (c.$1 - (r.$1 * w + d.$1 * 2.5) * px, c.$2 - (r.$2 * w + d.$2 * 2.5) * px, c.$3 - (r.$3 * w + d.$3 * 2.5) * px), (r.$1 * px, r.$2 * px, r.$3 * px), (d.$1 * px, d.$2 * px, d.$3 * px), col, inside);
}

void _car(Solid3D s, CarSpec c, VehicleLook v, double spin) {
  bool has(String k) => c.f.contains(k);
  final hl = c.l * _m / 2, hw = c.w * _m / 2, r = c.wd * _m / 2, z0 = c.clear * _m;
  final body = v.body, second = c.color2 ?? body;
  final narrow = has('bodynarrow') ? 0.80 : 1.0;
  double y(double t) => -hl + 2 * hl * t;
  double top(double t) => _lerp(c.body, t) * _m;
  double half(double t) {
    var k = 1.0;
    if (t < .2) k = c.wn + (1 - c.wn) * (1 - pow(1 - t / .2, 2.2));
    if (t > .82) k = c.wt + (1 - c.wt) * (1 - pow((t - .82) / .18, 2.2));
    return hw * k * narrow;
  }

  final free = c.l - c.wb;
  final tf = free * .44 / c.l, tr = (free * .44 + c.wb) / c.l;
  final yf = y(tf), yr = y(tr);
  final ww = (has('flare') || c.wd > .78 ? .27 : .24) * _m * (c.w < 1.6 ? .7 : 1);
  final wx = has('fenders') ? hw - .1 : hw + .03;
  _shadow(s, hw, hl);

  // 1) Lastiklerin sırtı: gövdenin altından görünür.
  for (final sd in [-1.0, 1.0]) {
    for (final wy in [yf, yr]) {
      s.part((sd * wx, wy, r), () => s.tread(wx * sd, sd, wy, r, ww), bias: -60);
    }
  }

  // 2) Gövde.
  final ts = {for (final q in c.body) q.$1, .04, .1, tf, .32, .5, .66, tr, .9, .96}.toList()..sort();
  final st = <double>[];
  for (final t in ts) {
    if (st.isEmpty || t - st.last > .022 || t == 1.0) st.add(t);
  }
  final hips = has('hips');
  final secs = [
    for (final t in st) (y(t), half(t) * (hips ? 1 + .05 * exp(-pow((t - tr) / .09, 2)) - (t > .35 && t < .65 ? .03 : 0) : 1), z0 + (t < .02 || t > .98 ? .22 : 0), top(t) + (has('bulge') && t > .1 && t < .45 ? .12 : 0)),
  ];
  Color? paint(int band, int seg) {
    final t = (st[seg] + st[seg + 1]) / 2;
    if (band == 0 && (has('clad') || has('blacksill'))) return const Color(0xFF26272B);
    if (has('two') && band <= 1 && t > .42) return second;
    if (has('upper') && !has('bus') && band >= 2) return second;
    if (has('blade') && band >= 1 && band <= 2 && t > .60 && t < .72) return second;
    if (has('jeepfender') && band == 0) return const Color(0xFF26272B);
    return null;
  }

  s.part((0, 0, z0), () => s.loft(secs, body, ch: c.ch, cb: .1, color: paint), bias: -45);

  final inn = (0.0, 0.0, z0 + 1.0);
  // Gövde yüzeyinde nokta: yan (sd), ön ve arka.
  double sideX(double t, double z) {
    final h = half(t), z1 = top(t), k = (z - z0) / (z1 - z0);
    final kk = k < .42 ? 1 - .1 * (1 - k / .42) : (k < 1 - c.ch ? 1 - c.ch * .14 * (k - .42) / (.58 - c.ch) : 1 - c.ch * (.14 + .48 * (k - 1 + c.ch) / c.ch));
    return h * kk + .03;
  }

  P3 side(double sd, double t, double z) => (sd * sideX(t, z), y(t), z);
  void sq(double sd, double t0, double t1, double a, double b, Color k, {double skew = 0, bool flat = false}) =>
      s.face([side(sd, t0 + skew, b), side(sd, t1 + skew, b), side(sd, t1, a), side(sd, t0, a)], k, inn, flat: flat);
  final fh = half(0), rh = half(1), fz = top(0), rz = top(1);
  void fq(double x0, double x1, double a, double b, Color k, {bool flat = false, double t = 0}) =>
      s.face([(x0, -hl - .04 - t, b), (x1, -hl - .04 - t, b), (x1, -hl - .04 - t, a), (x0, -hl - .04 - t, a)], k, inn, flat: flat);
  void rq(double x0, double x1, double a, double b, Color k, {bool flat = false, double t = 0}) =>
      s.face([(x0, hl + .04 + t, b), (x1, hl + .04 + t, b), (x1, hl + .04 + t, a), (x0, hl + .04 + t, a)], k, inn, flat: flat);
  void disc(double x, double z, double rad, Color k, {required bool rear, bool flat = false, double t = 0}) {
    final yy = rear ? hl + .05 + t : -hl - .05 - t;
    s.face([for (var i = 0; i < 10; i++) (x + cos(i * pi / 5) * rad, yy, z + sin(i * pi / 5) * rad)], k, inn, flat: flat);
  }

  // Kaput/kapak üstünde yama: t boyunca, x yarı genişlik oranı.
  void deck(double t0, double t1, double x0, double x1, Color k, {double lift = .03, bool flat = false}) {
    // Eğri yüzeyi izlesin diye parça parça.
    final cuts = [t0, for (final t in st) if (t > t0 + .01 && t < t1 - .01) t, t1];
    for (var i = 0; i < cuts.length - 1; i++) {
      final a = cuts[i], b = cuts[i + 1], bl = has('bulge') && a > .09 && b < .46 ? .12 : 0.0;
      s.face([(x0 * half(a), y(a), top(a) + lift + bl), (x1 * half(a), y(a), top(a) + lift + bl), (x1 * half(b), y(b), top(b) + lift + bl), (x0 * half(b), y(b), top(b) + lift + bl)], k, (0, y((a + b) / 2), 0), flat: flat);
    }
  }

  // Camlar için kabin ölçüleri
  final cab = [for (final q in c.cab) (q.$1, q.$2 * _m)];
  final open = has('open');
  final base0 = cab.first, base1 = cab.last;
  final roofZ = cab.map((e) => e.$2).reduce(max);
  double cabHalf(double t, double z) {
    final b = min(half(t) / narrow * (has('fenders') ? .80 : 1), hw) * (1 - c.ch * .62) * .985, zb = min(base0.$2, base1.$2);
    final k = ((z - zb) / max(.1, roofZ - zb)).clamp(0.0, 1.0);
    return b + (hw * c.rw * (has('fenders') && !has('canopy') ? .9 : 1) * .94 - b) * k;
  }

  // 3) Yan ayrıntılar + tekerlek yuvası ve jantlar.
  s.part((0, 0, z0), () {
    for (final sd in [-1.0, 1.0]) {
      final beltZ = min(top(.4), top(.6));
      if (has('spear')) {
        sq(sd, .12, .55, beltZ * .70, beltZ * .75, _chrome);
        sq(sd, .55, .97, beltZ * .52, beltZ * (c.color2 != null ? .80 : .57), c.color2 ?? _chrome, skew: 0);
        sq(sd, .55, .97, beltZ * .50, beltZ * .54, _chrome);
      }
      if (has('scallop')) sq(sd, tf + .12, tr - .12, beltZ * .52, beltZ * .60, Mesh3D.shade(body, .72));
      if (has('beltline')) sq(sd, .04, .96, beltZ * .74, beltZ * .78, _chrome);
      if (has('floating')) sq(sd, tf + .10, tf + .13, beltZ * .45, beltZ * .8, _black);
      if (has('strakes')) {
        for (var i = 0; i < 5; i++) {
          sq(sd, .42 + i * .012, tr - .10, z0 + .55 + i * .28, z0 + .67 + i * .28, _black);
        }
      }
      if (has('intake')) s.face([side(sd, tr - .24, beltZ * .52), side(sd, tr - .105, beltZ * .84), side(sd, tr - .10, beltZ * .38)], _black, inn);
      if (has('vent')) {
        for (var i = 0; i < 3; i++) {
          sq(sd, tf + .105 + i * .016, tf + .114 + i * .016, beltZ * .50, beltZ * .72, _black);
        }
      }
      if (has('sill')) sq(sd, tf + .1, tr - .1, z0 + .02, z0 + .42, v.model == 'lamborghini miura' ? const Color(0xFFC9A04A) : _black);
      if (has('bumper')) sq(sd, 0.02, .98, beltZ * .52, beltZ * .57, _black);
      if (has('fender_lamps')) sq(sd, .05, .09, fz * .98, fz, _amber, flat: true);
      if (has('sidepipe')) {
        final x = hw * 1.0;
        s.boxNow(sd * x - .16, y(tf) + r * 1.25, sd * x + .16, y(tr) - r * 1.2, z0 + .05, z0 + .42, _chrome);
      }
      if (has('bus')) {
        // Bulli: üst beyaz, bel çizgisi
        sq(sd, .03, .97, top(.5) * .90, top(.5) * .94, _white);
      }
      if (c.win.isNotEmpty && s.fine && !has('bus')) {
        for (final w in c.win.take(2)) {
          sq(sd, w + .02, w + .055, beltZ * .80, beltZ * .83, has('chrome') ? _chrome : Mesh3D.shade(body, .6));
        }
      }
      if (v.number != null) {
        final z = beltZ * .62, t = has('roundel') ? .52 : .47;
        final x = sideX(t, z) + .03;
        s.face([for (var i = 0; i < 10; i++) (sd * x, y(t) + cos(i * pi / 5) * 1.0, z + sin(i * pi / 5) * 1.0)], _white, inn, flat: true);
        _number(s, v, (sd * (x + .03), y(t), z), (0, sd > 0 ? -1 : 1, 0), (0, 0, -1), .24, _black, inn);
      }
      for (final wy in [yf, yr]) {
        final front = wy == yf;
        final t = (wy + hl) / (2 * hl);
        final hidden = has('skirt') && !front;
        if (has('fenders')) continue;
        final ax = max(half(t) * (hips && !front ? 1.05 : 1), hw * .96) + .035;
        List<P3> arch(double rad, double out) => [for (var i = 0; i <= 10; i++) (sd * (ax + out), wy + cos(i * pi / 10) * rad, max(z0, r) + sin(i * pi / 10) * rad), (sd * (ax + out), wy - rad, z0), (sd * (ax + out), wy + rad, z0)];
        if (has('flare') || has('clad') || has('flare2')) s.face(arch(r * 1.36, 0), has('flare2') ? Mesh3D.shade(body, .85) : const Color(0xFF26272B), inn);
        if (hidden) {
          s.face(arch(r * 1.0, 0.02), Mesh3D.shade(body, .86), inn);
          continue;
        }
        s.face(arch(r * 1.14, .02), const Color(0xFF0C0C0F), inn);
      }
      if (has('jeepfender')) {
        for (final wy in [yf, yr]) {
          s.boxNow(sd > 0 ? half(.3) * .9 : -hw - .25, wy - r * 1.25, sd > 0 ? hw + .25 : -half(.3) * .9, wy + r * 1.25, r * 2.02, r * 2.02 + .22, const Color(0xFF202124), t: (0, .35, .35));
        }
      }
    }
  }, bias: -40);
  for (final sd in [-1.0, 1.0]) {
    for (final wy in [yf, yr]) {
      if (has('skirt') && wy == yr) continue;
      s.part((sd * wx, wy, r), () {
        if (has('whitewall')) {
          s.rim(wx * sd + sd * .02, sd, wy, r, _white, spokes: 0, size: .84);
          s.rim(wx * sd + sd * .05, sd, wy, r * 1.0, _chrome, spokes: 0, size: .5);
        } else {
          s.rim(wx * sd + sd * .03, sd, wy, r, c.rim, spokes: c.spokes, spin: spin, size: c.rimSize);
        }
      }, bias: -35);
      if (has('fenders')) {
        // Ayrı çamurluk: tekerin üstünde kavis
        s.part((sd * wx, wy, r * 1.6), () {
          const n = 7;
          final R = r * 1.24, xi = half(.5) * .8, xo = hw + .12, f0 = wy == yf && has('runboard') ? -.1 : 0.0;
          P3 a(int i, double x, double k) {
            final an = pi * (f0 + (1.02 - f0) * i / n);
            return (sd * x, wy - cos(an) * R * k * 1.02, r * .9 + sin(an) * R * k);
          }

          for (var i = 0; i < n; i++) {
            s.face([a(i, xi, 1), a(i, xo * .96, 1), a(i + 1, xo * .96, 1), a(i + 1, xi, 1)], body, (sd * (xi + xo) / 2, wy, r * .5), gloss: .06);
            s.face([a(i, xo * .96, 1), a(i, xo, .78), a(i + 1, xo, .78), a(i + 1, xo * .96, 1)], body, (0, wy, r * .5));
          }
        }, bias: -30);
      }
    }
    if (has('runboard')) s.box(sd > 0 ? half(.5) * .9 : -hw - .05, yf + r * 1.0, sd > 0 ? hw + .05 : -half(.5) * .9, yr - r * 1.0, z0 - .1, z0 + .14, _black, bias: -28);
  }

  // 4) Burun, kaput ve kuyruk ayrıntıları.
  s.part((0, 0, z0), () {
    _front(s, c, body, fh, fz, z0, hl, fq, disc, deck, has);
    _rear(s, c, body, rh, rz, z0, hl, rq, disc, deck, has);
    if (c.stripe != null && !has('wrap')) {
      final cs = base0.$1, ce = base1.$1;
      for (final (a, b) in [(0.0, cs), (min(ce, .97), 1.0)]) {
        for (final sd in [-1.0, 1.0]) {
          deck(a, b, sd * .10, sd * .30, c.stripe!);
        }
      }
    }
    if (has('wrap')) {
      for (final sd in [-1.0, 1.0]) {
        deck(0, base0.$1, sd * .34, sd * .42, c.stripe!);
      }
    }
    if (has('scoop')) deck(base0.$1 * .55, base0.$1 * .75, -.17, .17, _black, lift: .06);
    if (has('scoop2')) {
      for (final sd in [-1.0, 1.0]) {
        deck(base0.$1 * .35, base0.$1 * .55, sd * .22, sd * .36, const Color(0xFF050506), lift: .06);
      }
    }
    if (has('louver')) {
      final a = base1.$1;
      final (t0, t1) = a < .82 ? (a + .02, .95) : (max(a - .14, .7), a);
      if (a < .82 || has('louvers')) {
        for (var i = 0; i < 4; i++) {
          final t = t0 + (t1 - t0) * i / 4;
          deck(t, t + (t1 - t0) * .13, -.42, .42, _black, lift: .04);
        }
      }
    }
    if (has('bed')) {
      deck(base1.$1 + .03, .975, -.78, .78, const Color(0xFF1D1E22), lift: .02);
    }
    if (has('open')) {
      // Açık kabin: koltuklar ve sürücü sonra
      deck(base0.$1 + .06, base0.$1 + .34, -.72, .72, const Color(0xFF2A1D18), lift: .02);
    }
    if (v.number != null) {
      _number(s, v, (0, y(base0.$1 * .55), top(base0.$1 * .55) + .1), (1, 0, 0), (0, 1, 0), .32, v.numberColor, (0, 0, 0));
    }
  }, bias: -25);

  // 5) Kabin.
  if (open) {
    final a = cab[0], b = cab[1];
    s.part((0, y(a.$1), a.$2 + .5), () {
      final wa = cabHalf(a.$1, a.$2) * .92, wb = wa * .86;
      s.sheet([(-wa, y(a.$1), a.$2), (wa, y(a.$1), a.$2), (wb, y(b.$1), b.$2), (-wb, y(b.$1), b.$2)], const Color(0x889FC4DC));
      final fr = has('chrome') ? _chrome : _black;
      s.bar((-wa, y(a.$1), a.$2), (-wb, y(b.$1), b.$2), .16, fr);
      s.bar((wa, y(a.$1), a.$2), (wb, y(b.$1), b.$2), .16, fr);
      s.bar((-wb, y(b.$1), b.$2), (wb, y(b.$1), b.$2), .18, fr);
    });
    final sy = y(a.$1 + (has('bigfins') ? .17 : .20)), sz = top(a.$1 + .2);
    for (final sd in [-1.0, 1.0]) {
      s.box(sd * hw * .36 - hw * .24, sy, sd * hw * .36 + hw * .24, sy + .5, sz - .3, sz + .75, has('bigfins') ? _white : const Color(0xFF6A4028), t: (.1, .1, 0));
    }
    if (has('bigfins')) s.box(-hw * .62, sy + 2.6, hw * .62, sy + 3.0, sz - .3, sz + .5, _white);
    s.part((-hw * .36, sy - .3, sz + .8), () {
      s.boxNow(-hw * .36 - .5, sy - .55, -hw * .36 + .5, sy + .05, sz - .3, sz + .75, const Color(0xFF2B3A55), t: (.1, 0, 0));
      _helmet(s, v, (-hw * .36, sy - .25, sz + 1.25), .55);
    });
    if (has('rollbar')) {
      s.part((-hw * .36, sy + .6, sz + 1), () {
        final x0 = -hw * .62, x1 = -hw * .1, yy = sy + .65;
        s.bar((x0, yy, sz), (x0, yy, sz + 1.5), .18, _chrome);
        s.bar((x1, yy, sz), (x1, yy, sz + 1.5), .18, _chrome);
        s.bar((x0, yy, sz + 1.5), (x1, yy, sz + 1.5), .18, _chrome);
      });
    }
    if (has('rollcage')) {
      s.part((0, sy + 1.5, sz + 1.6), () {
        final h = 1.80 * _m, w = hw * .74;
        for (final sd in [-1.0, 1.0]) {
          s.bar((sd * w, y(.36), 1.78 * _m), (sd * w, y(.94), h), .26, _black);
          s.bar((sd * w, y(.62), top(.6)), (sd * w, y(.62), h), .26, _black);
          s.bar((sd * w, y(.94), top(.9)), (sd * w, y(.94), h), .26, _black);
        }
        s.bar((-w, y(.62), h), (w, y(.62), h), .26, _black);
        s.bar((-w, y(.94), h), (w, y(.94), h), .26, _black);
      }, bias: 1);
    }
  } else {
    s.part((0, y((base0.$1 + base1.$1) / 2), roofZ - 1), () => _cabin(s, c, v, cab, y, cabHalf, roofZ, has));
  }

  // 6) Eklentiler: kanat, yedek lastik, tavan bagajı, kuyruk yüzgeci…
  final wz = top(.97), wy = hl;
  void wing(double h, double chord, double w, Color k, {bool plates = true, double back = 0}) {
    s.part((0, wy - chord / 2 + back, wz + h), () {
      for (final sd in [-1.0, 1.0]) {
        s.bar((sd * w * .55, wy - chord + back, wz - .1), (sd * w * .55, wy - chord * .5 + back, wz + h), .22, _black);
      }
      s.boxNow(-w, wy - chord + back, w, wy + back, wz + h, wz + h + .16, k);
      if (plates) {
        for (final sd in [-1.0, 1.0]) {
          s.boxNow(sd * w - .06, wy - chord * 1.1 + back, sd * w + .06, wy + .1 + back, wz + h - .3, wz + h + .4, k);
        }
      }
    }, bias: .6);
  }

  final acc = v.model?.startsWith('rally') ?? false ? second : body;
  switch (c.wing) {
    case 'gt':
      wing(.85, 1.1, hw * .86, c.stripe ?? (has('wedge') ? body : acc));
    case 'giant':
      wing(1.5, 1.4, hw * .98, _black);
    case 'big':
      s.box(-hw * .74, wy - 1.7, hw * .74, wy - .3, wz + .3, wz + .5, body, bias: .6);
    case 'duck':
      s.box(-rh * .9, wy - 1.0, rh * .9, wy + .1, wz - .1, wz + .42, body, t: (.1, .8, 0), bias: .5);
    case 'lip':
      s.box(-rh * .84, wy - .55, rh * .84, wy + .02, wz - .1, wz + .16, Mesh3D.shade(body, .8), t: (.05, .3, 0), bias: .5);
    case 'roof':
      final b = cab[cab.length - 2];
      s.box(-hw * c.rw * .86, y(b.$1) - .3, hw * c.rw * .86, y(b.$1) + 1.0, b.$2 - .12, b.$2 + .08, has('blackroof') ? _black : body, bias: 1);
    case 'rally':
      final b = cab[cab.length - 2];
      s.part((0, y(b.$1) + 1.0, b.$2 + .4), () {
        s.boxNow(-hw * .72, y(b.$1) + .1, hw * .72, y(b.$1) + 1.5, b.$2 + .45, b.$2 + .62, second);
        for (final sd in [-1.0, 1.0]) {
          s.boxNow(sd * hw * .72 - .06, y(b.$1) - .2, sd * hw * .72 + .06, y(b.$1) + 1.6, b.$2 - .5, b.$2 + .8, body);
        }
      }, bias: 1.2);
  }
  if (has('spare')) {
    s.part((0, hl + .6, rz * .85), () {
      s.revolve(1, (.2, hl + .1, rz * .82), [(0, r * .9), (.7, r * .92), (.75, r * .8)], _black, n: 12);
      s.face([for (var i = 0; i < 12; i++) (.2 + cos(i * pi / 6) * r * .74, hl + .88, rz * .82 + sin(i * pi / 6) * r * .74)], v.model == 'mercedes-amg g 63' ? _chrome : c.rim, (0, 0, rz), flat: false);
    }, bias: 1);
  }
  if (has('hoodspare')) {
    s.part((0, y(.2), top(.2) + .3), () => s.revolve(2, (0, y(.2), top(.2)), [(0, r * .9), (.5, r * .92), (.55, r * .6)], _black, n: 12));
  }
  if (has('rack')) {
    s.part((0, y(.66), roofZ + .3), () {
      final w = hw * c.rw * .86;
      for (final sd in [-1.0, 1.0]) {
        s.bar((sd * w, y(.46), roofZ + .3), (sd * w, y(.9), roofZ + .3), .14, _black);
      }
      for (var i = 0; i < 5; i++) {
        s.bar((-w, y(.46 + i * .11), roofZ + .3), (w, y(.46 + i * .11), roofZ + .3), .14, _black);
      }
      s.boxNow(-w * .6, y(.66), w * .5, y(.86), roofZ + .35, roofZ + 1.0, const Color(0xFF6B5A3A), t: (.1, .1, .1));
    }, bias: 1.5);
  }
  if (has('snorkel')) {
    s.part((hw * .9, y(.33), roofZ - .6), () {
      s.bar((hw * .93, y(.30), top(.3) - .2), (hw * .88, y(.375), roofZ), .26, _black);
      s.boxNow(hw * .8, y(.36), hw * .97, y(.41), roofZ - .1, roofZ + .4, _black);
    }, bias: .5);
  }
  if (has('fins') || has('bigfins')) {
    final h = has('bigfins') ? 1.35 : .45;
    for (final sd in [-1.0, 1.0]) {
      s.part((sd * rh, y(.86), top(.9) + .4), () {
        final x = half(.94) * .93;
        for (final e in [-.09, .09]) {
          s.sheet([(sd * x + e, y(.66), top(.66) - .1), (sd * x + e, hl - .1, top(1) + (h > 1 ? .55 : .3) + h), (sd * x + e, hl + .1, top(1) + .2), (sd * x + e, y(.7), top(.7) - .3)], body);
        }
        s.bar((sd * x, y(.66), top(.66) - .05), (sd * x, hl - .1, top(1) + (h > 1 ? .55 : .3) + h), .2, Mesh3D.shade(body, 1.12));
        if (has('bigfins')) {
          // Eldorado'nun ikiz roket stopları
          for (final d in [-.24, .24]) {
            s.revolve(1, (sd * x + d, hl - .5, top(1) + .75), [(0, .2), (.5, .2), (1.0, 0)], _red, n: 6);
          }
        } else {
          s.face([(sd * x - .14, hl + .12, top(1) + .2), (sd * x + .14, hl + .12, top(1) + .2), (sd * x + .1, hl, top(1) + (h > 1 ? .55 : .3) + h * .8), (sd * x - .1, hl, top(1) + (h > 1 ? .55 : .3) + h * .8)], _red, inn, flat: true);
        }
      }, bias: .7);
    }
  }
  if (has('gull') && v.model == 'mercedes-benz 300 sl' && s.fine) {
    s.part((0, y(.55), roofZ), () => s.bar((0, y(.49), roofZ + .02), (0, y(.64), roofZ - .1), .1, _chrome), bias: 1);
  }
  if (has('roofscoop')) s.box(-.5, y(.46), .5, y(.53), roofZ - .1, roofZ + .35, second, t: (0, .0, .6), bias: 1.2);
  if (has('visor')) s.part((0, y(.4), roofZ), () {}, bias: 1);
  if (has('spine')) s.part((0, y(.7), roofZ), () => s.bar((0, y(.5), roofZ + .03), (0, y(.88), cab.last.$2 + .05), .22, second), bias: 1.2);
  // Aynalar
  if (s.fine && !has('canopy') && !has('fenders')) {
    final a = cab[0];
    for (final sd in [-1.0, 1.0]) {
      final x = half(a.$1) * .95, yy = y(a.$1 + .06), z = a.$2 + .15;
      s.box(sd > 0 ? x : -x - .5, yy, sd > 0 ? x + .5 : -x, yy + .28, z, z + .38, has('chrome') ? _chrome : (has('blackroof') ? _black : body), bias: .5);
    }
  }
}

void _cabin(Solid3D s, CarSpec c, VehicleLook v, List<(double, double)> cab, double Function(double) y, double Function(double, double) hw, double roofZ, bool Function(String) has) {
  final zb = min(cab.first.$2, cab.last.$2);
  final bus = has('bus');
  final shell = has('whiteroof') || bus
      ? const Color(0xFFF2F1EC)
      : has('blackroof')
      ? const Color(0xFF1B1C20)
      : has('canvas')
      ? const Color(0xFF6E6A4C)
      : has('canopy')
      ? const Color(0xFF1B1B1E)
      : has('upper')
      ? (c.color2 ?? v.body)
      : v.body;
  // Beyaz/siyah tavan: direkler gövde renginde kalır.
  final pillar = bus ? const Color(0xFFF2F1EC) : (has('blackpillar') || has('blackroof') && !has('floating') || has('canvas') || has('canopy') ? shell : (has('floating') ? const Color(0xFF1B1C20) : (has('upper') ? shell : v.body)));
  P3 at(double t, double z, double sd, [double k = 1, double out = 0]) => (sd * (hw(t, z) * k + out), y(t), z);
  final mid = (0.0, y((cab.first.$1 + cab.last.$1) / 2), zb + (roofZ - zb) * .4);
  final n = cab.length;
  // Tavan ve cam yüzeyleri: uzaktan yakına.
  final order = [for (var i = 0; i < n - 1; i++) i];
  if (s.eye.$2 < mid.$2) {
    order.setAll(0, order.reversed.toList());
  }
  void panel(int i) {
    final a = cab[i], b = cab[i + 1];
    final win = i == 0 || i == n - 2;
    final roofC = win ? pillar : (has('glassroof') ? const Color(0xFF14202B) : (has('softtop') ? const Color(0xFF2A2A2E) : shell));
    s.face([at(a.$1, a.$2, -1), at(a.$1, a.$2, 1), at(b.$1, b.$2, 1), at(b.$1, b.$2, -1)], roofC, mid, gloss: .08);
    if (!win || has('canopy') && i != 0) return;
    // Cam: kenarda ince direk payı kalır.
    final lo = i == 0 ? a : b, hi = i == 0 ? b : a;
    P3 g(double k, double sd) {
      final t = lo.$1 + (hi.$1 - lo.$1) * k, z = lo.$2 + (hi.$2 - lo.$2) * k;
      return (sd * hw(t, z) * .87, y(t) + (i == 0 ? -.03 : .03), z + .03);
    }

    if (has('louvers') && i != 0) {
      for (var j = 0; j < 5; j++) {
        s.face([g(.08 + j * .17, -1), g(.08 + j * .17, 1), g(.19 + j * .17, 1), g(.19 + j * .17, -1)], const Color(0xFF17171B), mid);
      }
      return;
    }
    final big = has('canvas') || c.f.contains('spare') && i != 0;
    final k0 = big ? .42 : (i == 0 ? .05 : .08), k1 = big ? .86 : .9;
    if (bus && i == 0) {
      // Bölünmüş ön cam
      for (final (l, r) in [(-1.0, -.05), (.05, 1.0)]) {
        s.face([g(.36, l), g(.36, r), g(.86, r), g(.86, l)], _glass, mid, gloss: .25);
      }
      return;
    }
    s.face([g(k0, -1), g(k0, 1), g(k1, 1), g(k1, -1)], _glass, mid, gloss: .25);
    s.face([g(k0 + (k1 - k0) * .62, -.94), g(k0 + (k1 - k0) * .62, .94), g(k1, .94), g(k1, -.94)], const Color(0xFF4A6780), mid, gloss: .2);
  }

  void sides() {
    for (final sd in [-1.0, 1.0]) {
      if (!has('canopy')) s.face([for (final q in cab) at(q.$1, q.$2, sd)], pillar, mid);
      double lid(double t) => _lerp(cab, t);
      final gap = (roofZ - zb) * .13;
      final lo = zb + (has('canvas') ? (roofZ - zb) * .35 : .12);
      // Yan cam bandının başı ve sonu
      var a = cab.first.$1, b = cab.last.$1;
      while (lid(a) - gap < lo + .1 && a < .9) {
        a += .004;
      }
      while (lid(b) - gap < lo + .1 && b > a) {
        b -= .004;
      }
      if (has('canopy')) {
        for (final t in [cab[1].$1, .62, cab[n - 2].$1]) {
          s.bar(at(t, zb, sd), at(t, lid(t), sd), .16, const Color(0xFF17171B));
        }
        continue;
      }
      final cuts = [a, ...c.win.where((w) => w > a + .02 && w < b - .02), b];
      for (var i = 0; i < cuts.length - 1; i++) {
        final x0 = cuts[i] + (i == 0 ? 0 : .007), x1 = cuts[i + 1] - (i == cuts.length - 2 ? .004 : .007);
        final ts = [x0, for (final q in cab) if (q.$1 > x0 + .005 && q.$1 < x1 - .005) q.$1, x1];
        s.face([for (final t in ts) at(t, lo, sd, 1, .03), for (final t in ts.reversed) at(t, max(lo + .05, lid(t) - gap), sd, 1, .03)], i == 0 ? _glass : const Color(0xFF1E2C39), mid, gloss: .2);
      }
      if (has('chrome') && s.fine) {
        s.bar(at(a, lo - .06, sd, 1, .04), at(b, lo - .06, sd, 1, .04), .1, _chrome);
      }
      if (has('gull') || has('alpine')) {
        final t0 = cab[1].$1 + .02, t1 = cab[n - 2].$1 - .02;
        if (has('alpine')) s.face([at(t0 + .1, roofZ - .28, sd, 1, .04), at(t1, roofZ - .28, sd, 1, .04), at(t1, roofZ - .1, sd, 1, .04), at(t0 + .1, roofZ - .1, sd, 1, .04)], _glass, mid);
      }
    }
  }

  sides();
  for (final i in order) {
    panel(i);
  }
  if (c.stripe != null && !has('wrap') && !has('glassroof')) {
    for (var i = 1; i < n - 2; i++) {
      for (final sd in [-1.0, 1.0]) {
        final a = cab[i], b = cab[i + 1];
        s.face([(sd * .28, y(a.$1), a.$2 + .03), (sd * .85, y(a.$1), a.$2 + .03), (sd * .85, y(b.$1), b.$2 + .03), (sd * .28, y(b.$1), b.$2 + .03)], c.stripe!, mid);
      }
    }
  }
  if (v.number != null) {
    _number(s, v, (0, y(.62), roofZ + .06), (1, 0, 0), (0, 1, 0), .34, v.numberColor, mid);
  }
}

typedef _Quad = void Function(double x0, double x1, double a, double b, Color k, {bool flat, double t});
typedef _Disc = void Function(double x, double z, double rad, Color k, {required bool rear, bool flat, double t});
typedef _Deck = void Function(double t0, double t1, double x0, double x1, Color k, {double lift, bool flat});

void _front(Solid3D s, CarSpec c, Color body, double w, double z, double z0, double hl, _Quad q, _Disc d, _Deck deck, bool Function(String) has) {
  final h = z - z0;
  double zz(double k) => z0 + h * k;
  void bars(double x0, double x1, double a, double b, int n, Color k, {bool vert = false}) {
    if (!s.fine) return;
    for (var i = 0; i < n; i++) {
      final e = (i + .5) / n;
      if (vert) {
        final x = x0 + (x1 - x0) * e;
        q(x - .06, x + .06, a, b, k, t: .03);
      } else {
        final e2 = a + (b - a) * e;
        q(x0, x1, e2 - .05, e2 + .05, k, t: .03);
      }
    }
  }

  switch (c.front) {
    case 'shoe':
      q(-w * .98, -w * .35, zz(.05), zz(.45), _black);
      q(w * .35, w * .98, zz(.05), zz(.45), _black);
      d(0, zz(.5), .78, _chrome, rear: false);
      d(0, zz(.5), .64, _black, rear: false, t: .03);
    case 'low' || 'plainlow':
      q(-w * .94, -w * .3, zz(.08), zz(.5), _black);
      q(w * .3, w * .94, zz(.08), zz(.5), _black);
      q(-w * .3, w * .3, zz(.05), zz(.3), _black);
    case 'temple':
      q(-.95, .95, zz(.18), zz(1.06), _chrome);
      q(-.82, .82, zz(.22), zz(.96), const Color(0xFF55585E), t: .02);
      bars(-.82, .82, zz(.22), zz(.96), 9, _chrome, vert: true);
      q(-w * .95, w * .95, zz(.02), zz(.12), _chrome);
    case 'bars' || 'grid':
      q(-w * .62, w * .62, zz(.45), zz(.92), _black);
      bars(-w * .62, w * .62, zz(.45), zz(.92), 4, const Color(0xFF6B7078));
      q(-w, w, zz(0), zz(.3), const Color(0xFF26272B));
    case 'mesh2':
      q(-w * .5, w * .5, zz(.3), zz(.95), const Color(0xFF9AA08E));
      q(-w, w, zz(0), zz(.14), const Color(0xFF9AA08E));
    case 'wide' || 'black':
      q(-w * .94, w * .94, zz(.55), zz(.88), _black);
      q(-w * .7, w * .7, zz(.05), zz(.42), _black);
    case 'hex':
      s.face([for (final (x, k) in [(-.55, .9), (.55, .9), (.68, .5), (.5, .1), (-.5, .1), (-.68, .5)]) (x * w, -hl - .05, zz(k))], _black, (0, 0, zz(.5)));
      for (final sd in [-1.0, 1.0]) {
        q(min(sd * w * .75, sd * w * .97), max(sd * w * .75, sd * w * .97), zz(.1), zz(.5), _black);
      }
    case 'kidney':
      for (final sd in [-1.0, 1.0]) {
        final a = sd * .08, b = sd * .82;
        q(min(a, b) - .06, max(a, b) + .06, zz(.18), zz(.95), _chrome);
        q(min(a, b), max(a, b), zz(.22), zz(.91), _black, t: .02);
      }
      q(-w * .9, -w * .5, zz(.05), zz(.35), _black);
      q(w * .5, w * .9, zz(.05), zz(.35), _black);
    case 'kidneysmall':
      q(-w * .95, w * .95, zz(.48), zz(.86), _black);
      for (final sd in [-1.0, 1.0]) {
        q(min(sd * .06, sd * .36), max(sd * .06, sd * .36), zz(.42), zz(.95), _chrome, t: .02);
      }
      q(-w, w, zz(.12), zz(.28), _chrome);
    case 'tri':
      q(-w * .3, w * .3, zz(.1), zz(.6), _black);
      q(-w * .92, -w * .45, zz(.1), zz(.5), _black);
      q(w * .45, w * .92, zz(.1), zz(.5), _black);
    case 'redline':
      q(-w * .7, w * .7, zz(.66), zz(.82), _black);
      q(-w * .92, w * .92, zz(.82), zz(.87), const Color(0xFFFF4040));
      q(-w * .85, w * .85, zz(.05), zz(.38), _black);
    case 'mouth':
      s.face([for (final (x, k) in [(-.6, .55), (.6, .55), (.45, .15), (-.45, .15)]) (x * w, -hl - .05, zz(k))], _black, (0, 0, zz(.5)));
      if (has('chrome')) q(-w, w, zz(.05), zz(.14), _chrome);
    case 'oval' || 'oval3':
      s.face([for (var i = 0; i < 12; i++) (cos(i * pi / 6) * w * .62, -hl - .05, zz(.45) + sin(i * pi / 6) * h * .28)], _black, (0, 0, zz(.5)));
      if (c.front == 'oval3') {
        for (final x in [-.4, 0.0, .4]) {
          deck(.035, .05, x - .13, x + .13, _black);
        }
      }
      if (has('chrome')) q(-w * .6, w * .6, zz(.42), zz(.48), _chrome, t: .03);
    case 'tulip':
      q(-w * .55, w * .55, zz(.5), zz(.86), const Color(0xFF1C2226));
      bars(-w * .5, w * .5, zz(.5), zz(.86), 5, const Color(0xFF8FA0A8), vert: true);
      q(-w * .9, w * .9, zz(.02), zz(.3), const Color(0xFF26272B));
      q(-w * .95, w * .95, zz(.9), zz(.95), _lamp, flat: true);
    case 'grin':
      s.face([for (final (x, k) in [(-.4, .88), (.4, .88), (.68, .52), (.6, .12), (-.6, .12), (-.68, .52)]) (x * w, -hl - .05, zz(k))], _chrome, (0, 0, zz(.5)));
      s.face([for (final (x, k) in [(-.36, .82), (.36, .82), (.62, .5), (.55, .17), (-.55, .17), (-.62, .5)]) (x * w, -hl - .07, zz(k))], _black, (0, 0, zz(.5)));
      bars(-w * .56, w * .56, zz(.2), zz(.78), 4, _chrome);
    case 'bodygrid':
      q(-w * .5, w * .5, zz(.25), zz(.7), Mesh3D.shade(body, .55));
      bars(-w * .5, w * .5, zz(.25), zz(.7), 8, body, vert: true);
    case 'mesh':
      q(-w * .62, w * .62, zz(.32), zz(.92), _chrome);
      q(-w * .59, w * .59, zz(.36), zz(.88), const Color(0xFF2A2C31), t: .02);
      q(-w * .9, w * .9, zz(.04), zz(.24), _black);
    case 'slots':
      for (var i = 0; i < 7; i++) {
        final x = -w * .5 + i * w / 6;
        q(x - .12, x + .12, zz(.42), zz(.9), _black);
      }
      q(-w * 1.25, w * 1.25, zz(.02), zz(.28), _black, t: .3);
    case 'brass':
      q(-w * .8, w * .8, zz(.2), zz(1.05), const Color(0xFFC9A04A));
      q(-w * .66, w * .66, zz(.26), zz(.92), const Color(0xFF2A2C31), t: .02);
    case 'smile':
      s.face([for (final (x, k) in [(-.62, .82), (.62, .82), (.5, .42), (-.5, .42)]) (x * w, -hl - .05, zz(k))], _chrome, (0, 0, zz(.5)));
      bars(-w * .48, w * .48, zz(.45), zz(.78), 4, _black);
      q(-w * .95, w * .95, zz(.18), zz(.3), _chrome);
    case 'starbar':
      s.face([for (var i = 0; i < 12; i++) (cos(i * pi / 6) * w * .72, -hl - .05, zz(.5) + sin(i * pi / 6) * h * .3)], _black, (0, 0, zz(.5)));
      q(-w * .7, w * .7, zz(.47), zz(.54), _chrome, t: .03);
    case 'american':
      q(-w * .9, w * .9, zz(.38), zz(.74), const Color(0xFF8E949C));
      bars(-w * .9, w * .9, zz(.38), zz(.74), 3, _chrome);
      q(-w * 1.02, w * 1.02, zz(.05), zz(.32), _chrome, t: .1);
      for (final sd in [-1.0, 1.0]) {
        d(sd * w * .45, zz(.2), .28, _chrome, rear: false, t: .2);
      }
    case 'corral':
      q(-w * .45, w * .45, zz(.4), zz(.82), _black);
      q(-w * .1, w * .1, zz(.52), zz(.7), _chrome, t: .03);
      q(-w, w, zz(.1), zz(.26), _chrome);
    case 'moustache':
      d(0, zz(.72), .2, _chrome, rear: false);
      q(-w * .4, w * .4, zz(.68), zz(.74), _chrome);
      q(-w * .9, w * .9, zz(.08), zz(.2), _chrome);
    case 'plain':
      q(-w * .92, w * .92, zz(.5), zz(.86), _black);
      bars(-w * .55, w * .55, zz(.5), zz(.86), 3, const Color(0xFF6B7078));
      q(-w, w, zz(.1), zz(.28), has('chrome') ? _chrome : const Color(0xFF26272B), t: .06);
    case 'shield':
      q(-w * .92, w * .92, zz(.5), zz(.84), _black);
      s.face([(-.4, -hl - .08, zz(.88)), (.4, -hl - .08, zz(.88)), (0, -hl - .08, zz(.3))], _chrome, (0, 0, zz(.5)));
      q(-w, w, zz(.1), zz(.24), _chrome);
    case 'vee':
      s.face([(-w * .98, -hl - .05, zz(.98)), (w * .98, -hl - .05, zz(.98)), (0, -hl - .05, zz(.2))], _white, (0, 0, zz(.5)));
      q(-w * 1.02, w * 1.02, zz(-.02), zz(.13), _white, t: .1);
    default:
      if (has('chrome')) q(-w, w, zz(.1), zz(.24), _chrome);
      if (c.front == 'none' && !has('chrome')) q(-w * .7, w * .7, zz(.04), zz(.24), _black);
  }
  for (final sd in [-1.0, 1.0]) {
    void lamp(double a, double b, double k0, double k1) => q(min(sd * a, sd * b) * w, max(sd * a, sd * b) * w, zz(k0), zz(k1), _lamp, flat: true, t: .05);
    void up(double t0, double t1, double a, double b, [Color k = _lamp]) => deck(t0, t1, min(sd * a, sd * b), max(sd * a, sd * b), k, lift: .05, flat: true);
    switch (c.lamps) {
      case 'round' || 'inset':
        final x = c.lamps == 'inset' ? .34 : (c.front == 'slots' ? .72 : .78);
        d(sd * w * x, zz(.68), h * .2 + .08, has('chrome') ? _chrome : _black, rear: false, t: .04);
        d(sd * w * x, zz(.68), h * .2, _lamp, rear: false, flat: true, t: .07);
      case 'twin':
        d(sd * w * .82, zz(.64), h * .15, _lamp, rear: false, flat: true, t: .06);
        d(sd * w * .56, zz(.64), h * .15, _lamp, rear: false, flat: true, t: .06);
      case 'spots':
        d(sd * w * .78, zz(.7), h * .17, _lamp, rear: false, flat: true, t: .06);
        d(sd * w * .3, zz(.8), h * .2, _lamp, rear: false, flat: true, t: .3);
      case 'bug' || 'glassround' || 'lash' || 'oval' || 'roundlow' || 'scoopround' || 'glassoval':
        // Çamurluğun üstünde yukarı bakan yuvarlak far
        final o = (sd * w * (c.lamps == 'bug' ? .86 : .80), -hl + c.l * _m * .035, z - h * (c.lamps == 'bug' ? .06 : .16));
        s.ball((o.$1, o.$2, o.$3), c.lamps == 'bug' ? .46 : .4, _lamp);
        if (c.lamps == 'lash' && s.fine) up(.045, .075, .5, .85, _black);
      case 'y':
        up(.03, .10, .62, .92);
        up(.05, .075, .45, .7);
      case 'socket':
        up(.03, .12, .52, .90, _black);
        up(.05, .07, .6, .86);
      case 'blocks':
        for (var i = 0; i < 4; i++) {
          lamp(.44 + i * .13, .54 + i * .13, .66, .82);
        }
      case 'block':
        lamp(.60, .92, .62, .84);
      case 'boomerang':
        up(.02, .11, .70, .88);
        lamp(.62, .9, .82, .96);
      case 'cat':
        up(.05, .11, .5, .88);
      case 'rect' || 'rect2':
        lamp(.58, .92, .52, .82);
      case 'stadium':
        lamp(.52, .78, .35, .92);
        q(-w * .95, w * .95, zz(.8), zz(.88), _lamp, flat: true, t: .02);
      case 'quadslit':
        lamp(.62, .92, .70, .92);
        up(.02, .06, .62, .9);
      case 'thin':
        lamp(.52, .96, .72, .88);
        up(0, .035, .6, .92);
      case 'slit':
        lamp(.6, .96, .74, .92);
        up(0, .06, .62, .9);
      case 'fender' || 'brass':
        // Vosvos: far ön çamurluğun burnunda; Model T: ızgaranın iki yanında
        final fr = c.wd * _m / 2 * 1.24;
        final x = c.lamps == 'fender' ? c.w * _m / 2 * .80 : w * 1.1;
        final ly = c.lamps == 'fender' ? -hl + (c.l - c.wb) * .44 * _m - fr * .98 : -hl + .35;
        s.revolve(1, (sd * x, ly, c.lamps == 'fender' ? c.wd * _m / 2 * .9 + fr * .50 : z * .82), [(0, .36), (.3, .42), (.8, .1)], c.lamps == 'fender' ? body : const Color(0xFFC9A04A), n: 8, color: (g, r) => r == 0 && g == 0 ? _lamp : (c.lamps == 'fender' ? _chrome : const Color(0xFFC9A04A)));
    }
  }
}

void _rear(Solid3D s, CarSpec c, Color body, double w, double z, double z0, double hl, _Quad q, _Disc d, _Deck deck, bool Function(String) has) {
  final h = z - z0;
  double zz(double k) => z0 + h * k;
  final old = has('chrome') || has('bumper') || has('fenders');
  // Tampon / difüzör
  if (!old) {
    q(-w * .92, w * .92, zz(0), zz(c.clear > .25 ? .3 : .26), const Color(0xFF1E1F23));
  } else if (!has('fenders')) {
    q(-w * 1.02, w * 1.02, zz(.08), zz(.24), has('bumper') ? const Color(0xFF26272B) : _chrome, t: .08);
  }
  // Bagaj çizgisi
  if (s.fine && !old && c.clear < .2) q(-w * .7, w * .7, zz(.40), zz(.43), Mesh3D.shade(body, .6));
  for (final sd in [-1.0, 1.0]) {
    void l(double a, double b, double k0, double k1, [Color k = _red]) => q(min(sd * a, sd * b) * w, max(sd * a, sd * b) * w, zz(k0), zz(k1), k, flat: true, t: .04);
    switch (c.tail) {
      case 'quad':
        for (final x in [.80, .50]) {
          d(sd * w * x, zz(.72), h * .15, const Color(0xFF7A0E14), rear: true, t: .03);
          d(sd * w * x, zz(.72), h * .10, const Color(0xFFFF4A4A), rear: true, flat: true, t: .05);
        }
      case 'sixround':
        for (final x in [.36, .58, .80]) {
          d(sd * w * x, zz(.66), h * .13, _chrome, rear: true, t: .03);
          d(sd * w * x, zz(.66), h * .10, x == .58 ? _white : _red, rear: true, flat: true, t: .05);
        }
      case 'dots':
        d(sd * w * .78, zz(.70), h * .10, _red, rear: true, flat: true, t: .04);
        d(sd * w * .56, zz(.70), h * .10, _red, rear: true, flat: true, t: .04);
      case 'twinround':
        d(sd * w * .72, zz(.62), h * .17, _red, rear: true, flat: true, t: .04);
        d(sd * w * .72, zz(.62), h * .07, _amber, rear: true, flat: true, t: .06);
      case 'roundbig':
        d(sd * w * .76, zz(.62), h * .2, _chrome, rear: true, t: .03);
        d(sd * w * .76, zz(.62), h * .16, _red, rear: true, flat: true, t: .05);
      case 'roundthin':
        d(sd * w * .74, zz(.70), h * .14, _red, rear: true, flat: true, t: .04);
        d(sd * w * .74, zz(.70), h * .07, body, rear: true, t: .06);
      case 'oval':
        l(.55, .92, .56, .80);
        l(.62, .85, .62, .74, const Color(0xFF8E1018));
      case 'small':
        d(sd * w * .84, zz(.55), h * .07 + .06, _red, rear: true, flat: true, t: .04);
        if (c.clear > .25) d(sd * w * .84, zz(.38), h * .07 + .04, _amber, rear: true, flat: true, t: .04);
      case 'vert':
        l(.84, .98, .40, .95);
      case 'vertsmall':
        l(.80, .96, .46, .84);
      case 'square':
        l(.52, .70, .58, .80);
        l(.76, .94, .58, .80);
      case 'tri':
        for (var i = 0; i < 3; i++) {
          l(.52 + i * .15, .62 + i * .15, .46, .82);
        }
      case 'lshape':
        l(.5, .96, .68, .80);
        l(.84, .96, .48, .70);
      case 'cshape':
        l(.5, .96, .74, .82);
        l(.86, .96, .54, .8);
      case 'y' || 'yslim':
        l(.45, .92, .74, .82);
        l(.62, .74, .56, .76);
        l(.84, .94, .58, .8);
      case 'blocks':
        for (var i = 0; i < 4; i++) {
          for (var j = 0; j < 2; j++) {
            l(.40 + i * .14, .52 + i * .14, .46 + j * .2, .62 + j * .2, i == 1 ? _amber : _red);
          }
        }
      case 'thin':
        l(.45, .95, .68, .78);
      case 'fender':
        final fr = c.wd * _m / 2 * 1.24;
        s.ball((sd * c.w * _m / 2 * .80, -hl + ((c.l - c.wb) * .44 + c.wb) * _m + fr * .86, c.wd * _m / 2 * .9 + fr * .55), .3, _red);
      case 'wrap':
        l(.55, 1.0, .6, .85);
      case 'rect':
        l(.52, .95, .56, .80);
        if (has('bumper') || old) l(.52, .62, .56, .80, _amber);
    }
  }
  switch (c.tail) {
    case 'bar':
      q(-w * .97, w * .97, zz(.66), zz(.76), const Color(0xFF6A0C12), t: .03);
      q(-w * .97, w * .97, zz(.69), zz(.74), const Color(0xFFFF3A3A), flat: true, t: .05);
    case 'fullbar':
      q(-w * .97, w * .97, zz(.86), zz(.93), const Color(0xFFFF3A3A), flat: true, t: .04);
      q(-w * .9, w * .9, zz(.36), zz(.84), Mesh3D.shade(body, .92), t: .02);
    case 'racetrack':
      q(-w * .94, w * .94, zz(.58), zz(.86), const Color(0xFFFF3A3A), flat: true, t: .03);
      q(-w * .86, w * .86, zz(.66), zz(.78), _black, t: .05);
    case 'slats':
      q(-w * .92, w * .92, zz(.42), zz(.84), const Color(0xFF7A0E14), t: .02);
      for (var i = 0; i < 6; i++) {
        q(-w * .95, w * .95, zz(.42 + i * .075), zz(.46 + i * .075), _black, t: .05);
      }
    case 'grid':
      q(-w * .9, w * .9, zz(.38), zz(.82), _black, t: .02);
      for (final sd in [-1.0, 1.0]) {
        q(min(sd * w * .5, sd * w * .8), max(sd * w * .5, sd * w * .8), zz(.5), zz(.7), _red, flat: true, t: .04);
      }
    case 'rocket' || 'fin':
      q(-w * .8, w * .8, zz(.36), zz(.56), _chrome, t: .02);
  }
  // Plaka
  if (s.fine && !has('spare')) {
    final k = c.clear > .25 || old ? .42 : .30, pz = zz(k) + .28;
    q(-.7, .7, pz - .24, pz + .24, _white, t: .09);
    s.text('EMU', (-.5, hl + .16, pz + .17), (.09, 0, 0), (0, 0, -.068), const Color(0xFF1A1A20), (0, 0, pz));
  }
  // Egzozlar
  final pz = z0 + (old ? .02 : .3);
  if (c.pipes > 0) {
    final xs = switch (c.pipes) {
      1 => has('roundthin') ? [0.0] : (old ? [w * .5] : [-.34, .34]),
      2 => has('centerpipe') ? [-.22, .22] : [-w * .6, w * .6],
      3 => [-.42, 0.0, .42],
      _ => [-w * .72, -w * .52, w * .52, w * .72],
    };
    for (final x in xs) {
      s.revolve(1, (x, hl - .3, pz), [(0, .2), (.5, .22)], const Color(0xFFB4B9C0), n: 8);
      d(x, pz, .14, const Color(0xFF050506), rear: true, t: .17);
    }
  }
}

void _f1(Solid3D s, VehicleLook v, double spin) {
  // Yakın dönem aracında başlık halkası (halo) ve geniş, alçak burun var.
  final modern = !v.retro;
  final b = v.body, a = v.accent;
  const carbon = Color(0xFF222229);
  _shadow(s, 4.4, 8.4);
  for (final sd in [-1.0, 1.0]) {
    s.wheel(sd * 4.4, sd, -4.6, 1.55, 1.5, const Color(0xFF3A3D44), spokes: modern ? 0 : 5, spin: spin);
    s.wheel(sd * 4.5, sd, 4.9, 1.62, 1.95, const Color(0xFF3A3D44), spokes: modern ? 0 : 5, spin: spin);
    s.part((sd * 2, -4.6, 1.5), () {
      for (final z in [1.0, 1.9]) {
        s.bar((sd * .6, -4.2, z), (sd * 3.0, -4.7, z), .16, carbon);
        s.bar((sd * .6, -5.2, z), (sd * 3.0, -4.5, z), .16, carbon);
      }
    });
    s.part((sd * 2, 4.9, 1.5), () {
      s.bar((sd * .8, 4.2, 1.8), (sd * 2.7, 4.9, 1.7), .18, carbon);
      s.bar((sd * .8, 5.6, 1.2), (sd * 2.7, 4.9, 1.4), .18, carbon);
    });
    // Yan bölme: ön ağız koyu
    s.part((sd * 2.0, 1.4, 1.4), () => s.loft([(-1.6, .85, .5, 2.3), (0, 1.15, .4, 2.5), (2.4, .95, .4, 2.0), (4.4, .35, .4, 1.3)], b, x: sd * 1.75, ch: .3, capF: carbon, color: (band, seg) => band == 0 ? a : null));
    s.box(sd * 4.3 - .08, -9.0, sd * 4.3 + .08, -7.4, .25, 1.5, a);
    s.box(sd * 3.3 - .1, 6.6, sd * 3.3 + .1, 8.4, 1.4, 4.3, a);
  }
  s.box(-3.2, -1.4, 3.2, 5.8, .22, .4, carbon, bias: -4);
  // Ön kanat
  s.part((0, -8.2, .5), () {
    s.boxNow(-4.3, -8.9, 4.3, -7.9, .28, .42, a);
    s.boxNow(-4.3, -8.1, -1.0, -7.3, .55, .7, b);
    s.boxNow(1.0, -8.1, 4.3, -7.3, .55, .7, b);
  });
  s.part((0, -5, 1.2), () {
    s.loft([(-8.6, .45, .55, 1.05), (-6.6, .62, .75, 1.6), (-4.4, .85, .75, 2.1), (-2.2, 1.15, .6, 2.5)], b, ch: .3, color: (band, seg) => seg == 0 ? a : null);
    _number(s, v, (0, -5.0, 2.1), (1, 0, 0), (0, 1, -.1), .26, v.numberColor, (0, -4, 0));
  });
  s.part((0, .6, 1.6), () {
    s.loft([(-2.2, 1.15, .6, 2.5), (-1.2, 1.25, .6, 2.6), (1.2, 1.25, .6, 2.6), (2.0, 1.1, .6, 2.7)], b, ch: .3, capF: b);
    s.face([(-.75, -1.2, 2.63), (.75, -1.2, 2.63), (.75, 1.2, 2.63), (-.75, 1.2, 2.63)], const Color(0xFF0E0E12), (0, 0, 0));
  });
  s.part((0, .3, 3.1), () => _helmet(s, v, (0, .35, 3.1), .72), bias: .6);
  if (modern) {
    s.part((0, -.2, 3.5), () {
      s.bar((0, -1.5, 2.6), (0, -1.1, 3.75), .2, carbon);
      for (final sd in [-1.0, 1.0]) {
        s.bar((0, -1.1, 3.75), (sd * .8, -.2, 3.85), .26, carbon);
        s.bar((sd * .8, -.2, 3.85), (sd * .85, 1.6, 3.2), .26, carbon);
      }
    }, bias: 1.4);
  }
  // Motor kapağı ve hava kutusu
  s.part((0, 4, 2.6), () {
    s.loft([(1.5, .62, 2.2, 4.15), (3.0, .60, 1.6, 3.6), (5.6, .45, 1.2, 2.5), (7.4, .3, 1.0, 1.9)], b, ch: .4, capF: carbon);
    for (final sd in [-1.0, 1.0]) {
      _number(s, v, (sd * .66, 3.2, 2.75), (0, sd > 0 ? -1 : 1, 0), (0, 0, -1), .2, v.numberColor, (0, 3.6, 2.6));
    }
  }, bias: .3);
  // Arka kanat
  s.part((0, 7.6, 3.8), () {
    s.bar((0, 7.0, 1.6), (0, 7.4, 3.8), .24, carbon);
    s.boxNow(-3.3, 6.8, 3.3, 8.0, 3.7, 3.88, carbon);
    s.face([(-3.2, 7.7, 4.25), (3.2, 7.7, 4.25), (3.2, 8.35, 3.75), (-3.2, 8.35, 3.75)], a, (0, 6, 3));
    s.face([(-3.2, 7.7, 4.25), (3.2, 7.7, 4.25), (3.2, 8.35, 3.75), (-3.2, 8.35, 3.75)], a, (0, 9, 5));
    if (s.fine) s.text('EMU', (-1.1, 8.40, 4.22), (.2, 0, 0), (0, .06, -.085), v.sponsorColor, (0, 6, 3));
  }, bias: .4);
  s.part((0, 7.7, 1.3), () {
    s.boxNow(-1.5, 6.6, 1.5, 7.6, .3, 1.0, carbon, t: (.3, 0, 0));
    s.face([(-.2, 7.68, 1.5), (.2, 7.68, 1.5), (.2, 7.68, 1.1), (-.2, 7.68, 1.1)], const Color(0xFFFF3A30), (0, 0, 1), flat: true);
  });
}

/// 1950-60'ların puro gövdeli yarış arabası.
void _oldRacer(Solid3D s, VehicleLook v, double spin) {
  final late = v.number == 2 && v.accent == const Color(0xFFF4F4F4);
  _shadow(s, 3.6, 7);
  for (final sd in [-1.0, 1.0]) {
    s.wheel(sd * 3.5, sd, -4.2, 1.5, .85, _chrome, spokes: 12, spin: spin, size: .74);
    s.wheel(sd * 3.6, sd, 4.0, 1.6, late ? 1.5 : 1.0, _chrome, spokes: 12, spin: spin, size: .74);
    for (final wy in [-4.2, 4.0]) {
      s.part((sd * 2, wy, 1.5), () {
        s.bar((sd * .8, wy - .5, 1.4), (sd * 2.7, wy, 1.5), .18, const Color(0xFF55585E));
        s.bar((sd * .8, wy + .5, 1.8), (sd * 2.7, wy, 1.6), .18, const Color(0xFF55585E));
      });
    }
    // Uzun yan egzoz
    s.part((sd * 1.6, 3, 1.4), () => s.revolve(1, (sd * 1.45, 1.5, 1.4), [(0, .17), (6.2, .2)], _chrome, n: 6));
  }
  Color? band(int b, int g) => g == 0 ? v.accent : null;
  s.part((0, 0, 1.6), () {
    s.loft([(-7.0, .75, .9, 2.0), (-6.2, 1.05, .7, 2.4), (-3, 1.3, .6, 2.8), (0, 1.4, .6, 3.0), (3, 1.35, .6, 2.9), (5.4, .95, .7, 2.4), (7.0, .3, 1.0, 1.7)], v.body, ch: .42, capF: _black, color: band);
    s.face([(-.85, -.5, 3.03), (.85, -.5, 3.03), (.85, 1.8, 3.0), (-.85, 1.8, 3.0)], const Color(0xFF2A1A12), (0, 0, 0));
    s.face([for (var i = 0; i < 10; i++) (cos(i * pi / 5) * .95, -3.2 + sin(i * pi / 5) * .95, 2.84 + sin(i * pi / 5) * .06)], v.accent, (0, -3, 0), flat: true);
    _number(s, v, (0, -3.2, 2.9), (1, 0, 0), (0, 1, .05), .26, _black, (0, -3, 0));
  }, bias: -1);
  s.part((0, -.6, 3.3), () => s.sheet([(-.8, -.5, 3.0), (.8, -.5, 3.0), (.6, -.2, 3.7), (-.6, -.2, 3.7)], const Color(0x99B8D4E8)));
  s.part((0, .8, 3.4), () {
    s.boxNow(-.7, .5, .7, 1.4, 2.7, 3.5, const Color(0xFFE8E4D8), t: (.15, 0, 0));
    _helmet(s, v, (0, .8, 4.0), .62);
  });
}

void _moto(Solid3D s, VehicleLook v, double spin) {
  // Yarış motosikleti: gerçek 2,1 m boy; okunaklı olsun diye 1,35 kat.
  final b = v.body, a = v.accent;
  final old = v.retro;
  _shadow(s, 1.3, 4.6);
  const w = .62;
  for (final wy in [-3.3, 3.3]) {
    final rr = 1.42;
    s.part((0, wy, rr), () {
      final x = wy > 0 ? w * .62 : w * .5;
      s.tread(x, 1, wy, rr, x * 2);
      for (final sd in [-1.0, 1.0]) {
        s.rim(sd * x, sd, wy, rr, old ? _chrome : (wy > 0 ? a : b), spokes: old ? 12 : 6, spin: spin, size: .74);
      }
    });
  }
  for (final sd in [-1.0, 1.0]) {
    s.part((sd * .5, -2.7, 2), () => s.bar((sd * .42, -3.3, 1.42), (sd * .42, -2.2, 3.6), .22, const Color(0xFFC9A04A)));
    s.part((sd * .5, 2.4, 1.4), () => s.bar((sd * .5, 1.0, 1.6), (sd * .5, 3.3, 1.42), .3, const Color(0xFF8E949C)));
  }
  // Grenaj ve depo
  s.part((0, -.8, 2.2), () {
    s.loft([(-3.0, .28, 2.5, 3.7), (-2.3, .62, 1.6, 4.2), (-1.0, .82, .9, 3.9), (.6, .74, .9, 3.4), (1.6, .45, 1.2, 3.1)], b, ch: .3, color: (band, seg) => band == 0 ? a : null);
    s.face([(-.3, -3.02, 3.4), (.3, -3.02, 3.4), (.4, -3.02, 2.9), (-.4, -3.02, 2.9)], old ? _lamp : _white, (0, 0, 3));
    _number(s, v, (0, -3.08, 3.15), (-1, 0, 0), (0, 0, -1), .13, _black, (0, 0, 3));
    for (final sd in [-1.0, 1.0]) {
      s.face([(sd * .86, -1.5, 3.2), (sd * .86, .1, 3.2), (sd * .86, .1, 1.9), (sd * .86, -1.5, 1.9)], _white, (0, -.7, 2.5));
      _number(s, v, (sd * .89, -.7, 2.55), (0, sd > 0 ? -1 : 1, 0), (0, 0, -1), .18, _black, (0, -.7, 2.5));
    }
  });
  s.part((0, -2.4, 4.4), () => s.sheet([(-.42, -2.5, 4.1), (.42, -2.5, 4.1), (.32, -1.8, 4.8), (-.32, -1.8, 4.8)], const Color(0x9930404E)));
  // Kuyruk
  s.part((0, 3.0, 3.6), () {
    s.loft([(1.4, .5, 3.0, 3.6), (2.8, .42, 3.3, 3.9), (4.2, .16, 3.8, 4.15)], a, ch: .2);
    s.face([(-.22, 4.24, 4.1), (.22, 4.24, 4.1), (.18, 4.2, 3.86), (-.18, 4.2, 3.86)], _red, (0, 0, 4), flat: true);
  });
  s.part((.8, 2.6, 1.6), () => s.revolve(1, (.75, 1.6, 1.35), [(0, .2), (.4, .32), (2.0, .32)], const Color(0xFFB4B9C0), n: 8));
  // Sürücü öne yatık
  s.part((0, .6, 4.4), () {
    for (final sd in [-1.0, 1.0]) {
      s.bar((sd * .5, 1.9, 3.7), (sd * 1.0, .1, 3.0), .62, a);
      s.bar((sd * 1.0, .1, 3.0), (sd * .8, 1.2, 1.7), .46, b);
      s.boxNow(sd * .8 - .2, .9, sd * .8 + .2, 1.8, 1.4, 1.75, _black);
    }
    s.loft([(-1.2, .72, 4.1, 5.2), (0, .85, 3.9, 5.3), (1.3, .7, 3.6, 4.7), (2.2, .55, 3.5, 4.2)], b, ch: .35, color: (band, seg) => seg == 0 || band == 0 ? a : null);
    _number(s, v, (0, .1, 5.36), (1, 0, 0), (0, 1, -.1), .2, v.numberColor, (0, 0, 3));
    for (final sd in [-1.0, 1.0]) {
      s.bar((sd * .8, -.8, 4.8), (sd * 1.15, -1.5, 4.1), .4, b);
      s.bar((sd * 1.15, -1.5, 4.1), (sd * .85, -2.1, 3.95), .34, _black);
    }
    _helmet(s, v, (0, -1.6, 5.2), .72);
  }, bias: .8);
}
