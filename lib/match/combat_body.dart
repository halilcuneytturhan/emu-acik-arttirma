part of 'combat_match.dart';

typedef _V = (double, double, double);

_V _add(_V a, _V b) => (a.$1 + b.$1, a.$2 + b.$2, a.$3 + b.$3);
_V _sub(_V a, _V b) => (a.$1 - b.$1, a.$2 - b.$2, a.$3 - b.$3);
_V _mul(_V a, double k) => (a.$1 * k, a.$2 * k, a.$3 * k);
_V _mix(_V a, _V b, double k) => (a.$1 + (b.$1 - a.$1) * k, a.$2 + (b.$2 - a.$2) * k, a.$3 + (b.$3 - a.$3) * k);
double _dot(_V a, _V b) => a.$1 * b.$1 + a.$2 * b.$2 + a.$3 * b.$3;
double _len(_V a) => sqrt(_dot(a, a));
double _ease(double x) => x <= 0 ? 0 : (x >= 1 ? 1 : x * x * (3 - 2 * x));

/// İki kemikli uzuv: omuz→el (ya da kalça→ayak) arasında dirseğin/dizin yeri.
(_V, _V) _ik(_V a, _V t, double l1, double l2, _V pole) {
  var d = _sub(t, a);
  var l = _len(d);
  final mx = (l1 + l2) * 0.995;
  if (l > mx) {
    d = _mul(d, mx / l);
    t = _add(a, d);
    l = mx;
  }
  if (l < 0.06) {
    d = (0, 0, -0.06);
    t = _add(a, d);
    l = 0.06;
  }
  final u = _mul(d, 1 / l);
  final x = ((l1 * l1 - l2 * l2 + l * l) / (2 * l)).clamp(-l1, l1).toDouble();
  final h = sqrt(max(0.0, l1 * l1 - x * x));
  var p = _sub(pole, _mul(u, _dot(pole, u)));
  final pl = _len(p);
  p = pl < 1e-6 ? (1, 0, 0) : _mul(p, 1 / pl);
  return (_add(_add(a, _mul(u, x)), _mul(p, h)), t);
}

/// Eklem sırası. Sol taraf önce.
abstract final class _J {
  static const pelvis = 0, chest = 1, neck = 2, head = 3, sh = 4, el = 6, ha = 8, hip = 10, kn = 12, ft = 14, toe = 16, face = 18, chestF = 19, pelvisF = 20;
  static const count = 21;
}

/// Dövüşçünün yerel uzayı: x sağ, y öne (rakibe), z yukarı; metre.
/// Duruş, darbe, savunma, düşüş, atış: hepsi eklem hedefleriyle kurulur,
/// kareler arasında yumuşatılır; keskin geçiş olmaz.
class _Body {
  List<_V>? last;
  double stepT = 0;

  static List<_V> build(_F x, _F o, _CSim sim) {
    final d = sim.disc, st = x.style, lead = x.lead, rear = -lead;
    final li = lead < 0 ? 0 : 1, ri = 1 - li; // öndeki ve arkadaki uzvun sırası
    final t = sim.time + x.side * 1.7;
    final dist = (o.pos - x.pos).distance;
    final tired = (1 - x.stamina / 0.4).clamp(0.0, 1.0);
    final breathe = sin(t * (2.2 + tired * 3)) * (0.006 + tired * 0.014);

    // --- duruş
    final grapple = d.grapple;
    var bob = sin(t * 5.2) * 0.012 * st.bounce;
    if (d == Discipline.taekwondo) bob = sin(t * 9).abs() * 0.045 * st.bounce;
    var pz = (grapple ? 0.80 : (d.sword ? 0.80 : 0.87)) + bob - 0.05 * tired;
    var px = 0.0, py = 0.0;
    var lean = grapple ? 0.42 : (d == Discipline.taekwondo ? 0.0 : 0.1); // gövdenin öne eğimi (rad)
    var bend = 0.0; // yana eğim
    var twist = lead * (grapple ? 0.15 : (d.sword || d == Discipline.taekwondo ? 1.0 : 0.6)); // omuz hattı
    var hipTwist = twist * 0.65;
    var headF = 0.05, headS = 0.0, headZ = 0.19, headTurn = 0.0;
    final feet = <_V>[(0, 0, 0), (0, 0, 0)];
    final wide = grapple ? 0.24 : 0.13;
    feet[li] = (lead * wide, d.sword ? 0.42 : (grapple ? 0.18 : 0.26), 0.07);
    feet[ri] = (rear * (wide + 0.05), d.sword ? -0.34 : (grapple ? -0.12 : -0.26), 0.07);
    final knee = <_V>[(-0.35, 1, 0.15), (0.35, 1, 0.15)];
    final elbow = <_V>[(-0.5, -0.1, -1), (0.5, -0.1, -1)];

    // --- ayak oyunu
    final sp = x.vel.distance;
    if (sp > 0.15 && !x.lying) {
      final f = x.fwd;
      final vy = (x.vel.dx * f.dx + x.vel.dy * f.dy), vx = -x.vel.dx * f.dy + x.vel.dy * f.dx;
      final k = min(1.0, sp / 1.6), ph = t * (7 + sp * 1.6);
      for (var i = 0; i < 2; i++) {
        final s = sin(ph + i * pi);
        final len = 0.13 * k;
        feet[i] = _add(feet[i], (vx / sp * s * len, vy / sp * s * len, max(0.0, cos(ph + i * pi)) * 0.09 * k));
      }
      lean += (vy / sp) * 0.06 * k;
    }

    // --- eller: kafaya göre gard
    var hl = (lead * 0.13, 0.33, -0.10), hr = (rear * 0.10, 0.18, -0.12);
    switch (d) {
      case Discipline.boxing || Discipline.mma:
        switch (st.guard) {
          case _Guard.low:
            hl = (lead * 0.2, 0.34, -0.42);
            hr = (rear * 0.12, 0.2, -0.18);
          case _Guard.peek:
            hl = (lead * 0.09, 0.2, -0.06);
            hr = (rear * 0.09, 0.19, -0.06);
            lean += 0.12;
            pz -= 0.05;
            bend += sin(t * 3.4) * 0.09;
          case _Guard.shell:
            hl = (rear * 0.02, 0.24, -0.48);
            hr = (rear * 0.06, 0.17, -0.10);
            twist += lead * 0.35;
            lean -= 0.1;
          case _Guard.long:
            hl = (lead * 0.1, 0.52, -0.08);
            hr = (rear * 0.11, 0.19, -0.1);
          case _Guard.classic:
        }
      case Discipline.wrestling:
        hl = (lead * 0.2, 0.42, -0.32);
        hr = (rear * 0.22, 0.36, -0.36);
      case Discipline.judo:
        hl = (lead * 0.18, 0.44, -0.12);
        hr = (rear * 0.2, 0.38, -0.2);
      case Discipline.taekwondo:
        hl = (lead * 0.16, 0.24, -0.38);
        hr = (rear * 0.1, 0.16, -0.32);
      case Discipline.fencing:
        hl = (lead * 0.06, 0.48, -0.36);
        hr = (rear * 0.34, -0.38, -0.06);
    }
    final drop = tired * 0.12;
    hl = _add(hl, (0, sin(t * 4.1) * 0.012, sin(t * 4.7) * 0.014 - drop + breathe));
    hr = _add(hr, (0, sin(t * 3.7 + 1) * 0.01, sin(t * 4.3 + 2) * 0.012 - drop + breathe));

    // Gövde hedefleri (yerel, mutlak): saldırı bunları değiştirir
    final hands = <_V?>[null, null]; // mutlak el hedefi (varsa)
    final legs = <_V?>[null, null];
    final tz = (o.evade > 0 ? 1.42 : 1.55) * o.bodyScale / x.bodyScale;
    var spin = 0.0; // gövdenin kendi ekseninde dönüşü
    var tilt = 0.0, tiltAt = 0.0, lift = 0.0, shiftY = 0.0, shiftX = 0.0; // yatma: (öne +) ve yüksekliği

    // --- savunma
    if (x.block && x.atk <= 0 && !x.lying) {
      hl = (lead * 0.09, 0.17, 0.0);
      hr = (rear * 0.09, 0.16, 0.0);
      if (d.sword) hl = (rear * 0.1, 0.42, -0.2);
      if (grapple) {
        hl = (lead * 0.2, 0.36, -0.55);
        hr = (rear * 0.2, 0.34, -0.55);
        lean += 0.25;
        pz -= 0.08;
      }
      elbow[0] = (-0.15, 0.2, -1);
      elbow[1] = (0.15, 0.2, -1);
      pz -= 0.05;
      lean += 0.08;
    }
    if (x.evade > 0) {
      final k = sin(pi * (1 - x.evade / 0.36).clamp(0.0, 1.0));
      if (x.evadeDir == 0) {
        lean -= 0.42 * k;
        headF -= 0.08 * k;
        py -= 0.06 * k;
      } else {
        // Yana eğilip altından geçme
        bend += x.evadeDir * 0.62 * k;
        pz -= 0.2 * k;
        lean += 0.2 * k;
        px += x.evadeDir * 0.1 * k;
      }
    }

    // --- yenen darbe
    if (x.hurt > 0 && !x.lying) {
      final full = x.hurtHard ? 0.5 : 0.28, q = (1 - x.hurt / full).clamp(0.0, 1.0);
      final k = (q < 0.2 ? q / 0.2 : 1 - _ease((q - 0.2) / 0.8)) * (x.hurtHard ? 1.0 : 0.55);
      switch (x.hurtZone) {
        case _Zone.head:
          headS += x.hurtSide * 0.13 * k;
          headF -= 0.15 * k;
          headZ -= 0.02 * k;
          headTurn += x.hurtSide * 1.1 * k;
          lean -= 0.3 * k;
          twist += x.hurtSide * 0.45 * k;
          hl = _add(hl, (0, 0.02, -0.2 * k));
          hr = _add(hr, (0, 0.02, -0.16 * k));
        case _Zone.body:
          lean += 0.42 * k;
          py -= 0.14 * k;
          pz -= 0.07 * k;
          headF += 0.05 * k;
          hl = _add(hl, (0, -0.08 * k, -0.32 * k));
          hr = _add(hr, (0, -0.02 * k, -0.34 * k));
        case _Zone.leg:
          pz -= 0.08 * k;
          bend += lead * 0.2 * k;
          feet[li] = _add(feet[li], (rear * 0.12 * k, -0.08 * k, 0.1 * k));
      }
    }
    if (x.stun > 0.24 && !x.lying) {
      // Sersem: dizleri titrer, gövdesi yalpalar
      bend += sin(t * 11) * 0.1;
      pz -= 0.05;
    }

    // --- saldırı
    if (x.atk > 0 && !x.lying) {
      final m = x.mv, el = x.total - x.atk, wu = x.windup, rc = max(0.01, x.total - wu);
      final p = (el / wu).clamp(0.0, 1.0), q = ((el - wu) / rc).clamp(0.0, 1.0);
      // Kısa geri çekilme, patlayıcı uzanış, yumuşak dönüş
      final e = el < wu ? (p < 0.38 ? -sin(p / 0.38 * pi / 2) * 0.2 : -0.2 + 1.2 * pow((p - 0.38) / 0.62, 1.7).toDouble()) : (q < 0.12 ? 1.0 : 1 - _ease((q - 0.12) / 0.88));
      final pos = max(0.0, e), arc = sin(pi * pos);
      final reach = max(0.45, dist);
      void hand(int i, _V to, _V ctrl, {double turn = 0, double leanTo = 0, double drop = 0, double hipTurn = 0}) {
        // Hedef gard elinden değil, gövdeden hesaplanınca kol uzunluğu yetmezse IK kısaltır
        final g = i == li ? hl : hr;
        final from = (g.$1, g.$2 + headF, pz + 0.46 + 0.1 + headZ + g.$3);
        hands[i] = _add(_mix(from, to, e), _mul(ctrl, arc));
        twist += turn * e;
        hipTwist += (hipTurn == 0 ? turn * 0.7 : hipTurn) * e;
        lean += leanTo * pos;
        pz -= drop * arc;
      }

      void kick(int i, _V to, _V ctrl, {double turn = 0, double leanTo = 0, double side = 0}) {
        legs[i] = _add(_mix(feet[i], to, pos), _mul(ctrl, arc));
        knee[i] = ((i == 0 ? -1 : 1) * 0.9, 0.7, 0.6);
        hipTwist += turn * pos;
        twist += turn * 0.45 * pos;
        lean += leanTo * pos;
        bend += side * pos;
        pz += 0.05 * pos;
        // Destek ayağı merkeze gelir, kollar dengeler
        final s = 1 - i;
        feet[s] = _mix(feet[s], (feet[s].$1 * 0.3, 0.04, 0.07), pos);
        final j = i; // tekme atan yanın eli aşağı savrulur
        final g = j == li ? hl : hr;
        final w = _add(g, (0, -0.35 * pos, -0.4 * pos));
        if (j == li) {
          hl = w;
        } else {
          hr = w;
        }
      }

      final dz = tz - 0.04;
      switch (m.a) {
        case _A.jab:
          hand(li, (0.0, reach - 0.08, dz), (0, 0, 0.02), turn: lead * 0.35, leanTo: 0.14);
          py += 0.06 * pos;
          feet[li] = _add(feet[li], (0, 0.08 * pos, 0.03 * arc));
        case _A.cross:
          hand(ri, (0.0, reach - 0.08, dz), (0, 0, 0.02), turn: lead * -1.35, leanTo: 0.2, hipTurn: lead * -1.0);
          py += 0.08 * pos;
        case _A.hook:
          hand(li, (rear * 0.08, reach - 0.06, dz), (lead * 0.5, 0.05, 0.04), turn: lead * 0.7, leanTo: 0.08, hipTurn: lead * 0.6);
          elbow[li] = (lead * 1.0, -0.2, 0.25);
          bend += rear * 0.1 * pos;
        case _A.overhand:
          hand(ri, (lead * 0.06, reach - 0.06, dz + 0.02), (rear * 0.42, -0.02, 0.36), turn: lead * -1.5, leanTo: 0.42, hipTurn: lead * -1.1);
          elbow[ri] = (rear * 1.0, -0.2, 0.5);
          py += 0.1 * pos;
        case _A.upper:
          hand(ri, (0.0, reach - 0.1, dz - 0.03), (rear * 0.06, -0.02, -0.55), turn: lead * -1.1, leanTo: -0.14, drop: 0.16);
          pz += 0.06 * pos;
        case _A.bodyJab:
          hand(li, (0.0, reach - 0.12, 1.12), (0, 0, 0), turn: lead * 0.4, leanTo: 0.4);
          pz -= 0.16 * pos;
        case _A.bodyHook:
          hand(li, (rear * 0.12, reach - 0.1, 1.08), (lead * 0.45, 0, -0.06), turn: lead * 0.7, leanTo: 0.34, hipTurn: lead * 0.6);
          elbow[li] = (lead * 1.0, -0.2, -0.1);
          pz -= 0.14 * pos;
          bend += lead * 0.2 * pos;
        case _A.elbow:
          hand(ri, (lead * 0.2, reach - 0.34, dz + 0.02), (rear * 0.25, 0, 0.1), turn: lead * -1.4, leanTo: 0.2);
          elbow[ri] = (rear * 0.3, 1, 0.2);
          py += 0.1 * pos;
        case _A.knee:
          final k = _mix((rear * 0.18, -0.26, 0.07), (rear * 0.06, reach - 0.62, 0.62), pos);
          legs[ri] = _add(k, (0, -0.1 * arc, 0.06 * arc));
          knee[ri] = (0, 1, 0.8);
          lean -= 0.3 * pos;
          pz += 0.08 * pos;
          py += 0.1 * pos;
          hands[li] = _mix((lead * 0.13, 0.35, 1.4), (lead * 0.1, reach - 0.05, 1.45), pos);
          hands[ri] = _mix((rear * 0.1, 0.2, 1.4), (rear * 0.1, reach - 0.05, 1.45), pos);
        case _A.low:
          kick(ri, (lead * 0.1, reach - 0.05, 0.5), (rear * 0.5, 0.1, 0.1), turn: lead * -1.3, leanTo: -0.1, side: lead * 0.12);
        case _A.mid:
          kick(ri, (lead * 0.08, reach - 0.08, 1.12), (rear * 0.55, 0.1, 0.12), turn: lead * -1.7, leanTo: -0.28, side: lead * 0.32);
        case _A.high:
          kick(ri, (lead * 0.05, reach - 0.1, dz), (rear * 0.55, 0.15, 0.05), turn: lead * -1.9, leanTo: -0.42, side: lead * 0.5);
        case _A.push:
          kick(li, (0, reach - 0.05, 1.08), (0, -0.12, 0.25), leanTo: -0.38);
          knee[li] = (0, 1, 0.7);
        case _A.axe:
          kick(li, (0, reach - 0.12, dz - 0.05), (0, -0.05, 0.75), leanTo: -0.32);
          knee[li] = (0, 1, 0.6);
        case _A.spin || _A.spinHook:
          // Önce gövde döner, sonra ayak rakibe patlar
          final turn = el < wu ? _ease(p * 1.05) : 1.0;
          spin = lead * 2 * pi * turn;
          final k = el < wu ? _ease((p - 0.62) / 0.38) : 1 - _ease(q);
          final high = m.a == _A.spinHook;
          legs[ri] = _add(_mix(feet[ri], (0, reach - 0.08, high ? dz : 1.1), k), (rear * 0.2 * sin(pi * k), 0, 0.2 * sin(pi * k)));
          knee[ri] = (rear * 0.5, 1, 0.6);
          lean -= (high ? 0.5 : 0.36) * k;
          pz += 0.06 * k + (d == Discipline.taekwondo ? 0.12 * sin(pi * p) : 0);
        case _A.shoot:
          pz -= 0.36 * pos;
          lean += 0.75 * pos;
          headF += 0.1 * pos;
          hands[0] = _mix((-0.2, 0.4, 1.1), (-0.2, reach, 0.62), pos);
          hands[1] = _mix((0.2, 0.4, 1.1), (0.2, reach, 0.62), pos);
          feet[li] = _add(feet[li], (0, 0.18 * pos, 0));
          feet[ri] = _add(feet[ri], (0, -0.2 * pos, 0));
        case _A.grip || _A.snap:
          final s = m.a == _A.snap ? 0.3 * sin(pi * pos) : 0.0;
          hands[0] = _mix((-0.2, 0.42, 1.2), (-0.17, reach - 0.12 - s, 1.32), pos);
          hands[1] = _mix((0.2, 0.42, 1.2), (0.17, reach - 0.12 - s, 1.18), pos);
          lean += 0.1 * pos;
        case _A.suplex || _A.lift:
          final up = el < wu ? 0.0 : _ease(q * 1.5), back = q > 0.7 ? _ease((q - 0.7) / 0.3) : 0.0;
          hands[0] = (-0.16, 0.5 - 0.25 * up, 1.0 + 0.45 * up);
          hands[1] = (0.16, 0.5 - 0.25 * up, 1.0 + 0.45 * up);
          pz -= 0.16 * _ease(p) * (1 - up) + 0.12 * up * (1 - back);
          py += 0.12 * up * (1 - back);
          lean += (0.2 * p * (1 - up) - 1.25 * up) * (1 - back);
          headF -= 0.12 * up * (1 - back);
        case _A.shoulder || _A.hip:
          // İçeri dönüp sırtına alır, öne eğilerek aşırır
          final turn = el < wu ? _ease(p * 1.1) : 1.0, over = el < wu ? 0.0 : _ease(q * 1.7), back = q > 0.75 ? _ease((q - 0.75) / 0.25) : 0.0;
          spin = pi * turn;
          pz -= 0.2 * turn * (1 - over);
          lean += (0.25 * turn + 0.95 * over) * (1 - back);
          hands[0] = _mix((-0.2, 0.4, 1.3), (-0.12, 0.35 + 0.15 * over, 1.25 - 0.6 * over), turn);
          hands[1] = _mix((0.2, 0.4, 1.3), (0.14, 0.32 + 0.2 * over, 1.35 - 0.7 * over), turn);
          feet[0] = _mix(feet[0], (-0.2, 0.02, 0.07), turn);
          feet[1] = _mix(feet[1], (0.2, 0.02, 0.07), turn);
          if (m.a == _A.hip) {
            legs[1] = _mix(feet[1], (0.2, -0.55, 0.75), over * (1 - back));
            knee[1] = (0.2, 0.4, -0.6);
          }
        case _A.trip:
          final k = el < wu ? _ease(p) : 1 - _ease(q);
          legs[ri] = _add(_mix(feet[ri], (lead * 0.05, reach - 0.05, 0.22), k), (rear * 0.25 * sin(pi * k), 0, 0.05));
          hands[0] = _mix((-0.2, 0.42, 1.2), (-0.16, reach + 0.05, 1.25), k);
          hands[1] = _mix((0.2, 0.42, 1.2), (0.16, reach + 0.05, 1.3), k);
          lean += 0.3 * k;
        case _A.lunge || _A.lowLunge || _A.cut || _A.fleche:
          final long = m.a == _A.fleche;
          final z = m.a == _A.lowLunge ? 0.95 : (m.a == _A.cut ? 1.5 : 1.3);
          hands[li] = _add(_mix((lead * 0.06, 0.48, 1.12), (0, 0.98, z), e), (0, 0, m.a == _A.cut ? 0.35 * arc : 0));
          hands[ri] = _mix((rear * 0.34, -0.38, 1.38), (rear * 0.2, -0.72, 1.0), pos);
          pz -= (long ? 0.05 : 0.2) * pos;
          py += 0.24 * pos;
          lean += (long ? 0.55 : 0.22) * pos;
          feet[li] = _add(feet[li], (0, 0.42 * pos, 0.12 * arc));
          feet[ri] = _add(feet[ri], (0, (long ? 0.5 : -0.22) * pos, long ? 0.2 * arc : 0));
        case _A.gnp || _A.gnpElbow || _A.gnpBody || _A.gnpRib || _A.roll:
          break;
      }
    }

    // --- kavrama
    if (!x.lying && x.atk <= 0 && !o.lying) {
      if (x.grip > 0) {
        final sway = sin(t * 5) * 0.03;
        lean += 0.12;
        hands[0] = (-0.17 + sway, dist - 0.1, d == Discipline.judo ? 1.36 : 1.18);
        hands[1] = (0.18 + sway, dist - (d == Discipline.judo ? 0.28 : 0.1), d == Discipline.judo ? 1.14 : 1.36);
        bend += sway;
      } else if (o.grip > 0) {
        final sway = sin(t * 5 + 1) * 0.04;
        lean += 0.05;
        hands[0] = (-0.24 + sway, dist * 0.62, 1.3);
        hands[1] = (0.24 + sway, dist * 0.62, 1.22);
        bend -= sway;
      }
    }

    // --- raunt arası, maç sonu
    final won = sim.koWinner ?? (sim.over ? (sim.result().$1 > sim.result().$2 ? 0 : 1) : -1);
    final party = (sim.over || (sim.ko && sim.pause < _koSec - 1.3)) && !x.lying;
    if (sim.resting && !d.sword && sp < 0.35 && (x.pos - _CSim.cornerOf(x.side)).distance < 0.3) {
      pz = 0.5;
      py = -0.1;
      lean = -0.12 + breathe * 3;
      twist = hipTwist = 0;
      feet[0] = (-0.24, 0.36, 0.07);
      feet[1] = (0.24, 0.36, 0.07);
      hands[0] = (-0.42, -0.1, 0.98);
      hands[1] = (0.42, -0.1, 0.98);
      elbow[0] = (-1, -0.6, -0.4);
      elbow[1] = (1, -0.6, -0.4);
    } else if (party && won == x.side) {
      final j = max(0.0, sin(t * 6)) * 0.12;
      pz = 0.93 + j;
      lean = -0.08;
      twist = hipTwist = 0;
      feet[0] = (-0.18, 0, 0.07 + j);
      feet[1] = (0.18, 0, 0.07 + j);
      hands[0] = (-0.34, 0.08, 1.98 + j + sin(t * 9) * 0.05);
      hands[1] = (0.34, 0.08, 1.98 + j + sin(t * 9 + 1) * 0.05);
      elbow[0] = (-1, 0.2, 0);
      elbow[1] = (1, 0.2, 0);
    } else if (party && won >= 0) {
      lean = 0.28;
      twist = hipTwist = 0;
      headF += 0.06;
      hl = (lead * 0.2, 0.02, -0.72);
      hr = (rear * 0.2, 0.02, -0.72);
    } else if (sim.intro > 0) {
      pz += max(0.0, sin(t * 8)) * 0.03;
    }

    // --- yerde üstte
    if (o.ground > 0 && o.fly <= 0 && !x.lying && !(party && won == x.side)) {
      final m = x.atk > 0 ? x.mv.a : null;
      final el = x.total - x.atk, wu = x.windup;
      final hit = m == null ? 0.0 : (el < wu ? _ease(el / wu) : 1 - _ease((el - wu) / max(0.01, x.total - wu)));
      twist = hipTwist = 0;
      bend = 0;
      if (d == Discipline.mma) {
        px = 0;
        py = 0;
        pz = 0.44;
        lean = 0.45 + sin(t * 3) * 0.04;
        feet[0] = (-0.26, -0.42, 0.06);
        feet[1] = (0.26, -0.42, 0.06);
        knee[0] = (-0.8, 1, -0.4);
        knee[1] = (0.8, 1, -0.4);
        hands[0] = (-0.18, 0.62, 0.42);
        hands[1] = (0.2, 0.55, 0.62);
        if (m == _A.gnp || m == _A.gnpElbow) {
          final i = m == _A.gnp ? x.chain % 2 : 1;
          final w = el < wu ? sin(pi * (el / wu)) : 0.0;
          hands[i] = _add(_mix(((i == 0 ? -1 : 1) * 0.24, 0.45, 0.85), (0.02, m == _A.gnp ? 0.98 : 0.8, 0.24), hit), (0, -0.1 * w, 0.35 * w));
          lean += 0.42 * hit;
          twist = (i == 0 ? -1 : 1) * -0.6 * hit;
        } else if (m == _A.gnpBody || m == _A.gnpRib) {
          // Doğrulup yandan karaciğere, kaburgaya
          final i = m == _A.gnpBody ? x.chain % 2 : 1, sd = i == 0 ? -1.0 : 1.0;
          final w = el < wu ? sin(pi * (el / wu)) : 0.0;
          hands[i] = _add(_mix((sd * 0.34, 0.35, 0.8), (sd * 0.14, m == _A.gnpBody ? 0.62 : 0.5, 0.24), hit), (sd * 0.22 * w, -0.05 * w, 0.2 * w));
          elbow[i] = (sd * 1.0, -0.3, 0.6);
          lean += 0.2 * hit;
          bend = sd * 0.18 * hit;
          twist = sd * -0.5 * hit;
        }
        if (x.lock > 0) {
          final j = sin(t * 13) * 0.015;
          if (x.lockKind == _Lock.armbar) {
            // Yana yatmış, rakibin kolu bacaklarının arasında
            px = 0.42;
            py = 0.62;
            pz = 0.2;
            return _frame(pelvis: (px, py, pz), chest: (0.82, 0.64, 0.24 + j), head: (1.08, 0.66, 0.34), feet: [(-0.32, 0.46, 0.34), (-0.32, 0.86, 0.34)], hands: [(0.62, 0.5 + j, 0.46), (0.62, 0.74 + j, 0.46)], knee: const [(0, 0, 1), (0, 0, 1)], elbow: const [(0, -1, 0.3), (0, 1, 0.3)], face: (-0.6, 0, 0.8), chestF: (0, 0, 1), across: (0, 1, 0));
          }
          if (x.lockKind == _Lock.kimura) {
            // Yan kontrol: göğsü rakibin göğsünde, iki eliyle bileğini arkasına büker
            return _frame(pelvis: (0.62, 0.62, 0.3), chest: (0.2, 0.68, 0.42 + j), head: (-0.06, 0.7, 0.52), feet: [(1.22, 0.92, 0.07), (1.2, 0.34, 0.07)], hands: [(-0.4, 0.86, 0.34 + j * 2), (-0.44, 0.6, 0.3 - j * 2)], knee: const [(0, 0.2, -1), (0, -0.2, -1)], elbow: const [(-0.3, 1, 0.5), (-0.3, -1, 0.5)], face: (-0.6, 0, -0.8), chestF: (0, 0, -1), across: (0, -1, 0));
          }
          if (x.lockKind == _Lock.triangle) {
            // Üstte üçgen: bacakları boynunda kilitli, başını kendine çeker
            return _frame(pelvis: (0, 0.66, 0.42), chest: (0, 0.74, 0.84 + j), head: (0, 0.9, 1.1), feet: [(0.16, 1.2, 0.1), (-0.06, 1.24, 0.2)], hands: [(-0.08, 1.04, 0.36 + j), (0.1, 1.02, 0.36 + j)], knee: const [(-1, 0.4, 0), (1, 0.4, 0)], elbow: const [(-1, 0, 0), (1, 0, 0)], face: (0, 0.5, -0.8), chestF: (0, 0.9, -0.3), across: (1, 0, 0));
          }
          return _frame(pelvis: (0, 0.02, 0.36), chest: (0.04, 0.5, 0.42 + j), head: (0.14, 0.76, 0.42), feet: feet, hands: [(-0.1, 0.96 + j, 0.2), (0.16, 0.94, 0.3 + j)], knee: knee, elbow: const [(-1, 0, 0.2), (1, 0, 0.2)], face: (0, 0.6, -0.8), chestF: (0, 0.2, -1), across: (1, 0, 0));
        }
      } else {
        // Yan kontrol: göğsüyle rakibin göğsüne basar
        final press = x.lock > 0 ? 1.0 : 0.35 + hit * 0.5;
        final j = sin(t * 12) * 0.014 * press;
        return _frame(
          pelvis: (0, -0.12, 0.5 - 0.14 * press),
          chest: (0, 0.3, 0.66 - 0.26 * press + j),
          head: (0.05, 0.54, 0.76 - 0.28 * press),
          feet: [(-0.28, -0.72 - 0.1 * press, 0.07), (0.28, -0.72 - 0.1 * press, 0.07)],
          hands: [(-0.3, 0.52, 0.22 + 0.2 * hit), (0.32, 0.5, 0.2 + 0.2 * hit)],
          knee: const [(-0.4, 1, -0.5), (0.4, 1, -0.5)],
          elbow: const [(-1, 0, 0.3), (1, 0, 0.3)],
          face: (0, 0.7, -0.7),
          chestF: (0, 0.35, -1),
          across: (1, 0, 0),
        );
      }
    }

    // --- havada ve yerde yatan
    if (x.lying) {
      twist = hipTwist = lead * 0.2;
      bend = 0;
      lean = 0.05;
      headTurn = 0;
      var lay = 1.0; // 0 ayakta, 1 sırt üstü
      if (x.fly > 0) {
        final q = x.flyQ;
        if (x.flyOver) {
          // Omuzun üstünden aşma: öne takla, sırt üstü iniş
          tilt = 1.5 * pi * _ease(q * 0.95);
          tiltAt = 0.95;
          lift = sin(pi * min(1, q * 1.05)) * 0.62 - 0.82 * q * q;
          lean = 0.5 * sin(pi * q);
          feet[0] = (-0.16, 0.18, 0.3);
          feet[1] = (0.2, 0.02, 0.2);
          hands[0] = (-0.45, 0.35, 1.5);
          hands[1] = (0.42, 0.4, 1.35);
          return _place(_std(px, py, pz + 0.06, lean, bend, twist, hipTwist, headF, headS, headZ, 0, feet, hands, hl, hr, knee, elbow, li), tilt, tiltAt, lift, 0, 0, 0);
        }
        lay = _ease(q * 1.1);
      } else if (x.down) {
        lay = _ease(x.downT / 0.42);
        final up = _CSim.upAt(x);
        if (up < 90 && !sim.ko) lay *= 1 - _ease((x.downT - (up * 0.45 - 1.15)) / 1.0);
      }
      final tap = o.lock >= 0.999 && (o.lockKind != _Lock.pin && o.lockKind != _Lock.hold); // pes: eliyle mindere vurur
      final out = x.down || (sim.ko && !tap);
      tilt = -pi / 2 * lay;
      lift = 0.13 * lay;
      shiftY = 0.78 * lay;
      final a = lay * (out ? 1.0 : 0.8), j = out ? 0.0 : sin(t * 9) * 0.05;
      pz = 0.92 - 0.12 * sin(pi * lay);
      py = 0;
      // Dizler bükülür, ayaklar yere basar
      feet[0] = _mix(feet[0], (-0.2, 0.0, out ? 0.1 : 0.42), a);
      feet[1] = _mix(feet[1], (0.24, 0.0, out ? 0.3 : 0.38), a);
      knee[0] = (-0.3, 1, 0);
      knee[1] = (0.35, 1, 0);
      if (out) {
        hands[0] = _mix((-0.2, 0.3, 1.3), (-0.66, 0.0, 1.5), a);
        hands[1] = _mix((0.2, 0.3, 1.3), (0.6, 0.0, 1.05), a);
        headTurn = 0.6 * a;
      } else {
        hands[0] = (-0.12, 0.34 + j, 1.52);
        hands[1] = (0.13, 0.32 - j, 1.48);
        if (o.lock > 0) {
          if (o.lockKind == _Lock.armbar) {
            hands[0] = (-0.56, 0.36 + j, 1.42);
          } else if (o.lockKind == _Lock.kimura) {
            hands[1] = (0.5, 0.12 + j * 0.5, 1.02); // kolu arkasına bükülüyor
            elbow[1] = (1, 0.1, 0.6);
          } else if (o.lockKind == _Lock.choke || o.lockKind == _Lock.triangle) {
            hands[0] = (-0.14, 0.2 + j, 1.42);
            hands[1] = (0.15, 0.2 - j, 1.42);
          } else {
            hands[0] = (-0.36, 0.34 + j, 1.2);
            hands[1] = (0.34, 0.36 - j, 1.25);
          }
          if (tap) hands[0] = (-0.52, 0.02 + sin(t * 17).abs() * 0.2, 1.2);
          feet[0] = _add(feet[0], (0, max(0.0, j) * 2.5, j));
        }
      }
    }
    return _place(_std(px, py, pz, lean, bend, twist, hipTwist, headF, headS, headZ, headTurn, feet, hands, hl, hr, knee, elbow, li, legs), tilt, tiltAt, lift, shiftY, shiftX, spin);
  }

  static const _arm1 = 0.3, _arm2 = 0.3, _leg1 = 0.45, _leg2 = 0.44;

  /// Ayakta kurulan iskelet: kalça, göğüs, omuzlar, sonra uzuvlar.
  static List<_V> _std(double px, double py, double pz, double lean, double bend, double twist, double hipTwist, double headF, double headS, double headZ, double headTurn, List<_V> feet, List<_V?> hands, _V hl, _V hr, List<_V> knee, List<_V> elbow, int li, [List<_V?>? legs]) {
    final pelvis = (px, py, pz);
    final up = (sin(bend) * cos(lean), sin(lean) * cos(bend), cos(lean) * cos(bend));
    final chest = _add(pelvis, _mul(up, 0.44));
    final neck = _add(pelvis, _mul(up, 0.56));
    // Kafa gövdeden daha dik durur
    final hUp = (up.$1 * 0.6, up.$2 * 0.55, 1.0);
    final head = _add(neck, _add(_mul(hUp, headZ / _len(hUp)), (headS, headF, 0)));
    final ax = (cos(twist), sin(twist), 0.0), hx = (cos(hipTwist), sin(hipTwist), 0.0);
    final fw = (-sin(twist), cos(twist), 0.0), hf = (-sin(hipTwist), cos(hipTwist), 0.0);
    final j = List<_V>.filled(_J.count, (0, 0, 0));
    j[_J.pelvis] = pelvis;
    j[_J.chest] = chest;
    j[_J.neck] = neck;
    j[_J.head] = head;
    for (var i = 0; i < 2; i++) {
      final s = i == 0 ? -1.0 : 1.0;
      final sh = _add(_add(chest, _mul(ax, s * 0.215)), _mul(up, 0.05));
      final g = i == li ? hl : hr;
      final (el, ha) = _ik(sh, hands[i] ?? _add(head, g), _arm1, _arm2, elbow[i]);
      j[_J.sh + i] = sh;
      j[_J.el + i] = el;
      j[_J.ha + i] = ha;
      final hip = _add(pelvis, _add(_mul(hx, s * 0.105), (0, 0, -0.03)));
      final (kn, ft) = _ik(hip, legs?[i] ?? feet[i], _leg1, _leg2, knee[i]);
      j[_J.hip + i] = hip;
      j[_J.kn + i] = kn;
      j[_J.ft + i] = ft;
      // Ayak ucu: yerdeyken öne, havadayken bacağın devamında
      final air = ((ft.$3 - 0.12) / 0.3).clamp(0.0, 1.0);
      final sh2 = _sub(ft, kn), sl = max(0.05, _len(sh2));
      final flat = (s * 0.05 + hf.$1 * 0.1, 0.15, -0.045);
      j[_J.toe + i] = _add(ft, _mix(flat, _add(_mul(sh2, 0.12 / sl), (0, 0, 0.05)), air));
    }
    j[_J.face] = _add(head, _mul((sin(headTurn), cos(headTurn), 0.0), 0.2));
    j[_J.chestF] = _add(chest, _mul(fw, 0.2));
    j[_J.pelvisF] = _add(pelvis, _mul(hf, 0.2));
    return j;
  }

  /// Yerdeki özel duruşlar: gövde noktaları doğrudan verilir.
  static List<_V> _frame({required _V pelvis, required _V chest, required _V head, required List<_V> feet, required List<_V> hands, required List<_V> knee, required List<_V> elbow, required _V face, required _V chestF, required _V across}) {
    final j = List<_V>.filled(_J.count, (0, 0, 0));
    final up = _mul(_sub(chest, pelvis), 1 / max(0.05, _len(_sub(chest, pelvis))));
    j[_J.pelvis] = pelvis;
    j[_J.chest] = chest;
    j[_J.neck] = _add(chest, _mul(up, 0.12));
    j[_J.head] = head;
    for (var i = 0; i < 2; i++) {
      final s = i == 0 ? -1.0 : 1.0;
      final sh = _add(chest, _mul(across, s * 0.21)), hip = _add(pelvis, _mul(across, s * 0.105));
      final (el, ha) = _ik(sh, hands[i], _arm1, _arm2, elbow[i]);
      final (kn, ft) = _ik(hip, feet[i], _leg1, _leg2, knee[i]);
      j[_J.sh + i] = sh;
      j[_J.el + i] = el;
      j[_J.ha + i] = ha;
      j[_J.hip + i] = hip;
      j[_J.kn + i] = kn;
      j[_J.ft + i] = ft;
      final d = _sub(ft, kn);
      j[_J.toe + i] = _add(ft, _mul(d, 0.13 / max(0.05, _len(d))));
    }
    j[_J.face] = _add(head, _mul(face, 0.2));
    j[_J.chestF] = _add(chest, _mul(chestF, 0.2));
    j[_J.pelvisF] = _add(pelvis, _mul(chestF, 0.2));
    return j;
  }

  /// Bütün gövdeyi yatırır, döndürür, kaldırır.
  static List<_V> _place(List<_V> j, double tilt, double at, double lift, double shiftY, double shiftX, double spin) {
    if (tilt == 0 && spin == 0 && lift == 0) return j;
    final c = cos(tilt), s = sin(tilt), cs = cos(spin), ss = sin(spin);
    return [
      for (final p in j)
        () {
          final z = p.$3 - at;
          final y = p.$2 * c + z * s, h = -p.$2 * s + z * c + at + lift;
          return (p.$1 * cs - y * ss + shiftX, p.$1 * ss + y * cs + shiftY, max(0.04, h));
        }(),
    ];
  }
}

/// Dış görünüş: ten, forma, eldiven.
class _Look {
  _Look({required this.name, required this.skin, required this.kit, required this.disc, this.trim = Colors.white, this.glove = const Color(0xFF1A1A20), this.bulk = 1, this.role = 0, this.gi = const Color(0xFFF5F6F8)});
  final String name;
  final Color skin, kit, trim, glove;
  final Discipline disc;
  final double bulk;

  /// Judogi, dobok ya da eskrim ceketi rengi.
  final Color gi;

  /// 0 dövüşçü, 1 hakem, 2 antrenör
  final int role;
}

const _ink = Color(0xFF0B0A0E);

/// Eklemleri ekrana çizer. [org] ayak noktası (dünya), [fwd] baktığı yön,
/// [z] zeminin yüksekliği, [k] bir metrenin dünya birimi.
class _BodyPainter {
  _BodyPainter(this.c, this.cam, this.j, this.look, Offset org, Offset fwd, double z, double k) {
    final rx = -fwd.dy, ry = fwd.dx;
    w = [
      for (final p in j) (org.dx + (p.$1 * rx + p.$2 * fwd.dx) * k, org.dy + (p.$1 * ry + p.$2 * fwd.dy) * k, z + p.$3 * k),
    ];
    s = [for (final p in w) cam.at(Offset(p.$1, p.$2), p.$3)];
    u = cam.scaleAt(org, z) * k;
  }
  final Canvas c;
  final Cam3D cam;
  final List<_V> j;
  final _Look look;
  late final List<_V> w; // dünya
  late final List<Offset> s; // ekran
  late final double u; // bir metre kaç piksel

  /// Vuruş anında tenin parlaması 0..1.
  double flash = 0, swell = 0, sweat = 0;
  double get line => max(1.0, u * 0.017);

  Offset _at(_V p) => cam.at(Offset(p.$1, p.$2), p.$3);
  double _depth(int i) => cam.depthXY(w[i].$1, w[i].$2, w[i].$3);
  Color _tone(Color c, double k) => Mesh3D.shade(flash > 0 ? Color.lerp(c, Colors.white, flash * 0.35)! : c, k);

  /// Konik uzuv parçası: iki daire ve arası.
  static Path _cap(Offset a, Offset b, double ra, double rb) {
    final d = b - a, l = d.distance;
    final p = Path()
      ..addOval(Rect.fromCircle(center: a, radius: ra))
      ..addOval(Rect.fromCircle(center: b, radius: rb));
    if (l > 0.5) {
      final n = Offset(-d.dy, d.dx) / l;
      p.addPolygon([a - n * ra, b - n * rb, b + n * rb, a + n * ra], true);
    }
    return p;
  }

  static final _fill = Paint();

  /// Dolgu: ışık sol üstten, alt sağ kenar koyu.
  void _seg(Offset a, Offset b, double ra, double rb, Color col) {
    c.drawPath(_cap(a, b, ra, rb), _fill..color = _tone(col, 0.8));
    final o = Offset(-0.22, -0.26);
    c.drawPath(_cap(a + o * ra, b + o * rb, ra * 0.74, rb * 0.74), _fill..color = _tone(col, 1.0));
    c.drawPath(_cap(a + o * ra * 1.7, b + o * rb * 1.7, ra * 0.3, rb * 0.3), _fill..color = _tone(col, 1.13));
  }

  void _outline(Offset a, Offset b, double ra, double rb) => c.drawPath(_cap(a, b, ra + line, rb + line), _fill..color = _ink);

  /// Çokgenlerin dış zarfı.
  static List<Offset> _hull(List<Offset> pts) {
    pts.sort((a, b) => a.dx != b.dx ? a.dx.compareTo(b.dx) : a.dy.compareTo(b.dy));
    final h = <Offset>[];
    double cr(Offset o, Offset a, Offset b) => (a.dx - o.dx) * (b.dy - o.dy) - (a.dy - o.dy) * (b.dx - o.dx);
    for (final p in pts) {
      while (h.length >= 2 && cr(h[h.length - 2], h.last, p) <= 0) {
        h.removeLast();
      }
      h.add(p);
    }
    final lo = h.length + 1;
    for (final p in pts.reversed.skip(1)) {
      while (h.length >= lo && cr(h[h.length - 2], h.last, p) <= 0) {
        h.removeLast();
      }
      h.add(p);
    }
    h.removeLast();
    return h;
  }

  static final _circle = [for (var i = 0; i < 12; i++) (cos(i * pi / 6), sin(i * pi / 6))];

  // Gövde kesitleri: her biri merkez, sağ ekseni, ön ekseni, yarı en, yarı derinlik
  late final _V _px = _unit(_sub(w[_J.hip + 1], w[_J.hip])), _cx = _unit(_sub(w[_J.sh + 1], w[_J.sh]));
  late final _V _pf = _unit(_sub(w[_J.pelvisF], w[_J.pelvis])), _cf = _unit(_sub(w[_J.chestF], w[_J.chest]));
  static _V _unit(_V a) => _mul(a, 1 / max(1e-6, _len(a)));
  late final double _m = _len(_sub(w[_J.chest], w[_J.pelvis])) / 0.44; // bir metre dünya biriminde

  /// Gövde yüzeyinde nokta: [t] 0 kalça, 1 omuz; [a] 0 ön, ±π/2 yanlar.
  (_V, _V) _skin(double t, double a) {
    final b = look.bulk;
    // (t, en, derinlik)
    const prof = [(0.0, 0.158, 0.115), (0.28, 0.142, 0.1), (0.62, 0.178, 0.122), (0.88, 0.205, 0.128), (1.06, 0.165, 0.085)];
    var i = 0;
    while (i < prof.length - 2 && t > prof[i + 1].$1) {
      i++;
    }
    final p = prof[i], q = prof[i + 1], k = ((t - p.$1) / (q.$1 - p.$1)).clamp(0.0, 1.0);
    final hw = (p.$2 + (q.$2 - p.$2) * k) * b * _m, dp = (p.$3 + (q.$3 - p.$3) * k) * (0.5 + b * 0.5) * _m;
    final o = _mix(w[_J.pelvis], w[_J.chest], t);
    final ax = _mix(_px, _cx, t.clamp(0.0, 1.0)), f = _mix(_pf, _cf, t.clamp(0.0, 1.0));
    final n = _add(_mul(ax, sin(a)), _mul(f, cos(a)));
    return (_add(o, _add(_mul(ax, sin(a) * hw), _mul(f, cos(a) * dp))), n);
  }

  /// Yüzeydeki çizginin kameraya bakan kısmı.
  void _mark(List<(double, double)> pts, double width, Color col, {bool cut = true}) {
    final v = <Offset>[];
    void end() {
      if (v.length > 1) c.drawPoints(PointMode.polygon, v, Paint()..color = col..strokeWidth = max(0.7, width * u)..strokeCap = cut ? StrokeCap.butt : StrokeCap.round);
      v.clear();
    }

    for (final (t, a) in pts) {
      final (p, n) = _skin(t, a);
      // Yüz kameraya dönük mü?
      if (n.$1 * cam.fx * cam.cosP + n.$2 * cam.fy * cam.cosP - n.$3 * cam.sinP < 0.02) {
        v.add(_at(p));
      } else {
        end();
      }
    }
    end();
  }

  Path _torso(double from, double to, {double grow = 0}) {
    final pts = <Offset>[];
    for (final t in [from, (from + to) / 2 - 0.08, (from + to) / 2 + 0.2, to]) {
      for (final (x, y) in _circle) {
        final (p, _) = _skin(t, atan2(x, y));
        pts.add(_at(p));
      }
    }
    final h = _hull(pts);
    if (grow <= 0) return Path()..addPolygon(h, true);
    final mid = h.fold(Offset.zero, (Offset a, b) => a + b) / h.length.toDouble();
    return Path()..addPolygon([for (final p in h) p + (p - mid) / max(1, (p - mid).distance) * grow], true);
  }

  void _shade(Path path, Color col) {
    final b = path.getBounds();
    c.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_tone(col, 1.1), _tone(col, 1.0), _tone(col, 0.74)],
          stops: const [0, 0.45, 1],
        ).createShader(b),
    );
  }

  bool get _gi => look.role == 0 && look.disc.whiteSuit;

  void _leg(int i) {
    final hip = s[_J.hip + i], kn = s[_J.kn + i], ft = s[_J.ft + i], toe = s[_J.toe + i];
    final b = 0.7 + look.bulk * 0.3, d = look.disc;
    final cloth = look.role > 0 || _gi;
    final r0 = u * (cloth ? 0.1 : 0.092) * b, r1 = u * (cloth ? 0.082 : 0.062) * b, r2 = u * (cloth ? 0.075 : 0.04) * b;
    final foot = u * 0.045;
    _outline(hip, kn, r0, r1);
    _outline(kn, ft, r1, r2);
    _outline(ft, toe, foot, foot * 0.8);
    final leg = look.role == 1 ? const Color(0xFF1B1C22) : (look.role == 2 ? const Color(0xFF2A3448) : (_gi ? look.gi : look.skin));
    final shoe = switch (d) {
      _ when look.role > 0 => const Color(0xFF101014),
      Discipline.boxing => Mesh3D.shade(look.kit, 0.9),
      Discipline.wrestling || Discipline.fencing => const Color(0xFFE9EBEF),
      _ => look.skin,
    };
    _seg(ft, toe, foot, foot * 0.8, shoe);
    _seg(kn, ft, r1, r2, leg);
    if (!cloth) {
      // Baldır kası
      final m = Offset.lerp(kn, ft, 0.32)!;
      _seg(m, Offset.lerp(kn, ft, 0.5)!, r1 * 0.98, r1 * 0.72, leg);
      if (d == Discipline.boxing || d == Discipline.wrestling) _seg(Offset.lerp(kn, ft, 0.55)!, ft, r2 * 1.5, r2 * 1.18, shoe); // uzun konçlu bot
    }
    _seg(hip, kn, r0, r1, leg);
    if (cloth) return;
    if (d == Discipline.wrestling) return _seg(hip, Offset.lerp(hip, kn, 0.55)!, r0 * 1.04, r0 * 0.92, look.kit);
    // Şort paçası: boksta bol ve uzun, MMA'da dar ve kısa
    final box = d == Discipline.boxing;
    final end = Offset.lerp(hip, kn, box ? 0.78 : 0.45)!;
    final a = r0 * (box ? 1.22 : 1.06), e = r0 * (box ? 1.34 : 1.02);
    c.drawPath(_cap(hip, end, a, e), _fill..color = _tone(look.kit, 0.78));
    c.drawPath(_cap(hip + Offset(-a, -a) * 0.18, end + Offset(-e, -e) * 0.18, a * 0.8, e * 0.8), _fill..color = _tone(look.kit, 1.0));
    if (box) c.drawLine(hip, end, Paint()..color = look.trim.withValues(alpha: 0.85)..strokeWidth = u * 0.035);
  }

  void _arm(int i) {
    final sh = s[_J.sh + i], el = s[_J.el + i], ha = s[_J.ha + i];
    final b = 0.45 + look.bulk * 0.55, d = look.disc;
    final cloth = look.role > 0 || (_gi && true);
    final r0 = u * (cloth ? 0.074 : 0.066) * b, r1 = u * (cloth ? 0.066 : 0.047) * b, r2 = u * (cloth ? 0.058 : 0.034) * b;
    final sleeve = look.role == 1 ? const Color(0xFFF4F5F7) : (look.role == 2 ? look.kit : (_gi ? look.gi : look.skin));
    final gloved = look.role == 0 && d.gloves, box = gloved && d == Discipline.boxing;
    final hr = u * (box ? 0.088 : (gloved ? 0.056 : 0.045));
    final dir = ha - el, dl = max(1.0, dir.distance), hc = ha + dir / dl * hr * 0.35;
    _outline(sh, el, r0, r1);
    _outline(el, ha, r1, r2);
    c.drawCircle(hc, hr + line, _fill..color = _ink);
    _seg(el, ha, r1, r2, sleeve);
    _seg(sh, el, r0, r1, sleeve);
    if (!cloth) {
      // Omuz başı ve pazı
      _seg(sh, Offset.lerp(sh, el, 0.18)!, r0 * 1.2, r0 * 1.08, sleeve);
      final m = Offset.lerp(sh, el, 0.55)!;
      c.drawCircle(m + const Offset(-0.18, -0.2) * r0, r0 * 0.62, _fill..color = _tone(sleeve, 1.08));
    } else if (look.role == 0 && d == Discipline.judo) {
      _seg(Offset.lerp(el, ha, 0.72)!, ha, r2 * 0.6, r2 * 0.6, look.skin);
    }
    if (box) {
      // Bilek bandı, eldiven, başparmak ve parlama
      final wr = ha - dir / dl * hr * 0.55, n = Offset(-dir.dy, dir.dx) / dl;
      c.drawLine(wr + n * hr * 0.72, wr - n * hr * 0.72, Paint()..color = _tone(Colors.white, 0.95)..strokeWidth = hr * 0.5);
      c.drawCircle(hc, hr, _fill..color = _tone(look.glove, 0.78));
      c.drawCircle(hc + const Offset(-0.14, -0.16) * hr, hr * 0.82, _fill..color = _tone(look.glove, 1.0));
      c.drawCircle(hc + n * hr * 0.62 - dir / dl * hr * 0.1, hr * 0.36, _fill..color = _tone(look.glove, 0.9));
      c.drawOval(Rect.fromCenter(center: hc + const Offset(-0.36, -0.42) * hr, width: hr * 0.5, height: hr * 0.32), _fill..color = const Color(0x88FFFFFF));
    } else {
      final col = gloved || d.sword && look.role == 0 ? (d.sword ? const Color(0xFFF4F5F7) : look.glove) : look.skin;
      c.drawCircle(hc, hr, _fill..color = _tone(col, 0.82));
      c.drawCircle(hc + const Offset(-0.16, -0.18) * hr, hr * 0.78, _fill..color = _tone(col, 1.02));
      if (gloved) c.drawCircle(hc + dir / dl * hr * 0.6, hr * 0.5, _fill..color = _tone(look.skin, 0.95)); // parmaklar açıkta
    }
  }

  void _trunk() {
    final d = look.disc, body = _torso(0.0, 1.06);
    c.drawPath(_torso(0.0, 1.06, grow: line), _fill..color = _ink);
    // Boyun
    final nk = s[_J.neck], hd = s[_J.head];
    final nr = u * 0.058 * (0.6 + look.bulk * 0.4);
    _outline(Offset.lerp(s[_J.chest], nk, 0.6)!, Offset.lerp(nk, hd, 0.5)!, nr * 1.25, nr);
    _seg(Offset.lerp(s[_J.chest], nk, 0.6)!, Offset.lerp(nk, hd, 0.5)!, nr * 1.25, nr, look.skin);
    final dark = _tone(look.skin, 0.62).withValues(alpha: 0.75);
    List<(double, double)> arc(double t, double a, double b, [double sag = 0]) => [for (var i = 0; i <= 10; i++) (t - sag * sin(pi * i / 10), a + (b - a) * i / 10)];

    if (look.role > 0) {
      _shade(body, look.role == 1 ? const Color(0xFFF4F5F7) : look.kit);
      if (look.role == 1) {
        _mark([(1.0, -0.16), (0.97, 0.16)], 0.05, const Color(0xFF111114)); // papyon
        for (final t in [0.8, 0.6, 0.4]) {
          _mark(arc(t, -0.06, 0.06), 0.018, const Color(0x66000000));
        }
        _mark(arc(0.05, -pi, pi), 0.05, const Color(0xFF111114));
      } else {
        _mark(arc(0.78, -0.7, 0.7), 0.03, look.trim);
      }
      return;
    }
    if (_gi) {
      _shade(body, look.gi);
      if (d == Discipline.judo || d == Discipline.fencing) {
        if (d == Discipline.judo) {
          _mark([for (var i = 0; i <= 8; i++) (1.04 - i * 0.1, -0.42 + i * 0.06)], 0.045, look.kit);
          _mark([for (var i = 0; i <= 8; i++) (1.04 - i * 0.1, 0.42 - i * 0.06)], 0.045, look.kit);
          _mark(arc(0.2, -pi, pi), 0.06, const Color(0xFF16161B)); // kuşak
          _mark([(0.18, 0.06), (-0.12, 0.14)], 0.035, const Color(0xFF16161B), cut: false);
        } else {
          _mark([for (var i = 0; i <= 8; i++) (1.0 - i * 0.1, 0.34)], 0.02, const Color(0x55000000));
          _mark(arc(0.5, -0.4, 1.2), 0.03, look.kit);
        }
      } else {
        // Taekwondo gövde koruyucusu
        _shade(_torso(0.16, 0.94, grow: u * 0.02), look.kit);
        for (final t in [0.34, 0.52, 0.7]) {
          _mark(arc(t, -pi, pi), 0.012, const Color(0x55000000));
        }
        _mark(arc(0.55, -0.32, 0.32, -0.0), 0.16, const Color(0x66FFFFFF));
        _mark(arc(0.08, -pi, pi), 0.05, const Color(0xFF16161B));
      }
      return;
    }
    _shade(body, look.skin);
    // Göğüs, karın kasları, köprücük; arkada omurga ve kürek kemiği
    if (u > 40) {
      _mark(arc(0.72, -1.05, -0.06, 0.07), 0.014, dark);
      _mark(arc(0.72, 0.06, 1.05, 0.07), 0.014, dark);
      _mark([(0.98, 0), (0.72, 0), (0.45, 0), (0.24, 0)], 0.012, dark);
      for (final t in [0.54, 0.42, 0.31]) {
        _mark(arc(t, -0.42, 0.42), 0.009, dark.withValues(alpha: 0.5));
      }
      _mark(arc(0.96, -0.95, -0.12, 0.03), 0.01, dark.withValues(alpha: 0.5));
      _mark(arc(0.96, 0.12, 0.95, 0.03), 0.01, dark.withValues(alpha: 0.5));
      _mark([(0.95, pi), (0.6, pi), (0.25, pi)], 0.016, dark);
      _mark([(0.92, pi - 0.55), (0.7, pi - 0.35), (0.62, pi - 0.7)], 0.01, dark.withValues(alpha: 0.6));
      _mark([(0.92, pi + 0.55), (0.7, pi + 0.35), (0.62, pi + 0.7)], 0.01, dark.withValues(alpha: 0.6));
    }
    if (sweat > 0.1) {
      _mark(arc(0.86, -0.75, -0.45), 0.02, Color.fromRGBO(255, 255, 255, 0.35 * sweat), cut: false);
      _mark(arc(0.6, -0.9, -0.75), 0.014, Color.fromRGBO(255, 255, 255, 0.25 * sweat), cut: false);
    }
    if (d == Discipline.wrestling) {
      // Mayo: askılar, göğüs altından aşağısı forma
      _shade(_torso(0.0, 0.7), look.kit);
      _mark([for (var i = 0; i <= 5; i++) (0.62 + i * 0.09, -0.62)], 0.07, look.kit);
      _mark([for (var i = 0; i <= 5; i++) (0.62 + i * 0.09, 0.62)], 0.07, look.kit);
      _mark([for (var i = 0; i <= 5; i++) (0.62 + i * 0.09, pi - 0.35)], 0.07, look.kit);
      _mark([for (var i = 0; i <= 5; i++) (0.62 + i * 0.09, pi + 0.35)], 0.07, look.kit);
      _mark([for (var i = 0; i <= 8; i++) (0.02 + i * 0.08, pi / 2)], 0.03, look.trim);
      _mark([for (var i = 0; i <= 8; i++) (0.02 + i * 0.08, -pi / 2)], 0.03, look.trim);
      return;
    }
    // Şortun beli
    _shade(_torso(-0.06, d == Discipline.boxing ? 0.2 : 0.12, grow: u * 0.008), look.kit);
    _mark(arc(d == Discipline.boxing ? 0.18 : 0.1, -pi, pi), d == Discipline.boxing ? 0.06 : 0.035, look.trim);
    if (d == Discipline.boxing && u > 60) _mark(arc(0.18, -0.35, 0.35), 0.022, look.kit);
  }

  void _headNow() {
    final hd = s[_J.head], nk = s[_J.neck];
    final up = hd - nk, a = up.distance < 0.5 ? 0.0 : atan2(up.dx, -up.dy);
    final f = _unit(_sub(w[_J.face], w[_J.head]));
    final away = f.$1 * cam.fx * cam.cosP + f.$2 * cam.fy * cam.cosP - f.$3 * cam.sinP;
    // Yüzün ekrandaki yönü, kafanın kendi eksenine göre
    final sx = f.$1 * -cam.fy + f.$2 * cam.fx, sy = -((f.$1 * cam.fx + f.$2 * cam.fy) * cam.sinP + f.$3 * cam.cosP);
    final right = sx * cos(a) + sy * sin(a);
    final size = u * 0.42;
    c.save();
    c.translate(hd.dx, hd.dy);
    c.rotate(a);
    paintHead(c, Offset(0, -u * 0.02), size, look.name, away: away, right: right);
    final sd = right >= 0 ? 1.0 : -1.0, side = away.abs() < 0.55 && right.abs() > 0.3;
    if (look.role == 0 && look.disc == Discipline.taekwondo) {
      // Koruyucu kask: alın, tepe ve kulaklar
      final p = Paint()..color = look.kit;
      final box = Rect.fromCenter(center: Offset(0, -u * 0.02 - size * 0.24), width: size * 0.92, height: size * 0.42);
      c.drawRRect(RRect.fromRectAndCorners(box.inflate(line), topLeft: Radius.circular(size * 0.3), topRight: Radius.circular(size * 0.3)), Paint()..color = _ink);
      c.drawRRect(RRect.fromRectAndCorners(box, topLeft: Radius.circular(size * 0.3), topRight: Radius.circular(size * 0.3)), p);
      final ear = side ? [Offset(-sd * size * 0.16, size * 0.1)] : [Offset(-size * 0.42, size * 0.1), Offset(size * 0.42, size * 0.1)];
      for (final e in ear) {
        c.drawRect(Rect.fromCenter(center: e, width: size * (side ? 0.34 : 0.14), height: size * 0.36), p);
      }
      c.drawLine(Offset(-size * 0.3, -size * 0.36), Offset(size * 0.1, -size * 0.36), Paint()..color = const Color(0x66FFFFFF)..strokeWidth = size * 0.06);
    } else if (look.role == 0 && look.disc.sword) {
      final m = Rect.fromCenter(center: Offset(side ? sd * size * 0.06 : 0, -u * 0.01), width: size * 0.84, height: size * 0.96);
      c.drawOval(m.inflate(line), Paint()..color = _ink);
      c.drawOval(m, Paint()..color = const Color(0xFFE9EBEF));
      final g = side ? Rect.fromLTRB(sd > 0 ? m.center.dx - size * 0.06 : m.left, m.top + size * 0.08, sd > 0 ? m.right : m.center.dx + size * 0.06, m.bottom - size * 0.1) : m.deflate(size * 0.08);
      if (away < 0.4) {
        c.drawOval(g, Paint()..color = const Color(0xFF3A3F48));
        final mesh = Paint()..color = const Color(0x55FFFFFF)..strokeWidth = 0.6;
        for (var i = 1; i < 6; i++) {
          final xx = g.left + g.width * i / 6, yy = g.top + g.height * i / 6;
          c.drawLine(Offset(xx, g.top + g.height * 0.14), Offset(xx, g.bottom - g.height * 0.14), mesh);
          c.drawLine(Offset(g.left + g.width * 0.12, yy), Offset(g.right - g.width * 0.12, yy), mesh);
        }
      }
    } else if (swell > 0.3 && away < 0.4) {
      // Yıpranan göz çevresi hafif morarır, yanak kızarır
      final k = ((swell - 0.3) / 0.7).clamp(0.0, 1.0);
      final eye = Offset(side ? sd * size * 0.2 : -size * 0.17, size * 0.0);
      c.drawOval(Rect.fromCenter(center: eye, width: size * 0.2, height: size * 0.15), Paint()..color = Color.fromRGBO(96, 40, 92, 0.5 * k));
      c.drawOval(Rect.fromCenter(center: eye + Offset(side ? -sd * size * 0.06 : size * 0.34, size * 0.17), width: size * 0.2, height: size * 0.12), Paint()..color = Color.fromRGBO(200, 60, 60, 0.4 * k));
    }
    c.restore();
  }

  void _sword(int i, _V aim) {
    final h = w[_J.ha + i], d = _unit(_sub(aim, h));
    final tip = _add(h, _mul(d, 0.9 * _m)), a = _at(_add(h, _mul(d, 0.06 * _m))), b = _at(tip);
    c.drawLine(a, b, Paint()..color = _ink..strokeWidth = max(2.4, u * 0.03)..strokeCap = StrokeCap.round);
    c.drawLine(a, b, Paint()..color = const Color(0xFFE4E8EE)..strokeWidth = max(1.1, u * 0.014)..strokeCap = StrokeCap.round);
    c.drawCircle(a, u * 0.055, Paint()..color = _ink);
    c.drawCircle(a, u * 0.055 - line * 0.7, Paint()..color = const Color(0xFFB8BEC8));
    c.drawCircle(b, max(1.4, u * 0.014), Paint()..color = const Color(0xFFE5484D));
  }

  /// Yerdeki gölge: gövdenin altında, yatınca uzar.
  void shadow(double z) {
    Offset g(int i) => cam.at(Offset(w[i].$1, w[i].$2), z);
    final a = g(_J.head), b = Offset.lerp(g(_J.ft), g(_J.ft + 1), 0.5)!, mid = g(_J.pelvis);
    final high = ((w[_J.pelvis].$3 - z) / _m - 0.9).clamp(0.0, 1.0);
    final r = u * 0.34 * (1 - high * 0.35);
    c.save();
    c.translate(mid.dx, mid.dy);
    c.scale(1, max(0.24, cam.sinP));
    final p = Paint()..color = Color.fromRGBO(0, 0, 0, 0.3 * (1 - high * 0.5));
    Offset q(Offset o) => Offset(o.dx - mid.dx, (o.dy - mid.dy) / max(0.24, cam.sinP));
    c.drawPath(_cap(q(a), q(b), r * 0.8, r * 1.05), p);
    c.drawPath(_cap(q(a), q(b), r * 0.5, r * 0.7), p);
    c.restore();
  }

  void paint({_V? blade}) {
    final parts = <(double, void Function())>[
      ((_depth(_J.pelvis) + _depth(_J.chest)) / 2, _trunk),
      (_depth(_J.head) - 0.02 * _m, _headNow),
    ];
    for (var i = 0; i < 2; i++) {
      parts.add(((_depth(_J.hip + i) + _depth(_J.kn + i)) / 2 + 0.05 * _m, () => _leg(i)));
      parts.add(((_depth(_J.sh + i) + _depth(_J.el + i) * 2 + _depth(_J.ha + i)) / 4 - 0.03 * _m, () => _arm(i)));
    }
    if (blade != null) {
      final i = blade.$1 > 0.5 ? 1 : 0;
      final to = _bladeAim!;
      parts.add((_depth(_J.ha + i) - 0.05 * _m, () => _sword(i, to)));
    }
    parts.sort((a, b) => b.$1.compareTo(a.$1));
    for (final (_, f) in parts) {
      f();
    }
  }

  _V? _bladeAim;

  /// Kılıç: öndeki elden rakibin gövdesine.
  void paintArmed(int hand, _V aim) {
    _bladeAim = aim;
    paint(blade: (hand.toDouble(), 0, 0));
  }
}
