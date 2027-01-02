import 'dart:math';

import 'package:flutter/material.dart';

import '../app/fonts.dart';
import '../widgets/joy_settings.dart';
import 'mac_cizim.dart';
import 'athlete3d.dart';
import 'figure3d.dart';
import 'kit.dart';
import 'models3d.dart';
import 'player_look.dart';
import 'view3d.dart';

/// Saha kenarı ayrıntıları: yedek kulübesi, hakem masası, kameraman, top
/// toplayıcı, malzeme arabası, çadır… Hepsi yalnız görüntüdür: kuralları,
/// çarpışmayı ve çevrimiçi mesajları etkilemez. "Efektler" kapalıysa çizilmez.
enum SideScene { basket, tennis, volley, tableTennis, pool, sea, track, velo, ski, skating, animals, sky, archery, curling, weights, gym, sail, skatepark, surf, climb, horse, multi, snow, jump }

const _dark = Color(0xFF1B1D24), _steel = Color(0xFFB9C0CA), _wood = Color(0xFF8A6238), _white = Color(0xFFF4F4F1);
const _red = Color(0xFFD7262E), _blue = Color(0xFF2463C4), _gold = Color(0xFFFFC53A), _green = Color(0xFF2F8F5B), _navy = Color(0xFF22304E);

/// Çim dokusu: tek yolda toplanmış ince otlar (kare başına ucuz), istenirse
/// tek tük papatyalar. [r] çizim birimindedir, [s] saha biriminin boyu.
void turf(Canvas canvas, Rect r, double s, {int n = 420, bool flowers = false}) {
  final a = Path(), b = Path(), f = Path();
  for (var i = 0; i < n; i++) {
    final p = Offset(r.left + (i * 0.61803 % 1) * r.width, r.top + (i * 0.38197 * 7.31 % 1) * r.height);
    (i.isEven ? a : b)
      ..moveTo(p.dx, p.dy)
      ..relativeLineTo(s * 0.09 * (i % 3 - 1), -s * 0.42);
    if (flowers && i % 13 == 0) f.addOval(Rect.fromCircle(center: p, radius: s * 0.13));
  }
  final pen = Paint()..style = PaintingStyle.stroke..strokeWidth = max(1.0, s * 0.07);
  if (!cimSer(canvas, r, s)) canvas
    ..drawPath(a, pen..color = const Color(0x552B6B34))
    ..drawPath(b, pen..color = const Color(0x4478C06A));
  if (flowers) canvas.drawPath(f, Paint()..color = const Color(0xE6FFFFFF));
}

class Sideline3d {
  Sideline3d(this.canvas, this.cam, this.list, {required this.time, required this.c0, required this.c1, this.excite = false, this.wind = 0.6}) : _m = Mesh3D(cam);
  final Canvas canvas;
  final Cam3D cam;
  final DepthList list;
  final double time, wind;
  final Color c0, c1;

  /// Sayı/gol anı: kenardakiler ellerini kaldırır.
  final bool excite;
  final Mesh3D _m;

  /// Dönen kamerada (ring, pist) sabit kenar kuralı yerine derinliğe bakılır.
  bool _all = false;

  /// Yandan bakışta (yatay) kameranın önünde kalan kenar boş bırakılır.
  bool _hidden(Offset p) => _all ? cam.depth(p) < 4 : (cam.fx < -0.5 && p.dx > 36) || (cam.fx > 0.5 && p.dx < 4) || cam.depth(p) < 6;

  void _add(Offset p, void Function() draw, {double bias = 0}) {
    if (!_hidden(p)) list.add(p, draw, bias: bias);
  }

  void _solid(Offset p, void Function(Mesh3D m) build, {double bias = 0}) => _add(p, () {
    build(_m);
    _m.flush(canvas);
  }, bias: bias);

  Rect _r(Offset c, double w, double h) => Rect.fromCenter(center: c, width: w, height: h);

  void _shade(Offset p, double w, double h) => _m.ground(_r(p + const Offset(0.15, 0.15), w, h), const Color(0x33000000), 0.03);

  // ----------------------------------------------------------------- insanlar
  /// Ayakta (ya da [sit] ile oturan) kişi, sporcularla aynı gövdeyle; sahaya
  /// ([face]) bakar. [arm]: 0 yanda, 1 yukarıda, 2 önde. [seat] oturulan yer.
  void body(Offset p, Color shirt, {double h = 0.8, double z = 0, int arm = 0, bool sit = false, double seat = 0.7, Color legs = _dark, int look = 0, Color? cap, Offset face = const Offset(20, 30)}) {
    // Ekran dışındaki kişi kurulmaz
    final view = _view ??= canvas.getLocalClipBounds(), mid = cam.at(p, z + 2);
    if (!view.inflate(cam.scaleAt(p, z) * 3.5).contains(mid)) return;
    final k = 2.95 * h, t = time + look * 1.9 + p.dx, to = face - p;
    final q = sit ? seated(t, max(0.12, seat / k)) : Pose.idle(t);
    if (sit) q.feet = [for (final f in q.feet) (f.$1, f.$2, z > 0 ? f.$3 : max(0.07, f.$3))];
    switch (arm) {
      case 1:
        q.hands = [(-0.34, 0.12, q.pz + 1.02 + sin(t * 9) * 0.05), (0.34, 0.12, q.pz + 1.02 + sin(t * 9 + 1) * 0.05)];
        q.elbow = [(-1, 0.1, 0), (1, 0.1, 0)];
      case 2:
        q.hands = [(-0.12, 0.34, q.pz + 0.42), (0.12, 0.34, q.pz + 0.42)];
    }
    final dir = to.distance < 1 ? const Offset(0, 1) : to / to.distance;
    final a = AthletePainter(canvas, cam, q.build(), AthleteLook(name: sideFace(look * 5 + p.dx.round()), kit: _kits[shirt.toARGB32()] ??= Kit.plain(shirt), trousers: legs, longSleeves: look.isEven), p, dir, z, k);
    if (z == 0) a.ground();
    a.paint();
    if (cap == null) return;
    final hd = a.s[Joint.head], r = a.u * 0.2, c = hd - Offset(0, a.u * 0.17);
    canvas
      ..drawArc(Rect.fromCenter(center: c, width: r * 2.3, height: r * 2), pi, pi, true, Paint()..color = figureInk)
      ..drawArc(Rect.fromCenter(center: c, width: r * 2.1, height: r * 1.75), pi, pi, true, Paint()..color = cap)
      ..drawRect(Rect.fromCenter(center: c, width: r * 2.4, height: max(1.0, r * 0.22)), Paint()..color = Mesh3D.shade(cap, 0.7));
  }

  Rect? _view;
  static final _kits = <int, Kit>{};

  void person(Offset p, Color shirt, {double h = 0.8, int arm = 0, bool sit = false, Color legs = _dark, int look = 0, Color? cap, bool cheers = false}) =>
      _add(p, () => body(p, shirt, h: h, arm: cheers && excite && (time * 4 + look).floor().isEven ? 1 : arm, sit: sit, legs: legs, look: look, cap: cap));

  /// Sıra: arkalıklı bank, üstünde oturan [n] yedek ve başında antrenör.
  void bench(Offset c, Color kit, {int n = 4, bool coach = true, bool roof = false}) {
    final l = n * 1.55 + 0.6, side = c.dx < 20 ? -1.0 : 1.0;
    _add(c, () {
      _shade(c, 1.4, l);
      _m
        ..box(_r(c, 0.9, l), 0.5, 0.7, _steel)
        ..box(_r(c + Offset(side * 0.55, 0), 0.16, l), 0.5, roof ? 3.3 : 1.7, kit)
        ..flush(canvas);
      for (var i = 0; i < n; i++) {
        body(c + Offset(0, -l / 2 + 1.0 + i * 1.55), Mesh3D.shade(kit, i.isEven ? 0.9 : 1.05), h: 0.72, sit: true, legs: Mesh3D.shade(kit, 0.45), look: i + (side > 0 ? 2 : 0), arm: excite && (time * 4 + i).floor().isEven ? 1 : 0);
      }
      if (roof) {
        _m
          ..poly([(c.dx + side * 0.6, c.dy - l / 2, 3.3), (c.dx + side * 0.6, c.dy + l / 2, 3.3), (c.dx - side * 0.7, c.dy + l / 2, 3.6), (c.dx - side * 0.7, c.dy - l / 2, 3.6)], const Color(0x88CFE4F5))
          ..flush(canvas);
      }
    });
    cooler(c + Offset(0, l / 2 + 0.8), kit);
    if (coach) {
      final p = c + Offset(-side * 0.9, sin(time * 0.5 + c.dy) * l * 0.3);
      person(p, _dark, look: c.dy.round(), arm: 2, legs: const Color(0xFF2C2F38), cheers: true, h: 0.82);
    }
  }

  /// Üç kişilik görevli masası: ekranlar, isimlikler, örtü.
  void desk(Offset c, {double len = 7, Color cloth = _navy, bool flat = false}) => _add(c, () {
    final w = flat ? len : 1.2, h = flat ? 1.2 : len, away = flat ? Offset(0, c.dy > 40 ? 1.0 : -1.0) : Offset(c.dx < 20 ? -1.0 : 1.0, 0);
    for (var i = 0; i < 3; i++) {
      final a = (i - 1) * len * 0.3;
      body(c + away + (flat ? Offset(a, 0) : Offset(0, a)), const [_white, Color(0xFF2E4A7A), Color(0xFF6E2A3A)][i], h: 0.75, sit: true, look: i + 1);
    }
    _shade(c, w, h);
    _m.box(_r(c, w, h), 0, 1.25, cloth, top: Mesh3D.shade(cloth, 1.25));
    _m.box(_r(c, w + 0.06, h + 0.06), 0.95, 1.1, _gold);
    for (var i = 0; i < 3; i++) {
      final a = (i - 1) * len * 0.3 + 0.5;
      _m.box(_r(c + (flat ? Offset(a, 0) : Offset(0, a)), flat ? 0.9 : 0.12, flat ? 0.12 : 0.9), 1.25, 1.85, _dark, top: const Color(0xFF6FD3FF));
    }
    _m.flush(canvas);
  });

  /// Yayın kamerası: üç ayak, gövde, vizör ışığı; başında kameraman.
  void camera(Offset p, {int look = 0}) {
    final d = Offset(p.dx < 20 ? 1 : -1, 0) * (p.dy < 0 || p.dy > 60 ? 0 : 1);
    person(p - (d == Offset.zero ? Offset(0, p.dy < 0 ? -0.7 : 0.7) : d * 0.9), const Color(0xFF3A4152), look: look, arm: 2, cap: _dark, h: 0.76);
    _add(p, () {
      for (final o in const [Offset(-0.5, 0.3), Offset(0.5, 0.3), Offset(0, -0.5)]) {
        line3d(canvas, cam, p + o, 0, p, 1.7, 0.09, _dark);
      }
      final t = d == Offset.zero ? Offset(0, p.dy < 0 ? 1 : -1) : d;
      _m
        ..box(_r(p, 0.75, 0.75), 1.7, 2.35, const Color(0xFF2B2F3A))
        ..box(_r(p + t * 0.55, 0.42, 0.42), 1.82, 2.2, const Color(0xFF11131A), top: const Color(0xFF48506A))
        ..flush(canvas);
      if (sin(time * 5 + look) > 0) canvas.drawCircle(cam.at(p, 2.5), max(1.0, cam.scaleAt(p, 2.5) * 0.1), Paint()..color = _red);
    }, bias: -0.1);
  }

  /// Yere oturmuş fotoğrafçı; sayı anında flaş patlar.
  void photographer(Offset p, int i) => _add(p, () {
    body(p, i.isEven ? const Color(0xFFE07B1A) : const Color(0xFF3D8B4B), h: 0.7, sit: true, seat: 0.3, arm: 2, look: i);
    final at = cam.at(p, 1.15), u = cam.scaleAt(p, 1.15);
    canvas.drawRect(Rect.fromCenter(center: at, width: u * 0.55, height: u * 0.36), Paint()..color = _dark);
    canvas.drawCircle(at, u * 0.13, Paint()..color = const Color(0xFF7FD3FF));
    if (excite && sin(time * 9 + i * 2.3) > 0.8) {
      canvas.drawCircle(at, u * 1.4, Paint()..color = const Color(0x66FFFFFF));
      canvas.drawCircle(at, u * 0.45, Paint()..color = Colors.white);
    }
  });

  // --------------------------------------------------------------- malzemeler
  void cooler(Offset p, Color c) => _solid(p, (m) {
    _shade(p, 1.0, 0.8);
    m
      ..box(_r(p, 0.95, 0.7), 0, 0.6, c, top: _white)
      ..box(_r(p + const Offset(-0.25, 0), 0.16, 0.16), 0.6, 0.95, const Color(0xFF6FD3FF))
      ..box(_r(p + const Offset(0.1, 0), 0.16, 0.16), 0.6, 0.95, const Color(0xFFFFB13A))
      ..box(_r(p + const Offset(0.35, 0.05), 0.16, 0.16), 0.6, 0.9, const Color(0xFF6FD3FF));
  });

  /// Şemsiyeli dinlenme köşesi: sandalye, havlu, çanta.
  void parasol(Offset p, Color c, {bool chair = true}) => _add(p, () {
    _shade(p, 2.6, 2.6);
    if (chair) {
      _m
        ..box(_r(p + const Offset(0, 0.3), 1.0, 1.0), 0.5, 0.65, _white)
        ..box(_r(p + const Offset(0, -0.2), 1.0, 0.14), 0.65, 1.6, _white)
        ..box(_r(p + const Offset(0.1, -0.12), 0.6, 0.18), 1.0, 1.66, c)
        ..box(_r(p + const Offset(1.0, 0.6), 0.9, 0.45), 0, 0.5, Mesh3D.shade(c, 0.7), top: c)
        ..flush(canvas);
    }
    line3d(canvas, cam, p, 0, p, 3.5, 0.12, _steel);
    final sway = Offset(sin(time * 1.3 + p.dy) * 0.05, 0);
    const n = 8, r = 1.75;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * pi / n, b = (i + 1) * 2 * pi / n;
      final q = p + Offset(cos(a), sin(a)) * r + sway, w = p + Offset(cos(b), sin(b)) * r + sway;
      _m.poly([(q.dx, q.dy, 2.95), (w.dx, w.dy, 2.95), (p.dx + sway.dx, p.dy, 3.75)], i.isEven ? c : _white);
    }
    _m.flush(canvas);
  });

  /// Top arabası / top sepeti.
  void ballCart(Offset p, Color ball, {int n = 9, double r = 0.3}) => _add(p, () {
    _shade(p, 1.8, 1.2);
    _m
      ..box(_r(p, 1.7, 1.1), 0.25, 0.8, const Color(0xFF3A4152), top: _dark)
      ..flush(canvas);
    for (var i = 0; i < n; i++) {
      final q = p + Offset(((i % 3) - 1) * 0.5, (i ~/ 3 % 3 - 1) * 0.3), z = 1.0 + (i ~/ 5) * 0.28;
      final at = cam.at(q, z), u = cam.scaleAt(q, z) * r;
      canvas.drawCircle(at, u * 1.12, Paint()..color = Mesh3D.shade(ball, 0.45));
      canvas.drawCircle(at, u, Paint()..color = ball);
      canvas.drawCircle(at - Offset(u * 0.3, u * 0.35), u * 0.3, Paint()..color = const Color(0x77FFFFFF));
    }
  });

  /// Rüzgârda dalgalanan bayrak.
  void flag(Offset p, Color a, Color b, {double h = 4.4, double w = 2.0}) => _add(p, () {
    line3d(canvas, cam, p, 0, p, h, 0.13, _steel);
    final u = cam.scaleAt(p, h), t = cam.at(p, h), dir = wind >= 0 ? 1.0 : -1.0, k = 0.45 + min(1.0, wind.abs()) * 0.55;
    Offset pt(double f, double y) => t + Offset(dir * f * w * k, y + (1 - k) * f * 0.9 + sin(time * (3 + wind.abs() * 3) - f * 4 + p.dy) * 0.16 * f) * u;
    for (var i = 0; i < 5; i++) {
      final f = i / 5, g = (i + 1) / 5;
      for (final (y, c) in [(0.05, a), (0.6, b)]) {
        canvas.drawPath(Path()..addPolygon([pt(f, y), pt(g, y), pt(g, y + 0.56), pt(f, y + 0.56)], true), Paint()..color = i.isEven ? c : Mesh3D.shade(c, 0.88));
      }
    }
  });

  void cone(Offset p, [Color c = const Color(0xFFFF7A1A)]) => _solid(p, (m) {
    m.box(_r(p, 0.75, 0.75), 0, 0.1, Mesh3D.shade(c, 0.7));
    void ring(double r0, double z0, double r1, double z1, Color k) => m.hexa(
      [(p.dx - r0, p.dy - r0, z0), (p.dx + r0, p.dy - r0, z0), (p.dx + r0, p.dy + r0, z0), (p.dx - r0, p.dy + r0, z0)],
      [(p.dx - r1, p.dy - r1, z1), (p.dx + r1, p.dy - r1, z1), (p.dx + r1, p.dy + r1, z1), (p.dx - r1, p.dy + r1, z1)],
      k,
    );
    ring(0.28, 0.1, 0.18, 0.45, c);
    ring(0.18, 0.45, 0.12, 0.68, _white);
    ring(0.12, 0.68, 0.04, 0.95, c);
  });

  void flowers(Offset p, {double w = 3, bool side = false}) => _add(p, () {
    final bw = side ? 0.9 : w, bh = side ? w : 0.9;
    _shade(p, bw, bh);
    _m
      ..box(_r(p, bw, bh), 0, 0.55, _wood, top: const Color(0xFF2F6E35))
      ..flush(canvas);
    for (var i = 0; i < 9; i++) {
      final f = (i + 0.5) / 9 - 0.5, o = (i % 3 - 1) * 0.22, q = p + (side ? Offset(o, f * w) : Offset(f * w, o));
      final at = cam.at(q, 0.85 + (i % 2) * 0.15), u = cam.scaleAt(q) * 0.24;
      canvas.drawLine(cam.at(q, 0.5), at, Paint()..color = const Color(0xFF3F9A45)..strokeWidth = max(0.8, u * 0.4));
      canvas.drawCircle(at, u, Paint()..color = const [_red, _gold, Color(0xFFF08AC0), _white][i % 4]);
      canvas.drawCircle(at, u * 0.4, Paint()..color = i % 4 == 1 ? _wood : _gold);
    }
  });

  void tree(Offset p, {double s = 1.2, bool pine = false, bool snow = false}) => _solid(p, (m) => addTree3d(m, p, s, pine: pine, snow: snow));

  /// Görevli/yarışma çadırı: dört direk, renkli piramit çatı, içeride masa.
  void tent(Offset p, Color c, {double r = 1.9, bool staff = true}) => _add(p, () {
    _shade(p, r * 2.3, r * 2.3);
    for (final (x, y) in [(-1, -1), (1, -1)]) {
      line3d(canvas, cam, p + Offset(x * r, y * r), 0, p + Offset(x * r, y * r), 2.5, 0.14, _steel);
    }
    if (staff) {
      body(p + Offset(0, -r * 0.3), _white, h: 0.75, look: p.dx.round(), cap: c);
      _m
        ..box(_r(p + Offset(0, r * 0.4), r * 1.5, 0.7), 0, 1.0, c, top: _white)
        ..flush(canvas);
    }
    for (final x in [-1, 1]) {
      line3d(canvas, cam, p + Offset(x * r, r), 0, p + Offset(x * r, r), 2.5, 0.14, _steel);
    }
    final k = [(p.dx - r, p.dy - r), (p.dx + r, p.dy - r), (p.dx + r, p.dy + r), (p.dx - r, p.dy + r)];
    final order = [0, 1, 3, 2]..sort((a, b) => cam.depthXY((k[b].$1 + k[(b + 1) % 4].$1) / 2, (k[b].$2 + k[(b + 1) % 4].$2) / 2).compareTo(cam.depthXY((k[a].$1 + k[(a + 1) % 4].$1) / 2, (k[a].$2 + k[(a + 1) % 4].$2) / 2)));
    for (final i in order) {
      final a = k[i], b = k[(i + 1) % 4];
      _m.poly([(a.$1, a.$2, 2.5), (b.$1, b.$2, 2.5), (p.dx, p.dy, 3.9)], i.isEven ? c : Mesh3D.shade(c, 1.25));
      _m.poly([(a.$1, a.$2, 2.2), (b.$1, b.$2, 2.2), (b.$1, b.$2, 2.55), (a.$1, a.$2, 2.55)], _white);
    }
    _m.flush(canvas);
  });

  /// Madalya kürsüsü.
  void podium(Offset p) => _add(p, () {
    _shade(p, 6, 2);
    for (final (x, h, n, c) in [(-1.9, 0.9, '2', _steel), (1.9, 0.6, '3', const Color(0xFFC98A4A)), (0.0, 1.35, '1', _gold)]) {
      final q = p + Offset(x, 0);
      _m
        ..box(_r(q, 1.8, 1.6), 0, h, _white, top: c)
        ..flush(canvas);
      _label(n, cam.at(q + const Offset(0, 0.8), h * 0.5), cam.scaleAt(q) * min(0.8, h * 0.8), _dark);
    }
  });

  static final _labels = <(String, int, int), TextPainter>{};
  void _label(String t, Offset at, double size, Color c) {
    if (size < 3) return;
    final px = size.round();
    if (_labels.length > 200) _labels.clear();
    final p = _labels.putIfAbsent((t, px, c.toARGB32()), () => TextPainter(text: TextSpan(text: t, style: TextStyle(fontFamily: AppFonts.family, fontSize: px.toDouble(), fontWeight: FontWeight.w900, color: c)), textDirection: TextDirection.ltr)..layout());
    p.paint(canvas, at - Offset(p.width / 2, p.height / 2));
  }

  /// Üstünde yazı olan alçak bariyer (masa tenisi, buz, kar).
  void barrier(Offset a, Offset b, Color c, {double h = 0.95, String? text}) => _add((a + b) / 2, () {
    _m
      ..poly([(a.dx, a.dy, 0), (b.dx, b.dy, 0), (b.dx, b.dy, h), (a.dx, a.dy, h)], c)
      ..poly([(a.dx, a.dy, h - 0.12), (b.dx, b.dy, h - 0.12), (b.dx, b.dy, h), (a.dx, a.dy, h)], Mesh3D.shade(c, 1.5))
      ..flush(canvas);
    if (text != null) _label(text, cam.at((a + b) / 2, h * 0.45), cam.scaleAt((a + b) / 2) * h * 0.55, _white);
  });

  /// Cankurtaran kulesi.
  void lifeguard(Offset p) => _add(p, () {
    _shade(p, 2, 2);
    for (final o in const [Offset(-0.7, -0.7), Offset(0.7, -0.7), Offset(-0.7, 0.7), Offset(0.7, 0.7)]) {
      line3d(canvas, cam, p + o, 0, p + o * 0.75, 2.6, 0.14, _white);
    }
    for (final z in [0.7, 1.4, 2.0]) {
      line3d(canvas, cam, p + const Offset(-0.6, 0.65), z, p + const Offset(0.6, 0.65), z, 0.1, _white);
    }
    _m
      ..box(_r(p, 1.4, 1.4), 2.6, 2.8, _red)
      ..box(_r(p + const Offset(0, -0.6), 1.4, 0.15), 2.8, 4.0, _red)
      ..flush(canvas);
    body(p, _gold, h: 0.78, z: 2.8, sit: true, seat: 0.1, legs: _red, look: 1, cap: _red);
    final at = cam.at(p + const Offset(0.7, 0.8), 1.5), u = cam.scaleAt(p, 1.5);
    canvas.drawCircle(at, u * 0.42, Paint()..color = _red..style = PaintingStyle.stroke..strokeWidth = u * 0.24);
    canvas.drawArc(Rect.fromCircle(center: at, radius: u * 0.42), 0.4, 0.7, false, Paint()..color = _white..style = PaintingStyle.stroke..strokeWidth = u * 0.24);
    canvas.drawArc(Rect.fromCircle(center: at, radius: u * 0.42), 3.5, 0.7, false, Paint()..color = _white..style = PaintingStyle.stroke..strokeWidth = u * 0.24);
  });

  void palm(Offset p) => _add(p, () {
    _shade(p, 1.6, 1.6);
    _m
      ..box(_r(p, 1.1, 1.1), 0, 0.9, _white, top: const Color(0xFF4A3420))
      ..flush(canvas);
    line3d(canvas, cam, p, 0.9, p + const Offset(0.15, 0), 3.2, 0.24, _wood);
    final top = p + const Offset(0.15, 0), sway = sin(time * 1.1 + p.dy) * 0.12;
    for (var i = 0; i < 8; i++) {
      final a = i * pi / 4 + sway, d = Offset(cos(a), sin(a));
      line3d(canvas, cam, top, 3.2, top + d * 0.9, 3.55, 0.3, const Color(0xFF3F9A45));
      line3d(canvas, cam, top + d * 0.9, 3.55, top + d * 1.7, 2.9, 0.22, const Color(0xFF2F7F3A));
    }
  });

  void snowman(Offset p) => _add(p, () {
    canvas.drawOval(Rect.fromCenter(center: cam.at(p), width: cam.scaleAt(p) * 2.2, height: cam.scaleAt(p) * 0.8), Paint()..color = const Color(0x33203A5A));
    for (final (z, r) in [(0.7, 0.85), (1.85, 0.62), (2.75, 0.44)]) {
      final at = cam.at(p, z), u = cam.scaleAt(p, z) * r;
      canvas.drawCircle(at, u, Paint()..color = const Color(0xFFC9D8E8));
      canvas.drawCircle(at - Offset(u * 0.12, u * 0.12), u * 0.88, Paint()..color = Colors.white);
    }
    final u = cam.scaleAt(p, 2.7), at = cam.at(p, 2.75);
    for (final x in [-0.15, 0.15]) {
      canvas.drawCircle(at + Offset(x, -0.08) * u, u * 0.06, Paint()..color = _dark);
    }
    canvas.drawPath(Path()..addPolygon([at + Offset(0, 0.0) * u, at + Offset(0.5, 0.1) * u, at + Offset(0, 0.16) * u], true), Paint()..color = const Color(0xFFFF7A1A));
    canvas.drawRect(Rect.fromCenter(center: cam.at(p, 2.35), width: u * 1.0, height: u * 0.2), Paint()..color = _red);
    canvas.drawRect(Rect.fromCenter(center: at + Offset(0, -0.75) * u, width: u * 0.62, height: u * 0.55), Paint()..color = _dark);
    canvas.drawRect(Rect.fromCenter(center: at + Offset(0, -0.46) * u, width: u * 1.05, height: u * 0.13), Paint()..color = _dark);
  });

  void rock(Offset p, double s) => _solid(p, (m) {
    _shade(p, s * 2, s * 1.6);
    m.hexa(
      [(p.dx - s, p.dy - s * 0.7, 0), (p.dx + s, p.dy - s * 0.8, 0), (p.dx + s * 0.9, p.dy + s * 0.7, 0), (p.dx - s * 0.8, p.dy + s * 0.8, 0)],
      [(p.dx - s * 0.5, p.dy - s * 0.4, s * 0.9), (p.dx + s * 0.6, p.dy - s * 0.3, s * 0.7), (p.dx + s * 0.4, p.dy + s * 0.4, s * 0.75), (p.dx - s * 0.4, p.dy + s * 0.4, s)],
      const Color(0xFF8E949C),
    );
  });

  void bush(Offset p, [double s = 1]) => _add(p, () {
    canvas.drawOval(Rect.fromCenter(center: cam.at(p), width: cam.scaleAt(p) * 2.4 * s, height: cam.scaleAt(p) * s), Paint()..color = const Color(0x33000000));
    for (final (x, z, r, c) in const [(-0.55, 0.45, 0.6, Color(0xFF2C7A38)), (0.6, 0.42, 0.55, Color(0xFF2C7A38)), (0.0, 0.7, 0.75, Color(0xFF3B9447)), (-0.2, 0.95, 0.35, Color(0xFF58B25E))]) {
      final q = p + Offset(x * s, 0);
      canvas.drawCircle(cam.at(q, z * s), cam.scaleAt(q) * r * s, Paint()..color = c);
    }
  });

  /// Uçan martılar: suyun üstünde geniş daireler.
  void gulls(int n) {
    for (var i = 0; i < n; i++) {
      final a = time * (0.25 + i * 0.03) + i * 2.1, p = Offset(20 + cos(a) * (12 + i * 1.5), 24 + sin(a) * (14 + i)), z = 6.5 + i * 0.7 + sin(a * 3) * 0.6;
      list.add(p, () {
        final at = cam.at(p, z), u = cam.scaleAt(p, z), f = sin(time * 7 + i * 1.7) * 0.35;
        final pen = Paint()..color = _white..style = PaintingStyle.stroke..strokeWidth = max(1.2, u * 0.16)..strokeCap = StrokeCap.round;
        canvas.drawPath(Path()..moveTo(at.dx - u * 0.95, at.dy - u * (0.2 + f))..quadraticBezierTo(at.dx - u * 0.4, at.dy - u * 0.45, at.dx, at.dy)..quadraticBezierTo(at.dx + u * 0.4, at.dy - u * 0.45, at.dx + u * 0.95, at.dy - u * (0.2 + f)), pen);
        canvas.drawOval(Rect.fromCenter(center: at, width: u * 0.3, height: u * 0.2), Paint()..color = _white);
        canvas.drawOval(Rect.fromCenter(center: cam.at(p), width: u * 1.2, height: u * 0.3), Paint()..color = const Color(0x22000000));
      });
    }
  }

  /// Sıcak hava balonu.
  void balloon(Offset p, Color a, double z0, double s) => list.add(p, () {
    final z = z0 + sin(time * 0.6 + p.dx) * 0.6, at = cam.at(p, z), u = cam.scaleAt(p, z) * s;
    canvas.drawOval(Rect.fromCenter(center: cam.at(p), width: u * 2.6, height: u), Paint()..color = const Color(0x22000000));
    final basket = at + Offset(0, u * 2.9);
    final rope = Paint()..color = _wood..strokeWidth = max(0.8, u * 0.07);
    for (final x in [-1.0, 1.0]) {
      canvas.drawLine(at + Offset(x * u * 0.75, u * 1.15), basket + Offset(x * u * 0.32, -u * 0.2), rope);
    }
    canvas.save();
    canvas.clipPath(Path()..moveTo(at.dx - u * 1.5, at.dy)..cubicTo(at.dx - u * 1.5, at.dy - u * 2, at.dx + u * 1.5, at.dy - u * 2, at.dx + u * 1.5, at.dy)..cubicTo(at.dx + u * 1.4, at.dy + u * 0.9, at.dx + u * 0.6, at.dy + u * 1.4, at.dx + u * 0.4, at.dy + u * 1.9)..lineTo(at.dx - u * 0.4, at.dy + u * 1.9)..cubicTo(at.dx - u * 0.6, at.dy + u * 1.4, at.dx - u * 1.4, at.dy + u * 0.9, at.dx - u * 1.5, at.dy)..close());
    for (var i = 0; i < 6; i++) {
      canvas.drawRect(Rect.fromLTWH(at.dx + u * (-1.5 + i * 0.5), at.dy - u * 1.7, u * 0.52, u * 3.8), Paint()..color = i.isEven ? a : _white);
    }
    canvas.drawRect(Rect.fromLTWH(at.dx + u * 0.6, at.dy - u * 1.7, u, u * 3.8), Paint()..color = const Color(0x22000000));
    canvas.restore();
    canvas.drawRect(Rect.fromCenter(center: basket, width: u * 0.8, height: u * 0.6), Paint()..color = _wood);
    canvas.drawRect(Rect.fromLTWH(basket.dx - u * 0.45, basket.dy - u * 0.34, u * 0.9, u * 0.13), Paint()..color = const Color(0xFF5A3A1E));
  });

  /// Buz düzeltme makinesi: iç alanda ağır ağır dolaşır.
  void zamboni(Offset c, double rx, double ry) {
    final a = time * 0.16, p = c + Offset(cos(a) * rx, sin(a) * ry);
    _solid(p, (m) {
      _shade(p, 2.6, 3.4);
      m
        ..box(_r(p, 2.2, 3.2), 0.35, 1.5, _blue, top: _white)
        ..box(_r(p + const Offset(0, -0.7), 2.0, 1.5), 1.5, 2.4, _white, top: const Color(0xFFDCE8F2))
        ..box(_r(p + const Offset(0, 0.9), 1.0, 0.8), 1.5, 1.9, _dark);
      for (final o in const [Offset(-1.1, -1), Offset(1.1, -1), Offset(-1.1, 1), Offset(1.1, 1)]) {
        m.box(_r(p + o, 0.35, 0.8), 0, 0.8, _dark);
      }
    });
    _add(p + const Offset(0, 0.9), () => body(p + const Offset(0, 0.9), _red, h: 0.75, z: 1.7, sit: true, seat: 0.1, cap: _white), bias: -0.3);
  }

  void _pile(Offset p, Color c, {int n = 4, double w = 2.2, double d = 1.2, double h = 0.22}) => _solid(p, (m) {
    _shade(p, w, d);
    for (var i = 0; i < n; i++) {
      m.box(_r(p + Offset((i % 2) * 0.12, 0), w, d), i * h, (i + 1) * h - 0.03, i.isEven ? c : Mesh3D.shade(c, 1.35));
    }
  });

  // ------------------------------------------------------------------ sahneler
  /// [play]: sahanın çizgileri (tenis, voleybol, basketbol, masa tenisi).
  void build(SideScene scene, {Rect play = field3d}) {
    if (!JoySettings.effects) return;
    final l = play.left, r = play.right, t = play.top, b = play.bottom, my = play.center.dy, mx = play.center.dx;
    switch (scene) {
      case SideScene.basket:
        bench(Offset(l - 2.4, my - 13), c1);
        bench(Offset(l - 2.4, my + 13), c0);
        desk(Offset(l - 2.4, my));
        camera(Offset(r + 2.6, my - 11), look: 1);
        ballCart(Offset(r + 2.4, my - 3), const Color(0xFFE8731F), r: 0.36);
        person(Offset(r + 2.2, my + 7), _white, look: 2, cap: _red, arm: 2); // yer silici
        for (final (i, x) in [-10.0, -6.5, 6.5, 10.0].indexed) {
          photographer(Offset(mx + x, t - 1.0), i);
          photographer(Offset(mx + x, b + 1.0), i + 3);
        }
      case SideScene.tennis:
        for (final (y, c) in [(-4.4, c1), (4.4, c0)]) {
          parasol(Offset(l - 3.6, my + y), c);
        }
        cooler(Offset(l - 3.4, my), _blue);
        for (final (i, p) in [Offset(l - 1.6, my - 0.9), Offset(l - 2.8, t - 2.2), Offset(r + 2.8, t - 2.2)].indexed) {
          person(p, _navy, h: 0.66, look: i, cap: _white, legs: _white, arm: 2); // top toplayıcılar
        }
        for (final (i, p) in [Offset(l + 3, t - 3.6), Offset(r - 3, t - 3.6), Offset(r + 4.2, my - 9), Offset(r + 4.2, my + 9)].indexed) {
          person(p, const Color(0xFF2E7D4F), look: i + 1, cap: _white, legs: const Color(0xFFE8E2D0)); // çizgi hakemleri
        }
        camera(Offset(r + 4.4, my - 14), look: 3);
        flowers(Offset(mx - 9, -0.4), w: 5);
        flowers(Offset(mx + 9, -0.4), w: 5);
      case SideScene.volley:
        bench(Offset(l - 3.6, my - 10), c1, n: 5);
        bench(Offset(l - 3.6, my + 10), c0, n: 5);
        desk(Offset(l - 3.8, my), len: 5);
        ballCart(Offset(r + 3.4, my - 9), _gold, r: 0.34);
        camera(Offset(r + 4, my + 9), look: 2);
        for (final (i, p) in [Offset(l - 1.4, t - 1.4), Offset(r + 1.4, t - 1.4), Offset(r + 1.6, b + 1.2), Offset(l - 1.6, b + 1.2)].indexed) {
          person(p, _white, look: i);
          _add(p, () {
            final u = cam.scaleAt(p), at = cam.at(p, 1.5) + Offset(u * 0.75, 0);
            canvas.drawLine(at, at + Offset(u * 0.1, u * 0.95), Paint()..color = _steel..strokeWidth = max(1, u * 0.08));
            canvas.drawRect(Rect.fromLTWH(at.dx, at.dy + u * 0.3, u * 0.75, u * 0.55), Paint()..color = _red);
          }, bias: -0.1);
        }
      case SideScene.tableTennis:
        final o = play.inflate(6);
        for (var i = 0; i < 6; i++) {
          final x0 = o.left + o.width * i / 6, x1 = o.left + o.width * (i + 1) / 6 - 0.15;
          barrier(Offset(x0, o.top - 3), Offset(x1, o.top - 3), i.isEven ? _blue : _navy, text: 'EMU');
        }
        for (var i = 0; i < 6; i++) {
          final y0 = o.top - 3 + (o.height + 3) * i / 6, y1 = o.top - 3 + (o.height + 3) * (i + 1) / 6 - 0.15;
          for (final x in [o.left, o.right]) {
            barrier(Offset(x, y0), Offset(x, y1), i.isEven ? _navy : _blue);
          }
        }
        for (final (x, y, c) in [(o.left + 1.6, t - 4, c1), (o.right - 1.6, b - 1, c0)]) {
          _solid(Offset(x, y), (m) => m.box(_r(Offset(x, y), 0.9, 0.9), 0, 1.0, c, top: _white)); // havlu kutusu
        }
        person(Offset(o.left + 1.4, t - 6.4), Mesh3D.shade(c1, 0.8), look: 2, sit: true, cheers: true);
        person(Offset(o.right - 1.4, t - 6.4), _white, look: 1);
        photographer(Offset(mx - 4, o.top - 4.2), 1);
        photographer(Offset(mx + 4, o.top - 4.2), 2);
      case SideScene.pool || SideScene.sea:
        final sea = scene == SideScene.sea;
        lifeguard(const Offset(1.0, 22));
        lifeguard(const Offset(39.0, 38));
        for (final (i, y) in [8.0, 14.0, 30.0, 46.0].indexed) {
          sea ? parasol(Offset(1.0, y), i.isEven ? c0 : _blue) : palm(Offset(0.8, y));
          sea ? palm(Offset(39.2, y + 2)) : person(Offset(39.0, y), _white, look: i, legs: _white, arm: 2);
        }
        _pile(const Offset(39.1, 26), _blue, w: 1.6);
        _pile(const Offset(1.0, 37), _red, w: 1.6);
        for (final (i, x) in [6.0, 12.0, 20.0, 28.0, 34.0].indexed) {
          person(Offset(x, 2.6), i.isEven ? _white : _navy, look: i, arm: 2, legs: _white); // dönüş hakemleri
        }
        camera(const Offset(39.0, 52), look: 1);
        if (sea) gulls(4);
      case SideScene.track || SideScene.animals || SideScene.velo || SideScene.ski || SideScene.skating || SideScene.sky:
        _infield(scene);
      case SideScene.archery:
        break; // okçuluk kendi alanını çizer
      case SideScene.curling:
        for (final (x, c) in [(9.0, c0), (31.0, c1)]) {
          bench(Offset(x < 20 ? 5.6 : 34.4, 40), c, n: 3);
          person(Offset(x < 20 ? 9.8 : 30.2, 16), Mesh3D.shade(c, 0.85), look: x.round(), arm: 2, cheers: true); // kaptan evde bekler
          person(Offset(x < 20 ? 9.8 : 30.2, 30), c, look: x.round() + 1);
        }
        camera(const Offset(33, 9), look: 2);
        desk(const Offset(20, -0.2), len: 8, flat: true);
        for (var i = 0; i < 5; i++) {
          barrier(Offset(4 + i * 6.4, 1.2), Offset(10.2 + i * 6.4, 1.2), i.isEven ? _blue : _red, h: 0.8);
        }
      case SideScene.weights:
        cam.decal(canvas, const Offset(20, 48.5), () {
          for (final (r, c) in const [(7.0, Color(0x33FFFFFF)), (6.4, Color(0xFF2E2A38)), (5.6, Color(0x55FFC53A)), (5.2, Color(0xFF2E2A38))]) {
            canvas.drawCircle(Offset.zero, r * groundRes, Paint()..color = c);
          }
          _label('EMU', Offset.zero, 4.2 * groundRes, const Color(0x66FFFFFF));
        }, z: 0.02);
        for (final (x, c) in [(6.5, c0), (33.5, c1)]) {
          person(Offset(x, 26), Mesh3D.shade(c, 0.75), look: x.round(), arm: 2, cheers: true); // antrenörler
          _rack(Offset(x, 33));
        }
        _chalk(const Offset(9.4, 38.4));
        _chalk(const Offset(30.6, 38.4));
        for (final (i, x) in [9.0, 31.0].indexed) {
          person(Offset(x, 24), _navy, look: i + 2, legs: _dark); // yükleyiciler
        }
        camera(const Offset(6, 15), look: 1);
        camera(const Offset(34, 15), look: 2);
        for (final x in [3.0, 37.0]) {
          flowers(Offset(x, 6));
          flag(Offset(x, 4), x < 20 ? c0 : c1, _white, h: 5);
        }
        podium(const Offset(20, 5.5));
      case SideScene.gym:
        _apparatus();
      case SideScene.sail:
        gulls(6);
        _boat(Offset(3.5, 20 + sin(time * 0.2) * 1.5), _white, _red);
        _boat(Offset(37, 48 + sin(time * 0.17) * 1.5), _white, _blue);
        _lighthouse(const Offset(1.0, 2.0));
      case SideScene.skatepark:
        for (final (i, y) in [23.0, 30.0, 38.0, 44.0].indexed) {
          person(Offset(3.6, y), [c0, _green, _blue, _red][i], look: i, cap: i.isEven ? _dark : _gold, cheers: true);
          person(Offset(36.6, y - 2), [_gold, c1, _white, _green][i], look: i + 2, cap: i.isOdd ? _red : null, cheers: true);
        }
        desk(const Offset(20, 14), len: 9, flat: true);
        flag(const Offset(8, 15), c0, _dark);
        flag(const Offset(32, 15), c1, _dark);
        camera(const Offset(27, 16.5), look: 1);
        for (final p in const [Offset(6, 51), Offset(34, 51), Offset(12, 53), Offset(28, 53)]) {
          cone(p);
        }
        _solid(const Offset(13, 15), (m) => m..box(_r(const Offset(13, 15), 1.8, 0.7), 0, 1.0, _dark)..box(_r(const Offset(12.6, 15.36), 0.5, 0.05), 0.2, 0.8, _steel)..box(_r(const Offset(13.4, 15.36), 0.5, 0.05), 0.2, 0.8, _steel));
      case SideScene.surf:
        gulls(6);
        _boat(Offset(33 + sin(time * 0.15) * 2, 5), _white, _blue);
        _boat(Offset(6 + sin(time * 0.12) * 2, 4), _gold, _red);
      case SideScene.climb:
        for (var i = 0; i < 8; i++) {
          final x = 20 + (i - 3.5) * 3.5;
          person(Offset(x + 1.75, 17.4), const Color(0xFF3A4152), look: i, arm: 1, cap: i.isEven ? _gold : _white, h: 0.72); // emniyetçiler
        }
        desk(const Offset(10, 21), len: 6, flat: true);
        camera(const Offset(30, 21), look: 1);
      case SideScene.horse:
        for (final p in const [Offset(3, 3), Offset(37, 3), Offset(3, 57), Offset(37, 57), Offset(17, 20), Offset(25, 36)]) {
          flowers(p, w: 3.4);
        }
        for (final p in const [Offset(15.5, 24), Offset(24, 18), Offset(27, 35), Offset(14, 42)]) {
          bush(p);
        }
        tent(const Offset(37, 34), _red, r: 1.7);
        person(const Offset(16, 28), _red, look: 2, legs: _white, arm: 2);
        camera(const Offset(2, 36), look: 1);
        flag(const Offset(19, 15), c0, _white);
        flag(const Offset(21.5, 15), c1, _white);
      case SideScene.multi:
        for (final (i, y) in [16.0, 28.0, 40.0].indexed) {
          person(Offset(1.2, y), [c0, _green, c1][i], look: i, cheers: true, arm: i.isEven ? 1 : 0);
          person(Offset(38.8, y - 3), [_gold, _blue, _red][i], look: i + 1, arm: i.isOdd ? 1 : 0);
        }
        tent(const Offset(37.6, 57), _blue, r: 1.6);
        tent(const Offset(2.4, 3.5), _red, r: 1.6);
        cooler(const Offset(38.6, 20), _blue);
        cooler(const Offset(38.6, 32), _red);
        camera(const Offset(1.2, 47), look: 1);
      case SideScene.snow:
        snowman(const Offset(2.5, 56));
        snowman(const Offset(37.5, 4));
        tent(const Offset(37.4, 57), _red, r: 1.6);
        for (final (i, y) in [12.0, 25.0, 38.0].indexed) {
          person(Offset(1.0, y), [_red, _blue, _gold][i], look: i, cap: [_white, _gold, _red][i], cheers: true, arm: i.isEven ? 1 : 0);
          person(Offset(39.2, y + 6), [_green, _gold, _blue][i], look: i + 1, cap: _white, arm: 2);
        }
        camera(const Offset(1.2, 45), look: 2);
      case SideScene.jump:
        for (final (i, x) in [9.0, 14.0, 26.0, 31.0].indexed) {
          person(Offset(x, 1.2), [_red, _blue, _gold, _green][i], look: i, cap: _white, arm: 1);
        }
        snowman(const Offset(20, 1.0));
    }
  }

  /// Ring çevresi: yalnız dövüşün arkasında kalanlar (platformdan önce çizilir).
  void ringside(double mid) {
    if (!JoySettings.effects) return;
    _all = true;
    bool far(Offset p) => cam.depth(p) > mid + 9;
    for (final (i, p) in const [Offset(8, 16.2), Offset(32, 16.2), Offset(8, 43.8), Offset(32, 43.8)].indexed) {
      if (far(p)) camera(p, look: i);
    }
    for (final y in [15.6, 44.4]) {
      if (far(Offset(20, y))) desk(Offset(20, y), len: 8, flat: true, cloth: y < 30 ? _navy : const Color(0xFF5A1E24));
      for (final (i, x) in [12.5, 27.5].indexed) {
        if (far(Offset(x, y))) photographer(Offset(x, y + (y < 30 ? 1.2 : -1.2)), i);
      }
    }
    for (final (i, p) in const [Offset(6.4, 24), Offset(6.4, 36), Offset(33.6, 24), Offset(33.6, 36)].indexed) {
      if (far(p)) person(p, i < 2 ? Mesh3D.shade(c0, 0.8) : Mesh3D.shade(c1, 0.8), look: i, arm: 2, cheers: true);
    }
  }

  /// Pist görevlisi: bayrak sallar.
  void marshal(Offset p, int i, {double h = 0.34}) {
    _all = true;
    _add(p, () {
      body(p, const Color(0xFFFF8A1F), h: h, look: i, arm: 1, cap: _white);
      final u = cam.scaleAt(p) * h, at = cam.at(p, h * 4.2) + Offset(u * 0.8, 0), a = sin(time * 5 + i) * 0.5;
      final top = at + Offset(sin(a), -cos(a)) * u * 2.4, d = Offset(cos(a), sin(a)) * u * 1.7;
      canvas.drawLine(at, top, Paint()..color = _steel..strokeWidth = max(1, u * 0.14));
      canvas.drawPath(Path()..addPolygon([top, top + d, top + d + Offset(0, u * 1.1), top + Offset(0, u * 1.1)], true), Paint()..color = const [_gold, _green, _blue, _white][i % 4]);
    });
  }

  /// Koşu pistinin iç alanı: dala göre atletizm malzemesi, servis çadırları…
  void _infield(SideScene s) {
    switch (s) {
      case SideScene.track:
        const mat = Offset(24.5, 24);
        _add(mat, () {
          _shade(mat, 5, 3);
          _m
            ..box(_r(mat, 4.8, 2.8), 0, 0.8, _blue, top: const Color(0xFF3F7FE0))
            ..flush(canvas);
          for (final x in [-2.7, 2.7]) {
            line3d(canvas, cam, mat + Offset(x, 1.6), 0, mat + Offset(x, 1.6), 3.0, 0.13, _white);
          }
          line3d(canvas, cam, mat + const Offset(-2.7, 1.6), 2.2, mat + const Offset(2.7, 1.6), 2.2, 0.1, _red);
        });
        podium(const Offset(20, 47));
        tent(const Offset(15, 21), _red, r: 1.5);
        for (final (i, p) in const [Offset(27.5, 28), Offset(23, 34), Offset(16.5, 40), Offset(27, 43)].indexed) {
          person(p, i.isEven ? _white : _gold, look: i, arm: i == 1 ? 1 : 2, cap: i == 2 ? _red : null);
        }
        for (var i = 0; i < 5; i++) {
          final a = Offset(26.5, 33.0 + i * 0.55);
          _add(a, () {
            for (final x in [-0.9, 0.9]) {
              line3d(canvas, cam, a + Offset(x, 0), 0, a + Offset(x, 0), 1.2, 0.09, _dark);
            }
            line3d(canvas, cam, a + const Offset(-0.95, 0), 1.2, a + const Offset(0.95, 0), 1.2, 0.28, i.isEven ? _white : _red, cap: StrokeCap.butt);
          });
        }
        for (final p in const [Offset(20.5, 38), Offset(23, 40), Offset(18, 38)]) {
          cone(p);
        }
        camera(const Offset(28.5, 38), look: 2);
      case SideScene.velo:
        for (final (i, p) in const [Offset(15, 24), Offset(24.5, 24), Offset(15, 36), Offset(24.5, 36)].indexed) {
          final c = [c0, c1, _gold, _green][i];
          tent(p, c, r: 1.8);
          _bike(p + const Offset(0.3, 3.1), c);
          person(p + const Offset(-1.6, 3.0), Mesh3D.shade(c, 0.8), look: i, arm: 2, cap: _dark); // tamirci
        }
        podium(const Offset(20, 44));
        camera(const Offset(20, 19), look: 1);
        for (final p in const [Offset(19, 30), Offset(21, 30)]) {
          cooler(p, _blue);
        }
      case SideScene.ski:
        const h = Offset(15.5, 24);
        _add(h, () {
          // Kütük kulübe, karlı çatı, tüten baca
          _shade(h, 5, 4);
          for (var i = 0; i < 5; i++) {
            _m.box(_r(h, 4.4, 3.2), i * 0.5, i * 0.5 + 0.47, i.isEven ? _wood : const Color(0xFF7A5430));
          }
          _m
            ..poly([(h.dx - 0.5, h.dy + 1.62, 0), (h.dx + 0.5, h.dy + 1.62, 0), (h.dx + 0.5, h.dy + 1.62, 1.6), (h.dx - 0.5, h.dy + 1.62, 1.6)], const Color(0xFF4A2E1A))
            ..poly([(h.dx + 1.0, h.dy + 1.62, 0.9), (h.dx + 1.8, h.dy + 1.62, 0.9), (h.dx + 1.8, h.dy + 1.62, 1.6), (h.dx + 1.0, h.dy + 1.62, 1.6)], const Color(0xFFFFE08A))
            ..box(_r(h + const Offset(1.3, -0.6), 0.6, 0.6), 2.5, 4.3, const Color(0xFF8E5A4A))
            ..poly([(h.dx - 2.6, h.dy - 2, 2.4), (h.dx + 2.6, h.dy - 2, 2.4), (h.dx + 2.6, h.dy, 3.9), (h.dx - 2.6, h.dy, 3.9)], const Color(0xFFDCE8F2))
            ..poly([(h.dx - 2.7, h.dy + 2.05, 2.15), (h.dx + 2.7, h.dy + 2.05, 2.15), (h.dx + 2.7, h.dy + 2.05, 2.5), (h.dx - 2.7, h.dy + 2.05, 2.5)], const Color(0xFF9FB6CC))
            ..poly([(h.dx - 2.6, h.dy + 2, 2.4), (h.dx + 2.6, h.dy + 2, 2.4), (h.dx + 2.6, h.dy, 3.9), (h.dx - 2.6, h.dy, 3.9)], const Color(0xFFEEF4FA))
            ..flush(canvas);
          for (var i = 0; i < 4; i++) {
            final f = (time * 0.3 + i / 4) % 1;
            canvas.drawCircle(cam.at(h + Offset(1.3 + f * wind, -0.6), 4.4 + f * 3), cam.scaleAt(h) * (0.25 + f * 0.5), Paint()..color = Color.fromRGBO(210, 218, 228, 0.6 * (1 - f)));
          }
        });
        snowman(const Offset(22, 29));
        for (final (i, p) in const [Offset(18, 40), Offset(20.2, 41), Offset(22.4, 40)].indexed) {
          person(p, [_red, _blue, _gold][i], look: i, cap: [_white, _red, _green][i], cheers: true, arm: i == 1 ? 1 : 0);
        }
        flag(const Offset(20, 18), c0, _white);
        flag(const Offset(22, 18), c1, _white);
        podium(const Offset(20, 46));
      case SideScene.skating:
        zamboni(const Offset(20, 30), 5, 9);
        for (final (i, p) in const [Offset(12.5, 26), Offset(12.5, 34)].indexed) {
          bench(p, i == 0 ? c1 : c0, n: 3);
        }
        podium(const Offset(20, 17));
        for (final p in const [Offset(17, 44), Offset(20, 45.5), Offset(23, 44)]) {
          cone(p);
        }
        camera(const Offset(27.5, 30), look: 1);
      case SideScene.animals:
        const w = Offset(22, 32);
        cam.decal(canvas, w, () {
          canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 9 * groundRes, height: 6 * groundRes), Paint()..color = const Color(0xFFC9AE74));
          canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 8 * groundRes, height: 5 * groundRes), Paint()..color = const Color(0xFF3F97C9));
          for (var i = 0; i < 3; i++) {
            final f = (time * 0.35 + i / 3) % 1;
            canvas.drawOval(Rect.fromCenter(center: const Offset(-14, 6), width: f * 60, height: f * 34), Paint()..color = Color.fromRGBO(255, 255, 255, 0.5 * (1 - f))..style = PaintingStyle.stroke..strokeWidth = 2);
          }
        }, z: 0.03);
        for (final (p, k) in const [(Offset(15, 22), 1.5), (Offset(26, 23), 1.3), (Offset(14.5, 36), 1.3), (Offset(27, 41), 1.5), (Offset(18, 44), 1.2)]) {
          tree(p, s: k);
        }
        for (final (p, k) in const [(Offset(18.5, 26), 1.0), (Offset(27, 33), 1.2), (Offset(17.5, 35), 0.9), (Offset(23, 41), 1.1), (Offset(20, 20), 1.0)]) {
          bush(p, k);
        }
        rock(const Offset(25.6, 29.6), 0.9);
        rock(const Offset(18.4, 30.4), 0.6);
        rock(const Offset(16.5, 41), 0.7);
        const g = Offset(21, 37.5);
        _add(g, () {
          line3d(canvas, cam, g - const Offset(1.8, 0.3), 0.4, g + const Offset(1.8, 0.3), 0.4, 0.85, const Color(0xFF6B4A2B));
          line3d(canvas, cam, g - const Offset(1.8, 0.3), 0.55, g + const Offset(1.7, 0.3), 0.55, 0.3, const Color(0xFF8A6238));
        });
      case SideScene.sky:
        balloon(const Offset(15, 24), _red, 4, 1.1);
        balloon(const Offset(25, 33), _blue, 5, 1.3);
        balloon(const Offset(17, 41), _gold, 3.4, 0.95);
        gulls(3);
      default:
        break;
    }
  }

  void _bike(Offset p, Color c) => _add(p, () {
    final u = cam.scaleAt(p);
    for (final x in [-0.7, 0.7]) {
      final at = cam.at(p + Offset(x, 0), 0.5);
      canvas.drawCircle(at, u * 0.48, Paint()..color = _dark..style = PaintingStyle.stroke..strokeWidth = max(1, u * 0.12));
      canvas.drawCircle(at, u * 0.1, Paint()..color = _steel);
    }
    for (final (a, z, b, y) in const [(-0.7, 0.5, 0.0, 0.5), (0.0, 0.5, 0.5, 1.15), (-0.7, 0.5, -0.25, 1.15), (-0.25, 1.15, 0.5, 1.15), (0.0, 0.5, -0.25, 1.3), (0.5, 1.35, 0.7, 0.5)]) {
      line3d(canvas, cam, p + Offset(a, 0), z, p + Offset(b, 0), y, 0.13, c);
    }
    line3d(canvas, cam, p + const Offset(-0.45, 0), 1.35, p + const Offset(-0.05, 0), 1.35, 0.16, _dark);
  });

  /// Halter askısı: renkli plakalar.
  void _rack(Offset p) => _add(p, () {
    _shade(p, 2.2, 4.4);
    _m
      ..box(_r(p, 1.0, 4.2), 0.2, 0.45, const Color(0xFF3A4152))
      ..flush(canvas);
    const cols = [_red, _blue, _gold, _green, _white, _red, _blue];
    for (var i = 0; i < 7; i++) {
      final q = p + Offset(0, -1.8 + i * 0.6), r = 0.85 - (i % 4) * 0.12;
      final at = cam.at(q, 0.45 + r), u = cam.scaleAt(q) * r;
      canvas.drawOval(Rect.fromCenter(center: at + Offset(u * 0.12, 0), width: u * 1.5, height: u * 2), Paint()..color = Mesh3D.shade(cols[i], 0.6));
      canvas.drawOval(Rect.fromCenter(center: at, width: u * 1.5, height: u * 2), Paint()..color = cols[i]);
      canvas.drawOval(Rect.fromCenter(center: at, width: u * 0.8, height: u * 1.05), Paint()..color = Mesh3D.shade(cols[i], 0.8));
      canvas.drawOval(Rect.fromCenter(center: at, width: u * 0.3, height: u * 0.4), Paint()..color = _steel);
    }
  });

  /// Pudra kabı: tozu tüter.
  void _chalk(Offset p) => _add(p, () {
    _shade(p, 1.2, 1.2);
    _m
      ..box(_r(p, 0.3, 0.3), 0, 1.0, _steel)
      ..box(_r(p, 1.3, 1.3), 1.0, 1.35, const Color(0xFF3A4152), top: Colors.white)
      ..flush(canvas);
    for (var i = 0; i < 3; i++) {
      final f = (time * 0.4 + i / 3) % 1;
      canvas.drawCircle(cam.at(p, 1.4 + f * 1.1), cam.scaleAt(p) * (0.15 + f * 0.35), Paint()..color = Color.fromRGBO(255, 255, 255, 0.3 * (1 - f)));
    }
  });

  /// Jimnastik aletleri: denge aleti, halka, paralel bar, atlama masası.
  void _apparatus() {
    const beam = Offset(4.6, 10), rings = Offset(35, 9), bars = Offset(35, 53), vault = Offset(4.8, 53);
    void mat(Offset p, double w, double h) => _m.box(_r(p, w, h), 0, 0.28, const Color(0xFF2A56A8), top: const Color(0xFF3A6FCB));
    _add(beam, () {
      mat(beam, 5.6, 9);
      _m
        ..box(_r(beam + const Offset(0, -2.4), 0.8, 0.3), 0.28, 1.9, _steel)
        ..box(_r(beam + const Offset(0, 2.4), 0.8, 0.3), 0.28, 1.9, _steel)
        ..box(_r(beam, 0.45, 6.6), 1.9, 2.2, const Color(0xFFE0B474))
        ..flush(canvas);
    });
    _add(rings, () {
      mat(rings, 6, 6);
      _m.flush(canvas);
      for (final x in [-2.0, 2.0]) {
        line3d(canvas, cam, rings + Offset(x, 0), 0.2, rings + Offset(x, 0), 6.4, 0.2, _steel);
      }
      line3d(canvas, cam, rings + const Offset(-2, 0), 6.4, rings + const Offset(2, 0), 6.4, 0.2, _steel);
      for (final x in [-0.6, 0.6]) {
        final sway = sin(time * 1.2) * 0.08, q = rings + Offset(x + sway, 0);
        line3d(canvas, cam, rings + Offset(x, 0), 6.4, q, 3.9, 0.06, _white);
        canvas.drawCircle(cam.at(q, 3.6), cam.scaleAt(q) * 0.3, Paint()..color = const Color(0xFFE0B474)..style = PaintingStyle.stroke..strokeWidth = max(1.4, cam.scaleAt(q) * 0.12));
      }
    });
    _add(bars, () {
      mat(bars, 5.4, 7);
      _m.flush(canvas);
      for (final x in [-0.7, 0.7]) {
        for (final y in [-2.0, 2.0]) {
          line3d(canvas, cam, bars + Offset(x, y), 0.2, bars + Offset(x, y), 2.7, 0.18, _steel);
        }
        line3d(canvas, cam, bars + Offset(x, -2.6), 2.7, bars + Offset(x, 2.6), 2.7, 0.2, const Color(0xFFE0B474));
      }
    });
    _add(vault, () {
      mat(vault + const Offset(0, -2), 4.2, 5);
      _m
        ..box(_r(vault + const Offset(0, 1.6), 0.7, 0.9), 0, 1.8, _steel)
        ..box(_r(vault + const Offset(0, 1.6), 1.7, 1.5), 1.8, 2.3, _red)
        ..flush(canvas);
    });
    _chalk(const Offset(3.4, 45.5));
    person(const Offset(3.2, 18), Mesh3D.shade(c1, 0.8), look: 1, arm: 2, cheers: true);
    person(const Offset(37, 18), _white, look: 3, legs: _white);
    camera(const Offset(2.4, 30), look: 2);
    camera(const Offset(37.6, 30), look: 3);
    flag(const Offset(8.4, 2.6), c0, _white, h: 5);
    flag(const Offset(31.6, 2.6), c1, _white, h: 5);
  }

  void _boat(Offset p, Color hull, Color trim) => _add(p, () {
    final z = sin(time * 1.4 + p.dy) * 0.15;
    _m
      ..ground(_r(p, 6.2, 3.0), const Color(0x44FFFFFF), 0.03)
      ..hexa(
        [(p.dx - 2.2, p.dy - 0.8, z), (p.dx + 2.2, p.dy - 0.8, z), (p.dx + 2.2, p.dy + 0.8, z), (p.dx - 2.2, p.dy + 0.8, z)],
        [(p.dx - 2.6, p.dy - 1.1, z + 1.1), (p.dx + 3.1, p.dy - 1.1, z + 1.1), (p.dx + 3.1, p.dy + 1.1, z + 1.1), (p.dx - 2.6, p.dy + 1.1, z + 1.1)],
        hull,
        top: const Color(0xFFD9BC8A),
      )
      ..box(_r(p + const Offset(-0.4, -0.1), 2.4, 1.4), z + 1.1, z + 2.3, _white)
      ..box(_r(p + const Offset(-0.4, 0.62), 2.0, 0.06), z + 1.5, z + 2.1, const Color(0xFF2C4256))
      ..box(_r(p + const Offset(-0.4, -0.1), 2.6, 1.6), z + 2.3, z + 2.45, trim)
      ..flush(canvas);
    body(p + const Offset(1.9, 0.2), trim, h: 0.62, z: z + 1.1, cap: _white, look: 1, arm: 2);
  });

  void _lighthouse(Offset p) => _add(p, () {
    rock3(p);
    for (var i = 0; i < 5; i++) {
      final r = 1.2 - i * 0.12;
      _m.box(_r(p, r * 2, r * 2), 0.8 + i * 1.5, 2.3 + i * 1.5, i.isEven ? _white : _red);
    }
    _m
      ..box(_r(p, 1.9, 1.9), 8.3, 8.5, _dark)
      ..box(_r(p, 1.0, 1.0), 8.5, 9.5, const Color(0xFFFFF0A8))
      ..box(_r(p, 1.4, 1.4), 9.5, 9.9, _red)
      ..flush(canvas);
    final k = max(0.0, sin(time * 1.3));
    canvas.drawCircle(cam.at(p, 9), cam.scaleAt(p, 9) * (0.8 + k * 1.6), Paint()..color = Color.fromRGBO(255, 240, 168, 0.15 + k * 0.3));
  });

  void rock3(Offset p) => _m.box(_r(p, 4.6, 3.6), 0, 0.8, const Color(0xFF6E737C));
}
