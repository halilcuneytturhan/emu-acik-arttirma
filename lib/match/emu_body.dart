part of 'emu_match.dart';

/// Gövdenin yapısı: omuz genişliği, kalınlık, baş büyüklüğü.
class _Build {
  const _Build(this.bulk, this.head, this.mat);
  final double bulk, head;
  final Mat mat;
}

const _fur = Mat(gloss: .06, shine: 8, rim: .5, fur: .16), _slick = Mat(gloss: .75, shine: 34, rim: .4), _steel = Mat(gloss: .9, shine: 40, rim: .3, metal: .85);
const _skin = Mat(gloss: .4, shine: 20, rim: .45), _cloth = Mat(gloss: .12, shine: 10, rim: .25), _leather = Mat(gloss: .55, shine: 22, rim: .25), _glass = Mat(gloss: 1, shine: 60, rim: .3);
const _inkC = Color(0xFF16131C);

_Build _buildOf(EmuCharacter c) => switch (c.id) {
  'duman' || 'gece' => const _Build(.92, .96, _fur),
  'kor' => const _Build(1.04, .96, Mat(gloss: .25, shine: 14, rim: .5, fur: .16, glow: .18)),
  'neon' => const _Build(.9, 1.02, Mat(gloss: .7, shine: 30, rim: .5, glow: .22)),
  'mercan' => const _Build(.98, .96, _skin),
  'buzul' => const _Build(1.22, .98, Mat(gloss: .7, shine: 30, rim: .8, fur: .1, glow: .1)),
  'yosun' => const _Build(1.26, .98, Mat(gloss: .1, shine: 8, rim: .4, fur: .3)),
  'zumrut' => const _Build(1.04, 1, Mat(gloss: 1, shine: 44, rim: .6, metal: .3)),
  'inci' => const _Build(.95, .98, Mat(gloss: .8, shine: 26, rim: .7, metal: .15)),
  'kral' => const _Build(1.18, 1, _fur),
  _ => switch (c.kind) {
    'bear' => const _Build(1.22, .98, _fur),
    'robot' => const _Build(1.14, .94, _steel),
    'frog' => const _Build(1.04, 1, _slick),
    'alien' => const _Build(.86, 1.06, _skin),
    'roket' => const _Build(1.06, 1, Mat(gloss: .3, shine: 16, rim: .4)),
    'chick' => const _Build(.96, 1, _fur),
    _ => const _Build(.98, .96, _fur),
  },
};

/// Karakterin şort ve eldiven rengi: gövdesinin karşıtı.
(Color, Color) _kitOf(EmuCharacter c) {
  final h = HSLColor.fromColor(Color(c.body));
  if (h.saturation < .3) return (const Color(0xFFB4232E), const Color(0xFFF4F1E8));
  final hue = (h.hue + 185) % 360, k = hue > 35 && hue < 100 ? const Color(0xFFB4232E) : HSLColor.fromAHSL(1, hue, .62, .3).toColor();
  return (k, Color.lerp(Color(c.belly), Colors.white, .4)!);
}

/// Yumuşatılan duruş: her fightçının kendi kaydı.
class _Pose {
  // 0-2 kalça, 3 eğim, 4 yan eğim, 5 omuz dönüşü, 6-7 baş (yukarı, yana),
  // 8-13 eller, 14-19 ayaklar, 20 yatış (öne), 21 yana yatış
  final v = List.filled(22, 0.0);
  double t = -1, m = 0;
  Offset at = Offset.zero, move = Offset.zero;
}

final _poses = Expando<_Pose>();

/// Kemikleri hesaplayıp gövdeyi ağa döker. Yerel uzay: x sağ, y ön, z yukarı.
class _EmuBody {
  _EmuBody(this.g, this.b, this.time, this.win) : c = b.c, build = _buildOf(b.c), kit = _kitOf(b.c) {
    body = Color(c.body);
    belly = Color(c.belly);
    _pose();
  }

  final Soft3D g;
  final EmuFighter b;
  final EmuCharacter c;
  final _Build build;
  final (Color, Color) kit;
  final double time;
  final bool win;
  late final Color body, belly;

  static const hipZ = 1.5, thigh = .82, shin = .8, upper = .72, fore = .66;
  final hand = <V3>[(0, 0, 0), (0, 0, 0)], elbow = <V3>[(0, 0, 0), (0, 0, 0)], shoulder = <V3>[(0, 0, 0), (0, 0, 0)];
  final foot = <V3>[(0, 0, 0), (0, 0, 0)], knee = <V3>[(0, 0, 0), (0, 0, 0)], hips = <V3>[(0, 0, 0), (0, 0, 0)];
  V3 hip = (0, 0, 0), neck = (0, 0, 0), head = (0, 0, 0), up = (0, 0, 1), side = (1, 0, 0), front = (0, 1, 0);
  double headUp = 0, headTurn = 0, pitch = 0, roll = 0, yaw = 0, pivot = 1.6, tuck = 0;
  bool shut = false, mirror = false;

  // -------------------------------------------------------------- duruş

  void _pose() {
    final p = _poses[b] ??= _Pose(), first = p.t < 0, dt = first ? 1.0 : (time - p.t).clamp(0.0, .1), q = b.q;
    if (dt > 0) {
      final d = first ? Offset.zero : (b.pos - p.at) / max(.004, dt);
      p.move = Offset.lerp(p.move, d.distance > 14 ? d / d.distance * 14 : d, min(1, dt * 10))!;
      p.at = b.pos;
      p.t = time;
    }
    final t = time + b.side * 1.7, tired = 1 - b.hp / b.maxHp, breathe = sin(t * (2.4 + tired * 3));
    var h = (0.0, 0.0, hipZ - .14 + sin(t * 5.6).abs() * .05), lean = .16, bend = 0.0, twist = .5, hu = -.02, ht = 1.7;
    final hd = <V3>[(-.4, .98, 2.78 + breathe * .02), (.42, .6, 2.6 + breathe * .02)], ft = <V3>[(-.42, .55, .14), (.46, -.5, .14)];
    var pit = 0.0, ro = 0.0, rate = 16.0;
    double bump(double a, double z) => q <= a || q >= z ? 0 : sin((q - a) / (z - a) * pi);
    void strikePose(int i, double k, V3 to) {
      hd[i] = mix3(hd[i], to, k);
      twist += (i == 0 ? 1.0 : -1.0) * -1.05 * k * (i == 0 ? -.55 : -1);
      lean += .16 * k;
    }

    if (win) {
      final w = b.cheer.pose((time * .6) % 1), s = sin(time * 7);
      h = (0, 0, hipZ - .05 - w.y * 2.2);
      hd[0] = (-.95, .1, 4.1 + s * .16);
      hd[1] = (.95, .1, 4.1 - s * .16);
      ft[0] = (-.42, .05, .14 - w.y * 2.2);
      ft[1] = (.42, -.05, .14 - w.y * 2.2);
      (lean, twist, ht, hu) = (-.06, 0, 0, .15);
      yaw = w.turn;
      pitch = -w.rot;
    } else {
      switch (b.act) {
        case EmuAct.idle:
          final m = p.move, sp = m.distance;
          if (b.has(EmuFx.stun) || b.has(EmuFx.confuse)) {
            lean = .3 + sin(t * 3) * .12;
            bend = sin(t * 2.3) * .28;
            hd[0] = (-.62, .25, 1.5);
            hd[1] = (.6, .25, 1.45);
            hu = -.3;
          } else if (b.has(EmuFx.charm)) {
            hd[0] = (-.4, 1.1, 2.4);
            hd[1] = (.4, 1.1, 2.4);
            twist = 0;
          } else if (sp > .8) {
            // Adımlar gittiği yöne: önden, yandan, geriden
            final f = Offset.fromDirection(b.face), n = m / sp, vf = n.dx * f.dx + n.dy * f.dy, vs = n.dx * f.dy - n.dy * f.dx, k = min(1.0, sp / 6);
            for (var i = 0; i < 2; i++) {
              final ph = b.gait * 1.25 + i * pi, s = sin(ph) * .62 * k;
              ft[i] = add3(ft[i], (vs * s, vf * s, max(0.0, cos(ph)) * .42 * k));
            }
            lean += vf * .22 * k;
            bend += vs * .1 * k;
            h = add3(h, (0, 0, sin(b.gait * 2.5).abs() * .08 * k));
          }
        case EmuAct.jab:
          rate = 34;
          final k = sin((q * 1.35).clamp(0.0, 1.0) * pi);
          if (b.stage == 0) {
            strikePose(0, k, (-.02, 2.0, 2.95));
          } else if (b.stage == 1) {
            strikePose(1, k, (-.05, 2.05, 2.85));
          } else {
            // Aparkat: çöker, alttan göğe
            final low = bump(0, .3), hi = bump(.18, 1);
            h = add3(h, (0, .1 * hi, -.42 * low + .3 * hi));
            hd[1] = q < .25 ? mix3(hd[1], (.5, .3, 1.5), low) : mix3(hd[1], (.05, 1.15, 4.15), hi);
            twist += .95 * hi;
            lean += .22 * low - .24 * hi;
            hu = .3 * hi;
          }
        case EmuAct.heavy:
          rate = 30;
          if (b.t < .24) {
            final k = b.t / .24;
            h = add3(h, (0, -.15 * k, -.42 * k));
            lean += .3 * k;
            twist += -.5 * k;
          } else if (b.stage == 1) {
            // Döner tekme: kalça açılır, bacak yandan savrulur
            final k = ((b.t - .24) / max(.01, b.len - .24)).clamp(0.0, 1.0), s = sin(k * pi), w = 1 - 2 * k;
            h = (0, .05, hipZ + .06 * s);
            bend = -.55 * s;
            lean = -.1 * s;
            twist = .5 - 1.5 * s;
            ft[1] = mix3(ft[1], (.15 + 1.25 * w, 1.75 - w.abs() * .7, 2.5), min(1, s * 1.6));
            ft[0] = mix3(ft[0], (-.1, .05, .14), s);
            hd[0] = mix3(hd[0], (-.35, .7, 3.0), s);
            hd[1] = mix3(hd[1], (.95, -.5, 1.9), s);
          } else {
            // Uçan tekme
            final k = ((b.t - .24) / max(.01, b.len - .24)).clamp(0.0, 1.0), s = sin(k * pi);
            h = (0, .1, hipZ + 1.05 * s);
            lean = -.62 * s;
            twist = .8 * s;
            ft[1] = mix3(ft[1], (.05, 1.95, 2.35 + .35 * s), s);
            ft[0] = mix3(ft[0], (-.25, -.1, 1.55), s);
            hd[0] = mix3(hd[0], (-.85, -.1, 2.7), s);
            hd[1] = mix3(hd[1], (.95, -.25, 3.0), s);
            ro = -.3 * s;
          }
        case EmuAct.guard:
          rate = 26;
          h = add3(h, (0, -.08, -.2));
          lean = .3;
          hd[0] = (-.27, .66, 3.0);
          hd[1] = (.27, .62, 3.05);
          twist = -.1;
        case EmuAct.power:
          rate = 26;
          _powerPose(p, q, hd, ft, (V3 x) => h = add3(h, x), (l, tw, u) {
            lean += l;
            twist += tw;
            hu += u;
          }, (a, r2) {
            pit = a;
            ro = r2;
          }, strikePose);
        case EmuAct.recover:
          h = add3(h, (0, 0, -.12 * (1 - q)));
          lean += .12 * (1 - q);
        case EmuAct.dodge:
          // Takla: kapanıp yuvarlanır
          rate = 30;
          tuck = sin(q * pi);
          pitch = q * 2 * pi;
          h = add3(h, (0, 0, -.55 * tuck));
          hd[0] = mix3(hd[0], (-.4, .8, 1.5), tuck);
          hd[1] = mix3(hd[1], (.4, .8, 1.5), tuck);
          ft[0] = mix3(ft[0], (-.3, .55, .75), tuck);
          ft[1] = mix3(ft[1], (.3, .55, .75), tuck);
          lean += .8 * tuck;
          pivot = 1.35;
        case EmuAct.hurt:
          rate = 30;
          if (b.z > 0) {
            pit = -.75 - sin(b.t * 5) * .25;
            hd[0] = (-1.1, .3, 3.3 + sin(b.t * 13) * .3);
            hd[1] = (1.1, .1, 3.1 + cos(b.t * 13) * .3);
            ft[0] = (-.45, .75, .8 + sin(b.t * 11) * .25);
            ft[1] = (.45, .5, .5 + cos(b.t * 11) * .25);
            hu = .4;
          } else {
            final k = sin(q * pi);
            lean = -.34 * k + .1;
            hu = .5 * k;
            ht = (b.taken.isEven ? .8 : -.7) * k;
            h = add3(h, (0, -.2 * k, -.08 * k));
            hd[0] = mix3(hd[0], (-.75, .5, 2.4), k);
            hd[1] = mix3(hd[1], (.8, .4, 2.3), k);
          }
        case EmuAct.shoot:
          // Bacağa dalış: alçalır, kollar öne açılır
          rate = 28;
          final k = min(1.0, q * 4);
          h = add3(h, (0, .2 * k, -.62 * k));
          lean += .95 * k;
          twist = .1;
          hd[0] = mix3(hd[0], (-.55, 1.75, 1.35), k);
          hd[1] = mix3(hd[1], (.55, 1.75, 1.35), k);
          ft[0] = mix3(ft[0], (-.45, .75, .14), k);
          ft[1] = mix3(ft[1], (.45, -.75, .14), k);
          hu = .45 * k;
        case EmuAct.mount:
          // Üstte diz çökmüş: yumruklar aşağı iner
          rate = 30;
          final k = b.punchT < .3 ? sin((b.punchT / .3) * pi) : 0.0, i = b.stage == 1 ? 1 : 0;
          h = (0, 0, 1.02);
          lean = .3 + .45 * k;
          twist = (i == 0 ? .75 : -.75) * k;
          ft[0] = (-.72, -.85, .16);
          ft[1] = (.72, -.85, .16);
          hd[0] = (-.45, .75, 2.55);
          hd[1] = (.45, .75, 2.55);
          final e = b.stage == 2;
          hd[i] = mix3(b.punchT > .3 ? hd[i] : (i == 0 ? -.6 : .6, .1, 3.2), e ? (.05, .95, 1.55) : (.05, 1.55, .85), k);
          hu = -.35;
          ht = .5;
        case EmuAct.pinned:
          rate = 15;
          pit = -1.5;
          lean = 0;
          twist = 0;
          final w = sin(time * 13) * .12;
          hd[0] = (-.28 + w, .85, 2.75);
          hd[1] = (.28 + w, .8, 2.85);
          ft[0] = (-.5, .95 + w, .55);
          ft[1] = (.5, .8 - w, .4);
          bend = w * 1.6;
          hu = .3;
          ht = w * 4;
        case EmuAct.down || EmuAct.dead:
          rate = 13;
          final k = b.act == EmuAct.dead ? 1.0 : (q > .68 ? (1 - q) / .32 : 1.0);
          pit = -1.5 * k;
          lean = 0;
          hd[0] = mix3(hd[0], (-1.25, .1, 2.6), k);
          hd[1] = mix3(hd[1], (1.2, .15, 2.2), k);
          ft[0] = mix3(ft[0], (-.5, .5, .5), k);
          ft[1] = mix3(ft[1], (.5, .05, .12), k);
          twist = 0;
        case EmuAct.grabbed:
          hd[0] = (-1 + sin(time * 22) * .16, .5, 2.7 + cos(time * 19) * .25);
          hd[1] = (1 + cos(time * 21) * .16, .5, 2.7 + sin(time * 23) * .25);
          ft[0] = (-.4, sin(time * 17) * .4, .3);
          ft[1] = (.4, -sin(time * 17) * .4, .3);
          pit = -.2;
        case EmuAct.fall:
          pitch = -b.t * 6;
          hd[0] = (-1.2, .3, 3.4);
          hd[1] = (1.2, .3, 3.4);
          ft[0] = (-.6, .4, .5);
          ft[1] = (.6, -.2, .4);
      }
      if (b.has(EmuFx.bubble)) {
        pit = sin(time * 1.7) * .5;
        ro = cos(time * 1.3) * .5;
        hd[0] = (-1.05, .5, 2.9);
        hd[1] = (1.05, .5, 2.9);
      }
    }
    // Göğsü ve yüzü hep kameraya dönük dursun: soldaki solak, sağdaki sağlak
    final cd = g.cam.ground - b.pos, cs = (cd.dx * sin(b.face) - cd.dy * cos(b.face)) / max(1, cd.distance);
    if (p.m == 0 || cs.abs() > .3) p.m = cs < 0 ? -1 : 1;
    mirror = p.m < 0;
    if (mirror) {
      V3 x(V3 a) => (-a.$1, a.$2, a.$3);
      hd.setAll(0, [x(hd[1]), x(hd[0])]);
      ft.setAll(0, [x(ft[1]), x(ft[0])]);
      (twist, bend, ro, ht) = (-twist, -bend, -ro, -ht);
    }
    final frozen = b.has(EmuFx.freeze) && !win;
    final want = [h.$1, h.$2, h.$3, lean, bend, twist, hu, ht, hd[0].$1, hd[0].$2, hd[0].$3, hd[1].$1, hd[1].$2, hd[1].$3, ft[0].$1, ft[0].$2, ft[0].$3, ft[1].$1, ft[1].$2, ft[1].$3, pit, ro];
    final e = first ? 1.0 : (frozen ? 0.0 : 1 - exp(-rate * dt));
    for (var i = 0; i < 22; i++) {
      p.v[i] += (want[i] - p.v[i]) * e;
    }
    final v = p.v;
    hip = (v[0], v[1], v[2]);
    pitch += v[20];
    roll += v[21];
    headUp = v[6];
    headTurn = v[7] - v[5] * .0;
    shut = !win && (b.act == EmuAct.dead || b.act == EmuAct.down || b.act == EmuAct.pinned && time % .7 < .3 || b.act == EmuAct.hurt || b.has(EmuFx.stun) || b.has(EmuFx.blind)) || (time * .31 + b.side * .4) % 1 < .035;
    // Omurga: kalçadan boyna eğim ve yana yatma
    up = unit3((sin(v[4]), sin(v[3]), cos(v[3]) * cos(v[4])));
    side = unit3(cross3((sin(-v[5]) * -1, cos(v[5]), 0), up));
    front = cross3(up, side);
    neck = add3(hip, mul3(up, 1.22));
    head = add3(neck, add3(mul3(up, .62 * build.head + .1), (0, .1, 0)));
    for (var i = 0; i < 2; i++) {
      final s = i == 0 ? -1.0 : 1.0;
      shoulder[i] = add3(add3(hip, mul3(up, 1.0)), mul3(side, s * (.6 * build.bulk + .06)));
      hips[i] = add3(hip, (s * .3 * build.bulk, 0, -.06));
      hand[i] = _reach(shoulder[i], (v[8 + i * 3], v[9 + i * 3], v[10 + i * 3]), upper + fore - .03);
      elbow[i] = _bend(shoulder[i], hand[i], upper, fore, (s * .75, -.25, -.9));
      foot[i] = _reach(hips[i], (v[14 + i * 3], v[15 + i * 3], v[16 + i * 3]), thigh + shin - .03);
      knee[i] = _bend(hips[i], foot[i], thigh, shin, (s * .3, 1, .15));
    }
  }

  void _powerPose(_Pose p, double q, List<V3> hd, List<V3> ft, void Function(V3) move, void Function(double lean, double twist, double head) turn, void Function(double pitch, double roll) lay, void Function(int, double, V3) strike) {
    final s = sin(q * pi);
    switch (b.kit.pose) {
      case EmuPose.cast:
        if (b.id == 'kiraz' || b.id == 'neon' || b.id == 'zibo') {
          // Başından atar: göğsünü açar
          turn(-.1 + sin(b.t * 40) * .03, .5, .05);
          hd[0] = mix3(hd[0], (-1.0, .1, 2.2), s);
          hd[1] = mix3(hd[1], (1.0, .1, 2.2), s);
        } else if (q < .45) {
          // Gücü toplar, sonra iki avucuyla iter
          final k = q / .45;
          move((0, -.1 * k, -.32 * k));
          turn(.05, .5 * k, 0);
          hd[0] = mix3(hd[0], (.1, .55, 1.75), k);
          hd[1] = mix3(hd[1], (.4, .5, 1.6), k);
        } else {
          final sky = const {'kral', 'bulut', 'simsek', 'bip'}.contains(b.id);
          move((0, .15, .05));
          turn(sky ? -.2 : .2, .5, sky ? .35 : 0);
          hd[0] = sky ? (-.7, .4, 4.25) : (-.2, 2, 2.7);
          hd[1] = sky ? (.7, .4, 4.25) : (.22, 2, 2.6);
        }
      case EmuPose.spin:
        yaw = (1 - pow(1 - q, 2).toDouble()) * 4 * pi;
        move((0, 0, s * .5));
        hd[0] = mix3(hd[0], (-1.5, .2, 2.7), s);
        hd[1] = mix3(hd[1], (1.5, .2, 2.7), s);
        ft[1] = mix3(ft[1], (.7, -.2, .9), s);
      case EmuPose.roll:
        tuck = min(1, q * 5);
        pitch = q * 6 * pi;
        pivot = 1.35;
        move((0, 0, -.5 * tuck));
        turn(.8 * tuck, .5, 0);
        hd[0] = mix3(hd[0], (-.4, .8, 1.4), tuck);
        hd[1] = mix3(hd[1], (.4, .8, 1.4), tuck);
        ft[0] = mix3(ft[0], (-.3, .55, .8), tuck);
        ft[1] = mix3(ft[1], (.3, .55, .8), tuck);
      case EmuPose.punch:
        if (b.id == 'tarcin') {
          final k = min(1.0, b.t * 6);
          hd[0] = mix3(hd[0], (b.hit ? -.25 : -.9, 1.35, 2.5), k);
          hd[1] = mix3(hd[1], (b.hit ? .25 : .9, 1.35, 2.35), k);
          turn(.1, .5, b.hit ? .2 : 0);
          if (b.hit && b.t > 1.1) move((0, 0, .1));
        } else if (b.id == 'mirnav' || b.id == 'gece') {
          final w = sin(b.t * 22);
          strike(w > 0 ? 0 : 1, w.abs(), (0, 2, 2.9));
        } else if (b.id == 'yosun') {
          // Yumruğunu yere indirir
          final k = q < .4 ? q / .4 : 1.0;
          hd[1] = q < .4 ? mix3(hd[1], (.5, .2, 4.2), k) : (.2, 1.15, .75);
          if (q >= .4) {
            move((0, .1, -.62));
            turn(.75, .6, -.2);
          }
        } else {
          strike(1, q < .4 ? 0 : 1, (0, 2.05, 2.85));
          if (q < .4) hd[1] = (.8, -.5, 2.7);
        }
      case EmuPose.air:
        if (b.id == 'roket') {
          if (b.t > .4) {
            lay(1.15, 0);
            hd[0] = (-.35, .4, 4.4);
            hd[1] = (.35, .4, 4.4);
            ft[0] = (-.2, -.2, .1);
            ft[1] = (.2, -.2, .1);
            turn(-.1, .5, .8);
          } else {
            move((0, 0, -.4 * q * 3));
          }
        } else if (b.t < .3) {
          hd[0] = (-.6, .2, 4.3);
          hd[1] = (.6, .2, 4.3);
          turn(-.15, .5, .4);
          if (b.id == 'lacivert') lay(2.6 * min(1, b.t * 5), 0);
        } else {
          move((0, 0, -.55));
          hd[0] = (-1.2, .1, 2.2);
          hd[1] = (1.2, .1, 2.2);
          ft[0] = (-.75, .2, .14);
          ft[1] = (.75, -.1, .14);
        }
    }
  }

  static V3 _reach(V3 a, V3 to, double l) {
    final d = sub3(to, a), n = len3(d);
    return n <= l ? to : add3(a, mul3(d, l / n));
  }

  static V3 _bend(V3 a, V3 z, double l1, double l2, V3 hint) {
    final d = sub3(z, a), n = max(.05, len3(d)), u = mul3(d, 1 / n), x = ((l1 * l1 - l2 * l2 + n * n) / (2 * n)).clamp(-l1, l1), h = sqrt(max(0, l1 * l1 - x * x));
    final o = unit3(sub3(hint, mul3(u, dot3(hint, u))));
    return add3(a, add3(mul3(u, x), mul3(o, h)));
  }

  // ------------------------------------------------------- yerelden dünyaya

  late final double _cy = cos(b.face + yaw), _sy = sin(b.face + yaw), _cp = cos(pitch), _sp = sin(pitch), _cr = cos(roll), _sr = sin(roll);

  /// Yatarken sırt yere değsin: gövde devrildikçe eksen aşağı iner.
  late final double _z = b.z + (b.act == EmuAct.dodge || b.kit.pose == EmuPose.roll && b.act == EmuAct.power || b.act == EmuAct.fall ? 0 : -(1 - _cp) * (pivot - .72)) - (b.act == EmuAct.dodge ? 0 : 0);

  V3 dir(V3 d) {
    final x0 = d.$1 * _cr + d.$3 * _sr, z0 = -d.$1 * _sr + d.$3 * _cr;
    final y = d.$2 * _cp + z0 * _sp, z = -d.$2 * _sp + z0 * _cp;
    // Yön b.face: ön; sağ: ön × yukarı
    return (y * _cy + x0 * _sy, y * _sy - x0 * _cy, z);
  }

  V3 at(V3 p) {
    final w = dir((p.$1, p.$2, p.$3 - pivot)), k = b.scale;
    return (b.pos.dx + w.$1 * k, b.pos.dy + w.$2 * k, _z + (w.$3 + pivot) * k);
  }

  // ----------------------------------------------------------- parçalar

  /// Elipsoid. [x],[y],[z] eksenleri; [col] birim yöne göre renk; [e] köşelilik.
  void ball(V3 o, V3 r, Mat m, Color Function(V3 d) col, {V3 x = const (1, 0, 0), V3 y = const (0, 1, 0), V3 z = const (0, 0, 1), int u = 10, int v = 7, double e = 1, double bias = 0}) {
    double p(double a) => e == 1 ? a : a.sign * pow(a.abs(), e);
    double pn(double a) => e == 1 ? a : a.sign * pow(a.abs(), 2 - e);
    g.grid(u, v, (i, j) {
      final a = i * 2 * pi / u, t = (j / v - .5) * pi, d = (cos(a) * cos(t), sin(a) * cos(t), sin(t));
      final q = (p(cos(a)) * p(cos(t)) * r.$1, p(sin(a)) * p(cos(t)) * r.$2, p(sin(t)) * r.$3);
      final n = unit3((pn(cos(a)) * pn(cos(t)) / r.$1, pn(sin(a)) * pn(cos(t)) / r.$2, pn(sin(t)) / r.$3));
      V3 f(V3 k) => add3(add3(mul3(x, k.$1), mul3(y, k.$2)), mul3(z, k.$3));
      return (at(add3(o, f(q))), dir(f(n)), col(d));
    }, m, bias: bias);
  }

  void orb(V3 o, double r, Mat m, Color c, {int u = 10, int v = 7, double bias = 0}) => ball(o, (r, r, r), m, (_) => c, u: u, v: v, bias: bias);

  /// Uçları yuvarlak, noktalardan yumuşak geçen tüp. [col] boyuna konum (0..1)
  /// ve çevredeki yöne göre renk. [flat] ikinci eksende basıklık.
  void tube(List<V3> p, List<double> r, Mat m, Color Function(double t, V3 n) col, {int u = 8, int steps = 3, double flat = 1, V3 hint = const (1, 0, 0), double bias = 0}) {
    V3 cr(int i, double t) {
      V3 q(int k) => p[k.clamp(0, p.length - 1)];
      final a = q(i - 1), b = q(i), c = q(i + 1), d = q(i + 2), t2 = t * t, t3 = t2 * t;
      double f(double a, double b, double c, double d) => .5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (3 * b - a - 3 * c + d) * t3);
      return (f(a.$1, b.$1, c.$1, d.$1), f(a.$2, b.$2, c.$2, d.$2), f(a.$3, b.$3, c.$3, d.$3));
    }

    final o = <V3>[], w = <double>[], s = <double>[];
    final n = (p.length - 1) * steps;
    for (var k = 0; k <= n; k++) {
      final i = min(k ~/ steps, p.length - 2), t = k / steps - i;
      o.add(cr(i, t));
      w.add(r[i] + (r[i + 1] - r[i]) * t * t * (3 - 2 * t));
      s.add(k / n);
    }
    // Yarım küre uçlar
    final a = unit3(sub3(o[0], o[1])), z = unit3(sub3(o.last, o[o.length - 2])), r0 = w.first, r1 = w.last, o0 = o.first, o1 = o.last;
    for (final k in [.6, .98]) {
      o.insert(0, add3(o0, mul3(a, r0 * k)));
      w.insert(0, r0 * sqrt(1 - k * k));
      s.insert(0, 0);
      o.add(add3(o1, mul3(z, r1 * k)));
      w.add(r1 * sqrt(1 - k * k));
      s.add(1);
    }
    var h = hint;
    g.grid(u, o.length - 1, (i, j) {
      final d = unit3(sub3(o[min(j + 1, o.length - 1)], o[max(0, j - 1)]));
      if (i == 0) {
        final e = sub3(h, mul3(d, dot3(h, d)));
        h = len3(e) < .05 ? unit3(cross3(d, (0, 1, 0))) : unit3(e);
      }
      final y = cross3(d, h), an = i * 2 * pi / u;
      final rad = add3(mul3(h, cos(an)), mul3(y, sin(an) * flat)), end = j == 0 ? -1.0 : (j == o.length - 1 ? 1.0 : 0.0);
      final nn = unit3(add3(add3(mul3(h, cos(an)), mul3(y, sin(an) / flat)), mul3(d, end * 3 + (j == 1 ? -.7 : (j == o.length - 2 ? .7 : 0)))));
      return (at(add3(o[j], mul3(rad, w[j]))), dir(nn), col(s[j], nn));
    }, m, bias: bias);
  }

  void rod(V3 a, V3 z, double r, Color c, {Mat m = _cloth, double r2 = -1, int u = 6, double bias = 0}) => tube([a, z], [r, r2 < 0 ? r : r2], m, (_, _) => c, u: u, steps: 1, bias: bias);

  Color dark(Color c, [double k = .3]) => Color.lerp(c, const Color(0xFF120C1C), k)!;

  void draw() {
    if (tuck > .9 && b.kit.pose == EmuPose.roll && b.act == EmuAct.power) g.flash = max(g.flash, 0);
    _legs();
    _torso();
    _arms();
    _head();
    _tail();
    _extras();
  }

  /// Gövde: bel, kaburga, göğüs ve omuz kesitleri; karın kasları renkle.
  void _torso() {
    final k = build.bulk, bot = c.kind == 'robot';
    const prof = [(-.26, .3, .28), (-.12, .44, .36), (.1, .43, .35), (.32, .42, .34), (.56, .5, .38), (.78, .6, .42), (.98, .6, .38), (1.14, .42, .3), (1.26, .24, .24), (1.4, .2, .22)];
    final sm = b.c.kind == 'bear' || b.id == 'kral' ? .07 : 0.0, short = kit.$1, trim = kit.$2, n = bot ? .72 : 1.0;
    g.grid(16, prof.length - 1, (i, j) {
      final (z, rx, ry) = prof[j];
      final a = i * 2 * pi / 16, c0 = cos(a), s0 = sin(a);
      double e(double v) => n == 1 ? v : v.sign * pow(v.abs(), n);
      final belyB = s0 > 0 ? (sm * exp(-pow((z - .2) * 3, 2))) : 0.0;
      // Göğüs kasları öne çıkar, ortada çukur kalır
      final pec = s0 > .2 && z > .6 && z < 1.05 && !bot ? .05 * (c0.abs() * 2.2).clamp(0, 1) : 0.0;
      final x = e(c0) * rx * k, y = e(s0) * (ry * (.5 + .5 * k) + belyB + pec);
      final p = add3(hip, add3(add3(mul3(up, z), mul3(side, x)), mul3(front, y)));
      final next = prof[min(j + 1, prof.length - 1)], prev = prof[max(0, j - 1)], slope = (next.$2 - prev.$2) / max(.01, next.$1 - prev.$1);
      final nn = unit3(add3(add3(mul3(side, c0), mul3(front, s0 * 1.15)), mul3(up, -slope * .8)));
      Color col;
      if (z < .05) {
        col = z > -.2 && z < 0 ? trim : short;
      } else {
        final f = ((s0 - .42) * 4).clamp(0.0, 1.0) * (1 - ((z - 1) * 6).clamp(0.0, 1.0));
        col = Color.lerp(body, belly, f)!;
        if (!bot && s0 > .9 && z < .7) col = dark(col, .12);
      }
      return (at(p), dir(nn), col);
    }, build.mat);
    if (bot) {
      // Göğüste çekirdek ışığı ve panel
      final o = add3(hip, add3(mul3(up, .8), mul3(front, .42 * (.5 + .5 * k))));
      ball(o, (.22, .1, .22), _steel, (_) => dark(body, .5), x: side, y: front, z: up, bias: .02);
      ball(add3(o, mul3(front, .05)), (.14, .1, .14), const Mat(glow: .95, gloss: .6), (_) => const Color(0xFF7FF6FF), x: side, y: front, z: up, bias: .06);
    } else {
      // Karın kasları
      for (final z in [.22, .42]) {
        for (final s in [-1.0, 1.0]) {
          ball(add3(hip, add3(add3(mul3(up, z), mul3(side, s * .11 * k)), mul3(front, .285 * (.5 + .5 * k) + sm * .85))), (.12 * k, .07, .1), build.mat, (_) => Color.lerp(belly, body, .15)!, x: side, y: front, z: up, u: 8, v: 6);
        }
      }
    }
    if (b.outfit?[OutfitSlot.neck] case final o?) {
      final p = [for (var i = 0; i <= 12; i++) add3(neck, add3(add3(mul3(side, cos(i * pi / 6) * .3), mul3(front, sin(i * pi / 6) * .3)), mul3(up, -.02 - .1 * max(0, sin(i * pi / 6)))))];
      final wide = const {'scarf', 'bandana', 'lei'}.contains(o.style);
      tube(p, List.filled(13, wide ? .1 : .045), wide ? _cloth : _steel, (t, _) => o.style == 'scarf' && (t * 12).floor().isEven ? Color(o.accent) : Color(o.color), u: 7, steps: 1, bias: .05);
      if (!wide && o.style != 'chain' && o.style != 'pearl') orb(add3(neck, add3(mul3(front, .42), mul3(up, -.3))), .1, _steel, Color(o.color), bias: .1);
    }
  }

  void _arms() {
    final k = .5 + .5 * build.bulk, bot = c.kind == 'robot', gl = kit.$1;
    for (var i = 0; i < 2; i++) {
      final s = shoulder[i], e = elbow[i], h = hand[i], d = unit3(sub3(h, e));
      Color skin(double t, V3 n) => body;
      if (bot) {
        orb(s, .27 * k, _steel, dark(body, .2));
        rod(s, e, .13, dark(body, .45), m: _steel, u: 8);
        orb(e, .17, _steel, dark(body, .35));
        tube([e, h], [.17, .21], _steel, (t, _) => t > .4 && t < .6 ? dark(body, .5) : body, u: 10);
      } else {
        ball(s, (.27 * k, .26 * k, .27 * k), build.mat, (_) => body, u: 10, v: 7);
        tube([s, mix3(s, e, .5), e], [.2 * k, .215 * k, .15 * k], build.mat, skin);
        tube([e, mix3(e, h, .35), h], [.155 * k, .18 * k, .12 * k], build.mat, skin);
      }
      // MMA eldiveni: bilek bandı, yumruk ve açıkta kalan parmaklar
      final x = unit3(cross3(d, (0, 0, 1))), z = cross3(x, d), fist = add3(h, mul3(d, .14));
      tube([add3(h, mul3(d, -.16)), add3(h, mul3(d, .02))], [.165 * k, .175 * k], _leather, (t, _) => t > .35 && t < .75 ? kit.$2 : dark(gl, .35), u: 9, steps: 3);
      ball(fist, (.21 * k + .03, .23 * k + .02, .2 * k + .03), bot ? _steel : _leather, (_) => bot ? body : gl, x: x, y: d, z: z, u: 11, v: 8);
      for (var f = 0; f < 3; f++) {
        ball(add3(fist, add3(mul3(d, .16 * k + .02), mul3(x, (f - 1) * .12 * k))), (.075, .085, .1), build.mat, (_) => bot ? dark(body, .25) : body, x: x, y: d, z: z, u: 7, v: 5);
      }
      ball(add3(fist, add3(mul3(x, (i == 0 ? 1 : -1) * .17 * k), mul3(z, .06))), (.07, .13, .08), _leather, (_) => dark(gl, .15), x: x, y: d, z: z, u: 7, v: 5);
      if (i == 0) {
        if (b.outfit?[OutfitSlot.watch] case final o?) {
          tube([add3(h, mul3(d, -.27)), add3(h, mul3(d, -.2))], [.18 * k, .18 * k], _steel, (_, _) => Color(o.color), u: 9, steps: 1, bias: .03);
        }
      }
    }
  }

  void _legs() {
    final k = .5 + .5 * build.bulk, bot = c.kind == 'robot', shoe = b.outfit?[OutfitSlot.shoes];
    for (var i = 0; i < 2; i++) {
      final a = hips[i], n = knee[i], f = foot[i];
      final ankle = add3(f, (0, -.02, .06));
      // Şort: uyluğun üst üçte ikisi, kenarı şeritli
      tube([mix3(a, n, .55), mix3(a, n, .75), n], [.235 * k, .21 * k, .17 * k], build.mat, (t, _) => body, u: 10);
      tube([add3(a, (0, 0, .06)), mix3(a, n, .4), mix3(a, n, .66)], [.29 * k, .3 * k, .295 * k], _cloth, (t, m) => t > .84 ? kit.$2 : (m.$1 * (i == 0 ? -1 : 1) > .95 ? kit.$2 : kit.$1), u: 11);
      if (bot) {
        orb(n, .19, _steel, dark(body, .4));
        tube([n, ankle], [.16, .2], _steel, (t, _) => body);
      } else {
        tube([n, mix3(n, ankle, .38), ankle], [.17 * k, .19 * k, .125 * k], build.mat, (t, _) => body);
      }
      // Ayak: ayak bileği bandı ve parmaklar; kendi ayakkabısı varsa o
      final toe = unit3(sub3((n.$1 * .25, n.$2 + (f.$3 > .7 ? .2 : 1.2), f.$3 > .7 ? n.$3 + 1 : f.$3), (f.$1 * .25, f.$2 - .2, f.$3)));
      final x = unit3(cross3(toe, (0, 0, 1))), z = cross3(x, toe), o = add3(f, mul3(toe, .13));
      final col = shoe != null ? Color(shoe.color) : (bot ? dark(body, .15) : (c.kind == 'chick' || c.kind == 'frog' ? (c.kind == 'chick' ? const Color(0xFFF08A24) : dark(body, .1)) : body));
      tube([add3(ankle, (0, 0, .16)), ankle], [.15 * k, .15 * k], _cloth, (_, _) => shoe != null ? Color(shoe.color) : kit.$2, u: 8, steps: 1);
      ball(o, (.19 * k, .32, .14), shoe != null ? _leather : (bot ? _steel : build.mat), (d) => shoe != null && d.$3 < -.5 ? Color(shoe.accent) : col, x: x, y: toe, z: z, u: 11, v: 7);
      if (shoe == null && !bot) {
        for (var t = -1; t <= 1; t++) {
          ball(add3(o, add3(mul3(toe, .25), mul3(x, t * .12))), (.075, .1, .08), build.mat, (_) => col, x: x, y: toe, z: z, u: 7, v: 5);
        }
      }
    }
  }

  // ---------------------------------------------------------------- baş

  late final V3 _hx, _hy, _hz;
  V3 hp(double x, double y, double z) {
    final r = build.head;
    return add3(head, add3(add3(mul3(_hx, x * r), mul3(_hy, y * r)), mul3(_hz, z * r)));
  }

  void hball(V3 o, V3 r, Mat m, Color Function(V3) col, {int u = 10, int v = 7, double e = 1, double bias = 0}) {
    final k = build.head;
    ball(hp(o.$1, o.$2, o.$3), mul3(r, k), m, col, x: _hx, y: _hy, z: _hz, u: u, v: v, e: e, bias: bias);
  }

  void htube(List<V3> p, List<double> r, Mat m, Color Function(double, V3) col, {int u = 7, int steps = 3, double flat = 1, double bias = 0}) =>
      tube([for (final q in p) hp(q.$1, q.$2, q.$3)], [for (final x in r) x * build.head], m, col, u: u, steps: steps, flat: flat, hint: _hx, bias: bias);

  void _head() {
    final cu = cos(headUp), su = sin(headUp), ct = cos(headTurn * .3), st = sin(headTurn * .3);
    _hy = unit3((st * cu, ct * cu, su));
    _hx = unit3(cross3(_hy, (0, 0, 1)));
    _hz = cross3(_hx, _hy);
    final kind = c.kind, m = build.mat, bot = kind == 'robot';
    tube([add3(neck, mul3(up, -.12)), hp(0, -.04, -.35)], [.2 * build.bulk, .19 * build.bulk], m, (_, _) => dark(body, .1), u: 9, steps: 1);
    final (w, l, h) = switch (kind) {
      'frog' => (.72, .62, .54),
      'alien' => (.62, .58, .72),
      'robot' => (.58, .52, .52),
      'bear' || 'crown' => (.64, .6, .6),
      _ => (.6, .57, .6),
    };
    // Kafa: göz çevresi koyulaşır, çene açık renk
    hball((0, 0, 0), (w, l, h), m, (d) {
      final f = ((d.$2 - .35) * 2.4).clamp(0.0, 1.0) * ((-d.$3 + .12) * 3).clamp(0.0, 1.0);
      return bot ? body : Color.lerp(body, belly, f)!;
    }, u: 18, v: 12, e: bot ? .6 : 1);
    _face(kind, w, l, h);
    _ears(kind, w, l, h);
    _hat(h);
  }

  void _face(String kind, double w, double l, double h) {
    final iris = switch (kind) { 'cat' => const Color(0xFFE9C22E), 'frog' => const Color(0xFFE8A42A), 'chick' => const Color(0xFF7A3B12), 'bear' => const Color(0xFF6B3A1A), _ => Color(c.iris ?? 0xFF2F7DD8) };
    if (kind == 'robot') {
      hball((0, l * .8, .06), (.44, .14, .2), _glass, (_) => const Color(0xFF10131C), u: 14, v: 8, e: .6, bias: .04);
      for (final s in [-1.0, 1.0]) {
        hball((s * .2, l * .98, .07), (.12, .08, shut ? .025 : .1), const Mat(glow: 1, gloss: .3), (_) => shut ? const Color(0xFFFF6A5A) : const Color(0xFF6CF4FF), bias: .12);
        hball((s * w * 1.02, 0, .02), (.1, .17, .17), _steel, (_) => dark(body, .35));
      }
      for (var i = -2; i <= 2; i++) {
        hball((i * .08, l * .95, -.24), (.025, .05, .07), _steel, (_) => _inkC, u: 6, v: 5, bias: .06);
      }
      return;
    }
    // Göz: beyazı, irisi, göz bebeği, parlaması ve kızgın göz kapağı
    final high = kind == 'frog', big = kind == 'alien';
    for (final s in [-1.0, 1.0]) {
      final o = high ? (s * .36, .22, .5) : (s * .25, l * .8, big ? .06 : .1), r = high ? .23 : (big ? .24 : .165);
      if (high) hball((o.$1, o.$2 - .05, o.$3 - .04), (.27, .27, .26), build.mat, (_) => body, u: 11, v: 8);
      hball(o, big ? (r * .8, r * .55, r * 1.15) : (r, r, r), _glass, (d) {
        if (big) return const Color(0xFF14101E);
        final a = acos((d.$2 * .97 - d.$1 * s * .12).clamp(-1.0, 1.0));
        return a < .3 ? _inkC : (a < .62 ? iris : (a < .75 ? dark(iris, .6) : const Color(0xFFF6F4EE)));
      }, u: 16, v: 12, bias: .03);
      hball((o.$1 - .05, o.$2 + r * (big ? .5 : .86), o.$3 + r * .42), (.035, .03, .035), const Mat(glow: 1), (_) => Colors.white, u: 6, v: 5, bias: .12);
      if (!big) {
        // Kapak: kapalıyken gözü örter, dövüşte kaş gibi eğik durur
        final lid = win ? .1 : (shut ? 1.0 : .42);
        g.grid(12, 5, (i, j) {
          final a = i * pi / 12 * 2, top = j / 5, z = 1 - top * (.45 + lid * 1.25), ring = sqrt(max(0, 1 - z * z));
          final d = (cos(a) * ring, sin(a) * ring, z), tilt = -s * d.$1 * .32;
          final q = (o.$1 + d.$1 * r * 1.09, o.$2 + d.$2 * r * 1.09, o.$3 + (d.$3 + (top > .9 ? -tilt * (shut ? 0 : 1) : 0)) * r * 1.07);
          return (at(hp(q.$1, q.$2, q.$3)), dir(unit3(add3(add3(mul3(_hx, d.$1), mul3(_hy, d.$2)), mul3(_hz, d.$3)))), top > .85 ? dark(body, .55) : body);
        }, build.mat, bias: .06);
        if (!high) htube([(s * .42, l * .82, .3 + (win ? .06 : .03)), (s * .26, l * .96, .31 + (win ? .08 : 0)), (s * .1, l * 1.02, win ? .33 : .22)], [.03, .055, .04], _fur, (_, _) => dark(body, .62), bias: .1);
      } else if (shut) {
        hball((o.$1, o.$2 + .02, o.$3), (r * .84, r * .6, r * 1.18), build.mat, (_) => body, bias: .1);
      }
    }
    final open = !win && b.act != EmuAct.idle && b.act != EmuAct.guard && b.act != EmuAct.recover || win;
    void mouth(double y, double z, double wd) {
      if (open) {
        hball((0, y, z), (wd * .62, .06, .1), _cloth, (_) => const Color(0xFF5A1420), u: 10, v: 6, bias: .08);
        hball((0, y + .03, z + .07), (wd * .5, .05, .028), _glass, (_) => Colors.white, u: 8, v: 5, bias: .14);
      } else {
        htube([(-wd, y - .06, z - .01), (-wd * .5, y, z - .03), (0, y + .02, z), (wd * .5, y, z - .03), (wd, y - .06, z - .01)], [.018, .022, .02, .022, .018], _cloth, (_, _) => dark(body, .75), u: 5, steps: 2, bias: .1);
      }
    }

    switch (kind) {
      case 'cat' || 'bunny' || 'bear' || 'crown' || 'roket':
        final big = kind == 'bear' || kind == 'crown', fox = c.id == 'kizil', z = -.16, y = l * .84, len = fox ? .32 : (big ? .24 : .14);
        hball((0, y, z), (big ? .27 : .22, len, big ? .2 : .15), build.mat, (d) => belly, u: 12, v: 8);
        hball((0, y + len * .93, z + .08), (big ? .1 : .065, .06, big ? .07 : .045), _slick, (_) => kind == 'bunny' ? const Color(0xFFE8788C) : _inkC, u: 8, v: 6, bias: .06);
        mouth(y + len * .78, z - .1, .1);
        if (kind == 'bunny') {
          for (final s in [-1.0, 1.0]) {
            hball((s * .035, y + len * .8, z - .16), (.033, .03, .06), _glass, (_) => Colors.white, u: 6, v: 5, bias: .1);
          }
        }
        if (kind == 'cat') {
          for (final s in [-1.0, 1.0]) {
            for (var i = -1; i <= 1; i++) {
              rod(hp(s * .17, y + .06, z + i * .03), hp(s * .56, y - .02, z + i * .1), .009, const Color(0xFFEDEAF2), u: 4, bias: .05);
            }
          }
        }
      case 'chick':
        const o = Color(0xFFF59A23);
        htube([(0, l * .78, -.02), (0, l * 1.12, -.05), (0, l * 1.45, -.12)], [.17, .13, .015], _leather, (_, _) => o, u: 10, flat: .7);
        htube([(0, l * .78, -.14), (0, l * (open ? 1.05 : 1.2), open ? -.27 : -.17)], [.12, .03], _leather, (_, _) => dark(o, .2), u: 9, flat: .6);
      case 'frog':
        htube([(-.56, l * .52, -.02), (-.3, l * .9, -.13), (0, l * 1.0, -.15), (.3, l * .9, -.13), (.56, l * .52, -.02)], [.025, .03, .03, .03, .025], _slick, (_, _) => dark(body, .65), u: 6, bias: .06);
        if (open) hball((0, l * .93, -.2), (.26, .09, .09), _cloth, (_) => const Color(0xFF5A1420), bias: .04);
        for (final (x, z, r) in const [(-.3, .28, .07), (.18, .36, .06), (.02, .42, .05)]) {
          hball((x, .2, z), (r, r, r * .7), _slick, (_) => dark(body, .25), u: 7, v: 5);
        }
      case 'alien':
        mouth(l * .95, -.36, .09);
        for (final s in [-1.0, 1.0]) {
          hball((s * .035, l * 1.0, -.2), (.016, .02, .02), _cloth, (_) => dark(body, .6), u: 5, v: 4, bias: .05);
        }
    }
  }

  void _ears(String kind, double w, double l, double h) {
    final hat = b.outfit?[OutfitSlot.hat], wob = sin(time * 6 + b.side) * .03 + (b.act == EmuAct.dodge ? 0 : 0);
    for (final s in [-1.0, 1.0]) {
      switch (kind) {
        case 'cat':
          htube([(s * .34, -.02, .4), (s * .44, -.02, .68), (s * (.5 + wob), -.06, c.id == 'kizil' ? 1.02 : .92)], [.24, .15, .012], build.mat, (t, n) => n.$2 > .55 && t < .75 ? const Color(0xFFE79AA4) : (c.id == 'kizil' && t > .7 ? _inkC : body), u: 9, flat: .5);
        case 'bear' || 'crown':
          hball((s * .46, -.04, .46), (.21, .11, .21), build.mat, (d) => d.$2 > .4 ? Color.lerp(body, belly, .7)! : body);
        case 'bunny':
          if (hat == null || true) htube([(s * .2, -.06, .46), (s * .27, -.1, .86), (s * (.34 + wob), -.2, 1.22), (s * (.36 + wob * 2), -.34, 1.5)], [.12, .17, .15, .05], build.mat, (t, n) => n.$2 > .5 && t > .12 && t < .92 ? const Color(0xFFF2A3B4) : body, u: 9, flat: .45);
        case 'alien':
          final tip = (s * (.42 + wob * 2), -.05, 1.12);
          htube([(s * .2, 0, .62), (s * .3, -.06, .9), tip], [.035, .03, .028], build.mat, (_, _) => dark(body, .2), u: 6);
          hball(tip, (.1, .1, .1), const Mat(glow: .85, gloss: .6), (_) => c.id == 'neon' ? const Color(0xFFFF4FD8) : const Color(0xFFFFE27A));
      }
    }
    switch (kind) {
      case 'crown':
        // Yele ve metal taç
        for (var i = 0; i < 11; i++) {
          final a = -.35 + i * (pi + .7) / 10;
          hball((cos(a) * .56, -.16, sin(a) * .54 - .02), (.23, .26, .23), _fur, (_) => const Color(0xFF9A5A18), u: 8, v: 6);
        }
        if (hat == null) _crown(.5, const Color(0xFFFFC93A), const Color(0xFFE8434F));
      case 'chick':
        for (final (x, z, r) in const [(0.0, .84, .09), (-.12, .76, .08), (.12, .74, .07)]) {
          htube([(x * .5, -.05, .5), (x, -.14, z)], [.1, r * .3], build.mat, (_, _) => c.id == 'kiraz' ? const Color(0xFF3E9A3A) : dark(body, .12), u: 7);
        }
      case 'robot':
        htube([(0, 0, .5), (0, 0, .82)], [.03, .025], _steel, (_, _) => dark(body, .4), u: 6);
        hball((0, 0, .88), (.09, .09, .09), const Mat(glow: .9), (_) => (time * 1.6 % 1) < .5 ? const Color(0xFFFF5A4A) : const Color(0xFF9A2A22));
    }
  }

  void _crown(double z, Color gold, Color gem) {
    for (var i = 0; i < 10; i++) {
      final a = i * pi / 5, e = (i + 1) * pi / 5, m = (a + e) / 2;
      V3 q(double an, double r, double h) => at(hp(cos(an) * r, sin(an) * r * .95 - .02, z + h));
      final inside = at(hp(0, 0, z));
      g.facet([q(a, .36, -.06), q(e, .36, -.06), q(e, .4, .14), q(m, .44, .36), q(a, .4, .14)], gold, _steel, inside: inside, two: true, bias: .03);
      if (i.isEven) hball((cos(m) * .4, sin(m) * .38, z + .1), (.045, .045, .05), _glass, (_) => gem, u: 6, v: 5, bias: .06);
    }
  }

  void _hat(double h) {
    final o = b.outfit?[OutfitSlot.hat], e = b.outfit?[OutfitSlot.glasses];
    if (e != null) {
      for (final s in [-1.0, 1.0]) {
        hball((s * .25, .6, .1), (.21, .05, .16), _glass, (_) => dark(Color(e.color), .2), u: 12, v: 7, bias: .22);
        rod(hp(s * .44, .5, .14), hp(s * .6, 0, .14), .025, Color(e.color), m: _steel, bias: .1);
      }
      rod(hp(-.06, .64, .12), hp(.06, .64, .12), .025, Color(e.color), m: _steel, bias: .22);
    }
    if (o == null) return;
    final col = Color(o.color), ac = Color(o.accent);
    switch (o.style) {
      case 'crown':
        _crown(.5, col, ac);
      case 'halo':
        final p = [for (var i = 0; i <= 14; i++) (cos(i * pi / 7) * .42, sin(i * pi / 7) * .4, .95)];
        htube(p, List.filled(15, .05), const Mat(glow: .8, gloss: .8), (_, _) => col, steps: 1);
      case 'horns' || 'viking':
        if (o.style == 'viking') hball((0, -.02, .26), (.62, .6, .42), _steel, (_) => col, u: 14);
        for (final s in [-1.0, 1.0]) {
          htube([(s * .4, 0, .5), (s * .66, .02, .66), (s * .62, .06, .96)], [.13, .1, .015], _leather, (_, _) => o.style == 'viking' ? ac : col);
        }
      case 'party' || 'wizard' || 'santa':
        final f = o.style == 'santa' ? .3 : 0.0;
        if (o.style == 'wizard') hball((0, 0, .46), (.78, .76, .05), _cloth, (_) => col, u: 16);
        htube([(0, 0, .42), (0, -.05, .85), (f, -.12, o.style == 'party' ? 1.15 : 1.35)], [.44, .24, .03], _cloth, (t, _) => (t * 6).floor().isOdd && o.style == 'party' ? ac : col, u: 12);
        if (o.style != 'wizard') hball((f, -.12, o.style == 'party' ? 1.17 : 1.38), (.1, .1, .1), _fur, (_) => ac);
      case 'phones':
        htube([(-.62, 0, .05), (-.5, 0, .55), (0, 0, .76), (.5, 0, .55), (.62, 0, .05)], List.filled(5, .05), _leather, (_, _) => col);
        for (final s in [-1.0, 1.0]) {
          hball((s * .64, 0, .02), (.12, .2, .22), _leather, (d) => d.$1 * s > .6 ? ac : col);
        }
      case 'flowers':
        for (var i = 0; i < 12; i++) {
          hball((cos(i * pi / 6) * .5, sin(i * pi / 6) * .48, .4), (.1, .1, .1), _cloth, (_) => i.isEven ? col : ac, u: 7, v: 5);
        }
      default:
        // Siperli, geniş kenarlı ya da silindir gövdeli şapkalar
        final tall = const {'tophat': .55, 'chef': .5, 'cowboy': .34, 'fedora': .3, 'pirate': .34, 'grad': .1}[o.style] ?? .26;
        final brim = const {'cowboy': .92, 'fedora': .8, 'tophat': .78, 'bucket': .72, 'pirate': .82, 'grad': .7}[o.style] ?? 0.0;
        hball((0, -.03, .34 + tall * .4), (.57, .55, .16 + tall * .72), _cloth, (d) => d.$3 < -.1 && brim > 0 ? ac : col, u: 14, v: 9, e: o.style == 'tophat' || o.style == 'chef' ? .5 : .85);
        if (brim > 0) hball((0, -.02, .4), (brim, brim * .95, .05), _cloth, (_) => col, u: 16);
        if (o.style == 'cap') hball((0, .56, .34), (.36, .36, .045), _cloth, (_) => ac, u: 12);
        if (o.style == 'beanie') hball((0, -.03, .84), (.13, .13, .13), _fur, (_) => ac);
    }
  }

  void _tail() {
    final w = sin(time * 4 + b.side) * .22, o = add3(hip, add3(mul3(front, -.3), (0, 0, .02)));
    V3 q(double x, double y, double z) => add3(o, (x, y, z));
    switch (c.kind) {
      case 'cat':
        if (c.id == 'kizil') {
          tube([o, q(w * .5, -.5, -.05), q(w, -1.0, .25), q(w * 1.4, -1.25, .85)], [.1, .27, .3, .04], _fur, (t, _) => t > .72 ? const Color(0xFFFFF4E6) : body, u: 10);
        } else {
          tube([o, q(w * .4, -.5, -.1), q(w, -.95, .2), q(w * 1.6, -1.05, .75), q(w * 1.2, -.85, 1.05)], [.09, .08, .075, .07, .05], build.mat, (t, _) => c.id == 'mirnav' && (t * 9).floor().isOdd ? dark(body, .35) : body, u: 7);
        }
      case 'bear' || 'bunny':
        orb(q(0, -.12, 0), c.kind == 'bunny' ? .19 : .13, _fur, c.kind == 'bunny' ? belly : body);
      case 'chick':
        for (var i = -1; i <= 1; i++) {
          tube([o, q(i * .22, -.5, .16 + .05 * i.abs())], [.1, .03], build.mat, (_, _) => dark(body, .15), u: 6, flat: .5);
        }
      case 'crown':
        tube([o, q(w * .5, -.6, -.2), q(w, -1.0, .2)], [.07, .06, .05], _fur, (_, _) => body, u: 6);
        orb(q(w, -1.02, .28), .16, _fur, const Color(0xFF9A5A18));
    }
  }

  /// Karakterin kendine has parçası: buz dikenleri, mücevher, roket çantası…
  void _extras() {
    V3 back(double x, double z, [double d = -.36]) => add3(hip, add3(add3(mul3(side, x), mul3(up, z)), mul3(front, d)));
    switch (c.id) {
      case 'buzul' || 'zumrut':
        final ice = c.id == 'buzul', col = ice ? const Color(0xFFD4F6FF) : const Color(0xFF2BE59A);
        for (final (x, z, l) in const [(-.5, 1.1, .5), (.5, 1.1, .5), (-.24, 1.0, .62), (.24, .95, .62), (0.0, .6, .5)]) {
          g.shard(at(back(x, z, -.26)), at(back(x * 1.45, z + l * .75, -.38 - l * .6)), .13, col, Mat(gloss: 1, shine: 30, rim: .8, glow: ice ? .25 : .15), seed: x + 2);
        }
      case 'roket':
        for (final s in [-1.0, 1.0]) {
          tube([back(s * .2, .25, -.45), back(s * .2, .95, -.45)], [.17, .15], _steel, (t, _) => t > .85 ? const Color(0xFFE8434F) : const Color(0xFFDCE2EC), u: 10);
          tube([back(s * .2, .2, -.45), back(s * .2, .06, -.45)], [.1, .15], _steel, (_, _) => const Color(0xFF3A3F4C), u: 9, steps: 1);
        }
        hball((0, 0, .04), (.84, .82, .84), const Mat(alpha: .08, edge: .75, gloss: 1, shine: 50, rim: .9), (_) => const Color(0xFFBFE4FF), u: 18, v: 12, bias: .9);
        ball(add3(neck, mul3(up, .06)), (.46, .44, .09), _steel, (_) => const Color(0xFFDCE2EC), u: 14);
      case 'dalga' || 'mercan':
        tube([back(0, 1.15), back(0, .8, -.75), back(0, .3)], [.05, .06, .05], _slick, (_, _) => c.id == 'dalga' ? const Color(0xFF8BE9FF) : const Color(0xFFFFD0B8), u: 6, flat: 3);
      case 'inci':
        for (var i = 0; i < 9; i++) {
          orb(add3(neck, add3(mul3(side, cos(i * pi / 8) * .34), add3(mul3(front, sin(i * pi / 8) * .36), mul3(up, -.08 - .12 * sin(i * pi / 8))))), .07, const Mat(gloss: 1, shine: 30, rim: .6), const Color(0xFFFFF8FF), u: 7, v: 5, bias: .05);
        }
      case 'lacivert':
        tube([back(0, .9, -.4), back(0, 1.5, -.5), back(0, 1.62, -.2)], [.09, .08, .1], _steel, (_, _) => const Color(0xFFFFC93A), u: 8);
    }
  }
}
