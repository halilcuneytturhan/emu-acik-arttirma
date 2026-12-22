import 'dart:math';

import 'package:flutter/material.dart';

import 'view3d.dart';

typedef P3 = (double, double, double);

/// Araç ve yaratık modelleri için yerel uzayda katı cisim kurucusu.
///
/// Yerel eksenler: x sağ, y geri (burun -y), z yukarı; birim [u]. Yüzler
/// kameraya bakıp bakmadığına göre elenir, ışığa göre gölgelenir; parçalar
/// uzaktan yakına çizilir.
class Solid3D {
  Solid3D(this.m, this.p, double heading, this.u, {this.z0 = 0, double roll = 0}) : _c = cos(heading), _s = sin(heading), _rc = cos(roll), _rs = sin(roll) {
    final g = m.cam.ground - p;
    eye = _unroll(((-g.dx * _s + g.dy * _c) / u, -(g.dx * _c + g.dy * _s) / u, (m.cam.height - z0) / u));
    // Güneş dünyada sabit; araç dönünce gölgeli yanı değişir.
    const lx = -0.42, ly = 0.38;
    _light = _unroll((-lx * _s + ly * _c, -(lx * _c + ly * _s), 0.82));
    // Bir birimin ekrandaki boyu: uzaktaki araçta ince ayrıntı çizilmez.
    px = m.cam.scaleAt(p) * u;
  }

  final Mesh3D m;
  final Offset p;
  final double u, _c, _s, _rc, _rs;

  /// Yana yatış (+ sağa) yerdeki eksen çevresindedir; göz ve ışık ters döner.
  P3 _unroll(P3 q) => (q.$1 * _rc - q.$3 * _rs, q.$2, q.$1 * _rs + q.$3 * _rc);

  /// Cismin yerden yüksekliği (zıplayan at gibi), dünya birimi.
  final double z0;
  late final P3 eye, _light;
  late final double px;

  /// Yakın plan: yazı, plaka, kapı kolu gibi küçük ayrıntılar çizilsin mi?
  bool get fine => px > 3.2;

  final _parts = <(double, void Function())>[];

  /// Yerel nokta → dünya.
  P3 world(P3 q) => _w(q);
  P3 _w(P3 q) {
    final x = (q.$1 * _rc + q.$3 * _rs) * u, y = q.$2 * u;
    return (p.dx - x * _s - y * _c, p.dy + x * _c - y * _s, max(0.0, q.$3 * _rc - q.$1 * _rs) * u + z0);
  }

  double _d2(P3 a) {
    final x = a.$1 - eye.$1, y = a.$2 - eye.$2, z = a.$3 - eye.$3;
    return x * x + y * y + z * z;
  }

  /// Parçayı sıraya koyar. [at] parçanın ortası, [bias] öne çekme (birim).
  void part(P3 at, void Function() draw, {double bias = 0}) => _parts.add((sqrt(_d2(at)) - bias, draw));

  void flush() {
    _parts.sort((a, b) => b.$1.compareTo(a.$1));
    for (final (_, d) in _parts) {
      d();
    }
    _parts.clear();
  }

  static P3 _normal(List<P3> f) {
    // Newell: düz olmayan dörtgende de düzgün sonuç verir.
    var x = 0.0, y = 0.0, z = 0.0;
    for (var i = 0; i < f.length; i++) {
      final a = f[i], b = f[(i + 1) % f.length];
      x += (a.$2 - b.$2) * (a.$3 + b.$3);
      y += (a.$3 - b.$3) * (a.$1 + b.$1);
      z += (a.$1 - b.$1) * (a.$2 + b.$2);
    }
    final l = sqrt(x * x + y * y + z * z);
    return l < 1e-9 ? (0, 0, 1) : (x / l, y / l, z / l);
  }

  Color lit(Color c, P3 n, {double gloss = 0}) {
    final d = n.$1 * _light.$1 + n.$2 * _light.$2 + n.$3 * _light.$3;
    final k = 0.66 + 0.34 * max(0.0, d) + 0.08 * n.$3 + (d > 0.8 ? gloss : 0);
    return Mesh3D.shade(c, k);
  }

  /// Yüz: [inside] cismin içindeki bir nokta; yüz ondan dışa bakar.
  /// Kameraya bakmıyorsa çizilmez. [flat]: gölgesiz (far, stop, yazı).
  bool face(List<P3> f, Color c, P3 inside, {bool flat = false, double gloss = 0}) {
    var n = _normal(f);
    final o = f[0];
    if (n.$1 * (o.$1 - inside.$1) + n.$2 * (o.$2 - inside.$2) + n.$3 * (o.$3 - inside.$3) < 0) n = (-n.$1, -n.$2, -n.$3);
    if (n.$1 * (eye.$1 - o.$1) + n.$2 * (eye.$2 - o.$2) + n.$3 * (eye.$3 - o.$3) <= 0) return false;
    m.poly([for (final q in f) _w(q)], flat ? c : lit(c, n, gloss: gloss));
    return true;
  }

  /// İki yüzlü ince levha (yelken, kanat, cam).
  void sheet(List<P3> f, Color c) {
    var n = _normal(f);
    final o = f[0];
    if (n.$1 * (eye.$1 - o.$1) + n.$2 * (eye.$2 - o.$2) + n.$3 * (eye.$3 - o.$3) < 0) n = (-n.$1, -n.$2, -n.$3);
    m.poly([for (final q in f) _w(q)], lit(c, n));
  }

  /// Kameraya dönük çubuk (direk, kol, pervane).
  void bar(P3 a, P3 b, double w, Color c) {
    final d = (b.$1 - a.$1, b.$2 - a.$2, b.$3 - a.$3);
    final v = (eye.$1 - a.$1, eye.$2 - a.$2, eye.$3 - a.$3);
    final n = (d.$2 * v.$3 - d.$3 * v.$2, d.$3 * v.$1 - d.$1 * v.$3, d.$1 * v.$2 - d.$2 * v.$1);
    final l = sqrt(n.$1 * n.$1 + n.$2 * n.$2 + n.$3 * n.$3);
    if (l < 1e-9) return;
    final k = w / 2 / l;
    final o = (n.$1 * k, n.$2 * k, n.$3 * k);
    P3 s(P3 q, double e) => (q.$1 + o.$1 * e, q.$2 + o.$2 * e, q.$3 + o.$3 * e);
    m.poly([_w(s(a, 1)), _w(s(b, 1)), _w(s(b, -1)), _w(s(a, -1))], c);
  }

  /// Kutu; [t] üst yüzün daralması (yan, ön, arka).
  void box(double l, double f, double r, double k, double z0, double z1, Color c, {P3 t = (0, 0, 0), Color? top, double bias = 0}) {
    final i = ((l + r) / 2, (f + k) / 2, (z0 + z1) / 2);
    part(i, () => boxNow(l, f, r, k, z0, z1, c, t: t, top: top), bias: bias);
  }

  void boxNow(double l, double f, double r, double k, double z0, double z1, Color c, {P3 t = (0, 0, 0), Color? top}) {
    final i = ((l + r) / 2, (f + k) / 2, (z0 + z1) / 2);
    final b = [(l, f, z0), (r, f, z0), (r, k, z0), (l, k, z0)];
    final h = [(l + t.$1, f + t.$2, z1), (r - t.$1, f + t.$2, z1), (r - t.$1, k - t.$3, z1), (l + t.$1, k - t.$3, z1)];
    for (var a = 0; a < 4; a++) {
      final e = (a + 1) % 4;
      face([b[a], b[e], h[e], h[a]], c, i);
    }
    face(h, top ?? c, i);
  }

  static final _circle = {
    for (final n in [6, 8, 10, 12, 14]) n: [for (var i = 0; i < n; i++) (cos(i * 2 * pi / n + pi / n), sin(i * 2 * pi / n + pi / n))],
  };

  /// Dönel cisim: [prof] eksen boyunca (konum, yarıçap). [axis] 0:x 1:y 2:z.
  /// [sq] ikinci yöndeki basıklık. [color] dilim ve halkaya göre renk.
  void revolve(int axis, P3 o, List<(double, double)> prof, Color c, {int n = 10, double sq = 1, Color Function(int seg, int ring)? color}) {
    // Uzaktaki yuvarlaklar daha az köşeyle aynı görünür.
    if (color == null && !fine && n > 8) n = 8;
    final ci = _circle[n]!;
    P3 at((double, double) q, int i) {
      final (cs, sn) = ci[i % n];
      final a = q.$2 * cs, b = q.$2 * sn * sq;
      return switch (axis) {
        0 => (o.$1 + q.$1, o.$2 + a, o.$3 + b),
        1 => (o.$1 + a, o.$2 + q.$1, o.$3 + b),
        _ => (o.$1 + a, o.$2 + b, o.$3 + q.$1),
      };
    }

    P3 mid(double t) => switch (axis) { 0 => (o.$1 + t, o.$2, o.$3), 1 => (o.$1, o.$2 + t, o.$3), _ => (o.$1, o.$2, o.$3 + t) };
    final lo = prof.first, hi = prof.last, half = mid((lo.$1 + hi.$1) / 2);
    if (lo.$2 > 0.01) face([for (var i = 0; i < n; i++) at(lo, i)], color?.call(0, 0) ?? c, half);
    if (hi.$2 > 0.01) face([for (var i = 0; i < n; i++) at(hi, i)], color?.call(0, prof.length - 2) ?? c, half);
    // Halkalar uzaktan yakına: kambur biçimlerde de doğru örtüşür.
    final far = _d2(mid(lo.$1)) > _d2(mid(hi.$1));
    for (var j = 0; j < prof.length - 1; j++) {
      final r = far ? j : prof.length - 2 - j;
      final a = prof[r], b = prof[r + 1], inn = mid((a.$1 + b.$1) / 2);
      for (var i = 0; i < n; i++) {
        final f = a.$2 < 0.01 ? [at(a, i), at(b, i), at(b, i + 1)] : (b.$2 < 0.01 ? [at(a, i), at(b, i), at(a, i + 1)] : [at(a, i), at(b, i), at(b, i + 1), at(a, i + 1)]);
        face(f, color?.call(i, r) ?? c, inn);
      }
    }
  }

  /// Küre / yumurta.
  void ball(P3 o, double r, Color c, {double sz = 1, int n = 8}) =>
      revolve(2, o, [(-r * sz, 0), (-r * 0.7 * sz, r * 0.72), (0, r), (r * 0.7 * sz, r * 0.72), (r * sz, 0)], c, n: n);

  /// Tekerlek: dış yüzü [x]'te, [w] kalınlık içeri doğru ([side] ±1).
  /// Lastiğin sırtı gövdeden önce, jantı sonra çizilebilsin diye ikiye ayrılır.
  void tread(double x, double side, double y, double r, double w, {int n = 14}) =>
      revolve(0, (x - side * w, y, r), side > 0 ? [(0, r * 0.94), (w * 0.15, r), (w * 0.85, r), (w, r * 0.92)] : [(-w, r * 0.92), (-w * 0.85, r), (-w * 0.15, r), (0, r * 0.94)], const Color(0xFF1C1C21), n: n);

  void rim(double x, double side, double y, double r, Color c, {int spokes = 5, double spin = 0, double size = 0.66, int n = 14}) {
    final inn = (x - side, y, r);
    if (!fine) n = 8;
    List<P3> disc(double k, double out) => [for (final (a, b) in Solid3D._circle[n]!) (x + side * out, y + a * r * k, r + b * r * k)];
    if (!face(disc(0.93, 0.0), const Color(0xFF232329), inn)) return;
    if (px * r < 3) {
      face(disc(size, 0.01), Mesh3D.shade(c, 0.8), inn);
      return;
    }
    face(disc(size, 0.01), spokes == 0 ? c : const Color(0xFF111114), inn);
    if (spokes == 0) {
      face(disc(size * 0.45, 0.02), Mesh3D.shade(c, 0.75), inn);
      return;
    }
    for (var i = 0; i < spokes; i++) {
      final a = spin + i * 2 * pi / spokes, w = min(0.34, 1.5 / spokes);
      P3 q(double an, double k) => (x + side * 0.02, y + cos(an) * r * k, r + sin(an) * r * k);
      face([q(a - w * 1.6, size * 0.25), q(a - w * 0.6, size), q(a + w * 0.6, size), q(a + w * 1.6, size * 0.25)], c, inn);
    }
    face(disc(size * 0.28, 0.03), c, inn);
  }

  void wheel(double x, double side, double y, double r, double w, Color rimC, {int spokes = 5, double spin = 0, double size = 0.66}) =>
      part((x - side * w / 2, y, r), () {
        tread(x, side, y, r, w);
        rim(x, side, y, r, rimC, spokes: spokes, spin: spin, size: size);
      });

  /// Kesitlerden gövde: her kesit (y, yarı genişlik, alt, üst). [ch] omuz
  /// yuvarlaklığı 0..1, [cb] alt daralma. [color] bant (0 alt yan, 1 yan,
  /// 2 omuz, 3 üst) ve parça sırasına göre renk; null ise [c].
  void loft(List<(double, double, double, double)> s, Color c, {double ch = 0.3, double cb = 0.1, double gloss = 0.06, Color? Function(int band, int seg)? color, double x = 0, bool caps = true, Color? capF, Color? capR}) {
    List<P3> ring((double, double, double, double) q, double sd) {
      final (y, w, z0, z1) = q;
      final h = z1 - z0;
      return [(x + sd * w * (1 - cb), y, z0), (x + sd * w, y, z0 + h * 0.42), (x + sd * w * (1 - ch * 0.14), y, z1 - h * ch), (x + sd * w * (1 - ch * 0.62), y, z1)];
    }

    final q = <(double, List<P3>, Color, P3)>[];
    void add(List<P3> f, Color k, P3 i) => q.add((_d2(((f[0].$1 + f[2].$1) / 2, (f[0].$2 + f[2].$2) / 2, (f[0].$3 + f[2].$3) / 2)), f, k, i));
    for (var i = 0; i < s.length - 1; i++) {
      final a = s[i], b = s[i + 1];
      final inn = (x, (a.$1 + b.$1) / 2, (min(a.$3, b.$3) + min(a.$4, b.$4)) / 2);
      final al = ring(a, -1), ar = ring(a, 1), bl = ring(b, -1), br = ring(b, 1);
      for (var k = 0; k < 3; k++) {
        final col = color?.call(k, i) ?? c;
        add([al[k], bl[k], bl[k + 1], al[k + 1]], col, inn);
        add([ar[k], br[k], br[k + 1], ar[k + 1]], col, inn);
      }
      add([al[3], ar[3], br[3], bl[3]], color?.call(3, i) ?? c, inn);
    }
    if (caps) {
      final m = (x, (s.first.$1 + s.last.$1) / 2, (s.first.$3 + s.first.$4) / 2);
      for (final (e, k) in [(s.first, capF), (s.last, capR)]) {
        final l = ring(e, -1), r = ring(e, 1);
        add([...l, ...r.reversed], k ?? color?.call(1, e == s.first ? 0 : s.length - 2) ?? c, m);
      }
    }
    q.sort((a, b) => b.$1.compareTo(a.$1));
    for (final (_, f, k, i) in q) {
      face(f, k, i, gloss: gloss);
    }
  }

  static const _glyph = {
    '0': [7, 5, 5, 5, 7], '1': [2, 6, 2, 2, 7], '2': [7, 1, 7, 4, 7], '3': [7, 1, 7, 1, 7], '4': [5, 5, 7, 1, 1],
    '5': [7, 4, 7, 1, 7], '6': [7, 4, 7, 5, 7], '7': [7, 1, 2, 2, 2], '8': [7, 5, 7, 5, 7], '9': [7, 5, 7, 1, 7],
    'E': [7, 4, 6, 4, 7], 'M': [5, 7, 7, 5, 5], 'U': [5, 5, 5, 5, 7],
  };

  /// Yüzeye piksel yazı: [o] sol üst köşe, [r] sağ ve [d] aşağı yön (bir piksel).
  void text(String t, P3 o, P3 r, P3 d, Color c, P3 inside) {
    P3 at(double x, double y) => (o.$1 + r.$1 * x + d.$1 * y, o.$2 + r.$2 * x + d.$2 * y, o.$3 + r.$3 * x + d.$3 * y);
    var x0 = 0.0;
    for (final ch in t.split('')) {
      final g = _glyph[ch];
      if (g == null) continue;
      for (var row = 0; row < 5; row++) {
        for (var col = 0; col < 3; col++) {
          if (g[row] & (4 >> col) == 0) continue;
          var e = col;
          while (e < 2 && g[row] & (4 >> (e + 1)) != 0) {
            e++;
          }
          final a = x0 + col, b = x0 + e + 1;
          face([at(a, row + 0.0), at(b, row + 0.0), at(b, row + 1.0), at(a, row + 1.0)], c, inside, flat: true);
          col = e;
        }
      }
      x0 += 4;
    }
  }
}
