part of 'combat_match.dart';

/// Ter damlası: darbede kafadan saçılır (yalnız görüntü).
class _Drop {
  _Drop(this.p, this.v);
  V3 p, v;
  double age = 0;
}

/// Kameranın ve gövdelerin kareler arası hafızası.
class _View {
  double? _yaw, _px, _pitch;
  Offset? _focus;
  Cam3D? cam;
  final bodies = [_Body(), _Body()];
  final drops = <_Drop>[];
  final _seen = [0, 0];
  final _rnd = Random(9);
  Offset? refPos;

  /// Maç sonu töreni: hakem ortada, kazananın kolunu kaldırır (yalnız görüntü).
  double cer = 0;
  double? _cerYaw;
  double _cerMe = -1; // benim dövüşçüm ekranın hangi yanında
  static const cerWalk = 1.2, cerRaise = 2.1, cerCard = 4.8;
  bool get ceremony => cer > 0;
  double get raised => ease01((cer - cerRaise) / 0.4);

  /// Kameranın yatay bakışı (2 boyutta sahanın yukarısı).
  Offset get camF => view3dOn ? Offset(cos(_cerYaw ?? pi), sin(_cerYaw ?? pi)) : (sportLand ? const Offset(-1, 0) : const Offset(0, -1));
  Offset get camR => Offset(-camF.dy, camF.dx);

  double _cerSide(_F x) => x.side == 0 ? _cerMe : -_cerMe;

  /// Törende dövüşçünün yeri, bakışı ve yürüyüş hızı 0..1.
  (Offset, Offset, double) cerSpot(_F x) {
    final q = ease01(cer / cerWalk), at = const Offset(_ring / 2, _ring / 2) + camR * (0.64 * _cerSide(x));
    final to = at - x.pos;
    final want = (-camF).direction, walk = to.distance > 0.3 ? to.direction : want;
    // Önce yürüdüğü yöne, varınca kameraya döner
    final turn = ease01((cer - cerWalk * 0.6) / 0.6);
    final a = walk + _arc(want - walk) * turn;
    return (Offset.lerp(x.pos, at, q)!, Offset(cos(a), sin(a)), cer < cerWalk && to.distance > 0.3 ? sin(pi * cer / cerWalk) : 0);
  }

  static double _arc(double a) => atan2(sin(a), cos(a));

  void tick(_CSim sim, double dt) {
    if (sim.over) {
      if (cer == 0) {
        _cerYaw = _yaw;
        final s = sim.me.pos - sim.foe.pos;
        _cerMe = s.dx * camR.dx + s.dy * camR.dy > 0 ? 1 : -1;
      }
      cer += dt;
    }
    for (final d in drops) {
      d.age += dt;
      d.p = vAdd(d.p, vMul(d.v, dt));
      d.v = (d.v.$1, d.v.$2, d.v.$3 - 9.8 * dt);
    }
    drops.removeWhere((d) => d.age > 0.9 || d.p.$3 < 0);
    for (final x in sim.f) {
      final o = sim.f[1 - x.side];
      if (o.landed == _seen[o.side]) continue;
      _seen[o.side] = o.landed;
      if (!JoySettings.effects || x.hurtZone == _Zone.leg || sim.disc.sword) continue;
      final u = -x.fwd, z = x.lying ? 0.4 : (x.hurtZone == _Zone.head ? 1.62 : 1.2);
      final n = (x.hurtHard ? 12 : 4) + (sim.round * 2);
      for (var i = 0; i < n && drops.length < 70; i++) {
        final a = _rnd.nextDouble() * 2 * pi, k = x.hurtHard ? 2.2 : 1.2;
        drops.add(_Drop((x.pos.dx, x.pos.dy, z), (u.dx * k + cos(a) * k * 0.7, u.dy * k + sin(a) * k * 0.7, 0.6 + _rnd.nextDouble() * 2.2)));
      }
    }
  }

  /// Yayın kamerası: dövüşü hep yandan görür, dövüşçüler döndükçe ringin
  /// etrafında ağır ağır dolaşır. Arada köşeye, sonda kazanana yaklaşır.
  Cam3D shot(Size size, _CSim sim, double floor, {bool close = false}) {
    const k = _RingPainter._k;
    final land = size.width > size.height;
    final me = sim.me, foe = sim.foe;
    // Yerde boğuşurken yatan gövdeye yandan bakılır
    final laid = sim.f.where((x) => x.ground > 0 && x.fly <= 0).firstOrNull;
    final axis = laid == null ? foe.pos - me.pos : laid.fwd;
    final gap = min(5.0, axis.distance);
    var target = Offset.lerp(me.pos, foe.pos, 0.5)!;
    var yaw = _yaw ?? pi;
    var wide = gap + (land ? 3.4 : 1.95), rate = 0.045, pitch = 0.23;
    final won = sim.koWinner ?? (sim.over ? (sim.result().$1 > sim.result().$2 ? 0 : 1) : -1);
    if (ceremony) {
      target = const Offset(_ring / 2, _ring / 2);
      yaw = _cerYaw ?? yaw;
      wide = land ? 4.4 : 3.3;
      pitch = 0.18;
    } else if (sim.resting && !sim.disc.sword) {
      target = Offset.lerp(me.pos, const Offset(_ring / 2, _ring / 2), 0.12)!;
      final d = me.pos - const Offset(_ring / 2, _ring / 2);
      yaw = (d.distance > 1 ? d.direction : const Offset(-1, 1).direction) - 0.35;
      wide = land ? 5 : 3.1;
      rate = 0.06;
    } else if (close && sim.f.any((x) => x.down) && gap > 1.6) {
      target = Offset.lerp(sim.f.firstWhere((x) => x.down).pos, target, 0.45)!;
      wide = gap + 2.2;
      yaw += 0.004;
    } else if (won >= 0 && !close && (sim.over || sim.pause < _koSec - 1.3)) {
      final w = sim.f[won];
      target = w.pos;
      yaw = w.face + pi - 0.5;
      wide = land ? 5.4 : 3.2;
      rate = 0.03;
    } else if (gap > 0.2) {
      // İki dövüşçü ekranda yan yana: en yakın yandan bak (kamera ters dönmez)
      final a = Offset(axis.dy, -axis.dx).direction, b = a + pi;
      yaw = _arc(a - yaw).abs() <= _arc(b - yaw).abs() + 0.05 ? a : b;
      if (_yaw == null) yaw = a;
      if (laid != null && sim.disc.grapple) {
        // Üstteki güreşçi yüzünü göstersin, yatan önde kalsın
        final top = laid.face + pi / 2 + pi, now = _yaw ?? top;
        yaw = _arc(top + 0.8 - now).abs() < _arc(top - 0.8 - now).abs() ? top + 0.8 : top - 0.8;
      }
      yaw += close ? 0.42 : 0.1;
      if (sim.f.any((x) => x.ground > 0 || x.down)) {
        pitch = 0.36;
        wide = max(wide, land ? 4.6 : 3.3);
      }
      if (sim.intro > 0 && !close) yaw += sim.intro * 0.16;
    }
    if (close) {
      wide *= 0.86;
      pitch = 0.17;
    }
    final want = land ? min(size.height * 0.47 / (1.8 * k), size.width * 0.66 / (wide * k)) : size.width / (max(2.95, min(6.2, wide)) * k);
    final e = CamRig.ease(rate), e2 = CamRig.ease(0.07);
    _yaw = _yaw == null ? yaw : _yaw! + _arc(yaw - _yaw!) * e;
    _focus = _focus == null ? target : Offset.lerp(_focus!, target, e2 * 1.4);
    _px = _px == null ? want : _px! + (want - _px!) * e2;
    _pitch = _pitch == null ? pitch : _pitch! + (pitch - _pitch!) * e2;
    final cy = size.height * (land ? 0.84 : 0.635);
    const dist = 46.0;
    return cam = Cam3D(
      focus: _RingPainter._f(_focus!),
      forward: Offset(cos(_yaw!), sin(_yaw!)),
      pitch: _pitch!,
      dist: dist,
      focal: _px! * dist,
      center: Offset(size.width / 2, cy + floor * cos(_pitch!) * _px!),
    );
  }
}

/// Nakavtın ağır çekim tekrarı: son anlar kaydedilir, başka açıdan oynar.
class _FightReplay {
  static const _keep = 1.5, _tail = 0.7;
  final _ring = <(Map<String, dynamic>, double)>[];
  double vLen = 0, _since = -1, _pos = 0;
  int _at = 0;
  bool _played = false;
  _CSim? ghost;

  void stop() {
    ghost = null;
    _played = true;
  }

  /// Dokununca geçer; ilk anda sayılmaz: nakavt anında hâlâ tuşlara basan
  /// oyuncu tekrarı istemeden kaçırmasın.
  void skip() {
    if (_since > 2.3) stop();
  }

  void tick(_CSim s, double dt) {
    if (s.koWinner == null) {
      if (s.pause <= 0 && s.intro <= 0) _record(s, dt);
      return;
    }
    if (_played || s.disc.sword) return;
    if (_since < 0) _since = 0;
    _since += dt;
    if (_since < _tail) {
      _record(s, dt, tail: true);
      return;
    }
    if (s.over || (ghost == null && s.pause < 1.2)) return stop();
    if (_since < 1.5 || _ring.length < 8) return;
    if (ghost == null) {
      ghost = _CSim(s.teamA, s.teamB, discipline: s.disc);
      _at = 0;
      _pos = 0;
      _show(0);
      return;
    }
    // Darbeye yaklaştıkça yavaşlar
    final slow = dt * (_at < _ring.length * 0.4 ? 0.75 : 0.45);
    _pos += slow;
    ghost!.glide(slow);
    ghost!.view.tick(ghost!, slow);
    var moved = false;
    while (_at < _ring.length - 1 && _pos >= _ring[_at + 1].$2) {
      _pos -= _ring[++_at].$2;
      moved = true;
    }
    if (moved) _show(_at);
    if (_at >= _ring.length - 1) stop();
  }

  void _show(int i) {
    final g = ghost!..apply(_ring[i].$1, flip: false);
    g
      ..pause = 0
      ..intro = 0
      ..ko = false
      ..koWinner = null
      ..clock = max(1, g.clock);
  }

  void _record(_CSim s, double dt, {bool tail = false}) {
    _ring.add((s.snapshot(), dt));
    if (tail) return;
    vLen += dt;
    while (vLen > _keep && _ring.length > 1) {
      vLen -= _ring.removeAt(0).$2;
    }
  }
}

extension _FightScene on _RingPainter {
  static const _k = _RingPainter._k;
  static Offset _f(Offset p) => _RingPainter._f(p);

  void paint3d(Canvas canvas, Size size) {
    final z = _floor;
    final cam = sim.view.shot(size, sim, z, close: ghost);
    final gap = (sim.me.pos - sim.foe.pos).distance;
    final hot = sim.f.any((x) => x.lock > 0 || x.down || x.rocked);
    paintStadium3d(
      canvas,
      size,
      cam,
      c0: c0,
      c1: c1,
      time: sim.time,
      surface: const Color(0xFF1C1C24),
      excite: sim.banner > 0 || sim.shake > 0 || hot ? 0.8 : (gap < 1.5 ? 0.25 : 0.0),
      crowd: CrowdStyle.fight,
      stand: const Color(0xFF24242E),
      indoor: true,
    );
    final mid3 = cam.depth(const Offset(20, 30));
    cam.onGround(canvas, () {
      const c = Offset(20 * groundRes, 30 * groundRes), r = 24 * groundRes;
      canvas.drawCircle(c, r, Paint()..shader = const RadialGradient(colors: [Color(0x55FFF4D0), Color(0x00FFF4D0)]).createShader(Rect.fromCircle(center: c, radius: r)));
    });
    _seats(canvas, cam, mid3);
    final edge = DepthList(cam);
    Sideline3d(canvas, cam, edge, time: sim.time, c0: c0, c1: c1, excite: sim.banner > 0 || sim.shake > 0).ringside(mid3);
    edge.paint();

    // Platform ve minder
    final half = switch (sim.disc) {
      Discipline.boxing => _ring / 2 + 0.55,
      Discipline.mma => _ring / 2 + 0.75,
      _ => _ring / 2 + 0.6,
    } * _k;
    final skirt = switch (sim.disc) {
      Discipline.boxing => const Color(0xFF1B2A6B),
      Discipline.mma => const Color(0xFF1A1A20),
      Discipline.wrestling => const Color(0xFF1F4FD1),
      Discipline.judo => const Color(0xFFE8C21C),
      Discipline.taekwondo => const Color(0xFFD7262E),
      Discipline.fencing => const Color(0xFF23232B),
    };
    final m = Mesh3D(cam);
    if (sim.disc == Discipline.mma) {
      final o = _RingPainter._oct(half);
      for (var i = 0; i < 8; i++) {
        final a = o[i], b = o[(i + 1) % 8];
        m.poly([(b.dx, b.dy, 0), (a.dx, a.dy, 0), (a.dx, a.dy, z), (b.dx, b.dy, z)], Mesh3D.shade(skirt, i.isEven ? 1.1 : 1.2), cull: true);
      }
    } else {
      m.box(Rect.fromCenter(center: const Offset(20, 30), width: half * 2, height: half * 2), 0, z, skirt);
    }
    m.flush(canvas);
    final ring = Rect.fromCenter(center: const Offset(20, 30) * groundRes, width: _ring * _k * groundRes, height: _ring * _k * groundRes);
    const s0 = _k * groundRes;
    cam.onGround(canvas, () {
      switch (sim.disc) {
        case Discipline.boxing:
          canvas.drawRect(ring, Paint()..color = const Color(0xFFD9DEE6));
          _logo(canvas, ring.center, s0 * 1.3, const Color(0x441B2A6B));
        case Discipline.mma:
          _cage(canvas, ring, s0, under: true);
        case Discipline.wrestling:
          _wrestlingMat(canvas, ring, s0);
        case Discipline.judo || Discipline.taekwondo:
          _tatami(canvas, ring, s0);
        case Discipline.fencing:
          _piste(canvas, ring, s0);
      }
      // Spot ışığı: ortası parlak, kenarı loş
      final r = _ring * 0.75 * s0;
      canvas.drawRect(ring, Paint()..shader = const RadialGradient(colors: [Color(0x22FFFFFF), Color(0x00000000), Color(0x55000010)], stops: [0, 0.5, 1]).createShader(Rect.fromCircle(center: ring.center, radius: r)));
    }, z: z);

    // Hakem hep arka tarafta, dövüşçülerin önünü kapatmaz
    final mid = Offset.lerp(sim.me.pos, sim.foe.pos, 0.5)!;
    final back = Offset(cam.fx, cam.fy), side = Offset(-cam.fy, cam.fx);
    final v = sim.view;
    final finished = sim.koWinner != null || sim.over;
    var ref = mid + back * (finished ? 1.0 : 2.0) + side * (gap * 0.5 + 0.7);
    if (sim.f.any((x) => x.down)) ref = sim.f.firstWhere((x) => x.down).pos + back * 0.9 + side * 0.5;
    ref = Offset(ref.dx.clamp(0.5, _ring - 0.5), ref.dy.clamp(0.5, _ring - 0.5));
    if (v.ceremony) ref = const Offset(_ring / 2, _ring / 2) + v.camF * 0.06;
    ref = sim.refPos = v.refPos = Offset.lerp(v.refPos ?? ref, ref, CamRig.ease(v.ceremony ? 0.1 : 0.05))!;

    final fence = sim.disc == Discipline.boxing || sim.disc == Discipline.mma;
    if (fence) _fence3d(canvas, cam, z, near: false);
    final list = DepthList(cam);
    final rest = sim.resting && !sim.disc.sword;
    if (rest) _corner(canvas, cam, list, sim.me, z);
    if (!sim.resting) list.add(_f(ref), () => referee(canvas, cam, ref, z));
    for (final x in rest ? [sim.me] : sim.f) {
      // Molada kamera bizim köşede: rakip kadraja girmez.
      // Yerde: üstteki, alttakinden sonra çizilir
      final o = sim.f[1 - x.side];
      list.add(_f(v.ceremony ? v.cerSpot(x).$1 : x.pos), () => fighter(canvas, cam, x, z), bias: v.ceremony ? 0 : o.ground > 0 && o.fly <= 0 ? -3.2 : (x.lying && x.fly <= 0 ? 1.5 : 0));
    }
    list.paint();
    final wet = Paint()..color = const Color(0xCCE8F4FF);
    for (final d in v.drops) {
      final p = _f(Offset(d.p.$1, d.p.$2)), zz = z + d.p.$3 * _k;
      if (!cam.inFront(p, zz)) continue;
      final r = cam.scaleAt(p, zz) * 0.055;
      final a = cam.at(p, zz), b = cam.at(_f(Offset(d.p.$1 - d.v.$1 * 0.02, d.p.$2 - d.v.$2 * 0.02)), zz - d.v.$3 * 0.02 * _k);
      canvas.drawLine(a, b, wet..strokeWidth = max(1, r)..strokeCap = StrokeCap.round);
    }
    for (final (p, t, heavy) in sim.sparks) {
      final x = (sim.me.pos - p).distance < (sim.foe.pos - p).distance ? sim.me : sim.foe;
      final h = x.lying ? 0.2 : switch (x.hurtZone) { _Zone.head => 1.58, _Zone.body => 1.12, _Zone.leg => 0.5 };
      burst(canvas, cam.at(_f(p), z + h * _k), t, heavy, cam.scaleAt(_f(p), z) * _k);
    }
    if (fence) _fence3d(canvas, cam, z, near: true);
    _marker(canvas, cam, z);
    _beams(canvas, size, cam, z);
    paintVignette3d(canvas, size);
  }

  /// Tavandan inen spot huzmeleri.
  void _beams(Canvas canvas, Size size, Cam3D cam, double z) {
    final top = cam.at(const Offset(20, 30), z);
    for (final dx in [-0.32, 0.32]) {
      final from = Offset(size.width * (0.5 + dx), 0);
      final w = min(size.width * 0.5, cam.scaleAt(const Offset(20, 30)) * 9);
      canvas.drawPath(
        Path()
          ..moveTo(from.dx - 6, 0)
          ..lineTo(from.dx + 6, 0)
          ..lineTo(top.dx + w, top.dy)
          ..lineTo(top.dx - w, top.dy)
          ..close(),
        Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x22FFF4D0), Color(0x00FFF4D0)]).createShader(Rect.fromLTRB(0, 0, size.width, max(1, top.dy))),
      );
    }
  }

  /// Raunt başında kendi dövüşçünü gösteren küçük ok; sonra kaybolur.
  void _marker(Canvas canvas, Cam3D cam, double z) {
    if (ghost || sim.pause > 0 || sim.over || sim.clock < _roundSec - 3) return;
    final p = _f(sim.me.pos), bob = sin(sim.time * 6) * 2, a = cam.at(p, z + 2.05 * _k * sim.me.bodyScale) - Offset(0, bob);
    canvas.drawPath(Path()..addPolygon([a, a + const Offset(-7, -10), a + const Offset(7, -10)], true), Paint()..color = const Color(0xFFFFE15A));
  }

  /// Darbe: beyaz parlama, dışa açılan ince çizgiler.
  void burst(Canvas canvas, Offset at, double t, bool heavy, double s) {
    final full = heavy ? 0.35 : 0.22, k = (1 - t / full).clamp(0.0, 1.0);
    if (k > 0.75) return;
    final fade = 1 - k / 0.75, r = s * (heavy ? 0.24 : 0.14);
    canvas.drawCircle(at, r * (0.5 + k), Paint()..color = Color.fromRGBO(255, 250, 230, 0.55 * fade * fade));
    final p = Paint()
      ..color = Color.fromRGBO(255, 246, 214, 0.9 * fade)
      ..strokeWidth = max(1.2, s * 0.014)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < (heavy ? 9 : 6); i++) {
      final d = Offset(cos(i * 2.4 + 0.4), sin(i * 2.4 + 0.4));
      canvas.drawLine(at + d * r * (0.7 + k * 1.4), at + d * r * (1.0 + k * (i.isEven ? 2.4 : 1.8)), p);
    }
  }

  // ------------------------------------------------------------ insanlar

  _Look _lookOf(_F x) {
    final d = sim.disc, kit = x.side == 0 ? c0 : c1;
    final pale = kit.computeLuminance() > 0.6;
    return _Look(
      name: x.item?.name ?? 'dovus${x.side}',
      skin: faceFor(x.item?.name ?? 'dovus${x.side}').look.skinColor,
      kit: kit,
      trim: pale ? const Color(0xFF16161B) : Colors.white,
      disc: d,
      gi: d == Discipline.judo && x.side == 1 ? const Color(0xFF2F62C8) : const Color(0xFFF5F6F8), // judoda biri beyaz, biri mavi
      glove: d == Discipline.boxing ? (x.side == 0 ? const Color(0xFFD7262E) : const Color(0xFF1F4FD1)) : const Color(0xFF1A1A20),
      bulk: (0.8 + (x.kilo - 50) * 0.0052).clamp(0.8, 1.22),
    );
  }

  /// [z] zeminin yüksekliği. Eklemler kareler arasında yumuşar.
  void fighter(Canvas canvas, Cam3D cam, _F x, double z) {
    final o = sim.f[1 - x.side], body = sim.view.bodies[x.side];
    final v = sim.view;
    final (at, fwd, walk) = v.ceremony ? v.cerSpot(x) : (x.pos, x.fwd, 0.0);
    final want = v.ceremony ? _ceremonyPose(x, walk) : _Body.build(x, o, sim);
    final last = body.last;
    final fast = x.atk > 0 || x.fly > 0;
    final e = CamRig.ease(v.ceremony ? 0.14 : fast ? 0.62 : (x.down || x.hurt > 0 ? 0.4 : 0.24));
    final j = body.last = last == null ? want : [for (var i = 0; i < want.length; i++) vMix(last[i], want[i], e)];
    final k = _k * x.bodyScale;
    final b = _BodyPainter(canvas, cam, j, _lookOf(x), _f(at), fwd, z, k)
      ..flash = (x.flash / 0.12).clamp(0.0, 1.0)
      ..swell = x.headDmg
      ..sweat = sim.intro > 0 ? 0 : ((sim.round - 1) * 0.4 + (1 - x.stamina) * 0.7).clamp(0.0, 1.0);
    b.shadow(z);
    if (sim.disc.sword) {
      final t = _f(o.pos);
      final party = sim.over || sim.koWinner != null;
      final h = b.w[Joint.ha + (x.lead < 0 ? 0 : 1)];
      b.paintArmed(x.lead < 0 ? 0 : 1, party ? (h.$1, h.$2, h.$3 + 5) : (x.block ? (t.dx, t.dy, z + 2.4 * _k) : (t.dx, t.dy, z + (x.atk > 0 ? 1.2 : 1.35) * _k)));
    } else {
      b.paint();
    }
    // Sayımda ve ağır sersemlikte başının üstünde dönen yıldızlar
    if (!v.ceremony && ((x.down && !sim.ko) || x.rocked)) {
      final hd = b.s[Joint.head];
      for (var i = 0; i < 3; i++) {
        final a = sim.time * 5 + i * 2.1;
        canvas.drawCircle(hd + Offset(cos(a) * b.u * 0.26, -b.u * 0.2 + sin(a) * b.u * 0.07), max(1.6, b.u * 0.022), Paint()..color = const Color(0xFFFFE15A));
      }
    }
  }

  static List<V3> _stand({required V3 left, required V3 right, double lean = 0.04, double pz = 0.93, double sway = 0, double step = 0}) => standPose(
    0, 0, pz, lean, sway, 0, 0, 0.04, 0, 0.19, 0, //
    [(-0.13, 0.02 + step * 0.24, 0.07 + max(0, step) * 0.08), (0.13, 0.02 - step * 0.24, 0.07 + max(0, -step) * 0.08)], [left, right], (0, 0, 0), (0, 0, 0), const [(-0.2, 1, 0), (0.2, 1, 0)], const [(-0.7, -0.6, -0.6), (0.7, -0.6, -0.6)], 0,
  );

  /// Törendeki duruş: ortadaki eli hakemde. Kazananınki havaya kalkar,
  /// kaybeden başı önde bekler.
  List<V3> _ceremonyPose(_F x, double walk) {
    final v = sim.view, t = sim.over ? v.cer : 0.0, s = v._cerSide(x);
    final won = (sim.koWinner ?? (sim.result().$1 > sim.result().$2 ? 0 : 1)) == x.side;
    final up = won ? v.raised : 0.0, sad = won ? 0.0 : v.raised;
    final hold = ease01((v.cer - _View.cerWalk) / 0.4);
    final sway = sin(t * 2.2 + x.side) * 0.02;
    // Kameraya bakan gövdenin sağı ekranın soludur: içteki el [s] yanında
    final low = vMix((s * 0.26, 0.1, 0.92), (s * 0.33, 0.05, 0.95), hold);
    final inner = vMix(low, (s * 0.33, 0.04, 1.96), up);
    final outer = vMix((-s * 0.26, 0.08, 0.92), (-s * 0.4, 0.16, 1.72 + sin(t * 9) * 0.08), up);
    final j = up * max(0.0, sin(t * 6)) * 0.03;
    final pose = _stand(left: s < 0 ? inner : outer, right: s < 0 ? outer : inner, lean: 0.04 - 0.08 * up + 0.16 * sad, pz: 0.93 + j - 0.03 * sad, sway: sway, step: walk * sin(t * 11));
    if (sad > 0) pose[Joint.head] = vAdd(pose[Joint.head], (0, 0.06 * sad, -0.05 * sad));
    return pose;
  }

  void referee(Canvas canvas, Cam3D cam, Offset at, double z) {
    final downed = sim.f.where((x) => x.down).firstOrNull;
    final t = sim.time;
    final won = sim.koWinner ?? (sim.over ? (sim.result().$1 > sim.result().$2 ? 0 : 1) : -1);
    var look = Offset.lerp(sim.me.pos, sim.foe.pos, 0.5)! - at;
    var pose = _stand(left: (-0.24, 0.12, 0.98 + sin(t * 2) * 0.02), right: (0.24, 0.12, 0.98), sway: sin(t * 1.7) * 0.03);
    if (sim.view.ceremony && won >= 0) {
      // İki dövüşçünün bileğinden tutar; karar okununca kazananınkini kaldırır
      final v = sim.view, hold = ease01((v.cer - _View.cerWalk) / 0.4);
      look = -v.camF;
      V3 hand(double local) {
        final winner = v._cerSide(sim.f[won]) == -local; // ekranın sağı gövdenin solu
        return vMix(vMix((local * 0.24, 0.1, 0.95), (local * 0.33, 0.06, 0.98), hold), (local * 0.33, 0.05, 1.86), winner ? v.raised : 0);
      }

      pose = _stand(left: hand(-1), right: hand(1), pz: 0.95);
    } else if (downed != null && !sim.ko) {
      look = downed.pos - at;
      // Sayarken kol iner kalkar
      final c = sin(t * 14) > 0;
      pose = _stand(left: (-0.24, 0.1, 0.95), right: (0.34, 0.3, c ? 1.95 : 1.3), lean: 0.4, pz: 0.86);
    } else if (sim.ko && sim.pause > _koSec - 1.6) {
      // Maçı durdurur: iki kolunu sallar
      final w = sin(t * 12) * 0.3;
      pose = _stand(left: (-0.3 + w, 0.25, 1.85), right: (0.3 - w, 0.25, 1.85));
    } else if (won >= 0) {
      look = -Offset(cam.fx, cam.fy);
      final s = (_f(sim.f[won].pos) - _f(at)), r = s.dx * -(-Offset(cam.fx, cam.fy)).dy + s.dy * (-Offset(cam.fx, cam.fy)).dx;
      pose = _stand(left: r < 0 ? (-0.4, 0.1, 1.95) : (-0.24, 0.08, 0.95), right: r >= 0 ? (0.4, 0.1, 1.95) : (0.24, 0.08, 0.95));
    } else if (sim.f.any((x) => x.lock > 0)) {
      pose = _stand(left: (-0.2, 0.36, 0.8), right: (0.2, 0.36, 0.8), lean: 0.6, pz: 0.78);
    }
    final dir = look.distance > 0.01 ? look / look.distance : const Offset(0, 1);
    final b = _BodyPainter(canvas, cam, pose, _Look(name: 'Selim', skin: faceFor('Selim').look.skinColor, kit: const Color(0xFFF4F5F7), disc: sim.disc, role: 1, bulk: 0.95), _f(at), dir, z, _k * 0.97);
    b.shadow(z);
    b.paint();
  }

  /// Raunt arası köşe: tabure, antrenör, su ve havlu.
  void _corner(Canvas canvas, Cam3D cam, DepthList list, _F x, double z) {
    final at = _CSim.cornerOf(x.side), c = _f(at);
    final kit = x.side == 0 ? c0 : c1;
    if ((x.pos - at).distance > 1.6) return;
    list.add(c, () {
      final m = Mesh3D(cam);
      m.box(Rect.fromCenter(center: c, width: 1.3, height: 1.3), z + 1.35, z + 1.6, const Color(0xFFB03038));
      for (final (dx, dy) in [(-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)]) {
        m.box(Rect.fromCenter(center: c + Offset(dx, dy), width: 0.14, height: 0.14), z, z + 1.35, const Color(0xFF3A3D46));
      }
      m.flush(canvas);
    }, bias: 1);
    final inn = const Offset(_ring / 2, _ring / 2) - at, u = inn / inn.distance, n = Offset(-u.dy, u.dx);
    final p = at + u * 0.55 + n * 0.75, face = at + u * 0.1 - p;
    list.add(_f(p), () {
      final t = sim.time, wave = sin(t * 6) * 0.08;
      final pose = _stand(left: (-0.14, 0.5, 1.15 + wave), right: (0.18, 0.55, 1.22 - wave), lean: 0.3, pz: 0.86);
      final b = _BodyPainter(canvas, cam, pose, _Look(name: x.side == 0 ? 'Kemal' : 'Kenan', skin: faceFor(x.side == 0 ? 'Kemal' : 'Kenan').look.skinColor, kit: kit, disc: sim.disc, role: 2), _f(p), face / face.distance, z, _k * 0.97);
      b.shadow(z);
      b.paint();
      // Elinde su şişesi
      final h = b.s[Joint.ha + 1];
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: h - Offset(0, b.u * 0.07), width: b.u * 0.07, height: b.u * 0.19), Radius.circular(b.u * 0.02)), Paint()..color = const Color(0xFFBFE4F7));
    });
  }

  /// Ring kenarı seyircisi: dört yanda; kameranın önünü kapatanlar çizilmez.
  void _seats(Canvas canvas, Cam3D cam, double mid) {
    final m = Mesh3D(cam, doku: Salon.instance.seyirci);
    final r = Random(5);
    const skins = [0xFFE8C39E, 0xFFC68E5E, 0xFF8D5A3B];
    const suits = [0xFF2A2C38, 0xFF5A1E24, 0xFF23406B, 0xFF6B6F7A, 0xFFE8E2D6];
    final seats = [
      for (final p in _seatSpots) (p, r.nextDouble() < 0.12, r.nextInt(3), r.nextInt(5)),
    ]..removeWhere((e) => cam.depth(e.$1) < mid + 4);
    seats.sort((a, b) => cam.depth(b.$1).compareTo(cam.depth(a.$1)));
    for (final (p, empty, sk, su) in seats) {
      final u = cam.scaleAt(p), a = cam.at(p);
      if (a.dx < -u * 2 || a.dx > cam.center.dx * 2 + u * 2) continue;
      m.rect(a.dx - u * 0.75, a.dy - u * 1.9, a.dx + u * 0.75, a.dy - u * 0.2, 0xFF8A1E24);
      if (empty) continue;
      final y = a.dy - max(0.0, sin(sim.time * 5 + p.dx + p.dy)) * u * (sim.shake > 0 ? 0.5 : 0.06);
      if (m.doku != null) {
        seyirciBas(m, sk * 2 + su % 2, a.dx, y - u * .25, u * 1.35, sim.shake > 0, suits[su], 0xFFFFFFFF);
        continue;
      }
      m.rect(a.dx - u * 0.6, y - u * 1.8, a.dx + u * 0.6, y - u * 0.4, suits[su]);
      m.rect(a.dx - u * 0.4, y - u * 2.6, a.dx + u * 0.4, y - u * 1.8, skins[sk]);
      m.rect(a.dx - u * 0.43, y - u * 2.75, a.dx + u * 0.43, y - u * 2.4, 0xFF2A1D16);
    }
    m.flush(canvas);
  }

  static final _seatSpots = [
    for (var row = 0; row < 3; row++)
      for (var i = 0; i < 18; i++)
        for (final s in [-1, 1]) Offset(3.0 + i * 2.0, 30 + s * (18.5 + row * 2.3)),
    for (final x in [1.5, 38.5])
      for (var i = 0; i < 15; i++) Offset(x, 16.0 + i * 2.0),
  ];

  /// 2 boyutlu görünümde aynı gövdeyi çizen, tek dövüşçülük kamera.
  Cam3D flatCam(Offset p, Offset at, double s) => Cam3D(
    focus: _f(p),
    forward: sportLand ? const Offset(-1, 0) : const Offset(0, -1),
    pitch: 0.5,
    dist: 400,
    focal: s / _k * 400,
    center: at + Offset(0, s * 0.35),
  );
}

// ================================================================== yazılar

const _uiStyle = TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900, height: 1.1, color: Colors.white, shadows: [Shadow(color: Color(0xCC000000), blurRadius: 3, offset: Offset(0, 1))]);

extension _FightUi on _CombatMatchScreenState {
  /// Skorun hemen altında, dövüşçülerin üstüne binmeyen küçük yazılar.
  List<Widget> hints(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final top = pad.top + (isLand(context) ? 66.0 : 78.0);
    final me = sim.me, foe = sim.foe;
    final out = <Widget>[];
    final by = me.lock > 0 ? me : (foe.lock > 0 ? foe : null);
    if (by != null && sim.pause <= 0) {
      // Bitiriş çubuğu: kim daha hızlı basarsa
      final mine = by.side == 0;
      out.add(Positioned(
        top: top,
        left: 0,
        right: 0,
        child: Center(
          child: SizedBox(
            width: 300,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${L(by.lockKind.label)}: ${mine ? L('BAS BAS BAS!') : L('KURTULMAK İÇİN BAS!')}', style: _uiStyle.copyWith(fontSize: 14, color: mine ? const Color(0xFFFFE15A) : const Color(0xFFFF8A7A))),
              const SizedBox(height: 4),
              Container(
                width: 210,
                height: 9,
                color: const Color(0xCC101014),
                padding: const EdgeInsets.all(1.5),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(widthFactor: by.lock.clamp(0.0, 1.0), heightFactor: 1, child: ColoredBox(color: mine ? const Color(0xFFFFB13A) : const Color(0xFFE5484D))),
              ),
            ]),
          ),
        ),
      ));
      return out;
    }
    if (sim.resting) {
      out.add(Positioned(
        top: top + 48,
        left: pad.left + 24,
        right: pad.right + 24,
        child: Text('${L('Antrenör')}: ${advice()}', textAlign: TextAlign.center, style: _uiStyle.copyWith(fontSize: 15)),
      ));
      return out;
    }
    if (sim.banner > 0) return out;
    // Üstteyken kilit tuşunun yönleri (kendi satırında, tuş yazılarına binmez)
    if (sim.disc == Discipline.mma && foe.ground > 0 && foe.fly <= 0 && !me.lying && !sim.over) {
      out.add(Positioned(
        top: top + 26,
        left: pad.left + 12,
        right: pad.right + 12,
        child: Text(L('KİLİT + yukarı: Üçgen · yana: Kimura · aşağı: Kol kilidi'), textAlign: TextAlign.center, style: _uiStyle.copyWith(fontSize: 12, color: const Color(0xFFFFE9A8))),
      ));
    }
    for (final (s, t, left) in sim.tips) {
      final txt = t == 'KOMBO' ? '${L('KOMBO')} x${me.chain}' : L(t);
      out.add(Positioned(
        top: top + 4,
        left: s == 0 ? pad.left + 20 : null,
        right: s == 0 ? null : pad.right + 20,
        child: Opacity(opacity: (left * 3).clamp(0.0, 1.0), child: Text(txt, style: _uiStyle.copyWith(fontSize: 15, color: s == 0 ? const Color(0xFFFFE15A) : const Color(0xFFFF8A7A)))),
      ));
    }
    return out;
  }

  /// Hakem kararı: tören sürerken kazananın adı.
  Widget verdictBanner(BuildContext context) {
    final up = sim.view.raised > 0, w = sim.f[winner];
    return Positioned(
      top: MediaQuery.paddingOf(context).top + (isLand(context) ? 70 : 92),
      left: 16,
      right: 16,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            up ? trUpper(shortName(w.name)) : L('VE KAZANAN…'),
            maxLines: 1,
            style: _uiStyle.copyWith(fontSize: up ? 30 : 22, color: const Color(0xFFFFE15A)),
          ),
        ),
        if (up) Text(verdictText(), textAlign: TextAlign.center, style: _uiStyle.copyWith(fontSize: 14, color: Colors.white70)),
      ]),
    );
  }

  int get winner => sim.koWinner ?? (sim.result().$1 > sim.result().$2 ? 0 : 1);

  /// Nasıl bitti: 'NAKAVT', 'PES · KİMURA', 'PUANLA'…
  String verdictText() {
    if (sim.koWinner == null) return L('PUANLA');
    return sim.koHow == 'PES' ? '${L('PES')} · ${L(sim.f[winner].lockKind.label)}' : L(sim.koHow);
  }

  /// Köşedeki öğüt: o ana kadarki dövüşten çıkar.
  String advice() {
    final a = sim.me, b = sim.foe;
    if (a.legDmg > 0.3) return L('Bacağına çalışıyor, yakın dur.');
    if (a.thrown > 8 && a.landed / a.thrown < 0.35) return L('Boşa sallama, önce yaklaş.');
    if (b.landed > a.landed + 4) return L('BLOK yap, vurduğu an karşılık ver.');
    if (a.bodyDmg > 0.35) return L('Gövdeni koru, nefesin gidiyor.');
    if (b.headDmg > 0.45) return L('Çenesi zayıfladı, kafaya git.');
    if (b.bodyDmg > 0.35) return L('Gövdesi çöküyor, aşağıya vur.');
    return a.points >= b.points ? L('Çok iyi, böyle devam.') : L('Gerideyiz, biraz daha bastır.');
  }

  /// Maç başı: ekranın altında iki dövüşçünün kartı, ringi kapatmaz.
  Widget introCard(BuildContext context) {
    final land = isLand(context), pad = MediaQuery.paddingOf(context);
    // Uzun ad kesilmez, küçülür
    Widget fit(bool left, Widget t) => FittedBox(fit: BoxFit.scaleDown, alignment: left ? Alignment.centerLeft : Alignment.centerRight, child: t);
    Widget side(_F x, Color c, bool left) => Expanded(
      child: Column(
        crossAxisAlignment: left ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          fit(left, Text(shortName(x.name).toUpperCase(), maxLines: 1, style: _uiStyle.copyWith(fontSize: 17, color: left ? const Color(0xFFFFE15A) : Colors.white))),
          fit(left, Text(L(x.style.name), maxLines: 1, style: _uiStyle.copyWith(fontSize: 11, color: Colors.white70))),
          if (x.style.sig != null) fit(left, Text('${L('İmza')}: ${L(_Move.all[x.style.sig]!.label)}', maxLines: 1, style: _uiStyle.copyWith(fontSize: 11, color: const Color(0xFFFFB13A)))),
        ],
      ),
    );
    Widget stat(String l, double a, double b) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(width: 22, child: Text('${a.round()}', textAlign: TextAlign.right, style: _uiStyle.copyWith(fontSize: 13, color: a >= b ? const Color(0xFFFFE15A) : Colors.white54))),
        SizedBox(width: 68, child: Text(l, textAlign: TextAlign.center, style: _uiStyle.copyWith(fontSize: 10, color: Colors.white60))),
        SizedBox(width: 22, child: Text('${b.round()}', style: _uiStyle.copyWith(fontSize: 13, color: b >= a ? const Color(0xFFFFE15A) : Colors.white54))),
      ]),
    );
    return Positioned(
      left: land ? MediaQuery.sizeOf(context).width * 0.24 : 8,
      right: land ? MediaQuery.sizeOf(context).width * 0.24 : 8,
      // Yatayda skorun altında, dikeyde tuşların hemen üstünde: dövüşçüleri kapatmaz
      top: land ? pad.top + 64 : null,
      bottom: land ? null : pad.bottom + 166,
      child: IgnorePointer(
        child: CustomPaint(
          painter: PixelPanelPainter(2.5, const Color(0xE6141019), rampGold, thin: true),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Row(children: [
              side(sim.me, widget.me.color, true),
              Column(mainAxisSize: MainAxisSize.min, children: [
                stat(L('Güç'), sim.me.guc, sim.foe.guc),
                stat(L('Çeviklik'), sim.me.cev, sim.foe.cev),
                stat(L('Dayanıklılık'), sim.me.day, sim.foe.day),
              ]),
              side(sim.foe, widget.rival.color, false),
            ]),
          ),
        ),
      ),
    );
  }

  /// Hakem kartı: raunt raunt puanlar ve dövüşün sayıları.
  Widget fightCard() {
    Widget row(String l, Object a, Object b, {bool strong = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(width: 54, child: Text('$a', textAlign: TextAlign.right, style: _uiStyle.copyWith(fontSize: strong ? 15 : 13, color: const Color(0xFFFFE15A)))),
        SizedBox(width: 128, child: Text(l, textAlign: TextAlign.center, style: _uiStyle.copyWith(fontSize: 12, color: Colors.white60))),
        SizedBox(width: 54, child: Text('$b', style: _uiStyle.copyWith(fontSize: strong ? 15 : 13))),
      ]),
    );
    final a = sim.me, b = sim.foe;
    String acc(_F x) => x.thrown == 0 ? '${x.landed}' : '${x.landed}/${max(x.thrown, x.landed)}';
    return Column(mainAxisSize: MainAxisSize.min, children: [
      for (final (i, c) in sim.cards.indexed) row(Lf('RAUNT {n}', {'n': '${i + 1}'}), c[0], c[1], strong: true),
      row(L('İsabetli hamle'), acc(a), acc(b)),
      if (a.knockdowns + b.knockdowns > 0) row(L('Yere düşürme'), b.knockdowns, a.knockdowns),
    ]);
  }
}
