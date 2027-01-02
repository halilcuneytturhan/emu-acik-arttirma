part of 'emu_match.dart';

/// Dövüşü yandan izleyen kamera: ikisini de kadrajda tutar, ağır ağır döner.
class _EmuCam {
  double? _yaw, _px;
  Offset? _focus;
  Cam3D? cam;
  static double _arc(double a) => atan2(sin(a), cos(a));

  Cam3D shot(Size size, EmuSim s) {
    final land = size.width > size.height;
    final a = s.cur(0), b = s.cur(1), axis = b.pos - a.pos;
    var target = Offset.lerp(a.pos, b.pos, .5)!;
    var yaw = _yaw ?? -pi / 2, wide = axis.distance + 5.7 + max(a.z, b.z).clamp(0, 6) * .5;
    if (s.over) {
      final w = s.cur(s.result().$1 > s.result().$2 ? 0 : 1); // galibin yüzü
      target = w.pos;
      yaw = w.face + pi - .6;
      wide = 7.5;
    } else if (axis.distance > .5) {
      final p = Offset(axis.dy, -axis.dx).direction, q = p + pi;
      yaw = _arc(p - yaw).abs() <= _arc(q - yaw).abs() + .05 ? p : q;
      if (_yaw == null) yaw = p; // sen solda başlarsın
    }
    final want = land ? min(size.width * .74 / wide, size.height * .5 / 5.4) : size.width * .95 / wide;
    final e = CamRig.ease(.035), e2 = CamRig.ease(.07);
    _yaw = _yaw == null ? yaw : _yaw! + _arc(yaw - _yaw!) * e;
    _focus = _focus == null ? target : Offset.lerp(_focus!, target, e2 * 1.4);
    _px = _px == null ? want : _px! + (want.clamp(size.width / 24, size.width / 6) - _px!) * e2;
    final sh = JoySettings.effects ? s.shake * 9 : 0.0;
    const dist = 40.0;
    return cam = Cam3D(
      focus: _focus!,
      forward: Offset(cos(_yaw!), sin(_yaw!)),
      pitch: .3,
      dist: dist,
      focal: _px! * dist,
      center: Offset(size.width / 2 + sin(s.time * 70) * sh, (land ? size.height * .66 : min(size.height * .56, size.height - 320)) + cos(s.time * 57) * sh),
    );
  }
}


/// Taş arenanın zemini: halkalı taş döşeme, sekizgen minder ve amblem; bir kez
/// çizilip görüntü olarak saklanır.
ui.Image? _floorImg;
ui.Image _floor() => _floorImg ??= () {
  const n = 1024.0;
  final rec = ui.PictureRecorder(), c = Canvas(rec), r = Random(11), o = const Offset(n / 2, n / 2), p = Paint();
  c.drawCircle(o, n / 2, p..color = const Color(0xFF4C5648));
  // Çevredeki döşeme taşları
  var rad = n / 2 - 6;
  for (var ring = 0; rad > 300; ring++) {
    final w = 50.0, k = (rad / 17).round();
    for (var i = 0; i < k; i++) {
      final a = (i + ring * .5) * 2 * pi / k, e = 2 * pi / k, v = r.nextDouble();
      final path = Path()
        ..arcTo(Rect.fromCircle(center: o, radius: rad - 2), a + .006, e - .012, true)
        ..arcTo(Rect.fromCircle(center: o, radius: rad - w + 2), a + e - .008, -(e - .016), false)
        ..close();
      c.drawPath(path, p..color = Color.lerp(const Color(0xFF77746E), const Color(0xFFA39E93), v)!);
      c.drawPath(path, Paint()..color = const Color(0x55FFFFFF)..style = PaintingStyle.stroke..strokeWidth = 1.6);
      if (v > .82) {
        final q = o + Offset.fromDirection(a + e * .4, rad - 24);
        c.drawPath(Path()..moveTo(q.dx, q.dy)..relativeLineTo(8, 9)..relativeLineTo(-4, 8)..relativeLineTo(9, 10), Paint()..color = const Color(0x88302E2A)..style = PaintingStyle.stroke..strokeWidth = 1.8);
      }
      if (ring == 0 && v < .5) c.drawCircle(o + Offset.fromDirection(a + e * .5, rad - 4), 8 + v * 26, p..color = const Color(0x885F8A3C));
    }
    rad -= w;
  }
  // Sekizgen minder
  Path oct(double k) => Path()..addPolygon([for (var i = 0; i < 8; i++) o + Offset.fromDirection(i * pi / 4 + pi / 8, k)], true);
  c.drawPath(oct(338), p..color = const Color(0xFF15171F));
  c.drawPath(oct(328), p..color = const Color(0xFFB8252F));
  c.drawPath(oct(300), Paint()..shader = ui.Gradient.radial(o, 300, const [Color(0xFFE4E1D8), Color(0xFFC3BFB4)]));
  c.drawPath(oct(300), Paint()..color = const Color(0x99FFFFFF)..style = PaintingStyle.stroke..strokeWidth = 3);
  c.drawCircle(o, 118, Paint()..color = const Color(0xFF1D212C)..style = PaintingStyle.stroke..strokeWidth = 9);
  c.drawCircle(o, 106, Paint()..color = const Color(0xFFB8252F)..style = PaintingStyle.stroke..strokeWidth = 3);
  final tp = TextPainter(text: TextSpan(text: 'EMU', style: TextStyle(fontFamily: pixelFont, fontSize: 84, fontWeight: FontWeight.w900, color: const Color(0xFF1D212C))), textDirection: TextDirection.ltr)..layout();
  tp.paint(c, o - Offset(tp.width / 2, tp.height / 2));
  // Aşınma ve toz
  for (var i = 0; i < 900; i++) {
    final q = o + Offset.fromDirection(r.nextDouble() * 7, sqrt(r.nextDouble()) * n * .49);
    c.drawOval(Rect.fromCenter(center: q, width: 2 + r.nextDouble() * 12, height: 1 + r.nextDouble() * 4), p..color = (i.isEven ? Colors.black : Colors.white).withValues(alpha: .05));
  }
  final pic = rec.endRecording(), img = pic.toImageSync(n.toInt(), n.toInt());
  pic.dispose();
  return img;
}();

class _EmuPainter extends CustomPainter {
  _EmuPainter(this.sim, this.view, this.c1);
  final EmuSim sim;
  final _EmuCam view;
  final Color c1;
  static const _c = EmuSim.center, _r = EmuSim.radius + .9;

  @override
  void paint(Canvas canvas, Size size) {
    final cam = view.shot(size, sim), t = sim.time, soft = Soft3D(cam), puffs = Puffs(), fire = Puffs();
    _skyIsland(canvas, size, cam, t, _r + .15);
    cam.onGround(canvas, () {
      const g = groundRes;
      final o = _c * g, p = Paint(), img = _floor();
      canvas.drawImageRect(img, const Rect.fromLTWH(0, 0, 1024, 1024), Rect.fromCircle(center: o, radius: _r * g), Paint()..filterQuality = FilterQuality.medium);
      // Kenar tehlikesi: savrulan buradan düşer
      final edge = max((sim.cur(0).pos - _c).distance, (sim.cur(1).pos - _c).distance) / EmuSim.radius;
      canvas.drawCircle(o, (EmuSim.radius + .3) * g, Paint()..color = Color.fromRGBO(255, 84, 60, ((edge - .55) * 1.6).clamp(0.0, .75) * (.75 + .25 * sin(t * 8)))..style = PaintingStyle.stroke..strokeWidth = .5 * g);
      for (final z in sim.zones) {
        _zoneGround(canvas, z, g, t);
      }
      for (final s in [0, 1]) {
        final f = sim.cur(s), at = f.pos * g;
        if (f.act == EmuAct.fall) continue;
        // Yumuşak temas gölgesi ve oyuncunun halkası (gizliyken de görünür)
        final k = (1 - f.z * .07).clamp(.35, 1.0), sr = 2.1 * g * f.scale * k;
        if (!f.hidden || f.id == 'vrak') canvas.drawCircle(at, sr, Paint()..shader = ui.Gradient.radial(at, sr, const [Color(0xAA0A0810), Color(0x660A0810), Color(0x000A0810)], const [0, .45, 1]));
        canvas.drawCircle(at, 1.55 * g * f.scale, Paint()..color = (s == 0 ? const Color(0xFFFFD23A) : c1).withValues(alpha: f.hidden ? .5 : .8)..style = PaintingStyle.stroke..strokeWidth = 2.6);
        if (s == 1 && (f.act == EmuAct.heavy && f.t < .24 || f.act == EmuAct.shoot && f.t < .12)) canvas.drawCircle(at, 3.4 * g, Paint()..shader = ui.Gradient.radial(at, 3.4 * g, const [Color(0x00FF3A2A), Color(0x88FF3A2A)]));
        if (f.id == 'vrak' && f.act == EmuAct.power && f.hidden) canvas.drawCircle(at, 4.2 * g * f.q, p..color = const Color(0x55000000));
        if (f.has(EmuFx.root)) canvas.drawCircle(at, 1.3 * g, Paint()..color = const Color(0xFF6A7078)..style = PaintingStyle.stroke..strokeWidth = 6);
      }
      for (final w in sim.rings) {
        final k = w.age / .4, r = w.r * g * (.2 + .8 * sqrt(k));
        canvas.drawCircle(w.pos * g, r, Paint()..blendMode = BlendMode.plus..shader = ui.Gradient.radial(w.pos * g, r, [w.c.withValues(alpha: 0), w.c.withValues(alpha: 0), w.c.withValues(alpha: (1 - k).clamp(0.0, 1.0) * .8), w.c.withValues(alpha: 0)], const [0, .62, .92, 1]));
      }
    });
    final list = DepthList(cam), mid = cam.depth(_c);
    // Kenardaki yıkık taş sütunlar
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6 + .2, p = _c + Offset.fromDirection(a, _r - .1), h = 1.1 + noise3(i * 1.0, 4) * 3.2;
      if (cam.depth(p) < mid - 3) continue;
      list.add(p, () {
        soft.surface(8, 5, (s, v) {
          final an = s * 2 * pi, r = .52 * (v < .12 ? 1.35 : (v > .9 && i.isEven ? 1.25 : 1)) * (1 + (noise3((s * 8).round() % 8 + i * 9.0, v * 5) - .5) * .2);
          return (p.dx + cos(an) * r, p.dy + sin(an) * r, min(h, v * h + (v > .95 ? (noise3((s * 8).round() % 8 + i * 5.0, 2) - .5) * .7 : 0)));
        }, (s, v, q) => Color.lerp(const Color(0xFF8D887E), const Color(0xFFB9B3A6), noise3((s * 8).floorToDouble(), (v * 5).floorToDouble(), i * 1.0))!, const Mat(gloss: .05, rim: .2), inside: (p.dx, p.dy, h / 2), two: false, flat: true);
        soft.facet([for (var k = 0; k < 8; k++) (p.dx + cos(k * pi / 4) * .5, p.dy + sin(k * pi / 4) * .5, h - .1)], const Color(0xFFC8C2B4), const Mat(rim: .1), inside: (p.dx, p.dy, 0));
        soft.flush(canvas);
      });
    }
    for (final z in sim.zones) {
      list.add(z.pos, () => _zoneAir(canvas, cam, soft, puffs, fire, z, t), bias: z.kind == 'smoke' ? -2 : -.3);
    }
    for (final s in sim.shots) {
      list.add(s.pos, () => _shot(canvas, cam, soft, puffs, s, t));
    }
    for (final f in sim.gifts) {
      list.add(f.pos, () => _gift(canvas, cam, soft, fire, f, t));
    }
    final won = sim.over ? (sim.result().$1 > sim.result().$2 ? 0 : 1) : -1;
    for (final s in [0, 1]) {
      final f = sim.cur(s);
      if (!f.hidden) list.add(f.pos, () => paintEmu(canvas, cam, f, t, win: s == won && f.hp > 0, soft: soft));
    }
    for (final (i, d) in sim.dust.indexed) {
      final k = (1 - d.age / d.life).clamp(0.0, 1.0), hot = d.c.r + d.c.g > 1.5 && d.c.b < .85;
      (hot ? fire : puffs).add(cam.at(d.pos, d.z), cam.scaleAt(d.pos) * d.r * (hot ? 1.1 : 2.6 - k), d.c.withValues(alpha: k * (hot ? .8 : .38)), turn: i * 1.0);
    }
    list.paint();
    puffs.flush(canvas);
    fire.flush(canvas, light: true);
    for (final s in [0, 1]) {
      _beams(canvas, cam, sim.cur(s), sim.cur(1 - s), t);
    }
    for (final x in sim.floats) {
      final tp = TextPainter(
        text: TextSpan(text: L(x.text), style: TextStyle(fontFamily: pixelFont, fontSize: x.big ? 24 : 18, color: x.color.withValues(alpha: (1.3 - x.t).clamp(0.0, 1.0)), shadows: const [Shadow(color: Color(0xDD000000), offset: Offset(2, 2))])),
        textDirection: TextDirection.ltr,
      )..layout();
      var at = cam.at(x.pos, x.z + x.t * 1.6) - Offset(tp.width / 2, tp.height / 2);
      at = Offset(at.dx.clamp(6, max(6, size.width - tp.width - 6)), at.dy);
      tp.paint(canvas, at);
    }
    paintVignette3d(canvas, size);
  }

  void _zoneGround(Canvas c, EmuZone z, double g, double t) {
    final o = z.pos * g, r = z.r * g, p = Paint(), warn = (z.age / max(.01, z.delay)).clamp(0.0, 1.0);
    Paint glow(Color a, Color b) => Paint()..shader = ui.Gradient.radial(o, r, [a, b, b.withValues(alpha: 0)], const [0, .8, 1]);
    switch (z.kind) {
      case 'crown' || 'bolt' || 'rock':
        if (z.live) return;
        c.drawCircle(o, r * (.35 + .65 * warn), glow(const Color(0x22FF5A3A), const Color(0x99FF4A2A)));
        c.drawCircle(o, r, Paint()..color = const Color(0xCCFFB43A)..style = PaintingStyle.stroke..strokeWidth = 2);
      case 'cage':
        c.drawCircle(o, r, glow(Color.fromRGBO(75, 224, 160, .15 + .3 * warn), Color.fromRGBO(75, 255, 180, .2 + .5 * warn)));
      case 'fire':
        c.drawCircle(o, r, glow(const Color(0xAA120804), const Color(0x99D8481A)));
      case 'smoke':
        c.drawCircle(o, r, glow(const Color(0x77201C2C), const Color(0x55201C2C)));
      case 'cloud':
        c.drawCircle(o, r, glow(const Color(0x88274A78), const Color(0x66274A78)));
      case 'ice':
        final k = (z.life - z.age).clamp(0.0, 1.0);
        c.drawCircle(o, r, glow(Color.fromRGBO(222, 246, 255, .85 * k), Color.fromRGBO(150, 214, 245, .7 * k)));
        for (var i = 0; i < 14; i++) {
          var q = o, a = i * .45;
          final path = Path()..moveTo(q.dx, q.dy);
          for (var j = 0; j < 4; j++) {
            a += (noise3(i * 1.0, j * 1.0) - .5) * 1.1;
            q += Offset.fromDirection(a, r * .23);
            path.lineTo(q.dx, q.dy);
          }
          c.drawPath(path, Paint()..color = Color.fromRGBO(255, 255, 255, .6 * k)..style = PaintingStyle.stroke..strokeWidth = 1.8);
        }
      case 'foam':
        c.drawCircle(o, r, glow(const Color(0xAAC6E6F5), const Color(0x88EAF9FF)));
      case 'petal':
        for (var i = 0; i < 4; i++) {
          c.drawArc(Rect.fromCircle(center: o, radius: r * (.3 + i * .22)), t * 7 + i * 1.7, 2.6, false, p..color = const Color(0x55FFC6E2)..style = PaintingStyle.stroke..strokeWidth = 7);
        }
    }
  }

  void _zoneAir(Canvas c, Cam3D cam, Soft3D g, Puffs puffs, Puffs fire, EmuZone z, double t) {
    final u = cam.scaleAt(z.pos), left = z.delay - z.age, x = z.pos.dx, y = z.pos.dy;
    switch (z.kind) {
      case 'crown':
        if (!z.live && left > .4) return;
        final h = z.live ? .1 : .1 + left.clamp(0.0, .4) * 34;
        const gold = Color(0xFFFFC22E), m = Mat(gloss: 1, shine: 30, rim: .5, metal: .5, glow: .3);
        for (var i = 0; i < 12; i++) {
          final a = i * pi / 6 + t * 2, e = a + pi / 6, d = a + pi / 12;
          V3 q(double an, double r, double zz) => (x + cos(an) * r, y + sin(an) * r, h + zz);
          g.facet([q(a, 1.3, 0), q(e, 1.3, 0), q(e, 1.4, .8), q(d, 1.55, 1.6), q(a, 1.4, .8)], gold, m, inside: (x, y, h + .4), two: true);
          if (i.isEven) g.shard(q(d, 1.42, .2), q(d, 1.5, .62), .16, const Color(0xFFE8303F), const Mat(gloss: 1, glow: .2), bias: .1);
        }
        g.flush(c);
        if (!z.live) fire.add(cam.at(z.pos, h + 1), u * 3.4, const Color(0x55FFC23A));
      case 'bolt':
        if (!z.live) {
          fire.add(cam.at(z.pos, .3), u * 1.6 * (z.age / z.delay), const Color(0x55FFF07A));
          return;
        }
        final k = 1 - ((z.age - z.delay) / z.life).clamp(0.0, 1.0);
        for (var b = 0; b < 3; b++) {
          var o = z.pos + Offset(noise3(b * 3.0, z.delay) - .5, noise3(b * 7.0, z.delay) - .5) * (b == 0 ? 0 : 5);
          final pts = [for (var i = 0; i <= 11; i++) cam.at(z.pos + (o - z.pos) * (i / 11) + Offset(noise3(i * 1.0, b * 2.0, (t * 24).floorToDouble()) - .5, noise3(i * 3.0, b * 5.0, (t * 24).floorToDouble()) - .5) * (i == 0 ? 0 : 1.7), i * 1.5)];
          _glowLine(c, pts, const Color(0xFF9FB8FF), u * (b == 0 ? .13 : .06) * k);
        }
        fire
          ..add(cam.at(z.pos, .4), u * 2.6 * k, const Color(0x99C4D2FF))
          ..add(cam.at(z.pos, 5), u * 4 * k, const Color(0x33A9BEFF));
      case 'rock':
        if (!z.live) return;
        final k = min(1.0, sin(((z.age - z.delay) / z.life).clamp(0.0, 1.0) * pi) * 1.5);
        for (var i = 0; i < 6; i++) {
          final a = i * 2.4, d = i == 0 ? 0.0 : .8 + (i % 3) * .2, p = Offset(cos(a), sin(a)) * d, h = (i == 0 ? 3.4 : 1.4 + (i % 3) * .55) * k;
          g.shard((x + p.dx, y + p.dy, -.3), (x + p.dx * 1.5 + .2, y + p.dy * 1.5, h), i == 0 ? .95 : .5, const Color(0xFF84745C), const Mat(gloss: .04, rim: .2, fur: .18), n: 6, seed: i + z.pos.dx, waist: .5);
        }
        g.flush(c);
        for (var i = 0; i < 5; i++) {
          puffs.add(cam.at(z.pos + Offset.fromDirection(i * 1.3, 1.2 + k * .6), .4 + k * .5), u * (1 + k * .6), Color.fromRGBO(168, 148, 118, .28 * k), turn: i * 1.0);
        }
      case 'cage':
        if (z.live) return;
        final grow = (z.age / .4).clamp(0.0, 1.0), near = z.age / z.delay;
        for (var i = 0; i < 10; i++) {
          final a = i * pi / 5, r = z.r * (1 - .25 * near), h = (3.6 + (i % 3) * .8) * grow;
          g.shard((x + cos(a) * r, y + sin(a) * r, -.1), (x + cos(a) * r * .72, y + sin(a) * r * .72, h), .42, const Color(0xFF17C47E), Mat(gloss: 1, shine: 26, rim: .9, glow: .1 + .55 * near * (.6 + .4 * sin(t * 26)), alpha: .82, edge: 1), n: 6, seed: i * 1.0, waist: .75);
        }
        g.flush(c);
        fire.add(cam.at(z.pos, 1.6), u * 4 * near, Color.fromRGBO(60, 255, 170, .3 * near));
      case 'trap':
        // Çelik çeneli tuzak
        for (var i = 0; i < 12; i++) {
          final a = i * pi / 6, e = a + pi / 6, m = a + pi / 12;
          V3 q(double an, double r, double h) => (x + cos(an) * r, y + sin(an) * r, h);
          g.facet([q(a, 1.0, .02), q(e, 1.0, .02), q(e, 1.12, .2), q(a, 1.12, .2)], const Color(0xFF80868F), _steel, inside: (x, y, 0), two: true);
          g.facet([q(a + .06, 1.1, .18), q(e - .06, 1.1, .18), q(m, .92, .62)], const Color(0xFFD5DAE0), _steel, inside: (x, y, 0), two: true);
        }
        g.flush(c);
      case 'fire':
        final k = 1 - z.age / z.life;
        for (var i = 0; i < 9; i++) {
          final a = (t * 1.5 + i * .113 + x * .3) % 1, s = noise3(i * 1.0, x.floorToDouble()) - .5, p = cam.at(z.pos + Offset(s * 1.7, (noise3(i * 2.0, 1) - .5) * 1.4), a * 2.5);
          fire.add(p + Offset(sin(t * 9 + i * 2) * u * .12, 0), u * (.75 - a * .55) * (.5 + .5 * k), Color.lerp(const Color(0xFFFFC63A), const Color(0xFFE02A08), a)!.withValues(alpha: (1 - a) * .85 * min(1, k * 3)));
        }
        puffs.add(cam.at(z.pos, 2.8 + sin(t + x)), u * 1.1, Color.fromRGBO(40, 34, 36, .16 * k), turn: t);
      case 'smoke':
        final fade = min(1.0, min(z.age * 3, z.life - z.age)).clamp(0.0, 1.0), own = Puffs();
        for (var i = 0; i < 34; i++) {
          final a = i * 2.4 + t * (i.isEven ? .3 : -.22), q = z.pos + Offset.fromDirection(a, z.r * sqrt(i / 34)), h = .7 + (i * 7 % 5) * .75 + sin(t + i) * .2;
          own.add(cam.at(q, h), u * (1.7 + i % 4 * .3), Color.lerp(const Color(0xFF2B2A38), const Color(0xFF8D90A6), h / 5)!.withValues(alpha: .34 * fade), turn: i + t * .3);
        }
        own.flush(c, cloud: true);
      case 'cloud':
        final own = Puffs(), o = cam.at(z.pos, 6.8), rain = Paint()..strokeCap = StrokeCap.round;
        for (var i = 0; i < 34; i++) {
          final k = (t * 2.6 + noise3(i * 1.0, 7)) % 1, q = z.pos + Offset.fromDirection(i * 2.4, 1.9 * sqrt(i / 34)), a = cam.at(q, 6 * (1 - k)), b = cam.at(q, 6 * (1 - k) + .8);
          c.drawLine(a, b, rain..color = const Color(0x99BFE0FF)..strokeWidth = u * .045);
          if (k > .9) puffs.add(cam.at(q, .1), u * .3, const Color(0x88DDF0FF));
        }
        for (var i = 0; i < 24; i++) {
          final a = i * 2.4, r = sqrt(i / 24), d = Offset(cos(a) * r * 2.3 * u, sin(a) * r * .75 * u);
          own.add(o + d + Offset(sin(t + i) * u * .06, 0), u * (1.35 - r * .4), Color.lerp(const Color(0xFFB4BFD2), const Color(0xFF3B4459), ((d.dy / u + .75) / 1.5).clamp(0.0, 1.0))!.withValues(alpha: .7), turn: i * 1.0);
        }
        own.flush(c, cloud: true);
        if ((t * 1.7 + z.pos.dx) % 1 < .08) fire.add(o, u * 3.2, const Color(0x88DDE8FF));
      case 'foam':
        for (var i = 0; i < 40; i++) {
          final q = z.pos + Offset.fromDirection(i * 2.4 + t * .05, z.r * sqrt(i / 40)), r = .16 + (i * 7 % 5) * .07, wob = sin(t * 2 + i) * .06;
          _sphere(g, (q.dx, q.dy, r * .6 + wob), r, Colors.white, const Mat(gloss: .9, shine: 26, rim: .7, glow: .55, alpha: .5, edge: 1), 8, 5);
        }
        g.flush(c);
      case 'petal':
        for (var i = 0; i < 46; i++) {
          final k = (i / 46 + t * .22) % 1, a = i * 2.4 + t * (7 - k * 3), r = z.r * (.25 + .75 * k), q = z.pos + Offset.fromDirection(a, r), h = .3 + k * 6 + sin(i * 3.0) * .4, s = .2 + (i % 3) * .05;
          final e = Offset.fromDirection(a + t * 3 + i, s), n = Offset(-e.dy, e.dx) * .6, up = sin(t * 9 + i) * s;
          g.facet([(q.dx - e.dx, q.dy - e.dy, h - up), (q.dx + n.dx, q.dy + n.dy, h), (q.dx + e.dx, q.dy + e.dy, h + up), (q.dx - n.dx, q.dy - n.dy, h)], i % 3 == 0 ? const Color(0xFFFFE3F0) : const Color(0xFFFF8DBE), const Mat(gloss: .2, glow: .7), two: true);
        }
        g.flush(c);
        for (var i = 0; i < 10; i++) {
          puffs.add(cam.at(z.pos + Offset.fromDirection(t * 6 + i * .63, z.r * .8), .4 + i * .5), u * 1.2, const Color(0x22FFD6EA), turn: t + i);
        }
    }
  }

  void _shot(Canvas c, Cam3D cam, Soft3D g, Puffs puffs, EmuShot s, double t) {
    final u = cam.scaleAt(s.pos), o = (s.pos.dx, s.pos.dy, s.z), v = s.vel / max(.01, s.vel.distance), f = (v.dx, v.dy, 0.0), sd = (-v.dy, v.dx, 0.0);
    V3 at(double a, double b, double h) => add3(o, (f.$1 * a + sd.$1 * b, f.$2 * a + sd.$2 * b, h));
    if (s.kind != 'wave') {
      final p = cam.at(s.pos), r = u * s.r;
      c.drawOval(Rect.fromCenter(center: p, width: r * 2, height: r * .7), Paint()..color = const Color(0x44000000));
    }
    switch (s.kind) {
      case 'carrot':
        g.surface(10, 8, (a, k) {
          final r = .42 * sin(pow(k, .55) * pi * .5) * (1 + .05 * sin(k * 40)), an = a * 2 * pi + t * 6;
          return at(1.2 - k * 2.2, cos(an) * r, sin(an) * r);
        }, (a, k, _) => (k * 14).floor() % 4 == 0 ? const Color(0xFFD9661A) : const Color(0xFFFF8A2A), const Mat(gloss: .35, rim: .4), inside: at(.1, 0, 0), two: false);
        for (var i = 0; i < 6; i++) {
          final a = i * pi / 3 + t * 6;
          g.shard(at(-.95, 0, 0), at(-1.8, cos(a) * .42, sin(a) * .42), .1, const Color(0xFF4CAF45), const Mat(rim: .4), n: 4);
        }
        g.flush(c);
        puffs.add(cam.at(s.pos - v * 1.6, s.z), u * .6, const Color(0x33FFE0B0));
      case 'pit':
        _sphere(g, o, .34, const Color(0xFF7A2F1C), const Mat(gloss: .8, shine: 24, rim: .4), 9, 6);
        g.flush(c);
        for (var i = 1; i < 4; i++) {
          puffs.add(cam.at(s.pos - v * (i * .45), s.z), u * (.34 - i * .06), Color.fromRGBO(255, 90, 100, .3 / i));
        }
      case 'bubble':
        _sphere(g, o, s.r, const Color(0xFFA8E4FF), const Mat(alpha: .06, edge: 1, gloss: 1.2, shine: 50, rim: 1), 20, 14);
        g.flush(c);
      case 'fist':
        final d = s.back ? -1.0 : 1.0, m = const Mat(gloss: 1, shine: 34, rim: .4, metal: .85);
        const gold = Color(0xFFFFC02A);
        void lump(double a, double b, double h, double rx, double ry, double rz) => g.surface(12, 9, (i, j) {
          final an = i * 2 * pi, k = (j - .5) * pi, ck = pow(cos(k).abs(), .75).toDouble(), sk = sin(k).sign * pow(sin(k).abs(), .75);
          return at(d * (a + cos(an).sign * pow(cos(an).abs(), .75) * ck * rx), b + sin(an).sign * pow(sin(an).abs(), .75) * ck * ry, h + sk * rz);
        }, (_, _, _) => gold, m, inside: at(d * a, b, h), two: false);
        lump(0, 0, 0, 1.0, .95, .95);
        for (var i = 0; i < 4; i++) {
          lump(.75, (i - 1.5) * .46, .12, .45, .26, .62);
        }
        lump(.35, -.95, -.15, .62, .28, .32);
        lump(-1.15, 0, 0, .5, .7, .7);
        g.flush(c);
        for (var i = 1; i < 6; i++) {
          puffs.add(cam.at(s.pos - v * (i * .8), s.z), u * (1.3 - i * .15), Color.fromRGBO(255, 214, 110, .22 / i), turn: i * 1.0);
        }
      case 'wave':
        _wave(c, cam, g, s, t);
    }
  }

  /// Kırılan deniz dalgası: arkadan yükselir, tepesi öne kıvrılır, içi ışığı
  /// geçirir; köpük tepede ve dipte toplanır, serpinti savrulur.
  void _wave(Canvas c, Cam3D cam, Soft3D g, EmuShot s, double t) {
    final v = s.vel / max(.01, s.vel.distance), n = Offset(-v.dy, v.dx), k = min(1.0, min(s.age * 4, (s.life - s.age) * 3)).clamp(0.0, 1.0), kk = k * k * (3 - 2 * k), u = cam.scaleAt(s.pos);
    // Kesit: (ileri, yükseklik); arka etekten kıvrımın ucuna, oradan içine
    const cut = [(-5.2, .0), (-4.0, .35), (-2.9, 1.1), (-1.9, 2.3), (-1.0, 3.45), (-.1, 4.25), (.85, 4.45), (1.65, 4.05), (2.05, 3.3), (1.75, 2.95), (1.1, 3.2), (.35, 2.9), (-.2, 2.1), (-.2, 1.2), (.35, .5), (1.5, .08)];
    (double, double) prof(double q) {
      final a = q * (cut.length - 1), i = min(a.floor(), cut.length - 2), f = a - i;
      (double, double) p(int j) => cut[j.clamp(0, cut.length - 1)];
      double cr(double a, double b, double c, double d) => .5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f * f * f);
      final (w, x, y, z) = (p(i - 1), p(i), p(i + 1), p(i + 2));
      return (cr(w.$1, x.$1, y.$1, z.$1), cr(w.$2, x.$2, y.$2, z.$2));
    }

    double tall(double x) => kk * (1 - pow(x.abs(), 2.6) * .72) * (1 + .1 * sin(x * 5 + t * 5) + .06 * sin(x * 11 - t * 7));
    V3 at(double a, double b) {
      final (f, h) = prof(a);
      final x = b * 2 - 1, e = tall(x), lag = -x * x * 1.5 + sin(x * 4 + t * 3) * .22;
      final rip = .07 * sin(a * 34 + x * 9 - t * 12) * (1 - a) + .05 * sin(x * 26 + a * 11 + t * 9);
      final p = s.pos + v * (f * (.6 + .4 * e) + lag) + n * (x * 4.3);
      return (p.dx, p.dy, max(.02, h * e + rip));
    }

    g.surface(34, 22, at, (a, b, p) {
      final (_, h) = prof(a);
      final thin = (h / 4.4).clamp(0.0, 1.0), x = b * 2 - 1;
      // Derin su koyu lacivert, inceldiği tepe turkuaz; köpük damarları
      var col = Color.lerp(const Color(0xFF06385E), const Color(0xFF1C9DB8), thin * thin)!;
      if (a > .6) col = Color.lerp(col, const Color(0xFF3FD0CC), .35 * thin)!;
      final lace = noise3((a * 30).roundToDouble(), (b * 26 + t * 2).roundToDouble()), crest = exp(-pow((a - .5) * 11, 2)), foot = a > .9 ? 1.0 : (a < .05 ? .6 : 0.0);
      final foam = (crest * (.75 + lace * .5) + foot * .8 + (lace > .8 && a < .45 ? .3 : 0) + pow(x.abs(), 6) * .6).clamp(0.0, 1.0);
      return Color.lerp(col, const Color(0xFFF6FCFF), foam)!;
    }, const Mat(gloss: .85, shine: 46, rim: .55, alpha: .97));
    g.flush(c);
    // Tepeden savrulan serpinti ve dipteki köpük
    final own = Puffs();
    for (var i = 0; i < 90; i++) {
      final b = noise3(i * 1.0, 2), x = b * 2 - 1, life = (t * (1.1 + noise3(i * 1.0, 5)) + noise3(i * 1.0, 9)) % 1, e = tall(x);
      if (i < 52) {
        final p = s.pos + v * (1.3 + life * 1.6 - x * x * 1.5) + n * (x * 4.3 + sin(i * 1.0) * life);
        own.add(cam.at(p, max(.05, 4.35 * e + (.5 + noise3(i * 1.0, 3)) * life * 1.2 - 5 * life * life)), u * (.42 - life * .3) * (.6 + noise3(i * 1.0, 8)), Color.fromRGBO(245, 252, 255, (1 - life) * .75 * k), turn: i * 1.0);
      } else {
        final p = s.pos + v * (1.4 + life * .8 - x * x * 1.5) + n * (x * 4.4);
        own.add(cam.at(p, .15 + sin(life * pi) * .5), u * (.5 + life * .5), Color.fromRGBO(238, 249, 255, (1 - life) * .6 * k), turn: i * 1.0);
      }
    }
    own.flush(c, cloud: true);
  }

  static void _sphere(Soft3D g, V3 o, double r, Color c, Mat m, int u, int v) => g.grid(u, v, (i, j) {
    final a = i * 2 * pi / u, t = (j / v - .5) * pi, d = (cos(a) * cos(t), sin(a) * cos(t), sin(t));
    return (add3(o, mul3(d, r)), d, c);
  }, m);

  static final _shapes = <String, List<Offset>>{
    'heart': [for (var i = 0; i < 20; i++) () { final a = i * pi / 10; return Offset(pow(sin(a), 3).toDouble() * .8, (13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a)) / 20); }()],
    'bolt': const [Offset(.15, .9), Offset(-.5, -.1), Offset(-.06, -.1), Offset(-.2, -.9), Offset(.5, .2), Offset(.06, .2), Offset(.4, .9)],
    'star': [for (var i = 0; i < 10; i++) Offset.fromDirection(pi / 2 + i * pi / 5, i.isEven ? .92 : .4)],
    'shield': const [Offset(0, .85), Offset(.4, .7), Offset(.7, .68), Offset(.68, .05), Offset(.45, -.45), Offset(0, -.88), Offset(-.45, -.45), Offset(-.68, .05), Offset(-.7, .68), Offset(-.4, .7)],
  };

  /// Adaya düşen ödül: dönen, parlak, kalın bir madalyon.
  void _gift(Canvas c, Cam3D cam, Soft3D g, Puffs fire, EmuGift f, double t) {
    final h = 1.5 + max(0.0, .6 - f.age) * 14 + sin(t * 3) * .15, u = cam.scaleAt(f.pos), pts = _shapes[f.kind]!, a = t * 2.4, ax = Offset(cos(a), sin(a)), n = Offset(-ax.dy, ax.dx);
    final col = switch (f.kind) { 'heart' => const Color(0xFFFF3B55), 'bolt' => const Color(0xFFFFC21E), 'star' => const Color(0xFFFF7A2A), _ => const Color(0xFF3FA2FF) };
    c.drawOval(Rect.fromCenter(center: cam.at(f.pos), width: u * 1.5, height: u * .5), Paint()..color = const Color(0x66000000));
    V3 q(Offset p, double d, [double k = 1]) => (f.pos.dx + ax.dx * p.dx * k + n.dx * d, f.pos.dy + ax.dy * p.dx * k + n.dy * d, h + p.dy * k);
    final o = q(Offset.zero, 0);
    const m = Mat(gloss: 1, shine: 26, rim: .7, glow: .22);
    for (var i = 0; i < pts.length; i++) {
      final p = pts[i], e = pts[(i + 1) % pts.length];
      g.facet([q(p, -.16), q(e, -.16), q(e, .16), q(p, .16)], Color.lerp(col, Colors.black, .25)!, m, inside: o, two: true);
      for (final s in [-1.0, 1.0]) {
        g.facet([q(p, .16 * s), q(e, .16 * s), q(e, .26 * s, .6), q(p, .26 * s, .6)], col, m, inside: o, two: true);
        g.facet([q(p, .26 * s, .6), q(e, .26 * s, .6), q(Offset.zero, .27 * s)], Color.lerp(col, Colors.white, .15)!, m, inside: o, two: true);
      }
    }
    g.flush(c);
    fire.add(cam.at(f.pos, h), u * 1.9, col.withValues(alpha: .28 + .08 * sin(t * 5)));
  }

  static void _glowLine(Canvas c, List<Offset> pts, Color col, double w) {
    final path = Path()..addPolygon(pts, false), p = Paint()..style = PaintingStyle.stroke..strokeJoin = StrokeJoin.round..strokeCap = StrokeCap.round..blendMode = BlendMode.plus;
    for (final (k, a) in const [(6.0, .1), (3.6, .18), (2.0, .4)]) {
      c.drawPath(path, p..color = col.withValues(alpha: a)..strokeWidth = w * k);
    }
    c.drawPath(path, p..color = Colors.white..strokeWidth = w * .8);
  }

  /// Rakibe uzanan ışınlar: uzay ışını, lazer, elektrik.
  void _beams(Canvas c, Cam3D cam, EmuFighter f, EmuFighter o, double t) {
    if (f.act != EmuAct.power) return;
    final u = cam.scaleAt(f.pos), eye = cam.at(f.pos + Offset.fromDirection(f.face, .7), f.z + 3.4), glow = Puffs();
    switch (f.id) {
      case 'zibo' when f.hit:
        final a = cam.at(o.pos, o.z + 2);
        for (var i = 0; i < 3; i++) {
          final d = a - eye, n = Offset(-d.dy, d.dx) / max(1, d.distance);
          _glowLine(c, [for (var j = 0; j <= 16; j++) eye + d * (j / 16) + n * sin(j * .9 + t * 22 + i * 2.1) * u * .3 * sin(j / 16 * pi)], const Color(0xFF3CF0B8), u * .09);
        }
        glow
          ..add(a, u * 3, const Color(0x6638F0B0))
          ..add(eye, u * .9, const Color(0xAA9FFFE0));
      case 'neon' when f.t > .25 && f.t < 1.6:
        final a = cam.at(f.pos + Offset.fromDirection(f.face, 11), 1.6);
        _glowLine(c, [eye, a], const Color(0xFFFF2FCB), u * .16);
        glow
          ..add(eye, u * 1.2, const Color(0xCCFF7FE0))
          ..add(a, u * 1.8, const Color(0x99FF4FD8));
      case 'bip' when f.t > .25 && (f.t - .25) % .32 < .18:
        for (var i = 0; i < 9; i++) {
          final a = i * pi / 4.5 + f.t * 5, s = (t * 30).floorToDouble();
          _glowLine(c, [for (var j = 0; j < 8; j++) cam.at(f.pos + Offset.fromDirection(a + (noise3(j * 1.0, i * 1.0, s) - .5) * .5, .4 + j * .66), 2.4 + (noise3(j * 2.0, i * 3.0, s) - .5) * 2.2 - j * .2)], const Color(0xFF58B8FF), u * .06);
        }
        glow.add(cam.at(f.pos, 2.4), u * 4, const Color(0x5558B8FF));
    }
    glow.flush(c, light: true);
  }

  @override
  bool shouldRepaint(covariant _EmuPainter old) => true;
}

final _kuklalar = Expando<(Outfit?, Kukla?)>();

/// Dövüşçünün mağazadaki 3B modeli; hazır değilse null döner, bitince [hazir]
/// çağrılır (o ana dek eski çizim görünür).
Kukla? emuKukla(EmuFighter b, [VoidCallback? hazir]) {
  if (!Kukla.hazir) return null;
  final var_ = _kuklalar[b];
  if (var_ != null && var_.$1 == b.outfit) return var_.$2;
  final o = b.outfit;
  _kuklalar[b] = (o, var_?.$2);
  Kukla.karakter(b.c, o, dovus: true).then((k) {
    if (b.outfit != o) return;
    _kuklalar[b] = (o, k);
    hazir?.call();
  });
  return var_?.$2;
}

/// Dövüşçüyü üç boyutlu çizer; üstündeki etki (buz, balon, ateş, kalkan…) görünür.
void paintEmu(Canvas canvas, Cam3D cam, EmuFighter b, double time, {bool win = false, Soft3D? soft}) {
  final g = soft ?? Soft3D(cam), u = cam.scaleAt(b.pos) * b.scale, k = b.scale;
  g.flash = b.flash > 0 ? .55 : 0;
  if (!win) {
    final (c, a) = b.has(EmuFx.freeze) ? (const Color(0xFFBDEBFF), .6) : b.has(EmuFx.burn) ? (const Color(0xFFE0581E), .3) : b.has(EmuFx.poison) ? (const Color(0xFF6B4FA0), .35) : b.has(EmuFx.charm) ? (const Color(0xFFFF7AC0), .25) : b.has(EmuFx.rage) ? (const Color(0xFFFF3A2A), .2) : (Colors.black, 0.0);
    g
      ..tint = a > 0 ? c : null
      ..tintK = a;
  }
  final ghost = b.has(EmuFx.smoke) && !win;
  if (ghost) canvas.saveLayer(null, Paint()..color = const Color(0x3DFFFFFF));
  final body = _EmuBody(g, b, time, win), kukla = emuKukla(b);
  if (kukla == null) {
    body.draw();
    g.flush(canvas);
  } else {
    // Darbe parlaması ve etki rengi bütün modelin üstüne biner.
    final t = g.flash > 0 ? Colors.white : g.tint, q = g.flash > 0 ? g.flash : g.tintK;
    if (t != null) {
      final o = cam.at(b.pos, b.z + 2 * k);
      canvas.saveLayer(Rect.fromCircle(center: o, radius: u * 6), Paint()
        ..colorFilter = ColorFilter.matrix([1 - q, 0, 0, 0, t.r * q * 255, 0, 1 - q, 0, 0, t.g * q * 255, 0, 0, 1 - q, 0, t.b * q * 255, 0, 0, 0, 1, 0]));
    }
    kukla.cizPoz(canvas, cam, body.poz());
    if (t != null) canvas.restore();
  }
  if (ghost) canvas.restore();
  g
    ..flash = 0
    ..tint = null;
  final fire = Puffs(), mist = Puffs(), mid = b.z + 2.2 * k, o = (b.pos.dx, b.pos.dy, mid);
  Offset at(V3 p) => cam.at(Offset(p.$1, p.$2), p.$3);
  void flames(V3 p, double r, int n, double seed, [Color hot = const Color(0xFFFFC63A), Color cold = const Color(0xFFE0300A)]) {
    for (var i = 0; i < n; i++) {
      final a = (time * 1.7 + i / n + seed) % 1;
      fire.add(at(p) + Offset(sin(time * 8 + i * 2 + seed) * u * .1, -a * u * r * 2.2), u * r * (1 - a * .75), Color.lerp(hot, cold, a)!.withValues(alpha: (1 - a) * .55));
    }
  }

  switch (b.id) {
    case 'kor':
      flames(body.at(body.hp(0, -.1, .55)), .34, 7, 0);
      for (final h in body.hand) {
        flames(body.at(h), .24, 4, h.$1);
      }
    case 'gece' || 'duman':
      for (var i = 0; i < 6; i++) {
        final a = (time * .5 + i / 6) % 1;
        mist.add(at((b.pos.dx + sin(i * 2.0) * .8, b.pos.dy + cos(i * 2.0) * .8, b.z + .3 + a * 1.6)), u * (.5 + a * .5), (b.id == 'gece' ? const Color(0xFF5A3FD0) : const Color(0xFF6D7080)).withValues(alpha: (1 - a) * .22), turn: i + time);
      }
    case 'simsek' || 'neon':
      for (final h in body.hand) {
        fire.add(at(body.at(h)), u * .75, (b.id == 'neon' ? const Color(0xFF39FF9E) : const Color(0xFFFFE04A)).withValues(alpha: .25 + .12 * sin(time * 17)));
      }
  }
  if (b.act == EmuAct.power) {
    final c = Color(b.c.body);
    for (final h in body.hand) {
      fire.add(at(body.at(h)), u * (1.0 + .2 * sin(time * 30)), Color.lerp(c, Colors.white, .3)!.withValues(alpha: .55));
    }
    if (b.id == 'roket' && b.t > .3) {
      for (var i = 0; i < 9; i++) {
        final p = body.at(add3(body.hip, (i.isEven ? -.2 : .2, -.5, -.2 - i * .22)));
        fire.add(at(p), u * (.62 - i * .05), Color.lerp(const Color(0xFFFFF2B0), const Color(0xFFFF4A10), i / 8)!.withValues(alpha: .7));
      }
    }
  }
  // Hızlı vuruşun havada bıraktığı iz
  if (!win && (b.act == EmuAct.jab && b.q > .1 && b.q < .6 || b.act == EmuAct.heavy && b.t > .26)) {
    final n = (b.act == EmuAct.jab && b.stage == 0) == body.mirror ? 1 : 0;
    final p = b.act == EmuAct.heavy ? body.foot[n] : body.hand[n], s = b.act == EmuAct.heavy ? body.hips[n] : body.shoulder[n];
    for (var i = 0; i < 5; i++) {
      fire.add(at(body.at(mix3(p, s, i * .16))), u * (.34 - i * .04), Color.fromRGBO(255, 236, 200, .2 - i * .03));
    }
  }
  if (b.has(EmuFx.burn) && !win) flames((b.pos.dx, b.pos.dy, b.z + 1.8), .5, 8, .3);
  mist.flush(canvas, cloud: true);
  fire.flush(canvas, light: true);
  if (win || b.act == EmuAct.dead) return;
  if (b.act == EmuAct.guard || b.barrier > 0) {
    final col = b.act == EmuAct.guard ? Color.lerp(const Color(0xFFFF4A3A), const Color(0xFF5FC0FF), b.guard)! : const Color(0xFFFFD23A);
    _EmuPainter._sphere(g, o, 2.35 * k, col, const Mat(alpha: .03, edge: .8, gloss: .5, shine: 40, rim: .5, glow: .6), 20, 13);
  }
  if (b.has(EmuFx.reflect)) {
    // İstiridye kabuğu: arkadan açılan inci yelpaze
    final f = Offset.fromDirection(b.face), r = Offset(-f.dy, f.dx);
    g.surface(18, 6, (a, v) {
      final an = pi * (a * 1.24 - .12), rad = (.3 + v * 2.5) * (1 + .05 * cos(a * 18 * pi)), p = b.pos - f * (.85 - v * v * .7) + r * (cos(an) * rad);
      return (p.dx, p.dy, b.z + .6 + sin(an) * rad * 1.25);
    }, (a, v, _) => (a * 18).round().isEven ? const Color(0xFFF6EDFF) : const Color(0xFFD9C2F2), const Mat(gloss: 1, shine: 20, rim: .8, alpha: .8));
  }
  if (b.has(EmuFx.bubble)) _EmuPainter._sphere(g, o, 2.6 * k, const Color(0xFFA8E4FF), const Mat(alpha: .05, edge: 1, gloss: 1.2, shine: 50, rim: 1), 22, 15);
  if (b.has(EmuFx.freeze)) {
    for (var i = 0; i < 11; i++) {
      final a = i * 2.4, r = i < 6 ? 1.15 : .75, h = i < 6 ? 1.6 + (i % 3) * .8 : 3.6 + (i % 2) * .7;
      g.shard((b.pos.dx + cos(a) * r, b.pos.dy + sin(a) * r, b.z - .1), (b.pos.dx + cos(a) * r * 1.15, b.pos.dy + sin(a) * r * 1.15, b.z + h), .62, const Color(0xFFBFEFFF), const Mat(alpha: .3, edge: 1, gloss: 1.2, shine: 30, rim: 1), n: 6, seed: i * 1.0, waist: .8);
    }
  }
  if (b.has(EmuFx.stun) || b.has(EmuFx.confuse) || b.has(EmuFx.blind)) {
    final p = body.at(add3(body.head, (0, 0, .95)));
    for (var i = 0; i < 4; i++) {
      final a = time * 5 + i * pi / 2, q = (p.$1 + cos(a) * .85, p.$2 + sin(a) * .85, p.$3);
      g.shard((q.$1, q.$2, q.$3 - .17), (q.$1, q.$2, q.$3 + .2), .15, const Color(0xFFFFD84A), const Mat(gloss: 1, glow: .5), n: 4, waist: .5);
    }
  }
  g.flush(canvas);
  if (b.has(EmuFx.charm)) {
    for (var i = 0; i < 3; i++) {
      final a = (time * .7 + i / 3) % 1, c = at((b.pos.dx, b.pos.dy, b.z + 4 + a * 1.3)) + Offset((i - 1) * u * .7 + sin(time * 3 + i) * u * .15, 0), path = Path();
      for (final (j, p) in _EmuPainter._shapes['heart']!.indexed) {
        final q = c + Offset(p.dx, -p.dy) * u * .32;
        j == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(path..close(), Paint()..shader = ui.Gradient.radial(c - Offset(u * .1, u * .12), u * .4, [Color.fromRGBO(255, 190, 220, 1 - a), Color.fromRGBO(226, 40, 110, 1 - a)]));
    }
  }
}

/// Bulutların üstündeki ada: güneş, hacimli bulut denizi ve kaya kütlesi.
void _skyIsland(Canvas canvas, Size size, Cam3D cam, double time, double r) {
  const c = EmuSim.center;
  canvas.drawRect(
    Offset.zero & size,
    Paint()
      ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1C3F7E), Color(0xFF5B8FD0), Color(0xFFF2C6A2), Color(0xFFE7D9D6), Color(0xFF8FA9CC)], stops: [0, .24, .44, .56, 1]).createShader(Offset.zero & size),
  );
  final light = Puffs(), far = Puffs(), sun = Offset(size.width * .2, size.height * .3), m = max(size.width, size.height);
  light
    ..add(sun, m * .34, const Color(0x3AFFC080))
    ..add(sun, m * .1, const Color(0x66FFE0A8))
    ..add(sun, m * .035, const Color(0xFFFFF2D0));
  light.flush(canvas, light: true);
  // Ufukta ve aşağıda bulut denizi
  for (var i = 0; i < 44; i++) {
    final low = i >= 14, p = c + Offset.fromDirection(i * 2.39996 + time * .008, low ? 17.0 + (i % 10) * 4 : 40.0 + i * 2), z = low ? -11.0 - (i % 4) * 2 : 4.0 + (i * 5 % 9);
    if (cam.depth(p, z) < cam.dist * .35) continue;
    final o = cam.at(p, z), k = cam.scaleAt(p, z) * (low ? 5.5 : 3.6);
    if (o.dx < -k * 3 || o.dx > size.width + k * 3) continue;
    for (var j = 0; j < 5; j++) {
      final d = Offset((j - 2) * k * .62, -sin((j + 1) / 6 * pi) * k * .35 + noise3(i * 1.0, j * 1.0) * k * .2);
      far.add(o + d + Offset(0, k * .28), k * (.8 + noise3(j * 1.0, i * 1.0) * .4), Color.fromRGBO(150, 160, 190, low ? .5 : .35), turn: i + j * 1.0);
      far.add(o + d, k * (.72 + noise3(j * 2.0, i * 1.0) * .4), Color.lerp(const Color(0xFFFFFFFF), const Color(0xFFFFE2CC), (i % 5) / 4)!.withValues(alpha: low ? .6 : .5), turn: i * 2 + j * 1.0);
    }
  }
  far.flush(canvas, cloud: true);
  // Adanın kaya kütlesi: aşağı doğru daralır, katman katman ve girintili
  final g = Soft3D(cam), front = Offset(-cam.fx, -cam.fy).direction;
  g.surface(24, 7, (s, v) {
    final a = front - pi * .56 + s * pi * 1.12, n = noise3((s * 24).round() * 1.0, (v * 7).round() * 1.0), h = -pow(v, 1.15) * 9.0;
    final k = r * (v == 0 ? 1 : (1.0 - pow(v, 1.5) * .72)) + (v == 0 ? 0 : (n - .5) * 1.1);
    return (c.dx + cos(a) * k, c.dy + sin(a) * k, h + (v > 0 ? (n - .5) * .5 : 0));
  }, (s, v, p) {
    final n = noise3((s * 24).floorToDouble(), (v * 7).floorToDouble(), 2);
    if (v < .12) return Color.lerp(const Color(0xFF938E83), const Color(0xFFA09A8E), n)!;
    if (v < .24 && n > .75) return Color.lerp(const Color(0xFF4F7336), const Color(0xFF6E9448), n)!;
    return Color.lerp(const Color(0xFF7A6250), const Color(0xFF8A7060), n)!;
  }, const Mat(gloss: .03, rim: .25), inside: (c.dx, c.dy, -4), two: false, flat: true);
  g.flush(canvas);
}
