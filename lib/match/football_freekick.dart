part of 'football_match.dart';

/// Serbest vuruş çeşitleri.
enum FreeKind {
  curl('PLASE'), // barajın yanından döner
  power('SERT'), // düz ve hızlı
  chip('AŞIRTMA'); // barajın üstünden aşar

  const FreeKind(this.label);
  final String label;
}

/// Kaleye yakın serbest vuruş: joystick kaledeki nişanı gezdirir, seçilen
/// vuruş topun yolunu belirler.
extension _FreeKick on _Sim {
  /// Şu an kaleyi gören bir serbest vuruş mu kullanılıyor?
  bool get fkShot {
    final t = setTaker;
    if (setPiece != 'free' || t == null || pitch != PitchStyle.grass) return false;
    final d = (attackGoal(t.team) - t.pos).distance;
    return d > 9 && d < 34;
  }

  /// [team]'in insan oyuncusu nişan alıyor mu?
  bool fkAiming(int team) => fkShot && setTaker!.team == team && penHuman(team);

  void moveAim(int team, Offset joy, double dt) {
    // Nişanda yukarı itmek hep üst direğe gider.
    final up = team == 0 ? -joy.dy : joy.dy;
    fkAim[team] = Offset((fkAim[team].dx + joy.dx * dt * 1.7).clamp(-1.25, 1.25), (fkAim[team].dy + up * dt * 1.5).clamp(0.05, 1.3));
  }

  /// Nişana giden topun ilk hızı, dikey hızı ve falsosu.
  (Offset, double, Offset) fkLaunch(Offset from, int team, FreeKind kind, Offset aim, double power) {
    final g = attackGoal(team);
    final to = Offset(g.dx + aim.dx * kGoal / 2, g.dy) - from, d = to.distance, n = to / d;
    final v = switch (kind) { FreeKind.curl => 24.0 + power * 5, FreeKind.power => 31.0 + power * 9, FreeKind.chip => 19.5 + power * 4 };
    // Top havada yavaşlar: uçuş süresi buna göre hesaplanır.
    final t = -log(max(0.2, 1 - d * 0.3 / v)) / 0.3;
    final vz = aim.dy * kBar / t + 14 * t - 0.25;
    final side = Offset(-n.dy, n.dx), bend = kind == FreeKind.curl ? (aim.dx * side.dx < 0 ? -13.0 : 13.0) : 0.0;
    // Falso: önce dışa açılır, sonra nişana döner.
    return (n * v + side * (bend * t / 2), vz, side * -bend);
  }

  void freeShot(_P p, FreeKind kind, Offset aim, double power) {
    double g() => (rng.nextDouble() + rng.nextDouble() - 1);
    final dist = (attackGoal(p.team) - p.pos).distance;
    final miss = (0.6 - p.shot * 0.036).clamp(0.12, 0.5) * (dist / 20) * (kind == FreeKind.power ? 1.35 : 1);
    // Fazla basarsan top üstten gider.
    final over = max(0.0, power - 0.85) * 4.5;
    final a = Offset(aim.dx + g() * miss, max(0.05, aim.dy + g() * miss + over));
    shots[p.team]++;
    _counted = false;
    passTo = null;
    final from = p.pos + (attackGoal(p.team) - p.pos) / dist * 1.2;
    final (v, vz, c) = fkLaunch(from, p.team, kind, a, power);
    kick(p, attackGoal(p.team), 20);
    ball = from;
    ballV = v;
    ballVz = vz;
    ballZ = 0.01;
    curl = c;
    shotLive = true;
    shotDist = dist;
    // Köşeye giden vuruşa kaleci zor yetişir.
    fkCorner = ((a.dx.abs() - 0.3) / 0.65).clamp(0.0, 1.0) * 0.6 + ((a.dy - 0.35) / 0.5).clamp(0.0, 1.0) * 0.4;
    wallHold = 0.55;
    _tried.addAll(wall.keys);
  }

  /// Baraja çarpan top seker.
  void wallBlock() {
    if (!shotLive || wallHold <= 0 || ballZ > 1.75) return;
    for (final p in wall.keys) {
      if ((p.pos - ball).distance > 0.8) continue;
      final a = atan2(-ballV.dy, -ballV.dx) + (rng.nextDouble() * 2 - 1) * 1.1;
      ballV = Offset(cos(a), sin(a)) * (7 + rng.nextDouble() * 6);
      ballVz = 4;
      curl = Offset.zero;
      shotLive = false;
      lastKicker = p;
      noPickup = 0.35;
      events.add('tackle');
      _flash(L('BARAJDAN DÖNDÜ'), null);
      return;
    }
  }

  void debugFreeSpot() {
    intro = 0;
    final by = players.firstWhere((p) => p.team == 1 && !p.gk), on = players.firstWhere((p) => p.team == 0 && p.slot == 0);
    on.pos = by.pos = attackGoal(0) + const Offset(5, 20);
    owner = on;
    _foul(by, on);
  }

  void aiFreeKick(_P p) {
    final r = rng.nextDouble();
    freeShot(p, r < 0.55 ? FreeKind.curl : (r < 0.8 ? FreeKind.chip : FreeKind.power), Offset((rng.nextBool() ? 1 : -1) * (0.45 + rng.nextDouble() * 0.4), 0.35 + rng.nextDouble() * 0.45), 0.4 + rng.nextDouble() * 0.4);
  }
}

/// Serbest vuruş kamerası: topun arkasına iner, vuruştan sonra geri çıkar.
class _FkCam {
  double k = 0, _hold = 0;
  bool _was = false;
  Cam3D? _to;

  Cam3D blend(Size size, Cam3D from, _Sim s) {
    final on = s.fkAiming(0);
    if (on) {
      _hold = 1.25;
      _was = true;
      final land = size.width > size.height, ball = s.setTaker!.pos, g = s.attackGoal(0) - ball, n = g / g.distance;
      const dist = 30.0;
      final far = g.distance + 13;
      _to = Cam3D(
        // Vuranın omzunun yanından bakar: topu, barajı ve kaleyi kapatmaz.
        focus: ball + n * 15 + Offset(-n.dy, n.dx) * (land ? 3.4 : 1.9),
        forward: n,
        pitch: 0.25,
        dist: dist,
        focal: (land ? min(size.width * 0.25, size.height * 0.47) : size.width * 0.5) / kGoal * far,
        center: Offset(size.width / 2, size.height * (land ? 0.52 : 0.46)),
      );
    } else if (_was) {
      _hold -= 1 / JoySettings.fps;
      if (s.owner != null || _hold <= 0 || s.pause > 0) _was = false;
    }
    k += ((_was ? 1.0 : 0.0) - k) * CamRig.ease(_was ? 0.09 : 0.06);
    final b = _to;
    if (b == null || k < 0.01) return from;
    final e = k * k * (3 - 2 * k);
    double l(double x, double y) => x + (y - x) * e;
    final a0 = atan2(from.fy, from.fx), d = atan2(b.fy, b.fx) - a0, a = a0 + atan2(sin(d), cos(d)) * e;
    return Cam3D(
      focus: Offset.lerp(from.focus, b.focus, e)!,
      forward: Offset(cos(a), sin(a)),
      pitch: l(asin(from.sinP), asin(b.sinP)),
      dist: l(from.dist, b.dist),
      focal: l(from.focal, b.focal),
      center: Offset.lerp(from.center, b.center, e)!,
    );
  }
}

extension _FreeAim on _PitchPainter {
  /// Kaledeki nişan ve topun gideceği yol (yolun ilk yarısı).
  void freeAim(Canvas canvas, Offset Function(Offset p, double z) at, double scale) {
    for (final team in [0, if (sim.human1 && !three) 1]) {
      if (!sim.fkAiming(team)) continue;
      final aim = sim.fkAim[team], kind = sim.fkKind[team], g = sim.attackGoal(team);
      final out = aim.dx.abs() > 1 || aim.dy > 1, col = out ? const Color(0xFFFF6B6B) : _goldLight;
      final power = (sim.fkPower ?? 0.55);
      var (v, vz, c) = sim.fkLaunch(sim.ball, team, kind, aim, power);
      var p = sim.ball, z = 0.1;
      const dt = 0.03;
      for (var i = 0; i < 40; i++) {
        p += v * dt;
        v += c * dt;
        v *= exp(-0.3 * dt);
        z = max(0.0, z + vz * dt);
        vz -= 28 * dt;
        if ((p - g).distance < 2 || (p.dy - g.dy).sign != (sim.ball.dy - g.dy).sign) break;
        if (i.isEven) canvas.drawCircle(at(p, z), max(1.6, scale * 0.12), Paint()..color = col.withValues(alpha: (0.95 - i * 0.022).clamp(0.15, 1.0)));
      }
      final o = at(Offset(g.dx + aim.dx * kGoal / 2, g.dy), aim.dy * kBar);
      final r = scale * (0.55 + 0.1 * sin(sim.fx * 7));
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(2, scale * 0.14)
        ..color = col;
      canvas.drawCircle(o, r, ring);
      for (final d in const [Offset(1, 0), Offset(-1, 0), Offset(0, 1), Offset(0, -1)]) {
        canvas.drawLine(o + d * r * 0.5, o + d * r * 1.5, ring);
      }
    }
  }
}
