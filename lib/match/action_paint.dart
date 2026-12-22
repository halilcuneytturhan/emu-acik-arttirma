import 'dart:math';

import 'package:flutter/material.dart';

import '../sports/motor_game.dart' show VehicleKind, VehicleLook;
import '../app/fonts.dart';
import '../l10n/lang.dart';
import 'action_sim.dart';
import 'athlete3d.dart';
import 'figure3d.dart';
import 'kit.dart';
import 'models3d.dart';
import 'player_look.dart';
import 'sideline3d.dart';
import 'vehicles3d.dart';
import 'venue.dart' show CrowdStyle;
import 'venue3d.dart';
import 'view3d.dart';

typedef _P3 = (double, double, double);

const _gold = Color(0xFFFFE15A), _dark = Color(0xFF15161A), _white = Color(0xFFF4F6FA);

/// Eklemleri uzayda verilen sporcu: sörf, kaykay, tırmanış, uçuş, yüzme.
/// Eksenler: f ileri, s sağ, u yukarı; [o] başlangıç noktası.
class _Rig {
  _Rig(this.o, Offset dir, {double pitch = 0, double roll = 0, this.k = 1}) {
    // Önce öne eğim (pitch), sonra yana yatma (roll).
    final cp = cos(pitch), sp = sin(pitch), cr = cos(roll), sr = sin(roll);
    final f0 = (dir.dx, dir.dy, 0.0), s0 = (-dir.dy, dir.dx, 0.0);
    f = (f0.$1 * cp, f0.$2 * cp, -sp);
    final u0 = (f0.$1 * sp, f0.$2 * sp, cp);
    s = (s0.$1 * cr - u0.$1 * sr, s0.$2 * cr - u0.$2 * sr, -u0.$3 * sr);
    u = (u0.$1 * cr + s0.$1 * sr, u0.$2 * cr + s0.$2 * sr, u0.$3 * cr);
  }

  /// Hazır eksenlerle; [spin] kendi dikey ekseni çevresinde döndürür.
  _Rig.raw(this.o, _P3 f0, _P3 s0, this.u, double spin) : k = 1 {
    final c = cos(spin), k = sin(spin);
    f = (f0.$1 * c + s0.$1 * k, f0.$2 * c + s0.$2 * k, f0.$3 * c + s0.$3 * k);
    s = (s0.$1 * c - f0.$1 * k, s0.$2 * c - f0.$2 * k, s0.$3 * c - f0.$3 * k);
  }
  final _P3 o;

  /// Boy ölçeği (kalabalık yarışlarda sporcular küçülür).
  final double k;
  late final _P3 f, s, u;
  _P3 at(double a, double b, double c) {
    a *= k;
    b *= k;
    c *= k;
    return (o.$1 + f.$1 * a + s.$1 * b + u.$1 * c, o.$2 + f.$2 * a + s.$2 * b + u.$2 * c, o.$3 + f.$3 * a + s.$3 * b + u.$3 * c);
  }
}

class ActionPainter extends CustomPainter {
  ActionPainter(this.sim, this.rig, this.c0, this.c1);
  final ActSim sim;
  final CamRig rig;
  final Color c0, c1;

  Color _kit(ActP p) => p.team == 0 ? c0 : c1;
  String _face(ActP p) => p.item?.name ?? 'sporcu${p.lane}';

  /// Kaykay rampası: düzlüğün yarısı ve kavis yarıçapı.
  static const _flat = 5.0, _r = 6.0;

  // ------------------------------------------------------------------ kamera
  Cam3D _camera(Size size) {
    final me = sim.me, land = size.width > size.height, flat = !view3dOn;
    Cam3D follow(Offset t, double span, double landSpan, double pitch, {bool? sideways, double lift = 0}) => rig.broadcast(
      size,
      target: t,
      span: span,
      landSpan: landSpan,
      follow: const Offset(0.8, 0.72),
      pitch: flat ? 1.22 : pitch,
      sideways: sideways,
      lift: lift,
    );
    switch (sim.sport) {
      case ActSport.triathlon || ActSport.pentathlon:
        return follow(sim.sport == ActSport.pentathlon && me.stage == 0 ? _piste(me) : me.p, 22, 46, 0.6);
      case ActSport.sail:
        return follow(me.p, 30, 58, 0.72);
      case ActSport.horse || ActSport.snowboard:
        return rig.chase(
          size,
          target: me.p,
          heading: me.h,
          dist: (flat ? 34 : 17) + (sim.sport == ActSport.snowboard ? 5 : 0),
          focal: (land ? size.height * 0.95 : size.width * 1.2) * (flat ? 1.7 : 1),
          bounds: field3d.inflate(3),
          pitch: flat ? 1.12 : 0.44,
          ahead: 4,
        );
      case ActSport.climb || ActSport.skijump || ActSport.surf || ActSport.skate:
        final (target, z, fwd, pitch, span, landSpan) = switch (sim.sport) {
          ActSport.climb => (Offset(20 + (me.p.dx - 20) * 0.75, 14), me.z + 3.2, const Offset(0, -1), 0.13, 20.0, 40.0),
          ActSport.skijump when land => (me.p, me.z + 0.5, Offset(me.p.dx < 20 ? 1 : -1, 0), flat ? 0.75 : 0.3, 0.0, 42.0),
          ActSport.skijump => (Offset(me.p.dx, max(13, me.p.dy)), me.z + 0.5, const Offset(0.38, 0.925), flat ? 0.85 : 0.42, 22.0, 0.0),
          ActSport.surf => (Offset(_surfX(me), surfY(me)), 2.6, const Offset(0, -1), flat ? 0.95 : 0.5, 20.0, 40.0),
          _ => (Offset(20 + (_skatePos(me).$1.dx - 20) * 0.45, me.p.dy), 4.0, const Offset(0, -1), flat ? 0.95 : 0.5, 28.0, 46.0),
        };
        final k = CamRig.ease(0.12);
        sim.camF = sim.camF == null ? target : Offset.lerp(sim.camF!, target, k)!;
        sim.camZ += (z - sim.camZ) * (sim.camZ == 0 ? 1 : k);
        const dist = 62.0;
        final px = size.width / (land ? landSpan : span);
        // Odak yerdedir; yükseklik ekranda kaydırılır.
        return Cam3D(
          focus: sim.camF!,
          forward: fwd,
          pitch: pitch,
          dist: dist,
          focal: px * dist,
          center: Offset(size.width / 2, size.height * (land ? 0.55 : const {ActSport.surf, ActSport.skate}.contains(sim.sport) ? 0.56 : 0.48) + sim.camZ * cos(pitch) * px),
        );
    }
  }

  // ------------------------------------------------------------------- çizim
  @override
  void paint(Canvas canvas, Size size) {
    _wide = size.width > size.height;
    final cam = rig.cam = _camera(size);
    final s = sim.sport;
    paintStadium3d(
      canvas,
      size,
      cam,
      c0: c0,
      c1: c1,
      time: sim.time,
      surface: switch (s) {
        ActSport.surf || ActSport.sail => const Color(0xFF1F7FB8),
        ActSport.snowboard || ActSport.skijump => const Color(0xFFE6EEF6),
        ActSport.horse => const Color(0xFFD8BE8A),
        ActSport.climb || ActSport.skate => const Color(0xFF5B6470),
        _ => const Color(0xFF3B8A4A),
      },
      excite: sim.banner > 0 && sim.started ? 0.6 : 0.0,
      crowd: s == ActSport.surf || s == ActSport.sail ? CrowdStyle.pool : CrowdStyle.track,
      stand: const Color(0xFF2A303A),
    );
    final m = Mesh3D(cam), list = DepthList(cam);
    Sideline3d(canvas, cam, list, time: sim.time, c0: c0, c1: c1, excite: sim.banner > 0 && sim.started, wind: s == ActSport.sail ? 1 : 0.6).build(switch (s) {
      ActSport.triathlon || ActSport.pentathlon => SideScene.multi,
      ActSport.horse => SideScene.horse,
      ActSport.sail => SideScene.sail,
      ActSport.snowboard => SideScene.snow,
      ActSport.climb => SideScene.climb,
      ActSport.skijump => SideScene.jump,
      ActSport.skate => SideScene.skatepark,
      ActSport.surf => SideScene.surf,
    });
    switch (s) {
      case ActSport.triathlon || ActSport.pentathlon:
        _multi(canvas, cam, m, list);
      case ActSport.horse:
        _horse(canvas, cam, m, list);
      case ActSport.sail:
        _sail(canvas, cam, m, list);
      case ActSport.snowboard:
        _snow(canvas, cam, m, list);
      case ActSport.climb:
        _climb(canvas, cam, m, list);
      case ActSport.skijump:
        _jump(canvas, cam, m, list);
      case ActSport.skate:
        _skate(canvas, cam, m, list);
      case ActSport.surf:
        _surf(canvas, cam, m, list);
    }
    list.paint();
    for (final p in sim.ps) {
      if (p.msgT > 0 && p.human) _message(canvas, cam, p);
    }
    paintVignette3d(canvas, size);
  }

  void _message(Canvas canvas, Cam3D cam, ActP p) {
    final (q, z) = switch (sim.sport) {
      ActSport.skate => (_skatePos(p).$1, _skatePos(p).$2),
      ActSport.surf => (Offset(_surfX(p), surfY(p)), _wave(p.u) + p.z),
      ActSport.pentathlon when p.stage == 0 => (_piste(p), 0.0),
      _ => (p.p, p.z),
    };
    if (!cam.inFront(q, z)) return;
    actText(canvas, actMsg(p.msg), cam.at(q, z + 6.2), 17, _gold, shadow: true);
  }

  // ------------------------------------------------------------- ortak parça

  /// Yol boyunca şerit.
  void _band(Mesh3D m, ActPath path, double d0, double d1, double a, double b, Color c, {double z = 0.02, double step = 1.6}) {
    final n = max(1, ((d1 - d0) / step).ceil());
    var (l, _) = path.at(d0, a);
    var (r, _) = path.at(d0, b);
    for (var i = 1; i <= n; i++) {
      final d = d0 + (d1 - d0) * i / n;
      final (l2, _) = path.at(d, a);
      final (r2, _) = path.at(d, b);
      m.poly([(l.dx, l.dy, z), (r.dx, r.dy, z), (r2.dx, r2.dy, z), (l2.dx, l2.dy, z)], c);
      l = l2;
      r = r2;
    }
  }

  /// Dama desenli bitiş ve üstünde kemer.
  void _finish(Canvas canvas, Cam3D cam, Mesh3D m, DepthList list, ActPath path, double d, double half) {
    for (var i = 0; i < 12; i++) {
      for (var j = 0; j < 2; j++) {
        if ((i + j).isOdd) continue;
        final a = -half + i * half / 6;
        _band(m, path, d - 1.2 + j * 0.6, d - 0.6 + j * 0.6, a, a + half / 6, _white, z: 0.05);
      }
    }
    final (a, _) = path.at(d, -half - 0.4);
    final (b, _) = path.at(d, half + 0.4);
    list.add((a + b) / 2, () {
      for (final g in [a, b]) {
        line3d(canvas, cam, g, 0, g, 6.4, 0.45, const Color(0xFFE6E9EE));
      }
      for (var i = 0; i < 12; i++) {
        for (var j = 0; j < 2; j++) {
          final p = Offset.lerp(a, b, i / 12)!, q = Offset.lerp(a, b, (i + 1) / 12)!, z = 5.4 + j * 0.7;
          m.poly([(p.dx, p.dy, z), (q.dx, q.dy, z), (q.dx, q.dy, z + 0.7), (p.dx, p.dy, z + 0.7)], (i + j).isEven ? _white : _dark);
        }
      }
      m.flush(canvas);
    }, bias: 0.6);
  }

  void _ring(Canvas canvas, Cam3D cam, Offset p, bool human, Color c, {double r = 1.1, double z = 0.06}) => cam.decal(canvas, p, () {
    canvas.drawCircle(Offset.zero, r * groundRes, Paint()..color = const Color(0x33000000));
    canvas.drawCircle(
      Offset.zero,
      r * groundRes,
      Paint()
        ..color = human ? _gold : c.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = human ? 4 : 2.5,
    );
  }, z: z);

  void _arrow(Canvas canvas, Cam3D cam, Offset p, double z) {
    if (!cam.inFront(p, z)) return;
    final at = cam.at(p, z), u = cam.scaleAt(p, z);
    canvas.drawPath(Path()..addPolygon([at, at + Offset(-u * 0.5, -u * 0.7), at + Offset(u * 0.5, -u * 0.7)], true), Paint()..color = _gold);
  }

  AthleteLook _look(ActP p, {bool helmet = false, bool sleeves = false, Color? legs, bool bare = false, Color? gloves}) => AthleteLook(
    name: _face(p),
    kit: Kit.plain(_kit(p)),
    shorts: bare ? _kit(p) : _dark,
    trousers: legs,
    longSleeves: sleeves,
    bare: bare,
    gloves: gloves,
    helmet: helmet ? Color.lerp(_kit(p), Colors.black, 0.18) : null,
    shoes: const Color(0xFFE8ECF2),
    number: '${p.lane + 1}',
  );

  /// Ayaktaki sporcu. [gun] 0..1 lazer tabancasını hedefe uzatır.
  void _runner(Canvas canvas, Cam3D cam, ActP p, Offset dir, {double running = 1, double gun = 0}) {
    final m = AthleteMotion.of(p)..tick(p.p, look: dir, turnRate: 0.35);
    final q = Pose.idle(sim.time + p.lane), go = p.v > 0.3 && running > 0;
    if (go) q.run(p.stride * 2.6, 1.6 + p.v * 0.4);
    if (gun > 0) {
      q
        ..twist = -0.9
        ..headTurn = -0.1
        ..hands = [(-0.24, -0.02, 1.0), (0.2, 0.66, 1.5 + sin(sim.time * 3 + p.lane) * 0.012)];
    }
    if (go) m.yaw = dir.direction;
    final a = AthletePainter(canvas, cam, m.ease(q.build(), go ? 0.62 : 0.35), _look(p), p.p, m.fwd, p.z, athleteK);
    if (p.human) athleteRing(canvas, cam, p.p, const Color(0xFFFFE9A8), r: 0.9);
    final h = a.hand(1), o = Offset(h.$1, h.$2);
    a
      ..ground(p.z)
      ..paint(extra: [
        if (gun > 0)
          (a.depthOf(Joint.ha + 1) - 0.1, () {
            line3d(canvas, cam, o, h.$3 + 0.12, o + m.fwd * 0.85, h.$3 + 0.12, 0.2, _dark);
          }),
      ]);
    if (p.human) athleteArrow(canvas, a.s[Joint.head] - Offset(0, a.u * 0.46), a.u);
  }

  static _P3 _cross(_P3 a, _P3 b) => (a.$2 * b.$3 - a.$3 * b.$2, a.$3 * b.$1 - a.$1 * b.$3, a.$1 * b.$2 - a.$2 * b.$1);

  /// Eklemli gövde: dövüşteki gibi hacimli, uzayda verilen noktalara oturur.
  /// [limbs]: (başlangıç, dirsek/diz, uç, kol mu). [front] göğsün baktığı yön.
  void _body(Canvas canvas, Cam3D cam, ActP p, _P3 hip, _P3 neck, _P3 head, List<(_P3, _P3, _P3, bool)> limbs, {required _P3 front, _P3? face, double k = 1, AthleteLook? look}) {
    final m = 2.35 * k;
    _P3 loc(_P3 q) => vMul(vSub(q, hip), 1 / m);
    final top = loc(neck), up = vUnit(top);
    var fr = vSub(front, vMul(up, vDot(front, up)));
    fr = vLen(fr) < 0.05 ? (0, 0, 1) : vUnit(fr);
    final right = vUnit(_cross(up, fr));
    final tall = vLen(top).clamp(0.46, 0.58);
    (List<_P3>, List<_P3>) pair(bool arm) {
      final l = [for (final x in limbs) if (x.$4 == arm) x];
      if (l.length < 2) return ([vMul(up, -0.8), vMul(up, -0.8)], [fr, fr]);
      l.sort((a, b) => vDot(vSub(vMix(a.$2, a.$3, 0.3), hip), right).compareTo(vDot(vSub(vMix(b.$2, b.$3, 0.3), hip), right)));
      return (
        [for (final x in l) loc(x.$3)],
        [for (final x in l) vAdd(vSub(x.$2, vMul(vAdd(x.$1, x.$3), 0.5)), arm ? vMul(fr, -0.05) : vMul(fr, 0.12))],
      );
    }

    final (feet, knees) = pair(false);
    final (hands, elbows) = pair(true);
    final legs = limbs.any((x) => !x.$4), hd = vUnit(vSub(head, neck));
    final j = framePose(
      pelvis: (0, 0, 0),
      chest: vMul(up, tall - 0.12),
      head: vAdd(vMul(up, tall), vMul(hd, 0.2)),
      feet: feet,
      hands: hands,
      knee: knees,
      elbow: elbows,
      face: vUnit(face ?? front),
      chestF: fr,
      across: right,
    );
    final e = AthleteMotion.of(p).ease(j, 0.5);
    final a = AthletePainter.world(canvas, cam, [for (final q in e) vAdd(hip, vMul(q, m))], look ?? _look(p), m)..paint(legs: legs);
    if (p.human) athleteArrow(canvas, a.s[Joint.head] - Offset(0, a.u * 0.46), a.u);
  }

  /// Tahta üstünde yan duruş (sörf, kaykay, snowboard). [crouch] 0..1.
  void _rider(Canvas canvas, Cam3D cam, ActP p, _Rig g, double crouch, Color board, {double len = 2.0, bool wheels = false, bool grab = false}) {
    void deck(double a, double b, double z, Color c) {
      final path = <Offset>[];
      for (final (f, s) in [(-a, -b * 0.6), (-a * 1.15, 0.0), (-a, b * 0.6), (-a * 0.5, b), (a * 0.5, b), (a, b * 0.6), (a * 1.15, 0.0), (a, -b * 0.6), (a * 0.5, -b), (-a * 0.5, -b)]) {
        final q = g.at(f, s, z);
        if (!cam.inFront(Offset(q.$1, q.$2), q.$3)) return;
        path.add(cam.at(Offset(q.$1, q.$2), q.$3));
      }
      canvas.drawPath(Path()..addPolygon(path, true), Paint()..color = c);
    }

    if (wheels) {
      for (final (f, s) in [(-0.8, -0.3), (-0.8, 0.3), (0.8, -0.3), (0.8, 0.3)]) {
        final q = g.at(f, s, 0.14);
        canvas.drawCircle(cam.at(Offset(q.$1, q.$2), q.$3), cam.scaleAt(Offset(q.$1, q.$2), q.$3) * 0.17, Paint()..color = _white);
      }
    }
    final h = wheels ? 0.3 : 0.08;
    deck(len, 0.52, h, Color.lerp(board, Colors.black, 0.35)!);
    deck(len * 0.94, 0.42, h + 0.08, board);
    final hz = 1.9 - crouch * 0.75;
    final hip = g.at(-0.1, -0.35 * crouch, hz), neck = g.at(0.15, 0.3 * crouch, hz + 1.35 - crouch * 0.15);
    _body(canvas, cam, p, hip, neck, g.at(0.25, 0.4 * crouch, hz + 2.3 - crouch * 0.2), [
      (g.at(-0.2, 0, hz), g.at(-0.75, 0.45 * crouch + 0.1, hz * 0.55), g.at(-0.75, 0, h + 0.2), false),
      (g.at(0.1, 0, hz), g.at(0.7, 0.45 * crouch + 0.1, hz * 0.55), g.at(0.75, 0, h + 0.2), false),
      (neck, g.at(-0.75, 0.15, hz + 1.1), grab ? g.at(-0.5, 0.35, h + 0.3) : g.at(-1.35, 0.1, hz + 1.35), true),
      (neck, g.at(0.95, 0.15, hz + 1.05), g.at(1.55, 0.2, hz + 1.2), true),
    ], k: g.k, front: g.s, face: vAdd(vMul(g.s, 0.55), g.f), look: _look(p, helmet: wheels || sim.sport == ActSport.snowboard, sleeves: sim.sport == ActSport.snowboard, legs: wheels ? const Color(0xFF3B4A66) : (sim.sport == ActSport.snowboard ? const Color(0xFF20242E) : null), gloves: sim.sport == ActSport.snowboard ? _dark : null));
  }

  /// Yerde yatan sporcu.
  void _fallen(Canvas canvas, Cam3D cam, ActP p, Offset at, double z, Offset dir, {double k = 1}) {
    final g = _Rig((at.dx, at.dy, z + 0.35), dir, k: k);
    _body(canvas, cam, p, g.at(-0.4, 0, 0), g.at(0.9, 0, 0.1), g.at(1.8, 0, 0.35), [
      (g.at(-0.4, -0.3, 0), g.at(-1.2, -0.6, 0.5), g.at(-1.9, -0.6, 0), false),
      (g.at(-0.4, 0.3, 0), g.at(-1.3, 0.5, 0.1), g.at(-2.1, 0.7, 0), false),
      (g.at(0.9, -0.3, 0), g.at(1.1, -1.0, 0), g.at(1.7, -1.4, 0), true),
      (g.at(0.9, 0.3, 0), g.at(0.8, 1.0, 0), g.at(1.3, 1.5, 0), true),
    ], front: const (0, 0, 1), k: k);
  }

  // ----------------------------------------------------- triatlon / pentatlon

  /// Eskrim pisti: çiftler karşı karşıya; yatayda pistler de yan döner.
  bool _wide = false;
  Offset _pisteMid(int i) => _wide ? Offset(33 - i * 7.0, 30) : Offset(20, 17 + i * 8.5);
  Offset get _pisteDir => _wide ? const Offset(0, -1) : const Offset(1, 0);
  Offset _piste(ActP p) => _pisteMid(p.lane ~/ 2) + _pisteDir * (p.lane.isEven ? -1.9 : 1.9);

  static const _trees = [Offset(13.4, 20), Offset(13.6, 28), Offset(13.3, 37), Offset(26.6, 24), Offset(26.4, 33), Offset(26.7, 41), Offset(1, 8), Offset(39, 55), Offset(38.6, 3)];

  void _multi(Canvas canvas, Cam3D cam, Mesh3D m, DepthList list) {
    final tri = sim.sport == ActSport.triathlon, path = serpentine;
    final fencing = !tri && sim.ps.any((p) => p.stage == 0);
    // Yüzme: ilk düzlük
    _band(m, path, -3, triSwim + 0.6, -4.6, 4.6, const Color(0xFFE2D3A4), z: 0.01);
    _band(m, path, -1.5, triSwim, -4.2, 4.2, tri ? const Color(0xFF1E78B4) : const Color(0xFF2E9BD6));
    for (var i = 0; i < 26; i++) {
      final d = (i * 1.55 + sim.time * 0.5) % triSwim, a = -3.8 + (i * 37 % 70) / 10;
      _band(m, path, d, d + 0.12, a, a + 0.9, const Color(0x66FFFFFF), z: 0.04);
    }
    if (tri) {
      _band(m, path, triSwim, triBike, -4.3, 4.3, const Color(0xFF43474F));
      for (final e in [-4.2, 4.0]) {
        _band(m, path, triSwim, triBike, e, e + 0.2, _white, z: 0.03);
      }
      for (var d = triSwim + 3; d < triBike - 1; d += 4) {
        _band(m, path, d, d + 1.6, -0.1, 0.1, const Color(0xFFFFD54A), z: 0.03);
      }
      _band(m, path, triBike, path.length + 3, -4.2, 4.2, const Color(0xFFC4553A));
      for (final d in [triSwim, triBike]) {
        _band(m, path, d - 0.2, d + 2.0, -4.3, 4.3, const Color(0xFF2F6BD0), z: 0.03);
      }
    } else {
      _band(m, path, triSwim, pentShoot + 1.5, -4.3, 4.3, const Color(0xFFD8BE8A));
      _band(m, path, pentShoot + 1.5, path.length + 3, -4.2, 4.2, const Color(0xFFC4553A));
      _band(m, path, pentShoot - 0.4, pentShoot, -4.2, 4.2, _white, z: 0.03);
    }
    for (var l = 0; l <= 8; l++) {
      final a = (l - 4) * 0.98;
      _band(m, path, tri ? triBike + 2 : pentShoot + 2, path.length + 3, a - 0.04, a + 0.04, const Color(0xCCFFFFFF), z: 0.03);
      if (!tri && l > 0 && l < 8) {
        for (var d = 0.0; d < triSwim; d += 2.4) {
          _band(m, path, d, d + 1.2, a - 0.07, a + 0.07, l.isEven ? const Color(0xFFE53935) : _white, z: 0.05);
        }
      }
    }
    _finish(canvas, cam, m, list, path, path.length, 4.2);
    if (fencing) {
      for (var i = 0; i < 4; i++) {
        void mat(double l, double w, Color c, double z) => m.ground(Rect.fromCenter(center: _pisteMid(i), width: _wide ? w : l, height: _wide ? l : w), c, z);
        mat(11.4, 3.6, const Color(0xFF2B4F86), 0.06);
        mat(11, 3.2, const Color(0xFF8FA9C8), 0.07);
        mat(0.15, 3.2, _white, 0.08);
      }
    }
    m.flush(canvas);
    for (final t in fencing ? _trees.skip(6) : _trees) {
      list.add(t, () {
        addTree3d(m, t, 0.9);
        m.flush(canvas);
      });
    }
    if (tri) {
      for (final d in [10.0, 20.0, 30.0]) {
        final (b, _) = path.at(d, 4.3);
        list.add(b, () {
          m.box(Rect.fromCenter(center: b, width: 0.9, height: 0.9), 0, 1.3, const Color(0xFFFF8A1E));
          m.flush(canvas);
        });
      }
    } else if (!fencing) {
      for (final (i, x) in pentFences.indexed) {
        for (var l = 0; l < 8; l++) {
          final (a, dir) = path.at(x, sim.lane8(l) - 0.46);
          final (b, _) = path.at(x, sim.lane8(l) + 0.46);
          list.add((a + b) / 2, () => _rails(canvas, cam, a, b, dir, sim.knocked.contains((l, i))), bias: 0.3);
        }
      }
      // Atış hedefleri: beş lamba, vurdukça yeşil
      for (final p in sim.ps) {
        if (p.stage != 3 && p.stage != 2) continue;
        final t = Offset(20 - sim.lane8(p.lane), 53.5);
        list.add(t, () {
          m.box(Rect.fromCenter(center: t, width: 0.86, height: 0.2), 1.2, 4.4, const Color(0xFF20242C));
          m.flush(canvas);
          for (var i = 0; i < 5; i++) {
            final z = 1.6 + i * 0.6;
            canvas.drawCircle(cam.at(t, z), cam.scaleAt(t, z) * 0.24, Paint()..color = p.stage == 3 && i < p.n ? const Color(0xFF3CF07A) : _white);
          }
        });
      }
    }
    for (final p in sim.ps) {
      final at = !tri && p.stage == 0 ? _piste(p) : p.p;
      list.add(at, () {
        final (_, dir) = path.at(p.d);
        if (!tri && p.stage == 0) {
          _fencer(canvas, cam, p, at);
        } else if (tri ? p.stage == 0 : p.stage == 1) {
          _swimmer(canvas, cam, p, dir);
        } else if (tri && p.stage == 1) {
          if (p.w > 0) {
            _runner(canvas, cam, p, dir, running: 0);
          } else {
            _cyclist(canvas, cam, p, dir);
          }
        } else if (!tri && p.stage == 2) {
          _rideHorse(canvas, cam, m, p, 0.32);
        } else if (!tri && p.stage == 3) {
          _runner(canvas, cam, p, dir, running: 0, gun: 1);
        } else {
          _runner(canvas, cam, p, dir);
          if (p.boost > 0) _speed(canvas, cam, p.p, dir);
        }
      });
    }
  }

  /// Takip kamerasıyla senin aranda kalan rakip görüşü kapatmasın.
  bool _blocks(Cam3D cam, ActP p) => !p.human && cam.depth(p.p) < cam.depth(sim.me.p) - 3.2;

  void _speed(Canvas canvas, Cam3D cam, Offset p, Offset dir, [double z = 1.4]) {
    final n = Offset(-dir.dy, dir.dx);
    for (final k in [-0.5, 0.0, 0.5]) {
      final o = p - dir * 1.6 + n * k;
      line3d(canvas, cam, o, z + k * 0.6, o - dir * 1.7, z + k * 0.6, 0.12, const Color(0xCCFFB13A));
    }
  }

  void _fencer(Canvas canvas, Cam3D cam, ActP p, Offset at) {
    final side = p.lane.isEven ? 1.0 : -1.0, lunge = sin((p.t2 / 0.3).clamp(0.0, 1.0) * pi);
    final g = _Rig((at.dx + _pisteDir.dx * side * lunge * 0.7, at.dy + _pisteDir.dy * side * lunge * 0.7, 0.1), _pisteDir * side);
    final hand = g.at(1.3 + lunge * 0.5, 0.2, 2.6);
    final tip = g.at(3.0 + lunge * 0.6, 0.1, 2.7 + sin(sim.time * 5 + p.lane) * 0.15);
    _ring(canvas, cam, at, p.human, _kit(p));
    line3d(canvas, cam, Offset(hand.$1, hand.$2), hand.$3, Offset(tip.$1, tip.$2), tip.$3, 0.12, const Color(0xFFE8ECF2));
    _body(canvas, cam, p, g.at(-0.1, 0, 1.6), g.at(0.1, 0, 2.85), g.at(0.2, 0, 3.75), [
      (g.at(0, 0, 1.6), g.at(0.8 + lunge * 0.5, 0, 1.2), g.at(0.9 + lunge * 0.9, 0, 0.15), false),
      (g.at(-0.2, 0, 1.6), g.at(-0.8, 0.1, 1.0), g.at(-1.1, 0, 0.15), false),
      (g.at(0.1, 0, 2.7), g.at(0.7, 0.2, 2.3), hand, true),
      (g.at(0.1, 0, 2.7), g.at(-0.8, 0.1, 2.9), g.at(-1.1, 0.1, 3.5), true),
    ], front: g.f, look: _look(p, sleeves: true, legs: _white, gloves: _white));
  }

  void _swimmer(Canvas canvas, Cam3D cam, ActP p, Offset dir) {
    final a = p.stride * 2.4, wait = p.w > 0;
    if (wait) return _runner(canvas, cam, p, dir, running: 0);
    _ring(canvas, cam, p.p, p.human, _kit(p), r: 0.8);
    final g = _Rig((p.p.dx, p.p.dy, 0.25 + sin(sim.time * 3 + p.lane) * 0.06), dir, k: 0.8);
    _P3 hand(double side, double ph) => g.at(0.9 + cos(ph) * 1.2, side * 0.55, max(-0.05, sin(ph) * 1.1));
    _P3 elbow(double side, double ph) => g.at(0.9 + cos(ph) * 0.6, side * 0.65, max(0.05, sin(ph) * 0.8 + 0.1));
    // Köpük
    for (final (f, s, r) in [(-1.6, 0.0, 0.5 + 0.12 * sin(a * 3)), (-2.1, 0.2, 0.32), (1.5, -0.3, 0.28)]) {
      final q = g.at(f, s, 0);
      cam.decal(canvas, Offset(q.$1, q.$2), () => canvas.drawCircle(Offset.zero, r * groundRes, Paint()..color = const Color(0x99FFFFFF)), z: 0.08);
    }
    _body(canvas, cam, p, g.at(-0.7, 0, 0.1), g.at(0.7, 0, 0.2), g.at(1.35, 0, 0.55), [
      (g.at(0.7, -0.4, 0.2), elbow(-1, a), hand(-1, a), true),
      (g.at(0.7, 0.4, 0.2), elbow(1, a + pi), hand(1, a + pi), true),
    ], k: g.k, front: (0, 0, -1), face: vAdd(g.f, (0, 0, 0.35)), look: _look(p, bare: true, helmet: true));
  }

  /// Bisikletçi: iki teker, kadro, öne eğilmiş sürücü.
  void _cyclist(Canvas canvas, Cam3D cam, ActP p, Offset dir) {
    final g = _Rig((p.p.dx, p.p.dy, 0), dir);
    const l = 0.95, r = 0.68;
    _ring(canvas, cam, p.p, p.human, _kit(p), r: 1.2);
    final u = cam.scaleAt(p.p);
    for (final f in [-l, l]) {
      final path = Path()..addPolygon([for (var i = 0; i < 16; i++) cam.at(p.p + dir * (f + cos(i * pi / 8) * r), r + sin(i * pi / 8) * r)], true);
      canvas.drawPath(path, Paint()..color = const Color(0x55C9D0DA));
      canvas.drawPath(path, Paint()..color = _dark..style = PaintingStyle.stroke..strokeWidth = max(1.5, u * 0.16));
    }
    void bar(double f0, double z0, double f1, double z1) => line3d(canvas, cam, p.p + dir * f0, z0, p.p + dir * f1, z1, 0.13, _white);
    bar(-l, r, -0.3, 1.55);
    bar(-0.3, 1.55, 0.65, 1.5);
    bar(-0.1, 0.65, 0.65, 1.5);
    bar(0.65, 1.7, l, r);
    (_P3, _P3, _P3, bool) leg(double sd) {
      final a = p.stride * 2.6 + (sd > 0 ? 0 : pi), ff = -0.05 + cos(a) * 0.3, fz = 0.65 + sin(a) * 0.3;
      return (g.at(-0.35, sd * 0.2, 1.75), g.at(0.3 + cos(a) * 0.15, sd * 0.25, 1.35 + sin(a) * 0.2), g.at(ff, sd * 0.22, fz), false);
    }

    _body(canvas, cam, p, g.at(-0.35, 0, 1.85), g.at(0.4, 0, 2.7), g.at(0.75, 0, 3.4), [
      leg(-1),
      leg(1),
      (g.at(0.4, -0.35, 2.55), g.at(0.75, -0.45, 2.1), g.at(0.75, -0.3, 1.75), true),
      (g.at(0.4, 0.35, 2.55), g.at(0.75, 0.45, 2.1), g.at(0.75, 0.3, 1.75), true),
    ], front: g.f, look: _look(p, helmet: true));
    if (p.boost > 0) _speed(canvas, cam, p.p, dir);
  }

  // --------------------------------------------------------------- binicilik
  void _rails(Canvas canvas, Cam3D cam, Offset a, Offset b, Offset dir, bool down) {
    const cols = [Color(0xFFE53935), _white];
    for (final (i, z) in [0.45, 1.0, 1.55].indexed) {
      final fall = down && i > 0;
      final o = fall ? dir * (0.7 + i * 0.5) : Offset.zero, h = fall ? 0.12 : z;
      for (var k = 0; k < 4; k++) {
        line3d(canvas, cam, Offset.lerp(a, b, k / 4)! + o, h, Offset.lerp(a, b, (k + 1) / 4)! + o, h, 0.24, cols[(k + i) % 2], cap: StrokeCap.butt);
      }
    }
  }

  void _rideHorse(Canvas canvas, Cam3D cam, Mesh3D m, ActP p, double u) {
    _ring(canvas, cam, p.p, p.human, _kit(p), r: 1.1);
    const coats = [Color(0xFF7A4A2A), Color(0xFF3A2A22), Color(0xFFB98A5A), Color(0xFFD9D3C8), Color(0xFF5A3522), Color(0xFF8E8A86), Color(0xFFA5673A), Color(0xFF2A2220)];
    addVehicle3d(m, p.p, p.h, u, VehicleLook(body: coats[p.lane % 8], accent: _kit(p), kind: VehicleKind.craft, feats: const {'horse', 'riderless'}), time: p.stride * 0.55, z: p.z);
    m.flush(canvas);
    // Binici: üzengide, dizgin elinde; engelde öne kalkar
    final d = Offset(cos(p.h), sin(p.h)), bob = sin(p.stride * 1.1).abs() * 0.12, jump = p.z > 0.2 ? 1.0 : 0.0;
    final g = _Rig((p.p.dx, p.p.dy, p.z), d, k: u);
    if (!cam.inFront(p.p, p.z + u * 7)) return;
    final hz = 5.55 + bob + jump * 0.7;
    _body(canvas, cam, p, g.at(-0.2, 0, hz), g.at(0.55 + jump * 0.9, 0, hz + 2.1 - jump * 0.35), g.at(1.0 + jump * 1.2, 0, hz + 3.1 - jump * 0.2), [
      for (final s in [-1.0, 1.0]) (g.at(-0.2, s * 0.4, hz), g.at(1.3, s * 1.35, hz - 1.0), g.at(0.1, s * 1.35, hz - 2.9), false),
      for (final s in [-1.0, 1.0]) (g.at(0.6, s * 0.8, hz + 1.9), g.at(0.7, s * 1.1, hz + 0.6), g.at(2.0 + jump * 0.5, s * 0.3, hz + 0.7), true),
    ], k: u * 3.5 / 2.35, front: g.f, look: _look(p, helmet: true, sleeves: true, legs: _white, gloves: _dark));
  }

  void _horse(Canvas canvas, Cam3D cam, Mesh3D m, DepthList list) {
    final path = horseCourse, len = path.length;
    _band(m, path, 0, len, -4.6, 4.6, const Color(0xFFC9A66B), step: 2);
    _band(m, path, 0, len, -4.7, -4.5, _white, z: 0.03, step: 2);
    _band(m, path, 0, len, 4.5, 4.7, _white, z: 0.03, step: 2);
    // Nal izleri ve parkur okları
    for (var d = 4.0; d < len; d += 8) {
      _band(m, path, d, d + 0.9, -0.25, 0.25, const Color(0x55FFFFFF), z: 0.03);
    }
    _finish(canvas, cam, m, list, path, len - 0.01, 4.4);
    m.flush(canvas);
    for (final t in const [Offset(20, 19), Offset(17, 23), Offset(24, 18), Offset(15, 43), Offset(3, 57), Offset(37, 4), Offset(37, 36), Offset(3, 4)]) {
      list.add(t, () {
        addTree3d(m, t, 0.9);
        m.flush(canvas);
      });
    }
    for (final (i, x) in horseFences.indexed) {
      for (final side in [-4.3, 4.3]) {
        final (q, _) = path.at(x, side);
        list.add(q, () {
          m.box(Rect.fromCenter(center: q, width: 0.7, height: 0.7), 0, 2.5, i.isEven ? c0 : c1, top: _gold);
          m.flush(canvas);
        });
      }
      for (var l = 0; l < 4; l++) {
        final lane = (l - 1.5) * 1.9;
        final (a, dir) = path.at(x, lane - 0.95);
        final (b, _) = path.at(x, lane + 0.95);
        final rider = sim.ps.firstWhere((p) => p.lane == l);
        final lap = min(horseLaps - 1, rider.d ~/ len);
        list.add((a + b) / 2, () => _rails(canvas, cam, a, b, dir, sim.knocked.contains((l, i + lap * horseFences.length))), bias: 0.3);
      }
    }
    for (final p in sim.ps) {
      if (_blocks(cam, p)) continue;
      list.add(p.p, () => _rideHorse(canvas, cam, m, p, 0.42), bias: p.z > 0.2 ? -1.2 : 0);
    }
  }

  // ------------------------------------------------------------------ yelken
  void _sail(Canvas canvas, Cam3D cam, Mesh3D m, DepthList list) {
    // Rüzgâr izleri: rüzgârın estiği yöne akar
    final w = sim.wind + pi, d = Offset(cos(w), sin(w)), n = Offset(-d.dy, d.dx);
    for (var i = 0; i < 46; i++) {
      final base = Offset((i * 53 % 400) / 10, (i * 97 % 600) / 10) + d * (sim.time * 4 % 60);
      final p = Offset(base.dx % 40, base.dy % 60), e = p + d * 1.8;
      m.poly([(p.dx - n.dx * 0.05, p.dy - n.dy * 0.05, 0.03), (p.dx + n.dx * 0.05, p.dy + n.dy * 0.05, 0.03), (e.dx, e.dy, 0.03)], const Color(0x77FFFFFF));
    }
    // Bitiş hattı
    for (var i = 0; i < 12; i++) {
      m.ground(Rect.fromLTWH(15.8 + i * 0.7, 26.7 + (i.isEven ? 0 : 0.35), 0.7, 0.35), _white, 0.04);
    }
    m.flush(canvas);
    final me = sim.me, goal = sim.sailMark(me.n);
    if (me.finish == null) {
      cam.decal(canvas, goal, () => canvas.drawCircle(Offset.zero, 3.1 * groundRes, Paint()..color = _gold.withValues(alpha: 0.55 + 0.3 * sin(sim.time * 5))..style = PaintingStyle.stroke..strokeWidth = 5), z: 0.05);
      // Sıradaki şamandıranın yönü
      final to = goal - me.p;
      if (to.distance > 5) {
        final k = to / to.distance, s = Offset(-k.dy, k.dx), o = me.p + k * 3.4;
        m.poly([(o.dx + k.dx * 1.3, o.dy + k.dy * 1.3, 0.06), (o.dx + s.dx * 0.6, o.dy + s.dy * 0.6, 0.06), (o.dx - s.dx * 0.6, o.dy - s.dy * 0.6, 0.06)], _gold);
        m.flush(canvas);
      }
    }
    for (final (i, b) in [...sailMarks, const Offset(15.4, 27), const Offset(24.6, 27)].indexed) {
      list.add(b, () {
        final z = sin(sim.time * 2 + i) * 0.1;
        m.box(Rect.fromCenter(center: b, width: 1.3, height: 1.3), 0, 1.9 + z, i > 2 ? const Color(0xFFE53935) : const Color(0xFFFF8A1E), top: _white);
        m.flush(canvas);
        if (i < 3) actText(canvas, '${i + 1}', cam.at(b, 3.0 + z), max(11.0, cam.scaleAt(b) * 1.4), _white, shadow: true);
      });
    }
    for (final p in sim.ps) {
      list.add(p.p, () {
        final dir = Offset(cos(p.h), sin(p.h)), side = Offset(-dir.dy, dir.dx);
        for (final s in [-1.0, 1.0]) {
          line3d(canvas, cam, p.p - dir * 1.2, 0.05, p.p - dir * (1.6 + p.v * 0.6) + side * s * 1.0, 0.05, 0.16, const Color(0x99FFFFFF));
        }
        _ring(canvas, cam, p.p, p.human, _kit(p), r: 1.7);
        if (p.boost > 0) _speed(canvas, cam, p.p, dir, 0.8);
        addVehicle3d(m, p.p, p.h, 0.3, VehicleLook(body: _white, accent: _kit(p), kind: VehicleKind.craft, feats: const {'sail', 'riderless'}), time: sim.time);
        // Mürettebat: kamera kıçtan bakıyorsa teknenin önünde, değilse arkasında
        final near = dir.dx * cam.fx + dir.dy * cam.fy > 0;
        if (near) m.flush(canvas);
        _crew(canvas, cam, p, dir, side);
        if (!near) m.flush(canvas);
        if (p.human) _arrow(canvas, cam, p.p, 5.6);
      });
    }
  }

  /// Dümenci kıçta oturup yekeyi tutar, tayfa ıskotayı çeker; dönüşte ikisi de
  /// teknenin dışına sarkar.
  void _crew(Canvas canvas, Cam3D cam, ActP p, Offset dir, Offset side) {
    const k = 1.5;
    final mo = AthleteMotion.of(p)..tick(p.p, look: dir), t = sim.time + p.lane;
    final hike = (mo.turn * 9).clamp(-1.0, 1.0);
    for (final (y, sd, look) in [(-0.8, 0.0, AthleteLook(name: sideFace(p.lane * 5 + 2), kit: Kit.plain(_kit(p)), trousers: const Color(0xFF22304E), longSleeves: true)), (-1.35, 0.2, _look(p, sleeves: true, legs: const Color(0xFF22304E)))].reversed) {
      final helm = sd != 0, q = seated(t, 0.16);
      q
        ..lean = helm ? 0.1 : -0.25 - 0.2 * hike.abs()
        ..bend = -hike * 0.45
        ..feet = [(-0.16, 0.4, 0.07), (0.16, 0.4, 0.07)]
        ..hands = helm ? [(-0.2, 0.3, 0.42), (0.3 + sin(t * 1.4) * 0.05, -0.12, 0.42)] : [(-0.08, 0.42, 0.72 + sin(t * 3) * 0.06), (0.1, 0.46, 0.62 - sin(t * 3) * 0.06)];
      final at = p.p + dir * y - side * (hike * 0.3);
      final a = AthletePainter(canvas, cam, q.build(), look, at, dir, 0.6, k)..paint();
      if (helm) continue;
      // Iskota: tayfanın elinden bumbaya
      final h = a.hand(0), b = p.p - dir * 1.2;
      line3d(canvas, cam, Offset(h.$1, h.$2), h.$3, b, 1.1, 0.06, const Color(0xFFF7F3E8));
    }
  }

  // --------------------------------------------------------------- snowboard
  static final _pines = () {
    final r = Random(5);
    return [
      for (var i = 0; i < 6; i++) Offset(13.5 + (r.nextDouble() - 0.5) * 1.6, 19 + i * 6.5),
      for (var i = 0; i < 6; i++) Offset(26.5 + (r.nextDouble() - 0.5) * 1.6, 5 + i * 6.8),
      for (final p in const [Offset(1, 5), Offset(3.5, 2), Offset(19, 2), Offset(39, 30), Offset(39, 55), Offset(1, 30), Offset(12, 57), Offset(20, 58)]) p,
    ];
  }();

  void _snow(Canvas canvas, Cam3D cam, Mesh3D m, DepthList list) {
    final path = serpentine;
    _band(m, path, -4, path.length + 6, -4.6, 4.6, const Color(0xFFBCD3E8), z: 0.01);
    _band(m, path, -4, path.length + 6, -4.3, 4.3, const Color(0xFFF7FAFD));
    for (var i = 0; i < 9; i++) {
      final a = -3.9 + i * 0.95 + sin(i * 2.1) * 0.2;
      _band(m, path, -2, path.length, a, a + 0.07, const Color(0x44809AB8), z: 0.03, step: 2.4);
    }
    // Rampalar
    for (final x in snowKickers) {
      _band(m, path, x - 2.2, x, -4.2, 4.2, const Color(0xFF9CC4EE), z: 0.04);
      for (final a in [-2.6, 0.0, 2.6]) {
        final (t, _) = path.at(x - 0.4, a);
        final (l, _) = path.at(x - 1.6, a - 0.6);
        final (r, _) = path.at(x - 1.6, a + 0.6);
        m.poly([(t.dx, t.dy, 0.06), (l.dx, l.dy, 0.06), (r.dx, r.dy, 0.06)], const Color(0xFF2F6BD0));
      }
    }
    _finish(canvas, cam, m, list, path, path.length, 4.3);
    m.flush(canvas);
    for (final x in snowKickers) {
      final (a, _) = path.at(x, -4.2);
      final (b, _) = path.at(x, 4.2);
      final (a0, _) = path.at(x - 2.0, -4.2);
      final (b0, _) = path.at(x - 2.0, 4.2);
      list.add((a + b) / 2, () {
        m.poly([(a0.dx, a0.dy, 0.05), (b0.dx, b0.dy, 0.05), (b.dx, b.dy, 0.75), (a.dx, a.dy, 0.75)], const Color(0xDDB9D6F4));
        m.poly([(a.dx, a.dy, 0.0), (b.dx, b.dy, 0.0), (b.dx, b.dy, 0.75), (a.dx, a.dy, 0.75)], const Color(0xFF7FA6CC));
        m.flush(canvas);
      }, bias: 1.2);
    }
    for (final t in _pines) {
      list.add(t, () {
        addTree3d(m, t, 1.0, pine: true, snow: true);
        m.flush(canvas);
      });
    }
    final next = snowGates.where((g) => g.$1 > sim.me.d).firstOrNull;
    for (final (i, g) in snowGates.indexed) {
      final c = i.isEven ? const Color(0xFFE53935) : const Color(0xFF2F6BD0);
      for (final e in [-snowGateHalf, snowGateHalf]) {
        final (q, dir) = path.at(g.$1, g.$2 + e);
        final s = Offset(-dir.dy, dir.dx) * (e > 0 ? 1.0 : -1.0);
        list.add(q, () {
          line3d(canvas, cam, q, 0, q, 3.2, 0.16, c);
          m.poly([(q.dx, q.dy, 3.2), (q.dx + s.dx * 1.1, q.dy + s.dy * 1.1, 2.8), (q.dx, q.dy, 2.3)], g == next ? _gold : c);
          m.flush(canvas);
        });
      }
    }
    for (final p in sim.ps) {
      if (_blocks(cam, p)) continue;
      list.add(p.p, () {
        final dir = Offset(cos(p.h), sin(p.h)), side = Offset(-dir.dy, dir.dx);
        final turn = p.t2 > 0 ? 0.0 : p.u;
        if (p.t2 <= 0 && p.v > 2) {
          for (var i = 0; i < 3; i++) {
            cam.decal(canvas, p.p - dir * (1.0 + i * 0.6) - side * turn * 0.4, () => canvas.drawCircle(Offset.zero, (0.4 + i * 0.14) * groundRes, Paint()..color = const Color(0x55A9C6E2)), z: 0.05);
          }
        }
        _ring(canvas, cam, p.p, p.human, _kit(p), r: 0.8);
        final trick = p.t2 > 0 && p.foot == 1;
        final a = p.h + turn * 0.7 + (trick ? (1 - p.t2 / 0.95) * 2 * pi : 0);
        final f = Offset(cos(a), sin(a));
        final g = _Rig((p.p.dx, p.p.dy, p.z + 0.05), f, roll: turn * 0.35, k: 0.74);
        if (p.boost > 0) _speed(canvas, cam, p.p, dir, p.z + 1.2);
        _rider(canvas, cam, p, g, trick ? 1 : 0.45 + turn.abs() * 0.3, _kit(p), len: 1.45, grab: trick);
      }, bias: p.z > 0.3 ? -1.4 : 0);
    }
  }

  // ---------------------------------------------------------------- tırmanış
  void _climb(Canvas canvas, Cam3D cam, Mesh3D m, DepthList list) {
    const top = climbHolds * climbStep + 5.4, y = 13.4;
    m.box(const Rect.fromLTRB(4.6, 10.5, 35.4, y), 0, top, const Color(0xFF59616E));
    // Paneller
    for (var l = 0; l < 8; l++) {
      final x = 20 + (l - 3.5) * 3.5;
      final p = sim.ps.firstWhere((p) => p.lane == l);
      for (var k = 0; k < 8; k++) {
        final z0 = top * k / 8, z1 = top * (k + 1) / 8;
        final c = Color.lerp(k.isEven ? const Color(0xFFCED6E0) : const Color(0xFFBCC6D2), _kit(p), p.human ? 0.3 : 0.12)!;
        m.poly([(x - 1.7, y, z0 + 0.05), (x + 1.7, y, z0 + 0.05), (x + 1.7, y, z1 - 0.05), (x - 1.7, y, z1 - 0.05)], c);
      }
      // Tepe zili
      m.poly([(x - 0.7, y, top - 0.9), (x + 0.7, y, top - 0.9), (x + 0.7, y, top - 0.2), (x - 0.7, y, top - 0.2)], p.finish != null ? const Color(0xFF3CF07A) : const Color(0xFFE53935));
    }
    for (var i = 0; i < 24; i++) {
      m.ground(Rect.fromLTWH(5 + (i % 12) * 2.5, y + 0.2 + (i ~/ 12) * 1.6, 2.4, 1.5), (i + i ~/ 12).isEven ? const Color(0xFF2F6BD0) : const Color(0xFF285CB4), 0.05);
    }
    // Tutamaklar
    const cols = [Color(0xFFE5484D), Color(0xFF2F8F5B), Color(0xFFFFC53A)];
    for (final p in sim.ps) {
      final x = 20 + (p.lane - 3.5) * 3.5;
      for (var i = 0; i < climbHolds; i++) {
        final h = sim.holds[i], hx = x + (h == 0 ? -0.95 : (h == 1 ? 0.95 : 0)), z = _holdZ(i);
        if (p.human && i == p.n && p.finish == null) {
          final r = 0.72 + 0.12 * sin(sim.time * 9);
          m.poly([for (var k = 0; k < 10; k++) (hx + cos(k * pi / 5) * r, y + 0.01, z + sin(k * pi / 5) * r)], _gold);
        }
        final r = h == 2 ? 0.5 : 0.38;
        m.poly([for (var k = 0; k < 6; k++) (hx + cos(k * pi / 3 + i) * r, y + 0.02, z + sin(k * pi / 3 + i) * r * 0.8)], p.human ? cols[h] : Mesh3D.shade(cols[h], 0.8));
      }
    }
    m.flush(canvas);
    for (final p in sim.ps) {
      final at = Offset(p.p.dx, y + 0.7);
      list.add(at, () {
        final g = _Rig((at.dx, at.dy, p.z + 0.2), const Offset(0, -1));
        // Son iki tutamak ellerin yeri
        _P3 grip(int i, double side) {
          if (i < 0) return (at.dx + side * 0.8, at.dy - 0.2, 0.2 + p.z + 3.4);
          final h = sim.holds[min(i, climbHolds - 1)];
          return (at.dx + (h == 0 ? -0.95 : (h == 1 ? 0.95 : side * 0.3)), at.dy - 0.4, _holdZ(i));
        }

        final last = p.n - 1, left = last >= 0 && sim.holds[last] == 0;
        final hi = grip(last, left ? -1 : 1), lo = grip(last - 1, left ? 1 : -1);
        final slack = p.trip > 0 ? 0.6 : 0.0;
        line3d(canvas, cam, Offset(at.dx, y + 0.1), top - 0.5, at, p.z + 2.2, 0.08, _gold); // emniyet ipi
        final step = p.n.isEven ? 0.5 : -0.1;
        // Yüzü duvara dönük: sağı ekranda sağdadır (s ekseni +x)
        _body(canvas, cam, p, g.at(0, 0, 1.8), g.at(0.1, 0, 3.15), g.at(0, 0, 4.1), [
          (g.at(0, -0.25, 1.8), g.at(0.1, -0.95, 1.5 + step), g.at(0.4, -0.75, 0.4 + step), false),
          (g.at(0, 0.25, 1.8), g.at(0.1, 0.95, 1.9 - step), g.at(0.4, 0.75, 0.8 - step), false),
          (g.at(0.1, -0.4, 3), g.at(0, -1.05, 3.4 - slack), left ? hi : (p.trip > 0 ? g.at(0, -1.5, 2.2) : lo), true),
          (g.at(0.1, 0.4, 3), g.at(0, 1.05, 3.4 - slack), left ? (p.trip > 0 ? g.at(0, 1.5, 2.2) : lo) : hi, true),
        ], front: const (0, -1, 0), face: const (0, -1, 0.35));
      });
    }
  }

  double _holdZ(int i) => (i + 1) * climbStep + 4.2;

  // --------------------------------------------------------- kayakla atlama
  void _jump(Canvas canvas, Cam3D cam, Mesh3D m, DepthList list) {
    const x0 = 3.0, x1 = 37.0, y0 = 3.0;
    // Kule çatıları ve iniş yamacı: uzaktan yakına
    final strips = [for (var i = 0; i < 28; i++) (jumpEdge - i * 1.5, jumpEdge - (i + 1) * 1.5)];
    final far = cam.fy > 0.1; // önden bakınca uzaktaki yukarıdadır
    m.poly([(x0, jumpEdge, 0), (x1, jumpEdge, 0), (x1, jumpEdge, 7.6), (x0, jumpEdge, 7.6)], const Color(0xFF9FB6CC));
    for (final (i, (a, b)) in strips.indexed) {
      final e = max(y0, b);
      m.poly([(x0, a, hillZ(a - 0.001)), (x1, a, hillZ(a - 0.001)), (x1, e, hillZ(e)), (x0, e, hillZ(e))], i.isEven ? const Color(0xFFF3F7FB) : const Color(0xFFE6EEF7));
      for (final x in [if (cam.ground.dx < x0) x0, if (cam.ground.dx > x1) x1]) {
        m.poly([(x, a, 0), (x, e, 0), (x, e, hillZ(e)), (x, a, hillZ(a - 0.001))], const Color(0xFFA9BFD5));
      }
    }
    for (var mt = 80; mt <= 150; mt += 10) {
      final y = jumpEdge - (mt - 60) / 2.6, k = mt == 120;
      m.poly([(x0, y + 0.12, hillZ(y + 0.12) + 0.03), (x1, y + 0.12, hillZ(y + 0.12) + 0.03), (x1, y - 0.12, hillZ(y - 0.12) + 0.03), (x0, y - 0.12, hillZ(y - 0.12) + 0.03)], k ? const Color(0xFFE53935) : const Color(0xFF6F9CCB));
    }
    m.flush(canvas);
    for (var mt = 80; mt <= 150; mt += 10) {
      final p = Offset(far ? 20 : (cam.ground.dx < 20 ? 5 : 35), jumpEdge - (mt - 60) / 2.6), z = hillZ(p.dy) + 0.8;
      actText(canvas, '$mt', cam.at(p, z), max(9.0, cam.scaleAt(p, z) * 1.1), const Color(0xFF2F5E93));
    }
    for (final t in const [Offset(0.5, 12), Offset(0.8, 24), Offset(0.4, 36), Offset(39.4, 10), Offset(39.2, 22), Offset(39.5, 34)]) {
      if ((cam.ground.dx > 45 && t.dx > 20) || (cam.ground.dx < -5 && t.dx < 20)) continue; // yandan bakışta önü kapatır
      list.add(t, () {
        addTree3d(m, t, 1.2, pine: true, snow: true);
        m.flush(canvas);
      });
    }
    for (final p in sim.ps) {
      final x = jumpLanes[p.lane];
      list.add(Offset(x, 52), () {
        // Rampa: yan duvarlar, iz ve kenarlar
        const w = 1.7, n = 8, y1 = 60.0;
        for (final s in cam.ground.dx < x ? [w, -w] : [-w, w]) {
          for (var i = 0; i < n; i++) {
            final a = jumpEdge + (y1 - jumpEdge) * i / n + 0.001, b = jumpEdge + (y1 - jumpEdge) * (i + 1) / n;
            m.poly([(x + s, a, 0), (x + s, b, 0), (x + s, b, hillZ(b) + 0.3), (x + s, a, hillZ(a) + 0.3)], const Color(0xFF6B7788));
          }
        }
        m.poly([(x - w, jumpEdge, 0), (x + w, jumpEdge, 0), (x + w, jumpEdge, 9), (x - w, jumpEdge, 9)], const Color(0xFF7D8A9C));
        for (var i = n - 1; i >= 0; i--) {
          final a = jumpEdge + (y1 - jumpEdge) * i / n + 0.001, b = jumpEdge + (y1 - jumpEdge) * (i + 1) / n;
          m.poly([(x - w, a, hillZ(a)), (x + w, a, hillZ(a)), (x + w, b, hillZ(b)), (x - w, b, hillZ(b))], const Color(0xFFF0F5FA));
          for (final t in [-0.45, 0.35]) {
            m.poly([(x + t, a, hillZ(a) + 0.03), (x + t + 0.12, a, hillZ(a) + 0.03), (x + t + 0.12, b, hillZ(b) + 0.03), (x + t, b, hillZ(b) + 0.03)], const Color(0xFF7FA3C8));
          }
        }
        // Kalkış ucu
        m.poly([(x - w, jumpEdge, 8.4), (x + w, jumpEdge, 8.4), (x + w, jumpEdge, 9.1), (x - w, jumpEdge, 9.1)], const Color(0xFFE53935));
        m.flush(canvas);
      });
      list.add(p.p, () => _jumper(canvas, cam, p), bias: p.p.dy > jumpEdge ? -14 : -2);
    }
  }

  void _jumper(Canvas canvas, Cam3D cam, ActP p) {
    const dir = Offset(0, -1);
    final fly = p.stage == 2, slope = p.stage == 1 || p.stage == 0 ? 0.55 : (p.stage == 3 ? 0.25 : 0.0);
    if (fly) _ring(canvas, cam, p.p, p.human, _kit(p), r: 0.9, z: hillZ(p.p.dy) + 0.05);
    if (p.trip > 0) return _fallen(canvas, cam, p, p.p, p.z, dir);
    final g = _Rig((p.p.dx, p.p.dy, p.z + 0.1), dir, pitch: fly ? -0.12 + p.w * 0.5 : slope);
    final v = fly ? min(1.0, p.t2 * 4) : 0.0;
    for (final s in [-1.0, 1.0]) {
      final a = g.at(-1.7, s * 0.3, 0.05), b = g.at(2.1, s * (0.35 + v * 0.95), 0.15 + v * 0.3);
      line3d(canvas, cam, Offset(a.$1, a.$2), a.$3, Offset(b.$1, b.$2), b.$3, 0.3, p.human ? _gold : _white);
    }
    // Rampada çömelik; havada öne uzanmış; inişte telemark
    final (hf, hz, nf, nz, kf) = fly
        ? (0.35 + v * 0.3, 1.6 - v * 0.2, 0.9 + v * 0.75, 2.8 - v * 0.55, 0.2)
        : (p.stage == 3 ? (-0.1, 1.5, 0.15, 2.8, 0.6) : (-0.5, 1.2, 0.65, 1.85, 0.7));
    final out = p.stage == 3 ? 1.5 : 0.45;
    _body(canvas, cam, p, g.at(hf, 0, hz), g.at(nf, 0, nz), g.at(nf + (nf - hf) * 0.45, 0, nz + 0.75), [
      for (final s in [-1.0, 1.0]) (g.at(hf, s * 0.25, hz), g.at(hf * 0.5 + kf, s * 0.35, hz * 0.55), g.at(p.stage == 3 ? s * 0.5 : 0, s * 0.32, 0.25), false),
      for (final s in [-1.0, 1.0]) (g.at(nf, s * 0.35, nz - 0.1), g.at((nf + hf) / 2, s * (0.6 + out * 0.3), (nz + hz) / 2 + (p.stage == 3 ? 0.5 : 0)), g.at(p.stage == 3 ? nf : hf - 0.3, s * out, p.stage == 3 ? nz : hz + 0.1), true),
    ], front: g.f, look: _look(p, helmet: true, sleeves: true, legs: _dark, gloves: _dark));
  }

  // ------------------------------------------------------------------ kaykay

  /// Kaykaycının yeri: nokta, yükseklik, yüzeyin yana eğimi (0 düz, ±π/2 dik).
  (Offset, double, double) _skatePos(ActP p) {
    if (p.stage == 1) {
      final k = (p.t2 / p.v).clamp(0.0, 1.0), h = 1.0 + (p.w - 1) * 5.5;
      final side = p.foot.toDouble();
      return (Offset(20 + side * (_flat + _r - 0.5 * sin(k * pi)), p.p.dy), _r + 4 * h * k * (1 - k), side * pi / 2);
    }
    final th = acos((1 - min(1.0, p.w)).clamp(-1.0, 1.0)), l = _flat + _r * th;
    final s = p.foot * -cos(pi * p.t1.clamp(0.0, 1.0)) * l, a = max(0.0, s.abs() - _flat) / _r, sg = s < 0 ? -1.0 : 1.0;
    return (Offset(20 + sg * (min(s.abs(), _flat) + sin(a) * _r), p.p.dy), _r * (1 - cos(a)), sg * a);
  }

  void _skate(Canvas canvas, Cam3D cam, Mesh3D m, DepthList list) {
    const y0 = 20.0, y1 = 46.5, n = 9;
    for (final sg in [-1.0, 1.0]) {
      // Dış gövde
      final xo = 20 + sg * (_flat + _r), xe = xo + sg * 2.4;
      m.box(Rect.fromLTRB(min(xo, xe), y0, max(xo, xe), y1), 0, _r, const Color(0xFF3C4350), top: const Color(0xFF8A6238));
      for (var i = 0; i < n; i++) {
        final a = pi / 2 * i / n, b = pi / 2 * (i + 1) / n;
        final xa = 20 + sg * (_flat + sin(a) * _r), xb = 20 + sg * (_flat + sin(b) * _r), za = _r * (1 - cos(a)), zb = _r * (1 - cos(b));
        m.poly([(xa, y0, za), (xb, y0, zb), (xb, y1, zb), (xa, y1, za)], Mesh3D.shade(i.isEven ? const Color(0xFFD9A868) : const Color(0xFFD0A060), sg < 0 ? 1.0 - i * 0.02 : 0.96 - i * 0.045));
        // Ön kesit
        m.poly([(xa, y1, 0), (xb, y1, 0), (xb, y1, zb), (xa, y1, za)], const Color(0xFF2B313C));
      }
    }
    m.ground(const Rect.fromLTRB(20 - _flat, y0, 20 + _flat, y1), const Color(0xFFE0B474), 0.03);
    // POMPA bölgesi: rampanın dibi
    m.ground(const Rect.fromLTRB(20 - 2.4, y0, 20 + 2.4, y1), const Color(0x5538C46A), 0.04);
    for (var l = 0; l < 5; l++) {
      m.ground(Rect.fromLTWH(20 - _flat, 44.6 - l * 5.5, _flat * 2, 0.08), const Color(0x44000000), 0.05);
    }
    m.flush(canvas);
    for (final sg in [-1.0, 1.0]) {
      final x = 20 + sg * (_flat + _r);
      line3d(canvas, cam, Offset(x, y0), _r + 0.05, Offset(x, y1), _r + 0.05, 0.2, const Color(0xFFE8ECF2));
    }
    cam.decal(canvas, const Offset(20, 45.6), () => actText(canvas, 'EMU', Offset.zero, 18, const Color(0x66402010)), z: 0.06);
    for (final p in sim.ps) {
      final (at, z, tilt) = _skatePos(p);
      list.add(Offset(at.dx, p.p.dy), () {
        if (p.trip > 0) return _fallen(canvas, cam, p, at, z, const Offset(0, 1));
        if (p.stage == 0) {
          // Tahta gidiş yönünde, gövde yüzeye dik
          final g = _tilted(at, z, tilt, p.foot.toDouble());
          _rider(canvas, cam, p, g, p.n == 1 ? 0.95 : 0.45, _kit(p), len: 1.25, wheels: true);
        } else {
          // Havada gövde dikleşir, dönüş kendi ekseninde
          final k = (p.t2 / p.v).clamp(0.0, 1.0);
          final lean = tilt * (0.45 + 0.55 * (2 * k - 1).abs());
          final base = _tilted(at, z, lean, p.foot.toDouble());
          final g = _Rig.raw(base.o, base.f, base.s, base.u, p.u);
          _rider(canvas, cam, p, g, 0.95, _kit(p), len: 1.25, wheels: true, grab: p.u > 0.3);
        }
      });
    }
  }

  /// Rampa yüzeyine oturan çerçeve: ileri yön kesit boyunca ([way] ±1 = x yönü).
  _Rig _tilted(Offset at, double z, double tilt, double way) {
    final c = cos(tilt), s = sin(tilt);
    return _Rig.raw((at.dx, at.dy, z), (c * way, 0, s * way), (0, 1, 0), (-s, 0, c), 0);
  }

  // -------------------------------------------------------------------- sörf
  static double surfY(ActP p) => 47 - p.lane * 10.5 + _wy(p.u);
  static double _wy(double u) => 2.4 - 3.8 * u;
  static double _wave(double u) => 4.4 * pow(u, 1.5).toDouble();
  static double _surfX(ActP p) => 20 + ActSim.surfDir(p) * (p.w - 6) * 0.55;

  void _surf(Canvas canvas, Cam3D cam, Mesh3D m, DepthList list) {
    for (var i = 0; i < 60; i++) {
      final x = (i * 71 % 400) / 10, y = (i * 113 % 600) / 10 + sin(sim.time + i) * 0.3;
      m.ground(Rect.fromLTWH(x, y, 1.6, 0.1), const Color(0x44FFFFFF), 0.02);
    }
    m.flush(canvas);
    for (final p in sim.ps) {
      final base = 47 - p.lane * 10.5, dir = ActSim.surfDir(p), x = _surfX(p), foam = x - dir * p.w;
      list.add(Offset(20, base + 2.6), () => _wall(canvas, cam, m, p, base, dir, foam), bias: 3);
      list.add(Offset(x, base + 2.6), () {
        if (p.trip > 0) {
          for (var i = 0; i < 5; i++) {
            final q = Offset(x + cos(i * 2.2) * 1.2, base + 2 + sin(i * 1.7) * 0.5);
            canvas.drawCircle(cam.at(q, 0.6), cam.scaleAt(q) * (0.7 + 0.2 * sin(sim.time * 8 + i)), Paint()..color = const Color(0xDDFFFFFF));
          }
          return _fallen(canvas, cam, p, Offset(x, base + 2.4), 0.3, Offset(dir, 0));
        }
        final at = Offset(x, base + _wy(p.u)), z = _wave(p.u) * _tall(p, x, foam, dir) + p.z;
        // İz
        for (var i = 0; i < 6; i++) {
          final q = Offset(x - dir * (1.0 + i * 0.6), base + _wy(p.u) + i * 0.06), zz = _wave(p.u);
          if (p.z < 0.2) canvas.drawCircle(cam.at(q, zz), cam.scaleAt(q) * (0.42 - i * 0.05), Paint()..color = Color.fromARGB(150 - i * 20, 255, 255, 255));
        }
        final air = p.t2 > 0 ? (1 - p.t2 / 0.7) * 2 * pi : 0.0;
        final climb = (p.v * 0.5).clamp(-0.6, 0.6);
        final a = (dir > 0 ? 0.0 : pi) + air - climb * dir;
        final g = _Rig((at.dx, at.dy, z + 0.12), Offset(cos(a), sin(a)), pitch: -climb * 0.7);
        _rider(canvas, cam, p, g, p.t2 > 0 ? 1 : 0.55, p.human ? _gold : _white, len: 1.9, grab: p.t2 > 0);
      }, bias: 0);
    }
  }

  /// Dalganın o noktadaki boyu: köpükten uzaklaştıkça alçalır.
  double _tall(ActP p, double x, double foam, double dir) => 1 - (((x - foam) * dir).clamp(0.0, 40.0) / 46);

  void _wall(Canvas canvas, Cam3D cam, Mesh3D m, ActP p, double base, double dir, double foam) {
    const n = 26, rows = 6;
    const lo = Color(0xFF12679E), hi = Color(0xFF58C7E0);
    for (var i = 0; i < n; i++) {
      final xa = 40.0 * i / n, xb = 40.0 * (i + 1) / n, mid = (xa + xb) / 2;
      final d = (mid - foam) * dir;
      if (d < -0.6) continue; // köpük tarafı ayrı çizilir
      final ta = _tall(p, xa, foam, dir), tb = _tall(p, xb, foam, dir);
      for (var r = 0; r < rows; r++) {
        final u0 = r / rows, u1 = (r + 1) / rows;
        // Akan şeritler hareketi gösterir
        final stripe = ((mid * dir + p.stride * 1.0) * 0.9 + r * 0.5) % 3 < 0.8 ? 0.16 : 0.0;
        m.poly([(xa, base + _wy(u0), _wave(u0) * ta), (xb, base + _wy(u0), _wave(u0) * tb), (xb, base + _wy(u1), _wave(u1) * tb), (xa, base + _wy(u1), _wave(u1) * ta)],
            Color.lerp(Color.lerp(lo, hi, u1)!, Colors.white, stripe)!);
      }
      // Tepedeki köpük çizgisi ve tüpün dudağı
      m.poly([(xa, base - 1.4, 4.4 * ta), (xb, base - 1.4, 4.4 * tb), (xb, base - 1.6, 4.65 * tb), (xa, base - 1.6, 4.65 * ta)], _white);
      if (d < 3) {
        final k = 1 - max(0.0, d) / 3;
        m.poly([(xa, base - 1.6, 4.6 * ta), (xb, base - 1.6, 4.6 * tb), (xb, base - 1.4 + k * 2.4, 4.7 - k * 0.8), (xa, base - 1.4 + k * 2.4, 4.7 - k * 0.8)], const Color(0xCCBFEAF5));
      }
    }
    // Kırılan köpük
    for (var i = 0; i < 30; i++) {
      final x = foam - dir * (i % 15) * 1.6;
      if (x < 0 || x > 40) continue;
      final z = (i < 15 ? 0.5 : 2.0) + 0.6 * sin(sim.time * 7 + i * 1.9), r = 1.1 + 0.3 * sin(sim.time * 5 + i * 2.7), y = base + (i < 15 ? 2.0 : 0.6);
      m.poly([for (var k = 0; k < 8; k++) (x + cos(k * pi / 4) * r, y, max(0.0, z + sin(k * pi / 4) * r))], i.isEven ? _white : const Color(0xFFDDEFF7));
    }
    m.flush(canvas);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

/// Oyun içi kısa yazı: tamamı sözlükte yoksa kelime kelime çevrilir ('DÜŞTÜ 95 m').
String actMsg(String s) {
  final t = L(s);
  return t != s ? t : s.split(' ').map(L).join(' ');
}

void actText(Canvas canvas, String t, Offset at, double size, Color c, {bool shadow = false}) {
  final tp = TextPainter(
    text: TextSpan(
      text: t,
      style: TextStyle(
        fontFamily: AppFonts.family,
        fontFamilyFallback: AppFonts.fallback,
        fontSize: size,
        fontWeight: FontWeight.w900,
        color: c,
        shadows: shadow ? const [Shadow(color: Color(0xCC000000), offset: Offset(1.5, 1.5))] : null,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
  tp.dispose();
}
