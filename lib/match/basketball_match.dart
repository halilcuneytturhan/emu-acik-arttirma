import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../app/fonts.dart';
import '../core/models.dart';
import '../widgets/game_joystick.dart';
import '../widgets/sprites.dart';
import 'football_match.dart' show MatchTeam, shortName;
import 'match_audio.dart';
import '../sports/sport_core.dart' show athleteNumber;
import 'player_look.dart';

/// Basketbol maçı: futboldaki gibi joystick'le kendi oyuncunu yönetirsin.
/// Yukarıdan görünen tam saha, 5'e 5. Sen yukarıdaki potaya hücum edersin.
///  - Top sendeyken: PAS, ŞUT (basılı tut, halka yeşildeyken bırak), KOŞ.
///  - Savunmada: ÇAL (top sürene yakınken), BLOK (şut atana yakınken), KOŞ.
/// Kartın gücü: hücum (şut isabeti), atletizm (hız), savunma (çalma, blok).
Future<(int, int)?> showBasketballMatch(
  BuildContext context, {
  required Category category,
  required MatchTeam me,
  required MatchTeam rival,
  String? tournament,
}) => Navigator.of(context).push<(int, int)?>(
  MaterialPageRoute(builder: (_) => BasketballMatchScreen(me: me, rival: rival, tournament: tournament)),
);

bool isBasketballCategory(Category c) => c.id == 'basketball_stars';

// Saha ölçüleri (metre). y=0 üst çizgi: senin hücum ettiğin pota yukarıda.
const _w = 15.0, _l = 28.0;
const _hoopY = 1.6;
const _three = 6.75;

/// Maç gerçek zamanda 60 sn; oyun %72 tempoda akar (futbolla aynı his).
const _pace = 0.72;
const _matchSeconds = 60.0 * _pace;

class _P {
  _P(this.team, this.slot, this.item, this.home)
    : pos = home,
      atk = _score(item, 0),
      ath = _score(item, 1),
      def = _score(item, 2);
  final int team, slot;
  final Item? item;
  Offset pos, vel = Offset.zero;

  /// Yarı sahadaki yeri (hücum ettiği potaya göre), 0..1.
  final Offset home;
  final double atk, ath, def;
  double stealCd = 0, jump = 0;

  static double _score(Item? it, int i) {
    if (it == null) return 5;
    final v = it.scores.values.toList();
    return (i < v.length ? v[i] : 5).toDouble();
  }

  double get speed => 4.6 + ath * 0.22;
  String get name => item?.name ?? '';
}

class _Flight {
  _Flight(this.from, this.to, this.dur, {this.shot = false, this.made = false, this.pts = 2, this.target});
  final Offset from, to;
  final double dur;
  final bool shot, made;
  final int pts;
  final _P? target; // pas alıcısı
  double t = 0;
}

class _BSim {
  _BSim(MatchTeam a, MatchTeam b, {int seed = 7}) : rng = Random(seed) {
    // Hücum yerleşimi (potaya göre): oyun kurucu, iki kanat, iki uzun.
    const spots = [Offset(0.5, 0.62), Offset(0.15, 0.4), Offset(0.85, 0.4), Offset(0.3, 0.18), Offset(0.7, 0.18)];
    for (final (t, team) in [(0, a), (1, b)]) {
      for (var i = 0; i < 5; i++) {
        final it = i < team.items.length ? team.items[i] : null;
        final p = _P(t, i, it, spots[i]);
        p.pos = _spotWorld(t, spots[i], attacking: false);
        players.add(p);
      }
    }
    _tipOff(0);
  }

  final Random rng;
  final players = <_P>[];
  final score = [0, 0];
  double time = 0, intro = 2.4 * _pace;
  int attack = 0; // hücumdaki takım
  _P? owner;
  _Flight? flight;
  Offset loose = Offset.zero, looseVel = Offset.zero;
  bool isLoose = false;
  double possClock = 0, stamina = 1, banner = 0, meter = -1;
  String? bannerText;
  int controlled = 0; // benim takımımda kontrol ettiğim oyuncu (indeks)
  final events = <String>[];

  bool get over => time >= _matchSeconds;
  Iterable<_P> team(int t) => players.where((p) => p.team == t);
  _P get me => players[controlled];

  /// Takımın hücum ettiği pota.
  static Offset hoop(int t) => Offset(_w / 2, t == 0 ? _hoopY : _l - _hoopY);

  /// Yarı saha yerleşimini dünyaya çevirir. [attacking] değilse kendi
  /// potasının önünde, savunma yerinde durur.
  static Offset _spotWorld(int t, Offset s, {required bool attacking}) {
    final h = hoop(attacking ? t : 1 - t);
    final dir = h.dy < _l / 2 ? 1.0 : -1.0; // potadan sahaya doğru
    final depth = attacking ? (1.2 + s.dy * 8.2) : (1.0 + s.dy * 4.5);
    return Offset(1.2 + s.dx * (_w - 2.4), h.dy + dir * depth);
  }

  void _say(String s) {
    bannerText = s;
    banner = 1.4;
  }

  void _tipOff(int t) {
    attack = t;
    flight = null;
    isLoose = false;
    possClock = 0;
    final pg = team(t).first;
    // Kendi sahasından başlar
    final own = hoop(1 - t);
    final dir = own.dy < _l / 2 ? 1.0 : -1.0;
    for (final p in players) {
      p.pos = _spotWorld(p.team, p.home, attacking: p.team == t);
      p.vel = Offset.zero;
    }
    pg.pos = Offset(_w / 2, own.dy + dir * 11.5); // orta sahanın hemen gerisinden
    owner = pg;
    if (t == 0) controlled = players.indexOf(pg);
  }

  // ---------------------------------------------------------------- adım
  void step(double dt, Offset joy, {bool pass = false, bool shootDown = false, bool shootUp = false, bool steal = false, bool block = false, bool sprint = false}) {
    if (intro > 0) {
      intro -= dt;
      return;
    }
    if (over) return;
    time += dt;
    banner = max(0, banner - dt);
    possClock += dt;
    for (final p in players) {
      p.stealCd = max(0, p.stealCd - dt);
      p.jump = max(0, p.jump - dt);
    }
    final running = sprint && stamina > 0.05 && joy.distance > 0.2;
    stamina = (stamina + (running ? -dt * 0.35 : dt * 0.18)).clamp(0.0, 1.0);

    // Savunmada kontrol: topa en yakın oyuncum (otomatik geçiş).
    if (attack == 1 && !isLoose && flight == null) {
      final ball = ballPos;
      var best = me;
      for (final p in team(0)) {
        if ((p.pos - ball).distance < (best.pos - ball).distance - 1.2) best = p;
      }
      controlled = players.indexOf(best);
    }

    // Kendi oyuncum
    final m = me;
    final v = joy.distance > 1 ? joy / joy.distance : joy;
    m.vel = v * m.speed * (running ? 1.35 : 1);
    _move(m, dt);

    // Diğerleri
    for (final p in players) {
      if (p == m) continue;
      _ai(p, dt);
      _move(p, dt);
    }

    // Girdiler
    if (owner == m) {
      if (shootDown && meter < 0) meter = 0;
      if (meter >= 0) meter = min(1.0, meter + dt * 1.15);
      if (shootUp && meter >= 0) {
        _shoot(m, timing: meter);
        meter = -1;
      } else if (pass) {
        _passFrom(m, joy);
      }
    } else {
      meter = -1;
      if (steal) _trySteal(m, human: true);
      if (block) m.jump = 0.45;
    }

    _ballStep(dt);
  }

  void _move(_P p, double dt) {
    p.pos += p.vel * dt;
    p.pos = Offset(p.pos.dx.clamp(0.4, _w - 0.4), p.pos.dy.clamp(0.4, _l - 0.4));
    // Çarpışma: oyuncular iç içe girmesin
    for (final q in players) {
      if (q == p) continue;
      final d = p.pos - q.pos;
      final dist = d.distance;
      if (dist < 0.7 && dist > 0.001) p.pos += d / dist * (0.7 - dist) * 0.5;
    }
  }

  Offset get ballPos {
    if (flight != null) {
      final f = flight!;
      return Offset.lerp(f.from, f.to, (f.t / f.dur).clamp(0.0, 1.0))!;
    }
    if (isLoose) return loose;
    return owner!.pos;
  }

  /// Havadaki topun yüksekliği (0..1), çizim için.
  double get ballHeight {
    final f = flight;
    if (f == null) return 0;
    final k = (f.t / f.dur).clamp(0.0, 1.0);
    return sin(k * pi) * (f.shot ? 1.0 : 0.35);
  }

  void _ai(_P p, double dt) {
    final attacking = p.team == attack;
    Offset target;
    var sp = p.speed * 0.85;
    if (isLoose) {
      // Seken topa en yakın iki oyuncu koşar
      final near = [...players]..sort((a, b) => (a.pos - loose).distance.compareTo((b.pos - loose).distance));
      target = near.indexOf(p) < 2 ? loose : _spotWorld(p.team, p.home, attacking: p.team == attack);
    } else if (attacking) {
      if (owner == p) {
        target = _botCarry(p, dt);
        sp = p.speed;
      } else {
        // Boşluk yarat: yerine koş, hafif salınım
        final s = _spotWorld(p.team, p.home, attacking: true);
        target = s + Offset(sin(time * 0.9 + p.slot) * 0.8, cos(time * 0.7 + p.slot) * 0.5);
      }
    } else {
      // Adam adama savunma: eşindeki rakip ile pota arasına gir
      final man = team(1 - p.team).elementAt(p.slot);
      final h = hoop(1 - p.team);
      final toward = h - man.pos;
      final gap = owner == man ? 1.0 : 1.6;
      target = man.pos + (toward.distance > 0 ? toward / toward.distance * gap : Offset.zero);
      // Bot savunmacı: top sürene yakınsa çalmayı dener, şutta blok
      if (p.team == 1 && owner == man) {
        if ((p.pos - man.pos).distance < 1.2 && rng.nextDouble() < dt * (0.25 + p.def * 0.05)) _trySteal(p);
      }
    }
    final d = target - p.pos;
    p.vel = d.distance < 0.15 ? Offset.zero : d / d.distance * min(sp, d.distance * 4);
  }

  /// Bot top sürer: potaya yürür; boşsa şut, sıkışınca pas.
  Offset _botCarry(_P p, double dt) {
    final h = hoop(p.team);
    final dist = (p.pos - h).distance;
    final defs = team(1 - p.team).toList()..sort((a, b) => (a.pos - p.pos).distance.compareTo((b.pos - p.pos).distance));
    final press = (defs.first.pos - p.pos).distance;
    final think = rng.nextDouble() < dt * 5;
    if (think && possClock > 0.3) {
      final open = press > 1.6;
      if (dist < 2.2 || (open && dist < _three + 0.6 && rng.nextDouble() < 0.45 + p.atk * 0.04) || (dist < 5.5 && rng.nextDouble() < 0.6) || possClock > 2.8) {
        _shoot(p, timing: 0.62 + rng.nextDouble() * 0.26);
        return p.pos;
      }
      if (press < 0.9 && dist > 5 && rng.nextDouble() < 0.3) {
        _passFrom(p, Offset.zero);
        return p.pos;
      }
    }
    // Savunmacıdan sıyrılarak potaya
    final toH = (h - p.pos) / max(0.01, dist);
    final side = Offset(-toH.dy, toH.dx) * (sin(time * 1.3 + p.slot) * 0.7);
    return p.pos + (toH + side) * 3;
  }

  void _passFrom(_P p, Offset joy) {
    final mates = team(p.team).where((q) => q != p).toList();
    _P? best;
    var bestScore = -1e9;
    for (final q in mates) {
      final d = q.pos - p.pos;
      if (d.distance < 1) continue;
      var s = -d.distance * 0.25;
      if (joy.distance > 0.3) s += (d / d.distance).dx * joy.dx + (d / d.distance).dy * joy.dy * 3;
      // Önü açık mı: savunmacı uzaklığı
      final cover = team(1 - p.team).map((o) => (o.pos - q.pos).distance).reduce(min);
      s += cover * 0.8;
      // Potaya yakın olan biraz daha cazip
      s -= (q.pos - hoop(p.team)).distance * 0.08;
      if (s > bestScore) {
        bestScore = s;
        best = q;
      }
    }
    if (best == null) return;
    final to = best.pos + best.vel * 0.3;
    flight = _Flight(p.pos, to, ((to - p.pos).distance / 14).clamp(0.18, 0.6), target: best);
    owner = null;
    events.add('pass');
  }

  void _shoot(_P p, {required double timing}) {
    final h = hoop(p.team);
    final dist = (p.pos - h).distance;
    final pts = dist > _three ? 3 : 2;
    final dunk = dist < 1.6;
    // İsabet: mesafe, kart hücumu, zamanlama (0.75 ideal) ve savunma baskısı
    final timingK = 1 - ((timing - 0.75).abs() / 0.25).clamp(0.0, 1.0) * 0.55;
    final base = dunk ? 0.8 : (dist < 4 ? 0.66 : (dist < _three ? 0.5 : 0.38));
    final defs = team(1 - p.team).toList();
    final press = defs.map((o) => (o.pos - p.pos).distance).reduce(min);
    final pressK = (press / 2.2).clamp(p.team == 1 ? 0.6 : 0.42, 1.0);
    var prob = base * (0.7 + p.atk * 0.045) * timingK * pressK;
    // Geride kalan bot biraz toparlanır (maç kopmasın).
    if (p.team == 1 && score[0] - score[1] >= 8) prob = min(0.9, prob + 0.2);
    // Blok: yakındaki savunmacı zıplıyorsa (insan) ya da bot karar verirse
    for (final o in defs) {
      final close = (o.pos - p.pos).distance < 1.3;
      if (!close) continue;
      final jumping = o.jump > 0 || (o.team == 1 && rng.nextDouble() < 0.18 + o.def * 0.03);
      if (jumping && rng.nextDouble() < 0.25 + o.def * 0.04 - p.atk * 0.015) {
        _say('BLOK!');
        events.add('block');
        owner = null;
        isLoose = true;
        loose = p.pos;
        looseVel = Offset((rng.nextDouble() - 0.5) * 5, (o.pos.dy - p.pos.dy).sign * 3);
        return;
      }
    }
    final made = rng.nextDouble() < prob.clamp(0.05, 0.95);
    final to = made ? h : h + Offset((rng.nextDouble() - 0.5) * 1.6, (rng.nextDouble() - 0.5) * 1.2);
    flight = _Flight(p.pos, to, dunk ? 0.3 : 0.55 + dist * 0.03, shot: true, made: made, pts: pts);
    owner = null;
    if (dunk) _say('SMAÇ!');
    events.add('shot');
  }

  void _trySteal(_P p, {bool human = false}) {
    if (p.stealCd > 0 || owner == null || owner!.team == p.team) return;
    p.stealCd = 1.0;
    final o = owner!;
    if ((o.pos - p.pos).distance > 1.4) {
      if (human) _say('UZAK!');
      return;
    }
    final prob = (0.1 + p.def * 0.03 - o.atk * 0.018).clamp(0.05, 0.38);
    if (rng.nextDouble() < prob) {
      owner = p;
      attack = p.team;
      possClock = 0;
      _say(p.team == 0 ? 'TOP ÇALINDI!' : 'TOPU KAPTIRDIN');
      events.add('steal');
      if (p.team == 0) controlled = players.indexOf(p);
    }
  }

  void _ballStep(double dt) {
    final f = flight;
    if (f != null) {
      f.t += dt;
      // Pas yolda kesilebilir
      if (!f.shot) {
        final at = ballPos;
        for (final o in players) {
          if (o.team == f.target!.team) continue;
          if ((o.pos - at).distance < 0.55 && rng.nextDouble() < dt * (1.2 + o.def * 0.25)) {
            flight = null;
            owner = o;
            attack = o.team;
            possClock = 0;
            _say(o.team == 0 ? 'PAS ARASI!' : 'PAS KESİLDİ');
            if (o.team == 0) controlled = players.indexOf(o);
            return;
          }
        }
      }
      if (f.t >= f.dur) {
        flight = null;
        if (f.shot) {
          if (f.made) {
            final t = (f.to - hoop(0)).distance < 0.1 ? 0 : 1;
            score[t] += f.pts;
            _say(f.pts == 3 ? 'ÜÇLÜK!' : 'SAYI!');
            events.add(t == 0 ? 'score' : 'concede');
            _tipOff(1 - t);
          } else {
            // Ribaunt: top potadan seker
            isLoose = true;
            loose = f.to;
            final h = f.to.dy < _l / 2 ? 1.0 : -1.0;
            looseVel = Offset((rng.nextDouble() - 0.5) * 4, h * (2 + rng.nextDouble() * 2.5));
            events.add('miss');
          }
        } else {
          owner = f.target;
          attack = f.target!.team;
          if (attack == 0) controlled = players.indexOf(f.target!);
        }
      }
      return;
    }
    if (isLoose) {
      loose += looseVel * dt;
      looseVel *= pow(0.12, dt).toDouble();
      loose = Offset(loose.dx.clamp(0.3, _w - 0.3), loose.dy.clamp(0.3, _l - 0.3));
      _P? got;
      var best = 0.75;
      for (final p in players) {
        // Savunma ribauntu avantajı: potanın önünde duran taraf.
        final d = (p.pos - loose).distance - (p.ath + p.def) * 0.015 - (p.team != attack ? 0.25 : 0);
        if (d < best) {
          best = d;
          got = p;
        }
      }
      if (got != null) {
        isLoose = false;
        owner = got;
        if (got.team != attack) possClock = 0;
        attack = got.team;
        if (got.team == 0) controlled = players.indexOf(got);
        events.add('rebound');
      }
    }
  }
}

// ======================================================================= ekran

class BasketballMatchScreen extends StatefulWidget {
  const BasketballMatchScreen({super.key, required this.me, required this.rival, this.tournament});
  final MatchTeam me, rival;
  final String? tournament;

  @override
  State<BasketballMatchScreen> createState() => _BasketballMatchScreenState();
}

class _BasketballMatchScreenState extends State<BasketballMatchScreen> with SingleTickerProviderStateMixin {
  late final _BSim sim = _BSim(widget.me, widget.rival);
  late final Ticker _ticker = createTicker(_tick);
  final _audio = MatchAudio();
  Duration _last = Duration.zero;
  Offset _joy = Offset.zero;
  bool _pass = false, _shootDown = false, _shootUp = false, _steal = false, _block = false, _sprint = false;
  bool _ended = false;

  @override
  void initState() {
    super.initState();
    _ticker.start();
    _audio.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _audio.dispose();
    super.dispose();
  }

  void _tick(Duration t) {
    final dt = ((t - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 20);
    _last = t;
    if (dt <= 0) return;
    // Sabit adım
    var left = dt * _pace;
    while (left > 0) {
      final s = min(1 / 120, left);
      sim.step(s, _joy, pass: _pass, shootDown: _shootDown, shootUp: _shootUp, steal: _steal, block: _block, sprint: _sprint);
      _pass = _shootDown = _shootUp = _steal = _block = false;
      left -= s;
    }
    for (final e in sim.events) {
      switch (e) {
        case 'score':
          _audio.play('goal', volume: 0.7);
          HapticFeedback.mediumImpact();
        case 'concede':
          _audio.play('groan');
        case 'block' || 'steal':
          _audio.play('ooh');
          HapticFeedback.lightImpact();
        case 'shot' || 'pass':
          _audio.play('kick', volume: 0.4);
      }
    }
    sim.events.clear();
    final ballY = sim.ballPos.dy;
    _audio.intensity((1 - (min(ballY, _l - ballY) / (_l / 2))).clamp(0.0, 1.0));
    if (sim.over && !_ended) {
      _ended = true;
      _audio.play('whistle_end', volume: 0.8);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final mine = sim.attack == 0;
    return Scaffold(
      backgroundColor: const Color(0xFF0E0C12),
      body: Stack(
        children: [
          Positioned.fill(
            top: pad.top + 74,
            bottom: 212 + pad.bottom,
            child: CustomPaint(painter: _CourtPainter(sim, widget.me.color, widget.rival.color)),
          ),
          // Skor tablosu
          Positioned(top: pad.top + 8, left: 0, right: 0, child: Center(child: _scoreboard())),
          Positioned(
            top: pad.top + 4,
            left: 4,
            child: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close_rounded, color: Colors.white),
              style: IconButton.styleFrom(backgroundColor: const Color(0x66000000)),
            ),
          ),
          if (sim.banner > 0 && sim.bannerText != null)
            Positioned(
              top: pad.top + 140,
              left: 0,
              right: 0,
              child: Center(
                child: Opacity(
                  opacity: sim.banner.clamp(0.0, 1.0),
                  child: Text(
                    sim.bannerText!,
                    style: TextStyle(
                      fontFamily: AppFonts.family,
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFFFFE15A),
                      shadows: const [Shadow(color: Colors.black, offset: Offset(2, 3), blurRadius: 4)],
                    ),
                  ),
                ),
              ),
            ),
          // Kontroller
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: 212 + pad.bottom,
              padding: EdgeInsets.fromLTRB(14, 10, 14, 8 + pad.bottom),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0xAA000000)],
                ),
              ),
              child: Row(
                children: [
                  GameJoystick(size: 150, onChanged: (v) => _joy = v),
                  const Spacer(),
                  SizedBox(
                    width: 206,
                    height: 186,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: mine
                          ? [
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: _Orb(
                                  label: 'ŞUT',
                                  sprite: 'basket',
                                  size: 100,
                                  ramp: rampRed,
                                  charge: sim.meter >= 0 ? sim.meter : null,
                                  sweet: true,
                                  onDown: () => _shootDown = true,
                                  onUp: () => _shootUp = true,
                                ),
                              ),
                              Positioned(
                                right: 106,
                                bottom: 0,
                                child: _Orb(label: 'PAS', sprite: 'swap', size: 84, ramp: rampBlue, onDown: () => _pass = true),
                              ),
                              Positioned(right: 30, bottom: 108, child: _sprintOrb()),
                            ]
                          : [
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: _Orb(label: 'BLOK', sprite: 'palm', size: 100, ramp: rampIndigo, onDown: () => _block = true),
                              ),
                              Positioned(
                                right: 106,
                                bottom: 0,
                                child: _Orb(label: 'ÇAL', sprite: 'shield', size: 84, ramp: rampRed, onDown: () => _steal = true),
                              ),
                              Positioned(right: 30, bottom: 108, child: _sprintOrb()),
                            ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (sim.intro > 0) Positioned.fill(child: _introView()),
          if (sim.over) Positioned.fill(child: _endView()),
        ],
      ),
    );
  }

  Widget _sprintOrb() => _Orb(
    label: 'KOŞ',
    sprite: 'bolt',
    size: 64,
    ramp: rampGreen,
    charge: sim.stamina,
    onDown: () => _sprint = true,
    onUp: () => _sprint = false,
  );

  Widget _scoreboard() {
    final t = max(0, (_matchSeconds - sim.time) / _pace).ceil();
    Widget side(MatchTeam team, int s, bool left) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!left) Text('$s', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
        if (!left) const SizedBox(width: 10),
        Container(width: 10, height: 26, decoration: BoxDecoration(color: team.color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 104),
          child: Text(
            team.name.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 0.3),
          ),
        ),
        if (left) const SizedBox(width: 10),
        if (left) Text('$s', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
      ],
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: BoxDecoration(
        color: const Color(0xE60D0D11),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          side(widget.me, sim.score[0], true),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$t', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFFFFB13A))),
                const Text('SN', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white54)),
              ],
            ),
          ),
          side(widget.rival, sim.score[1], false),
        ],
      ),
    );
  }

  Widget _introView() => Container(
    color: const Color(0x99000000),
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('BASKETBOL', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 4, color: Color(0xFFFFB13A))),
        const SizedBox(height: 8),
        Text('${widget.me.name}  vs  ${widget.rival.name}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 18),
        const Text(
          'Joystick: oyuncunu yönet\nŞUT basılı tut, halka yeşildeyken bırak\nSavunmada ÇAL ve BLOK',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13.5, height: 1.5, color: Colors.white70, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );

  Widget _endView() {
    final (a, b) = (sim.score[0], sim.score[1]);
    final win = a > b, draw = a == b;
    return Container(
      color: const Color(0xCC000000),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            draw ? 'BERABERE' : (win ? 'KAZANDIN!' : 'KAYBETTİN'),
            style: TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
              color: win ? const Color(0xFFFFE15A) : Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          Text('$a - $b', style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900)),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => Navigator.pop(context, (a, b)),
            child: Text(widget.tournament != null ? 'Devam' : 'Bitir'),
          ),
        ],
      ),
    );
  }
}

/// Yuvarlak piksel tuş (futboldakiyle aynı aile). [sweet]: şut halkasında
/// ideal bırakma bölgesini yeşil gösterir.
class _Orb extends StatefulWidget {
  const _Orb({
    required this.label,
    required this.sprite,
    required this.size,
    required this.ramp,
    required this.onDown,
    this.onUp,
    this.charge,
    this.sweet = false,
  });
  final String label, sprite;
  final double size;
  final List<Color> ramp;
  final VoidCallback onDown;
  final VoidCallback? onUp;
  final double? charge;
  final bool sweet;

  @override
  State<_Orb> createState() => _OrbState();
}

class _OrbState extends State<_Orb> {
  bool _down = false;
  void _set(bool v) {
    if (_down == v) return;
    setState(() => _down = v);
    v ? widget.onDown() : widget.onUp?.call();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: SizedBox(
        width: s,
        height: s + 4,
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _OrbPainter(widget.ramp, _down, widget.charge, widget.sweet))),
            Positioned(
              left: 0,
              right: 0,
              top: s * 0.2 + (_down ? 3 : 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Sprite(widget.sprite, size: s * 0.34, cells: 16),
                  Text(
                    widget.label,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: max(11.0, s * 0.14),
                      letterSpacing: 1.4,
                      color: widget.ramp[5],
                      shadows: [Shadow(color: widget.ramp[0], offset: const Offset(1.5, 1.5))],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.ramp, this.down, this.charge, this.sweet);
  final List<Color> ramp;
  final bool down, sweet;
  final double? charge;

  @override
  void paint(Canvas canvas, Size size) {
    final u = (size.width / 30).clamp(1.5, 4.0);
    final r = size.width / 2 - u * 2;
    final c = Offset(size.width / 2, size.width / 2 + (down ? u : 0));
    void disc(Offset o, double rr, Color col) {
      final p = Paint()..color = col;
      final n = (rr / u).round();
      for (var y = -n; y < n; y++) {
        final w = sqrt(max(0, n * n - (y + 0.5) * (y + 0.5))).round();
        canvas.drawRect(Rect.fromLTWH(o.dx - w * u, o.dy + y * u, w * 2 * u + 0.5, u + 0.5), p);
      }
    }

    if (!down) disc(c + Offset(0, u * 1.5), r, const Color(0x88000000));
    disc(c, r, const Color(0xFF0B0A0E));
    disc(c, r - u, ramp[1]);
    disc(c - Offset(0, u * 0.6), r - u * 2, down ? ramp[2] : ramp[3]);
    disc(c + Offset(0, r * 0.35), r * 0.55, down ? ramp[1] : ramp[2]);
    disc(c - Offset(r * 0.42, r * 0.5), r * 0.16, ramp[5]);
    if (charge != null) {
      const n = 20;
      final filled = (charge! * n).floor();
      for (var i = 0; i < n; i++) {
        final a = -pi / 2 + i / n * 2 * pi;
        final at = c + Offset(cos(a), sin(a)) * (r + u * 0.3);
        final k = i / n;
        final inSweet = sweet && (k - 0.75).abs() < 0.1;
        canvas.drawRect(Rect.fromCenter(center: at, width: u * 2.2, height: u * 2.2), Paint()..color = const Color(0xFF0B0A0E));
        canvas.drawRect(
          Rect.fromCenter(center: at, width: u * 1.4, height: u * 1.4),
          Paint()
            ..color = i < filled
                ? (inSweet ? const Color(0xFF3CF07A) : const Color(0xFFFFE9A8))
                : (inSweet ? const Color(0xFF1C5A30) : const Color(0xFF2A2931)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_OrbPainter o) => true;
}

// ======================================================================= saha

class _CourtPainter extends CustomPainter {
  _CourtPainter(this.sim, this.c0, this.c1);
  final _BSim sim;
  final Color c0, c1;

  @override
  void paint(Canvas canvas, Size size) {
    // Tribün zemini
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF15121C));
    final rnd = Random(3);
    final crowd = [const Color(0xFF6B4A8C), const Color(0xFFB0485A), const Color(0xFF4A7AB0), const Color(0xFFE6B53A)];
    for (var i = 0; i < 260; i++) {
      final x = rnd.nextDouble() * size.width, y = rnd.nextDouble() * size.height;
      canvas.drawRect(Rect.fromLTWH(x, y, 3, 3), Paint()..color = crowd[i % 4].withValues(alpha: 0.55));
    }
    final s = min((size.width - 24) / _w, (size.height - 16) / _l);
    final o = Offset((size.width - _w * s) / 2, (size.height - _l * s) / 2);
    Offset w2s(Offset p) => o + p * s;

    // Parke
    final court = Rect.fromLTWH(o.dx, o.dy, _w * s, _l * s);
    canvas.drawRect(court.inflate(s * 0.6), Paint()..color = const Color(0xFF7A3B1E));
    canvas.drawRect(court, Paint()..color = const Color(0xFFD39A5B));
    for (var x = 0.0; x < _w; x += 0.75) {
      canvas.drawRect(
        Rect.fromLTWH(o.dx + x * s, o.dy, s * 0.06, _l * s),
        Paint()..color = const Color(0xFFBF8549).withValues(alpha: 0.6),
      );
    }
    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.5, s * 0.07);
    canvas.drawRect(court, line);
    canvas.drawLine(w2s(const Offset(0, _l / 2)), w2s(const Offset(_w, _l / 2)), line);
    canvas.drawCircle(w2s(const Offset(_w / 2, _l / 2)), 1.8 * s, line);
    canvas.drawCircle(w2s(const Offset(_w / 2, _l / 2)), 1.8 * s, Paint()..color = const Color(0x33FFFFFF));
    for (final top in [true, false]) {
      final hy = top ? _hoopY : _l - _hoopY;
      final dir = top ? 1.0 : -1.0;
      // Boya alanı
      final key = Rect.fromPoints(w2s(Offset(_w / 2 - 2.45, top ? 0 : _l)), w2s(Offset(_w / 2 + 2.45, top ? 5.8 : _l - 5.8)));
      canvas.drawRect(key, Paint()..color = (top ? c1 : c0).withValues(alpha: 0.35));
      canvas.drawRect(key, line);
      canvas.drawCircle(w2s(Offset(_w / 2, top ? 5.8 : _l - 5.8)), 1.8 * s, line);
      // Üçlük çizgisi: yan düz kısımlar + yay
      final hc = w2s(Offset(_w / 2, hy));
      canvas.drawLine(w2s(Offset(0.9, top ? 0 : _l)), w2s(Offset(0.9, hy + dir * 2.9)), line);
      canvas.drawLine(w2s(Offset(_w - 0.9, top ? 0 : _l)), w2s(Offset(_w - 0.9, hy + dir * 2.9)), line);
      final a0 = asin(((_w / 2 - 0.9) / _three).clamp(-1.0, 1.0));
      canvas.drawArc(
        Rect.fromCircle(center: hc, radius: _three * s),
        top ? pi / 2 - a0 : -pi / 2 - a0,
        a0 * 2,
        false,
        line,
      );
      // Pota: panya + çember
      canvas.drawRect(
        Rect.fromCenter(center: w2s(Offset(_w / 2, hy - dir * 0.45)), width: 1.8 * s, height: s * 0.18),
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        hc,
        0.32 * s,
        Paint()
          ..color = const Color(0xFFFF6A1A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(2, s * 0.1),
      );
    }

    // Oyuncular (yukarıdakiler önce)
    final ps = [...sim.players]..sort((a, b) => a.pos.dy.compareTo(b.pos.dy));
    // İsim etiketleri en sonda, çakışanlar kaydırılarak çizilir.
    final labels = <(TextPainter, Offset, bool)>[];
    for (final p in ps) {
      final at = w2s(p.pos);
      final r = s * 0.42;
      final kit = p.team == 0 ? c0 : c1;
      final controlled = p == sim.me;
      canvas.drawOval(Rect.fromCenter(center: at + Offset(0, r * 0.9), width: r * 2.2, height: r * 0.9), Paint()..color = const Color(0x55000000));
      if (controlled) {
        canvas.drawOval(
          Rect.fromCenter(center: at + Offset(0, r * 0.9), width: r * 2.8, height: r * 1.2),
          Paint()
            ..color = const Color(0xFFFFE15A)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
      final lift = p.jump > 0 ? sin(p.jump / 0.45 * pi) * r * 0.8 : 0.0;
      final body = at - Offset(0, lift);
      // Forma
      final shirt = RRect.fromRectAndRadius(
        Rect.fromCenter(center: body + Offset(0, -r * 0.1), width: r * 1.7, height: r * 1.5),
        Radius.circular(r * 0.35),
      );
      // Kollar ve bacaklar (koşarken sallanır; top sendeyse bir el sektirir)
      final skin = faceFor(p.item?.name ?? '${p.team}${p.slot}').look.skinColor;
      final moving = p.vel.distance > 0.4;
      final swing = moving ? sin(sim.time * 14 + p.slot) : 0.0;
      final limb = Paint()
        ..color = skin
        ..strokeWidth = r * 0.36
        ..strokeCap = StrokeCap.round;
      final outline = Paint()
        ..color = const Color(0xFF0B0A0E)
        ..strokeWidth = r * 0.36 + 2.4
        ..strokeCap = StrokeCap.round;
      final hip = body + Offset(0, r * 0.6);
      final shorts = Paint()..color = Color.lerp(kit, Colors.black, 0.35)!;
      for (final sd in [-1.0, 1.0]) {
        final a = hip + Offset(sd * r * 0.4, 0), b = hip + Offset(sd * r * 0.45 + swing * sd * r * 0.25, r * 0.85);
        canvas.drawLine(a, b, outline);
        canvas.drawLine(a, b, limb);
      }
      canvas.drawRect(Rect.fromCenter(center: hip + Offset(0, r * 0.1), width: r * 1.5, height: r * 0.5), shorts);
      final hasBall = sim.owner == p && sim.flight == null && !sim.isLoose;
      final blocking = p.jump > 0;
      handFor(double sd) {
        if (blocking) return body + Offset(sd * r * 0.7, -r * 2.6);
        if (hasBall && sd > 0) return body + Offset(r * 1.25, r * 0.15 + dribble(p) * r * 0.5);
        return body + Offset(sd * r * 1.15, r * 0.55 + (moving ? swing * sd * r * 0.25 : 0));
      }
      for (final sd in [-1.0, 1.0]) {
        final sh = body + Offset(sd * r * 0.8, -r * 0.6);
        final hd = handFor(sd);
        canvas.drawLine(sh, hd, outline);
        canvas.drawLine(sh, hd, limb);
      }
      canvas.drawRRect(shirt.inflate(1.2), Paint()..color = const Color(0xFF0B0A0E));
      canvas.drawRRect(shirt, Paint()..color = kit);
      final no = TextPainter(
        text: TextSpan(
          text: '${athleteNumber(p.name) ?? (p.slot * 7 + 4 + p.team * 3) % 99}',
          style: TextStyle(fontFamily: AppFonts.family, fontSize: r * 0.8, fontWeight: FontWeight.w900, color: Colors.white, height: 1),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      no.paint(canvas, body + Offset(-no.width / 2, -r * 0.45));
      // Kafa: kartın piksel yüzü
      final head = r * 1.5;
      canvas.save();
      canvas.translate(body.dx - head / 2, body.dy - r * 0.85 - head);
      canvas.scale(head / 13);
      canvas.drawPicture(faceFor(p.item?.name ?? '${p.team}${p.slot}').picture);
      canvas.restore();
      // İsim (futboldaki gibi)
      final nm = TextPainter(
        text: TextSpan(
          text: shortName(p.item?.name),
          style: TextStyle(
            fontFamily: AppFonts.family,
            fontSize: max(8.0, r * 0.62),
            fontWeight: FontWeight.w800,
            color: controlled ? const Color(0xFFFFE15A) : Colors.white,
            height: 1,
            shadows: const [Shadow(color: Colors.black, blurRadius: 2), Shadow(color: Colors.black, offset: Offset(1, 1))],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      labels.add((nm, at + Offset(-nm.width / 2, r * 1.75), controlled));
      if (controlled) {
        final tip = body + Offset(0, -r * 0.85 - head - 5);
        canvas.drawPath(
          Path()
            ..moveTo(tip.dx - 5, tip.dy - 6)
            ..lineTo(tip.dx + 5, tip.dy - 6)
            ..lineTo(tip.dx, tip.dy)
            ..close(),
          Paint()..color = const Color(0xFFFFE15A),
        );
      }
    }

    // Kontrol edilen önce yerleşir; diğerleri çakışırsa aşağı kayar, olmazsa gizlenir.
    labels.sort((a, b) => (b.$3 ? 1 : 0) - (a.$3 ? 1 : 0));
    final placed = <Rect>[];
    for (final (tp, pos, _) in labels) {
      Rect? spot;
      for (final dy in [0.0, tp.height + 1, -(tp.height + 1) * 2]) {
        final rc = Rect.fromLTWH(pos.dx, pos.dy + dy, tp.width, tp.height).inflate(1);
        if (!placed.any((q) => q.overlaps(rc))) {
          spot = rc;
          break;
        }
      }
      if (spot == null) continue;
      placed.add(spot);
      tp.paint(canvas, spot.topLeft + const Offset(1, 1));
    }

    // Top: sahibi varsa elinin altında sektirilir
    final own = sim.owner;
    if (own != null && sim.flight == null && !sim.isLoose) {
      final r = s * 0.42;
      final lift = own.jump > 0 ? sin(own.jump / 0.45 * pi) * r * 0.8 : 0.0;
      final body = w2s(own.pos) - Offset(0, lift);
      final hand = body + Offset(r * 1.25, r * 0.15 + dribble(own) * r * 0.5);
      final floor = w2s(own.pos) + Offset(r * 1.25, r * 0.95);
      final k = (sin(sim.time * 9) + 1) / 2; // 0 = yerde, 1 = elde
      final br = s * 0.26;
      final c = Offset.lerp(floor, hand + Offset(0, br), k)!;
      canvas.drawOval(Rect.fromCenter(center: floor + Offset(0, br * 0.3), width: br * (1.2 + k * 0.6), height: br * 0.6), Paint()..color = const Color(0x66000000));
      canvas.drawCircle(c, br + 1.2, Paint()..color = const Color(0xFF3A1A08));
      canvas.drawCircle(c, br, Paint()..color = const Color(0xFFE8731F));
      canvas.drawLine(c - Offset(br, 0), c + Offset(br, 0), Paint()..color = const Color(0xFF3A1A08)..strokeWidth = 1);
      return;
    }
    final bp = w2s(sim.ballPos);
    final h = sim.ballHeight;
    final br = s * (0.26 + h * 0.18);
    final lifted = bp - Offset(0, h * s * 2.4 + (sim.owner != null ? s * 0.1 : 0));
    canvas.drawOval(Rect.fromCenter(center: bp + Offset(0, s * 0.2), width: br * 1.6, height: br * 0.7), Paint()..color = const Color(0x66000000));
    canvas.drawCircle(lifted, br + 1.2, Paint()..color = const Color(0xFF3A1A08));
    canvas.drawCircle(lifted, br, Paint()..color = const Color(0xFFE8731F));
    canvas.drawLine(lifted - Offset(br, 0), lifted + Offset(br, 0), Paint()..color = const Color(0xFF3A1A08)..strokeWidth = 1);
  }

  /// Sektiren elin dikey ofseti: top yerdeyken el aşağıda.
  double dribble(_P p) => (1 - (sin(sim.time * 9) + 1) / 2) * 0.8;

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

/// Testler için: tüm maçı ekransız oynatır. [play] ise "insan" oyuncu potaya
/// yürür, yakınken şut atar, savunmada topa koşup çalmayı dener.
final debugTally = <String, int>{};

@visibleForTesting
(int, int) debugBasketballRun(MatchTeam a, MatchTeam b, {required bool play, int seed = 7}) {
  final s = _BSim(a, b, seed: seed);
  var charging = 0.0;
  var guard = 0;
  while (!s.over && guard++ < 200000) {
    var joy = Offset.zero;
    var down = false, up = false, steal = false;
    if (play) {
      final m = s.me;
      if (s.owner == m) {
        final h = _BSim.hoop(0);
        final d = h - m.pos;
        joy = d.distance > 0 ? d / d.distance : Offset.zero;
        if (d.distance < 2.5 || charging > 0) {
          if (charging == 0) down = true;
          charging += 1 / 120;
          if (charging > 0.65) {
            up = true;
            charging = 0;
          }
        }
      } else {
        // Top ile kendi potası arasında, 1.6 m mesafede durur.
        final own = _BSim.hoop(1);
        final b = s.ballPos;
        final toward = own - b;
        final spot = b + (toward.distance > 0 ? toward / toward.distance * 1.6 : Offset.zero);
        final d = (s.isLoose && (b - m.pos).distance < 4 ? b : spot) - m.pos;
        joy = d.distance > 0.3 ? d / d.distance : Offset.zero;
        steal = d.distance < 1.2 && s.rng.nextDouble() < 0.02; // insan: arada bir dener
      }
    }
    final att = s.attack;
    s.step(1 / 120, joy, shootDown: down, shootUp: up, steal: steal);
    for (final e in s.events) {
      debugTally['$att:$e'] = (debugTally['$att:$e'] ?? 0) + 1;
    }
    s.events.clear();
  }
  return (s.score[0], s.score[1]);
}
