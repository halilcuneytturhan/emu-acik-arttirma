import 'dart:math';

import 'package:flutter/material.dart';

import 'football_match.dart' show matchAds;
import 'venue.dart' show CrowdStyle, paintAdFace;
import '../app/fonts.dart';
import '../widgets/joy_settings.dart';
import '../widgets/salon.dart';
import 'view3d.dart';

/// 3 boyutlu stadyum: basamaklı tribün, hareketli seyirci, ayakta duran dönen
/// EMU panoları; açık havada gece şehri ve projektörler, salonda spot ışıkları.

/// Tribünün iç kenarı, sıra derinliği, yüksekliği ve sayısı.
const _d0 = 3.4, _rowD = 1.25, _rowH = 0.95, _rows = 9, _baseZ = 1.1;
const _topZ = _baseZ + _rows * _rowH;
const _dEnd = _d0 + _rows * _rowD;

/// Üst kat: alt katın arkasında, daha dik.
const _uRows = 6, _uD0 = _dEnd + 0.4, _uRowD = 1.15, _uRowH = 1.2, _uZ = _topZ + 2.4;
const _uEnd = _uD0 + _uRows * _uRowD, _uTop = _uZ + _uRows * _uRowH;

/// Futbol statının maça özel parçaları: dev ekran, pankartlar, gol coşkusu.
class StadiumShow {
  const StadiumShow({required this.names, required this.score, required this.clock, this.goalT = -1, this.scorer = 0, this.tension = 0});
  final List<String> names;
  final String score, clock;

  /// Golden bu yana geçen saniye (gol coşkusu yoksa -1) ve golü atan takım.
  final double goalT;
  final int scorer;

  /// Top kaleye yaklaştıkça 0 → 1: tribün ayağa kalkar.
  final double tension;
}

/// Kenarlar: dışa bakan birim yön.
const _sides = [Offset(0, -1), Offset(1, 0), Offset(0, 1), Offset(-1, 0)];

class _Fan {
  const _Fan(this.x, this.y, this.body, this.skin, this.phase, this.extra, this.block);
  final double x, y;
  final int body, skin, phase, extra;

  /// Taraftar grubu: 0 ve 1 takımların blokları, -1 karışık.
  final int block;
}

int _blockOf(Offset n, Offset c) {
  if (n.dx == 0) return c.dx > 0 && c.dx < 14 ? 0 : (c.dx > 26 && c.dx < 40 ? 1 : -1);
  return c.dy > 38 && c.dy < 54 ? 0 : (c.dy > 6 && c.dy < 22 ? 1 : -1);
}

/// Üst katın seyircileri (daha sade çizilir).
final List<List<List<_Fan>>> _upper = () {
  final r = Random(23);
  return [
    for (final n in _sides)
      [
        for (var row = 0; row < _uRows; row++)
          () {
            final d = _uD0 + (row + 0.5) * _uRowD, half = (n.dx == 0 ? 20.0 : 30.0) + d;
            return [
              for (var a = -half + 0.8; a < half - 0.6; a += 1.6)
                if (r.nextDouble() > 0.1)
                  () {
                    final c = Offset(20 + n.dx * (20 + d) - n.dy * a, 30 + n.dy * (30 + d) + n.dx * a);
                    return _Fan(c.dx, c.dy, r.nextInt(12), r.nextInt(4), r.nextInt(16), r.nextInt(10), -1);
                  }(),
            ];
          }(),
      ],
  ];
}();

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
              out.add(_Fan(c.dx, c.dy, r.nextInt(12), r.nextInt(4), r.nextInt(16), r.nextInt(10), row < 7 ? _blockOf(n, c) : -1));
            }
            return out;
          }(),
      ],
  ];
}();

/// Blender seyircisi: ayağı ekranda ([x], [y]); [u] bir saha biriminin boyu.
void _fan3d(Mesh3D m, _Fan f, double x, double y, double u, bool kol, int forma, int ton) => seyirciBas(m, f.skin * 2 + f.extra % 2, x, y, u, kol, forma, ton);

/// [tip] 0..7: ten ve saç. Ring kenarındaki koltuklar da kullanır.
void seyirciBas(Mesh3D m, int tip, double x, double y, double u, bool kol, int forma, int ton) {
  final k = u * .88, d = Rect.fromLTWH(x - .967 * k, y - 2.62 * k, 1.933 * k, 2.9 * k);
  final ty = kol ? 144.0 : 0.0;
  m.sprite(d, Rect.fromLTWH(0, ty, 96, 144), forma);
  m.sprite(d, Rect.fromLTWH(96.0 * (1 + tip % 8), ty, 96, 144), ton);
}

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
  StadiumShow? show,
}) {
  final big = JoySettings.effects;
  // Büyük saha: stadyum kendi ölçüsünde kalır, kamera o ölçüye çevrilir
  // (görüntü, stadyumu [grow] kat büyütmekle aynıdır).
  if (grow != 1) cam = cam.scaled(1 / grow);
  _backdrop(canvas, size, cam, time, indoor, big);
  final m = Mesh3D(cam, doku: Salon.instance.seyirci);
  // Beton zemin ve saha yüzeyi
  m.ground(field3d.inflate(big ? _uEnd : _dEnd), Mesh3D.shade(stand, 0.55));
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
  final seen = <int>[];
  for (final s in order) {
    final n = _sides[s];
    // Kamera bu tribünün içinde ya da arkasındaysa çizilmez.
    final ahead = (eye.dx - 20) * n.dx + (eye.dy - 30) * n.dy - ((n.dx == 0 ? 30.0 : 20.0) + _d0);
    if (ahead > -0.5) continue;
    seen.add(s);
    _stand(m, cam, size, s, stand, pal, hop, time, excite, crowd, indoor, big, show, c0, c1);
  }
  m.flush(canvas);
  if (big && !indoor) {
    for (final s in seen) {
      _bigScreens(canvas, cam, s, show, time, c0, c1);
    }
  }
  if (big && show != null) {
    for (final s in seen) {
      _tifo(canvas, cam, s, show, time, c0, c1);
      _smoke(canvas, cam, s, show, time, c0, c1);
    }
  }
  _boards(canvas, cam, time, eye);
}

Offset _mid(int s) => Offset(20 + _sides[s].dx * 30, 30 + _sides[s].dy * 40);

(double, double, double) _pt(Offset n, double d, double along, double z) =>
    (20 + n.dx * (20 + d) - n.dy * along, 30 + n.dy * (30 + d) + n.dx * along, z);

void _stand(Mesh3D m, Cam3D cam, Size size, int s, Color base, List<int> pal, List<double> hop, double time, double excite, CrowdStyle style, bool indoor, bool big, StadiumShow? show, Color c0, Color c1) {
  final n = _sides[s];
  final h0 = n.dx == 0 ? 20.0 : 30.0;
  void strip(double d1, double z1, double d2, double z2, Color c) =>
      m.poly([_pt(n, d1, -h0 - d1, z1), _pt(n, d1, h0 + d1, z1), _pt(n, d2, h0 + d2, z2), _pt(n, d2, -h0 - d2, z2)], c);
  final light = n.dx == 0 ? 1.0 : 0.85;
  // Meksika dalgası: atletizmde hep, öteki açık hava maçlarında ara ara.
  final waving = style == CrowdStyle.track || (big && !indoor && time % 22 > 15);
  final party = show != null && show.goalT >= 0;
  final stand = show == null ? 0.0 : show.tension * 0.3;
  double wave(_Fan f) => pow(max(0.0, cos(atan2(f.y - 30, f.x - 20) - time * 1.3)), 12) * 0.7;
  if (big) {
    _upperTier(m, cam, size, s, base, pal, hop, light, indoor, waving ? wave : null, strip);
    // Katlar arası duvar ve akan ışık şeridi (golde atan takımın renginde yanıp söner)
    strip(_dEnd, _topZ - _rowH, _dEnd, _uZ, Mesh3D.shade(base, 0.55 * light));
    final len = (h0 + _dEnd) * 2, n16 = n.dx == 0 ? 12 : 16;
    for (var i = 0; i < n16; i++) {
      final a = -len / 2 + len * i / n16, b = a + len / n16;
      final own = party ? (show.scorer == 0 ? c0 : c1) : ((i + (time * 1.5).floor()).isEven ? c0 : c1);
      final on = party ? ((time * 6).floor() + i).isEven : true;
      m.poly([_pt(n, _dEnd, a, _topZ + 0.5), _pt(n, _dEnd, b, _topZ + 0.5), _pt(n, _dEnd, b, _topZ + 1.1), _pt(n, _dEnd, a, _topZ + 1.1)], on ? own : const Color(0xFFFFFFFF));
    }
  } else {
    // Arka duvar ve üst ışık şeridi
    strip(_dEnd, _topZ - _rowH, _dEnd, _topZ + 2.2, Mesh3D.shade(base, 0.6 * light));
    strip(_dEnd, _topZ + 1.7, _dEnd, _topZ + 2.2, indoor ? const Color(0xFFE6B53A) : const Color(0xFFB9C4D6));
  }
  // Taraftar grupları hep birlikte zıplar
  final chant = max(0.0, sin(time * 5.4)) * 0.42;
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
      if (waving) j = max(j, wave(f));
      final block = show != null && big ? f.block : -1;
      j += stand;
      if (block >= 0) j = max(j, chant * (party && block != show.scorer ? 0.0 : 1));
      final y = at.dy - j * u;
      final body = block >= 0 ? (f.body > 9 ? 0xFFF2F2F2 : pal[block]) : pal[f.body % pal.length], skin = _skins[f.skin];
      if (m.doku != null) {
        _fan3d(m, f, at.dx, y, u, j > 0.3, body, 0xFFFFFFFF);
      } else {
      m.rect(at.dx - 0.44 * u, y - 1.0 * u, at.dx + 0.44 * u, y, body);
      if (j > 0.3) {
        // Coşkuda kollar havada
        m.rect(at.dx - 0.62 * u, y - 1.75 * u, at.dx - 0.44 * u, y - 0.7 * u, skin);
        m.rect(at.dx + 0.44 * u, y - 1.75 * u, at.dx + 0.62 * u, y - 0.7 * u, skin);
      }
      m.rect(at.dx - 0.29 * u, y - 1.6 * u, at.dx + 0.29 * u, y - 1.0 * u, skin);
      m.rect(at.dx - 0.31 * u, y - 1.68 * u, at.dx + 0.31 * u, y - 1.42 * u, f.extra < 3 ? body : const [0xFF2A1D16, 0xFF4A3322, 0xFF15121A, 0xFF7A5A34][f.skin]);
      }
      if ((f.extra == 9 || (block >= 0 && f.extra == 7)) && style != CrowdStyle.fight && style != CrowdStyle.tennis) {
        // Bayrak sallayanlar
        final sway = sin(time * 3 + f.phase) * 0.3;
        m.rect(at.dx + 0.55 * u, y - 2.6 * u, at.dx + 0.63 * u, y - 0.6 * u, 0xFFCCCCCC);
        m.tri(Offset(at.dx + 0.63 * u, y - 2.6 * u), Offset(at.dx + (1.7 + sway) * u, y - (2.25 + sway * 0.4) * u), Offset(at.dx + 0.63 * u, y - 1.8 * u), pal[block >= 0 ? block : f.phase % 2]);
      } else if (f.extra == 8 && (indoor || style == CrowdStyle.fight)) {
        // Telefon ışığı / flaş
        final on = sin(time * 1.7 + f.phase * 2.4) > 0.6;
        if (on) m.rect(at.dx - 0.12 * u, y - 2.0 * u, at.dx + 0.12 * u, y - 1.75 * u, 0xFFFFF7D8);
      }
    }
    strip(d, z - (row == 0 ? _baseZ : _rowH), d, z, Mesh3D.shade(base, k * (row == 0 ? 0.95 : 0.7))); // ön yüz
  }
}

/// Üst kat, arka duvar ve çatı.
void _upperTier(Mesh3D m, Cam3D cam, Size size, int s, Color base, List<int> pal, List<double> hop, double light, bool indoor, double Function(_Fan)? wave, void Function(double, double, double, double, Color) strip) {
  final n = _sides[s], h0 = n.dx == 0 ? 20.0 : 30.0;
  strip(_uEnd, _uTop - _uRowH, _uEnd, _uTop + 1.6, Mesh3D.shade(base, 0.5 * light));
  for (var row = _uRows - 1; row >= 0; row--) {
    final d = _uD0 + row * _uRowD, z = _uZ + row * _uRowH, k = (0.95 - row * 0.04) * light;
    strip(d, z, d + _uRowD, z, Mesh3D.shade(base, k));
    for (final f in _upper[s][row]) {
      final w = cam.depthXY(f.x, f.y, z);
      if (w < 4) continue;
      final u = cam.focal / w, at = cam.at(Offset(f.x, f.y), z);
      if (at.dx < -u || at.dx > size.width + u || at.dy < -u || at.dy > size.height + u * 2) continue;
      final j = max(hop[f.phase], wave == null ? 0.0 : wave(f)), y = at.dy - j * u;
      if (m.doku != null) {
        // Üst kat loştur.
        _fan3d(m, f, at.dx, y, u, j > 0.3, Mesh3D.shade(Color(pal[f.body % pal.length]), .74).toARGB32(), 0xFFBDBDBD);
        continue;
      }
      m.rect(at.dx - 0.42 * u, y - 1.0 * u, at.dx + 0.42 * u, y, pal[f.body % pal.length]);
      m.rect(at.dx - 0.28 * u, y - 1.55 * u, at.dx + 0.28 * u, y - 1.0 * u, _skins[f.skin]);
    }
    strip(d, z - _uRowH, d, z, Mesh3D.shade(base, k * 0.7));
  }
  // Çatı: arkadan öne uzanan ince saçak, ucunda ışık dizisi ve makaslar
  const back = _uEnd + 0.4, lip = _uEnd - 2.6, zb = _uTop + 2.6, zl = _uTop + 3.4;
  final steel = Mesh3D.shade(const Color(0xFF8E99AE), light);
  for (var i = 0; i <= 8; i++) {
    final a = (h0 + _uEnd - 1) * (i / 4 - 1);
    m.poly([_pt(n, back, a - 0.18, _uTop), _pt(n, back, a + 0.18, _uTop), _pt(n, back, a + 0.18, zb), _pt(n, back, a - 0.18, zb)], steel);
  }
  strip(back, zb, lip, zl, Mesh3D.shade(const Color(0xFF3A4356), light));
  for (var i = 0; i <= 12; i++) {
    final a = (h0 + lip) * (i / 6 - 1);
    m.poly([_pt(n, back, a - 0.12, zb), _pt(n, back, a + 0.12, zb), _pt(n, lip, a + 0.12, zl), _pt(n, lip, a - 0.12, zl)], steel);
  }
  strip(lip, zl - 0.55, lip, zl, indoor ? const Color(0xFFE6B53A) : const Color(0xFFFFF3CF));
}

/// Üst katın önünde asılı dev ekranlar: skor ve dakika, golde "GOL!".
void _bigScreens(Canvas canvas, Cam3D cam, int s, StadiumShow? show, double time, Color c0, Color c1) {
  final n = _sides[s];
  const w = 10.0, h = 4.6, res = 20.0, d = _uD0 + 1.2, z = _uZ + 5.6;
  for (final mid in n.dx == 0 ? const [-14.0, 14.0] : const [-20.0, 20.0]) {
    final p0 = _pt(n, d, mid - w / 2, z), p1 = _pt(n, d, mid + w / 2, z);
    if (cam.depthXY(p0.$1, p0.$2, z) < 6 || cam.depthXY(p1.$1, p1.$2, z) < 6) continue;
    canvas.save();
    canvas.transform(cam.plane(p0, (-n.dy / res, n.dx / res, 0), (0, 0, -1 / res)));
    final r = Rect.fromLTWH(0, 0, w * res, h * res);
    canvas.drawRect(r.inflate(5), Paint()..color = const Color(0xFF2B3140));
    canvas.drawRect(r, Paint()..color = const Color(0xFF07090F));
    if (show == null) {
      paintAdFace(canvas, r.deflate(4), matchAds[(time / 5).floor() % matchAds.length], res * 1.8);
    } else if (show.goalT >= 0 && (time * 3).floor().isEven) {
      final c = show.scorer == 0 ? c0 : c1;
      canvas.drawRect(r.deflate(4), Paint()..color = c);
      _screenText(canvas, 'GOL!', r.center, 54, c.computeLuminance() > 0.45 ? const Color(0xFF15110A) : Colors.white);
    } else {
      canvas.drawRect(Rect.fromLTWH(4, 4, 14, r.height - 8), Paint()..color = c0);
      canvas.drawRect(Rect.fromLTWH(r.width - 18, 4, 14, r.height - 8), Paint()..color = c1);
      _screenText(canvas, show.score, r.center - const Offset(0, 14), 46, Colors.white);
      _screenText(canvas, show.clock, r.center + const Offset(0, 28), 22, const Color(0xFFFFE9A8));
    }
    canvas.restore();
  }
}

final _texts = <String, TextPainter>{};
void _screenText(Canvas canvas, String t, Offset at, double size, Color c) {
  if (_texts.length > 80) _texts.clear();
  final p = _texts.putIfAbsent('$t|$size|${c.toARGB32()}', () => TextPainter(
    text: TextSpan(text: t, style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900, fontSize: size, color: c, height: 1)),
    textDirection: TextDirection.ltr,
  )..layout());
  p.paint(canvas, at - Offset(p.width / 2, p.height / 2));
}

/// Taraftar bloklarının üstünde, iki kat arasına asılı takım pankartları.
void _tifo(Canvas canvas, Cam3D cam, int s, StadiumShow show, double time, Color c0, Color c1) {
  final n = _sides[s];
  const w = 11.0, h = 2.1, res = 20.0, z = _topZ + 0.45, d = _dEnd - 0.1;
  for (final team in [0, 1]) {
    // Bloklarla aynı yer (bkz. _blockOf)
    final c = n.dx == 0 ? Offset(team == 0 ? 7 : 33, 30) : Offset(20, team == 0 ? 46 : 14);
    final mid = n.dx == 0 ? -(c.dx - 20) * n.dy : (c.dy - 30) * n.dx;
    final p0 = _pt(n, d, mid - w / 2, z), p1 = _pt(n, d, mid + w / 2, z);
    if (cam.depthXY(p0.$1, p0.$2, z) < 6 || cam.depthXY(p1.$1, p1.$2, z) < 6) continue;
    final col = team == 0 ? c0 : c1, ink = col.computeLuminance() > 0.45 ? const Color(0xFF15110A) : Colors.white;
    canvas.save();
    canvas.transform(cam.plane(p0, (-n.dy / res, n.dx / res, 0), (0, 0, -1 / res)));
    final path = Path()..moveTo(0, 0)..lineTo(w * res, 0);
    for (var i = 10; i >= 0; i--) {
      path.lineTo(w * res * i / 10, h * res + sin(time * 2.4 + i * 0.9 + team) * 2.5);
    }
    canvas.drawPath(path, Paint()..color = col);
    canvas.drawRect(Rect.fromLTWH(0, 3, w * res, 3), Paint()..color = ink.withValues(alpha: 0.6));
    final name = show.names[team];
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(4, 0, w * res - 8, h * res));
    _screenText(canvas, name.length > 12 ? '${name.substring(0, 11)}.' : name, Offset(w * res / 2, h * res / 2 + 3), 24, ink);
    canvas.restore();
    canvas.restore();
  }
}

/// Meşale dumanı: maçın başında iki tarafta, golde golü atanın bloğunda.
void _smoke(Canvas canvas, Cam3D cam, int s, StadiumShow show, double time, Color c0, Color c1) {
  final n = _sides[s];
  for (final team in [0, 1]) {
    final k = show.goalT >= 0 ? (team == show.scorer ? 1.0 : 0.0) : (1 - time / 16).clamp(0.0, 1.0) * 0.8;
    if (k <= 0) continue;
    final col = Color.lerp(team == 0 ? c0 : c1, Colors.white, 0.25)!;
    for (var f = 0; f < 2; f++) {
      final q = n.dx == 0 ? (team == 0 ? 4.0 + f * 6 : 30.0 + f * 6) : (team == 0 ? 42.0 + f * 8 : 10.0 + f * 8);
      const d = _d0 + 3 * _rowD, z = _baseZ + 3 * _rowH + 1.6;
      final p = n.dx == 0 ? Offset(q, 30 + n.dy * (30 + d)) : Offset(20 + n.dx * (20 + d), q);
      if (cam.depth(p, z) < 8) continue;
      final u = cam.scaleAt(p, z);
      for (var i = 0; i < 7; i++) {
        final t = (time * 0.32 + i / 7 + f * 0.37) % 1.0;
        final at = cam.at(p + Offset(sin(i * 2.4 + f) * t * 2.2 + t * 1.5, 0), z + t * 7);
        canvas.drawCircle(at, u * (0.5 + t * 2.1), Paint()..color = col.withValues(alpha: (1 - t) * 0.34 * k));
      }
      canvas.drawCircle(cam.at(p, z), u * (0.42 + 0.12 * sin(time * 23 + f)), Paint()..color = Color.fromRGBO(255, 236, 190, k));
    }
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
void _backdrop(Canvas canvas, Size size, Cam3D cam, double time, bool indoor, bool big) {
  final fwd = Offset(cam.fx, cam.fy);
  // Ufuk; kamera dikse siluet uzak tribünün hemen üstüne oturur.
  final horizon = cam.center.dy - cam.focal * cam.sinP / cam.cosP;
  final back = big ? _uEnd : 14.5;
  final far = Offset(20 + fwd.dx * (20 + back), 30 + fwd.dy * (30 + back));
  final wall = cam.at(far, big ? _uTop + 1 : _topZ + 2);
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
  for (final c in [const Offset(-16, -16), const Offset(56, -16), const Offset(-16, 76), const Offset(56, 76)].map((c) => big ? const Offset(20, 30) + (c - const Offset(20, 30)) * 1.16 : c)) {
    if (cam.depth(c) < cam.dist * 0.6) continue;
    final foot = cam.at(c, 6), head = cam.at(c, big ? 29 : 21);
    final u = cam.scaleAt(c, big ? 29 : 21);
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
