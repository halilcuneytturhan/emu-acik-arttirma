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
  String get hint => 'SOL / SAĞ ile şerit değiştir, araçlara çarpma. NİTRO dolunca bas!';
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
class VehicleLook {
  const VehicleLook({
    required this.body,
    required this.accent,
    this.helmet = Colors.white,
    this.helmetStripe = const Color(0xFF1F4FD1),
    this.number,
    this.numberColor = Colors.white,
    this.moto = false,
  });
  final Color body, accent, helmet, helmetStripe, numberColor;
  final int? number;
  final bool moto;

  static const backmarker = VehicleLook(body: Color(0xFF8A8F99), accent: Color(0xFF5E636D), helmet: Color(0xFFCCCCCC), helmetStripe: Color(0xFF5E636D));

  static const _known = {
    'lewis hamilton': VehicleLook(body: Color(0xFFC9CED6), accent: Color(0xFF00A19C), helmet: Color(0xFFF2D21B), helmetStripe: Color(0xFF7A3CC8), number: 44, numberColor: Color(0xFF111114)),
    'ayrton senna': VehicleLook(body: Color(0xFFF4F4F4), accent: Color(0xFFD7262E), helmet: Color(0xFFF2D21B), helmetStripe: Color(0xFF1C8A3A), number: 12, numberColor: Color(0xFFD7262E)),
    'michael schumacher': VehicleLook(body: Color(0xFFD7262E), accent: Color(0xFFF4F4F4), helmet: Color(0xFFD7262E), helmetStripe: Color(0xFFF4F4F4), number: 1),
    'max verstappen': VehicleLook(body: Color(0xFF1B2A6B), accent: Color(0xFFD7262E), helmet: Color(0xFFF2D21B), helmetStripe: Color(0xFFFF7A1A), number: 1),
    'sebastian vettel': VehicleLook(body: Color(0xFF1B2A6B), accent: Color(0xFFF2D21B), helmet: Color(0xFFF4F4F4), helmetStripe: Color(0xFFD7262E), number: 5),
    'charles leclerc': VehicleLook(body: Color(0xFFD7262E), accent: Color(0xFFF2D21B), helmet: Color(0xFFF4F4F4), helmetStripe: Color(0xFFD7262E), number: 16),
    'lando norris': VehicleLook(body: Color(0xFFFF8A1E), accent: Color(0xFF1A1A20), helmet: Color(0xFFE8E21C), helmetStripe: Color(0xFF3CF07A), number: 4, numberColor: Color(0xFF1A1A20)),
    'fernando alonso': VehicleLook(body: Color(0xFF1F4FD1), accent: Color(0xFFF2D21B), helmet: Color(0xFF1F4FD1), helmetStripe: Color(0xFFD7262E), number: 14),
    'mika häkkinen': VehicleLook(body: Color(0xFFC9CED6), accent: Color(0xFF1A1A20), helmet: Color(0xFFF4F4F4), helmetStripe: Color(0xFF1F4FD1), number: 1, numberColor: Color(0xFF1A1A20)),
    'sébastien loeb': VehicleLook(body: Color(0xFF1F4FD1), accent: Color(0xFFD7262E), helmet: Color(0xFFF4F4F4), helmetStripe: Color(0xFF1F4FD1), number: 1),
    'marc márquez': VehicleLook(body: Color(0xFFFF7A1A), accent: Color(0xFFD7262E), helmet: Color(0xFFD7262E), helmetStripe: Color(0xFF1A1A20), number: 93, moto: true),
    'giacomo agostini': VehicleLook(body: Color(0xFFD7262E), accent: Color(0xFFC9CED6), helmet: Color(0xFFF4F4F4), helmetStripe: Color(0xFFD7262E), number: 1, moto: true),
    'kenan sofuoğlu': VehicleLook(body: Color(0xFF2FA84F), accent: Color(0xFF1A1A20), helmet: Color(0xFFD7262E), helmetStripe: Color(0xFFF4F4F4), number: 54, moto: true),
    'toprak razgatlıoğlu': VehicleLook(body: Color(0xFF1F4FD1), accent: Color(0xFFF4F4F4), helmet: Color(0xFFD7262E), helmetStripe: Color(0xFFF4F4F4), number: 54, moto: true),
    'valentino rossi': VehicleLook(body: Color(0xFFE8E21C), accent: Color(0xFF1F4FD1), helmet: Color(0xFFE8E21C), helmetStripe: Color(0xFF1F9D55), number: 46, numberColor: Color(0xFF1F4FD1), moto: true),
  };

  static VehicleLook of(SportAthlete a) => forName(a.name, a.color);

  /// Bilinen pilotların gerçek renkleri; diğerleri takım renginde.
  static VehicleLook forName(String name, Color color) {
    final k = _known[name.toLowerCase()];
    if (k != null) return k;
    final dark = Color.lerp(color, Colors.black, 0.4)!;
    return VehicleLook(body: color, accent: dark, number: 2 + name.hashCode.abs() % 97);
  }
}

/// Üstten (burun yukarı) açık tekerlekli yarış arabası (F1). Boyası, numarası ve kaskı
/// sürücüye göre: [VehicleLook].
void paintTopVehicle(Canvas c, double cx, double cy, double u, VehicleLook v) {
  if (v.moto) return _paintTopMoto(c, cx, cy, u, v);
  const tyre = Color(0xFF151518);
  // tekerlekler (gövdenin dışında)
  c.px(cx - u * 4.5, cy - u * 5.5, u * 1.8, u * 3, tyre);
  c.px(cx + u * 2.7, cy - u * 5.5, u * 1.8, u * 3, tyre);
  c.px(cx - u * 4.8, cy + u * 2.5, u * 2.1, u * 3.5, tyre);
  c.px(cx + u * 2.7, cy + u * 2.5, u * 2.1, u * 3.5, tyre);
  // ön kanat, burun
  c.px(cx - u * 4.5, cy - u * 8, u * 9, u * 1.2, v.accent);
  c.px(cx - u * 0.8, cy - u * 7, u * 1.6, u * 4, v.body);
  // gövde ve yan kutular
  c.px(cx - u * 1.5, cy - u * 3.5, u * 3, u * 9, v.body);
  c.px(cx - u * 2.6, cy - u * 0.5, u * 5.2, u * 4, v.body);
  c.px(cx - u * 2.6, cy + u * 1.2, u * 5.2, u * 0.6, v.accent);
  // kokpit ve kask
  c.px(cx - u * 1, cy - u * 2.4, u * 2, u * 2.6, const Color(0xFF111114));
  c.drawCircle(Offset(cx, cy - u * 1.1), u * 0.95, Paint()..color = v.helmet);
  c.px(cx - u * 0.9, cy - u * 1.5, u * 1.8, u * 0.4, v.helmetStripe);
  // arka kanat
  c.px(cx - u * 3.6, cy + u * 5.5, u * 7.2, u * 1.6, v.accent);
  _paintVehicleNumber(c, cx, cy + u * 3.4, u * 2.2, v);
}

/// Üstten motosiklet: ince gövde, ön/arka teker, sürücünün sırtı ve kaskı.
void _paintTopMoto(Canvas c, double cx, double cy, double u, VehicleLook v) {
  const tyre = Color(0xFF151518);
  c.px(cx - u * 0.7, cy - u * 7.5, u * 1.4, u * 3, tyre);
  c.px(cx - u * 0.8, cy + u * 4, u * 1.6, u * 3.5, tyre);
  c.px(cx - u * 1.6, cy - u * 5, u * 3.2, u * 9.5, v.body);
  c.px(cx - u * 2.6, cy - u * 4.6, u * 5.2, u * 0.7, const Color(0xFF8A8F99)); // gidon
  c.px(cx - u * 2, cy - u * 2.2, u * 4, u * 4.5, v.accent); // sürücünün sırtı
  c.drawCircle(Offset(cx, cy - u * 3), u * 1.4, Paint()..color = v.helmet);
  c.px(cx - u * 1.3, cy - u * 3.4, u * 2.6, u * 0.6, v.helmetStripe);
  _paintVehicleNumber(c, cx, cy + u * 3.2, u * 2.2, v);
}

void _paintVehicleNumber(Canvas c, double cx, double cy, double size, VehicleLook v) {
  if (v.number == null) return;
  final tp = TextPainter(
    text: TextSpan(text: '${v.number}', style: TextStyle(fontFamily: AppFonts.family, fontSize: size, height: 1, fontWeight: FontWeight.w900, color: v.numberColor)),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(c, Offset(cx - tp.width / 2, cy - tp.height / 2));
}

