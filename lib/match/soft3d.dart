import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'view3d.dart';

typedef V3 = (double, double, double);

V3 add3(V3 a, V3 b) => (a.$1 + b.$1, a.$2 + b.$2, a.$3 + b.$3);
V3 sub3(V3 a, V3 b) => (a.$1 - b.$1, a.$2 - b.$2, a.$3 - b.$3);
V3 mul3(V3 a, double k) => (a.$1 * k, a.$2 * k, a.$3 * k);
V3 mix3(V3 a, V3 b, double t) => (a.$1 + (b.$1 - a.$1) * t, a.$2 + (b.$2 - a.$2) * t, a.$3 + (b.$3 - a.$3) * t);
double dot3(V3 a, V3 b) => a.$1 * b.$1 + a.$2 * b.$2 + a.$3 * b.$3;
V3 cross3(V3 a, V3 b) => (a.$2 * b.$3 - a.$3 * b.$2, a.$3 * b.$1 - a.$1 * b.$3, a.$1 * b.$2 - a.$2 * b.$1);
double len3(V3 a) => sqrt(dot3(a, a));
V3 unit3(V3 a) {
  final l = len3(a);
  return l < 1e-9 ? (0, 0, 1) : (a.$1 / l, a.$2 / l, a.$3 / l);
}

/// Tekrarlanabilir pürüz, 0..1.
double noise3(double x, double y, [double z = 0]) {
  final v = sin(x * 12.9898 + y * 78.233 + z * 37.719) * 43758.5453;
  return v - v.floorToDouble();
}

/// Yüzeyin ışığa cevabı.
class Mat {
  const Mat({this.gloss = .15, this.shine = 18, this.rim = .35, this.metal = 0, this.glow = 0, this.alpha = 1, this.fur = 0, this.edge = 0});

  /// Parlama gücü ve keskinliği, kenar ışığı, metal yansıması, kendi ışığı,
  /// saydamlık, tüy pürüzü, saydam cisimde kenarın koyulaşması.
  final double gloss, shine, rim, metal, glow, alpha, fur, edge;
}

/// Yumuşak gölgeli gerçek üç boyutlu ağ: ışık her köşede hesaplanır, üçgenler
/// uzaktan yakına sıralanıp tek seferde basılır.
class Soft3D {
  Soft3D(this.cam) {
    final f = Offset(cam.fx, cam.fy), r = Offset(-cam.fy, cam.fx);
    // Güneş hep kameranın sol üstünden: gövdenin görünen yanı aydınlık.
    final l = r * -.62 - f * .5;
    _l = unit3((l.dx, l.dy, .86));
    _eye = (cam.ground.dx, cam.ground.dy, cam.height);
  }

  final Cam3D cam;
  late final V3 _l, _eye;
  static Float32List _xy = Float32List(16000);
  static Int32List _col = Int32List(8000);
  static Float32List _dep = Float32List(8000);
  static Uint8List _back = Uint8List(8000);
  static Int64List _tri = Int64List(16000);
  static Int64List _key = Int64List(16000);
  int _n = 0, _t = 0;

  /// Çizilen her rengin üstüne binen parlama (darbe) ve etki rengi.
  double flash = 0;
  Color? tint;
  double tintK = 0;

  int vert(V3 p, V3 n, Color c, Mat m, {bool closed = false}) {
    if (_n + 1 >= _col.length) {
      _xy = Float32List(_xy.length * 2)..setAll(0, _xy);
      _col = Int32List(_col.length * 2)..setAll(0, _col);
      _dep = Float32List(_dep.length * 2)..setAll(0, _dep);
      _back = Uint8List(_back.length * 2)..setAll(0, _back);
    }
    final s = cam.at(Offset(p.$1, p.$2), p.$3), v = unit3(sub3(_eye, p));
    _xy[_n * 2] = s.dx;
    _xy[_n * 2 + 1] = s.dy;
    _dep[_n] = cam.depthXY(p.$1, p.$2, p.$3);
    final f = dot3(n, v);
    _back[_n] = f < 0 ? 1 : 0;
    // Kapalı cisimde arkada kalan köşe görünmez: ışığı hesaplanmaz.
    _col[_n] = closed && f < -.35 ? _dim(c) : _light(p, n, v, c, m);
    return _n++;
  }

  static int _dim(Color c) => 0xFF000000 | (c.r * 96).toInt() << 16 | (c.g * 100).toInt() << 8 | (c.b * 112).toInt();

  int _light(V3 p, V3 n, V3 v, Color c, Mat m) {
    var r = c.r, g = c.g, b = c.b;
    if (tint case final t?) {
      r += (t.r - r) * tintK;
      g += (t.g - g) * tintK;
      b += (t.b - b) * tintK;
    }
    if (m.fur > 0) {
      final k = 1 + (noise3((p.$1 * 9).floorToDouble(), (p.$2 * 9).floorToDouble(), (p.$3 * 9).floorToDouble()) - .5) * m.fur;
      r *= k;
      g *= k;
      b *= k;
    }
    final d = dot3(n, _l), wrap = ((d + .3) / 1.3).clamp(0.0, 1.0), nv = max(0.0, dot3(n, v));
    var k = .36 + .13 * n.$3 + .74 * wrap * sqrt(wrap);
    if (m.metal > 0) {
      // Gök, ufuk çizgisi ve yer metalde yansır.
      final rz = 2 * nv * n.$3 - v.$3;
      final e = rz > .12 ? .78 + .55 * rz : (rz > -.06 ? .34 : .5 + .25 * -rz);
      k = k * (1 - m.metal) + e * m.metal * (.72 + .45 * wrap);
    }
    k += (1 - k) * m.glow;
    // Gölgede serin; metalde sıcak kalır.
    final cool = 1 - m.metal;
    r *= k * (1 - .1 * cool * (1 - wrap) + .08 * m.metal);
    g *= k * (1 - .05 * (1 - wrap));
    b *= k * (1 + .1 * cool * (1 - wrap));
    final h = unit3(add3(_l, v)), sp = pow(max(0.0, dot3(n, h)), m.shine) * m.gloss;
    final f = pow(1 - nv, 3) * m.rim * (.45 + .55 * max(0, n.$3 + .3));
    r += sp + f * .62;
    g += sp + f * .8;
    b += sp * .94 + f;
    if (flash > 0) {
      r += (1 - r) * flash;
      g += (1 - g) * flash;
      b += (1 - b) * flash;
    }
    final a = m.edge > 0 ? (m.alpha + (1 - m.alpha) * pow(1 - nv, 2.2) * m.edge + sp).clamp(0.0, 1.0) : m.alpha * c.a;
    int q(double x) => (x.clamp(0.0, 1.0) * 255).round();
    return q(a) << 24 | q(r) << 16 | q(g) << 8 | q(b);
  }

  /// Koyu dış çizgi: cismin biraz büyütülmüş arka yüzü (0 kapalı).
  double ink = 0, inkBack = .22;
  Color inkColor = const Color(0xFF1A1020);

  int _inkVert(V3 p, V3 n) {
    final i = vert(add3(p, mul3(n, ink)), n, inkColor, const Mat(rim: 0, gloss: 0), closed: true);
    int q(double x) => (x * 255).round();
    final c = tint == null ? inkColor : Color.lerp(inkColor, tint, tintK * .5)!;
    _col[i] = 0xFF000000 | q(c.r) << 16 | q(c.g) << 8 | q(c.b);
    return i;
  }

  void tri(int a, int b, int c, {bool two = false, double bias = 0}) {
    if (!two && _back[a] + _back[b] + _back[c] == 3) return;
    if (_t + 1 >= _tri.length) {
      _tri = Int64List(_tri.length * 2)..setAll(0, _tri);
      _key = Int64List(_key.length * 2)..setAll(0, _key);
    }
    _tri[_t] = a | b << 20 | c << 40;
    final d = (_dep[a] + _dep[b] + _dep[c]) / 3 - bias;
    // Uzak önce: derinlik ters çevrilip sıra numarasıyla tek sayıya konur.
    _key[_t] = ((1000 - d) * 4096).toInt() << 20 | _t;
    _t++;
  }

  /// [u]×[v] ızgara; [wrap] ise yanları birleşir. Köşeleri [at] verir.
  void grid(int u, int v, (V3, V3, Color) Function(int i, int j) at, Mat m, {bool wrap = true, bool two = false, double bias = 0}) {
    final o = _n, w = wrap ? u : u + 1;
    for (var j = 0; j <= v; j++) {
      for (var i = 0; i < w; i++) {
        final (p, n, c) = at(i, j);
        vert(p, n, c, m, closed: !two && m.edge == 0);
        if (ink > 0) (_hull..add(p)).add(n);
      }
    }
    for (var j = 0; j < v; j++) {
      for (var i = 0; i < u; i++) {
        final e = wrap ? (i + 1) % u : i + 1, a = o + j * w + i, b = o + j * w + e, c = a + w, d = b + w;
        tri(a, b, d, two: two, bias: bias);
        tri(a, d, c, two: two, bias: bias);
      }
    }
    if (ink <= 0) return;
    final h = _n;
    for (var i = 0; i < _hull.length; i += 2) {
      _inkVert(_hull[i], _hull[i + 1]);
    }
    _hull.clear();
    void back(int a, int b, int c) {
      if (_back[a] + _back[b] + _back[c] >= 2) tri(a, b, c, two: true, bias: bias - inkBack);
    }

    for (var j = 0; j < v; j++) {
      for (var i = 0; i < u; i++) {
        final e = wrap ? (i + 1) % u : i + 1, a = h + j * w + i, b = h + j * w + e, c = a + w, d = b + w;
        back(a, b, d);
        back(a, d, c);
      }
    }
  }

  final _hull = <V3>[];

  /// Noktalardan yüzey: normalleri komşulardan hesaplanır.
  void surface(int u, int v, V3 Function(double s, double t) at, Color Function(double s, double t, V3 p) col, Mat m, {V3? inside, bool two = true, bool flat = false}) {
    final p = [
      for (var j = 0; j <= v; j++)
        for (var i = 0; i <= u; i++) at(i / u, j / v),
    ];
    V3 q(int i, int j) => p[j.clamp(0, v) * (u + 1) + i.clamp(0, u)];
    if (flat) {
      for (var j = 0; j < v; j++) {
        for (var i = 0; i < u; i++) {
          facet([q(i, j), q(i + 1, j), q(i + 1, j + 1), q(i, j + 1)], col((i + .5) / u, (j + .5) / v, q(i, j)), m, inside: inside, two: two);
        }
      }
      return;
    }
    grid(u, v, (i, j) {
      final a = q(i, j);
      var n = unit3(cross3(sub3(q(i + 1, j), q(i - 1, j)), sub3(q(i, j + 1), q(i, j - 1))));
      final to = inside == null ? sub3(_eye, a) : sub3(a, inside);
      if (dot3(n, to) < 0) n = mul3(n, -1);
      return (a, n, col(i / u, j / v, a));
    }, m, wrap: false, two: two);
  }

  /// Düz yüzlü parça (kaya, kristal, buz).
  void facet(List<V3> f, Color c, Mat m, {V3? inside, bool two = false, double bias = 0}) {
    var n = unit3(cross3(sub3(f[1], f[0]), sub3(f[2], f[0])));
    final to = inside == null ? sub3(_eye, f[0]) : sub3(f[0], inside);
    if (dot3(n, to) < 0) n = mul3(n, -1);
    final i = [for (final p in f) vert(p, n, c, m)];
    for (var k = 1; k < f.length - 1; k++) {
      tri(i[0], i[k], i[k + 1], two: two, bias: bias);
    }
  }

  /// Kristal/kaya sivrisi: [a] dipten [b] uca, [r] kalınlık.
  void shard(V3 a, V3 b, double r, Color c, Mat m, {int n = 5, double waist = .62, double seed = 0, double bias = 0}) {
    final d = unit3(sub3(b, a)), x = unit3(cross3(d, d.$3.abs() > .9 ? (1, 0, 0) : (0, 0, 1))), y = cross3(d, x), w = mix3(a, b, waist), mid = mix3(a, b, .4);
    V3 at(V3 o, double k, int i) {
      final an = i * 2 * pi / n + seed, e = k * r * (.8 + .4 * noise3(seed + i % n, 3));
      return add3(o, add3(mul3(x, cos(an) * e), mul3(y, sin(an) * e)));
    }

    for (var i = 0; i < n; i++) {
      final k = Color.lerp(c, i.isEven ? Colors.white : Colors.black, .12)!;
      facet([at(a, 1, i), at(a, 1, i + 1), at(w, .82, (i + 1) % n), at(w, .82, i)], k, m, inside: mid, bias: bias);
      facet([at(w, .82, i), at(w, .82, (i + 1) % n), b], k, m, inside: mid, bias: bias);
    }
  }

  void flush(Canvas canvas) {
    if (_t > 0) {
      final k = Int64List.sublistView(_key, 0, _t)..sort();
      final idx = Uint16List(_t * 3);
      for (var i = 0; i < _t; i++) {
        final t = _tri[k[i] & 0xFFFFF];
        idx[i * 3] = t & 0xFFFFF;
        idx[i * 3 + 1] = t >> 20 & 0xFFFFF;
        idx[i * 3 + 2] = t >> 40 & 0xFFFFF;
      }
      final v = ui.Vertices.raw(VertexMode.triangles, Float32List.sublistView(_xy, 0, _n * 2), colors: Int32List.sublistView(_col, 0, _n), indices: idx);
      canvas.drawVertices(v, BlendMode.dst, Paint());
      v.dispose();
    }
    _n = _t = 0;
  }
}

/// Yumuşak duman, ateş, köpük ve ışık taneleri: hepsi tek görüntüden basılır.
class Puffs {
  static ui.Image? _soft, _cloud;
  static ui.Image _make(bool cloud) {
    final rec = ui.PictureRecorder(), c = Canvas(rec);
    void blob(Offset o, double r, double a) => c.drawCircle(o, r, Paint()..shader = ui.Gradient.radial(o, r, [Colors.white.withValues(alpha: a), Colors.white.withValues(alpha: a * .55), const Color(0x00FFFFFF)], const [0, .45, 1]));
    if (cloud) {
      final rnd = Random(5);
      for (var i = 0; i < 46; i++) {
        final d = sqrt(rnd.nextDouble()) * 34;
        blob(const Offset(64, 64) + Offset.fromDirection(rnd.nextDouble() * 7, d), 12 + rnd.nextDouble() * 14, .34);
      }
    } else {
      blob(const Offset(64, 64), 62, 1);
    }
    final pic = rec.endRecording(), img = pic.toImageSync(128, 128);
    pic.dispose();
    return img;
  }

  final _t = <RSTransform>[];
  final _r = <Rect>[];
  final _c = <Color>[];

  void add(Offset at, double r, Color c, {double turn = 0}) {
    if (r <= 0 || c.a <= 0) return;
    _t.add(RSTransform.fromComponents(rotation: turn, scale: r / 64, anchorX: 64, anchorY: 64, translateX: at.dx, translateY: at.dy));
    _r.add(const Rect.fromLTWH(0, 0, 128, 128));
    _c.add(c);
  }

  /// [light] toplayarak basar (ateş, ışın); [cloud] pütürlü tane (duman, bulut).
  void flush(Canvas canvas, {bool light = false, bool cloud = false}) {
    if (_t.isEmpty) return;
    final img = cloud ? _cloud ??= _make(true) : _soft ??= _make(false);
    canvas.drawAtlas(img, _t, _r, _c, BlendMode.modulate, null, Paint()..blendMode = light ? BlendMode.plus : BlendMode.srcOver..filterQuality = FilterQuality.low);
    _t.clear();
    _r.clear();
    _c.clear();
  }
}
