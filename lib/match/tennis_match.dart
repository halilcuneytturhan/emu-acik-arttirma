import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../app/fonts.dart';
import '../core/models.dart';
import '../widgets/game_joystick.dart';
import '../widgets/game_orb.dart';
import '../widgets/sprites.dart';
import 'football_match.dart' show MatchTeam, shortName;
import 'match_audio.dart';
import 'player_look.dart';
import 'venue.dart';

/// Tenis maçı: futbol ve basketbol gibi tam ekran, joystick'li.
/// Takımın en güçlü kartı kortta oynar; skor tie-break gibi sayılır
/// (7 sayıyı alan kazanır; süre bitince önde olan, eşitse altın sayı).
Future<(int, int)?> showTennisMatch(
  BuildContext context, {
  required Category category,
  required MatchTeam me,
  required MatchTeam rival,
  String? tournament,
}) => Navigator.of(context).push<(int, int)?>(
  MaterialPageRoute(builder: (_) => TennisMatchScreen(me: me, rival: rival, tournament: tournament)),
);

bool isTennisCategory(Category c) => c.id == 'tennis_stars';

// Kort ölçüleri (metre). y=0 rakibin dip çizgisi, sen alttasın.
const _cw = 10.97, _cl = 23.77;
const _sx0 = 1.37, _sx1 = _cw - 1.37; // tekler çizgileri
const _net = _cl / 2;
const _svc = 6.40; // servis çizgisinin fileye uzaklığı
const _netH = 0.914;
const _g = 9.8;
const _target = 7;

/// Maç gerçek zamanda 60 sn; oyun %80 tempoda akar.
const _pace = 0.8;
const _matchSeconds = 60.0 * _pace;

class _TP {
  _TP(this.side, this.item)
    : vurus = _score(item, 0),
      hareket = _score(item, 1),
      mental = _score(item, 2);
  final int side; // 0 ben (altta), 1 rakip (üstte)
  final Item? item;
  final double vurus, hareket, mental;
  Offset pos = Offset.zero, vel = Offset.zero;
  double swing = 0;

  static double _score(Item? it, int i) {
    if (it == null) return 5;
    final v = it.scores.values.toList();
    return (i < v.length ? v[i] : 5).toDouble();
  }

  double get speed => 4.4 + hareket * 0.22;
  double get reach => 1.25 + hareket * 0.03;
  String get name => item?.name ?? '';
}

/// En güçlü kart (puan toplamı en yüksek olan).
Item? bestOf(MatchTeam t) {
  Item? best;
  var bv = -1.0;
  for (final it in t.items) {
    if (it == null) continue;
    final v = it.scores.values.fold<double>(0, (a, b) => a + b);
    if (v > bv) {
      bv = v;
      best = it;
    }
  }
  return best;
}

class _TSim {
  _TSim(MatchTeam a, MatchTeam b, {int seed = 7}) : rng = Random(seed) {
    p = [_TP(0, bestOf(a)), _TP(1, bestOf(b))];
    firstServer = rng.nextInt(2);
    _setupServe();
  }

  final Random rng;
  late final List<_TP> p;
  final score = [0, 0];
  late final int firstServer;

  // Top
  Offset ball = Offset.zero;
  double z = 0, vz = 0;
  Offset bv = Offset.zero;
  bool live = false, serving = true, secondServe = false;
  int lastHitter = 0, bounces = 0;
  bool bouncedValid = false; // ilk sekme doğru yerde mi oldu
  bool serveBall = false; // havadaki top servis mi

  double time = 0, intro = 2.4 * _pace, pause = 0, banner = 0, stamina = 1;
  double serveWait = 0;
  String? bannerText;
  int rally = 0;
  final events = <String>[];
  double camY = double.nan; // ekran kamerası (çizim)

  bool get over => _done;
  bool _done = false;
  bool get golden => time >= _matchSeconds && score[0] == score[1];

  int get server {
    final n = score[0] + score[1];
    // Tie-break düzeni: ilk sayı A, sonra her iki sayıda bir değişir.
    final k = n == 0 ? 0 : ((n + 1) ~/ 2);
    return k.isEven ? firstServer : 1 - firstServer;
  }

  /// Sayı çiftse sağ (deuce) taraftan servis.
  bool get deuceSide => (score[0] + score[1]).isEven;

  /// Rakip 2+ sayı gerideyse biraz toparlanır (maç kopmasın).
  bool get botBoost => score[0] - score[1] >= 2;

  _TP get me => p[0];
  _TP get foe => p[1];

  void _say(String s) {
    bannerText = s;
    banner = 1.4;
  }

  void _setupServe() {
    live = false;
    serving = true;
    secondServe = false;
    rally = 0;
    final s = server;
    // Servis atan dip çizginin arkasında, çapraz tarafta.
    final right = deuceSide;
    for (final pl in p) {
      final bottom = pl.side == 0;
      final y = bottom ? _cl + 0.6 : -0.6;
      // Alttaki oyuncu için "sağ" x büyük; üstteki için x küçük.
      final serverX = bottom == right ? _cw / 2 + 1.6 : _cw / 2 - 1.6;
      if (pl.side == s) {
        pl.pos = Offset(bottom ? serverX : _cw - serverX, y);
      } else {
        // Karşılayan: çapraz kutunun arkasında
        final rx = pl.side == 0 ? (right ? _cw / 2 + 2.6 : _cw / 2 - 2.6) : (right ? _cw / 2 - 2.6 : _cw / 2 + 2.6);
        pl.pos = Offset(rx, bottom ? _cl + 0.4 : -0.4);
      }
      pl.vel = Offset.zero;
    }
    final sp = p[s].pos;
    ball = sp + Offset(s == 0 ? 0.35 : -0.35, 0);
    z = 1.0;
    vz = 0;
    bv = Offset.zero;
    serveWait = s == 1 ? 0.9 : 3.0; // sen 3 sn içinde atmazsan otomatik
  }

  // ------------------------------------------------------------------ fizik

  /// Topu [from]'dan [to]'ya [t] sn'de, [z0] yüksekliğinden yere düşecek şekilde at.
  void _launch(Offset from, Offset to, double t, double z0) {
    ball = from;
    z = z0;
    bv = (to - from) / t;
    vz = (0.5 * _g * t * t - z0) / t;
    bounces = 0;
    bouncedValid = false;
    live = true;
  }

  /// Topun bir sonraki vuruş için en iyi yerini tahmin eder (ilk sekmeden sonra
  /// yükselip inerken bel hizası). Sekmeden önce ulaşılabilirse vole noktası.
  Offset predictHit(_TP pl) {
    var b = ball, v = bv, zz = z, vzz = vz;
    var bn = bounces;
    const dt = 1 / 60;
    Offset? best;
    for (var i = 0; i < 240; i++) {
      b += v * dt;
      vzz -= _g * dt;
      zz += vzz * dt;
      if (zz <= 0) {
        zz = 0;
        vzz = -vzz * 0.62;
        v *= 0.8;
        bn++;
        if (bn >= 2) break;
      }
      final mine = pl.side == 0 ? b.dy > _net + 1 : b.dy < _net - 1;
      if (!mine) continue;
      if (bn == 1 && vzz < 0 && zz < 1.2) return b;
      best ??= bn == 1 ? b : null;
    }
    return best ?? b;
  }

  /// Topun ilk yere değeceği nokta (sekmeden önceyse).
  Offset landing() {
    if (bounces > 0) return ball;
    // z + vz t - g t²/2 = 0
    final t = (vz + sqrt(vz * vz + 2 * _g * max(0, z))) / _g;
    return ball + bv * t;
  }

  void _endPoint(int winner, String why) {
    if (!live && !serving) return;
    live = false;
    serving = false;
    score[winner]++;
    events.add(winner == 0 ? 'score' : 'concede');
    _say(why);
    pause = 1.2;
    if (score[winner] >= _target || (time >= _matchSeconds && score[0] != score[1])) {
      _done = true;
    }
  }

  // ------------------------------------------------------------------ vuruş

  /// [pl] topa vurur. [aim] -1..1 yön, [lob] yüksek top.
  void _hit(_TP pl, double aim, {bool lob = false, double? quality}) {
    final bottom = pl.side == 0;
    final d = (ball - pl.pos).distance;
    var q = quality ?? (1 - (d / pl.reach) * 0.55 - ((z - 0.9).abs() / 2.2)).clamp(0.0, 1.0);
    if (z > 2.4 && !lob) {
      // Smaç: yüksek top sert iner
      q = min(1, q + 0.25);
    }
    pl.swing = 0.3;
    rally++;
    events.add(lob ? 'lob' : 'hit');
    // Hedef: rakip yarı saha
    final cx = _cw / 2 + aim * 3.3;
    final depth = lob ? 1.6 + rng.nextDouble() * 1.4 : 2.2 + rng.nextDouble() * 3.4;
    final ty = bottom ? depth : _cl - depth;
    final err = (1 - q) * 1.9 + (10 - pl.vurus) * 0.16 + (10 - pl.mental) * 0.05;
    final ang = rng.nextDouble() * pi * 2;
    final rad = err * sqrt(rng.nextDouble());
    final tgt = Offset(cx + cos(ang) * rad, ty + sin(ang) * rad * 1.2);
    final t = lob ? 1.9 : (1.3 - pl.vurus * 0.035) * (z > 2.4 ? 0.8 : 1.0);
    final from = ball;
    final z0 = max(0.5, z);
    _launch(from, tgt, t, z0);
    serveBall = false;
    lastHitter = pl.side;
    // Kötü vuruş fileye takılabilir
    if (!lob && rng.nextDouble() < (1 - q) * 0.18 + (10 - pl.mental) * 0.006) {
      vz *= 0.55;
    }
  }

  void _serve(_TP pl, {required bool human, double quality = 0.8}) {
    final bottom = pl.side == 0;
    final right = deuceSide;
    // Çapraz servis kutusu (karşı yarıda)
    final boxX0 = (bottom == right) ? _sx0 : _cw / 2;
    final boxX1 = boxX0 + (_sx1 - _sx0) / 2;
    final boxY0 = bottom ? _net - _svc : _net;
    final boxY1 = boxY0 + _svc;
    final strong = !secondServe;
    final aimX = boxX0 + (boxX1 - boxX0) * (0.2 + rng.nextDouble() * 0.6);
    final aimY = bottom ? boxY0 + 0.8 + rng.nextDouble() * 1.6 : boxY1 - 0.8 - rng.nextDouble() * 1.6;
    final faultP = (pl.side == 1 && botBoost ? 0.3 : 1.0) * (strong ? 0.22 - pl.vurus * 0.012 + (1 - quality) * 0.2 : 0.04);
    var tgt = Offset(aimX, aimY);
    if (rng.nextDouble() < faultP) {
      // Hatalı servis: kutunun dışına
      tgt += Offset((rng.nextBool() ? 1 : -1) * 1.6, bottom ? -1.5 : 1.5);
    }
    final t = strong ? 1.05 - pl.vurus * 0.03 : 1.35;
    pl.swing = 0.3;
    events.add('serve');
    _launch(ball, tgt, t, 2.6);
    serving = false;
    serveBall = true;
    lastHitter = pl.side;
    rally = 0;
  }

  bool _inServiceBox(Offset b, int hitter) {
    final bottom = hitter == 0;
    final right = deuceSide;
    final boxX0 = (bottom == right) ? _sx0 : _cw / 2;
    final boxX1 = boxX0 + (_sx1 - _sx0) / 2;
    final y0 = bottom ? _net - _svc : _net;
    return b.dx >= boxX0 - 0.05 && b.dx <= boxX1 + 0.05 && b.dy >= y0 - 0.05 && b.dy <= y0 + _svc + 0.05;
  }

  bool _inSingles(Offset b, int hitter) {
    final half = hitter == 0 ? (b.dy >= -0.05 && b.dy <= _net) : (b.dy >= _net && b.dy <= _cl + 0.05);
    return half && b.dx >= _sx0 - 0.05 && b.dx <= _sx1 + 0.05;
  }

  // ------------------------------------------------------------------ adım

  void step(double dt, Offset joy, {bool hit = false, bool lob = false, bool sprint = false}) {
    if (_done) return;
    time += dt;
    banner = max(0, banner - dt);
    for (final pl in p) {
      pl.swing = max(0, pl.swing - dt);
    }
    if (intro > 0) {
      intro -= dt;
      return;
    }
    if (pause > 0) {
      pause -= dt;
      if (pause <= 0) {
        if (golden) _say('ALTIN SAYI!');
        _setupServe();
      }
      return;
    }

    // Benim hareketim
    final run = sprint && stamina > 0.05;
    stamina = (stamina + (run ? -0.45 : 0.22) * dt).clamp(0.0, 1.0);
    var mv = joy;
    if (mv.distance < 0.15 && live && bv.dy > 0) {
      // Joystick boştayken topa doğru hafif yardım
      final spot = predictHit(me) + const Offset(-0.5, 0.3);
      final d = spot - me.pos;
      mv = d.distance > 0.3 ? d / d.distance * 0.55 : Offset.zero;
    }
    if (!serving) {
      me.vel = mv * me.speed * (run ? 1.35 : 1);
      me.pos += me.vel * dt;
    }
    me.pos = Offset(me.pos.dx.clamp(-1.5, _cw + 1.5), me.pos.dy.clamp(_net + 0.6, _cl + 1.9));

    // Rakip
    _bot(dt);

    if (serving) {
      serveWait -= dt;
      final s = p[server];
      ball = s.pos + Offset(s.side == 0 ? 0.35 : -0.35, 0);
      z = 1.0 + max(0, sin(time * 3)) * 0.4;
      if (s.side == 0 && (hit || serveWait <= 0)) {
        _serve(s, human: true, quality: hit ? 0.85 : 0.6);
      } else if (s.side == 1 && serveWait <= 0) {
        _serve(s, human: false);
      }
      return;
    }
    if (!live) return;

    // Benim vuruşum
    if (hit || lob) {
      final d = (ball - me.pos).distance;
      final coming = lastHitter == 1;
      if (coming && d < me.reach && z < 3.0 && ball.dy > _net) {
        final aim = joy.dx.abs() > 0.2 ? joy.dx.clamp(-1.0, 1.0) : (foe.pos.dx < _cw / 2 ? 0.75 : -0.75) * (rng.nextDouble() * 0.6 + 0.4);
        _hit(me, aim, lob: lob);
      } else {
        me.swing = 0.25; // boşa sallama
      }
    }

    _ballStep(dt);
  }

  void _bot(double dt) {
    final b = foe;
    Offset target;
    if (serving) {
      b.vel = Offset.zero;
      return;
    }
    if (live && lastHitter == 0) {
      final spot = predictHit(b) + const Offset(0.5, -0.3);
      target = spot;
    } else {
      // Ortaya, dip çizginin biraz arkasına dön
      target = Offset(_cw / 2 + (ball.dx - _cw / 2) * 0.3, -0.8);
    }
    final d = target - b.pos;
    final sp = b.speed * (botBoost ? 1.15 : 0.92);
    b.vel = d.distance > 0.15 ? d / d.distance * min(sp, d.distance * 6) : Offset.zero;
    b.pos += b.vel * dt;
    b.pos = Offset(b.pos.dx.clamp(-1.5, _cw + 1.5), b.pos.dy.clamp(-1.9, _net - 0.6));

    // Auta gidecek topa vurmaz, bırakır.
    final goingOut = live && bounces == 0 && !(serveBall ? _inServiceBox(landing(), 0) : _inSingles(landing(), 0));
    if (live && lastHitter == 0 && ball.dy < _net && !goingOut) {
      final dd = (ball - b.pos).distance;
      final ok = bounces == 1 ? (vz < 0 && z < 1.3) || z < 0.35 : (z < 1.8 && ball.dy < _net - 3.5);
      if (dd < b.reach + (botBoost ? 0.4 : 0) && ok) {
        // Hata: zayıf mental, uzaktan uzanma, sert top
        final speed = bv.distance;
        final errP = (0.05 + (10 - b.mental) * 0.022 + (dd / b.reach) * 0.08 + max(0, speed - 16) * 0.012).clamp(0.03, 0.5);
        // Geride kalan rakip toparlanır (maç kopmasın).
        final errK = botBoost ? 0.25 : 1.0;
        if (rng.nextDouble() < errP * errK) {
          // Bot hatası: auta ya da fileye
          final aim = (rng.nextDouble() - 0.5) * 2;
          _hit(b, aim, quality: 0.0);
          if (rng.nextBool()) {
            vz *= 0.45;
          } else {
            bv = Offset(bv.dx * 1.6 + (aim > 0 ? 3 : -3), bv.dy * 1.25);
          }
          return;
        }
        final aim = me.pos.dx > _cw / 2 ? -0.55 - rng.nextDouble() * 0.4 : 0.55 + rng.nextDouble() * 0.4;
        final lob = me.pos.dy < _net + 4 && rng.nextDouble() < 0.5;
        _hit(b, aim, lob: lob, quality: botBoost ? 1.0 : 0.55 + b.mental * 0.04);
      }
    }
  }

  void _ballStep(double dt) {
    final prevY = ball.dy;
    ball += bv * dt;
    vz -= _g * dt;
    z += vz * dt;
    // File
    if ((prevY - _net) * (ball.dy - _net) < 0 && z < _netH) {
      events.add('net');
      if (serveBall && !secondServe && lastHitter == server) {
        _fault('FİLE');
      } else {
        _endPoint(1 - lastHitter, 'FİLE!');
      }
      return;
    }
    if (z <= 0) {
      z = 0;
      bounces++;
      events.add('bounce');
      if (bounces == 1) {
        final valid = serveBall ? _inServiceBox(ball, lastHitter) : _inSingles(ball, lastHitter);
        if (!valid) {
          if (serveBall && !secondServe) {
            _fault('SERVİS HATASI');
          } else {
            _endPoint(1 - lastHitter, serveBall ? 'ÇİFT HATA' : 'AUT!');
          }
          return;
        }
        bouncedValid = true;
      } else {
        // İkinci sekme: vuran kazanır
        final ace = serveBall && rally == 0;
        _endPoint(lastHitter, ace ? 'AS!' : (lastHitter == 0 ? 'KAZANAN VURUŞ!' : 'SAYI RAKİBİN'));
        return;
      }
      vz = -vz * 0.62;
      bv *= 0.8;
    }
    // Top kortun çok dışına kaçtıysa (sekmeden sonra) — vuran kazanır
    if (bouncedValid && (ball.dy < -6 || ball.dy > _cl + 6 || ball.dx < -5 || ball.dx > _cw + 5)) {
      _endPoint(lastHitter, lastHitter == 0 ? 'KAZANAN VURUŞ!' : 'SAYI RAKİBİN');
    }
  }

  void _fault(String why) {
    _say(why);
    events.add('fault');
    live = false;
    secondServe = true;
    serving = true;
    final s = p[server];
    ball = s.pos;
    z = 1;
    bv = Offset.zero;
    serveWait = s.side == 1 ? 0.9 : 3.0;
    // ikinci servise küçük bekleme
    pause = 0;
  }
}

// ======================================================================= ekran

class TennisMatchScreen extends StatefulWidget {
  const TennisMatchScreen({super.key, required this.me, required this.rival, this.tournament});
  final MatchTeam me, rival;
  final String? tournament;

  @override
  State<TennisMatchScreen> createState() => _TennisMatchScreenState();
}

class _TennisMatchScreenState extends State<TennisMatchScreen> with SingleTickerProviderStateMixin {
  late final _TSim sim = _TSim(widget.me, widget.rival);
  late final Ticker _ticker = createTicker(_tick);
  final _audio = MatchAudio();
  Duration _last = Duration.zero;
  Offset _joy = Offset.zero;
  bool _hit = false, _lob = false, _sprint = false, _ended = false;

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
    var left = dt * _pace;
    while (left > 0) {
      final s = min(1 / 120, left);
      sim.step(s, _joy, hit: _hit, lob: _lob, sprint: _sprint);
      _hit = _lob = false;
      left -= s;
    }
    for (final e in sim.events) {
      switch (e) {
        case 'score':
          _audio.play('applause', volume: 0.9);
          HapticFeedback.mediumImpact();
        case 'concede':
          _audio.play('applause', volume: 0.5);
          _audio.play('groan', volume: 0.35);
        case 'hit' || 'serve' || 'lob':
          _audio.play('racket', volume: 0.7);
          HapticFeedback.selectionClick();
        case 'bounce':
          _audio.play('bounce_tennis', volume: 0.45);
        case 'net' || 'fault':
          _audio.play('ooh', volume: 0.6);
      }
    }
    sim.events.clear();
    _audio.intensity((sim.rally / 8).clamp(0.0, 1.0));
    if (sim.over && !_ended) {
      _ended = true;
      _audio.play('whistle_end', volume: 0.8);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final myServe = sim.serving && sim.server == 0;
    return Scaffold(
      backgroundColor: const Color(0xFF0E1A14),
      body: Stack(
        children: [
          Positioned.fill(
            top: pad.top + 74,
            bottom: pad.bottom + 8,
            child: ClipRect(child: CustomPaint(painter: _CourtPainter(sim, widget.me.color, widget.rival.color))),
          ),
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
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFFFFE15A),
                      shadows: const [Shadow(color: Colors.black, offset: Offset(2, 3), blurRadius: 4)],
                    ),
                  ),
                ),
              ),
            ),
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
                  colors: [Color(0x00000000), Color(0x33000000)],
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
                      children: [
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: GameOrb(
                            label: myServe ? 'SERVİS' : 'VUR',
                            sprite: 'tennis',
                            size: 100,
                            ramp: rampGreen,
                            onDown: () => _hit = true,
                          ),
                        ),
                        Positioned(
                          right: 106,
                          bottom: 0,
                          child: GameOrb(label: 'LOB', sprite: 'cloud', size: 84, ramp: rampBlue, onDown: () => _lob = true),
                        ),
                        Positioned(
                          right: 30,
                          bottom: 108,
                          child: GameOrb(
                            label: 'KOŞ',
                            sprite: 'bolt',
                            size: 64,
                            ramp: rampOrange,
                            charge: sim.stamina,
                            onDown: () => _sprint = true,
                            onUp: () => _sprint = false,
                          ),
                        ),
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

  Widget _scoreboard() {
    final t = max(0, (_matchSeconds - sim.time) / _pace).ceil();
    Widget side(MatchTeam team, _TP pl, int s, bool left, bool serve) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!left) Text('$s', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
        if (!left) const SizedBox(width: 10),
        Container(width: 10, height: 26, decoration: BoxDecoration(color: team.color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 96),
          child: Column(
            crossAxisAlignment: left ? CrossAxisAlignment.start : CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                shortName(pl.name).toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 0.3),
              ),
              Text(
                serve ? '● SERVİS' : team.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: serve ? const Color(0xFFD7F03A) : Colors.white54),
              ),
            ],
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
          side(widget.me, sim.me, sim.score[0], true, sim.server == 0),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  sim.golden ? 'ALTIN' : '$t',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFFD7F03A)),
                ),
                const Text('TIE-BREAK', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: Colors.white54)),
              ],
            ),
          ),
          side(widget.rival, sim.foe, sim.score[1], false, sim.server == 1),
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
        const Text('TENİS', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 4, color: Color(0xFFD7F03A))),
        const SizedBox(height: 8),
        Text(
          '${shortName(sim.me.name)}  vs  ${shortName(sim.foe.name)}',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 4),
        const Text('Takımların en güçlü tenisçileri kortta', style: TextStyle(fontSize: 12, color: Colors.white54, fontWeight: FontWeight.w700)),
        const SizedBox(height: 18),
        const Text(
          'Joystick: koş ve vuruş yönünü seç\nTop yanına gelince VUR, rakip fileye gelirse LOB\n7 sayıyı alan kazanır',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13.5, height: 1.5, color: Colors.white70, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );

  Widget _endView() {
    final (a, b) = (sim.score[0], sim.score[1]);
    final win = a > b;
    return Container(
      color: const Color(0xCC000000),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            win ? 'KAZANDIN!' : 'KAYBETTİN',
            style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, letterSpacing: 2, color: win ? const Color(0xFFFFE15A) : Colors.white),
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

// ======================================================================= kort

/// Ekranın altında tuşlara ayrılan pay (piksel).
const _reserve = 205.0;

class _CourtPainter extends CustomPainter {
  _CourtPainter(this.sim, this.c0, this.c1);
  final _TSim sim;
  final Color c0, c1;

  @override
  void paint(Canvas canvas, Size size) {
    const mx = 2.6, my = 3.4; // kort dışı pay + panolar (metre)
    // Alt kısım tuşların arkasında kalır: kort onun üstüne yerleşir, tribün tüm ekranı doldurur.
    // Yayın kamerası: saha ekran genişliğinde, dikeyde topu izler; saha
    // kenarı tuşların arkasına girmez (alt sınır: ekran - tuş payı).
    final avail = size.height - _reserve;
    final s = size.width / (_cw + mx * 2);
    final worldH = (_cl + my * 2) * s;
    final want = avail / 2 - (my + (sim.ball.dy * 0.7 + sim.me.pos.dy * 0.3)) * s;
    final lo = min(0.0, avail - worldH), hi = max(0.0, (avail - worldH) / 2);
    final target = want.clamp(lo, hi);
    sim.camY = sim.camY.isNaN ? target : sim.camY + (target - sim.camY) * 0.1;
    final o = Offset((size.width - _cw * s) / 2, sim.camY + my * s);
    Offset w(Offset p) => o + p * s;
    final courtRect = Rect.fromLTWH(o.dx, o.dy, _cw * s, _cl * s);
    final run = Rect.fromLTRB(o.dx - 1.7 * s, o.dy - 2.7 * s, o.dx + (_cw + 1.7) * s, o.dy + (_cl + 2.7) * s);
    paintStands(
      canvas,
      size,
      run.inflate(s * 0.55),
      s,
      c0: c0,
      c1: c1,
      time: sim.time,
      excite: sim.banner > 0 ? 0.8 : 0.0,
      floor: const Color(0xFF14201A),
    );
    canvas.drawRect(run, Paint()..color = const Color(0xFF3E8E5E));
    // Panolar kortu çevreler (dip çizgilerin arkasında ve yanlarda)
    paintAdBoards(
      canvas,
      [
        for (final y in [run.top, run.bottom])
          for (var i = 0; i < 2; i++) (Offset(run.left + run.width * (i + 0.5) / 2, y), run.width / 2, 0.0),
        for (final (x, r) in [(run.left, -pi / 2), (run.right, pi / 2)])
          for (var i = 0; i < 4; i++) (Offset(x, run.top + run.height * (i + 0.5) / 4), run.height / 4, r),
      ],
      s,
      sim.time,
    );

    // Sert kort: dış yeşil, iç mavi
    canvas.drawRect(courtRect, Paint()..color = const Color(0xFF2F6FB3));
    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.4, s * 0.07);
    canvas.drawRect(Rect.fromLTWH(o.dx, o.dy, _cw * s, _cl * s), line);
    canvas.drawLine(w(const Offset(_sx0, 0)), w(const Offset(_sx0, _cl)), line);
    canvas.drawLine(w(const Offset(_sx1, 0)), w(const Offset(_sx1, _cl)), line);
    canvas.drawLine(w(const Offset(_sx0, _net - _svc)), w(const Offset(_sx1, _net - _svc)), line);
    canvas.drawLine(w(const Offset(_sx0, _net + _svc)), w(const Offset(_sx1, _net + _svc)), line);
    canvas.drawLine(w(const Offset(_cw / 2, _net - _svc)), w(const Offset(_cw / 2, _net + _svc)), line);
    canvas.drawLine(w(const Offset(_cw / 2, 0)), w(const Offset(_cw / 2, 0.3)), line);
    canvas.drawLine(w(const Offset(_cw / 2, _cl)), w(const Offset(_cw / 2, _cl - 0.3)), line);

    // Servis kutusu vurgusu (servis sırasında)
    if (sim.serving) {
      final bottom = sim.server == 0;
      final right = sim.deuceSide;
      final x0 = (bottom == right) ? _sx0 : _cw / 2;
      final y0 = bottom ? _net - _svc : _net;
      canvas.drawRect(
        Rect.fromPoints(w(Offset(x0, y0)), w(Offset(x0 + (_sx1 - _sx0) / 2, y0 + _svc))),
        Paint()..color = const Color(0x33D7F03A),
      );
    }

    final players = [...sim.p]..sort((a, b) => a.pos.dy.compareTo(b.pos.dy));
    // Üstteki oyuncu fileden önce, alttaki sonra çizilir.
    for (final pl in players.where((q) => q.pos.dy < _net)) {
      _player(canvas, pl, w(pl.pos), s);
    }
    _netPaint(canvas, w, s);
    // Hakem sandalyesi (filenin sağ ucunda)
    final ch = w(const Offset(_cw + 1.1, _net));
    canvas.drawRect(Rect.fromCenter(center: ch + Offset(0, -s * 0.2), width: s * 0.9, height: s * 1.3), Paint()..color = const Color(0xFF1F5E3A));
    canvas.drawRect(Rect.fromCenter(center: ch + Offset(0, -s * 0.2), width: s * 0.9, height: s * 1.3).deflate(2), Paint()..color = const Color(0xFF2E7D4F));
    canvas.drawCircle(ch + Offset(0, -s * 0.55), s * 0.28, Paint()..color = const Color(0xFFE8C39E));
    canvas.drawRect(Rect.fromCenter(center: ch + Offset(0, -s * 0.12), width: s * 0.6, height: s * 0.5), Paint()..color = const Color(0xFF1A2A4A));
    _ball(canvas, w, s, beforeNet: true);
    for (final pl in players.where((q) => q.pos.dy >= _net)) {
      _player(canvas, pl, w(pl.pos), s);
    }
    _ball(canvas, w, s, beforeNet: false);

    // Vuruş menzili halkası: top yakınsa ve sana geliyorsa
    final me = sim.me;
    final d = (sim.ball - me.pos).distance;
    if (sim.live && sim.lastHitter == 1 && sim.ball.dy > _net && d < me.reach * 1.6) {
      final ok = d < me.reach && sim.z < 3;
      canvas.drawCircle(
        w(me.pos),
        me.reach * s,
        Paint()
          ..color = ok ? const Color(0xCCD7F03A) : const Color(0x55FFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = ok ? 3 : 1.5,
      );
    }
  }

  void _netPaint(Canvas c, Offset Function(Offset) w, double s) {
    final a = w(const Offset(-0.9, _net)), b = w(const Offset(_cw + 0.9, _net));
    final h = s * 0.75;
    c.drawRect(Rect.fromLTRB(a.dx, a.dy - h, b.dx, a.dy), Paint()..color = const Color(0x55101010));
    final mesh = Paint()
      ..color = const Color(0x88FFFFFF)
      ..strokeWidth = 0.7;
    for (var x = a.dx; x < b.dx; x += 4) {
      c.drawLine(Offset(x, a.dy - h), Offset(x, a.dy), mesh);
    }
    c.drawRect(Rect.fromLTRB(a.dx, a.dy - h - 2, b.dx, a.dy - h + 1), Paint()..color = Colors.white);
    for (final x in [a.dx, b.dx]) {
      c.drawRect(Rect.fromLTWH(x - 2, a.dy - h - 4, 4, h + 4), Paint()..color = const Color(0xFF222222));
    }
  }

  void _ball(Canvas c, Offset Function(Offset) w, double s, {required bool beforeNet}) {
    final top = sim.ball.dy < _net;
    if (top != beforeNet) return;
    final g = w(sim.ball);
    final r = s * 0.16 + 1.2;
    c.drawOval(Rect.fromCenter(center: g, width: r * 2.4, height: r * 1.0), Paint()..color = const Color(0x55000000));
    final at = g - Offset(0, sim.z * s * 1.1);
    c.drawCircle(at, r + 1, Paint()..color = const Color(0xFF3B4A10));
    c.drawCircle(at, r, Paint()..color = const Color(0xFFD7F03A));
  }

  void _player(Canvas canvas, _TP p, Offset at, double s) {
    final r = s * 0.5;
    final kit = p.side == 0 ? c0 : c1;
    final face = faceFor(p.item?.name ?? 'tenis${p.side}');
    final skin = face.look.skinColor;
    final controlled = p.side == 0;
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
    final body = at;
    final moving = p.vel.distance > 0.4;
    final swing = moving ? sin(sim.time * 14 + p.side) : 0.0;
    final limb = Paint()
      ..color = skin
      ..strokeWidth = r * 0.34
      ..strokeCap = StrokeCap.round;
    final outline = Paint()
      ..color = const Color(0xFF0B0A0E)
      ..strokeWidth = r * 0.34 + 2.4
      ..strokeCap = StrokeCap.round;
    final hip = body + Offset(0, r * 0.6);
    for (final sd in [-1.0, 1.0]) {
      final a = hip + Offset(sd * r * 0.4, 0), b = hip + Offset(sd * r * 0.45 + swing * sd * r * 0.25, r * 0.85);
      canvas.drawLine(a, b, outline);
      canvas.drawLine(a, b, limb);
    }
    canvas.drawRect(Rect.fromCenter(center: hip + Offset(0, r * 0.1), width: r * 1.5, height: r * 0.5), Paint()..color = Colors.white);
    // Raket kolu: vuruşta yay çizer
    final racketSide = p.side == 0 ? 1.0 : -1.0;
    final sw = p.swing > 0 ? (1 - p.swing / 0.3) : 0.0;
    final ang = p.swing > 0 ? (-1.2 + sw * 2.4) : 0.4;
    final sh = body + Offset(racketSide * r * 0.8, -r * 0.6);
    final hand = sh + Offset(cos(ang) * racketSide * r * 0.9, sin(ang) * r * 0.9 * (p.side == 0 ? -1 : 1));
    final off = body + Offset(-racketSide * r * 1.1, r * 0.5 + swing * r * 0.2);
    canvas.drawLine(body + Offset(-racketSide * r * 0.8, -r * 0.6), off, outline);
    canvas.drawLine(body + Offset(-racketSide * r * 0.8, -r * 0.6), off, limb);
    canvas.drawLine(sh, hand, outline);
    canvas.drawLine(sh, hand, limb);
    // Raket
    final dir = (hand - sh) / max(0.001, (hand - sh).distance);
    final head = hand + dir * r * 0.95;
    canvas.drawLine(hand, hand + dir * r * 0.4, Paint()..color = const Color(0xFF222222)..strokeWidth = 2.4);
    canvas.drawOval(
      Rect.fromCenter(center: head, width: r * 0.9, height: r * 0.9),
      Paint()
        ..color = const Color(0xFF222222)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    canvas.drawOval(Rect.fromCenter(center: head, width: r * 0.8, height: r * 0.8), Paint()..color = const Color(0x55FFFFFF));
    // Forma
    final shirt = RRect.fromRectAndRadius(
      Rect.fromCenter(center: body + Offset(0, -r * 0.1), width: r * 1.7, height: r * 1.5),
      Radius.circular(r * 0.35),
    );
    canvas.drawRRect(shirt.inflate(1.2), Paint()..color = const Color(0xFF0B0A0E));
    canvas.drawRRect(shirt, Paint()..color = kit);
    canvas.drawRect(Rect.fromLTWH(shirt.left, shirt.top + r * 0.2, shirt.width, r * 0.18), Paint()..color = Colors.white70);
    // Kafa
    final hs = r * 1.5;
    canvas.save();
    canvas.translate(body.dx - hs / 2, body.dy - r * 0.85 - hs);
    canvas.scale(hs / 13);
    canvas.drawPicture(face.picture);
    canvas.restore();
    // İsim
    final nm = TextPainter(
      text: TextSpan(
        text: shortName(p.item?.name),
        style: TextStyle(
          fontFamily: AppFonts.family,
          fontSize: max(9.0, r * 0.62),
          fontWeight: FontWeight.w800,
          color: controlled ? const Color(0xFFFFE15A) : Colors.white,
          height: 1,
          shadows: const [Shadow(color: Colors.black, blurRadius: 2), Shadow(color: Colors.black, offset: Offset(1, 1))],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    nm.paint(canvas, at + Offset(-nm.width / 2, r * 1.75));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

/// Testler için: maçı ekransız oynatır. [play] ise "insan" oyuncu topa koşar,
/// menzildeyken VUR'a basar (gerçek bir oyuncu gibi bazen geç kalır).
final debugTennisTally = <String, int>{};

(int, int) debugTennisRun(MatchTeam a, MatchTeam b, {bool play = true, int seed = 1}) {
  final sim = _TSim(a, b, seed: seed);
  final rng = Random(seed * 31 + 5);
  const dt = 1 / 120;
  var reactLeft = 0.0;
  for (var i = 0; i < 120 * 400 && !sim.over; i++) {
    var joy = Offset.zero;
    var hit = false;
    if (play && sim.live && sim.lastHitter == 1) {
      final spot = sim.predictHit(sim.me) + const Offset(-0.5, 0.3);
      final d = spot - sim.me.pos;
      joy = d.distance > 0.25 ? d / d.distance : Offset.zero;
      final dd = (sim.ball - sim.me.pos).distance;
      if (dd < sim.me.reach && sim.ball.dy > _net && sim.z < 2.2) {
        reactLeft -= dt;
        if (reactLeft <= 0) {
          hit = rng.nextDouble() < 0.9;
          reactLeft = 0.05 + rng.nextDouble() * 0.12;
          if (hit) joy = Offset((rng.nextDouble() - 0.5) * 2, 0);
        }
      }
    } else if (play && sim.serving && sim.server == 0) {
      hit = rng.nextDouble() < 0.02;
    }
    sim.step(dt, joy, hit: hit);
    for (final e in sim.events) {
      debugTennisTally[e] = (debugTennisTally[e] ?? 0) + 1;
    }
    if (sim.banner > 1.39 && sim.bannerText != null) debugTennisTally['!${sim.bannerText}'] = (debugTennisTally['!${sim.bannerText}'] ?? 0) + 1;
    sim.events.clear();
  }
  return (sim.score[0], sim.score[1]);
}
