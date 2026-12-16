import '../l10n/lang.dart';
import 'dart:math';

import 'package:flutter/material.dart';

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

/// Yol arabası gövde tipi.
enum RoadShape { sport, suv, sedan, hatch, round, luxury, fins, roadster }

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
    this.shape = RoadShape.sedan,
    this.stripe = false,
    this.feats = const {},
  });
  final RoadShape shape;
  final bool stripe;
  /// Modele özgü ayrıntılar: mid, longhood, twotone, whiteroof, spare, round,
  /// glassroof, kidney, scoop, boxy, wing, quad, hips, lightbar, grille, chrome.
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
    'ayrton senna': VehicleLook(body: _w, accent: _r, helmet: _y, helmetStripe: Color(0xFF1C8A3A), number: 12, numberColor: _r, sponsor: 'EmuMini', sponsorColor: _r),
    'michael schumacher': VehicleLook(body: _r, accent: _w, helmet: _r, helmetStripe: _w, number: 1, sponsor: 'EmuAstro'),
    'max verstappen': VehicleLook(body: Color(0xFF1B2A6B), accent: _r, helmet: _y, helmetStripe: Color(0xFFFF7A1A), number: 1, sponsor: 'EmuGider', sponsorColor: _y),
    'sebastian vettel': VehicleLook(body: Color(0xFF1B2A6B), accent: _y, helmet: _w, helmetStripe: _r, number: 5, sponsor: 'EmuEzan', sponsorColor: _y),
    'charles leclerc': VehicleLook(body: _r, accent: _k, helmet: _w, helmetStripe: _r, number: 16, sponsor: 'EmuProm'),
    'lando norris': VehicleLook(body: Color(0xFFFF8A1E), accent: Color(0xFF2B6FD6), helmet: Color(0xFFE8E21C), helmetStripe: Color(0xFF3CF07A), number: 4, numberColor: _k, sponsor: 'EmuKim', sponsorColor: _k),
    'fernando alonso': VehicleLook(body: Color(0xFF1F4FD1), accent: _y, helmet: Color(0xFF1F4FD1), helmetStripe: _r, number: 14, sponsor: 'EmuYuva', sponsorColor: _y),
    'mika häkkinen': VehicleLook(body: Color(0xFFBFC5CE), accent: _r, helmet: _w, helmetStripe: Color(0xFF1F4FD1), number: 1, numberColor: _k, sponsor: 'EmuMakro', sponsorColor: _r),
    'kimi räikkönen': VehicleLook(body: _r, accent: _w, helmet: _w, helmetStripe: _k, number: 7, sponsor: 'EmuFit'),
    'alain prost': VehicleLook(body: _w, accent: _r, helmet: Color(0xFF1F4FD1), helmetStripe: _w, number: 2, numberColor: _r, sponsor: 'EmuMini', sponsorColor: _r),
    'niki lauda': VehicleLook(body: _r, accent: _w, helmet: _r, helmetStripe: _w, number: 12, sponsor: 'EmuAstro'),
    'nigel mansell': VehicleLook(body: Color(0xFF1B3B8F), accent: _y, helmet: Color(0xFF1B3B8F), helmetStripe: _r, number: 5, numberColor: _r, sponsor: 'EmuGider', sponsorColor: _y),
    'juan manuel fangio': VehicleLook(body: Color(0xFFC0182A), accent: Color(0xFFE8E0C8), helmet: Color(0xFFE8E0C8), helmetStripe: _k, number: 2, kind: VehicleKind.classic),
    'jim clark': VehicleLook(body: Color(0xFF1E6B3A), accent: _y, helmet: Color(0xFF1B2A6B), helmetStripe: _w, number: 1, kind: VehicleKind.classic),
    'jackie stewart': VehicleLook(body: Color(0xFF1F4FD1), accent: _w, helmet: _w, helmetStripe: Color(0xFFC0182A), number: 2, kind: VehicleKind.classic),
    'sébastien loeb': VehicleLook(body: _r, accent: Color(0xFF1B2A6B), helmet: _w, helmetStripe: Color(0xFF1F4FD1), number: 1, kind: VehicleKind.rally, sponsor: 'EmuYuva', sponsorColor: _y),
    'marc márquez': VehicleLook(body: Color(0xFFFF7A1A), accent: _r, helmet: _r, helmetStripe: _k, number: 93, moto: true, sponsor: 'EmuFit'),
    'giacomo agostini': VehicleLook(body: _r, accent: Color(0xFFC9CED6), helmet: _w, helmetStripe: _r, number: 1, moto: true),
    'kenan sofuoğlu': VehicleLook(body: Color(0xFF2FA84F), accent: _k, helmet: _r, helmetStripe: _w, number: 54, moto: true, sponsor: 'EmuKim'),
    'toprak razgatlıoğlu': VehicleLook(body: Color(0xFF1F4FD1), accent: _w, helmet: _r, helmetStripe: _w, number: 54, moto: true, sponsor: 'EmuEzan'),
    'valentino rossi': VehicleLook(body: Color(0xFFE8E21C), accent: Color(0xFF1F4FD1), helmet: Color(0xFFE8E21C), helmetStripe: Color(0xFF1F9D55), number: 46, numberColor: Color(0xFF1F4FD1), moto: true, sponsor: 'EmuGider', sponsorColor: Color(0xFF1F4FD1)),
  };


  /// Garaj ve klasik araba kategorilerinin gerçek gövde tipi, rengi ve markası.
  static const _road = <String, (RoadShape, Color, String, bool)>{
    'bugatti chiron': (RoadShape.sport, Color(0xFF1F3F8F), 'BUGATTI', false),
    'ferrari sf90 stradale': (RoadShape.sport, Color(0xFFD7141A), 'FERRARI', false),
    'lamborghini revuelto': (RoadShape.sport, Color(0xFF8BC424), 'LAMBO', false),
    'porsche 911 turbo s': (RoadShape.sport, Color(0xFFB8BEC6), 'PORSCHE', false),
    'mclaren 720s': (RoadShape.sport, Color(0xFFFF7A00), 'McLAREN', false),
    'rolls-royce phantom': (RoadShape.luxury, Color(0xFF1C1C24), 'ROLLS', false),
    'mercedes-amg g 63': (RoadShape.suv, Color(0xFF2A2C30), 'AMG', false),
    'range rover': (RoadShape.suv, Color(0xFF3B4A3F), 'RANGE', false),
    'tesla model s plaid': (RoadShape.sedan, Color(0xFFF0F0F2), 'TESLA', false),
    'toyota land cruiser': (RoadShape.suv, Color(0xFFE6E2D8), 'TOYOTA', false),
    'ford mustang gt': (RoadShape.sport, Color(0xFF1E4FC8), 'MUSTANG', true),
    'chevrolet corvette z06': (RoadShape.sport, Color(0xFFE8C21C), 'VETTE', false),
    'audi r8': (RoadShape.sport, Color(0xFF2B2B30), 'AUDI', false),
    'bmw m3': (RoadShape.sedan, Color(0xFF2E6FD8), 'BMW', false),
    'toyota gr supra': (RoadShape.sport, Color(0xFFD7262E), 'SUPRA', false),
    'nissan gt-r': (RoadShape.sport, Color(0xFFC9CED6), 'GT-R', false),
    'volkswagen golf gti': (RoadShape.hatch, Color(0xFFD7262E), 'GTI', false),
    'mazda mx-5': (RoadShape.roadster, Color(0xFFB0122A), 'MAZDA', false),
    'porsche taycan': (RoadShape.sedan, Color(0xFF6A8FB0), 'TAYCAN', false),
    'togg t10x': (RoadShape.suv, Color(0xFF1F7FA8), 'TOGG', false),
    'aston martin db12': (RoadShape.sport, Color(0xFF1F5A3E), 'ASTON', false),
    'jeep wrangler rubicon': (RoadShape.suv, Color(0xFFE8B01C), 'JEEP', false),
    'ford model t': (RoadShape.roadster, Color(0xFF151518), 'FORD', false),
    'volkswagen beetle': (RoadShape.round, Color(0xFF6FA8DC), 'VW', false),
    'mini cooper (klasik)': (RoadShape.round, Color(0xFF1E5E3A), 'MINI', true),
    'jaguar e-type': (RoadShape.fins, Color(0xFF1E5A3A), 'JAGUAR', false),
    'mercedes-benz 300 sl': (RoadShape.sport, Color(0xFFC9CED6), 'BENZ', false),
    'ferrari 250 gto': (RoadShape.sport, Color(0xFFC8141A), 'FERRARI', false),
    'porsche 911 (1964)': (RoadShape.round, Color(0xFFE8E0C8), 'PORSCHE', false),
    'chevrolet bel air (1957)': (RoadShape.fins, Color(0xFF5FC8C0), 'CHEVY', false),
    'ford mustang (1965)': (RoadShape.sport, Color(0xFFD7262E), 'MUSTANG', true),
    'cadillac eldorado (1959)': (RoadShape.fins, Color(0xFFF2A8C0), 'CADDY', false),
    'citroën ds': (RoadShape.luxury, Color(0xFF2A3A5C), 'CITROËN', false),
    'fiat 500 (1957)': (RoadShape.round, Color(0xFFF2E6C8), 'FIAT', false),
    'lamborghini miura': (RoadShape.sport, Color(0xFFFF8A1E), 'MIURA', false),
    'aston martin db5': (RoadShape.fins, Color(0xFFB8BEC6), 'ASTON', false),
    'anadol': (RoadShape.sedan, Color(0xFFE8B01C), 'ANADOL', false),
    'devrim': (RoadShape.fins, Color(0xFF151518), 'DEVRİM', false),
    'tofaş murat 131 "şahin"': (RoadShape.sedan, Color(0xFFF4F4F4), 'ŞAHİN', false),
    'shelby cobra': (RoadShape.roadster, Color(0xFF1E4FC8), 'COBRA', true),
    'toyota 2000gt': (RoadShape.sport, Color(0xFFF4F4F4), 'TOYOTA', false),
    'lancia stratos': (RoadShape.hatch, Color(0xFF1F7FC8), 'STRATOS', true),
    'delorean dmc-12': (RoadShape.sport, Color(0xFFB8BEC6), 'DMC', false),
    'land rover series i': (RoadShape.suv, Color(0xFF6B7A4A), 'LAND', false),
  };


  static const _roadFeat = <String, Set<String>>{
    'bugatti chiron': {'mid', 'twotone', 'quad', 'hips'},
    'ferrari sf90 stradale': {'mid', 'quad', 'hips'},
    'lamborghini revuelto': {'mid', 'boxy', 'wing', 'hips'},
    'porsche 911 turbo s': {'round', 'hips', 'wing', 'lightbar'},
    'mclaren 720s': {'mid', 'hips'},
    'rolls-royce phantom': {'grille', 'longhood', 'twotone'},
    'mercedes-amg g 63': {'boxy', 'spare', 'round'},
    'range rover': {'boxy', 'lightbar'},
    'tesla model s plaid': {'glassroof'},
    'toyota land cruiser': {'boxy'},
    'ford mustang gt': {'longhood', 'scoop'},
    'chevrolet corvette z06': {'longhood', 'quad', 'wing'},
    'audi r8': {'mid', 'hips'},
    'bmw m3': {'kidney', 'scoop'},
    'toyota gr supra': {'longhood', 'hips'},
    'nissan gt-r': {'quad', 'wing', 'scoop'},
    'volkswagen golf gti': {},
    'mazda mx-5': {'longhood'},
    'porsche taycan': {'glassroof', 'lightbar', 'hips'},
    'togg t10x': {'lightbar', 'glassroof'},
    'aston martin db12': {'longhood', 'hips', 'grille'},
    'jeep wrangler rubicon': {'boxy', 'spare', 'round'},
    'ford model t': {'boxy', 'round', 'chrome'},
    'volkswagen beetle': {'round', 'chrome'},
    'mini cooper (klasik)': {'round', 'whiteroof', 'chrome'},
    'jaguar e-type': {'longhood', 'round', 'chrome'},
    'mercedes-benz 300 sl': {'longhood', 'round', 'chrome'},
    'ferrari 250 gto': {'longhood', 'round'},
    'porsche 911 (1964)': {'round', 'chrome'},
    'chevrolet bel air (1957)': {'grille', 'chrome', 'twotone'},
    'ford mustang (1965)': {'longhood', 'chrome'},
    'cadillac eldorado (1959)': {'grille', 'chrome', 'whiteroof'},
    'citroën ds': {'chrome', 'whiteroof'},
    'fiat 500 (1957)': {'round', 'chrome'},
    'lamborghini miura': {'mid', 'round'},
    'aston martin db5': {'longhood', 'chrome', 'grille'},
    'anadol': {'chrome'},
    'devrim': {'chrome', 'grille'},
    'tofaş murat 131 "şahin"': {'boxy', 'chrome'},
    'shelby cobra': {'longhood', 'round', 'chrome'},
    'toyota 2000gt': {'longhood', 'round'},
    'lancia stratos': {'mid', 'wing'},
    'delorean dmc-12': {'mid', 'boxy'},
    'land rover series i': {'boxy', 'spare', 'round'},
  };

  static VehicleLook of(SportAthlete a) => forName(a.name, a.color);

  /// Bilinen pilotların gerçek renkleri ve araçları; diğerleri takım renginde.
  static VehicleLook forName(String name, Color color) {
    final k = _known[name.toLowerCase()];
    if (k != null) return k;
    final r = _road[name.toLowerCase()];
    if (r != null) {
      final (shape, body, brand, stripe) = r;
      final acc = Color.lerp(body, Colors.black, 0.45)!;
      return VehicleLook(body: body, accent: acc, kind: VehicleKind.road, shape: shape, sponsor: brand, sponsorColor: body.computeLuminance() > 0.45 ? const Color(0xFF111114) : Colors.white, stripe: stripe, feats: _roadFeat[name.toLowerCase()] ?? const {});
    }
    final off = _offroad(name.toLowerCase(), color);
    if (off != null) return off;
    final dark = Color.lerp(color, Colors.black, 0.4)!;
    return VehicleLook(body: color, accent: dark, number: 2 + name.hashCode.abs() % 97);
  }
}

/// Her yola uygun araçlar: iki tekerlilere motosiklet, diğerlerine arazi kasası.
VehicleLook? _offroad(String n, Color team) {
  const two = ['motosiklet', 'atv', 'bisiklet', 'kızak', 'deve'];
  // Kara aracı olmayanlar: üstten kendi biçimleriyle (tekne, yelken, helikopter…).
  const craft = <String, (Color, String)>{
    'sürat teknesi': (Color(0xFFF4F4F4), 'boat'),
    'yelkenli': (Color(0xFFF4F4F4), 'sail'),
    'helikopter': (Color(0xFFD7262E), 'heli'),
    'deniz uçağı': (Color(0xFFF2C21C), 'plane'),
    'denizaltı': (Color(0xFFF2C21C), 'sub'),
    'balon': (Color(0xFFE24A2A), 'balloon'),
    'hovercraft': (Color(0xFF1F6FD1), 'hover'),
    'kano': (Color(0xFFE0782A), 'kano'),
  };
  for (final e in craft.entries) {
    if (n.contains(e.key)) {
      final (body, kind) = e.value;
      return VehicleLook(body: body, accent: team, kind: VehicleKind.craft, feats: {kind}, sponsor: 'EMU');
    }
  }
  const table = <String, (Color, String, Set<String>)>{
    'land cruiser': (Color(0xFFE8E4DA), 'TOYOTA', {'boxy', 'spare'}),
    'wrangler': (Color(0xFF2F6B3A), 'JEEP', {'boxy', 'spare', 'round'}),
    'unimog': (Color(0xFFE0A21C), 'UNIMOG', {'boxy'}),
    'paletli': (Color(0xFFD7262E), 'SNOW', {'boxy'}),
    'hovercraft': (Color(0xFF1F6FD1), 'HOVER', {'round'}),
    'amfibi': (Color(0xFF6E7A3A), 'AMFİBİ', {'boxy'}),
    'tekne': (Color(0xFFF4F4F4), 'SPEED', {}),
    'yelkenli': (Color(0xFFF4F4F4), 'SAİL', {}),
    'helikopter': (Color(0xFFD7262E), 'HELİ', {'round'}),
    'deniz uçağı': (Color(0xFFF2C21C), 'AİR', {}),
    'karavan': (Color(0xFFDCD3BE), 'CAMP', {'boxy', 'spare'}),
    'denizaltı': (Color(0xFFF2C21C), 'SUB', {'round'}),
    'balon': (Color(0xFFE24A2A), 'BALON', {'round'}),
    'monster': (Color(0xFF7A2BD1), 'MONSTER', {'boxy'}),
    'pickup': (Color(0xFF8A1C1C), 'PICKUP', {'boxy'}),
  };
  if (two.any(n.contains)) {
    return VehicleLook(body: team, accent: Color.lerp(team, Colors.black, 0.45)!, kind: VehicleKind.moto, number: 2 + n.hashCode.abs() % 97);
  }
  for (final e in table.entries) {
    if (n.contains(e.key)) {
      final (body, brand, feats) = e.value;
      return VehicleLook(
        body: body,
        accent: Color.lerp(body, Colors.black, 0.45)!,
        kind: VehicleKind.road,
        shape: RoadShape.suv,
        sponsor: brand,
        sponsorColor: body.computeLuminance() > 0.45 ? const Color(0xFF111114) : Colors.white,
        feats: feats,
      );
    }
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
    case VehicleKind.rally:
      return _paintTopRally(c, cx, cy, u, v);
    case VehicleKind.classic:
      return _paintTopClassic(c, cx, cy, u, v);
    case VehicleKind.road:
      return _paintTopRoad(c, cx, cy, u, v);
    case VehicleKind.craft:
      return _paintTopCraft(c, cx, cy, u, v);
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

/// Ralli arabası: kapalı kasa, cam, tavan, tavan kepçesi, çamurluk ve spoiler.
void _paintTopRally(Canvas c, double cx, double cy, double u, VehicleLook v) {
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx + u * 0.5, cy + u * 0.6), width: u * 8, height: u * 15), Radius.circular(u * 2)), Paint()..color = const Color(0x40000000));
  _tyre(c, cx - u * 3.9, cy - u * 5.4, u * 1.4, u * 2.8);
  _tyre(c, cx + u * 2.5, cy - u * 5.4, u * 1.4, u * 2.8);
  _tyre(c, cx - u * 3.9, cy + u * 2.6, u * 1.4, u * 2.8);
  _tyre(c, cx + u * 2.5, cy + u * 2.6, u * 1.4, u * 2.8);
  final body = Paint()..color = v.body;
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy), width: u * 6.4, height: u * 14), Radius.circular(u * 1.6)), body);
  c.drawPath(_poly(cx, cy, u, [3.2, -2.0, 3.2, 1.0, 2.6, 1.0, 2.6, -2.0]), Paint()..color = v.accent);
  final glass = Paint()..color = const Color(0xFF2A3A4C);
  c.drawPath(_poly(cx, cy, u, [2.2, -3.6, 2.6, -1.6, 0, -1.6, 0, -3.9]), glass); // ön cam
  c.drawPath(_poly(cx, cy, u, [2.4, 3.2, 2.1, 4.6, 0, 4.7, 0, 3.2]), glass); // arka cam
  c.drawRect(Rect.fromLTRB(cx - u * 2.4, cy - u * 1.6, cx + u * 2.4, cy + u * 3.2), Paint()..color = Color.lerp(v.body, Colors.white, 0.12)!);
  c.px(cx - u * 0.6, cy - u * 1.2, u * 1.2, u * 1.1, v.accent); // tavan kepçesi
  c.px(cx - u * 3.3, cy + u * 6.2, u * 6.6, u * 1.1, v.accent); // spoiler
  c.px(cx - u * 2.6, cy - u * 6.9, u * 1.2, u * 0.6, const Color(0xFFFFF4B0)); // farlar
  c.px(cx + u * 1.4, cy - u * 6.9, u * 1.2, u * 0.6, const Color(0xFFFFF4B0));
  _sponsorText(c, cx, cy - u * 5.0, u, 5.2, v.sponsor, _contrast(v.sponsorColor, v.body, v.accent));
  _paintVehicleNumber(c, cx, cy + u * 1.0, u * 1.8, v);
}

/// Üstten yol arabası: kavisli gövde (çamurluk şişkinlikleri, bel), gölgeli boya,
/// cam ve tavan oranları gövde tipine ve motor yerleşimine göre; modele özgü
/// ayrıntılar ([VehicleLook.feats]) ve kaputta marka.
void _paintTopRoad(Canvas c, double cx, double cy, double u, VehicleLook v) {
  final f = v.feats;
  bool has(String k) => f.contains(k);
  // ölçüler (birim): boy, ön/ön çamurluk/bel/arka çamurluk/arka genişlik, köşe
  var (l, wn, wfa, wm, wra, wt, rc) = switch (v.shape) {
    RoadShape.sport => (14.0, 5.0, 6.4, 5.9, 6.8, 5.6, 1.6),
    RoadShape.suv => (14.0, 6.4, 6.9, 6.8, 6.9, 6.5, 0.9),
    RoadShape.sedan => (14.6, 5.6, 6.4, 6.2, 6.4, 6.0, 1.3),
    RoadShape.hatch => (12.0, 5.6, 6.3, 6.1, 6.4, 6.0, 1.2),
    RoadShape.round => (11.6, 4.2, 6.2, 5.2, 6.4, 4.8, 2.4),
    RoadShape.luxury => (16.0, 6.0, 6.7, 6.6, 6.7, 6.3, 1.2),
    RoadShape.fins => (15.6, 5.8, 6.6, 6.3, 6.9, 6.6, 1.4),
    RoadShape.roadster => (12.8, 4.6, 6.0, 5.2, 6.2, 5.2, 1.8),
  };
  if (has('hips')) wra += 0.5;
  if (has('boxy')) {
    rc *= 0.5;
    wn = max(wn, wm - 0.4);
  }
  final top = cy - u * l / 2, bot = cy + u * l / 2;
  double y(double t) => top + u * l * t; // 0 burun, 1 kuyruk
  // tekerlekler
  final tw = u * 1.15, th = u * 2.5;
  for (final (side, t, hw) in [(-1.0, 0.2, wfa), (1.0, 0.2, wfa), (-1.0, 0.79, wra), (1.0, 0.79, wra)]) {
    final x = cx + side * u * (hw / 2 - 0.25) - (side < 0 ? tw * 0.5 : tw * 0.5);
    _tyre(c, x, y(t) - th / 2, tw, th);
  }
  // gövde yolu (simetrik, kavisli)
  Path bodyPath() {
    final pts = <Offset>[
      Offset(0, 0), Offset(wn / 2 - rc * 0.4, 0.0), Offset(wn / 2, rc / l * 0.9),
      Offset(wfa / 2, 0.2), Offset(wm / 2, 0.5), Offset(wra / 2, 0.79),
      Offset(wt / 2, 1 - rc / l * 0.9), Offset(wt / 2 - rc * 0.4, 1.0), Offset(0, 1.0),
    ];
    final right = [for (final p in pts) Offset(cx + p.dx * u, y(p.dy))];
    final left = [for (final p in pts.reversed) Offset(cx - p.dx * u, y(p.dy))];
    final all = [...right, ...left.skip(1)];
    final path = Path()..moveTo(all.first.dx, all.first.dy);
    for (var i = 1; i < all.length; i++) {
      final m = Offset((all[i - 1].dx + all[i].dx) / 2, (all[i - 1].dy + all[i].dy) / 2);
      path.quadraticBezierTo(all[i - 1].dx, all[i - 1].dy, m.dx, m.dy);
    }
    path.lineTo(all.last.dx, all.last.dy);
    return path..close();
  }

  final bp = bodyPath();
  c.drawPath(bp.shift(Offset(u * 0.5, u * 0.6)), Paint()..color = const Color(0x48000000));
  final hi = Color.lerp(v.body, Colors.white, 0.28)!, lo = Color.lerp(v.body, Colors.black, 0.35)!;
  final hw = u * max(wfa, wra) / 2;
  c.drawPath(bp, Paint()..shader = LinearGradient(colors: [lo, v.body, hi, v.body, lo], stops: const [0, 0.2, 0.5, 0.8, 1]).createShader(Rect.fromLTRB(cx - hw, top, cx + hw, bot)));
  if (has('twotone')) {
    // iki renk: yanlar/ön koyu (Bugatti C çizgisi, Rolls alt gövde)
    c.save();
    c.clipPath(bp);
    final dk = Paint()..color = Color.lerp(v.body, Colors.black, 0.6)!;
    c.drawRect(Rect.fromLTRB(cx - hw, top, cx - u * (wm / 2 - 1.0), bot), dk);
    c.drawRect(Rect.fromLTRB(cx + u * (wm / 2 - 1.0), top, cx + hw, bot), dk);
    c.restore();
  }
  // kabin konumu
  final mid = has('mid');
  final (cs, ce) = mid
      ? (0.30, 0.60)
      : has('longhood')
      ? (0.46, 0.80)
      : switch (v.shape) {
          RoadShape.suv => (0.26, 0.88),
          RoadShape.hatch => (0.32, 0.90),
          RoadShape.round => (0.30, 0.78),
          RoadShape.luxury => (0.36, 0.80),
          RoadShape.fins => (0.36, 0.72),
          RoadShape.roadster => (0.42, 0.72),
          _ => (0.34, 0.80),
        };
  final cwF = (wm - 1.3), cwR = (wm - (v.shape == RoadShape.suv ? 1.0 : 1.8));
  final glass = Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: const [Color(0xFF6C8AA4), Color(0xFF1E2A36)]).createShader(Rect.fromLTRB(cx - hw, y(cs), cx + hw, y(ce)));
  Path trap(double t0, double t1, double w0, double w1) => Path()
    ..moveTo(cx - u * w0 / 2, y(t0))
    ..lineTo(cx + u * w0 / 2, y(t0))
    ..lineTo(cx + u * w1 / 2, y(t1))
    ..lineTo(cx - u * w1 / 2, y(t1))
    ..close();
  final roofCol = has('whiteroof') ? const Color(0xFFF2F0EA) : Color.lerp(v.body, Colors.white, 0.08)!;
  if (v.shape == RoadShape.roadster) {
    c.drawPath(trap(cs, cs + 0.035, cwF - 0.6, cwF), glass);
    final seat = Paint()..color = const Color(0xFF3A2418);
    final sw = u * (cwF / 2 - 0.4);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx - u * 0.2 - sw, y(cs + 0.06), sw, y(ce) - y(cs + 0.06)), Radius.circular(u * 0.7)), seat);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx + u * 0.2, y(cs + 0.06), sw, y(ce) - y(cs + 0.06)), Radius.circular(u * 0.7)), seat);
    c.drawCircle(Offset(cx - u * 0.2 - sw / 2, y(cs + 0.12)), u * 0.75, Paint()..color = const Color(0xFF2A1E18));
  } else {
    final span = ce - cs;
    final fw = mid || v.shape == RoadShape.sport ? 0.34 : (v.shape == RoadShape.suv ? 0.14 : 0.24);
    final rw = v.shape == RoadShape.suv || v.shape == RoadShape.hatch ? 0.10 : 0.2;
    final t1 = cs + span * fw, t2 = ce - span * rw;
    c.drawPath(trap(cs, t1, cwF - 0.9, cwF), glass); // ön cam
    final roof = RRect.fromRectAndRadius(Rect.fromLTRB(cx - u * cwF / 2, y(t1), cx + u * cwF / 2, y(t2)), Radius.circular(u * (has('boxy') ? 0.2 : 0.8)));
    if (has('glassroof')) {
      c.drawRRect(roof, glass);
    } else {
      c.drawRRect(roof, Paint()..color = roofCol);
    }
    // yan camlar (tavanın kenarından görünen ince şerit)
    final side = Paint()..color = const Color(0xFF26333F);
    c.drawRect(Rect.fromLTRB(cx - u * (cwF / 2 + 0.35), y(t1), cx - u * cwF / 2, y(t2)), side);
    c.drawRect(Rect.fromLTRB(cx + u * cwF / 2, y(t1), cx + u * (cwF / 2 + 0.35), y(t2)), side);
    if (mid) {
      // motor kapağı: küçük arka cam + panjurlar
      c.drawPath(trap(t2, ce, cwF, cwR - 0.4), glass);
      final lv = Paint()..color = Color.lerp(v.body, Colors.black, 0.55)!;
      for (var i = 0; i < 4; i++) {
        final ty = y(ce + 0.04 + i * 0.035);
        c.drawRect(Rect.fromLTRB(cx - u * 1.5, ty, cx + u * 1.5, ty + u * 0.22), lv);
      }
      // yan hava girişleri
      final intake = Paint()..color = const Color(0xFF141417);
      c.drawPath(trap(0.52, 0.66, 0.0, 0.0)..reset()..addPolygon([Offset(cx - u * wm / 2, y(0.52)), Offset(cx - u * (wm / 2 - 0.8), y(0.56)), Offset(cx - u * (wra / 2 - 0.2), y(0.66))], true), intake);
      c.drawPath(Path()..addPolygon([Offset(cx + u * wm / 2, y(0.52)), Offset(cx + u * (wm / 2 - 0.8), y(0.56)), Offset(cx + u * (wra / 2 - 0.2), y(0.66))], true), intake);
    } else {
      c.drawPath(trap(t2, ce, cwF, cwR), glass); // arka cam
    }
  }
  // kaput çizgileri
  final crease = Paint()..color = Color.lerp(v.body, Colors.black, 0.22)!..strokeWidth = u * 0.12..style = PaintingStyle.stroke;
  c.drawLine(Offset(cx - u * (wn / 2 - 0.9), y(0.05)), Offset(cx - u * (cwF / 2 - 0.3), y(cs - 0.01)), crease);
  c.drawLine(Offset(cx + u * (wn / 2 - 0.9), y(0.05)), Offset(cx + u * (cwF / 2 - 0.3), y(cs - 0.01)), crease);
  if (has('scoop')) c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, y(cs * 0.6)), width: u * 1.6, height: u * 1.0), Radius.circular(u * 0.3)), Paint()..color = const Color(0xFF141417));
  if (v.stripe) {
    final sp = Paint()..color = v.body.computeLuminance() > 0.5 ? const Color(0xFF1A1A20) : Colors.white;
    c.save();
    c.clipPath(bp);
    c.drawRect(Rect.fromLTRB(cx - u * 1.2, top, cx - u * 0.45, bot), sp);
    c.drawRect(Rect.fromLTRB(cx + u * 0.45, top, cx + u * 1.2, bot), sp);
    c.restore();
  }
  // ön: farlar, ızgara
  final lamp = Paint()..color = const Color(0xFFFFF6C8);
  if (has('round')) {
    final r = u * 0.6;
    c.drawCircle(Offset(cx - u * (wn / 2 - 0.55), y(0.035) + r * 0.3), r, lamp);
    c.drawCircle(Offset(cx + u * (wn / 2 - 0.55), y(0.035) + r * 0.3), r, lamp);
  } else {
    c.drawPath(Path()..addPolygon([Offset(cx - u * (wn / 2 - 0.1), y(0.03)), Offset(cx - u * (wn / 2 - 1.7), y(0.02)), Offset(cx - u * (wn / 2 - 1.5), y(0.055)), Offset(cx - u * (wn / 2 - 0.2), y(0.06))], true), lamp);
    c.drawPath(Path()..addPolygon([Offset(cx + u * (wn / 2 - 0.1), y(0.03)), Offset(cx + u * (wn / 2 - 1.7), y(0.02)), Offset(cx + u * (wn / 2 - 1.5), y(0.055)), Offset(cx + u * (wn / 2 - 0.2), y(0.06))], true), lamp);
  }
  if (has('lightbar')) c.drawRect(Rect.fromLTRB(cx - u * (wn / 2 - 0.3), y(0.012), cx + u * (wn / 2 - 0.3), y(0.012) + u * 0.18), lamp);
  if (has('kidney')) {
    final k = Paint()..color = const Color(0xFF141417);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx - u * 0.95, y(0.005), u * 0.8, u * 0.45), Radius.circular(u * 0.2)), k);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx + u * 0.15, y(0.005), u * 0.8, u * 0.45), Radius.circular(u * 0.2)), k);
  }
  if (has('grille')) c.drawRect(Rect.fromLTRB(cx - u * 1.1, y(0.0), cx + u * 1.1, y(0.0) + u * 0.5), Paint()..color = const Color(0xFFD8DCE2));
  if (has('chrome')) {
    final ch = Paint()..color = const Color(0xFFD8DCE2);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(cx - u * (wn / 2 + 0.1), top - u * 0.25, cx + u * (wn / 2 + 0.1), top + u * 0.15), Radius.circular(u * 0.2)), ch);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(cx - u * (wt / 2 + 0.1), bot - u * 0.15, cx + u * (wt / 2 + 0.1), bot + u * 0.25), Radius.circular(u * 0.2)), ch);
  }
  // arka: stoplar
  final tail = Paint()..color = const Color(0xFFE0202A);
  if (has('quad')) {
    for (final dx in [-wt / 2 + 0.6, -wt / 2 + 1.5, wt / 2 - 1.5, wt / 2 - 0.6]) {
      c.drawCircle(Offset(cx + u * dx, bot - u * 0.45), u * 0.38, tail);
    }
  } else if (has('lightbar') || v.shape == RoadShape.sport) {
    c.drawRect(Rect.fromLTRB(cx - u * (wt / 2 - 0.5), bot - u * 0.55, cx + u * (wt / 2 - 0.5), bot - u * 0.3), tail);
  } else {
    c.drawRect(Rect.fromLTWH(cx - u * (wt / 2 - 0.3), bot - u * 0.7, u * 1.2, u * 0.45), tail);
    c.drawRect(Rect.fromLTWH(cx + u * (wt / 2 - 1.5), bot - u * 0.7, u * 1.2, u * 0.45), tail);
  }
  if (has('wing')) {
    final wg = Paint()..color = Color.lerp(v.body, Colors.black, 0.5)!;
    c.drawRect(Rect.fromLTRB(cx - u * (wt / 2 - 0.2), bot - u * 1.9, cx + u * (wt / 2 - 0.2), bot - u * 1.3), wg);
  }
  if (has('spare')) {
    c.drawCircle(Offset(cx, bot + u * 0.3), u * 1.3, Paint()..color = const Color(0xFF141417));
    c.drawCircle(Offset(cx, bot + u * 0.3), u * 0.6, Paint()..color = const Color(0xFF55585E));
  }
  // aynalar
  final mir = Paint()..color = Color.lerp(v.body, Colors.black, 0.3)!;
  final my = y(cs + 0.02);
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx - u * (wm / 2 + 0.6), my, u * 0.8, u * 0.5), Radius.circular(u * 0.2)), mir);
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx + u * (wm / 2 - 0.2), my, u * 0.8, u * 0.5), Radius.circular(u * 0.2)), mir);
  // marka kaputta
  _sponsorText(c, cx, y(cs * 0.5) + u * 0.2, u * 0.9, wn - 1.0, v.sponsor, v.sponsorColor, plate: v.stripe ? v.body : null);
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



/// Tekne, yelkenli, helikopter, deniz uçağı, denizaltı, balon, hovercraft,
/// kano: kuşbakışı, burnu yukarıda. [v.accent] takım rengi (şerit/işaret).
void _paintTopCraft(Canvas c, double cx, double cy, double u, VehicleLook v) {
  final kind = v.feats.first;
  final body = Paint()..color = v.body;
  final team = Paint()..color = v.accent;
  final dark = Paint()..color = const Color(0xFF15161A);
  final glass = Paint()..color = const Color(0xFF2A3A4C);
  final shadow = Paint()..color = const Color(0x40000000);
  Path hull(double w, double l) => Path()
    ..moveTo(cx, cy - l / 2)
    ..quadraticBezierTo(cx + w / 2, cy - l * 0.2, cx + w / 2, cy + l * 0.25)
    ..lineTo(cx + w * 0.42, cy + l / 2)
    ..lineTo(cx - w * 0.42, cy + l / 2)
    ..lineTo(cx - w / 2, cy + l * 0.25)
    ..quadraticBezierTo(cx - w / 2, cy - l * 0.2, cx, cy - l / 2)
    ..close();
  void wake(double w, double l) {
    final p = Paint()
      ..color = const Color(0x88FFFFFF)
      ..strokeWidth = u * 0.5
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(cx - w * 0.4, cy + l / 2), Offset(cx - w * 1.1, cy + l / 2 + u * 5), p);
    c.drawLine(Offset(cx + w * 0.4, cy + l / 2), Offset(cx + w * 1.1, cy + l / 2 + u * 5), p);
  }

  switch (kind) {
    case 'boat':
      wake(u * 6, u * 15);
      c.drawPath(hull(u * 6.6, u * 15).shift(Offset(u * 0.5, u * 0.6)), shadow);
      c.drawPath(hull(u * 6.6, u * 15), body);
      c.drawPath(hull(u * 6.6, u * 15), Paint()..color = v.accent..style = PaintingStyle.stroke..strokeWidth = u * 0.6);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy - u * 1.2), width: u * 4.4, height: u * 1.4), Radius.circular(u * 0.6)), glass);
      c.drawRect(Rect.fromCenter(center: Offset(cx, cy + u * 2.6), width: u * 4.6, height: u * 4), Paint()..color = const Color(0xFF8A6A48));
      c.drawRect(Rect.fromCenter(center: Offset(cx, cy + u * 6.8), width: u * 2.4, height: u * 1.2), dark); // motor
    case 'kano':
      wake(u * 3, u * 15);
      c.drawPath(hull(u * 3.2, u * 15), body);
      c.drawOval(Rect.fromCenter(center: Offset(cx, cy + u * 1), width: u * 1.8, height: u * 3), dark);
      c.drawCircle(Offset(cx, cy + u * 1), u * 0.9, team); // kürekçi
      c.drawLine(Offset(cx - u * 4.5, cy - u * 0.5), Offset(cx + u * 4.5, cy + u * 2.5), Paint()..color = const Color(0xFF6A4A2A)..strokeWidth = u * 0.4);
    case 'sail':
      wake(u * 5, u * 15);
      c.drawPath(hull(u * 5.6, u * 15), body);
      c.drawPath(hull(u * 5.6, u * 15), Paint()..color = v.accent..style = PaintingStyle.stroke..strokeWidth = u * 0.5);
      // yelken: direkten kıça doğru şişmiş üçgen
      final sail = Path()
        ..moveTo(cx, cy - u * 3)
        ..quadraticBezierTo(cx + u * 6, cy + u * 1, cx + u * 1.5, cy + u * 6)
        ..lineTo(cx, cy + u * 6)
        ..close();
      c.drawPath(sail.shift(Offset(u * 1.2, u * 1.2)), shadow);
      c.drawPath(sail, Paint()..color = const Color(0xFFF7F3E8));
      c.drawLine(Offset(cx, cy + u * 1.5), Offset(cx + u * 2.6, cy + u * 1.5), team..strokeWidth = u * 0.5);
      c.drawCircle(Offset(cx, cy - u * 3), u * 0.6, dark); // direk
    case 'heli':
      c.drawOval(Rect.fromCenter(center: Offset(cx + u * 2.5, cy + u * 3.5), width: u * 6, height: u * 9), shadow); // yerde gölge
      c.drawRect(Rect.fromCenter(center: Offset(cx, cy + u * 4.5), width: u * 1.2, height: u * 8), body); // kuyruk
      c.drawRect(Rect.fromCenter(center: Offset(cx, cy + u * 8.2), width: u * 3.6, height: u * 0.9), team); // kuyruk pervanesi
      c.drawOval(Rect.fromCenter(center: Offset(cx, cy - u * 1.5), width: u * 5.4, height: u * 8.4), body);
      c.drawOval(Rect.fromCenter(center: Offset(cx, cy - u * 3.6), width: u * 4, height: u * 3.4), glass);
      c.drawLine(Offset(cx - u * 3.3, cy - u * 3.5), Offset(cx - u * 3.3, cy + u * 1.5), dark..strokeWidth = u * 0.4); // kızaklar
      c.drawLine(Offset(cx + u * 3.3, cy - u * 3.5), Offset(cx + u * 3.3, cy + u * 1.5), dark);
      // dönen pervane: bulanık disk + iki pal
      c.drawCircle(Offset(cx, cy - u * 1.5), u * 7.5, Paint()..color = const Color(0x22FFFFFF));
      final blade = Paint()
        ..color = const Color(0xCC1A1A1E)
        ..strokeWidth = u * 0.6
        ..strokeCap = StrokeCap.round;
      c.drawLine(Offset(cx - u * 7, cy - u * 4), Offset(cx + u * 7, cy + u * 1), blade);
      c.drawLine(Offset(cx - u * 2.5, cy + u * 5), Offset(cx + u * 2.5, cy - u * 8), blade);
      c.drawCircle(Offset(cx, cy - u * 1.5), u * 0.8, dark);
    case 'plane':
      c.drawRect(Rect.fromCenter(center: Offset(cx + u * 2, cy + u * 3), width: u * 13, height: u * 2.2), shadow);
      for (final sd in [-1.0, 1.0]) {
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx + sd * u * 2.6, cy + u * 0.5), width: u * 1.1, height: u * 9), Radius.circular(u * 0.5)), Paint()..color = const Color(0xFFE6E6E6)); // şamandıra
      }
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy - u * 1.6), width: u * 15, height: u * 2.2), Radius.circular(u * 0.6)), body); // kanat
      c.drawRect(Rect.fromCenter(center: Offset(cx, cy - u * 1.6), width: u * 1.2, height: u * 2.2), team);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy + u * 1), width: u * 2.2, height: u * 12), Radius.circular(u * 1.1)), body); // gövde
      c.drawRect(Rect.fromCenter(center: Offset(cx, cy + u * 6.4), width: u * 5.5, height: u * 1.2), body); // kuyruk
      c.drawOval(Rect.fromCenter(center: Offset(cx, cy - u * 2.8), width: u * 1.6, height: u * 2), glass);
      c.drawLine(Offset(cx - u * 2, cy - u * 5.3), Offset(cx + u * 2, cy - u * 5.3), dark..strokeWidth = u * 0.5); // pervane
    case 'sub':
      c.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: u * 5, height: u * 14), Paint()..color = const Color(0x4410305A)); // su altında gölge
      c.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: u * 4.4, height: u * 13), body);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy - u * 1), width: u * 2, height: u * 3.4), Radius.circular(u * 0.8)), team); // kule
      c.drawCircle(Offset(cx, cy - u * 3.3), u * 0.4, dark); // periskop
      for (final y in [-4.5, 2.5, 4.5]) {
        c.drawCircle(Offset(cx, cy + u * y), u * 0.6, glass);
      }
      c.drawLine(Offset(cx - u * 2, cy + u * 6.4), Offset(cx + u * 2, cy + u * 6.4), dark..strokeWidth = u * 0.6);
    case 'balloon':
      c.drawOval(Rect.fromCenter(center: Offset(cx + u * 4, cy + u * 5), width: u * 10, height: u * 10), Paint()..color = const Color(0x33000000)); // uzakta gölge
      final r = u * 6.5;
      final o = Offset(cx, cy);
      const cols = [Color(0xFFE24A2A), Color(0xFFF2C21C), Color(0xFF1F6FD1), Color(0xFFF4F4F4)];
      for (var i = 0; i < 8; i++) {
        c.drawArc(Rect.fromCircle(center: o, radius: r), i * pi / 4, pi / 4, true, Paint()..color = i.isEven ? v.body : cols[(i ~/ 2) % cols.length]);
      }
      c.drawCircle(o, r, Paint()..color = const Color(0x55000000)..style = PaintingStyle.stroke..strokeWidth = u * 0.4);
      c.drawCircle(o + Offset(-r * 0.3, -r * 0.3), r * 0.3, Paint()..color = const Color(0x33FFFFFF));
      c.drawRect(Rect.fromCenter(center: o, width: u * 2, height: u * 2), Paint()..color = const Color(0xFF8A6A48)); // sepet
    case 'hover':
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx + u * 0.5, cy + u * 0.6), width: u * 8, height: u * 13), Radius.circular(u * 3)), shadow);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy), width: u * 8, height: u * 13), Radius.circular(u * 3)), dark); // etek
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy - u * 0.5), width: u * 6.2, height: u * 10), Radius.circular(u * 2)), body);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy - u * 2.5), width: u * 4.4, height: u * 3), Radius.circular(u)), glass);
      for (final sd in [-1.0, 1.0]) {
        c.drawCircle(Offset(cx + sd * u * 1.8, cy + u * 4.6), u * 1.5, team); // pervane kafesleri
        c.drawCircle(Offset(cx + sd * u * 1.8, cy + u * 4.6), u * 1.5, Paint()..color = const Color(0xFF15161A)..style = PaintingStyle.stroke..strokeWidth = u * 0.3);
      }
  }
}
