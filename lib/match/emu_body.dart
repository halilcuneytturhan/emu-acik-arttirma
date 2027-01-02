part of 'emu_match.dart';

const _fur = Mat(gloss: .1, shine: 8, rim: .4), _slick = Mat(gloss: .75, shine: 34, rim: .4), _steel = Mat(gloss: .9, shine: 40, rim: .3, metal: .85);
const _cloth = Mat(gloss: .12, shine: 10, rim: .25), _leather = Mat(gloss: .55, shine: 22, rim: .25), _glass = Mat(gloss: 1, shine: 60, rim: .3);
const _inkC = Color(0xFF1E1A24);

/// Karakterin yüzeyi. Biçim hepsinde mağazadakiyle aynıdır.
Mat _matOf(EmuCharacter c) => switch (c.id) {
  'kor' => const Mat(gloss: .25, shine: 14, rim: .5, glow: .42),
  'neon' => const Mat(gloss: .6, shine: 26, rim: .5, glow: .45),
  'buzul' => const Mat(gloss: .7, shine: 30, rim: .7, glow: .4),
  'zumrut' => const Mat(gloss: .9, shine: 36, rim: .4, metal: .1, glow: .3),
  'inci' => const Mat(gloss: .8, shine: 26, rim: .5, glow: .36),
  'altin_bip' => const Mat(gloss: .9, shine: 36, rim: .3, metal: .45, glow: .2),
  _ => switch (c.kind) {
    'robot' => const Mat(gloss: .8, shine: 34, rim: .3, metal: .2, glow: .3),
    'frog' => const Mat(gloss: .55, shine: 26, rim: .35, glow: .36),
    _ => const Mat(gloss: .2, shine: 12, rim: .35, glow: .38),
  },
};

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
  _EmuBody(this.g, this.b, this.time, this.win) : c = b.c, mat = _matOf(b.c) {
    body = Color(c.body);
    belly = Color(c.belly);
    _pose();
  }

  final Soft3D g;
  final EmuFighter b;
  final EmuCharacter c;
  final Mat mat;
  final double time;
  final bool win;
  late final Color body, belly;

  static const hipZ = 1.5, thigh = .42, shin = .42, upper = .62, fore = .6;

  /// Mağazadaki yumurta gövdenin yarıçapı ve önden arkaya basıklığı.
  static const R = 1.2, flat = .9;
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
    final hd = <V3>[(-1.05, 1.1, 1.62 + breathe * .04), (1.15, .75, 1.42 + breathe * .04)], ft = <V3>[(-.42, .55, .14), (.46, -.5, .14)];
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
          h = (0, 0, 2.35);
          lean = .3 + .45 * k;
          twist = (i == 0 ? .75 : -.75) * k;
          ft[0] = (-.95, .3, 1.35);
          ft[1] = (.95, .3, 1.35);
          hd[0] = (-.8, 1.1, 3.7);
          hd[1] = (.8, 1.1, 3.7);
          final e = b.stage == 2;
          hd[i] = mix3(b.punchT > .3 ? hd[i] : (i == 0 ? -.9 : .9, .5, 4.4), e ? (.05, 1.5, 2.5) : (.05, 1.9, 2.0), k);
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
    // Tek parça yumurta gövde: baş ve gövde birlikte eğilir ve döner
    up = unit3((sin(v[4]), sin(v[3] * .6), cos(v[3] * .6) * cos(v[4])));
    final sg = mirror ? -1.0 : 1.0, yw = sg * (sg * v[5] * .4).clamp(-.1, .5) + headTurn * .4;
    side = unit3(cross3((sin(yw), cos(yw), 0), up));
    front = cross3(up, side);
    ctr = add3(hip, mul3(up, .68));
    head = add3(ctr, mul3(up, R * .45));
    final lying = b.act == EmuAct.dead || b.act == EmuAct.down || b.act == EmuAct.pinned;
    for (var i = 0; i < 2; i++) {
      final s = i == 0 ? -1.0 : 1.0;
      shoulder[i] = ap(s * .88, .3, 0);
      hips[i] = ap(s * .42, 1.12, 0);
      final z = v[10 + i * 3], to = _out((v[8 + i * 3], v[9 + i * 3], z - .55 * ((z - 1.2) / 1.2).clamp(0.0, 1.0)));
      hand[i] = _reach(shoulder[i], to, 2.0);
      elbow[i] = _bend(shoulder[i], hand[i], upper, fore, (s * .9, -.2, -.7));
      foot[i] = _reach(hips[i], (v[14 + i * 3] * 1.15, v[15 + i * 3] * (lying ? .5 : .8), v[16 + i * 3]), 2.1);
      knee[i] = _bend(hips[i], foot[i], thigh, shin, (s * .3, 1, .15));
    }
  }

  /// Mağazadaki 3B modelin bu duruştaki kemikleri.
  KuklaPoz poz() {
    final k = b.scale;
    Float64List yer(V3 x, V3 y, V3 z, V3 o) {
      final a = dir(x), c = dir(y), d = dir(z), e = at(o);
      return Float64List.fromList([a.$1 * k, a.$2 * k, a.$3 * k, c.$1 * k, c.$2 * k, c.$3 * k, d.$1 * k, d.$2 * k, d.$3 * k, e.$1, e.$2, e.$3]);
    }

    // Eğri boyunca duraklar: [q] 0..1 arası, dışında düz uzar. Kol gövdenin
    // içinden geçmez, yanından dolanır.
    List<(V3, V3)> egri(V3 a, V3 m, V3 z, double boy, {bool kol = false}) {
      final c = kol ? sub3(mul3(m, 1.4), mul3(add3(a, z), .2)) : mix3(m, mul3(add3(a, z), .5), .4);
      final l = <V3>[];
      for (var i = 0; i < Kukla.durak; i++) {
        final q = Kukla.durakBas + (Kukla.durakSon - Kukla.durakBas) * i / (Kukla.durak - 1), t = q.clamp(0.0, 1.0);
        var o = add3(add3(mul3(a, (1 - t) * (1 - t)), mul3(c, 2 * t * (1 - t))), mul3(z, t * t));
        if (kol && t > 0 && t < 1) o = mix3(o, _disari(o, .16), min(1, t * 2.5) * (t > .85 ? (1 - t) / .15 : 1));
        l.add(add3(o, mul3(unit3(add3(mul3(sub3(c, a), 1 - t + .001), mul3(sub3(z, c), t + .001))), (q - t) * boy)));
      }
      return [
        for (var i = 0; i < l.length; i++) (l[i], unit3(sub3(l[min(i + 1, l.length - 1)], l[max(0, i - 1)]))),
      ];
    }

    final vur = !win && (b.act == EmuAct.jab || b.act == EmuAct.mount || b.act == EmuAct.power);
    final kol = [
      for (final i in const [0, 1])
        () {
          final s = i == 0 ? -1.0 : 1.0;
          final t0 = unit3(add3(add3(mul3(side, s * .5642), mul3(front, .0537)), mul3(up, -.8239))), u0 = unit3(sub3(front, mul3(t0, dot3(front, t0))));
          final l = egri(shoulder[i], elbow[i], hand[i], Kukla.kolBoy * R, kol: true);
          // Çevre yönü omuzdan ele taşınır: kol kalkınca burkulmaz.
          var u = u0;
          return [
            for (final (j, (o, t)) in l.indexed)
              () {
                u = unit3(sub3(u, mul3(t, dot3(u, t))));
                final e = R * (vur && j > 9 ? 1.12 : 1.0);
                return yer(mul3(u, e), mul3(t, e), mul3(cross3(u, t), e), o);
              }(),
          ];
        }(),
    ];
    final bacak = <List<Float64List>>[], ayak = <Float64List>[];
    for (var i = 0; i < 2; i++) {
      final a = hips[i], f = foot[i].$3 > .7 && !win ? _disari(foot[i], .22) : foot[i], toe = f.$3 > .7 && !win ? unit3(add3(unit3(sub3(f, a)), (0, 0, .5))) : unit3((f.$1 * .25, 1, 0));
      final x = unit3(cross3(toe, (0, 0, 1))), y = cross3(x, toe);
      ayak.add(yer(mul3(x, R), mul3(y, R), mul3(toe, R), f));
      bacak.add([
        for (final (j, (o, t)) in egri(add3(f, mul3(y, .06)), knee[i], a, .5).indexed)
          () {
            final u = unit3(sub3(x, mul3(t, dot3(x, t)))), e = .29 + .05 * j / Kukla.durak;
            return yer(mul3(u, e), mul3(t, e), mul3(cross3(t, u), e), o);
          }(),
      ]);
    }
    final bagir = !win && b.act != EmuAct.idle && b.act != EmuAct.guard && b.act != EmuAct.recover;
    return KuklaPoz(govde: yer(mul3(side, R), mul3(up, R), mul3(front, R), ctr), kol: kol, bacak: bacak, ayak: ayak, olcek: R * k, goz: shut && !win ? .1 : 1, mutlu: win, bagir: bagir || win);
  }

  V3 ctr = (0, 0, 0);

  /// Mağaza çiziminin ölçüsüyle gövdedeki nokta: [x] yana, [y] aşağı, [d] öne.
  V3 ap(double x, double y, double d) => add3(ctr, add3(add3(mul3(side, x * R), mul3(front, d * R)), mul3(up, -y * R)));

  /// Eli gövdenin içinden dışına iter.
  V3 _out(V3 p) {
    final d = sub3(p, ctr), x = dot3(d, side) / R, y = dot3(d, front) / R / flat, z = -dot3(d, up) / R;
    final w = _w(z.clamp(-1.0, 1.4)) + .2, l = sqrt(x * x + y * y);
    if (l >= w || z < -1.15 || z > 1.5) return p;
    final k = l < .05 ? 1.0 : w / l;
    return ap(x * k, z, (l < .05 ? w : y * k) * flat);
  }

  /// Yumurtanın içinde kalan noktayı yüzeyin [pay] kadar dışına taşır.
  V3 _disari(V3 p, double pay) {
    final d = sub3(p, ctr), x = dot3(d, side) / R, y = dot3(d, front) / R / flat, z = -dot3(d, up) / R - .2;
    bool icte(double k) => (z * k).abs() < 1.2 + pay && sqrt(x * x + y * y) * k < _w((z * k * 1.2 / (1.2 + pay) + .2).clamp(-1.0, 1.4)) + pay;
    if (!icte(1)) return p;
    var k = 1.0;
    while (k < 8 && icte(k)) {
      k *= 1.06;
    }
    return ap(x * k, z * k + .2, y * k * flat);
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
  late final double _z = b.z + (b.act == EmuAct.dodge || b.kit.pose == EmuPose.roll && b.act == EmuAct.power || b.act == EmuAct.fall ? 0 : -(1 - _cp) * (pivot - 1.02));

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
    g
      ..ink = .062 * b.scale
      ..inkColor = Color.lerp(body, const Color(0xFF1A1020), .72)!;
    _behind();
    _legs();
    _egg();
    _arms();
    _ears();
    g.ink = 0;
    _face();
    _front();
    _wear();
  }

  // -------------------------------------------------- yumurta gövde ve yüzey

  /// Mağazadaki yumurtanın yarı genişliği, tepeden (-1) dibe (1.4).
  static final List<double> _prof = () {
    final p = <(double, double)>[];
    void curve(double x0, double y0, double x1, double y1, double x2, double y2, double x3, double y3) {
      for (var i = 0; i <= 40; i++) {
        final t = i / 40, s = 1 - t, a = s * s * s, b = 3 * s * s * t, c = 3 * s * t * t, d = t * t * t;
        p.add((a * y0 + b * y1 + c * y2 + d * y3, a * x0 + b * x1 + c * x2 + d * x3));
      }
    }

    curve(0, -1, .62, -1, 1.08, -.4, 1.08, .45);
    curve(1.08, .45, 1.08, 1.05, .66, 1.4, 0, 1.4);
    return [
      for (var i = 0; i <= 96; i++)
        () {
          final y = -1 + i * 2.4 / 96;
          for (var k = 1; k < p.length; k++) {
            if (p[k].$1 >= y - 1e-9) {
              final a = p[k - 1], b = p[k], d = b.$1 - a.$1;
              return d < 1e-9 ? b.$2 : a.$2 + (b.$2 - a.$2) * ((y - a.$1) / d).clamp(0.0, 1.0);
            }
          }
          return 0.0;
        }(),
    ];
  }();

  static double _w(double y) {
    final f = ((y + 1) / 2.4 * 96).clamp(0.0, 95.999), i = f.floor();
    return _prof[i] + (_prof[i + 1] - _prof[i]) * (f - i);
  }

  /// Gövdenin ön yüzünde nokta ve dik yönü (yerel uzay).
  (V3, V3) skin(double x, double y, [double lift = 0]) {
    final yy = y.clamp(-.995, 1.39), w = _w(yy), xx = x.clamp(-w * .985, w * .985), d = sqrt(max(0, w * w - xx * xx));
    final n = _norm(xx, d, yy);
    return (add3(ap(xx, yy, d * flat), mul3(n, lift)), n);
  }

  V3 _norm(double x, double d, double y) {
    final a = _w(min(1.4, y + .03)), b = _w(max(-1, y - .03)), s = (a * a - b * b) / .12;
    return unit3(add3(add3(mul3(side, x), mul3(front, d / flat)), mul3(up, s)));
  }

  void _egg() {
    const u = 24, v = 16;
    g.inkBack = 1.1;
    g.grid(u, v, (i, j) {
      final y = .2 - 1.2 * cos(j * pi / v), w = _w(y), a = i * 2 * pi / u, x = cos(a) * w, d = sin(a) * w;
      return (at(ap(x, y, d * flat)), dir(j == 0 ? up : (j == v ? mul3(up, -1) : _norm(x, d, y))), body);
    }, mat);
    g.inkBack = .22;
    oval(0, .85, .725, .625, belly, layer: 1, m: const Mat(gloss: .1, rim: .2, glow: .55), u: 22, rings: 4);
  }

  /// Gövdenin üstüne boyanan biçim. [p] mağaza çiziminin ölçüsüyle.
  void patch(List<(double, double)> p, Color c, {int layer = 2, Mat m = _cloth, int rings = 1}) {
    var cx = 0.0, cy = 0.0;
    for (final (x, y) in p) {
      cx += x / p.length;
      cy += y / p.length;
    }
    g.grid(p.length, rings, (i, j) {
      final k = max(.01, j / rings);
      final (o, n) = skin(cx + (p[i].$1 - cx) * k, cy + (p[i].$2 - cy) * k, .008 * layer);
      return (at(o), dir(n), c);
    }, m, bias: .1 + .05 * layer);
  }

  void oval(double x, double y, double rx, double ry, Color c, {int layer = 2, Mat m = _cloth, int u = 14, int rings = 2}) =>
      patch([for (var i = 0; i < u; i++) (x + cos(i * 2 * pi / u) * rx, y + sin(i * 2 * pi / u) * ry)], c, layer: layer, m: m, rings: rings);

  /// Gövdenin üstünde mürekkep çizgisi.
  void line(List<(double, double)> p, double r, Color c, {int layer = 4}) =>
      tube([for (final (x, y) in p) skin(x, y, .01).$1], List.filled(p.length, r * R), _cloth, (_, _) => c, u: 5, steps: 2, bias: .1 + .05 * layer);

  // ------------------------------------------------------------ kol, bacak

  void _arms() {
    for (var i = 0; i < 2; i++) {
      final s = shoulder[i], e = elbow[i], h = hand[i], d = unit3(sub3(h, e));
      final hit = !win && (b.act == EmuAct.jab || b.act == EmuAct.mount || b.act == EmuAct.power), f = hit ? .34 : .3;
      tube([s, mix3(s, e, .5), e, mix3(e, h, .5), h], [.25, .25, .25, .25, .26], mat, (_, _) => body, u: 10, steps: 2);
      // Yumruk: tombul pati, başparmak ve parmak çizgileri
      final x = unit3(cross3(d, (0, .01, 1))), z = cross3(x, d), o = add3(h, mul3(d, .1));
      ball(o, (f, f * .98, f * .94), mat, (_) => body, x: x, y: d, z: z, u: 12, v: 8);
      final ink = g.ink;
      g.ink = 0;
      ball(add3(o, add3(mul3(x, (i == 0 ? 1 : -1) * f * .72), mul3(z, f * .45))), (.11, .15, .11), mat, (_) => Color.lerp(body, Colors.white, .12)!, x: x, y: d, z: z, u: 7, v: 5, bias: .04);
      for (final k in [-.35, .35]) {
        tube([for (final a in [-.5, .1, .7]) add3(o, add3(mul3(x, k * f), add3(mul3(d, cos(a) * f * .95), mul3(z, sin(a) * f * .95))))], const [.018, .02, .018], _cloth, (_, _) => g.inkColor, u: 4, steps: 2, bias: .08);
      }
      if (i == 0) {
        if (b.outfit?[OutfitSlot.watch] case final o?) tube([add3(h, mul3(d, -.3)), add3(h, mul3(d, -.2))], [.28, .28], _steel, (_, _) => Color(o.color), u: 10, steps: 1, bias: .05);
      }
      g.ink = ink;
    }
  }

  void _legs() {
    final shoe = b.outfit?[OutfitSlot.shoes], col = Color.lerp(body, Colors.black, .1)!;
    for (var i = 0; i < 2; i++) {
      final a = hips[i], n = knee[i], f = foot[i], high = f.$3 > .7;
      final ink = g.ink;
      if (!high) g.ink = 0;
      tube([a, n, add3(f, (0, -.03, .1))], [.33, .3, .27], mat, (_, _) => col, u: 10, bias: high ? 0 : -.3);
      g.ink = ink;
      // Tekmede taban ileri bakar, yerde ayak düz durur
      final toe = high ? unit3(add3(unit3(sub3(f, a)), (0, 0, .5))) : unit3((f.$1 * .25, 1, 0));
      final x = unit3(cross3(toe, (0, 0, 1))), z = cross3(x, toe), o = add3(f, add3(mul3(toe, .14), (0, 0, .05)));
      ball(o, (.31, .42, .2), shoe != null ? _leather : mat, (d) => shoe == null ? col : (d.$3 < -.4 ? Color(shoe.accent) : Color(shoe.color)), x: x, y: toe, z: z, u: 12, v: 7);
    }
  }

  // ------------------------------------------------------------------- baş

  /// Şapka ve gözlük ölçüsü: başın yarıçapı .6 sayılır.
  V3 hp(double x, double y, double z) => ap(x / .6, -z / .6, y / .6);

  void hball(V3 o, V3 r, Mat m, Color Function(V3) col, {int u = 10, int v = 7, double e = 1, double bias = 0}) =>
      ball(hp(o.$1, o.$2, o.$3), mul3(r, R / .6), m, col, x: side, y: front, z: up, u: u, v: v, e: e, bias: bias);

  void htube(List<V3> p, List<double> r, Mat m, Color Function(double, V3) col, {int u = 7, int steps = 3, double flat = 1, double bias = 0}) =>
      tube([for (final q in p) hp(q.$1, q.$2, q.$3)], [for (final x in r) x * R / .6], m, col, u: u, steps: steps, flat: flat, hint: side, bias: bias);

  /// Mağaza ölçüsüyle küre ve tüp.
  void aball(double x, double y, double d, V3 r, Mat m, Color c, {int u = 10, int v = 7, double bias = 0}) => ball(ap(x, y, d), mul3(r, R), m, (_) => c, x: side, y: front, z: up, u: u, v: v, bias: bias);
  void atube(List<V3> p, List<double> r, Mat m, Color c, {int u = 9, int steps = 3, double flat = 1, double bias = 0}) =>
      tube([for (final q in p) ap(q.$1, q.$2, q.$3)], [for (final x in r) x * R], m, (_, _) => c, u: u, steps: steps, flat: flat, hint: side, bias: bias);

  void _ears() {
    const pink = Color(0xFFFFB3C7);
    final w = sin(time * 5 + b.side) * .04, ink = g.ink;
    void plain(void Function() f) {
      g.ink = 0;
      f();
      g.ink = ink;
    }

    for (final k in [-1.0, 1.0]) {
      switch (c.kind) {
        case 'cat':
          atube([(k * .5, -.55, 0), (k * .68, -.88, -.02), (k * (.93 + w), -1.3, -.04)], [.4, .27, .03], mat, body, flat: .42);
          plain(() => atube([(k * .56, -.72, .1), (k * .68, -.88, .09), (k * (.85 + w), -1.13, .02)], [.22, .17, .02], _cloth, c.id == 'gece' ? const Color(0xFF6C66A8) : pink, flat: .4, bias: .1));
        case 'bear':
          aball(k * .7, -.78, 0, (.34, .2, .34), mat, body, u: 13, v: 9);
          plain(() => aball(k * .7, -.78, .13, (.19, .1, .19), _cloth, belly, bias: .08));
        case 'bunny':
          atube([(k * .36, -.75, 0), (k * .44, -1.2, -.02), (k * (.52 + w), -1.65, -.06), (k * (.55 + w * 2), -1.8, -.08)], [.17, .23, .2, .1], mat, body, flat: .55);
          plain(() => atube([(k * .4, -1.0, .1), (k * .45, -1.25, .11), (k * (.51 + w), -1.62, .05)], [.1, .13, .09], _cloth, pink, flat: .4, bias: .1));
        case 'frog':
          aball(k * .48, -.8, .02, (.37, .33, .37), mat, body, u: 13, v: 9);
        case 'alien':
          final tip = (k * (.6 + w), -1.45, 0.0);
          plain(() => atube([(k * .3, -.85, 0), (k * .42, -1.15, 0), tip], [.05, .045, .045], _cloth, g.inkColor, u: 6));
          aball(tip.$1, tip.$2, 0, (.16, .16, .16), const Mat(gloss: .7, glow: .3), const Color(0xFFFF7AB6));
        case 'robot':
          aball(k * 1.05, 0, 0, (.14, .2, .22), _steel, const Color(0xFF8A96AA));
      }
    }
    switch (c.kind) {
      case 'chick':
        atube([(0, -.9, 0), (-.14, -1.25, 0), (-.05, -1.42, .02)], [.17, .13, .04], mat, body);
        atube([(.1, -.9, -.02), (.1, -1.3, -.02), (.02, -1.55, 0)], [.17, .13, .04], mat, body);
      case 'robot':
        plain(() => atube([(0, -.95, 0), (0, -1.4, 0)], [.05, .045], _cloth, g.inkColor, u: 6, steps: 1));
        aball(0, -1.42, 0, (.16, .16, .16), const Mat(glow: .7, gloss: .6), (time * 2 % 1) < .5 ? const Color(0xFFFF5A5A) : const Color(0xFF8A2A2A));
    }
  }

  /// Yüz: mağazadaki çizimin aynısı, gövdenin üstüne sarılmış.
  void _face() {
    final dy = -headUp.clamp(-.4, .5) * .28, ey = -.12 + dy, night = c.id == 'gece', bot = c.kind == 'robot';
    const shiny = Mat(gloss: .5, shine: 40, rim: .1);
    for (final k in [-1.0, 1.0]) {
      final x = k * .42;
      if (bot) {
        List<(double, double)> box(double w, double h) => [
          for (final (a, q) in const [(-1.0, -.6), (-.8, -1.0), (0.0, -1.0), (.8, -1.0), (1.0, -.6), (1.0, 0.0), (1.0, .6), (.8, 1.0), (0.0, 1.0), (-.8, 1.0), (-1.0, .6), (-1.0, 0.0)]) (x + a * w, ey + q * h),
        ];
        patch(box(.21, shut ? .05 : .18), const Color(0xFF15202E), layer: 2, m: shiny, rings: 2);
        patch(box(.13, shut ? .015 : .1), shut ? const Color(0xFFFF6A5A) : const Color(0xFF6CF0FF), layer: 3, m: const Mat(glow: .95), rings: 2);
        continue;
      }
      final big = c.eyes == 2, eh = big ? .25 : .21, ew = big ? .2 : .165;
      if (shut && !win) {
        // Vurulunca sıkılan göz: > <
        if (b.act == EmuAct.hurt || b.act == EmuAct.dead || b.act == EmuAct.down) {
          line([(x + k * .14, ey - .13), (x - k * .12, ey), (x + k * .14, ey + .13)], .045, _inkC);
        } else {
          line([(x - ew, ey), (x, ey + .02), (x + ew, ey)], .045, _inkC);
        }
        continue;
      }
      if (c.eyes == 1 || win) {
        line([for (var i = 0; i <= 6; i++) (x - cos(i * pi / 6) * (ew + .02), ey + .08 - sin(i * pi / 6) * .17)], .045, _inkC);
        continue;
      }
      if (c.eyes == 4) {
        List<(double, double)> star(double m) => [for (var q = 0; q < 10; q++) (x + cos(-pi / 2 + q * pi / 5) * (q.isEven ? .21 : .1) * m, ey + sin(-pi / 2 + q * pi / 5) * (q.isEven ? .21 : .1) * m)];
        patch(star(1.25), _inkC, layer: 2);
        patch(star(1), Color(c.iris ?? 0xFFF2C14E), layer: 3, m: shiny);
        continue;
      }
      oval(x, ey, ew, eh, night ? const Color(0xFFFFE27A) : _inkC, layer: 2, m: shiny, u: 16);
      if (c.iris != null || c.pack.price > 0 || c.pack.pro) {
        oval(x, ey + eh * .36, ew * .75, eh * .5, Color.lerp(_inkC, night ? const Color(0xFFFFB020) : Color(c.iris ?? c.pack.color), .85)!, layer: 3, m: shiny, rings: 1);
      }
      if (night) oval(x, ey, ew * .25, eh * .8, _inkC, layer: 4, u: 10, rings: 1);
      oval(x - ew * .36, ey - eh * .4, big ? .1 : .08, big ? .1 : .08, Colors.white, layer: 5, m: const Mat(glow: .9), u: 10, rings: 1);
      oval(x + ew * .4, ey + eh * .36, .04, .04, Colors.white, layer: 5, m: const Mat(glow: .9), u: 8, rings: 1);
      if (c.eyes == 3) {
        patch([for (var i = 0; i <= 10; i++) (x + cos(pi + i * pi / 10) * (ew + .03), ey + sin(pi + i * pi / 10) * (eh + .03))], body, layer: 6, m: mat, rings: 2);
        line([(x - ew - .02, ey), (x, ey + .01), (x + ew + .02, ey)], .04, _inkC, layer: 7);
      }
    }
    if (c.id == 'zibo') {
      oval(0, -.62 + dy, .13, shut ? .03 : .15, _inkC, m: shiny);
      if (!shut) oval(-.04, -.67 + dy, .05, .05, Colors.white, layer: 5, m: const Mat(glow: .9), u: 8, rings: 1);
    }
    for (final k in [-1.0, 1.0]) {
      oval(k * .74, ey + .34, .17, .09, Color.lerp(body, bot ? const Color(0xFFFF8A3C) : const Color(0xFFFF6F91), .47)!, layer: 1, m: mat, rings: 1);
    }
    // Ağız: vururken ve darbede bağırır
    final my = ey + .36, ink = night ? const Color(0xFFFFE27A) : _inkC, yell = !win && b.act != EmuAct.idle && b.act != EmuAct.guard && b.act != EmuAct.recover;
    if (c.id == 'kizil') {
      oval(0, .3 + dy, .31, .15, Color.lerp(body, belly, .9)!, layer: 1, m: mat);
      oval(0, .16 + dy, .08, .06, _inkC, layer: 5, m: shiny, u: 10, rings: 1);
    }
    if (c.kind == 'chick') {
      const o = Color(0xFFFF9A3C);
      final (p, n) = skin(0, my + .02);
      tube([add3(p, mul3(n, -.05)), add3(p, mul3(n, .3))], [.2, .02], _leather, (_, _) => o, u: 10, flat: yell ? .9 : .6, hint: side, bias: .3);
      if (yell) oval(0, my + .17, .1, .07, const Color(0xFF6B1424), layer: 3, rings: 1);
    } else if (yell) {
      oval(0, my + .1, .17, .14, _inkC, layer: 2);
      oval(0, my + .1, .135, .105, const Color(0xFF6B1424), layer: 3, rings: 1);
      oval(0, my + .15, .09, .05, const Color(0xFFFF7A93), layer: 4, rings: 1);
    } else if (c.kind == 'frog' || c.id == 'kral' || win) {
      final low = [for (var i = 0; i <= 8; i++) (.3 - i * .075, my - .02 + .34 * (i / 8) * (1 - i / 8) * 2)];
      patch(low, const Color(0xFF6B1424), layer: 2, rings: 2);
      oval(0, my + .1, .1, .05, const Color(0xFFFF7A93), layer: 3, rings: 1);
      line([...low, low.first], .035, ink);
    } else {
      line([for (var i = 0; i <= 10; i++) (-.15 + i * .03, my + .065 * sin((i % 5 == 0 && i > 0 ? 0 : i % 5) / 5 * pi).abs())], .04, ink);
    }
    if (c.kind == 'cat' && !night) {
      for (final k in [-1.0, 1.0]) {
        for (final y in [-.04, .06]) {
          final a = skin(k * .66, my + y, .02).$1;
          tube([a, add3(a, add3(mul3(side, k * .5), mul3(up, -y * 1.6)))], [.018, .01], _cloth, (_, _) => Color.lerp(body, _inkC, .6)!, u: 4, steps: 1, bias: .2);
        }
      }
    }
  }

  /// Önde duran kendi eşyası: yaprak, çiçek, taç, kask, hilal, panel.
  void _front() {
    final hat = b.outfit?[OutfitSlot.hat] != null;
    if (hat && const {'vak', 'vrak', 'kral', 'roket'}.contains(c.id)) return;
    switch (c.id) {
      case 'vak':
        atube([(.3, -.9, .05), (.5, -1.2, .05), (.62, -1.5, .05)], [.04, .19, .02], _slick, const Color(0xFF4CC26A), flat: .3, bias: .1);
      case 'vrak':
        for (var i = 0; i < 6; i++) {
          final a = i * pi / 3;
          aball(cos(a) * .2, -1.06, sin(a) * .2, (.14, .14, .07), _cloth, const Color(0xFFFF9EC4), u: 8, v: 5, bias: .05);
        }
        aball(0, -1.1, 0, (.11, .11, .09), _cloth, const Color(0xFFFFE066), bias: .1);
      case 'roket':
        aball(0, -.05, 0, (1.2, 1.16, 1.2), const Mat(alpha: .06, edge: .7, gloss: 1, shine: 50, rim: .9), const Color(0xFFBFE4FF), u: 22, v: 14, bias: 1.2);
      case 'kral':
        _crown(.44, const Color(0xFFFFC93A), const Color(0xFFE5484D));
      case 'gece':
        patch([
          for (var i = 0; i <= 8; i++) (cos(.6 + i * (2 * pi - 1.9) / 8) * .16, -.6 + sin(.6 + i * (2 * pi - 1.9) / 8) * .16),
          for (var i = 8; i >= 0; i--) (.06 + cos(.9 + i * (2 * pi - 2.6) / 8) * .11, -.63 + sin(.9 + i * (2 * pi - 2.6) / 8) * .11),
        ], const Color(0xFFFFE27A), layer: 3, m: const Mat(glow: .6));
      case 'zibo':
        for (final (x, y) in const [(-.55, .45), (.6, .35), (.15, .75)]) {
          oval(x, y, .08, .08, Color.lerp(body, const Color(0xFF39A89A), .5)!, u: 10, rings: 1);
        }
      case 'bip':
        patch(const [(-.3, .5), (-.1, .47), (.1, .47), (.3, .5), (.31, .62), (.3, .75), (.1, .77), (-.1, .77), (-.3, .75), (-.31, .62)], const Color(0xFF55607A), layer: 3, m: _steel, rings: 2);
        for (var i = 0; i < 3; i++) {
          oval(-.15 + i * .15, .62, .05, .05, (time * 2).floor() % 3 == i ? const Color(0xFF6CF0FF) : const Color(0xFF2A3346), layer: 5, m: const Mat(glow: .8), u: 8, rings: 1);
        }
    }
  }

  /// Arkadakiler: tilki kuyruğu, pelerin, minik kanat, jet alevi.
  void _behind() {
    final w = sin(time * 4 + b.side) * .12;
    switch (c.id) {
      case 'kizil':
        atube([(0, 1.05, -.6), (.5 + w, .95, -1.15), (.95 + w * 2, .3, -1.35), (1.05 + w * 3, -.45, -1.25)], [.15, .33, .4, .06], mat, body, u: 11);
        atube([(1.0 + w * 2.4, -.02, -1.32), (1.05 + w * 3, -.5, -1.25)], [.3, .05], mat, belly, u: 11, bias: .12);
      case 'kral':
        final ink = g.ink;
        g.ink = 0;
        V3 cape(double s, double t) {
          final x = (s * 2 - 1) * (.75 + .5 * t), y = -.3 + 1.6 * t, d = -sqrt(max(0, 1.25 - x * x * .55)) * flat - .1 - .3 * t - sin(time * 5 + t * 3 + s * 6) * .06 * t;
          return at(ap(x, y, d));
        }
        g.surface(10, 7, cape, (s, t, _) => s < .06 || s > .94 || t > .92 ? const Color(0xFFFFD447) : const Color(0xFFC0283D), _cloth);
        g.ink = ink;
      case 'vak':
        for (final k in [-1.0, 1.0]) {
          atube([(k * .8, .1, -.45), (k * 1.25, .1 - w, -.6), (k * 1.4, .4, -.65)], [.1, .22, .04], mat, Color.lerp(body, Colors.orange, .25)!, flat: .5);
        }
      case 'roket':
        final ink = g.ink;
        g.ink = 0;
        atube([(0, 1.0, -.55), (0, 1.3, -.7), (0, 1.75 + .12 * sin(time * 30), -.8)], [.26, .2, .02], const Mat(glow: 1), const Color(0xFFFF9A3C));
        g.ink = ink;
    }
  }

  void _crown(double z, Color gold, Color gem) {
    for (var i = 0; i < 10; i++) {
      final a = i * pi / 5, e = (i + 1) * pi / 5, m = (a + e) / 2;
      V3 q(double an, double r, double h) => at(hp(cos(an) * r, sin(an) * r * .95 - .02, z + h));
      final inside = at(hp(0, 0, z));
      g.facet([q(a, .34, -.02), q(e, .34, -.02), q(e, .36, .14), q(m, .39, .34), q(a, .36, .14)], gold, const Mat(gloss: .9, shine: 30, metal: .35, glow: .3), inside: inside, two: true, bias: .05);
      if (i.isEven) hball((cos(m) * .36, sin(m) * .34, z + .1), (.045, .045, .05), _glass, (_) => gem, u: 6, v: 5, bias: .1);
    }
  }

  void _wear() {
    if (b.outfit?[OutfitSlot.neck] case final o?) {
      final wide = const {'scarf', 'bandana', 'lei'}.contains(o.style), w = _w(.42) + .02;
      final p = [for (var i = 0; i <= 18; i++) ap(cos(i * pi / 9) * w, .42 + .12 * max(0, sin(i * pi / 9)), sin(i * pi / 9) * w * flat)];
      tube(p, List.filled(19, wide ? .15 : .06), wide ? _cloth : _steel, (t, _) => o.style == 'scarf' && (t * 18).floor().isEven ? Color(o.accent) : Color(o.color), u: 7, steps: 1, bias: .12);
      if (!wide && o.style != 'chain' && o.style != 'pearl') orb(skin(0, .68, .08).$1, .14, _steel, Color(o.color), bias: .25);
    }
    final o = b.outfit?[OutfitSlot.hat], e = b.outfit?[OutfitSlot.glasses];
    if (e != null) {
      final col = Color(e.color);
      for (final s in [-1.0, 1.0]) {
        oval(s * .42, -.13, .3, .26, col, layer: 8, m: _steel, u: 16);
        oval(s * .42, -.13, .24, .2, dark(col, .55), layer: 9, m: _glass, u: 16);
        line([(s * .7, -.15), (s * .85, -.16), (s * 1.0, -.17)], .035, col, layer: 8);
      }
      line(const [(-.14, -.15), (0, -.17), (.14, -.15)], .035, col, layer: 9);
    }
    if (o == null) return;
    final col = Color(o.color), ac = Color(o.accent);
    switch (o.style) {
      case 'crown':
        _crown(.44, col, ac);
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
}
