part of 'combat_match.dart';

/// Dövüşçünün yerel uzayı: x sağ, y öne (rakibe), z yukarı; metre.
/// Duruş, darbe, savunma, düşüş, atış: hepsi eklem hedefleriyle kurulur,
/// kareler arasında yumuşatılır; keskin geçiş olmaz.
class _Body {
  List<V3>? last;
  double stepT = 0;

  static List<V3> build(_F x, _F o, _CSim sim) {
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
    final feet = <V3>[(0, 0, 0), (0, 0, 0)];
    final wide = grapple ? 0.24 : 0.13;
    feet[li] = (lead * wide, d.sword ? 0.42 : (grapple ? 0.18 : 0.26), 0.07);
    feet[ri] = (rear * (wide + 0.05), d.sword ? -0.34 : (grapple ? -0.12 : -0.26), 0.07);
    final knee = <V3>[(-0.35, 1, 0.15), (0.35, 1, 0.15)];
    final elbow = <V3>[(-0.5, -0.1, -1), (0.5, -0.1, -1)];

    // --- ayak oyunu
    final sp = x.vel.distance;
    if (sp > 0.15 && !x.lying) {
      final f = x.fwd;
      final vy = (x.vel.dx * f.dx + x.vel.dy * f.dy), vx = -x.vel.dx * f.dy + x.vel.dy * f.dx;
      final k = min(1.0, sp / 1.6), ph = t * (7 + sp * 1.6);
      for (var i = 0; i < 2; i++) {
        final s = sin(ph + i * pi);
        final len = 0.13 * k;
        feet[i] = vAdd(feet[i], (vx / sp * s * len, vy / sp * s * len, max(0.0, cos(ph + i * pi)) * 0.09 * k));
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
    hl = vAdd(hl, (0, sin(t * 4.1) * 0.012, sin(t * 4.7) * 0.014 - drop + breathe));
    hr = vAdd(hr, (0, sin(t * 3.7 + 1) * 0.01, sin(t * 4.3 + 2) * 0.012 - drop + breathe));

    // Gövde hedefleri (yerel, mutlak): saldırı bunları değiştirir
    final hands = <V3?>[null, null]; // mutlak el hedefi (varsa)
    final legs = <V3?>[null, null];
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
      final k = (q < 0.2 ? q / 0.2 : 1 - ease01((q - 0.2) / 0.8)) * (x.hurtHard ? 1.0 : 0.55);
      switch (x.hurtZone) {
        case _Zone.head:
          headS += x.hurtSide * 0.13 * k;
          headF -= 0.15 * k;
          headZ -= 0.02 * k;
          headTurn += x.hurtSide * 1.1 * k;
          lean -= 0.3 * k;
          twist += x.hurtSide * 0.45 * k;
          hl = vAdd(hl, (0, 0.02, -0.2 * k));
          hr = vAdd(hr, (0, 0.02, -0.16 * k));
        case _Zone.body:
          lean += 0.42 * k;
          py -= 0.14 * k;
          pz -= 0.07 * k;
          headF += 0.05 * k;
          hl = vAdd(hl, (0, -0.08 * k, -0.32 * k));
          hr = vAdd(hr, (0, -0.02 * k, -0.34 * k));
        case _Zone.leg:
          pz -= 0.08 * k;
          bend += lead * 0.2 * k;
          feet[li] = vAdd(feet[li], (rear * 0.12 * k, -0.08 * k, 0.1 * k));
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
      final e = el < wu ? (p < 0.38 ? -sin(p / 0.38 * pi / 2) * 0.2 : -0.2 + 1.2 * pow((p - 0.38) / 0.62, 1.7).toDouble()) : (q < 0.12 ? 1.0 : 1 - ease01((q - 0.12) / 0.88));
      final pos = max(0.0, e), arc = sin(pi * pos);
      final reach = max(0.45, dist);
      void hand(int i, V3 to, V3 ctrl, {double turn = 0, double leanTo = 0, double drop = 0, double hipTurn = 0}) {
        // Hedef gard elinden değil, gövdeden hesaplanınca kol uzunluğu yetmezse IK kısaltır
        final g = i == li ? hl : hr;
        final from = (g.$1, g.$2 + headF, pz + 0.46 + 0.1 + headZ + g.$3);
        hands[i] = vAdd(vMix(from, to, e), vMul(ctrl, arc));
        twist += turn * e;
        hipTwist += (hipTurn == 0 ? turn * 0.7 : hipTurn) * e;
        lean += leanTo * pos;
        pz -= drop * arc;
      }

      void kick(int i, V3 to, V3 ctrl, {double turn = 0, double leanTo = 0, double side = 0}) {
        legs[i] = vAdd(vMix(feet[i], to, pos), vMul(ctrl, arc));
        knee[i] = ((i == 0 ? -1 : 1) * 0.9, 0.7, 0.6);
        hipTwist += turn * pos;
        twist += turn * 0.45 * pos;
        lean += leanTo * pos;
        bend += side * pos;
        pz += 0.05 * pos;
        // Destek ayağı merkeze gelir, kollar dengeler
        final s = 1 - i;
        feet[s] = vMix(feet[s], (feet[s].$1 * 0.3, 0.04, 0.07), pos);
        final j = i; // tekme atan yanın eli aşağı savrulur
        final g = j == li ? hl : hr;
        final w = vAdd(g, (0, -0.35 * pos, -0.4 * pos));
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
          feet[li] = vAdd(feet[li], (0, 0.08 * pos, 0.03 * arc));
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
          final k = vMix((rear * 0.18, -0.26, 0.07), (rear * 0.06, reach - 0.62, 0.62), pos);
          legs[ri] = vAdd(k, (0, -0.1 * arc, 0.06 * arc));
          knee[ri] = (0, 1, 0.8);
          lean -= 0.3 * pos;
          pz += 0.08 * pos;
          py += 0.1 * pos;
          hands[li] = vMix((lead * 0.13, 0.35, 1.4), (lead * 0.1, reach - 0.05, 1.45), pos);
          hands[ri] = vMix((rear * 0.1, 0.2, 1.4), (rear * 0.1, reach - 0.05, 1.45), pos);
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
          final turn = el < wu ? ease01(p * 1.05) : 1.0;
          spin = lead * 2 * pi * turn;
          final k = el < wu ? ease01((p - 0.62) / 0.38) : 1 - ease01(q);
          final high = m.a == _A.spinHook;
          legs[ri] = vAdd(vMix(feet[ri], (0, reach - 0.08, high ? dz : 1.1), k), (rear * 0.2 * sin(pi * k), 0, 0.2 * sin(pi * k)));
          knee[ri] = (rear * 0.5, 1, 0.6);
          lean -= (high ? 0.5 : 0.36) * k;
          pz += 0.06 * k + (d == Discipline.taekwondo ? 0.12 * sin(pi * p) : 0);
        case _A.shoot:
          pz -= 0.36 * pos;
          lean += 0.75 * pos;
          headF += 0.1 * pos;
          hands[0] = vMix((-0.2, 0.4, 1.1), (-0.2, reach, 0.62), pos);
          hands[1] = vMix((0.2, 0.4, 1.1), (0.2, reach, 0.62), pos);
          feet[li] = vAdd(feet[li], (0, 0.18 * pos, 0));
          feet[ri] = vAdd(feet[ri], (0, -0.2 * pos, 0));
        case _A.grip || _A.snap:
          final s = m.a == _A.snap ? 0.3 * sin(pi * pos) : 0.0;
          hands[0] = vMix((-0.2, 0.42, 1.2), (-0.17, reach - 0.12 - s, 1.32), pos);
          hands[1] = vMix((0.2, 0.42, 1.2), (0.17, reach - 0.12 - s, 1.18), pos);
          lean += 0.1 * pos;
        case _A.suplex || _A.lift:
          final up = el < wu ? 0.0 : ease01(q * 1.5), back = q > 0.7 ? ease01((q - 0.7) / 0.3) : 0.0;
          hands[0] = (-0.16, 0.5 - 0.25 * up, 1.0 + 0.45 * up);
          hands[1] = (0.16, 0.5 - 0.25 * up, 1.0 + 0.45 * up);
          pz -= 0.16 * ease01(p) * (1 - up) + 0.12 * up * (1 - back);
          py += 0.12 * up * (1 - back);
          lean += (0.2 * p * (1 - up) - 1.25 * up) * (1 - back);
          headF -= 0.12 * up * (1 - back);
        case _A.shoulder || _A.hip:
          // İçeri dönüp sırtına alır, öne eğilerek aşırır
          final turn = el < wu ? ease01(p * 1.1) : 1.0, over = el < wu ? 0.0 : ease01(q * 1.7), back = q > 0.75 ? ease01((q - 0.75) / 0.25) : 0.0;
          spin = pi * turn;
          pz -= 0.2 * turn * (1 - over);
          lean += (0.25 * turn + 0.95 * over) * (1 - back);
          hands[0] = vMix((-0.2, 0.4, 1.3), (-0.12, 0.35 + 0.15 * over, 1.25 - 0.6 * over), turn);
          hands[1] = vMix((0.2, 0.4, 1.3), (0.14, 0.32 + 0.2 * over, 1.35 - 0.7 * over), turn);
          feet[0] = vMix(feet[0], (-0.2, 0.02, 0.07), turn);
          feet[1] = vMix(feet[1], (0.2, 0.02, 0.07), turn);
          if (m.a == _A.hip) {
            legs[1] = vMix(feet[1], (0.2, -0.55, 0.75), over * (1 - back));
            knee[1] = (0.2, 0.4, -0.6);
          }
        case _A.trip:
          final k = el < wu ? ease01(p) : 1 - ease01(q);
          legs[ri] = vAdd(vMix(feet[ri], (lead * 0.05, reach - 0.05, 0.22), k), (rear * 0.25 * sin(pi * k), 0, 0.05));
          hands[0] = vMix((-0.2, 0.42, 1.2), (-0.16, reach + 0.05, 1.25), k);
          hands[1] = vMix((0.2, 0.42, 1.2), (0.16, reach + 0.05, 1.3), k);
          lean += 0.3 * k;
        case _A.lunge || _A.lowLunge || _A.cut || _A.fleche:
          final long = m.a == _A.fleche;
          final z = m.a == _A.lowLunge ? 0.95 : (m.a == _A.cut ? 1.5 : 1.3);
          hands[li] = vAdd(vMix((lead * 0.06, 0.48, 1.12), (0, 0.98, z), e), (0, 0, m.a == _A.cut ? 0.35 * arc : 0));
          hands[ri] = vMix((rear * 0.34, -0.38, 1.38), (rear * 0.2, -0.72, 1.0), pos);
          pz -= (long ? 0.05 : 0.2) * pos;
          py += 0.24 * pos;
          lean += (long ? 0.55 : 0.22) * pos;
          feet[li] = vAdd(feet[li], (0, 0.42 * pos, 0.12 * arc));
          feet[ri] = vAdd(feet[ri], (0, (long ? 0.5 : -0.22) * pos, long ? 0.2 * arc : 0));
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
      final hit = m == null ? 0.0 : (el < wu ? ease01(el / wu) : 1 - ease01((el - wu) / max(0.01, x.total - wu)));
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
          hands[i] = vAdd(vMix(((i == 0 ? -1 : 1) * 0.24, 0.45, 0.85), (0.02, m == _A.gnp ? 0.98 : 0.8, 0.24), hit), (0, -0.1 * w, 0.35 * w));
          lean += 0.42 * hit;
          twist = (i == 0 ? -1 : 1) * -0.6 * hit;
        } else if (m == _A.gnpBody || m == _A.gnpRib) {
          // Doğrulup yandan karaciğere, kaburgaya
          final i = m == _A.gnpBody ? x.chain % 2 : 1, sd = i == 0 ? -1.0 : 1.0;
          final w = el < wu ? sin(pi * (el / wu)) : 0.0;
          hands[i] = vAdd(vMix((sd * 0.34, 0.35, 0.8), (sd * 0.14, m == _A.gnpBody ? 0.62 : 0.5, 0.24), hit), (sd * 0.22 * w, -0.05 * w, 0.2 * w));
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
            return framePose(pelvis: (px, py, pz), chest: (0.82, 0.64, 0.24 + j), head: (1.08, 0.66, 0.34), feet: [(-0.32, 0.46, 0.34), (-0.32, 0.86, 0.34)], hands: [(0.62, 0.5 + j, 0.46), (0.62, 0.74 + j, 0.46)], knee: const [(0, 0, 1), (0, 0, 1)], elbow: const [(0, -1, 0.3), (0, 1, 0.3)], face: (-0.6, 0, 0.8), chestF: (0, 0, 1), across: (0, 1, 0));
          }
          if (x.lockKind == _Lock.kimura) {
            // Yan kontrol: göğsü rakibin göğsünde, iki eliyle bileğini arkasına büker
            return framePose(pelvis: (0.62, 0.62, 0.3), chest: (0.2, 0.68, 0.42 + j), head: (-0.06, 0.7, 0.52), feet: [(1.22, 0.92, 0.07), (1.2, 0.34, 0.07)], hands: [(-0.4, 0.86, 0.34 + j * 2), (-0.44, 0.6, 0.3 - j * 2)], knee: const [(0, 0.2, -1), (0, -0.2, -1)], elbow: const [(-0.3, 1, 0.5), (-0.3, -1, 0.5)], face: (-0.6, 0, -0.8), chestF: (0, 0, -1), across: (0, -1, 0));
          }
          if (x.lockKind == _Lock.triangle) {
            // Üstte üçgen: bacakları boynunda kilitli, başını kendine çeker
            return framePose(pelvis: (0, 0.66, 0.42), chest: (0, 0.74, 0.84 + j), head: (0, 0.9, 1.1), feet: [(0.16, 1.2, 0.1), (-0.06, 1.24, 0.2)], hands: [(-0.08, 1.04, 0.36 + j), (0.1, 1.02, 0.36 + j)], knee: const [(-1, 0.4, 0), (1, 0.4, 0)], elbow: const [(-1, 0, 0), (1, 0, 0)], face: (0, 0.5, -0.8), chestF: (0, 0.9, -0.3), across: (1, 0, 0));
          }
          return framePose(pelvis: (0, 0.02, 0.36), chest: (0.04, 0.5, 0.42 + j), head: (0.14, 0.76, 0.42), feet: feet, hands: [(-0.1, 0.96 + j, 0.2), (0.16, 0.94, 0.3 + j)], knee: knee, elbow: const [(-1, 0, 0.2), (1, 0, 0.2)], face: (0, 0.6, -0.8), chestF: (0, 0.2, -1), across: (1, 0, 0));
        }
      } else {
        // Yan kontrol: göğsüyle rakibin göğsüne basar
        final press = x.lock > 0 ? 1.0 : 0.35 + hit * 0.5;
        final j = sin(t * 12) * 0.014 * press;
        return framePose(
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
          tilt = 1.5 * pi * ease01(q * 0.95);
          tiltAt = 0.95;
          lift = sin(pi * min(1, q * 1.05)) * 0.62 - 0.82 * q * q;
          lean = 0.5 * sin(pi * q);
          feet[0] = (-0.16, 0.18, 0.3);
          feet[1] = (0.2, 0.02, 0.2);
          hands[0] = (-0.45, 0.35, 1.5);
          hands[1] = (0.42, 0.4, 1.35);
          return placePose(standPose(px, py, pz + 0.06, lean, bend, twist, hipTwist, headF, headS, headZ, 0, feet, hands, hl, hr, knee, elbow, li), tilt, tiltAt, lift, 0, 0, 0);
        }
        lay = ease01(q * 1.1);
      } else if (x.down) {
        lay = ease01(x.downT / 0.42);
        final up = _CSim.upAt(x);
        if (up < 90 && !sim.ko) lay *= 1 - ease01((x.downT - (up * 0.45 - 1.15)) / 1.0);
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
      feet[0] = vMix(feet[0], (-0.2, 0.0, out ? 0.1 : 0.42), a);
      feet[1] = vMix(feet[1], (0.24, 0.0, out ? 0.3 : 0.38), a);
      knee[0] = (-0.3, 1, 0);
      knee[1] = (0.35, 1, 0);
      if (out) {
        hands[0] = vMix((-0.2, 0.3, 1.3), (-0.66, 0.0, 1.5), a);
        hands[1] = vMix((0.2, 0.3, 1.3), (0.6, 0.0, 1.05), a);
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
          feet[0] = vAdd(feet[0], (0, max(0.0, j) * 2.5, j));
        }
      }
    }
    return placePose(standPose(px, py, pz, lean, bend, twist, hipTwist, headF, headS, headZ, headTurn, feet, hands, hl, hr, knee, elbow, li, legs), tilt, tiltAt, lift, shiftY, shiftX, spin);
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

class _BodyPainter extends FigurePainter {
  _BodyPainter(super.c, super.cam, super.j, this.look, super.org, super.fwd, super.z, super.k);
  final _Look look;
  @override
  double get bulk => look.bulk;
  @override
  String get face => look.name;

  bool get _gi => look.role == 0 && look.disc.whiteSuit;

  @override
  void leg(int i) {
    final hip = s[Joint.hip + i], kn = s[Joint.kn + i], ft = s[Joint.ft + i], toe = s[Joint.toe + i];
    final b = 0.7 + look.bulk * 0.3, d = look.disc;
    final cloth = look.role > 0 || _gi;
    final r0 = u * (cloth ? 0.1 : 0.092) * b, r1 = u * (cloth ? 0.082 : 0.062) * b, r2 = u * (cloth ? 0.075 : 0.04) * b;
    final foot = u * 0.045;
    outline(hip, kn, r0, r1);
    outline(kn, ft, r1, r2);
    outline(ft, toe, foot, foot * 0.8);
    final leg = look.role == 1 ? const Color(0xFF1B1C22) : (look.role == 2 ? const Color(0xFF2A3448) : (_gi ? look.gi : look.skin));
    final shoe = switch (d) {
      _ when look.role > 0 => const Color(0xFF101014),
      Discipline.boxing => Mesh3D.shade(look.kit, 0.9),
      Discipline.wrestling || Discipline.fencing => const Color(0xFFE9EBEF),
      _ => look.skin,
    };
    seg(ft, toe, foot, foot * 0.8, shoe);
    seg(kn, ft, r1, r2, leg);
    if (!cloth) {
      // Baldır kası
      final m = Offset.lerp(kn, ft, 0.32)!;
      seg(m, Offset.lerp(kn, ft, 0.5)!, r1 * 0.98, r1 * 0.72, leg);
      if (d == Discipline.boxing || d == Discipline.wrestling) seg(Offset.lerp(kn, ft, 0.55)!, ft, r2 * 1.5, r2 * 1.18, shoe); // uzun konçlu bot
    }
    seg(hip, kn, r0, r1, leg);
    if (cloth) return;
    if (d == Discipline.wrestling) return seg(hip, Offset.lerp(hip, kn, 0.55)!, r0 * 1.04, r0 * 0.92, look.kit);
    // Şort paçası: boksta bol ve uzun, MMA'da dar ve kısa
    final box = d == Discipline.boxing;
    final end = Offset.lerp(hip, kn, box ? 0.78 : 0.45)!;
    final a = r0 * (box ? 1.22 : 1.06), e = r0 * (box ? 1.34 : 1.02);
    c.drawPath(cap(hip, end, a, e), fill..color = tone(look.kit, 0.78));
    c.drawPath(cap(hip + Offset(-a, -a) * 0.18, end + Offset(-e, -e) * 0.18, a * 0.8, e * 0.8), fill..color = tone(look.kit, 1.0));
    if (box) c.drawLine(hip, end, Paint()..color = look.trim.withValues(alpha: 0.85)..strokeWidth = u * 0.035);
  }

  @override
  void arm(int i) {
    final sh = s[Joint.sh + i], el = s[Joint.el + i], ha = s[Joint.ha + i];
    final b = 0.45 + look.bulk * 0.55, d = look.disc;
    final cloth = look.role > 0 || (_gi && true);
    final r0 = u * (cloth ? 0.074 : 0.066) * b, r1 = u * (cloth ? 0.066 : 0.047) * b, r2 = u * (cloth ? 0.058 : 0.034) * b;
    final sleeve = look.role == 1 ? const Color(0xFFF4F5F7) : (look.role == 2 ? look.kit : (_gi ? look.gi : look.skin));
    final gloved = look.role == 0 && d.gloves, box = gloved && d == Discipline.boxing;
    final hr = u * (box ? 0.088 : (gloved ? 0.056 : 0.045));
    final dir = ha - el, dl = max(1.0, dir.distance), hc = ha + dir / dl * hr * 0.35;
    outline(sh, el, r0, r1);
    outline(el, ha, r1, r2);
    c.drawCircle(hc, hr + line, fill..color = figureInk);
    seg(el, ha, r1, r2, sleeve);
    seg(sh, el, r0, r1, sleeve);
    if (!cloth) {
      // Omuz başı ve pazı
      seg(sh, Offset.lerp(sh, el, 0.18)!, r0 * 1.2, r0 * 1.08, sleeve);
      final m = Offset.lerp(sh, el, 0.55)!;
      c.drawCircle(m + const Offset(-0.18, -0.2) * r0, r0 * 0.62, fill..color = tone(sleeve, 1.08));
    } else if (look.role == 0 && d == Discipline.judo) {
      seg(Offset.lerp(el, ha, 0.72)!, ha, r2 * 0.6, r2 * 0.6, look.skin);
    }
    if (box) {
      // Bilek bandı, eldiven, başparmak ve parlama
      final wr = ha - dir / dl * hr * 0.55, n = Offset(-dir.dy, dir.dx) / dl;
      c.drawLine(wr + n * hr * 0.72, wr - n * hr * 0.72, Paint()..color = tone(Colors.white, 0.95)..strokeWidth = hr * 0.5);
      c.drawCircle(hc, hr, fill..color = tone(look.glove, 0.78));
      c.drawCircle(hc + const Offset(-0.14, -0.16) * hr, hr * 0.82, fill..color = tone(look.glove, 1.0));
      c.drawCircle(hc + n * hr * 0.62 - dir / dl * hr * 0.1, hr * 0.36, fill..color = tone(look.glove, 0.9));
      c.drawOval(Rect.fromCenter(center: hc + const Offset(-0.36, -0.42) * hr, width: hr * 0.5, height: hr * 0.32), fill..color = const Color(0x88FFFFFF));
    } else {
      final col = gloved || d.sword && look.role == 0 ? (d.sword ? const Color(0xFFF4F5F7) : look.glove) : look.skin;
      c.drawCircle(hc, hr, fill..color = tone(col, 0.82));
      c.drawCircle(hc + const Offset(-0.16, -0.18) * hr, hr * 0.78, fill..color = tone(col, 1.02));
      if (gloved) c.drawCircle(hc + dir / dl * hr * 0.6, hr * 0.5, fill..color = tone(look.skin, 0.95)); // parmaklar açıkta
    }
  }

  @override
  void trunk() {
    final d = look.disc, body = torso(0.0, 1.06);
    c.drawPath(torso(0.0, 1.06, grow: line), fill..color = figureInk);
    // Boyun
    final nk = s[Joint.neck], hd = s[Joint.head];
    final nr = u * 0.058 * (0.6 + look.bulk * 0.4);
    outline(Offset.lerp(s[Joint.chest], nk, 0.6)!, Offset.lerp(nk, hd, 0.5)!, nr * 1.25, nr);
    seg(Offset.lerp(s[Joint.chest], nk, 0.6)!, Offset.lerp(nk, hd, 0.5)!, nr * 1.25, nr, look.skin);
    final dark = tone(look.skin, 0.62).withValues(alpha: 0.75);
    List<(double, double)> arc(double t, double a, double b, [double sag = 0]) => [for (var i = 0; i <= 10; i++) (t - sag * sin(pi * i / 10), a + (b - a) * i / 10)];

    if (look.role > 0) {
      shade(body, look.role == 1 ? const Color(0xFFF4F5F7) : look.kit);
      if (look.role == 1) {
        mark([(1.0, -0.16), (0.97, 0.16)], 0.05, const Color(0xFF111114)); // papyon
        for (final t in [0.8, 0.6, 0.4]) {
          mark(arc(t, -0.06, 0.06), 0.018, const Color(0x66000000));
        }
        mark(arc(0.05, -pi, pi), 0.05, const Color(0xFF111114));
      } else {
        mark(arc(0.78, -0.7, 0.7), 0.03, look.trim);
      }
      return;
    }
    if (_gi) {
      shade(body, look.gi);
      if (d == Discipline.judo || d == Discipline.fencing) {
        if (d == Discipline.judo) {
          mark([for (var i = 0; i <= 8; i++) (1.04 - i * 0.1, -0.42 + i * 0.06)], 0.045, look.kit);
          mark([for (var i = 0; i <= 8; i++) (1.04 - i * 0.1, 0.42 - i * 0.06)], 0.045, look.kit);
          mark(arc(0.2, -pi, pi), 0.06, const Color(0xFF16161B)); // kuşak
          mark([(0.18, 0.06), (-0.12, 0.14)], 0.035, const Color(0xFF16161B), cut: false);
        } else {
          mark([for (var i = 0; i <= 8; i++) (1.0 - i * 0.1, 0.34)], 0.02, const Color(0x55000000));
          mark(arc(0.5, -0.4, 1.2), 0.03, look.kit);
        }
      } else {
        // Taekwondo gövde koruyucusu
        shade(torso(0.16, 0.94, grow: u * 0.02), look.kit);
        for (final t in [0.34, 0.52, 0.7]) {
          mark(arc(t, -pi, pi), 0.012, const Color(0x55000000));
        }
        mark(arc(0.55, -0.32, 0.32, -0.0), 0.16, const Color(0x66FFFFFF));
        mark(arc(0.08, -pi, pi), 0.05, const Color(0xFF16161B));
      }
      return;
    }
    shade(body, look.skin);
    // Göğüs, karın kasları, köprücük; arkada omurga ve kürek kemiği
    if (u > 40) {
      mark(arc(0.72, -1.05, -0.06, 0.07), 0.014, dark);
      mark(arc(0.72, 0.06, 1.05, 0.07), 0.014, dark);
      mark([(0.98, 0), (0.72, 0), (0.45, 0), (0.24, 0)], 0.012, dark);
      for (final t in [0.54, 0.42, 0.31]) {
        mark(arc(t, -0.42, 0.42), 0.009, dark.withValues(alpha: 0.5));
      }
      mark(arc(0.96, -0.95, -0.12, 0.03), 0.01, dark.withValues(alpha: 0.5));
      mark(arc(0.96, 0.12, 0.95, 0.03), 0.01, dark.withValues(alpha: 0.5));
      mark([(0.95, pi), (0.6, pi), (0.25, pi)], 0.016, dark);
      mark([(0.92, pi - 0.55), (0.7, pi - 0.35), (0.62, pi - 0.7)], 0.01, dark.withValues(alpha: 0.6));
      mark([(0.92, pi + 0.55), (0.7, pi + 0.35), (0.62, pi + 0.7)], 0.01, dark.withValues(alpha: 0.6));
    }
    if (sweat > 0.1) {
      mark(arc(0.86, -0.75, -0.45), 0.02, Color.fromRGBO(255, 255, 255, 0.35 * sweat), cut: false);
      mark(arc(0.6, -0.9, -0.75), 0.014, Color.fromRGBO(255, 255, 255, 0.25 * sweat), cut: false);
    }
    if (d == Discipline.wrestling) {
      // Mayo: askılar, göğüs altından aşağısı forma
      shade(torso(0.0, 0.7), look.kit);
      mark([for (var i = 0; i <= 5; i++) (0.62 + i * 0.09, -0.62)], 0.07, look.kit);
      mark([for (var i = 0; i <= 5; i++) (0.62 + i * 0.09, 0.62)], 0.07, look.kit);
      mark([for (var i = 0; i <= 5; i++) (0.62 + i * 0.09, pi - 0.35)], 0.07, look.kit);
      mark([for (var i = 0; i <= 5; i++) (0.62 + i * 0.09, pi + 0.35)], 0.07, look.kit);
      mark([for (var i = 0; i <= 8; i++) (0.02 + i * 0.08, pi / 2)], 0.03, look.trim);
      mark([for (var i = 0; i <= 8; i++) (0.02 + i * 0.08, -pi / 2)], 0.03, look.trim);
      return;
    }
    // Şortun beli
    shade(torso(-0.06, d == Discipline.boxing ? 0.2 : 0.12, grow: u * 0.008), look.kit);
    mark(arc(d == Discipline.boxing ? 0.18 : 0.1, -pi, pi), d == Discipline.boxing ? 0.06 : 0.035, look.trim);
    if (d == Discipline.boxing && u > 60) mark(arc(0.18, -0.35, 0.35), 0.022, look.kit);
  }

  @override
  void gear(double size, double away, double right) {
    final sd = right >= 0 ? 1.0 : -1.0, side = away.abs() < 0.55 && right.abs() > 0.3;
    if (look.role == 0 && look.disc == Discipline.taekwondo) {
      // Koruyucu kask: alın, tepe ve kulaklar
      final p = Paint()..color = look.kit;
      final box = Rect.fromCenter(center: Offset(0, -u * 0.02 - size * 0.24), width: size * 0.92, height: size * 0.42);
      c.drawRRect(RRect.fromRectAndCorners(box.inflate(line), topLeft: Radius.circular(size * 0.3), topRight: Radius.circular(size * 0.3)), Paint()..color = figureInk);
      c.drawRRect(RRect.fromRectAndCorners(box, topLeft: Radius.circular(size * 0.3), topRight: Radius.circular(size * 0.3)), p);
      final ear = side ? [Offset(-sd * size * 0.16, size * 0.1)] : [Offset(-size * 0.42, size * 0.1), Offset(size * 0.42, size * 0.1)];
      for (final e in ear) {
        c.drawRect(Rect.fromCenter(center: e, width: size * (side ? 0.34 : 0.14), height: size * 0.36), p);
      }
      c.drawLine(Offset(-size * 0.3, -size * 0.36), Offset(size * 0.1, -size * 0.36), Paint()..color = const Color(0x66FFFFFF)..strokeWidth = size * 0.06);
    } else if (look.role == 0 && look.disc.sword) {
      final m = Rect.fromCenter(center: Offset(side ? sd * size * 0.06 : 0, -u * 0.01), width: size * 0.84, height: size * 0.96);
      c.drawOval(m.inflate(line), Paint()..color = figureInk);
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
  }

  void _sword(int i, V3 aim) {
    final h = w[Joint.ha + i], d = vUnit(vSub(aim, h));
    final tip = vAdd(h, vMul(d, 0.9 * metre)), a = pt(vAdd(h, vMul(d, 0.06 * metre))), b = pt(tip);
    c.drawLine(a, b, Paint()..color = figureInk..strokeWidth = max(2.4, u * 0.03)..strokeCap = StrokeCap.round);
    c.drawLine(a, b, Paint()..color = const Color(0xFFE4E8EE)..strokeWidth = max(1.1, u * 0.014)..strokeCap = StrokeCap.round);
    c.drawCircle(a, u * 0.055, Paint()..color = figureInk);
    c.drawCircle(a, u * 0.055 - line * 0.7, Paint()..color = const Color(0xFFB8BEC8));
    c.drawCircle(b, max(1.4, u * 0.014), Paint()..color = const Color(0xFFE5484D));
  }

  /// Kılıç: öndeki elden rakibin gövdesine.
  void paintArmed(int hand, V3 aim) => paint(extra: [(depthOf(Joint.ha + hand) - 0.05 * metre, () => _sword(hand, aim))]);
}
