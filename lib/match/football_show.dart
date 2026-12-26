part of 'football_match.dart';

/// Futbol maçının yayın havası: çıkış töreni, gol sevinci, ağır çekim tekrar,
/// hava durumu, saha kenarı ve çim izleri. Hepsi görüntüdür; oyunun kurallarını
/// ve çevrimiçi mesajların biçimini değiştirmez.

/// Gol sevinci ve tekrarın süresi (oyun saniyesi).
const _cheerSeconds = 1.6, _replaySeconds = 2.7;

/// Tanıtım: takımlar sahaya çıkar, ardından kadrolar ve geri sayım.
const _walkSeconds = 3.2 * _pace;

enum MatchWeather { clear, rain, snow }

/// Tekrar kaydının bir karesi: oyuncular (konum, yön, koşu, yatış) ve top.
class _Shot {
  _Shot(_Sim s, this.dt)
    : owner = s._ix(s.owner),
      ball = s.ball,
      z = s.ballZ,
      spin = s.ballSpin,
      ps = [for (final p in s.players) (p.pos, p.face, p.run, p.moved, p.dive)];
  final double dt;
  final int owner;
  final Offset ball;
  final double z, spin;
  final List<(Offset, Offset, double, double, double)> ps;
}

/// Maçın son saniyelerini kaydeder, golden sonra ağır çekimde oynatır. Her
/// telefon kendi gördüğünü kaydeder: çevrimiçinde ek mesaj gerekmez.
class _Replay {
  static const keep = 2.6, tail = 0.35;
  final _ring = <_Shot>[];
  double _len = 0;
  List<_Shot>? _clip;
  double _goalAt = -1, _pos = 0;
  _Sim? ghost;
  Offset focus = Offset.zero;
  bool get on => ghost != null;

  /// Golden bu yana geçen gerçek süre (-1: gol yok).
  double get sinceGoal => _goalAt;

  void clear() {
    _ring.clear();
    _len = 0;
    _clip = null;
    _goalAt = -1;
    ghost = null;
  }

  void goal() {
    _goalAt = 0;
    ghost = null;
    _clip = null;
  }

  void stop() {
    ghost = null;
    _clip = null;
    _goalAt = -1;
  }

  /// Her görüntü karesinde; [dt] gerçek saniye.
  void tick(_Sim s, double dt) {
    final live = s.pause <= 0 && s.intro <= 0 && !s.pens && !s.over;
    if (_goalAt < 0) {
      if (live) _record(s, dt);
      return;
    }
    _goalAt += dt;
    if (_goalAt < tail) _record(s, dt);
    if (live || s.pens || s.over) {
      stop();
      _ring.clear();
      _len = 0;
      return;
    }
    if (ghost == null) {
      if (_clip == null && _goalAt >= _cheerSeconds / _pace && s.pause > 1.2 && _ring.length > 20) {
        _clip = List.of(_ring);
        _ring.clear();
        _len = 0;
        _pos = 0;
        ghost = _Sim(s.me, s.rival, pitch: s.pitch)
          ..intro = 0
          ..ghost = true
          ..weather = s.weather;
        focus = _clip!.first.ball;
      }
      if (ghost == null) return;
    }
    // Gole yaklaştıkça yavaşlar
    final clip = _clip!, total = clip.fold(0.0, (a, f) => a + f.dt);
    _pos += dt * (_pos < total - 1.3 ? 1.0 : 0.55);
    var t = 0.0, i = 0;
    while (i < clip.length - 2 && t + clip[i + 1].dt < _pos) {
      t += clip[++i].dt;
    }
    _pose(clip, i, ((_pos - t) / max(1e-3, clip[i + 1].dt)).clamp(0.0, 1.0), s);
  }

  void _record(_Sim s, double dt) {
    _ring.add(_Shot(s, dt));
    _len += dt;
    while (_len > keep && _ring.length > 1) {
      _len -= _ring.removeAt(0).dt;
    }
  }

  void _pose(List<_Shot> clip, int i, double k, _Sim s) {
    final g = ghost!, a = clip[i], b = clip[i + 1];
    Offset mix(Offset x, Offset y) => (x - y).distance > 6 ? y : Offset.lerp(x, y, k)!;
    for (var n = 0; n < g.players.length; n++) {
      final p = g.players[n], u = a.ps[n], v = b.ps[n];
      p
        ..pos = mix(u.$1, v.$1)
        ..face = v.$2
        ..run = u.$3 + (v.$3 - u.$3) * k
        ..moved = v.$4
        ..dive = v.$5;
    }
    g
      ..ball = mix(a.ball, b.ball)
      ..ballZ = a.z + (b.z - a.z) * k
      ..ballSpin = a.spin + (b.spin - a.spin) * k
      ..owner = b.owner < 0 ? null : g.players[b.owner]
      ..goals.clear()
      ..goals.addAll(s.goals)
      ..score0 = s.score0
      ..score1 = s.score1
      ..clock = s.clock
      ..fx = s.fx;
    g.trail
      ..clear()
      ..addAll([
        if (b.owner < 0)
          for (var j = max(0, i - 7); j <= i; j++)
            if (clip[j].owner < 0) clip[j].ball,
      ]);
    focus = Offset.lerp(focus, g.ball, 0.12)!;
  }
}

extension _Show on _Sim {
  void debugShotOnGoal() {
    intro = 0;
    kickoff(0);
    for (final p in players) {
      if (p.team == 1) p.pos = p.gk ? const Offset(kW / 2 + 5, 2) : Offset(6.0 + p.slot * 4, 30);
    }
    final p = players.first..pos = const Offset(kW / 2 - 6, 17);
    kick(p, const Offset(kW / 2 - 3.5, 0), 24, lift: 4);
    noPickup = 3;
  }

  /// Golü atan oyuncu (kendi kalesineyse null).
  _P? get star {
    if (goals.isEmpty) return null;
    final g = goals.last;
    for (final p in players) {
      if (p.team == g.team && p.label == g.name) return p;
    }
    return null;
  }

  /// Çıkış töreni: iki takım tünelden (soldan) orta sahaya yürür, yan yana dizilir.
  void walkOut(double dt) {
    final t = _introSeconds - intro;
    for (final p in players) {
      final y = kH / 2 + (p.team == 0 ? 2.6 : -2.6);
      final rank = p.gk ? 1 : (p.slot + (p.slot > 0 ? 1 : 0)); // kaptan önde, kaleci ikinci
      final end = kW / 2 + 10 - rank * 4.8;
      final x = min(end, -2.5 - rank * 4.8 + t * 17);
      p.moved = x < end ? 17 * dt : 0;
      p.run += p.moved * 1.5;
      p.pos = Offset(x, y);
      p.face = x < end ? const Offset(1, 0) : const Offset(0, 1);
    }
  }

  /// Gol sevinci: golcü köşeye koşar, arkadaşları peşinden gelir.
  void celebrate(double dt) {
    final g = goals.last;
    final goalY = attackGoal(g.team).dy, back = goalY < kH / 2 ? 1.0 : -1.0;
    // Top ağda kalır
    ball = Offset(ball.dx, ball.dy.clamp(-1.7, kH + 1.7));
    ballZ = max(0, ballZ - 5 * dt);
    ballV = Offset.zero;
    final s = star ?? players.where((p) => p.team == g.team && !p.gk).reduce((a, b) => (a.pos - ball).distance < (b.pos - ball).distance ? a : b);
    final spot = Offset(s.pos.dx < kW / 2 ? 4 : kW - 4, goalY + back * 5);
    moveTo(s, spot, dt, 0.9);
    var i = 0;
    for (final p in players) {
      if (p.team != g.team || p == s || p.gk) continue;
      final a = i++ * 2.1 + 0.6;
      moveTo(p, s.pos + Offset(cos(a), sin(a)) * 2.4, dt, 1.0);
    }
    _separate();
  }
}

final _names = <String, TextPainter>{};
final _coachKeys = [Object(), Object()];

/// Saha kenarı ve hava efektlerinin çizimi.
extension _ShowPaint on _PitchPainter {
  /// Ağır çekim kamerası: kaleye çapraz ve alçaktan bakar.
  Cam3D replayCam(Size size) {
    final land = size.width > size.height;
    final goalY = sim.attackGoal(sim.goals.isEmpty ? 0 : sim.goals.last.team).dy;
    final f = replay!.focus, dirY = goalY < kH / 2 ? -1.0 : 1.0;
    final side = replay!._clip!.first.ball.dx < kW / 2 ? 1.0 : -1.0;
    const d = 50.0;
    return Cam3D(
      focus: Offset.lerp(f, Offset(kW / 2, goalY), 0.4)!,
      forward: Offset(side * 0.447, dirY * 0.894),
      pitch: 0.42,
      dist: d,
      focal: size.width / (land ? 46 : 25) * d,
      center: Offset(size.width / 2, size.height * (land ? 0.56 : 0.5)),
    );
  }

  /// Korner bayrakları, yedek kulübeleri, teknik direktörler, fotoğrafçılar.
  void sideline(Canvas canvas, Cam3D cam, DepthList list) {
    final t = sim.fx;
    if (activePitch == PitchStyle.grass) {
      for (final c in const [Offset(0, 0), Offset(kW, 0), Offset(0, kH), Offset(kW, kH)]) {
        list.add(c, () {
          line3d(canvas, cam, c, 0, c, 3.2, 0.14, const Color(0xFFF4F4F4));
          final u = cam.scaleAt(c, 3), a = cam.at(c, 3.2), s = sin(t * 5 + c.dx + c.dy) * 0.18;
          canvas.drawPath(
            Path()..addPolygon([a, a + Offset(1.35, 0.35 + s) * u, a + Offset(0, 0.95) * u], true),
            Paint()..color = c.dy > 0 ? c0 : c1,
          );
        });
      }
    }
    if (!JoySettings.effects) return;
    // Kenardakiler de sporcularla aynı gövdeyle çizilir, sahaya bakar.
    final side = Sideline3d(canvas, cam, list, time: t, c0: c0, c1: c1);

    final won = sim.goals.isEmpty || goalT < 0 ? -1 : sim.goals.last.team;
    // Yatayda karşı kenar, dikeyde sol kenar: iki kulübe orta çizginin iki yanında.
    for (final team in [0, 1]) {
      final y = kH / 2 + (team == 0 ? 9.0 : -9.0), kit = team == 0 ? c0 : c1;
      final coach = Offset(-1.7, y + sin(t * 0.5 + team * 2) * 3);
      list.add(coach, () {
        // Teknik direktör: kenarda gezinir, golde sevinir, arada işaret eder
        final m = AthleteMotion.of(_coachKeys[team])..tick(coach, look: sim.ball - coach);
        final q = Pose.idle(t + team)..run(m.phase, m.speed);
        q.headTurn = m.headTo(sim.ball - coach);
        if (won == team) {
          q.hands = [(-0.34, 0.1, 1.95), (0.34, 0.1, 1.95)];
          q.lift = max(0.0, sin(t * 7)) * 0.15;
        } else if (sin(t * 0.7 + team * 2) > 0.55) {
          q.hands[1] = (0.3, 0.6, 1.5 + sin(t * 8) * 0.05);
        } else {
          q.hands = [(-0.12, 0.27, 1.22), (0.12, 0.25, 1.18)];
        }
        AthletePainter(canvas, cam, m.ease(q.build(), 0.3), officialLook(team == 0 ? 'Kemal' : 'Kenan', jacket: const Color(0xFF23262E)), coach, m.fwd, 0, athleteK)
          ..ground()
          ..paint();
      });
      final q = Offset(-4.1, y);
      list.add(q, () {
        final m = Mesh3D(cam)..box(Rect.fromLTRB(-4.9, y - 4.4, -4.5, y + 4.4), 0, 3.6, kit);
        m
          ..box(Rect.fromLTRB(-4.5, y - 4.2, -3.8, y + 4.2), 0.5, 0.7, const Color(0xFFB9C0CA))
          ..flush(canvas);
        for (var i = 0; i < 4; i++) {
          final p = Offset(-4.1, y - 3.1 + i * 2.05);
          side.body(p, Color.lerp(kit, Colors.black, 0.15)!, sit: true, legs: Color.lerp(kit, Colors.black, 0.6)!, look: i + team * 4, arm: won == team && (t * 4 + i).floor().isEven ? 1 : 0, face: Offset(kW / 2, p.dy));
        }
        m
          ..poly([(-4.9, y - 4.4, 3.6), (-4.9, y + 4.4, 3.6), (-3.5, y + 4.4, 3.9), (-3.5, y - 4.4, 3.9)], const Color(0x88CFE4F5))
          ..flush(canvas);
      });
    }
    if (activePitch == PitchStyle.water) {
      // Su topunda iki hakem havuz kenarında, topla birlikte yürür.
      for (final (i, x) in const [-0.8, kW + 0.8].indexed) {
        final p = Offset(x, sim.cam.dy.clamp(8.0, kH - 8));
        list.add(p, () => side.body(p, const Color(0xFFF4F4F1), look: i + 3, legs: const Color(0xFFF4F4F1), face: Offset(kW / 2, p.dy)));
      }
    }
    // Yere oturan fotoğrafçılar yalnız sahada ve salonda: su kenarında ve buzda oturulmaz.
    if (activePitch == PitchStyle.water || activePitch == PitchStyle.ice) return;
    for (final (i, x) in const [5.0, 9.0, 13.0, 39.0, 43.0, 47.0].indexed) {
      for (final top in [true, false]) {
        final p = Offset(x, top ? -1.6 : kH + 1.6);
        list.add(p, () {
          // Fotoğrafçı yere oturur, makinesi kaleye dönük
          final face = Offset(kW / 2, top ? 10 : kH - 10), d = (face - p) / (face - p).distance;
          side.body(p, i.isEven ? const Color(0xFFE07B1A) : const Color(0xFF3D8B4B), sit: true, seat: 0.3, arm: 2, look: i + (top ? 0 : 7), face: face);
          if (d.dx * cam.fx + d.dy * cam.fy < 0.3) {
            final q = p + d * 0.95, at = cam.at(q, 1.6), u = cam.scaleAt(q, 1.6);
            canvas.drawRect(Rect.fromCenter(center: at, width: u * 0.6, height: u * 0.4), Paint()..color = const Color(0xFF14151A));
            canvas.drawCircle(at, u * 0.14, Paint()..color = const Color(0xFF7FD3FF));
          }
          // Golde ve tanıtımda flaşlar patlar
          if ((goalT >= 0 || sim.intro > 0) && sin(t * 9 + i * 2.3 + (top ? 0 : 1)) > 0.86) {
            final at = cam.at(p, 2.4), u = cam.scaleAt(p, 2.4);
            canvas.drawCircle(at, u * 1.5, Paint()..color = const Color(0x66FFFFFF));
            canvas.drawCircle(at, u * 0.5, Paint()..color = Colors.white);
          }
        });
      }
    }
  }

  /// Kadro tanıtımı: her oyuncunun adı sahada kendi yanında yazar. Rakibinki
  /// başının üstünde, seninki ayağının altında: ortadaki ikili karışmaz.
  void names(Canvas canvas, Size size, Offset Function(Offset) at, double Function(Offset) scale) {
    for (final p in sim.players) {
      final u = scale(p.pos), g = at(p.pos);
      final t = _names.putIfAbsent(p.label, () => TextPainter(
        text: TextSpan(text: p.label, style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 12, fontWeight: FontWeight.w900, color: Colors.white)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: 110));
      // Yazı ekrandan taşmaz; oyuncu ekran dışındaysa hiç yazılmaz.
      if (g.dx < 0 || g.dx > size.width || g.dy > size.height) continue;
      final half = t.width / 2 + 10;
      final c = Offset(g.dx.clamp(half, size.width - half), g.dy + (p.team == 0 ? u * 0.4 + 11 : -u * 5.6 - 9));
      final r = Rect.fromCenter(center: c, width: t.width + 12, height: 17);
      canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)), Paint()..color = const Color(0xB3101318));
      canvas.drawRect(Rect.fromLTWH(r.left + 4, r.bottom - 2, r.width - 8, 2), Paint()..color = p.team == 0 ? c0 : c1);
      t.paint(canvas, Offset(c.dx - t.width / 2, c.dy - t.height / 2 - 1));
    }
  }

  /// Kayma izleri: çimde koyu, zamanla silinen çizgiler.
  void skids(Canvas canvas, Cam3D cam) {
    for (final (p, d, at) in sim.marks) {
      final a = (1 - (sim.fx - at) / 14).clamp(0.0, 1.0);
      if (a <= 0) continue;
      final n = Offset(-d.dy, d.dx) * 0.32;
      for (final s in [-1.0, 1.0]) {
        line3d(canvas, cam, p - d * 1.6 + n * s, 0.03, p + d * 0.9 + n * s, 0.03, 0.26, const Color(0xFF4A3A1E).withValues(alpha: 0.5 * a));
      }
    }
  }

  /// Gol konfetisi: atan takımın renginde kâğıtlar tribünden sahaya süzülür.
  void confetti(Canvas canvas, Cam3D cam) {
    if (goalT < 0 || goalT > 6 || sim.goals.isEmpty) return;
    final team = sim.goals.last.team, goalY = sim.attackGoal(team).dy;
    final cols = [(team == 0 ? c0 : c1).toARGB32(), 0xFFFFFFFF, 0xFFFFD84A];
    final m = Mesh3D(cam);
    for (var i = 0; i < 130; i++) {
      final a = (i * 0.618) % 1, b = (i * 0.377) % 1, v = 3.4 + (i % 7) * 0.45;
      final z = 17 + b * 9 - goalT * v;
      if (z < 0) continue;
      final p = Offset(a * (kW + 8) - 4 + sin(goalT * 2 + i) * 1.2, (goalY < kH / 2 ? -4 + b * 30 : kH + 4 - b * 30));
      if (!cam.inFront(p, z)) continue;
      final at = cam.at(p, z), u = cam.scaleAt(p, z) * 0.26, w = u * (0.25 + sin(goalT * 7 + i * 1.7).abs());
      m.rect(at.dx - w, at.dy - u * 0.8, at.dx + w, at.dy + u * 0.8, cols[i % 3]);
    }
    m.flush(canvas);
  }

  /// Yağmur ya da kar; yalnız görüntü, oynanışa etkisi yok.
  void sky(Canvas canvas, Size size) {
    if (sim.weather == MatchWeather.clear || activePitch != PitchStyle.grass || !JoySettings.effects) return;
    final t = sim.fx, rain = sim.weather == MatchWeather.rain;
    if (rain) canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0x1F0A1830));
    final n = rain ? 110 : 90, pts = <Offset>[];
    for (var i = 0; i < n; i++) {
      final a = (i * 0.6180339) % 1, layer = 0.6 + (i % 5) * 0.12;
      final y = ((i * 0.3819) % 1 + t * (rain ? 1.5 : 0.11) * layer) % 1.1 - 0.05;
      final x = (a + (rain ? -y * 0.07 : sin(t * 0.7 + i) * 0.02)) * (size.width + 60);
      final p = Offset(x, y * size.height);
      pts.add(p);
      if (rain) pts.add(p + Offset(-2.2, 15) * layer);
    }
    canvas.drawPoints(
      rain ? PointMode.lines : PointMode.points,
      pts,
      Paint()
        ..color = rain ? const Color(0x5CCFE2FF) : const Color(0xD9FFFFFF)
        ..strokeWidth = rain ? 1.2 : 3.4
        ..strokeCap = StrokeCap.square,
    );
  }

  /// Gece maçında dört projektörün düşürdüğü dört gölge.
  void shadows(Canvas canvas, Offset g, double u) {
    final path = Path()..fillType = PathFillType.nonZero;
    for (final d in const [Offset(-1, -0.42), Offset(1, -0.42), Offset(-1, 0.42), Offset(1, 0.42)]) {
      final e = g + d * u * 1.5;
      final n = Offset(-d.dy, d.dx) * u * 0.3;
      path.addPolygon([g + n, g + (e - g) * 0.8 + n * 0.9, e, g + (e - g) * 0.8 - n * 0.9, g - n], true);
    }
    canvas.drawPath(path, Paint()..color = const Color(0x2E000000));
  }
}
