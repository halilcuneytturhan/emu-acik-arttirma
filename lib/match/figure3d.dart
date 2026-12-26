import 'dart:math';
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';

import 'player_look.dart';
import 'view3d.dart';

/// Eklemli insan gövdesi: dövüş için yazıldı, bütün sporlar kullanır.
/// Duruşlar yerel uzayda (x sağ, y öne, z yukarı; metre) eklem listesidir.
typedef V3 = (double, double, double);

V3 vAdd(V3 a, V3 b) => (a.$1 + b.$1, a.$2 + b.$2, a.$3 + b.$3);
V3 vSub(V3 a, V3 b) => (a.$1 - b.$1, a.$2 - b.$2, a.$3 - b.$3);
V3 vMul(V3 a, double k) => (a.$1 * k, a.$2 * k, a.$3 * k);
V3 vMix(V3 a, V3 b, double k) => (a.$1 + (b.$1 - a.$1) * k, a.$2 + (b.$2 - a.$2) * k, a.$3 + (b.$3 - a.$3) * k);
double vDot(V3 a, V3 b) => a.$1 * b.$1 + a.$2 * b.$2 + a.$3 * b.$3;
double vLen(V3 a) => sqrt(vDot(a, a));
double ease01(double x) => x <= 0 ? 0 : (x >= 1 ? 1 : x * x * (3 - 2 * x));

/// İki kemikli uzuv: omuz→el (ya da kalça→ayak) arasında dirseğin/dizin yeri.
(V3, V3) limbIk(V3 a, V3 t, double l1, double l2, V3 pole) {
  var d = vSub(t, a);
  var l = vLen(d);
  final mx = (l1 + l2) * 0.995;
  if (l > mx) {
    d = vMul(d, mx / l);
    t = vAdd(a, d);
    l = mx;
  }
  if (l < 0.06) {
    d = (0, 0, -0.06);
    t = vAdd(a, d);
    l = 0.06;
  }
  final u = vMul(d, 1 / l);
  final x = ((l1 * l1 - l2 * l2 + l * l) / (2 * l)).clamp(-l1, l1).toDouble();
  final h = sqrt(max(0.0, l1 * l1 - x * x));
  var p = vSub(pole, vMul(u, vDot(pole, u)));
  final pl = vLen(p);
  p = pl < 1e-6 ? (1, 0, 0) : vMul(p, 1 / pl);
  return (vAdd(vAdd(a, vMul(u, x)), vMul(p, h)), t);
}

/// Eklem sırası. Sol taraf önce.
abstract final class Joint {
  static const pelvis = 0, chest = 1, neck = 2, head = 3, sh = 4, el = 6, ha = 8, hip = 10, kn = 12, ft = 14, toe = 16, face = 18, chestF = 19, pelvisF = 20;
  static const count = 21;
}

const figureInk = Color(0xFF0B0A0E);

V3 vUnit(V3 a) => vMul(a, 1 / max(1e-6, vLen(a)));

const _arm1 = 0.3, _arm2 = 0.3, _leg1 = 0.45, _leg2 = 0.44;

/// Ayakta kurulan iskelet: kalça, göğüs, omuzlar, sonra uzuvlar.
List<V3> standPose(double px, double py, double pz, double lean, double bend, double twist, double hipTwist, double headF, double headS, double headZ, double headTurn, List<V3> feet, List<V3?> hands, V3 hl, V3 hr, List<V3> knee, List<V3> elbow, int li, [List<V3?>? legs]) {
  final pelvis = (px, py, pz);
  final up = (sin(bend) * cos(lean), sin(lean) * cos(bend), cos(lean) * cos(bend));
  final chest = vAdd(pelvis, vMul(up, 0.44));
  final neck = vAdd(pelvis, vMul(up, 0.56));
  // Kafa gövdeden daha dik durur
  final hUp = (up.$1 * 0.6, up.$2 * 0.55, 1.0);
  final head = vAdd(neck, vAdd(vMul(hUp, headZ / vLen(hUp)), (headS, headF, 0)));
  final ax = (cos(twist), sin(twist), 0.0), hx = (cos(hipTwist), sin(hipTwist), 0.0);
  final fw = (-sin(twist), cos(twist), 0.0), hf = (-sin(hipTwist), cos(hipTwist), 0.0);
  final j = List<V3>.filled(Joint.count, (0, 0, 0));
  j[Joint.pelvis] = pelvis;
  j[Joint.chest] = chest;
  j[Joint.neck] = neck;
  j[Joint.head] = head;
  for (var i = 0; i < 2; i++) {
    final s = i == 0 ? -1.0 : 1.0;
    final sh = vAdd(vAdd(chest, vMul(ax, s * 0.215)), vMul(up, 0.05));
    final g = i == li ? hl : hr;
    final (el, ha) = limbIk(sh, hands[i] ?? vAdd(head, g), _arm1, _arm2, elbow[i]);
    j[Joint.sh + i] = sh;
    j[Joint.el + i] = el;
    j[Joint.ha + i] = ha;
    final hip = vAdd(pelvis, vAdd(vMul(hx, s * 0.105), (0, 0, -0.03)));
    final (kn, ft) = limbIk(hip, legs?[i] ?? feet[i], _leg1, _leg2, knee[i]);
    j[Joint.hip + i] = hip;
    j[Joint.kn + i] = kn;
    j[Joint.ft + i] = ft;
    // Ayak ucu: yerdeyken öne, havadayken bacağın devamında
    final air = ((ft.$3 - 0.12) / 0.3).clamp(0.0, 1.0);
    final sh2 = vSub(ft, kn), sl = max(0.05, vLen(sh2));
    final flat = (s * 0.05 + hf.$1 * 0.1, 0.15, -0.045);
    j[Joint.toe + i] = vAdd(ft, vMix(flat, vAdd(vMul(sh2, 0.12 / sl), (0, 0, 0.05)), air));
  }
  j[Joint.face] = vAdd(head, vMul((sin(headTurn), cos(headTurn), 0.0), 0.2));
  j[Joint.chestF] = vAdd(chest, vMul(fw, 0.2));
  j[Joint.pelvisF] = vAdd(pelvis, vMul(hf, 0.2));
  return j;
}

/// Yerdeki özel duruşlar: gövde noktaları doğrudan verilir.
List<V3> framePose({required V3 pelvis, required V3 chest, required V3 head, required List<V3> feet, required List<V3> hands, required List<V3> knee, required List<V3> elbow, required V3 face, required V3 chestF, required V3 across}) {
  final j = List<V3>.filled(Joint.count, (0, 0, 0));
  final up = vMul(vSub(chest, pelvis), 1 / max(0.05, vLen(vSub(chest, pelvis))));
  j[Joint.pelvis] = pelvis;
  j[Joint.chest] = chest;
  j[Joint.neck] = vAdd(chest, vMul(up, 0.12));
  j[Joint.head] = head;
  for (var i = 0; i < 2; i++) {
    final s = i == 0 ? -1.0 : 1.0;
    final sh = vAdd(chest, vMul(across, s * 0.21)), hip = vAdd(pelvis, vMul(across, s * 0.105));
    final (el, ha) = limbIk(sh, hands[i], _arm1, _arm2, elbow[i]);
    final (kn, ft) = limbIk(hip, feet[i], _leg1, _leg2, knee[i]);
    j[Joint.sh + i] = sh;
    j[Joint.el + i] = el;
    j[Joint.ha + i] = ha;
    j[Joint.hip + i] = hip;
    j[Joint.kn + i] = kn;
    j[Joint.ft + i] = ft;
    final d = vSub(ft, kn);
    j[Joint.toe + i] = vAdd(ft, vMul(d, 0.13 / max(0.05, vLen(d))));
  }
  j[Joint.face] = vAdd(head, vMul(face, 0.2));
  j[Joint.chestF] = vAdd(chest, vMul(chestF, 0.2));
  j[Joint.pelvisF] = vAdd(pelvis, vMul(chestF, 0.2));
  return j;
}

/// Bütün gövdeyi yatırır, döndürür, kaldırır.
List<V3> placePose(List<V3> j, double tilt, double at, double lift, double shiftY, double shiftX, double spin) {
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

/// Eklemleri ekrana çizer. [org] ayak noktası (dünya), [fwd] baktığı yön,
/// [z] zeminin yüksekliği, [k] bir metrenin dünya birimi.
abstract class FigurePainter {
  FigurePainter(this.c, this.cam, this.j, Offset org, Offset fwd, double z, double k) {
    final rx = -fwd.dy, ry = fwd.dx;
    w = [
      for (final p in j) (org.dx + (p.$1 * rx + p.$2 * fwd.dx) * k, org.dy + (p.$1 * ry + p.$2 * fwd.dy) * k, z + p.$3 * k),
    ];
    s = [for (final p in w) cam.at(Offset(p.$1, p.$2), p.$3)];
    u = cam.scaleAt(org, z) * k;
  }

  /// Eklemleri doğrudan dünyada verilmiş gövde; [m] bir metrenin dünya birimi.
  FigurePainter.world(this.c, this.cam, this.w, double m) : j = const [] {
    s = [for (final p in w) cam.at(Offset(p.$1, p.$2), p.$3)];
    final o = w[Joint.pelvis];
    u = cam.scaleAt(Offset(o.$1, o.$2), o.$3) * m;
  }
  final Canvas c;
  final Cam3D cam;
  final List<V3> j;
  late final List<V3> w; // dünya
  late final List<Offset> s; // ekran
  late final double u; // bir metre kaç piksel

  /// Vuruş anında tenin parlaması 0..1.
  double flash = 0, swell = 0, sweat = 0;
  double get line => max(1.0, u * 0.017);

  Offset pt(V3 p) => cam.at(Offset(p.$1, p.$2), p.$3);
  double depthOf(int i) => cam.depthXY(w[i].$1, w[i].$2, w[i].$3);
  Color tone(Color c, double k) => Mesh3D.shade(flash > 0 ? Color.lerp(c, Colors.white, flash * 0.35)! : c, k);

  /// Konik uzuv parçası: iki daire ve arası.
  Path cap(Offset a, Offset b, double ra, double rb) {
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

  final fill = Paint();

  /// Dolgu: ışık sol üstten, alt sağ kenar koyu.
  void seg(Offset a, Offset b, double ra, double rb, Color col) {
    c.drawPath(cap(a, b, ra, rb), fill..color = tone(col, 0.8));
    final o = Offset(-0.22, -0.26);
    c.drawPath(cap(a + o * ra, b + o * rb, ra * 0.74, rb * 0.74), fill..color = tone(col, 1.0));
    c.drawPath(cap(a + o * ra * 1.7, b + o * rb * 1.7, ra * 0.3, rb * 0.3), fill..color = tone(col, 1.13));
  }

  void outline(Offset a, Offset b, double ra, double rb) => c.drawPath(cap(a, b, ra + line, rb + line), fill..color = figureInk);

  /// Çokgenlerin dış zarfı.
  static List<Offset> hull(List<Offset> pts) {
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
  late final V3 _px = vUnit(vSub(w[Joint.hip + 1], w[Joint.hip])), _cx = vUnit(vSub(w[Joint.sh + 1], w[Joint.sh]));
  late final V3 _pf = vUnit(vSub(w[Joint.pelvisF], w[Joint.pelvis])), _cf = vUnit(vSub(w[Joint.chestF], w[Joint.chest]));
  late final double metre = vLen(vSub(w[Joint.chest], w[Joint.pelvis])) / 0.44; // bir metre dünya biriminde

  /// Gövde yüzeyinde nokta: [t] 0 kalça, 1 omuz; [a] 0 ön, ±π/2 yanlar.
  (V3, V3) skinAt(double t, double a) {
    final b = bulk;
    // (t, en, derinlik)
    const prof = [(0.0, 0.158, 0.115), (0.28, 0.142, 0.1), (0.62, 0.178, 0.122), (0.88, 0.205, 0.128), (1.06, 0.165, 0.085)];
    var i = 0;
    while (i < prof.length - 2 && t > prof[i + 1].$1) {
      i++;
    }
    final p = prof[i], q = prof[i + 1], k = ((t - p.$1) / (q.$1 - p.$1)).clamp(0.0, 1.0);
    final hw = (p.$2 + (q.$2 - p.$2) * k) * b * metre, dp = (p.$3 + (q.$3 - p.$3) * k) * (0.5 + b * 0.5) * metre;
    final o = vMix(w[Joint.pelvis], w[Joint.chest], t);
    final ax = vMix(_px, _cx, t.clamp(0.0, 1.0)), f = vMix(_pf, _cf, t.clamp(0.0, 1.0));
    final n = vAdd(vMul(ax, sin(a)), vMul(f, cos(a)));
    return (vAdd(o, vAdd(vMul(ax, sin(a) * hw), vMul(f, cos(a) * dp))), n);
  }

  /// Yüzeydeki çizginin kameraya bakan kısmı.
  void mark(List<(double, double)> pts, double width, Color col, {bool cut = true}) {
    final v = <Offset>[];
    void end() {
      if (v.length > 1) c.drawPoints(PointMode.polygon, v, Paint()..color = col..strokeWidth = max(0.7, width * u)..strokeCap = cut ? StrokeCap.butt : StrokeCap.round);
      v.clear();
    }

    for (final (t, a) in pts) {
      final (p, n) = skinAt(t, a);
      // Yüz kameraya dönük mü?
      if (n.$1 * cam.fx * cam.cosP + n.$2 * cam.fy * cam.cosP - n.$3 * cam.sinP < 0.02) {
        v.add(pt(p));
      } else {
        end();
      }
    }
    end();
  }

  Path torso(double from, double to, {double grow = 0}) {
    final pts = <Offset>[];
    for (final t in [from, (from + to) / 2 - 0.08, (from + to) / 2 + 0.2, to]) {
      for (final (x, y) in _circle) {
        final (p, _) = skinAt(t, atan2(x, y));
        pts.add(pt(p));
      }
    }
    final h = hull(pts);
    if (grow <= 0) return Path()..addPolygon(h, true);
    final mid = h.fold(Offset.zero, (Offset a, b) => a + b) / h.length.toDouble();
    return Path()..addPolygon([for (final p in h) p + (p - mid) / max(1, (p - mid).distance) * grow], true);
  }

  void shade(Path path, Color col) {
    final b = path.getBounds();
    c.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tone(col, 1.1), tone(col, 1.0), tone(col, 0.74)],
          stops: const [0, 0.45, 1],
        ).createShader(b),
    );
  }

  /// Yerdeki gölge: gövdenin altında, yatınca uzar.
  void shadow(double z) {
    Offset g(int i) => cam.at(Offset(w[i].$1, w[i].$2), z);
    final a = g(Joint.head), b = Offset.lerp(g(Joint.ft), g(Joint.ft + 1), 0.5)!, mid = g(Joint.pelvis);
    final high = ((w[Joint.pelvis].$3 - z) / metre - 0.9).clamp(0.0, 1.0);
    final r = u * 0.34 * (1 - high * 0.35);
    c.save();
    c.translate(mid.dx, mid.dy);
    c.scale(1, max(0.24, cam.sinP));
    final p = Paint()..color = Color.fromRGBO(0, 0, 0, 0.3 * (1 - high * 0.5));
    Offset q(Offset o) => Offset(o.dx - mid.dx, (o.dy - mid.dy) / max(0.24, cam.sinP));
    c.drawPath(cap(q(a), q(b), r * 0.8, r * 1.05), p);
    c.drawPath(cap(q(a), q(b), r * 0.5, r * 0.7), p);
    c.restore();
  }

  double get bulk;

  /// Yüzü çizilecek kişinin adı.
  String? get face;

  /// Kafa ölçeği: uzaktan bakılan sporlarda yüz seçilsin diye büyür.
  double get headK => 1;
  void leg(int i);
  void arm(int i);
  void trunk();

  /// Kafanın üstüne binenler (kask, maske, yıpranma); eksen kafanın merkezi.
  void gear(double size, double away, double right) {}
  Color? get helmet => null;
  Color? get swimCap => null;
  Color get capEars => Colors.white;

  void head() {
    final hd = s[Joint.head], nk = s[Joint.neck];
    final up = hd - nk, a = up.distance < 0.5 ? 0.0 : atan2(up.dx, -up.dy);
    final f = vUnit(vSub(w[Joint.face], w[Joint.head]));
    final away = f.$1 * cam.fx * cam.cosP + f.$2 * cam.fy * cam.cosP - f.$3 * cam.sinP;
    // Yüzün ekrandaki yönü, kafanın kendi eksenine göre
    final sx = f.$1 * -cam.fy + f.$2 * cam.fx, sy = -((f.$1 * cam.fx + f.$2 * cam.fy) * cam.sinP + f.$3 * cam.cosP);
    final right = sx * cos(a) + sy * sin(a);
    final size = u * 0.42 * headK;
    c.save();
    c.translate(hd.dx, hd.dy);
    c.rotate(a);
    c.translate(0, -u * 0.17 * (headK - 1));
    paintHead(c, Offset(0, -u * 0.02), size, face, away: away, right: right, helmet: helmet, cap: swimCap, capEars: capEars);
    gear(size, away, right);
    c.restore();
  }

  /// Parçaları uzaktan yakına çizer. [extra]: elde tutulanlar (derinliğiyle).
  void paint({List<(double, void Function())> extra = const [], bool legs = true}) {
    final parts = <(double, void Function())>[
      ((depthOf(Joint.pelvis) + depthOf(Joint.chest)) / 2, trunk),
      (depthOf(Joint.head) - 0.02 * metre, head),
    ];
    for (var i = 0; i < 2; i++) {
      if (legs) parts.add(((depthOf(Joint.hip + i) + depthOf(Joint.kn + i)) / 2 + 0.05 * metre, () => leg(i)));
      parts.add(((depthOf(Joint.sh + i) + depthOf(Joint.el + i) * 2 + depthOf(Joint.ha + i)) / 4 - 0.03 * metre, () => arm(i)));
    }
    parts
      ..addAll(extra)
      ..sort((a, b) => b.$1.compareTo(a.$1));
    for (final (_, f) in parts) {
      f();
    }
  }
}
