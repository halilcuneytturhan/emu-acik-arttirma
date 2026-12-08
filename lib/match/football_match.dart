import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/models.dart';
import '../game/lineup.dart';

/// Kurulan kadrolarla oynanan 2D halısaha maçı (5'e 5, üstten bakış).
///
/// Sen alttaki takımı yönetirsin (yukarı hücum edersin); rakip bilgisayardır.
/// Oyuncuların gücü seçimlerinden gelir: hız (hücum + form), şut (hücum +
/// kalite), top kapma (savunma), kalecide kurtarış (savunma + kalite).
/// Saha kenarları halısahadaki gibi duvardır: top seker.
class MatchTeam {
  const MatchTeam({required this.name, required this.color, required this.items, required this.formation});
  final String name;
  final Color color;

  /// Yuva sırasıyla oyuncular (boş yuva null): 0 forvet … 4 kaleci.
  final List<Item?> items;
  final Formation formation;
}

Future<void> showFootballMatch(BuildContext context, {required MatchTeam me, required MatchTeam rival}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FootballMatchScreen(me: me, rival: rival)));

// ---- saha ölçüleri (metre benzeri birim) ----
const double kW = 40, kH = 60, kGoal = 10;
const _matchSeconds = 60.0;

class _P {
  _P({required this.team, required this.slot, required this.item, required this.home, required this.gk});
  final int team; // 0 = sen (alt), 1 = rakip (üst)
  final int slot;
  final Item? item;
  final Offset home; // başlangıç yeri
  final bool gk;
  Offset pos = Offset.zero;
  Offset face = const Offset(0, -1);
  double tackleCd = 0;

  int _s(String k) => (item?.scores[k] ?? 5).clamp(1, 10);
  double get speed => (gk ? 9.0 : 10.0) + 0.45 * (_s('attack') + (item?.scores['form'] ?? _s('quality'))) / 2;
  double get shot => (_s('attack') * 0.6 + _s('quality') * 0.4);
  double get tackle => _s('defense').toDouble();
  double get dribble => (_s('attack') * 0.5 + (item?.scores['form'] ?? _s('quality')) * 0.5);
  double get keeper => (_s('defense') * 0.6 + _s('quality') * 0.4);

  String get initials {
    final n = item?.name ?? '';
    final parts = n.replaceAll(RegExp(r'\(.*?\)'), '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p.characters.first.toUpperCase()).join();
  }
}

class _Sim {
  _Sim(this.me, this.rival) {
    for (var t = 0; t < 2; t++) {
      final team = t == 0 ? me : rival;
      for (var s = 0; s < 5; s++) {
        final (fx, fy) = team.formation.positions[s];
        // Kendi yarı sahasında: forvet orta çizgiye yakın, kaleci kalede.
        var x = 5 + fx * (kW - 10);
        var y = kH / 2 + 3 + fy * (kH / 2 - 6);
        if (s == 4) y = kH - 2.5;
        if (t == 1) {
          x = kW - x;
          y = kH - y;
        }
        players.add(_P(team: t, slot: s, item: team.items[s], home: Offset(x, y), gk: s == 4));
      }
    }
    kickoff(1);
  }

  final MatchTeam me, rival;
  final players = <_P>[];
  final rng = Random();
  Offset ball = const Offset(kW / 2, kH / 2);
  Offset ballV = Offset.zero;
  _P? owner;
  _P? lastKicker;
  double noPickup = 0;
  int score0 = 0, score1 = 0;
  double time = 0;
  double pause = 0; // gol sonrası kısa duraklama
  String? banner;
  double bannerT = 0;
  bool get over => time >= _matchSeconds;

  // Rakip yapay zekâsının karar gecikmesi.
  double aiThink = 0;

  void kickoff(int conceded) {
    for (final p in players) {
      p.pos = p.home;
      p.tackleCd = 0;
    }
    ball = const Offset(kW / 2, kH / 2);
    ballV = Offset.zero;
    // Gol yiyen takımın forveti başlar.
    final starter = players.firstWhere((p) => p.team == conceded && p.slot == 0);
    starter.pos = Offset(kW / 2, kH / 2 + (conceded == 0 ? 1.2 : -1.2));
    owner = starter;
    noPickup = 0;
    aiThink = 0.6;
  }

  Offset goalOf(int team) => Offset(kW / 2, team == 0 ? kH : 0); // takımın savunduğu kale
  Offset attackGoal(int team) => goalOf(1 - team);

  _P controlled() {
    if (owner != null && owner!.team == 0) return owner!;
    final mine = players.where((p) => p.team == 0 && !p.gk);
    return mine.reduce((a, b) => (a.pos - ball).distance < (b.pos - ball).distance ? a : b);
  }

  void kick(_P p, Offset target, double power, {double spread = 0}) {
    var dir = target - p.pos;
    if (dir.distance < 0.01) dir = p.face;
    dir = dir / dir.distance;
    final a = atan2(dir.dy, dir.dx) + (rng.nextDouble() * 2 - 1) * spread;
    ballV = Offset(cos(a), sin(a)) * power;
    ball = p.pos + Offset(cos(a), sin(a)) * 1.2;
    lastKicker = p;
    owner = null;
    noPickup = 0.25;
  }

  void pass(_P p, {Offset? hint}) {
    final mates = players.where((q) => q.team == p.team && q != p && !q.gk).toList();
    if (mates.isEmpty) return;
    final fwd = hint != null && hint.distance > 0.2 ? hint / hint.distance : (attackGoal(p.team) - p.pos) / (attackGoal(p.team) - p.pos).distance;
    _P best = mates.first;
    var bestV = -1e9;
    for (final q in mates) {
      final d = q.pos - p.pos;
      final dist = d.distance;
      final align = (d.dx * fwd.dx + d.dy * fwd.dy) / max(dist, 0.1);
      // Önü açık mı: rakiplerin pas çizgisine yakınlığı.
      var open = 0.0;
      for (final o in players.where((o) => o.team != p.team)) {
        final t = (((o.pos - p.pos).dx * d.dx + (o.pos - p.pos).dy * d.dy) / max(dist * dist, .01)).clamp(0.0, 1.0);
        final closest = p.pos + d * t;
        open += max(0, 3 - (o.pos - closest).distance);
      }
      final v = align * 3 - open * 1.4 - (dist > 22 ? (dist - 22) * .3 : 0);
      if (v > bestV) {
        bestV = v;
        best = q;
      }
    }
    final lead = (best.pos - p.pos).distance * 0.02;
    kick(p, best.pos + best.face * lead, 24 + p.dribble * 0.6, spread: 0.08 - p.dribble * 0.005);
  }

  void shoot(_P p, {double aimX = 0}) {
    final g = attackGoal(p.team);
    final target = Offset(g.dx + aimX * kGoal * 0.42 + (rng.nextDouble() * 2 - 1) * 1.5, g.dy);
    kick(p, target, 30 + p.shot * 1.6, spread: 0.16 - p.shot * 0.012);
  }

  /// Top kapma denemesi: yakınsa savunma gücüne göre şans.
  bool tryTackle(_P d) {
    final o = owner;
    if (o == null || o.team == d.team || d.tackleCd > 0) return false;
    if ((o.pos - d.pos).distance > 2.0) return false;
    d.tackleCd = 0.7;
    final p = (0.35 + 0.06 * (d.tackle - o.dribble)).clamp(0.12, 0.8);
    if (rng.nextDouble() < p) {
      owner = d;
      noPickup = 0;
      return true;
    }
    return false;
  }

  void moveTo(_P p, Offset target, double dt, [double factor = 1]) {
    final d = target - p.pos;
    final dist = d.distance;
    if (dist < 0.15) return;
    final step = min(dist, p.speed * factor * dt);
    final dir = d / dist;
    p.pos += dir * step;
    p.face = dir;
  }

  void step(double dt, Offset joy, {required bool passTap, required bool shootTap}) {
    if (over) return;
    if (bannerT > 0) bannerT -= dt;
    if (pause > 0) {
      pause -= dt;
      if (pause <= 0) banner = null;
      return;
    }
    time += dt;
    noPickup = max(0, noPickup - dt);
    for (final p in players) {
      p.tackleCd = max(0, p.tackleCd - dt);
    }

    // ---- senin oyuncun ----
    final c = controlled();
    if (joy.distance > 0.08) {
      final v = joy.distance > 1 ? joy / joy.distance : joy;
      c.pos += v * c.speed * dt;
      c.face = v / max(v.distance, 0.01);
    }
    if (passTap) {
      if (owner == c) {
        pass(c, hint: joy);
      } else {
        tryTackle(c);
      }
    }
    if (shootTap && owner == c) shoot(c, aimX: joy.dx.clamp(-1.0, 1.0));

    // ---- diğer oyuncular ----
    final att = owner?.team; // topa sahip takım
    for (final p in players) {
      if (p == c) continue;
      if (p.gk) {
        _keeper(p, dt);
        continue;
      }
      if (p == owner) {
        _carrier(p, dt);
        continue;
      }
      final chaser = _chaserOf(p.team);
      if (att != p.team && chaser == p) {
        // Topa en yakın savunmacı baskı yapar.
        moveTo(p, owner?.pos ?? ball, dt, 0.92);
        if (owner != null && p.team == 1) tryTackle(p);
        continue;
      }
      // Yerini koru; hücumda ileri, savunmada geri kayar, topa doğru biraz yaklaşır.
      final dirUp = p.team == 0 ? -1.0 : 1.0;
      final shift = att == p.team ? 11.0 : (att == null ? 4.0 : -3.0);
      var target = Offset(p.home.dx * 0.7 + ball.dx * 0.3, p.home.dy + dirUp * shift + (ball.dy - kH / 2) * 0.35);
      target = Offset(target.dx.clamp(2.0, kW - 2), target.dy.clamp(3.0, kH - 3));
      moveTo(p, target, dt, 0.7);
    }

    // ---- top ----
    if (owner != null) {
      ball = owner!.pos + owner!.face * 1.1;
      ballV = Offset.zero;
    } else {
      ball += ballV * dt;
      ballV *= exp(-1.1 * dt);
      if (ballV.distance < 0.4) ballV = Offset.zero;
      _walls();
      if (_goalCheck()) return;
      if (noPickup <= 0) {
        _P? best;
        var bd = 1.4;
        for (final p in players) {
          final d = (p.pos - ball).distance;
          final reach = p.gk ? 2.0 : 1.4;
          if (d < reach && d < bd + (p.gk ? .6 : 0)) {
            best = p;
            bd = d;
          }
        }
        if (best != null) {
          final fast = ballV.distance > 24 && lastKicker?.team != best.team;
          if (best.gk && fast) {
            // Kurtarış: kalecinin gücü ve şutun hızı belirler.
            final save = (0.42 + 0.055 * best.keeper - 0.004 * ballV.distance).clamp(0.15, 0.9);
            if (rng.nextDouble() < save) {
              _flash(best.team == 0 ? 'KURTARIŞ!' : 'Kaleci çıkardı');
              owner = best;
              aiThink = 0.5;
            } else {
              ballV = ballV * 0.85;
              noPickup = 0.3;
            }
          } else if (fast && rng.nextDouble() < 0.5) {
            ballV = ballV * 0.6; // sert topu her zaman kontrol edemez
            noPickup = 0.15;
          } else {
            owner = best;
          }
        }
      }
    }
    for (final p in players) {
      p.pos = Offset(p.pos.dx.clamp(1.0, kW - 1), p.pos.dy.clamp(1.0, kH - 1));
    }
    _separate();
  }

  _P _chaserOf(int team) {
    final ps = players.where((p) => p.team == team && !p.gk);
    return ps.reduce((a, b) => (a.pos - ball).distance < (b.pos - ball).distance ? a : b);
  }

  void _keeper(_P p, double dt) {
    final g = goalOf(p.team);
    final towards = p.team == 0 ? -1.0 : 1.0;
    var tx = ball.dx;
    // Şut geliyorsa kaleye varacağı yeri tahmin et.
    if (owner == null && ballV.distance > 10 && (ballV.dy * -towards) > 0) {
      final t = (g.dy - ball.dy) / ballV.dy;
      if (t > 0 && t < 2) tx = ball.dx + ballV.dx * t;
    }
    final target = Offset(tx.clamp(kW / 2 - kGoal / 2 + 0.5, kW / 2 + kGoal / 2 - 0.5), g.dy + towards * 2.2);
    moveTo(p, target, dt, 1.1);
    if (p == owner) {
      // Kaleci topu kısa bekleyip boştaki arkadaşına verir.
      aiThink -= dt;
      if (aiThink <= 0) pass(p);
    } else if (owner != null && owner!.team != p.team && (owner!.pos - p.pos).distance < 2.5) {
      tryTackle(p);
    }
  }

  void _carrier(_P p, double dt) {
    final g = attackGoal(p.team);
    final distGoal = (g - p.pos).distance;
    final rivals = players.where((o) => o.team != p.team && !o.gk);
    final pressure = rivals.map((o) => (o.pos - p.pos).distance).reduce(min);
    aiThink -= dt;
    if (aiThink <= 0) {
      if (distGoal < 17 && (pressure > 2.5 || distGoal < 11)) {
        shoot(p, aimX: (rng.nextDouble() * 2 - 1));
        aiThink = 0.5;
        return;
      }
      if (pressure < 2.6 && rng.nextDouble() < 0.6) {
        pass(p);
        aiThink = 0.5;
        return;
      }
      aiThink = 0.25 + rng.nextDouble() * 0.2;
    }
    // Kaleye doğru, rakipten kaçarak sür.
    var dir = (g - p.pos) / distGoal;
    final near = rivals.reduce((a, b) => (a.pos - p.pos).distance < (b.pos - p.pos).distance ? a : b);
    final away = p.pos - near.pos;
    if (away.distance < 5) dir += away / away.distance * (5 - away.distance) * 0.18;
    moveTo(p, p.pos + dir * 3, dt, 0.82);
  }

  void _walls() {
    var b = ball, v = ballV;
    final inGoalX = (b.dx - kW / 2).abs() < kGoal / 2;
    if (b.dx < 0.5 || b.dx > kW - 0.5) {
      v = Offset(-v.dx * 0.7, v.dy);
      b = Offset(b.dx.clamp(0.5, kW - 0.5), b.dy);
    }
    if (!inGoalX && (b.dy < 0.5 || b.dy > kH - 0.5)) {
      v = Offset(v.dx, -v.dy * 0.7);
      b = Offset(b.dx, b.dy.clamp(0.5, kH - 0.5));
    }
    ball = b;
    ballV = v;
  }

  bool _goalCheck() {
    if ((ball.dx - kW / 2).abs() >= kGoal / 2) return false;
    if (ball.dy < -0.5) {
      score0++;
      _goal(0);
      return true;
    }
    if (ball.dy > kH + 0.5) {
      score1++;
      _goal(1);
      return true;
    }
    return false;
  }

  void _goal(int scorer) {
    final who = lastKicker?.team == scorer ? lastKicker?.item?.name : null;
    banner = 'GOL!${who != null ? ' $who' : ''}';
    bannerT = 2.2;
    pause = 1.6;
    kickoff(1 - scorer);
  }

  void _flash(String t) {
    if (pause > 0) return;
    banner = t;
    bannerT = 1.0;
  }

  /// Oyuncular üst üste binmesin.
  void _separate() {
    for (var i = 0; i < players.length; i++) {
      for (var j = i + 1; j < players.length; j++) {
        final a = players[i], b = players[j];
        final d = b.pos - a.pos;
        final dist = d.distance;
        if (dist > 0.01 && dist < 1.6) {
          final push = d / dist * (1.6 - dist) / 2;
          if (a != owner) a.pos -= push;
          if (b != owner) b.pos += push;
        }
      }
    }
  }
}

class FootballMatchScreen extends StatefulWidget {
  const FootballMatchScreen({super.key, required this.me, required this.rival});
  final MatchTeam me, rival;

  @override
  State<FootballMatchScreen> createState() => _FootballMatchScreenState();
}

class _FootballMatchScreenState extends State<FootballMatchScreen> with SingleTickerProviderStateMixin {
  late _Sim sim = _Sim(widget.me, widget.rival);
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  Offset _joy = Offset.zero;
  Offset? _joyOrigin;
  bool _pass = false, _shoot = false;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration t) {
    final dt = ((t - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 20);
    _last = t;
    if (dt <= 0) return;
    // Daha kararlı fizik için küçük adımlarla.
    const n = 2;
    for (var i = 0; i < n; i++) {
      sim.step(dt / n, _joy, passTap: _pass && i == 0, shootTap: _shoot && i == 0);
    }
    _pass = _shoot = false;
    setState(() {});
  }

  void _restart() => setState(() {
        sim = _Sim(widget.me, widget.rival);
      });

  @override
  Widget build(BuildContext context) {
    final minute = (sim.time / _matchSeconds * 90).clamp(0, 90).floor();
    return Scaffold(
      backgroundColor: const Color(0xFF0B0A0D),
      body: SafeArea(
        child: Column(children: [
          // Skor tabelası
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
            child: Row(children: [
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded, color: Colors.white)),
              Expanded(child: _TeamTag(name: widget.me.name, color: widget.me.color, alignEnd: true)),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 10),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(color: const Color(0xFF1A1814), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0x66E6B53A))),
                child: Column(children: [
                  Text('${sim.score0} - ${sim.score1}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
                  Text("$minute'", style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFFE6B53A))),
                ]),
              ),
              Expanded(child: _TeamTag(name: widget.rival.name, color: widget.rival.color)),
              const SizedBox(width: 48),
            ]),
          ),
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              return Stack(children: [
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: CustomPaint(painter: _PitchPainter(sim, widget.me.color, widget.rival.color)),
                  ),
                ),
                if (sim.banner != null && (sim.bannerT > 0 || sim.pause > 0))
                  Align(
                    alignment: const Alignment(0, -0.1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      decoration: BoxDecoration(color: const Color(0xCC000000), borderRadius: BorderRadius.circular(16)),
                      child: Text(sim.banner!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Color(0xFFFFE9A8))),
                    ),
                  ),
                // Joystick alanı: ekranın sol yarısında herhangi bir yer.
                Positioned(
                  left: 0,
                  bottom: 0,
                  width: box.maxWidth * 0.55,
                  height: box.maxHeight * 0.45,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanStart: (d) => setState(() {
                      _joyOrigin = d.localPosition;
                      _joy = Offset.zero;
                    }),
                    onPanUpdate: (d) => setState(() {
                      final v = (d.localPosition - (_joyOrigin ?? d.localPosition)) / 50;
                      _joy = v.distance > 1 ? v / v.distance : v;
                    }),
                    onPanEnd: (_) => setState(() {
                      _joy = Offset.zero;
                      _joyOrigin = null;
                    }),
                    child: CustomPaint(painter: _JoyPainter(_joyOrigin, _joy)),
                  ),
                ),
                Positioned(
                  right: 16,
                  bottom: 22,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    _Btn(label: 'ŞUT', color: const Color(0xFFE6B53A), size: 78, onTap: () => _shoot = true),
                    const SizedBox(height: 12),
                    _Btn(
                        label: sim.owner?.team == 0 ? 'PAS' : 'KAP',
                        color: const Color(0xFF3A352A),
                        size: 64,
                        onTap: () => _pass = true),
                  ]),
                ),
                if (sim.over) Positioned.fill(child: _endOverlay()),
              ]);
            }),
          ),
        ]),
      ),
    );
  }

  Widget _endOverlay() {
    final r = sim.score0 > sim.score1 ? 'KAZANDIN!' : (sim.score0 < sim.score1 ? 'KAYBETTİN' : 'BERABERE');
    return ColoredBox(
      color: const Color(0xD9000000),
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('MAÇ SONU', style: TextStyle(letterSpacing: 3, fontWeight: FontWeight.w900, color: Color(0xFFE6B53A))),
          const SizedBox(height: 8),
          Text('${sim.score0} - ${sim.score1}', style: const TextStyle(fontSize: 54, fontWeight: FontWeight.w900, color: Colors.white)),
          Text(r, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white)),
          const SizedBox(height: 24),
          FilledButton(onPressed: _restart, child: const Text('Rövanş')),
          const SizedBox(height: 8),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Kapat')),
        ]),
      ),
    );
  }
}

class _TeamTag extends StatelessWidget {
  const _TeamTag({required this.name, required this.color, this.alignEnd = false});
  final String name;
  final Color color;
  final bool alignEnd;
  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: alignEnd ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!alignEnd) ...[CircleAvatar(radius: 6, backgroundColor: color), const SizedBox(width: 6)],
          Flexible(
            child: Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white, fontSize: 14)),
          ),
          if (alignEnd) ...[const SizedBox(width: 6), CircleAvatar(radius: 6, backgroundColor: color)],
        ],
      );
}

class _Btn extends StatelessWidget {
  const _Btn({required this.label, required this.color, required this.size, required this.onTap});
  final String label;
  final Color color;
  final double size;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTapDown: (_) => onTap(),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.92),
            border: Border.all(color: Colors.white.withValues(alpha: 0.8), width: 2),
            boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 10, offset: Offset(0, 4))],
          ),
          child: Text(label,
              style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: size * 0.24,
                  color: color.computeLuminance() > 0.4 ? const Color(0xFF17120A) : Colors.white)),
        ),
      );
}

class _JoyPainter extends CustomPainter {
  _JoyPainter(this.origin, this.joy);
  final Offset? origin;
  final Offset joy;
  @override
  void paint(Canvas canvas, Size size) {
    final o = origin ?? Offset(70, size.height - 80);
    canvas.drawCircle(o, 50, Paint()..color = const Color(0x22FFFFFF));
    canvas.drawCircle(
        o,
        50,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0x55FFFFFF));
    canvas.drawCircle(o + joy * 50, 22, Paint()..color = const Color(0xAAFFFFFF));
  }

  @override
  bool shouldRepaint(_JoyPainter o) => true;
}

class _PitchPainter extends CustomPainter {
  _PitchPainter(this.sim, this.c0, this.c1);
  final _Sim sim;
  final Color c0, c1;

  @override
  void paint(Canvas canvas, Size size) {
    // Sahayı orana sığdır (kW x kH), ortala.
    final scale = min(size.width / (kW + 2), size.height / (kH + 4));
    final w = kW * scale, h = kH * scale;
    final o = Offset((size.width - w) / 2, (size.height - h) / 2);
    Offset at(Offset p) => o + p * scale;
    final field = o & Size(w, h);

    // Çim şeritleri
    final rr = RRect.fromRectAndRadius(field.inflate(6), const Radius.circular(14));
    canvas.drawRRect(rr, Paint()..color = const Color(0xFF14361F));
    for (var i = 0; i < 10; i++) {
      canvas.drawRect(Rect.fromLTWH(o.dx, o.dy + h * i / 10, w, h / 10),
          Paint()..color = i.isEven ? const Color(0xFF2E7D40) : const Color(0xFF2A7139));
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xCCFFFFFF);
    canvas.drawRect(field, line);
    canvas.drawLine(at(const Offset(0, kH / 2)), at(const Offset(kW, kH / 2)), line);
    canvas.drawCircle(at(const Offset(kW / 2, kH / 2)), 6 * scale, line);
    // Ceza sahaları ve kaleler
    for (final top in [true, false]) {
      final y = top ? 0.0 : kH;
      final dir = top ? 1.0 : -1.0;
      canvas.drawRect(
          Rect.fromPoints(at(Offset(kW / 2 - 10, y)), at(Offset(kW / 2 + 10, y + dir * 8))), line);
      final goal = Rect.fromPoints(at(Offset(kW / 2 - kGoal / 2, y)), at(Offset(kW / 2 + kGoal / 2, y - dir * 1.6)));
      canvas.drawRect(goal, Paint()..color = const Color(0x55FFFFFF));
      canvas.drawRect(goal, line..strokeWidth = 3);
      line.strokeWidth = 2;
    }

    // Oyuncular
    final ctrl = sim.controlled();
    final r = 1.25 * scale;
    for (final p in sim.players) {
      final c = at(p.pos);
      canvas.drawCircle(c + Offset(0, r * 0.35), r, Paint()..color = const Color(0x55000000));
      if (p == ctrl) {
        canvas.drawCircle(
            c,
            r + 5,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = const Color(0xFFFFE9A8));
        // Yön oku
        final tip = c + p.face * (r + 12);
        canvas.drawLine(c + p.face * (r + 5), tip, Paint()..color = const Color(0xFFFFE9A8)..strokeWidth = 3);
      }
      final base = p.team == 0 ? c0 : c1;
      canvas.drawCircle(c, r, Paint()..color = p.gk ? Color.lerp(base, Colors.black, 0.35)! : base);
      canvas.drawCircle(
          c,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = Colors.white);
      final tp = TextPainter(
        text: TextSpan(
            text: p.initials,
            style: TextStyle(
                fontSize: r * 0.8,
                fontWeight: FontWeight.w900,
                color: base.computeLuminance() > 0.45 ? const Color(0xFF17120A) : Colors.white)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    }

    // Top
    final b = at(sim.ball);
    canvas.drawCircle(b + Offset(0, scale * 0.4), scale * 0.6, Paint()..color = const Color(0x66000000));
    canvas.drawCircle(b, scale * 0.65, Paint()..color = Colors.white);
    canvas.drawCircle(b, scale * 0.25, Paint()..color = const Color(0xFF17120A));
  }

  @override
  bool shouldRepaint(_PitchPainter o) => true;
}
