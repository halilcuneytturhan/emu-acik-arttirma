import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;

import '../core/wallet.dart';
import '../core/outfit.dart';
import '../l10n/lang.dart';
import 'character_avatar.dart';
import 'kukla.dart';
import 'salon.dart';
import 'slow_loop.dart';

/// Vitrinde dönen ürün. [paint] ürünü 400×400'lük kutuya çizer (kutunun biraz
/// dışına, örneğin şapkayla yukarı taşabilir).
class TurnSubject {
  const TurnSubject({required this.id, required this.paint, this.depth = 1, this.line = const Color(0xFF1A1020), this.feet = false, this.kukla});

  /// Blender'da modellenmiş hâli; yoksa ürün düz çizimden şişirilir.
  final Future<Kukla?> Function()? kukla;

  /// Aynı kimlikte model yeniden kurulmaz.
  final Object id;
  final void Function(Canvas canvas, CharLayer layer) paint;

  /// Kalınlık çarpanı (1: küre gibi dolgun).
  final double depth;
  final Color line;

  /// Ayaklar öne doğru uzasın mı (karakterlerde).
  final bool feet;

  factory TurnSubject.character(EmuCharacter c, Outfit outfit) => TurnSubject(
    id: (c.id, outfit),
    depth: 0.92,
    feet: true,
    kukla: () => Kukla.karakter(c, outfit),
    line: Color.lerp(Color(c.body), const Color(0xFF1A1020), 0.62)!,
    paint: (canvas, layer) => paintCharacterLayer(canvas, const Size.square(_box), c, outfit, layer),
  );
}

Future<Kukla?> kuklaJeton() => Kukla.esya('jeton');
Future<Kukla?> kuklaKupa() => Kukla.esya('kupa');
Future<Kukla?> kuklaHediye() => Kukla.esya('hediye');

/// Vitrinde dönen altın jeton.
void paintTurnCoin(Canvas canvas, CharLayer _) {
  const c = Offset(200, 215);
  Paint gold(double r, List<Color> cs) => Paint()
    ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: cs).createShader(Rect.fromCircle(center: c, radius: r));
  canvas.drawCircle(c, 140, gold(140, const [Color(0xFFFFF0B3), Color(0xFFE6B53A), Color(0xFFB5781A)]));
  canvas.drawCircle(c, 108, gold(108, const [Color(0xFFB5781A), Color(0xFFE6B53A), Color(0xFFFFF0B3)]));
  canvas.drawCircle(c, 100, gold(100, const [Color(0xFFFFE38A), Color(0xFFE2A92C)]));
  final star = Path();
  for (var i = 0; i < 10; i++) {
    final a = -pi / 2 + i * pi / 5, r = i.isEven ? 68.0 : 30.0;
    final p = c + Offset(cos(a), sin(a)) * r;
    i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
  }
  canvas.drawPath(star..close(), Paint()..color = const Color(0xFF9A6412));
  canvas.drawPath(star.shift(const Offset(-4, -5)), Paint()..color = const Color(0xFFFFF4C8));
}

LinearGradient _metal(List<Color> cs) => LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: cs);

/// Vitrinde dönen kupa.
void paintTurnTrophy(Canvas canvas, CharLayer _) {
  Paint gold(Rect r) => Paint()..shader = _metal(const [Color(0xFFFFF0B3), Color(0xFFE6B53A), Color(0xFFA86C14)]).createShader(r);
  final grip = Paint()..color = const Color(0xFFD29A2A)..style = PaintingStyle.stroke..strokeWidth = 24;
  canvas.drawOval(const Rect.fromLTWH(72, 92, 96, 110), grip);
  canvas.drawOval(const Rect.fromLTWH(232, 92, 96, 110), grip);
  final cup = Path()..moveTo(108, 68)..lineTo(292, 68)..cubicTo(290, 200, 250, 240, 200, 246)..cubicTo(150, 240, 110, 200, 108, 68);
  canvas.drawPath(cup, gold(const Rect.fromLTWH(108, 68, 184, 180)));
  canvas.drawRect(const Rect.fromLTWH(180, 236, 40, 56), gold(const Rect.fromLTWH(180, 236, 40, 56)));
  canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(142, 284, 116, 30), const Radius.circular(10)), gold(const Rect.fromLTWH(142, 284, 116, 30)));
  canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(122, 310, 156, 46), const Radius.circular(10)), Paint()..color = const Color(0xFF6B3A1E));
  final star = Path();
  for (var i = 0; i < 10; i++) {
    final a = -pi / 2 + i * pi / 5, r = i.isEven ? 44.0 : 19.0;
    final p = const Offset(200, 146) + Offset(cos(a), sin(a)) * r;
    i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
  }
  canvas.drawPath(star..close(), Paint()..color = const Color(0xFFFFF8DC));
}

/// Vitrinde dönen hediye kutusu.
void paintTurnGift(Canvas canvas, CharLayer _) {
  const box = Rect.fromLTWH(92, 172, 216, 184), lid = Rect.fromLTWH(76, 130, 248, 58);
  final bow = Paint()..color = const Color(0xFFFFD447);
  for (final k in [-1.0, 1.0]) {
    canvas.drawPath(Path()..moveTo(200, 128)..cubicTo(200 + k * 30, 40, 200 + k * 120, 50, 200 + k * 92, 104)..cubicTo(200 + k * 76, 130, 200 + k * 30, 128, 200, 128), bow);
  }
  canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(12)), Paint()..shader = _metal(const [Color(0xFFFF7FB8), Color(0xFFC72C78)]).createShader(box));
  canvas.drawRRect(RRect.fromRectAndRadius(lid, const Radius.circular(12)), Paint()..shader = _metal(const [Color(0xFFFFA3CC), Color(0xFFE0428E)]).createShader(lid));
  canvas.drawRect(const Rect.fromLTWH(180, 130, 40, 226), bow);
  canvas.drawCircle(const Offset(200, 122), 22, Paint()..color = const Color(0xFFF2B01E));
}

const _box = 400.0;
// Çizilen alan (kutu birimi): şapka ve kulaklar için üstte pay var.
const _x0 = -0.15, _y0 = -0.36, _span = 1.30, _ground = 0.9;

/// Düz çizimden şişirilmiş 3B model: kenardan içeri doğru dolgunlaşan ön ve
/// arka yüz. Kenar çizgisi dokudan alınmaz, dönen modelin çevresine çizilir.
class _Puff {
  _Puff._(this.atlas, this.blink, this.count, this.x, this.y, this.z, this.nx, this.ny, this.nz, this.uv, this.tris);
  final ui.Image atlas;
  final ui.Image? blink;
  final int count;
  final Float32List x, y, z, nx, ny, nz, uv;
  final Uint16List tris;

  static const _tex = 640, _n = 100;

  void dispose() {
    atlas.dispose();
    blink?.dispose();
  }

  static Future<ui.Image> _atlas(TurnSubject s, CharLayer front) {
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    void side(double dx, List<CharLayer> layers) {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(dx, 0, _tex.toDouble(), _tex.toDouble()));
      canvas.translate(dx, 0);
      canvas.scale(_tex / (_span * _box));
      canvas.translate(-_x0 * _box, -_y0 * _box);
      for (final l in layers) {
        s.paint(canvas, l);
      }
      canvas.restore();
    }

    side(0, [front]);
    // Arkada ön çizim altta kalır: gövdeden taşan parçalarda delik olmaz.
    side(_tex.toDouble(), [CharLayer.front, CharLayer.back]);
    canvas.drawRect(Rect.fromLTWH(_tex * 2, 0, 16, _tex.toDouble()), Paint()..color = s.line);
    final pic = rec.endRecording();
    return pic.toImage(_tex * 2 + 16, _tex).whenComplete(pic.dispose);
  }

  static Future<Uint8List> _bytes(TurnSubject s, CharLayer front) async {
    final img = await _atlas(s, front);
    final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    img.dispose();
    return data!.buffer.asUint8List();
  }

  static Future<ui.Image> _image(Uint8List px) {
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(px, _tex * 2 + 16, _tex, ui.PixelFormat.rgba8888, done.complete);
    return done.future;
  }

  static Future<_Puff?> build(TurnSubject s) async {
    final src = [await _bytes(s, CharLayer.front), if (s.feet) await _bytes(s, CharLayer.blink)];
    // Ağır hesap ayrı iş parçacığında: ekran takılmaz.
    final g = await compute(_solve, (src, s.depth, s.feet));
    if (g == null) return null;
    final (px, f, tris) = g;
    return _Puff._(await _image(px[0]), px.length > 1 ? await _image(px[1]) : null, f[0].length, f[0], f[1], f[2], f[3], f[4], f[5], f[6], tris);
  }

  /// Kenardaki koyu çizgiyi dokudan siler (yan yüze yayılıp iz bırakmasın):
  /// kenara yakın her nokta, biraz içerideki en yakın noktanın rengini alır.
  static void _peel(List<Uint8List> images) {
    const w = _tex, row = _tex * 2 + 16, big = 9999;
    const inset = 0.043 / _span * _tex;
    final a = images[0];
    // En yakın hedefe uzaklık vektörü (iki geçişli yayılım).
    (Int16List, Int16List) near(bool Function(int x, int y) target) {
      final dx = Int16List(w * w), dy = Int16List(w * w);
      for (var y = 0; y < w; y++) {
        for (var x = 0; x < w; x++) {
          if (!target(x, y)) dx[y * w + x] = dy[y * w + x] = big;
        }
      }
      void look(int x, int y, int ox, int oy) {
        final nx = x + ox, ny = y + oy;
        if (nx < 0 || ny < 0 || nx >= w || ny >= w) return;
        final i = y * w + x, k = ny * w + nx;
        if (dx[k] == big) return;
        final ex = dx[k] + ox, ey = dy[k] + oy;
        if (dx[i] == big || ex * ex + ey * ey < dx[i] * dx[i] + dy[i] * dy[i]) {
          dx[i] = ex;
          dy[i] = ey;
        }
      }

      for (var y = 0; y < w; y++) {
        for (var x = 0; x < w; x++) {
          look(x, y, -1, 0);
          look(x, y, 0, -1);
          look(x, y, -1, -1);
          look(x, y, 1, -1);
        }
        for (var x = w - 1; x >= 0; x--) {
          look(x, y, 1, 0);
        }
      }
      for (var y = w - 1; y >= 0; y--) {
        for (var x = w - 1; x >= 0; x--) {
          look(x, y, 1, 0);
          look(x, y, 0, 1);
          look(x, y, 1, 1);
          look(x, y, -1, 1);
        }
        for (var x = 0; x < w; x++) {
          look(x, y, -1, 0);
        }
      }
      return (dx, dy);
    }

    final (ox, oy) = near((x, y) => a[(y * row + x) * 4 + 3] <= 140);
    final (ix, iy) = near((x, y) {
      final i = y * w + x;
      return ox[i] * ox[i] + oy[i] * oy[i] >= inset * inset;
    });
    const far = inset * 2.2;
    for (final img in images) {
      final from = Uint8List.fromList(img);
      for (var y = 0; y < w; y++) {
        for (var x = 0; x < w; x++) {
          final i = y * w + x;
          final ex = ix[i], ey = iy[i];
          // İnce parçaların (anten, kayış) içi yoktur: oldukları gibi kalır.
          if ((ex == 0 && ey == 0) || ex * ex + ey * ey > far * far) continue;
          for (final side in const [0, _tex]) {
            final d = (y * row + x + side) * 4, k = ((y + ey) * row + x + ex + side) * 4;
            for (var c = 0; c < 4; c++) {
              img[d + c] = from[k + c];
            }
          }
        }
      }
    }
  }

  static (List<Uint8List>, List<Float32List>, Uint16List)? _solve((List<Uint8List>, double, bool) job) {
    final images = [for (final b in job.$1) Uint8List.fromList(b)];
    final thick = job.$2;
    final bytes = job.$1[0];
    _peel(images);
    const n = _n + 1, cell = _span / _n, rowLen = _tex * 2 + 16;
    bool solid(double gx, double gy) {
      final px = (gx / _n * _tex).round(), py = (gy / _n * _tex).round();
      if (px < 0 || py < 0 || px >= _tex || py >= _tex) return false;
      return bytes[(py * rowLen + px) * 4 + 3] > 140;
    }

    final inside = List<bool>.generate(n * n, (i) {
      final gx = i % n, gy = i ~/ n;
      return gx > 0 && gy > 0 && gx < _n && gy < _n && solid(gx.toDouble(), gy.toDouble());
    });
    // (gx,gy) içerideki noktadan (dx,dy) yönünde kenara uzaklık, 0..1.
    double edge(int gx, int gy, int dx, int dy) {
      var lo = 0.0, hi = 1.0;
      for (var b = 0; b < 6; b++) {
        final m = (lo + hi) / 2;
        solid(gx + dx * m, gy + dy * m) ? lo = m : hi = m;
      }
      return lo;
    }

    // Poisson: disk küre olur, ince parçalar boru gibi yuvarlanır. Kenarın hücre
    // içindeki gerçek yeri hesaba katılır; yoksa yan yüz basamak basamak görünür.
    final h = Float64List(n * n), diag = Float64List(n * n);
    for (var i = 0; i < n * n; i++) {
      if (!inside[i]) continue;
      diag[i] = 4;
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        if (inside[i + dx + dy * n]) continue;
        final f = max(0.15, edge(i % n, i ~/ n, dx, dy));
        diag[i] += (1 - f) / f;
      }
    }
    for (var it = 0; it < 260; it++) {
      for (var i = n; i < n * n - n; i++) {
        if (!inside[i]) continue;
        final v = (h[i - 1] + h[i + 1] + h[i - n] + h[i + n] + 4 * cell * cell) / diag[i];
        h[i] += (v - h[i]) * 1.88;
      }
    }
    if (job.$3) {
      // Karakterde gövde yumurta gibi dolgun, kollar ince kalır (birleşik şişirince
      // kollar pelerin gibi kalınlaşıyordu). Ölçüler karakter çizimindekiyle aynı.
      const r = 0.27, cy = _ground - r * 1.68;
      for (var i = 0; i < n * n; i++) {
        if (!inside[i]) continue;
        final px = _x0 + (i % n) * cell - 0.5, py = (_y0 + (i ~/ n) * cell - cy) / r;
        final k = ((py + 0.55) / 0.6).clamp(0.0, 1.0), mix = k * k * (3 - 2 * k);
        final q = (py - 0.45) / (py < 0.45 ? 1.45 : 0.95);
        final wide = 1.08 * r;
        final egg = max(0.0, wide * wide * (1 - q * q) - px * px);
        h[i] = h[i] * (1 - mix) + (h[i] / (1 + h[i] / 0.009) + egg) * mix;
      }
    }

    final index = List<int>.filled(n * n, -1);
    final x = <double>[], y = <double>[], z = <double>[], nx = <double>[], ny = <double>[], nz = <double>[], uv = <double>[];
    for (var i = 0; i < n * n; i++) {
      final gx = i % n, gy = i ~/ n;
      var px = gx.toDouble(), py = gy.toDouble();
      if (!inside[i]) {
        // Kenar noktası: komşu iç noktalarla arasındaki gerçek kenara oturur.
        var sx = 0.0, sy = 0.0, k = 0;
        for (var dy = -1; dy <= 1; dy++) {
          for (var dx = -1; dx <= 1; dx++) {
            final ax = gx + dx, ay = gy + dy;
            if (ax < 0 || ay < 0 || ax >= n || ay >= n || !inside[ay * n + ax]) continue;
            final lo = edge(ax, ay, -dx, -dy);
            sx += ax - dx * lo;
            sy += ay - dy * lo;
            k++;
          }
        }
        if (k == 0) continue;
        px = sx / k;
        py = sy / k;
      }
      double at(int ax, int ay) => ax < 0 || ay < 0 || ax >= n || ay >= n ? 0 : max(0, h[ay * n + ax]);
      final ux = (at(gx + 1, gy) - at(gx - 1, gy)) / (2 * cell), uy = (at(gx, gy + 1) - at(gx, gy - 1)) / (2 * cell);
      final u = inside[i] ? max(0.0, h[i]) : 0.0;
      final zz = sqrt(u) * thick;
      final g = sqrt(ux * ux + uy * uy);
      final kz = 2 * zz / (thick * thick);
      final len = max(1e-6, sqrt(g * g + kz * kz));
      index[i] = x.length;
      final wx = _x0 + px * cell, wy = _y0 + py * cell;
      x.add(wx - 0.5);
      y.add(wy - _ground);
      z.add(zz);
      nx.add(-ux / len);
      ny.add(-uy / len);
      nz.add(kz / len);
      uv
        ..add(px / _n * _tex)
        ..add(py / _n * _tex);
    }
    // Kenar noktaları komşularıyla yumuşatılır: dış çizgi tırtıklı durmaz.
    for (var pass = 0; pass < 3; pass++) {
      final moved = <(int, double, double, double, double)>[];
      for (var i = 0; i < n * n; i++) {
        final o = index[i];
        if (o < 0 || inside[i]) continue;
        var sx = 0.0, sy = 0.0, ax = 0.0, ay = 0.0, k = 0;
        for (var dy = -1; dy <= 1; dy++) {
          for (var dx = -1; dx <= 1; dx++) {
            final q = i + dy * n + dx;
            if ((dx == 0 && dy == 0) || q < 0 || q >= n * n || inside[q] || index[q] < 0) continue;
            sx += x[index[q]];
            sy += y[index[q]];
            ax += nx[index[q]];
            ay += ny[index[q]];
            k++;
          }
        }
        if (k < 2) continue;
        final mx = nx[o] + ax / k, my = ny[o] + ay / k, l = max(1e-6, sqrt(mx * mx + my * my));
        moved.add((o, (x[o] + sx / k) / 2, (y[o] + sy / k) / 2, mx / l, my / l));
      }
      for (final (o, px, py, mx, my) in moved) {
        x[o] = px;
        y[o] = py;
        nx[o] = mx;
        ny[o] = my;
      }
    }
    final tris = <int>[];
    for (var gy = 0; gy < _n; gy++) {
      for (var gx = 0; gx < _n; gx++) {
        final i = gy * n + gx;
        if (!(inside[i] || inside[i + 1] || inside[i + n] || inside[i + n + 1])) continue;
        final a = index[i], b = index[i + 1], c = index[i + n], d = index[i + n + 1];
        tris.addAll([a, b, d, a, d, c]);
      }
    }
    if (tris.isEmpty) return null;
    Float32List f(List<double> l) => Float32List.fromList(l);
return (images, [f(x), f(y), f(z), f(nx), f(ny), f(nz), f(uv)], Uint16List.fromList(tris));
  }

  static const _buckets = 1024;

  /// Modeli [angle] kadar dönmüş çizer; [origin] ayakların bastığı nokta.
  void draw(Canvas canvas, Offset origin, double scale, double angle, Color accent, {required bool feet, double breath = 0, bool blinking = false}) {
    final cs = cos(angle), sn = sin(angle);
    const pitch = 0.13;
    final cp = cos(pitch), sp = sin(pitch);
    final v = count;
    final pos = Float32List(v * 8), tex = Float32List(v * 8), depth = Float32List(v * 4);
    final col = Int32List(v * 4);
    final face = Float32List(v * 4);
    final sy = 1 + breath * 0.018, sx = 1 - breath * 0.012;
    final ar = accent.r, ag = accent.g, ab = accent.b;
    for (var part = 0; part < 4; part++) {
      final hull = part >= 2, sign = part.isEven ? 1.0 : -1.0;
      for (var i = 0; i < v; i++) {
        final o = part * v + i;
        final e = hull ? 0.017 : 0.0;
        final px = (x[i] + nx[i] * e) * sx, py = (y[i] + ny[i] * e) * sy;
        var pz = sign * (z[i] + nz[i] * e) * sx;
        if (feet) pz += 0.075 * ((py + 0.13) / 0.08).clamp(0.0, 1.0);
        final rx = px * cs + pz * sn, rz = -px * sn + pz * cs;
        final ry = py * cp + rz * sp, d = rz * cp - py * sp;
        final k = scale / (1 - d * 0.22);
        pos[o * 2] = origin.dx + rx * k;
        pos[o * 2 + 1] = origin.dy + ry * k;
        depth[o] = d;
        final nzs = nz[i] * sign;
        final lz = -nx[i] * sn + nzs * cs, ly = ny[i];
        face[o] = lz * cp - ly * sp;
        if (hull) {
          tex[o * 2] = _tex * 2 + 8;
          tex[o * 2 + 1] = 100;
          col[o] = 0xFFFFFFFF;
        } else {
          tex[o * 2] = uv[i * 2] + (sign < 0 ? _tex : 0);
          tex[o * 2 + 1] = uv[i * 2 + 1];
          // Işık: önden-yukarıdan beyaz, yanlardan kartın renginde.
          final lx = nx[i] * cs + nzs * sn;
          final key = max(0.0, -lx * 0.38 - ly * 0.5 + lz * 0.78);
          final side = max(0.0, lx * 0.8 + ly * 0.35 - lz * 0.1);
          final base = 0.64 + 0.5 * key;
          int ch(double a) => ((base + side * 0.45 * a).clamp(0.0, 1.0) * 255).round();
          col[o] = 0xFF000000 | ch(ar) << 16 | ch(ag) << 8 | ch(ab);
        }
      }
    }
    // Görünen üçgenler, uzaktan yakına (kova sıralaması).
    final m = tris.length ~/ 3;
    final keep = Uint16List(m * 6 * 3);
    final keys = Uint16List(m * 6);
    final start = Int32List(_buckets + 1);
    var cnt = 0;
    for (var part = 0; part < 4; part++) {
      final hull = part >= 2, off = part * v;
      for (var t = 0; t < m; t++) {
        final a = tris[t * 3] + off;
        final b = tris[t * 3 + (part.isEven ? 1 : 2)] + off, c = tris[t * 3 + (part.isEven ? 2 : 1)] + off;
        final f = face[a] + face[b] + face[c];
        void add(int q) {
          keep[cnt * 3] = a;
          keep[cnt * 3 + 1] = b;
          keep[cnt * 3 + 2] = c;
          keys[cnt] = q;
          start[q + 1]++;
          cnt++;
        }

        // Kabuğun tamamı en altta: pürüzsüz dış çizgi. Arka yüzü ayrıca sırasında
        // çizilir: gövdenin önündeki kolun da çizgisi olur.
        if (hull) add(0);
        if (hull ? f > -0.5 : f < -0.7) continue;
        add((((depth[a] + depth[b] + depth[c]) / 3 + 0.9) / 1.8 * (_buckets - 1)).round().clamp(1, _buckets - 1));
      }
    }
    for (var q = 0; q < _buckets; q++) {
      start[q + 1] += start[q];
    }
    final idx = Uint16List(cnt * 3);
    for (var t = 0; t < cnt; t++) {
      final o = start[keys[t]]++;
      idx[o * 3] = keep[t * 3];
      idx[o * 3 + 1] = keep[t * 3 + 1];
      idx[o * 3 + 2] = keep[t * 3 + 2];
    }
    final verts = ui.Vertices.raw(VertexMode.triangles, pos, textureCoordinates: tex, colors: col, indices: idx);
    canvas.drawVertices(
      verts,
      BlendMode.modulate,
      Paint()
        ..shader = ui.ImageShader(blinking && blink != null ? blink! : atlas, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage, filterQuality: FilterQuality.medium),
    );
    verts.dispose();
  }
}

/// Blender'da çizilmiş ceviz ve pirinç kaide; tablasının ortası [base], yarıçapı
/// [rx]. Işık şeridi [accent] rengindedir. Görsel yoksa false döner.
bool kaideCiz(Canvas canvas, Offset base, double rx, Color accent, double turn) {
  final img = Salon.instance.kaide, isik = Salon.instance.kaideIsik;
  if (img == null || isik == null) return false;
  final k = rx / 420;
  final src = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
  final dst = Rect.fromLTWH(base.dx - 512 * k, base.dy - 150 * k, img.width * k, img.height * k);
  canvas.drawOval(Rect.fromCenter(center: base + Offset(0, 230 * k), width: 1120 * k, height: 200 * k), Paint()
    ..shader = RadialGradient(colors: [accent.withValues(alpha: .5), accent.withValues(alpha: 0)])
        .createShader(Rect.fromCenter(center: base + Offset(0, 230 * k), width: 1120 * k, height: 200 * k)));
  final p = Paint()..filterQuality = FilterQuality.medium;
  canvas.drawImageRect(img, src, dst, p);
  canvas.drawImageRect(isik, src, dst, Paint()
    ..filterQuality = FilterQuality.medium
    ..blendMode = BlendMode.plus
    ..colorFilter = ColorFilter.mode(Color.lerp(accent, Colors.white, .25)!, BlendMode.modulate));
  // Tabladaki spot lekesi ve ürünle dönen pirinç çiviler.
  canvas.save();
  canvas.translate(base.dx, base.dy);
  canvas.scale(1, .24);
  final disk = Rect.fromCircle(center: Offset.zero, radius: rx * .85);
  canvas.drawCircle(Offset.zero, rx * .85, Paint()..shader = RadialGradient(colors: [Colors.white.withValues(alpha: .4), accent.withValues(alpha: .3), accent.withValues(alpha: 0)]).createShader(disk));
  for (var i = 0; i < 24; i++) {
    final a = i * pi / 12 - turn, c = Offset(cos(a), sin(a)) * rx * .78;
    canvas.drawCircle(c, rx * (i % 6 == 0 ? .026 : .014), Paint()..color = i % 6 == 0 ? const Color(0xFFFFE9B0) : const Color(0xFFD9A648));
  }
  canvas.restore();
  return true;
}

/// Işıklı sahne: tepeden spotlar, metal kaide ve üstünde dönen ürün. Parmakla
/// çevrilir, bırakınca hızını alıp yavaşlar, sonra yavaşça öne döner.
/// Küçük kutulardaki stand: dokunulana kadar durur, 3B model ilk dokunuşta
/// kurulur (bir sayfada çok sayıda stand olunca telefon yorulmasın).
class SmallTurntables extends InheritedWidget {
  const SmallTurntables({super.key, required super.child});
  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SmallTurntables>() != null;

  @override
  bool updateShouldNotify(SmallTurntables o) => false;
}

class Turntable extends StatefulWidget {
  const Turntable({super.key, required this.subject, required this.accent, this.hint = true});
  final TurnSubject subject;
  final Color accent;
  final bool hint;

  @override
  State<Turntable> createState() => _TurntableState();
}

class _TurntableState extends State<Turntable> with TickerProviderStateMixin {
  late final _loop = SlowLoop(vsync: this, duration: const Duration(seconds: 12));
  late final Ticker _ticker = createTicker(_tick);
  final _angle = ValueNotifier(0.0);
  _Puff? _model;
  Kukla? _kukla;
  int _job = 0;
  Duration _last = Duration.zero;
  double _vel = 0, _still = 0;
  bool _drag = false, _touched = false, _calm = false, _small = false, _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _small = SmallTurntables.of(context);
    _calm = _small || MediaQuery.disableAnimationsOf(context);
    if (!_small || (widget.subject.kukla != null && Kukla.hazir)) _ask();
  }

  @override
  void didUpdateWidget(Turntable o) {
    super.didUpdateWidget(o);
    if (o.subject.id != widget.subject.id && _asked) _build();
  }

  void _ask() {
    if (_asked) return;
    _asked = true;
    _build();
  }

  @override
  void initState() {
    super.initState();
    if (!Kukla.hazir) Salon.instance.addListener(_geldi);
  }

  /// Modeller açılıştan sonra hazır oldu.
  void _geldi() {
    if (!Kukla.hazir || widget.subject.kukla == null || !mounted) return;
    Salon.instance.removeListener(_geldi);
    _asked = true;
    _build();
  }

  @override
  void dispose() {
    Salon.instance.removeListener(_geldi);
    _job++;
    _ticker.dispose();
    _loop.dispose();
    _angle.dispose();
    _model?.dispose();
    super.dispose();
  }

  /// Model hazır olana kadar (birkaç kare) düz çizim görünür.
  Future<void> _build() async {
    final job = ++_job;
    _Puff? m;
    Kukla? k;
    try {
      k = await widget.subject.kukla?.call();
      if (!mounted || job != _job) return;
      if (k == null) m = await _Puff.build(widget.subject);
    } catch (e) {
      debugPrint('turntable: $e'); // düz çizim görünmeye devam eder
    }
    if (!mounted || job != _job) return m?.dispose();
    final old = _model;
    final ilk = _kukla == null;
    setState(() {
      _model = m;
      _kukla = k;
    });
    old?.dispose();
    // Açılışta bir tam tur: ürün her yanından görünür.
    if ((m != null || (k != null && ilk)) && !_calm && !_touched) {
      _vel = 2 * pi * _friction;
      _run();
    }
  }

  static const _friction = 2.4;

  void _run() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _still = 0;
    _ticker.start();
  }

  void _tick(Duration now) {
    final dt = min(0.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_drag) return;
    var a = _angle.value + _vel * dt;
    _vel *= exp(-_friction * dt);
    if (_vel.abs() < 0.15) {
      _still += dt;
      // Parmak bırakılınca biraz bekler, sonra en yakın öne yavaşça döner.
      if (_still > (_touched ? 1.8 : 0)) {
        final front = (a / (2 * pi)).round() * 2 * pi;
        a += (front - a) * (1 - exp(-3 * dt));
        if ((front - a).abs() < 0.004) {
          a = 0;
          _vel = 0;
          _ticker.stop();
        }
      }
    }
    _angle.value = a;
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: L('Döndürmek için kaydır'),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragDown: (_) => _ask(),
      onHorizontalDragStart: (_) {
        _drag = true;
        setState(() => _touched = true);
        _vel = 0;
      },
      onHorizontalDragUpdate: (d) => _angle.value += d.delta.dx * 0.013,
      onHorizontalDragEnd: (d) {
        _drag = false;
        _vel = ((d.primaryVelocity ?? 0) * 0.013).clamp(-16.0, 16.0);
        _still = 0;
        _run();
      },
      onHorizontalDragCancel: () {
        if (!_drag) return;
        _drag = false;
        _run();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              painter: _TurntablePainter(widget.subject, _model, _kukla, widget.accent, _loop, _angle, _calm, Listenable.merge([_angle, if (!_calm) _loop])),
            ),
          ),
          if (widget.hint)
            Positioned(
              left: 0,
              top: 0,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _touched ? 0 : 1,
                  duration: const Duration(milliseconds: 300),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.threesixty_rounded, size: 18, color: Color(0xCCFFFFFF)),
                      if (!_small) ...[
                        const SizedBox(width: 5),
                        Text(L('Döndür'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xCCFFFFFF))),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _TurntablePainter extends CustomPainter {
  _TurntablePainter(this.subject, this.model, this.kukla, this.accent, this.loop, this.angle, this.calm, Listenable repaint) : super(repaint: Listenable.merge([repaint, Salon.instance]));
  final TurnSubject subject;
  final _Puff? model;
  final Kukla? kukla;
  final Color accent;
  final SlowLoop loop;
  final ValueNotifier<double> angle;
  final bool calm;

  @override
  void paint(Canvas canvas, Size s) {
    final t = calm ? 0.0 : loop.value;
    final wave = sin(t * 2 * pi);
    // Dururken hafifçe sağa sola bakar.
    final turn = angle.value + (calm ? 0 : wave * 0.38);
    final u = min(s.height, s.width * 0.95);
    final base = Offset(s.width / 2, s.height - u * (Salon.instance.kaide == null ? .205 : .262));
    final rx = u * (Salon.instance.kaide == null ? .43 : .375), ry = rx * 0.24;
    _lights(canvas, s, base, u, rx, ry, t);
    _stand(canvas, base, u, rx, ry, turn);

    // Temas gölgesi
    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.scale(1, 0.26);
    final sh = Rect.fromCircle(center: Offset.zero, radius: u * 0.27);
    canvas.drawCircle(Offset.zero, u * 0.27, Paint()..shader = const RadialGradient(colors: [Color(0xB3000000), Color(0x66000000), Color(0x00000000)], stops: [0, 0.55, 1]).createShader(sh));
    canvas.restore();

    final scale = u * (Salon.instance.kaide == null ? .70 : .67);
    final m = model;
    if (kukla case final k?) {
      final beat = (t * 4) % 1;
      k.ciz(canvas, base, scale, turn, nefes: subject.feet ? sin(t * 8 * pi) : 0, goz: beat > 0.62 && beat < 0.67 ? .1 : 1);
    } else if (m == null) {
      canvas.save();
      canvas.translate(base.dx - scale / 2, base.dy - scale * _ground);
      canvas.scale(scale / _box);
      subject.paint(canvas, CharLayer.front);
      canvas.restore();
    } else {
      final beat = (t * 4) % 1;
      m.draw(canvas, base, scale, turn, accent, feet: subject.feet, breath: subject.feet ? sin(t * 8 * pi) : 0, blinking: beat > 0.62 && beat < 0.67);
    }
    _dust(canvas, base, u, t);
  }

  void _lights(Canvas canvas, Size s, Offset base, double u, double rx, double ry, double t) {
    _perde(canvas, s);
    // Arkadaki geniş parıltı
    final c = base - Offset(0, u * 0.42);
    final r = u * 0.62;
    canvas.drawCircle(c, r, Paint()..shader = RadialGradient(colors: [accent.withValues(alpha: 0.42), accent.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r)));
    // Tepeden üç spot: ortadaki sabit, yandakiler yavaşça gezer.
    for (final k in [-1.0, 0.0, 1.0]) {
      final from = Offset(s.width / 2 + k * u * 0.5, -u * 0.32);
      final to = base + Offset(k == 0 ? 0 : sin(t * 2 * pi + k * 1.4) * rx * 0.35, 0);
      final wide = k == 0 ? rx * 0.86 : rx * 0.46;
      final col = k == 0 ? Colors.white : Color.lerp(accent, Colors.white, 0.45)!;
      // İç içe huzmeler: kenarı yumuşak durur (bulanıklaştırma pahalı).
      for (var n = 1; n <= 12; n++) {
        final q = n / 12;
        final beam = Path()
          ..moveTo(from.dx - u * 0.05 * q, from.dy)
          ..lineTo(from.dx + u * 0.05 * q, from.dy)
          ..lineTo(to.dx + wide * q, to.dy)
          ..quadraticBezierTo(to.dx, to.dy + ry * 1.2 * q, to.dx - wide * q, to.dy)
          ..close();
        canvas.drawPath(beam, Paint()
          ..blendMode = BlendMode.plus
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [col.withValues(alpha: 0), col.withValues(alpha: 0.034), col.withValues(alpha: 0.005)], stops: const [.06, .32, 1]).createShader(Rect.fromLTRB(0, 0, s.width, base.dy)));
      }
    }
  }

  /// Arkada, ürünün renginde kadife perde; kenarlara doğru kararır.
  void _perde(Canvas canvas, Size s) {
    final img = Salon.instance.perde;
    if (img == null) return;
    final k = max(s.width / img.width, s.height / img.height) * 1.15, w = s.width / k, h = s.height / k;
    final dst = Offset.zero & s;
    canvas.saveLayer(dst, Paint());
    canvas.drawImageRect(img, Rect.fromLTWH((img.width - w) / 2, 0, w, h), dst, Paint()
      ..filterQuality = FilterQuality.medium
      ..colorFilter = ColorFilter.mode(Color.lerp(accent, const Color(0xFF2A0A12), .55)!, BlendMode.modulate));
    canvas.drawRect(dst, Paint()
      ..blendMode = BlendMode.dstIn
      ..shader = const RadialGradient(radius: .75, colors: [Color(0xFF000000), Color(0xCC000000), Color(0x00000000)], stops: [0, .55, 1]).createShader(dst));
    canvas.drawRect(dst, Paint()
      ..blendMode = BlendMode.dstIn
      ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xFF000000), Color(0xFF000000), Color(0x00000000)], stops: [0, .25, .85, 1]).createShader(dst));
    canvas.restore();
  }

  void _stand(Canvas canvas, Offset base, double u, double rx, double ry, double turn) {
    if (kaideCiz(canvas, base, rx, accent, turn)) return;
    // Zemindeki ışık halkası
    canvas.save();
    canvas.translate(base.dx, base.dy + u * 0.085);
    canvas.scale(1, 0.24);
    final halo = Rect.fromCircle(center: Offset.zero, radius: rx * 1.5);
    canvas.drawCircle(Offset.zero, rx * 1.5, Paint()..shader = RadialGradient(colors: [accent.withValues(alpha: 0.75), accent.withValues(alpha: 0.25), accent.withValues(alpha: 0)], stops: const [0.6, 0.78, 1]).createShader(halo));
    canvas.restore();

    void tier(double y, double w, double h) {
      final top = Rect.fromCenter(center: Offset(base.dx, base.dy + y), width: w * 2, height: w * 0.48);
      final wall = Path()
        ..moveTo(top.left, top.center.dy)
        ..lineTo(top.left, top.center.dy + h)
        ..arcTo(top.shift(Offset(0, h)), pi, -pi, false)
        ..lineTo(top.right, top.center.dy)
        ..close();
      // Fırçalanmış koyu metal: yatay parlama bantları.
      canvas.drawPath(wall, Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF0B0A10), Color(0xFF4A4658), Color(0xFF1B1923), Color(0xFFB9B4CC), Color(0xFF2A2734), Color(0xFF5A5568), Color(0xFF0B0A10)],
          stops: [0, 0.14, 0.3, 0.42, 0.58, 0.84, 1],
        ).createShader(top));
      canvas.drawOval(top, Paint()
        ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF6A6580), Color(0xFF262330), Color(0xFF48435A)]).createShader(top));
      canvas.drawOval(top.deflate(0.6), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0x99FFFFFF));
    }

    tier(u * 0.045, rx * 1.12, u * 0.042);
    // İki kat arasında parlayan ışık şeridi
    final strip = Rect.fromCenter(center: Offset(base.dx, base.dy + u * 0.04), width: rx * 2.05, height: ry * 2.05);
    for (final (w, a) in [(u * 0.03, 0.25), (u * 0.014, 0.6), (u * 0.006, 1.0)]) {
      canvas.drawArc(strip, 0, pi, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..color = (a == 1 ? Color.lerp(accent, Colors.white, 0.6)! : accent).withValues(alpha: a));
    }
    tier(0, rx, u * 0.03);

    // Tabla: spotun düştüğü parlak leke ve ürünle birlikte dönen çizgiler.
    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.scale(1, 0.24);
    final disc = Rect.fromCircle(center: Offset.zero, radius: rx);
    canvas.drawCircle(Offset.zero, rx * 0.97, Paint()..shader = RadialGradient(colors: [Colors.white.withValues(alpha: 0.55), accent.withValues(alpha: 0.35), accent.withValues(alpha: 0)]).createShader(disc));
    final tick = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = u * 0.009;
    for (var k = 0; k < 36; k++) {
      final a = k * pi / 18 - turn;
      final d = Offset(cos(a), sin(a));
      final big = k % 9 == 0;
      canvas.drawLine(d * rx * (big ? 0.78 : 0.86), d * rx * 0.92, tick..color = big ? Colors.white : const Color(0x73FFFFFF));
    }
    canvas.restore();
  }

  /// Işıkta süzülen zerreler.
  void _dust(Canvas canvas, Offset base, double u, double t) {
    if (calm) return;
    final p = Paint()..blendMode = BlendMode.plus;
    for (var k = 0; k < 16; k++) {
      final f = (k * 0.618) % 1, up = (t * (1 + k % 2) + f) % 1;
      final x = base.dx + (((k * 0.37) % 1) * 2 - 1) * u * 0.55 + sin(t * 2 * pi + k) * u * 0.02;
      final a = sin(up * pi) * (0.35 + 0.35 * f);
      canvas.drawCircle(Offset(x, base.dy - up * u * 0.8), u * (0.003 + 0.005 * f), p..color = Color.lerp(accent, Colors.white, 0.6)!.withValues(alpha: a));
    }
  }

  @override
  bool shouldRepaint(_TurntablePainter o) => o.model != model || o.kukla != kukla || o.subject.id != subject.id || o.accent != accent || o.calm != calm;
}
