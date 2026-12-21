import '../l10n/lang.dart';
import 'dart:math';

import 'package:flutter/material.dart';

import '../match/car_specs.dart';
import '../match/vehicles3d.dart' show paintVehicleTop;

import '../app/fonts.dart';
import 'sport_core.dart';

/// Motor sporları: üstten görünüşlü 3 şeritli pist. SOL / SAĞ ile şerit
/// değiştirerek yavaş araçlardan ve yağ lekelerinden kaç; NİTRO dolunca bas.
/// Çarparsan hızın düşer. Bitişe ilk varan roundu alır.
/// Kart gücü: en yüksek hız, ivme, nitronun dolma hızı.
class MotorGame extends SportGame {
  MotorGame(super.me, super.foe, {super.seed}) {
    for (var d = 80.0; d < length + 100; d += 38 + rng.nextDouble() * 30) {
      obstacles.add((d, rng.nextInt(3), rng.nextDouble() < 0.25));
    }
  }

  @override
  SportKind get kind => SportKind.motor;
  @override
  String get hint => L('SOL / SAĞ ile şerit değiştir, araçlara çarpma. NİTRO dolunca bas!');
  @override
  double get duration => 30;
  @override
  double get pace => 1;
  @override
  List<SportButtonSpec> get buttons => const [
    SportButtonSpec('l', '◀', '', Color(0xFF3A3F4B)),
    SportButtonSpec('nitro', 'NİTRO', 'flame', Color(0xFFE6B53A)),
    SportButtonSpec('r', '▶', '', Color(0xFF3A3F4B)),
  ];

  static const length = 1400.0;

  /// (mesafe, şerit, yağ mı)
  final obstacles = <(double, int, bool)>[];
  final hitSet = <int>{};
  int lane = 1;
  double laneX = 1; // yumuşak geçiş
  double myD = 0, foeD = 0, myV = 0, foeV = 0, nitro = 0, boost = 0, spin = 0, foeCrash = 0;

  double top(SportAthlete a) => 62 + 34 * a.k;

  @override
  (num, num) get score => (myD.clamp(0, length) ~/ 10, foeD.clamp(0, length) ~/ 10);

  @override
  double fill(String id) => id == 'nitro' ? nitro : 1;

  @override
  void update(double dt, SportInput input) {
    if (input.tap.contains('l')) lane = max(0, lane - 1);
    if (input.tap.contains('r')) lane = min(2, lane + 1);
    laneX += (lane - laneX) * min(1, dt * 12);
    nitro = min(1, nitro + dt * (0.08 + 0.08 * me.k));
    if (input.tap.contains('nitro') && nitro >= 1) {
      nitro = 0;
      boost = 1.6;
      say('NİTRO!', t: 0.7);
      events.add('smash');
    }
    boost = max(0, boost - dt);
    spin = max(0, spin - dt);
    final target = top(me) * (boost > 0 ? 1.28 : 1) * (spin > 0 ? 0.45 : 1);
    myV += (target - myV) * dt * (0.8 + 0.6 * me.k);
    myD += myV * dt;
    // çarpışma
    for (var i = 0; i < obstacles.length; i++) {
      final (d, l, oil) = obstacles[i];
      if (hitSet.contains(i)) continue;
      if ((d - myD).abs() < 6 && (laneX - l).abs() < 0.5) {
        hitSet.add(i);
        myV *= oil ? 0.6 : 0.4;
        spin = oil ? 0.6 : 0.9;
        float(oil ? 'KAYDI!' : 'ÇARPTI!', const Color(0xFFFF8A8A), const Offset(0.5, 0.6), big: true);
        events.add('crash');
      }
    }
    // rakip: zayıf sürücü daha sık hata yapar
    foeCrash = max(0, foeCrash - dt);
    if (foeCrash <= 0 && rng.nextDouble() < dt * (0.25 - 0.22 * foe.k)) foeCrash = 0.8;
    final ft = top(foe) * 1.06 * (foeCrash > 0 ? 0.5 : 1);
    foeV += (ft - foeV) * dt * (0.8 + 0.6 * foe.k);
    foeD += foeV * dt;
    if (myD >= length || foeD >= length) {
      events.add(myD >= foeD ? 'score' : 'concede');
      finish(myD >= foeD ? 0 : 1);
    } else if (clock >= duration) {
      finish(myD >= foeD ? 0 : 1);
    }
  }

  @override
  SportInput debugBestInput() {
    // Önümüzdeki ilk engel bizim şeritteyse boş şeride geç.
    final tap = <String>{};
    if (nitro >= 1) tap.add('nitro');
    for (var i = 0; i < obstacles.length; i++) {
      final (d, l, _) = obstacles[i];
      if (d < myD || d > myD + 45 || hitSet.contains(i)) continue;
      if (l == lane) {
        final blocked = {
          for (final (d2, l2, _) in obstacles)
            if ((d2 - d).abs() < 14) l2,
        };
        final free = [for (final c in [lane - 1, lane + 1]) if (c >= 0 && c <= 2 && !blocked.contains(c)) c];
        if (free.isNotEmpty) tap.add(free.first < lane ? 'l' : 'r');
      }
      break;
    }
    return SportInput(tap: tap);
  }

  @override
  CustomPainter painter(double time) => _TrackPainter(this, time);
}

class _TrackPainter extends CustomPainter {
  _TrackPainter(this.g, this.time);
  final MotorGame g;
  final double time;

  void _car(Canvas c, double cx, double cy, double u, VehicleLook v) => paintTopVehicle(c, cx, cy, u, v);

  @override
  void paint(Canvas c, Size s) {
    final u = (s.width / 72).floorToDouble().clamp(2.0, 9.0);
    c.px(0, 0, s.width, s.height, const Color(0xFF3B6E3B));
    final l = s.width * 0.18, r = s.width * 0.82, lw = (r - l) / 3;
    c.px(l, 0, r - l, s.height, const Color(0xFF45474D));
    // kerb
    final scroll = (g.myD * 4) % (u * 8);
    for (var y = -u * 8 + scroll; y < s.height; y += u * 8) {
      c.px(l - u * 2, y, u * 2, u * 4, const Color(0xFFD7262E));
      c.px(l - u * 2, y + u * 4, u * 2, u * 4, Colors.white);
      c.px(r, y, u * 2, u * 4, const Color(0xFFD7262E));
      c.px(r, y + u * 4, u * 2, u * 4, Colors.white);
      c.px(l + lw - u * 0.3, y, u * 0.6, u * 4, Colors.white60);
      c.px(l + lw * 2 - u * 0.3, y, u * 0.6, u * 4, Colors.white60);
    }
    final myY = s.height * 0.78;
    double Y(double d) => myY - (d - g.myD) * 4;
    double X(double lane) => l + lw * (lane + 0.5);
    // bitiş çizgisi
    final fy = Y(MotorGame.length);
    if (fy > -u * 4 && fy < s.height) {
      for (var i = 0; i < (r - l) / u; i++) {
        c.px(l + i * u, fy, u, u, i.isEven ? Colors.white : Colors.black);
        c.px(l + i * u, fy + u, u, u, i.isOdd ? Colors.white : Colors.black);
      }
    }
    for (var i = 0; i < g.obstacles.length; i++) {
      final (d, lane, oil) = g.obstacles[i];
      final y = Y(d);
      if (y < -u * 10 || y > s.height + u * 10) continue;
      if (oil) {
        c.drawOval(Rect.fromCenter(center: Offset(X(lane.toDouble()), y), width: u * 8, height: u * 5), Paint()..color = const Color(0xFF15151A));
      } else {
        _car(c, X(lane.toDouble()), y, u, VehicleLook.backmarker);
      }
    }
    // rakip: benden ilerideyse yukarıda
    final ry = Y(g.foeD);
    if (ry > -u * 10 && ry < s.height + u * 10) _car(c, X(g.lane == 2 ? 0 : 2), ry, u, VehicleLook.of(g.foe));
    final wob = g.spin > 0 ? sin(time * 40) * u * 2 : 0.0;
    _car(c, X(g.laneX) + wob, myY, u, VehicleLook.of(g.me));
    if (g.boost > 0) {
      c.px(X(g.laneX) - u * 1.5, myY + u * 7.2, u * 3, u * (2 + (sin(time * 50) + 1) * 1.5), const Color(0xFFFFB13A));
    }
    // ilerleme çubuğu
    final bx = s.width - u * 4, bh = s.height * 0.8, by = s.height * 0.1;
    c.px(bx, by, u * 2, bh, Colors.black54);
    c.px(bx - u, by + bh * (1 - g.myD / MotorGame.length).clamp(0.0, 1.0), u * 4, u * 2, g.me.color);
    c.px(bx - u, by + bh * (1 - g.foeD / MotorGame.length).clamp(0.0, 1.0), u * 4, u * 2, g.foe.color);
    // hız
    final tp = TextPainter(
      text: TextSpan(text: '${(g.myV * 3.2).round()} km/s', style: TextStyle(fontFamily: AppFonts.family, fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(u * 2, s.height - tp.height - u * 2));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

/// Sürücünün aracı. Bilinen sürücüler kendi efsane renkleri ve numarasıyla
/// (Hamilton 44 gümüş-turkuaz, Senna 12 kırmızı-beyaz + sarı kask, Rossi 46
/// sarı motosiklet); diğerleri kart renginde F1.
enum VehicleKind { f1, moto, rally, classic, road, craft }

class VehicleLook {
  const VehicleLook({
    required this.body,
    required this.accent,
    this.helmet = Colors.white,
    this.helmetStripe = const Color(0xFF1F4FD1),
    this.number,
    this.numberColor = Colors.white,
    this.moto = false,
    this.kind,
    this.sponsor = 'EMU',
    this.sponsorColor = Colors.white,
    this.model,
    this.retro = false,
    this.feats = const {},
  });

  /// Otomobil tarifi (car_specs.dart); diğer araçlarda [feats] türü söyler.
  final String? model;

  /// Eski dönem yarış aracı (halosuz F1, telli jantlı motosiklet).
  final bool retro;
  final Set<String> feats;
  final Color body, accent, helmet, helmetStripe, numberColor, sponsorColor;
  final int? number;
  final bool moto;
  final VehicleKind? kind;
  final String sponsor;
  VehicleKind get type => kind ?? (moto ? VehicleKind.moto : VehicleKind.f1);

  static const backmarker = VehicleLook(body: Color(0xFF8A8F99), accent: Color(0xFF5E636D), helmet: Color(0xFFCCCCCC), helmetStripe: Color(0xFF5E636D));

  static const _w = Color(0xFFF4F4F4), _r = Color(0xFFD7262E), _y = Color(0xFFF2D21B), _k = Color(0xFF1A1A20);
  static const _known = {
    'lewis hamilton': VehicleLook(body: Color(0xFFBFC5CE), accent: Color(0xFF00A19C), helmet: _y, helmetStripe: Color(0xFF7A3CC8), number: 44, numberColor: _k, sponsor: 'EmuFit', sponsorColor: Color(0xFF00A19C)),
    'ayrton senna': VehicleLook(retro: true, body: _w, accent: _r, helmet: _y, helmetStripe: Color(0xFF1C8A3A), number: 12, numberColor: _r, sponsor: 'EmuMini', sponsorColor: _r),
    'michael schumacher': VehicleLook(retro: true, body: _r, accent: _w, helmet: _r, helmetStripe: _w, number: 1, sponsor: 'EmuAstro'),
    'max verstappen': VehicleLook(body: Color(0xFF1B2A6B), accent: _r, helmet: _y, helmetStripe: Color(0xFFFF7A1A), number: 1, sponsor: 'EmuGider', sponsorColor: _y),
    'sebastian vettel': VehicleLook(body: Color(0xFF1B2A6B), accent: _y, helmet: _w, helmetStripe: _r, number: 5, sponsor: 'EmuEzan', sponsorColor: _y),
    'charles leclerc': VehicleLook(body: _r, accent: _k, helmet: _w, helmetStripe: _r, number: 16, sponsor: 'EmuProm'),
    'lando norris': VehicleLook(body: Color(0xFFFF8A1E), accent: Color(0xFF2B6FD6), helmet: Color(0xFFE8E21C), helmetStripe: Color(0xFF3CF07A), number: 4, numberColor: _k, sponsor: 'EmuKim', sponsorColor: _k),
    'fernando alonso': VehicleLook(body: Color(0xFF1F4FD1), accent: _y, helmet: Color(0xFF1F4FD1), helmetStripe: _r, number: 14, sponsor: 'EmuYuva', sponsorColor: _y),
    'mika häkkinen': VehicleLook(retro: true, body: Color(0xFFBFC5CE), accent: _r, helmet: _w, helmetStripe: Color(0xFF1F4FD1), number: 1, numberColor: _k, sponsor: 'EmuMakro', sponsorColor: _r),
    'kimi räikkönen': VehicleLook(body: _r, accent: _w, helmet: _w, helmetStripe: _k, number: 7, sponsor: 'EmuFit'),
    'alain prost': VehicleLook(retro: true, body: _w, accent: _r, helmet: Color(0xFF1F4FD1), helmetStripe: _w, number: 2, numberColor: _r, sponsor: 'EmuMini', sponsorColor: _r),
    'niki lauda': VehicleLook(retro: true, body: _r, accent: _w, helmet: _r, helmetStripe: _w, number: 12, sponsor: 'EmuAstro'),
    'nigel mansell': VehicleLook(retro: true, body: Color(0xFF1B3B8F), accent: _y, helmet: Color(0xFF1B3B8F), helmetStripe: _r, number: 5, numberColor: _r, sponsor: 'EmuGider', sponsorColor: _y),
    'juan manuel fangio': VehicleLook(body: Color(0xFFC0182A), accent: Color(0xFFE8E0C8), helmet: Color(0xFFE8E0C8), helmetStripe: _k, number: 2, kind: VehicleKind.classic),
    'jim clark': VehicleLook(body: Color(0xFF1E6B3A), accent: _y, helmet: Color(0xFF1B2A6B), helmetStripe: _w, number: 1, kind: VehicleKind.classic),
    'jackie stewart': VehicleLook(body: Color(0xFF1F4FD1), accent: _w, helmet: _w, helmetStripe: Color(0xFFC0182A), number: 2, kind: VehicleKind.classic),
    'sébastien loeb': VehicleLook(body: _r, accent: Color(0xFF1B2A6B), helmet: _w, helmetStripe: Color(0xFF1F4FD1), number: 1, kind: VehicleKind.rally, model: 'rally_c4', sponsor: 'EmuYuva', sponsorColor: _y),
    'sébastien ogier': VehicleLook(body: Color(0xFF1B3B8F), accent: _w, helmet: _w, helmetStripe: _r, number: 1, kind: VehicleKind.rally, model: 'rally_polo'),
    'colin mcrae': VehicleLook(body: Color(0xFF1C3FA8), accent: _y, helmet: Color(0xFF1C3FA8), helmetStripe: _w, number: 4, numberColor: _y, kind: VehicleKind.rally, model: 'rally_impreza'),
    'casey stoner': VehicleLook(body: _r, accent: _w, helmet: _r, helmetStripe: Color(0xFF1F4FD1), number: 27, moto: true),
    'francesco bagnaia': VehicleLook(body: _r, accent: _k, helmet: _r, helmetStripe: _y, number: 63, moto: true),
    'oscar piastri': VehicleLook(body: Color(0xFFFF8A1E), accent: _k, helmet: Color(0xFF1F4FD1), helmetStripe: _y, number: 81, numberColor: _k, sponsorColor: _w),
    'jenson button': VehicleLook(body: _w, accent: Color(0xFFD8F01C), helmet: _w, helmetStripe: _r, number: 22, numberColor: _k, sponsorColor: _k, retro: true),
    'nico rosberg': VehicleLook(body: Color(0xFFBFC5CE), accent: Color(0xFF00A19C), helmet: Color(0xFF1A1A20), helmetStripe: Color(0xFFBFC5CE), number: 6, numberColor: _k, retro: true),
    'damon hill': VehicleLook(body: Color(0xFF1B2A6B), accent: _w, helmet: Color(0xFF14204A), helmetStripe: _w, number: 5, sponsorColor: Color(0xFF1B2A6B), retro: true),
    'cem bölükbaşı': VehicleLook(body: Color(0xFF14204A), accent: _r, helmet: _r, helmetStripe: _w, number: 29),
    'marc márquez': VehicleLook(body: Color(0xFFFF7A1A), accent: _r, helmet: _r, helmetStripe: _k, number: 93, moto: true, sponsor: 'EmuFit'),
    'giacomo agostini': VehicleLook(retro: true, body: _r, accent: Color(0xFFC9CED6), helmet: _w, helmetStripe: _r, number: 1, moto: true),
    'kenan sofuoğlu': VehicleLook(body: Color(0xFF2FA84F), accent: _k, helmet: _r, helmetStripe: _w, number: 54, moto: true, sponsor: 'EmuKim'),
    'toprak razgatlıoğlu': VehicleLook(body: Color(0xFF1F4FD1), accent: _w, helmet: _r, helmetStripe: _w, number: 54, moto: true, sponsor: 'EmuEzan'),
    'valentino rossi': VehicleLook(body: Color(0xFFE8E21C), accent: Color(0xFF1F4FD1), helmet: Color(0xFFE8E21C), helmetStripe: Color(0xFF1F9D55), number: 46, numberColor: Color(0xFF1F4FD1), moto: true, sponsor: 'EmuGider', sponsorColor: Color(0xFF1F4FD1)),
  };


  static VehicleLook of(SportAthlete a) => forName(a.name, a.color);

  /// Bilinen pilotların gerçek renkleri ve araçları; diğerleri takım renginde.
  static VehicleLook forName(String name, Color color) {
    final k = _known[name.toLowerCase()];
    if (k != null) return k;
    final n = name.toLowerCase();
    final off = _offroad(n, color);
    if (off != null) return off;
    if (carSpecs.containsKey(n)) return _car(n);
    final dark = Color.lerp(color, Colors.black, 0.4)!;
    return VehicleLook(body: color, accent: dark, number: 2 + name.hashCode.abs() % 97);
  }

  static VehicleLook _car(String key, [Color? paint]) {
    final body = paint ?? carSpecs[key]!.color;
    return VehicleLook(body: body, accent: Color.lerp(body, Colors.black, 0.45)!, kind: VehicleKind.road, model: key);
  }
}

/// Her yola uygun araçlar: her biri kendi biçiminde (bkz. crafts3d.dart).
/// Sıra önemli: daha özel ad önce gelir.
const _craftOf = <(String, String, Color)>[
  ('buzkıran', 'icebreaker', Color(0xFFC8281E)),
  ('katamaran', 'catamaran', Color(0xFFF4F4F4)),
  ('jet ski', 'jetski', Color(0xFF1FA8D8)),
  ('sürat teknesi', 'boat', Color(0xFFF4F4F4)),
  ('yelkenli', 'sail', Color(0xFFF4F4F4)),
  ('kano', 'kano', Color(0xFFD9662A)),
  ('denizaltı', 'sub', Color(0xFFF2C21C)),
  ('gyrocopter', 'gyro', Color(0xFFF2C21C)),
  ('helikopter', 'heli', Color(0xFFD7262E)),
  ('deniz uçağı', 'plane', Color(0xFFF2C21C)),
  ('paramotor', 'paramotor', Color(0xFFFF7A1A)),
  ('balon', 'balloon', Color(0xFFE24A2A)),
  ('hovercraft', 'hover', Color(0xFF1F6FD1)),
  ('kar motosikleti', 'snowmobile', Color(0xFFF2A81C)),
  ('paletli kar', 'snowcat', Color(0xFFD7262E)),
  ('paletli atv', 'trackatv', Color(0xFFD7262E)),
  ('atv', 'atv', Color(0xFF2FA84F)),
  ('arazi motosikleti', 'dirt', Color(0xFFFF7A1A)),
  ('dağ bisikleti', 'ebike', Color(0xFF2FB8C8)),
  ('fat bike', 'fatbike', Color(0xFFE8E21C)),
  ('kızak', 'dogsled', Color(0xFFB0302A)),
  ('deve', 'camel', Color(0xFFC99A5E)),
  ('unimog', 'unimog', Color(0xFFE0821C)),
  ('amfibi', 'amphib', Color(0xFF6E7A3A)),
  ('karavan', 'camper', Color(0xFFD8C8A0)),
  ('monster', 'monster', Color(0xFF7A2BD1)),
];

VehicleLook? _offroad(String n, Color team) {
  if (n == 'at') return VehicleLook(body: const Color(0xFF8A5A34), accent: team, kind: VehicleKind.craft, feats: const {'horse'});
  if (n.startsWith('pickup')) return VehicleLook._car('pickup');
  for (final (key, kind, body) in _craftOf) {
    if (n.contains(key)) return VehicleLook(body: body, accent: team, kind: VehicleKind.craft, feats: {kind});
  }
  return null;
}

Path _poly(double cx, double cy, double u, List<double> pts, {bool mirror = true}) {
  final p = Path();
  final n = pts.length ~/ 2;
  p.moveTo(cx + pts[0] * u, cy + pts[1] * u);
  for (var i = 1; i < n; i++) {
    p.lineTo(cx + pts[i * 2] * u, cy + pts[i * 2 + 1] * u);
  }
  if (mirror) {
    for (var i = n - 1; i >= 0; i--) {
      p.lineTo(cx - pts[i * 2] * u, cy + pts[i * 2 + 1] * u);
    }
  }
  return p..close();
}

void _tyre(Canvas c, double x, double y, double w, double h) {
  final r = RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(w * 0.3));
  c.drawRRect(r, Paint()..color = const Color(0xFF141417));
  final g = Paint()..color = const Color(0xFF34343A);
  for (var i = 1; i < 4; i++) {
    c.drawRect(Rect.fromLTWH(x + w * 0.15, y + h * i / 4 - h * 0.03, w * 0.7, h * 0.06), g);
  }
}

/// Zemine yakın renkse yazı için diğer rengi (o da yakınsa siyah/beyaz) seç.
Color _contrast(Color want, Color bg, Color alt) {
  double d(Color a, Color b) => (a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs();
  if (d(want, bg) > 0.6) return want;
  if (d(alt, bg) > 0.6) return alt;
  return bg.computeLuminance() > 0.4 ? const Color(0xFF111114) : Colors.white;
}

/// Aracın üstüne sponsor yazısı (yeterince büyükse).
void _sponsorText(Canvas c, double cx, double cy, double u, double w, String txt, Color col, {double rot = 0, Color? plate}) {
  final fs = u * 1.15;
  if (fs < 2.6 || txt.isEmpty) return;
  final tp = TextPainter(
    text: TextSpan(text: txt, style: TextStyle(fontFamily: AppFonts.family, fontSize: fs, height: 1, fontWeight: FontWeight.w900, color: col)),
    textDirection: TextDirection.ltr,
  )..layout();
  c.save();
  c.translate(cx, cy);
  if (rot != 0) c.rotate(rot);
  final sc = min(1.0, w * u / tp.width);
  c.scale(sc, sc);
  // Şeritli kaputta yazı şeridin üstünde, gövde renginde küçük bir plaka içinde.
  if (plate != null) {
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: tp.width + fs * 0.7, height: tp.height + fs * 0.4), Radius.circular(fs * 0.25)),
      Paint()..color = plate,
    );
  }
  tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
  c.restore();
}

/// Üstten (burun yukarı) araç: F1, motosiklet, ralli veya klasik (50-60'lar).
/// Boyası, numarası, kaskı ve sponsor yazısı sürücüye göre: [VehicleLook].
void paintTopVehicle(Canvas c, double cx, double cy, double u, VehicleLook v) {
  switch (v.type) {
    case VehicleKind.moto:
      return _paintTopMoto(c, cx, cy, u, v);
    case VehicleKind.classic:
      return _paintTopClassic(c, cx, cy, u, v);
    case VehicleKind.road:
    case VehicleKind.rally:
    case VehicleKind.craft:
      return paintVehicleTop(c, cx, cy, u, v);
    case VehicleKind.f1:
      break;
  }
  final body = Paint()..color = v.body;
  final acc = Paint()..color = v.accent;
  final dark = Paint()..color = const Color(0xFF111114);
  // gölge
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx + u * 0.5, cy + u * 0.6), width: u * 8, height: u * 15), Radius.circular(u * 2)), Paint()..color = const Color(0x40000000));
  // tekerlekler
  _tyre(c, cx - u * 4.6, cy - u * 5.6, u * 1.9, u * 3);
  _tyre(c, cx + u * 2.7, cy - u * 5.6, u * 1.9, u * 3);
  _tyre(c, cx - u * 4.9, cy + u * 2.4, u * 2.2, u * 3.4);
  _tyre(c, cx + u * 2.7, cy + u * 2.4, u * 2.2, u * 3.4);
  // süspansiyon kolları
  final arm = Paint()..color = const Color(0xFF2A2A30)..strokeWidth = u * 0.3;
  c.drawLine(Offset(cx - u * 0.6, cy - u * 4.4), Offset(cx - u * 2.8, cy - u * 4.1), arm);
  c.drawLine(Offset(cx + u * 0.6, cy - u * 4.4), Offset(cx + u * 2.8, cy - u * 4.1), arm);
  c.drawLine(Offset(cx - u * 1.5, cy + u * 3.8), Offset(cx - u * 2.8, cy + u * 4.0), arm);
  c.drawLine(Offset(cx + u * 1.5, cy + u * 3.8), Offset(cx + u * 2.8, cy + u * 4.0), arm);
  // ön kanat (uç plakalı, iki kat)
  c.drawPath(_poly(cx, cy, u, [0, -8.6, 4.4, -8.3, 4.6, -7.2, 0, -7.6]), acc);
  c.drawPath(_poly(cx, cy, u, [1.2, -7.6, 4.2, -7.1, 4.2, -6.7, 1.2, -7.0]), body);
  c.px(cx - u * 4.7, cy - u * 8.4, u * 0.4, u * 1.6, const Color(0xFF111114));
  c.px(cx + u * 4.3, cy - u * 8.4, u * 0.4, u * 1.6, const Color(0xFF111114));
  // gövde: sivri burun, kokpit, yan kutular, motor kapağı
  c.drawPath(_poly(cx, cy, u, [0.35, -8.4, 0.75, -6.5, 1.1, -3.6, 1.4, -1.8, 2.7, -1.2, 2.9, 2.4, 1.8, 3.6, 1.1, 5.2, 0.8, 6.0]), body);
  // yan kutu girişleri
  c.drawPath(_poly(cx, cy, u, [1.5, -1.6, 2.6, -1.2, 2.6, -0.8, 1.5, -1.1], mirror: false), dark);
  c.drawPath(_poly(cx, cy, u, [-1.5, -1.6, -2.6, -1.2, -2.6, -0.8, -1.5, -1.1], mirror: false), dark);
  // aksan şeritleri
  c.drawPath(_poly(cx, cy, u, [0.35, -8.4, 0.55, -6.6, 0.25, -6.6], mirror: true), acc);
  c.drawPath(_poly(cx, cy, u, [2.7, 0.2, 2.9, 2.2, 2.2, 2.9, 2.2, 0.2], mirror: false), acc);
  c.drawPath(_poly(cx, cy, u, [-2.7, 0.2, -2.9, 2.2, -2.2, 2.9, -2.2, 0.2], mirror: false), acc);
  c.px(cx - u * 0.25, cy + u * 0.5, u * 0.5, u * 5, v.accent); // köpekbalığı yüzgeci
  // kokpit, kask, halo
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx - u * 0.85, cy - u * 2.9, u * 1.7, u * 3.0), Radius.circular(u * 0.6)), dark);
  c.drawCircle(Offset(cx, cy - u * 1.2), u * 0.9, Paint()..color = v.helmet);
  c.px(cx - u * 0.85, cy - u * 1.55, u * 1.7, u * 0.35, v.helmetStripe);
  final halo = Paint()..color = const Color(0xFF222228)..style = PaintingStyle.stroke..strokeWidth = u * 0.35;
  c.drawArc(Rect.fromCenter(center: Offset(cx, cy - u * 1.6), width: u * 2.1, height: u * 2.6), pi, pi, false, halo);
  c.drawLine(Offset(cx, cy - u * 2.9), Offset(cx, cy - u * 3.6), halo);
  // arka kanat (uç plakalı) + DRS
  c.drawPath(_poly(cx, cy, u, [0, 6.0, 3.6, 6.0, 3.8, 7.8, 0, 7.8]), acc);
  c.px(cx - u * 3.9, cy + u * 5.7, u * 0.45, u * 2.3, const Color(0xFF111114));
  c.px(cx + u * 3.45, cy + u * 5.7, u * 0.45, u * 2.3, const Color(0xFF111114));
  _sponsorText(c, cx, cy + u * 6.9, u, 6.4, v.sponsor, _contrast(v.sponsorColor, v.accent, v.body));
  // yan kutularda sponsor (dikey)
  _sponsorText(c, cx - u * 2.05, cy + u * 1.0, u * 0.8, 3.6, v.sponsor, v.sponsorColor, rot: -pi / 2);
  _sponsorText(c, cx + u * 2.05, cy + u * 1.0, u * 0.8, 3.6, v.sponsor, v.sponsorColor, rot: pi / 2);
  _paintVehicleNumber(c, cx, cy - u * 5.0, u * 1.4, v);
}

/// Klasik 50-60'lar yarış arabası: puro gövde, açık tekerler, yuvarlak numara dairesi.
void _paintTopClassic(Canvas c, double cx, double cy, double u, VehicleLook v) {
  c.drawOval(Rect.fromCenter(center: Offset(cx + u * 0.5, cy + u * 0.6), width: u * 7.5, height: u * 15), Paint()..color = const Color(0x40000000));
  _tyre(c, cx - u * 4.0, cy - u * 5.4, u * 1.6, u * 3.0);
  _tyre(c, cx + u * 2.4, cy - u * 5.4, u * 1.6, u * 3.0);
  _tyre(c, cx - u * 4.1, cy + u * 2.4, u * 1.8, u * 3.2);
  _tyre(c, cx + u * 2.3, cy + u * 2.4, u * 1.8, u * 3.2);
  c.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: u * 4.4, height: u * 15), Paint()..color = v.body);
  c.drawOval(Rect.fromCenter(center: Offset(cx, cy - u * 7.0), width: u * 2.4, height: u * 1.0), Paint()..color = const Color(0xFF111114)); // ızgara
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx - u * 1.0, cy - u * 0.6, u * 2.0, u * 2.6), Radius.circular(u * 0.8)), Paint()..color = const Color(0xFF2A1A12));
  c.drawCircle(Offset(cx, cy + u * 0.4), u * 0.9, Paint()..color = v.helmet);
  c.px(cx - u * 1.1, cy - u * 1.2, u * 2.2, u * 0.4, const Color(0xFFB8D4E8)); // ön cam
  c.drawCircle(Offset(cx, cy - u * 3.6), u * 1.4, Paint()..color = v.accent);
  _paintVehicleNumber(c, cx, cy - u * 3.6, u * 1.7, VehicleLook(body: v.body, accent: v.accent, number: v.number, numberColor: const Color(0xFF111114)));
}

/// Üstten motosiklet: ince gövde, kaporta, ön/arka teker, sürücünün sırtı ve kaskı.
void _paintTopMoto(Canvas c, double cx, double cy, double u, VehicleLook v) {
  c.drawOval(Rect.fromCenter(center: Offset(cx + u * 0.4, cy + u * 0.5), width: u * 4, height: u * 15), Paint()..color = const Color(0x40000000));
  _tyre(c, cx - u * 0.7, cy - u * 7.6, u * 1.4, u * 3);
  _tyre(c, cx - u * 0.85, cy + u * 4, u * 1.7, u * 3.6);
  c.drawPath(_poly(cx, cy, u, [0.4, -6.4, 1.6, -4.8, 1.9, -1.0, 1.4, 3.5, 0.6, 5.2]), Paint()..color = v.body);
  c.drawPath(_poly(cx, cy, u, [1.2, -5.0, 1.7, -3.2, 0.9, -3.4, 0.5, -5.6]), Paint()..color = const Color(0xFF2A3A4C)); // ön cam
  c.px(cx - u * 2.6, cy - u * 4.0, u * 5.2, u * 0.5, const Color(0xFF8A8F99)); // gidon
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx - u * 1.8, cy - u * 2.4, u * 3.6, u * 4.6), Radius.circular(u * 1.2)), Paint()..color = v.accent); // sürücünün sırtı
  c.drawCircle(Offset(cx, cy - u * 2.8), u * 1.3, Paint()..color = v.helmet);
  c.px(cx - u * 1.2, cy - u * 3.2, u * 2.4, u * 0.5, v.helmetStripe);
  _sponsorText(c, cx, cy + u * 0.2, u * 0.8, 3.2, v.sponsor, v.sponsorColor);
  _paintVehicleNumber(c, cx, cy + u * 3.6, u * 1.8, v);
}

void _paintVehicleNumber(Canvas c, double cx, double cy, double size, VehicleLook v) {
  if (v.number == null) return;
  final tp = TextPainter(
    text: TextSpan(text: '${v.number}', style: TextStyle(fontFamily: AppFonts.family, fontSize: size, height: 1, fontWeight: FontWeight.w900, color: v.numberColor)),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(c, Offset(cx - tp.width / 2, cy - tp.height / 2));
}



