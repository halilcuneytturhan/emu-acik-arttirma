import 'dart:math';

import 'package:flutter/material.dart';

import 'football_match.dart' show matchAds;
import 'venue.dart' show CrowdStyle, paintAdFace;
import 'view3d.dart';

/// 3 boyutlu stadyum: basamaklı tribün, hareketli seyirci, ayakta duran dönen
/// EMU panoları; açık havada gece şehri ve projektörler, salonda spot ışıkları.

/// Tribünün iç kenarı, sıra derinliği, yüksekliği ve sayısı.
const _d0 = 3.4, _rowD = 1.25, _rowH = 0.95, _rows = 9, _baseZ = 1.1;
const _topZ = _baseZ + _rows * _rowH;

/// Kenarlar: dışa bakan birim yön.
const _sides = [Offset(0, -1), Offset(1, 0), Offset(0, 1), Offset(-1, 0)];

class _Fan {
  const _Fan(this.x, this.y, this.body, this.skin, this.phase, this.extra);
  final double x, y;
  final int body, skin, phase, extra;
}

/// Seyirciler [kenar][sıra]: bir kez üretilir.
final List<List<List<_Fan>>> _fans = () {
  final r = Random(11);
  return [
    for (final n in _sides)
      [
        for (var row = 0; row < _rows; row++)
          () {
            final out = <_Fan>[];
            final d = _d0 + (row + 0.55) * _rowD;
            final half = (n.dx == 0 ? 20.0 : 30.0) + d;
            for (var a = -half + 0.8; a < half - 0.6; a += 1.5) {
              if (r.nextDouble() < 0.12) continue;
              final along = a + (r.nextDouble() - 0.5) * 0.35;
              final c = Offset(20 + n.dx * (20 + d) - n.dy * along, 30 + n.dy * (30 + d) + n.dx * along);
              out.add(_Fan(c.dx, c.dy, r.nextInt(12), r.nextInt(4), r.nextInt(16), r.nextInt(10)));
            }
            return out;
          }(),
      ],
  ];
}();

const _skins = [0xFFE8C39E, 0xFFC68E5E, 0xFF8D5A3B, 0xFFF1D2B6];

List<int> _palette(CrowdStyle style, Color c0, Color c1) {
  final a = c0.toARGB32(), b = c1.toARGB32();
  return switch (style) {
    CrowdStyle.tennis => [0xFFFFFFFF, 0xFFF4EEDC, 0xFFBFE3F2, 0xFFF7C9D4, 0xFFD9EFC4, 0xFFFFF1A8],
    CrowdStyle.pool => [0xFFFFFFFF, 0xFF7FD4F0, 0xFFF7E37A, a, b, 0xFFF4A3C0],
    CrowdStyle.track => [0xFFFFFFFF, a, b, 0xFFF2C21B, 0xFF2B6FD6, 0xFF2FA84F],
    CrowdStyle.fight => [0xFF2A2A32, 0xFF3A3540, a, b, 0xFF4A4A55, 0xFF33333D],
    CrowdStyle.arena => [a, b, a, b, 0xFF3A3542, 0xFFE6B53A],
    CrowdStyle.motor => [a, b, 0xFF4A505C, 0xFFDADDE3, 0xFFD7262E, 0xFFF2C21B],
    CrowdStyle.dots => [a, b, a, b, 0xFFDADDE3, 0xFF4A505C],
  };
}

/// Stadyumu çizer (zemin hariç her şey; saha yüzeyi [surface] renginde).
/// Dönüşten sonra sahanın kendi zemini ve oyuncular çizilir.
void paintStadium3d(
  Canvas canvas,
  Size size,
  Cam3D cam, {
  required Color c0,
  required Color c1,
  required double time,
  required Color surface,
  double excite = 0,
  CrowdStyle crowd = CrowdStyle.dots,
  Color stand = const Color(0xFF232833),
  bool indoor = false,
  double grow = 1,
}) {
  // Büyük saha: stadyum kendi ölçüsünde kalır, kamera o ölçüye çevrilir
  // (görüntü, stadyumu [grow] kat büyütmekle aynıdır).
  if (grow != 1) cam = cam.scaled(1 / grow);
  _backdrop(canvas, size, cam, time, indoor);
  final m = Mesh3D(cam);
  // Beton zemin ve saha yüzeyi
  m.ground(field3d.inflate(_d0 + _rows * _rowD), Mesh3D.shade(stand, 0.55));
  m.ground(field3d.inflate(_d0), const Color(0xFF1B1E24));
  m.ground(field3d.inflate(1.4), surface);

  final eye = cam.ground;
  final pal = _palette(crowd, c0, c1);
  // Uzaktaki tribün önce
  final order = [0, 1, 2, 3]..sort((a, b) => cam.depth(_mid(b)).compareTo(cam.depth(_mid(a))));
  // Seyircinin 16 evreli hareketi: her karede bir kez hesaplanır.
  final hop = [
    for (var i = 0; i < 16; i++)
      excite > 0.05 ? max(0.0, sin(time * 9 + i * pi / 8)) * excite * 0.7 : max(0.0, sin(time * 2.2 + i * pi / 8)) * 0.07,
  ];
  for (final s in order) {
    final n = _sides[s];
    // Kamera bu tribünün içinde ya da arkasındaysa çizilmez.
    final ahead = (eye.dx - 20) * n.dx + (eye.dy - 30) * n.dy - ((n.dx == 0 ? 30.0 : 20.0) + _d0);
    if (ahead > -0.5) continue;
    _stand(m, cam, size, s, stand, pal, hop, time, excite, crowd, indoor);
  }
  m.flush(canvas);
  _boards(canvas, cam, time, eye);
}

Offset _mid(int s) => Offset(20 + _sides[s].dx * 30, 30 + _sides[s].dy * 40);

(double, double, double) _pt(Offset n, double d, double along, double z) =>
    (20 + n.dx * (20 + d) - n.dy * along, 30 + n.dy * (30 + d) + n.dx * along, z);

void _stand(Mesh3D m, Cam3D cam, Size size, int s, Color base, List<int> pal, List<double> hop, double time, double excite, CrowdStyle style, bool indoor) {
  final n = _sides[s];
  final h0 = n.dx == 0 ? 20.0 : 30.0;
  void strip(double d1, double z1, double d2, double z2, Color c) =>
      m.poly([_pt(n, d1, -h0 - d1, z1), _pt(n, d1, h0 + d1, z1), _pt(n, d2, h0 + d2, z2), _pt(n, d2, -h0 - d2, z2)], c);
  final light = n.dx == 0 ? 1.0 : 0.85;
  final dEnd = _d0 + _rows * _rowD;
  // Arka duvar ve üst ışık şeridi
  strip(dEnd, _topZ - _rowH, dEnd, _topZ + 2.2, Mesh3D.shade(base, 0.6 * light));
  strip(dEnd, _topZ + 1.7, dEnd, _topZ + 2.2, indoor ? const Color(0xFFE6B53A) : const Color(0xFFB9C4D6));
  for (var row = _rows - 1; row >= 0; row--) {
    final d = _d0 + row * _rowD, z = _baseZ + row * _rowH;
    final k = (1.25 - row * 0.05) * light;
    strip(d, z, d + _rowD, z, Mesh3D.shade(base, k)); // basamak
    for (final f in _fans[s][row]) {
      final p = Offset(f.x, f.y);
      final w = cam.depthXY(f.x, f.y, z);
      if (w < 4) continue;
      final u = cam.focal / w;
      final at = cam.at(p, z);
      if (at.dx < -u * 2 || at.dx > size.width + u * 2 || at.dy < -u || at.dy > size.height + u * 3) continue;
      var j = hop[f.phase];
      // Atletizmde tribünde dönen dalga
      if (style == CrowdStyle.track) {
        j = max(j, pow(max(0.0, cos(atan2(f.y - 30, f.x - 20) - time * 1.3)), 12) * 0.7);
      }
      final y = at.dy - j * u;
      final body = pal[f.body % pal.length], skin = _skins[f.skin];
      m.rect(at.dx - 0.44 * u, y - 1.0 * u, at.dx + 0.44 * u, y, body);
      if (j > 0.3) {
        // Coşkuda kollar havada
        m.rect(at.dx - 0.62 * u, y - 1.75 * u, at.dx - 0.44 * u, y - 0.7 * u, skin);
        m.rect(at.dx + 0.44 * u, y - 1.75 * u, at.dx + 0.62 * u, y - 0.7 * u, skin);
      }
      m.rect(at.dx - 0.29 * u, y - 1.6 * u, at.dx + 0.29 * u, y - 1.0 * u, skin);
      m.rect(at.dx - 0.31 * u, y - 1.68 * u, at.dx + 0.31 * u, y - 1.42 * u, f.extra < 3 ? body : const [0xFF2A1D16, 0xFF4A3322, 0xFF15121A, 0xFF7A5A34][f.skin]);
      if (f.extra == 9 && style != CrowdStyle.fight && style != CrowdStyle.tennis) {
        // Bayrak sallayanlar
        final sway = sin(time * 3 + f.phase) * 0.3;
        m.rect(at.dx + 0.55 * u, y - 2.6 * u, at.dx + 0.63 * u, y - 0.6 * u, 0xFFCCCCCC);
        m.tri(Offset(at.dx + 0.63 * u, y - 2.6 * u), Offset(at.dx + (1.7 + sway) * u, y - (2.25 + sway * 0.4) * u), Offset(at.dx + 0.63 * u, y - 1.8 * u), pal[f.phase % 2]);
      } else if (f.extra == 8 && (indoor || style == CrowdStyle.fight)) {
        // Telefon ışığı / flaş
        final on = sin(time * 1.7 + f.phase * 2.4) > 0.6;
        if (on) m.rect(at.dx - 0.12 * u, y - 2.0 * u, at.dx + 0.12 * u, y - 1.75 * u, 0xFFFFF7D8);
      }
    }
    strip(d, z - (row == 0 ? _baseZ : _rowH), d, z, Mesh3D.shade(base, k * (row == 0 ? 0.95 : 0.7))); // ön yüz
  }
}

/// Ayakta duran panolar: süresi dolan pano yatay eksende dönüp yeni reklamı
/// gösterir. Kameranın önünü kapatan yakın kenar boş bırakılır.
void _boards(Canvas canvas, Cam3D cam, double time, Offset eye) {
  const period = 4.0, h = 1.55, res = 20.0, gap = 2.1;
  var s = 0;
  for (var side = 0; side < 4; side++) {
    final n = _sides[side];
    final count = n.dx == 0 ? 3 : 5;
    final half = n.dx == 0 ? 20.0 : 30.0;
    final len = half * 2 / count;
    final facing = (eye.dx - 20) * n.dx + (eye.dy - 30) * n.dy < (n.dx == 0 ? 30.0 : 20.0) + gap - 0.3;
    for (var i = 0; i < count; i++, s++) {
      if (!facing) continue;
      final a = -half + i * len;
      final p0 = _pt(n, gap, a + 0.1, h), p1 = _pt(n, gap, a + len - 0.1, h);
      if (cam.depthXY(p0.$1, p0.$2, h) < 3 || cam.depthXY(p1.$1, p1.$2, h) < 3) continue;
      final local = time - s * 0.18;
      final cycle = (local / period).floor();
      final flip = ((local - cycle * period - 3.5) / 0.5).clamp(0.0, 1.0);
      final ad = matchAds[(cycle + s * 2 + (flip >= 0.5 ? 1 : 0)) % matchAds.length];
      canvas.save();
      canvas.transform(cam.plane(p0, (-n.dy / res, n.dx / res, 0), (0, 0, -1 / res)));
      final r = Rect.fromLTWH(0, 0, (len - 0.2) * res, h * res);
      canvas.drawRect(r, Paint()..color = const Color(0xFF0B0B0E));
      final sq = cos(flip * pi).abs();
      if (sq > 0.03) {
        canvas.translate(0, r.height / 2);
        canvas.scale(1, sq);
        canvas.translate(0, -r.height / 2);
        paintAdFace(canvas, r.deflate(1), ad, res * 1.45);
        canvas.drawRect(Rect.fromLTWH(1, 1, r.width - 2, 2), Paint()..color = const Color(0x44FFFFFF));
      }
      canvas.restore();
    }
  }
}

/// Gökyüzü ve şehir silueti (açık hava) ya da salon tavanı.
void _backdrop(Canvas canvas, Size size, Cam3D cam, double time, bool indoor) {
  final fwd = Offset(cam.fx, cam.fy);
  // Ufuk; kamera dikse siluet uzak tribünün hemen üstüne oturur.
  final horizon = cam.center.dy - cam.focal * cam.sinP / cam.cosP;
  final far = Offset(20 + fwd.dx * (20 + 14.5), 30 + fwd.dy * (30 + 14.5));
  final wall = cam.at(far, _topZ + 2);
  final y = max(horizon, wall.dy + 4).clamp(0.0, size.height).toDouble();
  final full = Offset.zero & size;
  if (indoor) {
    canvas.drawRect(
      full,
      Paint()
        ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0A0A10), Color(0xFF1C1A26)]).createShader(Rect.fromLTRB(0, 0, size.width, max(60, y))),
    );
    // Çatı makasları ve spotlar
    final truss = Paint()
      ..color = const Color(0xFF2E2C3A)
      ..strokeWidth = 2;
    for (var i = 1; i < 4; i++) {
      final ty = y * i / 4;
      canvas.drawLine(Offset(0, ty), Offset(size.width, ty), truss);
      for (var x = (i.isEven ? 14.0 : 0.0); x < size.width; x += 28) {
        canvas.drawLine(Offset(x, ty), Offset(x + 14, ty - y / 8), truss);
        canvas.drawLine(Offset(x + 14, ty - y / 8), Offset(x + 28, ty), truss);
      }
    }
    for (var i = 0; i < 6; i++) {
      final x = size.width * (i + 0.5) / 6, ty = y * 0.75;
      canvas.drawCircle(Offset(x, ty), 11, Paint()..color = const Color(0x33FFF0C0));
      canvas.drawCircle(Offset(x, ty), 4, Paint()..color = const Color(0xFFFFF6D8));
    }
    return;
  }
  canvas.drawRect(
    full,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF070B1C), Color(0xFF15254A), Color(0xFF3B4A78)],
        stops: [0, 0.6, 1],
      ).createShader(Rect.fromLTRB(0, 0, size.width, max(80, y))),
  );
  final yaw = atan2(fwd.dy, fwd.dx);
  final r = Random(5);
  final star = Paint()..color = const Color(0xAAFFFFFF);
  for (var i = 0; i < 40; i++) {
    canvas.drawRect(Rect.fromLTWH(r.nextDouble() * size.width, r.nextDouble() * y, 1.4, 1.4), star);
  }
  // Şehir: kamera dönünce kayar
  final span = size.width * 3;
  final shift = yaw / (2 * pi) * span;
  final m = Mesh3D(cam);
  for (var i = 0; i < 60; i++) {
    final w = 14 + r.nextDouble() * 22, h = 14 + r.nextDouble() * 46;
    final x = (r.nextDouble() * span - shift) % span - 40;
    final seed = r.nextInt(1 << 20);
    if (x > size.width) continue;
    m.rect(x, y - h, x + w, y + 30, i.isEven ? 0xFF141B33 : 0xFF1B2442);
    for (var k = 0; k < 14; k++) {
      if ((seed >> k) & 1 == 0) continue;
      final wx = x + 3 + (k % 3) * (w - 6) / 3, wy = y - h + 4 + (k ~/ 3) * 8;
      if (wy < y) m.rect(wx, wy, wx + 2.4, wy + 3, 0xFFFFD27A);
    }
  }
  m.flush(canvas);
  // Projektör kuleleri: uzak köşelerde
  for (final c in [const Offset(-16, -16), const Offset(56, -16), const Offset(-16, 76), const Offset(56, 76)]) {
    if (cam.depth(c) < cam.dist * 0.6) continue;
    final foot = cam.at(c, 6), head = cam.at(c, 21);
    final u = cam.scaleAt(c, 21);
    canvas.drawLine(foot, head, Paint()..color = const Color(0xFF39425A)..strokeWidth = u * 0.7);
    canvas.drawCircle(head, u * 6, Paint()..shader = const RadialGradient(colors: [Color(0x66FFF6D0), Color(0x00FFF6D0)]).createShader(Rect.fromCircle(center: head, radius: u * 6)));
    for (var a = -1; a <= 1; a++) {
      for (var b = 0; b < 2; b++) {
        canvas.drawRect(Rect.fromCenter(center: head + Offset(a * u * 1.3, b * u * 1.2), width: u, height: u * 0.9), Paint()..color = const Color(0xFFFFF8DC));
      }
    }
  }
}

/// Ekran kenarlarını koyultup sahayı öne çıkarır.
void paintVignette3d(Canvas canvas, Size size) => canvas.drawRect(
  Offset.zero & size,
  Paint()
    ..shader = const RadialGradient(radius: 0.95, colors: [Color(0x00000000), Color(0x77000000)], stops: [0.6, 1]).createShader(Offset.zero & size),
);
