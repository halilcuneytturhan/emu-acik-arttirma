import 'dart:math';

import 'package:flutter/material.dart';

import '../app/fonts.dart';
import '../widgets/joy_settings.dart';
import 'figure3d.dart';
import 'kit.dart';
import 'player_look.dart';
import 'view3d.dart';

/// Dövüşün gövdesiyle çizilen sporcu: futbol, basketbol, tenis, atletizm,
/// yüzme, okçuluk ve diğer dallar. Oyun mantığına dokunmaz: duruş, oyuncunun
/// yerinden ve hızından kareler arasında kurulur.

/// Bir metrenin saha birimi: insanlar her sporda aynı boydadır.
const athleteK = 2.75;

/// Forma ve donanım.
class AthleteLook {
  const AthleteLook({
    required this.name,
    required this.kit,
    this.shorts,
    this.socks,
    this.shoes = const Color(0xFF16161B),
    this.gloves,
    this.number,
    this.bare = false,
    this.sleeveless = false,
    this.longSleeves = false,
    this.trousers,
    this.helmet,
    this.cap,
    this.capEars = Colors.white,
    this.bulk = 1,
  });
  final String? name;
  final Kit kit;
  final Color? shorts, socks, gloves, trousers, helmet;

  /// Su topu bonesi ve kulaklıklarının rengi.
  final Color? cap;
  final Color capEars;
  final Color shoes;
  final String? number;

  /// Üstü çıplak (yüzücü), kolsuz (basketbol, atletizm), uzun kollu.
  final bool bare, sleeveless, longSleeves;
  final double bulk;
}

/// Ekranda düz görünüm (2 boyut) için, tek kişiyi hafif yukarıdan gören kamera.
Cam3D flatCam3d(Offset world, Offset at, double u, {bool land = false}) =>
    Cam3D(focus: world, forward: land ? const Offset(-1, 0) : const Offset(0, -1), pitch: 0.62, dist: 400, focal: u * 400, center: at);

/// Oyuncunun kareler arası hafızası: yönü, adımı, sürmekte olan hareketi.
class AthleteMotion {
  static final _all = Expando<AthleteMotion>();
  static AthleteMotion of(Object key) => _all[key] ??= AthleteMotion();

  Offset? _pos;
  double yaw = -pi / 2, phase = 0, speed = 0, time = 0;
  List<V3>? _last;

  /// Son karede çizilen eklemler (dünyada): top gövdeye girmesin diye bakılır.
  List<V3>? world;

  /// Vuruş anında topun değdiği yer.
  V3? mark;

  /// Gövdenin ekseninden (metre) dünyaya ve tersi.
  V3 out(V3 p, Offset at, [double z = 0]) {
    final o = at + (right * p.$1 + fwd * p.$2) * athleteK;
    return (o.dx, o.dy, z + p.$3 * athleteK);
  }

  V3 into(V3 p, Offset at, [double z = 0]) {
    final d = Offset(p.$1, p.$2) - at;
    return ((d.dx * right.dx + d.dy * right.dy) / athleteK, (d.dx * fwd.dx + d.dy * fwd.dy) / athleteK, (p.$3 - z) / athleteK);
  }

  /// Tek seferlik hareket (şut, smaç, servis…): adı ve başından beri geçen süre.
  String act = '';
  double actT = 99;
  double side = 1;
  bool flag = false;
  double turn = 0;

  Offset get fwd => Offset(cos(yaw), sin(yaw));
  Offset get right => Offset(-sin(yaw), cos(yaw));

  void start(String a, [double s = 1]) {
    act = a;
    actT = 0;
    side = s;
  }

  /// [a] hareketi sürüyorsa 0..1, bitmişse -1.
  double at(String a, double seconds) => act == a && actT < seconds ? actT / seconds : -1;

  /// Her karede bir kez: yer (saha birimi) ve durunca bakılacak yön.
  void tick(Offset p, {Offset? look, bool strafe = false, double turnRate = 0.2}) {
    const cap = 3.0;
    final dt = 1 / JoySettings.fps, d = _pos == null ? Offset.zero : p - _pos!;
    _pos = p;
    time += dt;
    actT += dt;
    final jump = d.distance > cap; // ışınlanma: yeni düzen, tekrar başı
    final v = jump ? 0.0 : d.distance / dt / athleteK;
    speed += (v - speed) * CamRig.ease(0.25);
    if (!jump) phase += 2 * pi * min(d.distance / athleteK * 0.62, dt * 3.3);
    final moving = !jump && v > 0.35;
    // Koşarken gittiği yöne, dururken topa/rakibe döner
    final to = moving && !strafe ? d : (look == null || look.distance < 0.05 ? (moving ? d : null) : look);
    if (to != null) {
      final a = atan2(to.dy, to.dx) - yaw, e = atan2(sin(a), cos(a)) * (jump ? 1 : CamRig.ease(turnRate));
      yaw += e;
      turn += (e - turn) * CamRig.ease(0.2);
    }
  }

  /// Yerel eksende hızın yönü yerine: kafayı [to] yönüne çevirir (en çok 70°).
  double headTo(Offset? to) {
    if (to == null || to.distance < 0.05) return 0;
    final a = atan2(to.dy, to.dx) - yaw;
    return atan2(sin(a), cos(a)).clamp(-1.2, 1.2);
  }

  /// Eklemleri önceki kareyle yumuşatır: hiçbir hareket zıplamaz.
  List<V3> ease(List<V3> want, [double rate = 0.45]) {
    final l = _last, e = CamRig.ease(rate);
    return _last = l == null ? want : [for (var i = 0; i < want.length; i++) vMix(l[i], want[i], e)];
  }
}

/// Bir duruş: hazır başlar, spor üstüne kendi hareketini yazar. Metre.
class Pose {
  double px = 0, py = 0, pz = 0.92, lean = 0.05, bend = 0, twist = 0, hipTwist = 0;
  double headF = 0.04, headS = 0, headTurn = 0;
  double lift = 0, tilt = 0, roll = 0, spin = 0, pivot = 0.9;
  List<V3> feet = [(-0.13, 0.02, 0.07), (0.13, 0.02, 0.07)];
  List<V3> hands = [(-0.3, 0.06, 0.92), (0.3, 0.06, 0.92)];
  List<V3> knee = [(-0.2, 1, 0), (0.2, 1, 0)];
  List<V3> elbow = [(-0.5, -0.8, -0.3), (0.5, -0.8, -0.3)];

  void mix(int i, V3 to, double k) => hands[i] = vMix(hands[i], to, k.clamp(0.0, 1.0));
  void step(int i, V3 to, double k) => feet[i] = vMix(feet[i], to, k.clamp(0.0, 1.0));

  /// Ayakta: nefes alır, kolları gevşek.
  static Pose idle(double t) {
    final p = Pose(), b = sin(t * 2.4) * 0.012;
    p.pz += b * 0.4;
    p.hands = [(-0.3, 0.07, 0.93 + b), (0.3, 0.07, 0.93 + b)];
    return p;
  }

  /// Dizler kırık, kollar önde: savunma, karşılama.
  static Pose ready(double t, {double low = 0.12, double wide = 0.26, double reach = 0.34}) {
    final p = Pose(), b = sin(t * 7) * 0.012;
    p
      ..pz = 0.92 - low + b
      ..lean = 0.22 + low
      ..feet = [(-wide, 0.04, 0.07), (wide, 0.04, 0.07)]
      ..knee = [(-0.5, 1, 0), (0.5, 1, 0)]
      ..hands = [(-0.3, reach, 1.02 + b), (0.3, reach, 1.02 + b)];
    return p;
  }

  /// Koşu: ayaklar yere basıp geriden topuk çeker, kollar bacaklara ters.
  /// [v] m/sn; yürüyüşten depara aynı döngü büyür.
  void run(double ph, double v) {
    final k = ease01(v / 1.4), s = ((v - 0.6) / 2.4).clamp(0.0, 1.0);
    if (k <= 0.01) return;
    final amp = (0.17 + 0.25 * s) * k;
    for (var i = 0; i < 2; i++) {
      final a = ph + i * pi, y = sin(a), up = max(0.0, cos(a));
      feet[i] = vMix(feet[i], ((i == 0 ? -1 : 1) * 0.09, y * amp + 0.03, 0.07 + up * (0.12 + 0.27 * s) * (1 - 0.45 * y)), k);
      final h = -y; // kol bacağın tersine
      hands[i] = vMix(hands[i], ((i == 0 ? -1 : 1) * (0.25 - 0.08 * max(0.0, h)), 0.12 + h * (0.2 + 0.14 * s), 1.06 + 0.12 * s + h * (0.1 + 0.1 * s)), k);
      elbow[i] = ((i == 0 ? -1 : 1) * 0.35, -1, -0.35);
    }
    pz += (cos(ph * 2) * 0.028 - 0.03 * s) * k;
    lean += (0.06 + 0.17 * s) * k;
    twist += sin(ph) * 0.24 * k;
    hipTwist -= sin(ph) * 0.12 * k;
  }

  List<V3> build() {
    var j = standPose(px, py, pz, lean, bend, twist, hipTwist, headF, headS, 0.19, headTurn, feet, hands, (0, 0, 0), (0, 0, 0), knee, elbow, 0);
    if (roll != 0) {
      // Yana yatış (+ sağa): ayakların etrafında
      final c = cos(roll), s = sin(roll);
      j = [for (final p in j) (p.$1 * c + p.$3 * s, p.$2, max(0.05, -p.$1 * s + p.$3 * c))];
    }
    return placePose(j, tilt, pivot, lift, 0, 0, spin);
  }
}

/// Çizer. Uzuvlar uzaktayken ucuz (yuvarlak uçlu çizgi), yakında dövüşteki gibi.
class AthletePainter extends FigurePainter {
  AthletePainter(super.c, super.cam, super.j, this.look, super.org, super.fwd, super.z, super.k);

  /// Eklemleri doğrudan dünyada verilmiş gövde (sörf, tırmanış, uçuş).
  AthletePainter.world(super.c, super.cam, super.w, this.look, super.m) : super.world();

  final AthleteLook look;

  @override
  double get bulk => look.bulk * 1.06;
  @override
  String? get face => look.name;
  @override
  double get headK => 1.36;
  @override
  Color? get helmet => look.helmet;
  @override
  Color? get swimCap => look.cap;
  @override
  Color get capEars => look.capEars;
  late final Color skin = faceFor(look.name).look.skinColor;
  bool get _far => u < 78;

  @override
  double get line => max(0.5, u * 0.01);

  void _ln(Offset a, Offset b, double w, Color col) => c.drawLine(a, b, _stroke..color = col..strokeWidth = w);
  static final _stroke = Paint()..strokeCap = StrokeCap.round;

  @override
  void seg(Offset a, Offset b, double ra, double rb, Color col) {
    if (!_far) return super.seg(a, b, ra, rb, col);
    final r = ra + rb;
    // Yuvarlak uzuv: koyudan açığa dört ton, ışık sol üstten
    const o = Offset(-0.075, -0.09);
    _ln(a, b, r, tone(col, 0.66));
    _ln(a + o * r, b + o * r, r * 0.82, tone(col, 0.84));
    _ln(a + o * (r * 1.9), b + o * (r * 1.9), r * 0.58, tone(col, 1.0));
    _ln(a + o * (r * 2.7), b + o * (r * 2.7), r * 0.26, tone(col, 1.14));
  }

  @override
  void outline(Offset a, Offset b, double ra, double rb) {
    if (!_far) return super.outline(a, b, ra, rb);
    _ln(a, b, ra + rb + line * 2, figureInk);
  }

  @override
  void leg(int i) {
    final hip = s[Joint.hip + i], kn = s[Joint.kn + i], ft = s[Joint.ft + i], toe = s[Joint.toe + i];
    final long = look.trousers;
    final r0 = u * 0.1, r1 = u * (long != null ? 0.085 : 0.068), r2 = u * (long != null ? 0.072 : 0.048), foot = u * 0.052;
    outline(hip, kn, r0, r1);
    outline(kn, ft, r1, r2);
    outline(ft, toe, foot, foot * 0.85);
    seg(ft, toe, foot, foot * 0.85, look.bare ? skin : look.shoes);
    seg(kn, ft, r1, r2, long ?? skin);
    final socks = look.socks;
    if (long == null && socks != null) seg(Offset.lerp(kn, ft, 0.3)!, ft, r1 * 0.98, r2 * 1.12, socks);
    seg(hip, kn, r0, r1, long ?? skin);
    if (long != null) return;
    // Şort paçası
    seg(hip, Offset.lerp(hip, kn, look.bare ? 0.18 : 0.56)!, r0 * 1.08, r0 * (look.bare ? 1.0 : 1.14), look.shorts ?? look.kit.secondary);
  }

  @override
  void arm(int i) {
    final sh = s[Joint.sh + i], el = s[Joint.el + i], ha = s[Joint.ha + i];
    final r0 = u * 0.071, r1 = u * 0.054, r2 = u * 0.042, hr = u * (look.gloves != null ? 0.07 : 0.05);
    outline(sh, el, r0, r1);
    outline(el, ha, r1, r2);
    c.drawCircle(ha, hr + line, fill..color = figureInk);
    final cloth = look.kit.primary;
    seg(el, ha, r1, r2, look.longSleeves ? cloth : skin);
    seg(sh, el, r0, r1, look.longSleeves ? cloth : skin);
    if (!look.longSleeves && !look.sleeveless && !look.bare) {
      seg(sh, Offset.lerp(sh, el, 0.62)!, r0 * 1.16, r0 * 1.12, cloth);
    } else if (!look.longSleeves) {
      seg(sh, Offset.lerp(sh, el, 0.15)!, r0 * 1.12, r0 * 1.05, skin); // omuz başı
    }
    final col = look.gloves ?? skin;
    c.drawCircle(ha, hr, fill..color = tone(col, 0.84));
    c.drawCircle(ha + const Offset(-0.16, -0.18) * hr, hr * 0.76, fill..color = tone(col, 1.04));
  }

  @override
  void trunk() {
    final nk = s[Joint.neck], hd = s[Joint.head], ch = s[Joint.chest];
    final nr = u * 0.06;
    c.drawPath(torso(-0.04, 1.06, grow: line), fill..color = figureInk);
    outline(Offset.lerp(ch, nk, 0.6)!, Offset.lerp(nk, hd, 0.5)!, nr * 1.2, nr);
    seg(Offset.lerp(ch, nk, 0.6)!, Offset.lerp(nk, hd, 0.5)!, nr * 1.2, nr, skin);
    final kit = look.kit, body = torso(0.0, 1.06);
    if (look.bare) {
      shade(body, skin);
    } else {
      if (kit.pattern == KitPattern.plain) {
        shade(body, kit.primary);
      } else {
        kit.paintClipped(c, body, body.getBounds());
      }
      // Yaka
      mark([for (var i = 0; i <= 6; i++) (1.02 - 0.05 * sin(pi * i / 6), -0.7 + i * 1.4 / 6)], 0.024, kit.secondary);
    }
    final dark = look.bare ? tone(skin, 0.66).withValues(alpha: 0.7) : const Color(0x30000000);
    if (u > 60) {
      mark(const [(0.95, pi), (0.6, pi), (0.2, pi)], 0.014, dark);
      if (look.bare) {
        for (final a in const [-1.0, 0.08]) {
          mark([for (var i = 0; i <= 6; i++) (0.72 - 0.06 * sin(pi * i / 6), a + i * 0.92 / 6)], 0.013, dark);
        }
      }
    }
    // Şortun beli
    shade(torso(-0.08, 0.13, grow: u * 0.008), look.trousers ?? look.shorts ?? kit.secondary);
    final n = look.number;
    if (n != null && u > 13) {
      _number(n, 0);
      _number(n, pi);
    }
  }

  static final _numbers = <String, TextPainter>{};

  /// Göğüste küçük, sırtta büyük numara; gövdeyle eğilir, yana dönünce daralır.
  void _number(String n, double side) {
    final (p, nn) = skinAt(0.62, side);
    final face = -(nn.$1 * cam.fx * cam.cosP + nn.$2 * cam.fy * cam.cosP - nn.$3 * cam.sinP);
    if (face < 0.28) return;
    final (q, _) = skinAt(0.62, side + 0.5);
    final (r, _) = skinAt(0.62, side - 0.5);
    final d = pt(q) - pt(r), at = pt(p), w = d.distance;
    if (w < 1) return;
    final up = s[Joint.neck] - s[Joint.pelvis];
    if (up.distance < u * 0.2) return;
    final t = _numbers.putIfAbsent('$n${look.kit.number.toARGB32()}', () {
      if (_numbers.length > 200) _numbers.clear();
      return TextPainter(
        text: TextSpan(text: n, style: TextStyle(fontFamily: AppFonts.family, fontSize: 40, fontWeight: FontWeight.w900, height: 1, color: look.kit.number)),
        textDirection: TextDirection.ltr,
      )..layout();
    });
    final h = u * (side == 0 ? 0.2 : 0.29) / 40;
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(atan2(up.dx, -up.dy));
    c.scale(h * min(1.0, face * 1.15), h);
    t.paint(c, Offset(-t.width / 2, -t.height / 2));
    c.restore();
  }

  /// Bu elin dünyadaki yeri.
  V3 hand(int i) => w[Joint.ha + i];

  /// Yerdeki gölge.
  void ground([double z = 0]) => shadow(z);
}

/// Kontrol edilen sporcunun başındaki altın ok.
void athleteArrow(Canvas canvas, Offset top, double u) {
  final a = top, w = max(5.0, u * 0.13);
  final p = Path()..addPolygon([a, a + Offset(-w, -w * 1.35), a + Offset(w, -w * 1.35)], true);
  canvas.drawPath(p, Paint()..color = const Color(0xFFFFE15A));
  canvas.drawPath(p, Paint()..color = const Color(0xFF15110A)..style = PaintingStyle.stroke..strokeWidth = 1.2);
}

/// Yerde ince seçim halkası (perspektifle yatar).
void athleteRing(Canvas canvas, Cam3D cam, Offset p, Color col, {double r = 1.05, double z = 0.03}) => cam.decal(canvas, p, () {
  canvas.drawCircle(Offset.zero, r * groundRes, Paint()..color = col.withValues(alpha: 0.18));
  canvas.drawCircle(Offset.zero, r * groundRes, Paint()..color = col..style = PaintingStyle.stroke..strokeWidth = groundRes * 0.13);
}, z: z);

/// Darbe: beyaz parlama ve dışa açılan çizgiler (dövüştekinin aynısı). [t] 0..1.
void hitBurst(Canvas canvas, Offset at, double t, double r) {
  if (t < 0 || t > 0.8 || !JoySettings.effects) return;
  final f = 1 - t / 0.8;
  canvas.drawCircle(at, r * (0.5 + t), Paint()..color = Color.fromRGBO(255, 250, 230, 0.5 * f * f));
  final p = Paint()
    ..color = Color.fromRGBO(255, 246, 214, 0.9 * f)
    ..strokeWidth = max(1.1, r * 0.07)
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < 7; i++) {
    final d = Offset(cos(i * 2.4 + 0.4), sin(i * 2.4 + 0.4));
    canvas.drawLine(at + d * r * (0.7 + t * 1.4), at + d * r * (1.0 + t * (i.isEven ? 2.4 : 1.8)), p);
  }
}

/// Salon sporlarında tavandan inen spot huzmeleri.
void spotBeams(Canvas canvas, Size size, Cam3D cam, Offset mid) {
  if (!JoySettings.effects) return;
  final top = cam.at(mid);
  for (final dx in const [-0.34, 0.34]) {
    final x = size.width * (0.5 + dx), w = size.shortestSide * 0.5;
    canvas.drawPath(
      Path()..addPolygon([Offset(x - 6, 0), Offset(x + 6, 0), Offset(top.dx + w, top.dy), Offset(top.dx - w, top.dy)], true),
      Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x20FFF4D0), Color(0x00FFF4D0)]).createShader(Rect.fromLTRB(0, 0, size.width, max(1, top.dy))),
    );
  }
}

/// Takım elbiseli hakem, antrenör, jüri.
AthleteLook officialLook(String name, {Color jacket = const Color(0xFF1A2A4A), Color legs = const Color(0xFF16181F)}) =>
    AthleteLook(name: name, kit: Kit.plain(jacket).copyWith(secondary: Colors.white), trousers: legs, longSleeves: true);

/// Oturan kişi: [seat] oturulan yerin yüksekliği (metre), eller dizde.
Pose seated(double t, double seat) => Pose()
  ..pz = seat + 0.1
  ..py = -0.1
  ..lean = 0.06 + sin(t * 1.3) * 0.015
  ..feet = [(-0.16, 0.36, seat - 0.4), (0.16, 0.36, seat - 0.4)]
  ..hands = [(-0.17, 0.26, seat + 0.2), (0.17, 0.26, seat + 0.2)];

// ----------------------------------------------------------------- top teması

/// Topun ekrandaki son yeri; yalnız çekim aracı (tool/shots) okur.
Offset? ballSeen;

/// Gövdenin topa kapalı parçaları: (uç, uç, yarıçap metre).
const _solid = [(Joint.pelvis, Joint.chest, 0.17), (Joint.neck, Joint.head, 0.2), (Joint.hip, Joint.kn, 0.09), (Joint.hip + 1, Joint.kn + 1, 0.09), (Joint.kn, Joint.ft, 0.065), (Joint.kn + 1, Joint.ft + 1, 0.065), (Joint.ft, Joint.toe, 0.055), (Joint.ft + 1, Joint.toe + 1, 0.055)];

V3 _near(V3 p, V3 a, V3 b) {
  final d = vSub(b, a), l = vDot(d, d);
  return l < 1e-6 ? a : vAdd(a, vMul(d, (vDot(vSub(p, a), d) / l).clamp(0.0, 1.0)));
}

/// Topu gövdenin dışına iter: [w] eklemler, [m] onların birimiyle bir metre,
/// [r] topun yarıçapı (aynı birim). [flat] yerdeki topu yalnız yanlara iter.
V3 clearBall(V3 ball, double r, List<V3> w, double m, {bool flat = false}) {
  for (var pass = 0; pass < 3; pass++) {
    for (final (a, b, br) in _solid) {
      final q = _near(ball, w[a], w[b]), need = r + br * m;
      var d = vSub(ball, q);
      if (vLen(d) >= need) continue;
      if (flat) {
        final h = sqrt(max(0.0, need * need - d.$3 * d.$3));
        d = (d.$1, d.$2, 0);
        final l = vLen(d);
        if (l < 1e-4) {
          final f = vSub(w[Joint.pelvisF], w[Joint.pelvis]);
          d = (f.$1, f.$2, 0);
        }
        ball = vAdd((q.$1, q.$2, ball.$3), vMul(vUnit(d), h));
      } else {
        ball = vAdd(q, vMul(vLen(d) < 1e-4 ? (0, 0, 1) : vUnit(d), need));
      }
    }
  }
  return ball;
}

/// Yerdeki topa giren ayağı topun yüzeyinde durdurur (yerel eksen, metre).
void feetOff(List<V3> j, V3 ball, double r) {
  for (var i = 0; i < 2; i++) {
    final ft = j[Joint.ft + i], toe = j[Joint.toe + i];
    var push = 0.0;
    var dir = (0.0, -1.0, 0.0);
    for (final p in [_near(ball, ft, toe), _near(ball, j[Joint.kn + i], ft)]) {
      final d = vSub(p, ball), need = r + 0.06;
      if (vLen(d) >= need) continue;
      // Ayak geldiği yana, geriye çekilir
      final h = vUnit((d.$1, min(d.$2, -0.04), 0)), k = sqrt(max(0.0, need * need - d.$3 * d.$3)), along = d.$1 * h.$1 + d.$2 * h.$2;
      if (k - along > push) {
        push = k - along;
        dir = h;
      }
    }
    if (push <= 0) continue;
    final to = vAdd(ft, vMul(dir, push)), pole = vSub(j[Joint.kn + i], vMul(vAdd(j[Joint.hip + i], ft), 0.5));
    final (kn, f2) = limbIk(j[Joint.hip + i], to, 0.45, 0.44, vAdd(pole, (0, 0.02, 0)));
    j[Joint.kn + i] = kn;
    j[Joint.toe + i] = vAdd(f2, vSub(toe, ft));
    j[Joint.ft + i] = f2;
  }
}

/// [i] elini topun [dir] yanına koyar: avuç yüzeye değer, içine girmez.
void palm(List<V3> j, int i, V3 ball, double r, V3 dir) {
  final sh = j[Joint.sh + i], pole = vSub(j[Joint.el + i], vMul(vAdd(sh, j[Joint.ha + i]), 0.5));
  final (el, ha) = limbIk(sh, vAdd(ball, vMul(vUnit(dir), r + 0.045)), 0.3, 0.3, vAdd(pole, ((i == 0 ? -1 : 1) * 0.02, -0.02, -0.02)));
  j[Joint.el + i] = el;
  j[Joint.ha + i] = ha;
}

/// Topu iki elle yanlarından tutar; top gövdeye girmez.
V3 holdBoth(List<V3> j, V3 ball, double r) {
  final b = clearBall(ball, r, j, 1);
  palm(j, 0, b, r, const (-1, -0.35, -0.25));
  palm(j, 1, b, r, const (1, -0.35, -0.25));
  return b;
}
