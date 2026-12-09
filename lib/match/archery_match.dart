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
import 'landscape.dart';
import 'match_audio.dart';
import 'player_look.dart';
import 'venue.dart';

/// Okçuluk: iki takımın en iyi okçusu sırayla 6 ok atar.
/// Nişangâh elde titrer (iyi okçuda az), rüzgâr oku kaydırır. ÇEK'e basılı
/// tut (yay gerilir), doğru güçte bırak; joystick nişanı düzeltir.
Future<(int, int)?> showArcheryMatch(
  BuildContext context, {
  required Category category,
  required MatchTeam me,
  required MatchTeam rival,
  String? tournament,
  AimSport sport = AimSport.archery,
}) => Navigator.of(context).push<(int, int)?>(
  MaterialPageRoute(builder: (_) => ArcheryMatchScreen(me: me, rival: rival, tournament: tournament, sport: sport)),
);

/// Aynı nişan + güç zamanlaması oyunu, farklı dallar:
/// okçuluk (ok), curling (taş kaydır), halter (dengede kaldır), jimnastik (atla, düzgün in).
enum AimSport {
  archery('OKÇULUK', 'ÇEK', 'BIRAK', 'ÇEK\'e basılı tut, yeşilde bırak. Rüzgâra göre nişan al.'),
  curling('CURLING', 'HAZIRLAN', 'İT', 'Basılı tut, yeşilde bırak: taşı evin ortasına kaydır.'),
  weights('HALTER', 'GÜÇ', 'KALDIR', 'Basılı tutup güç topla, yeşilde kaldır. Barı dengede tut.'),
  gym('JİMNASTİK', 'HIZLAN', 'ATLA', 'Basılı tut, yeşilde atla. Düzgün inersen yüksek puan.');

  const AimSport(this.title, this.charge, this.release, this.help);
  final String title, charge, release, help;
}

// Saha birimleri (futbol çerçevesi 40x60): hedef yukarıda, okçu aşağıda.
const _target = Offset(20, 13);
const _archerAt = Offset(20, 51);
const _ringW = 0.32; // her halka (m); 10 halka
const arrowsEach = 6;

class _Arrow {
  _Arrow(this.team, this.hit, this.score);
  final int team;
  final Offset hit; // hedef merkezine göre (m)
  final int score;
}

class _ArcSim {
  _ArcSim(MatchTeam a, MatchTeam b, {int seed = 3}) : rng = Random(seed) {
    Item? best(MatchTeam t) {
      final l = t.items.whereType<Item>().toList()
        ..sort((x, y) => y.scores.values.fold<int>(0, (p, q) => p + q).compareTo(x.scores.values.fold<int>(0, (p, q) => p + q)));
      return l.isEmpty ? null : l.first;
    }

    archers = [best(a), best(b)];
    skill = [for (final it in archers) it == null ? 5.0 : it.scores.values.fold<int>(0, (p, q) => p + q) / max(1, it.scores.length)];
    _newWind();
  }

  final Random rng;
  late final List<Item?> archers;
  late final List<double> skill;
  final arrows = <_Arrow>[];
  final events = <String>[];

  double time = 0, intro = 2.4;
  int shot = 0; // atılan ok sayısı (sırayla: çift = sen, tek = rakip)
  int get turn => shot.isEven ? 0 : 1;
  bool get over => shot >= arrowsEach * 2 && flight == null && wait <= 0;

  Offset aim = Offset.zero; // nişan (hedef merkezine göre, m)
  double wind = 0; // + sağa (m/s benzeri)
  double draw = 0; // 0..1 yay gerginliği
  bool drawing = false;
  double? flight; // 0..1 ok uçuşu
  Offset flightHit = Offset.zero;
  double wait = 0; // atışlar arası
  double botT = 0;
  String? banner;
  double bannerT = 0;

  void _newWind() => wind = (rng.nextDouble() * 2 - 1) * 1.6;

  (int, int) get totals {
    var a = 0, b = 0;
    for (final x in arrows) {
      if (x.team == 0) {
        a += x.score;
      } else {
        b += x.score;
      }
    }
    return (a, b);
  }

  void step(double dt, Offset joy) {
    time += dt;
    bannerT = max(0, bannerT - dt);
    if (intro > 0) {
      intro -= dt;
      return;
    }
    if (flight != null) {
      flight = flight! + dt / 0.55;
      if (flight! >= 1) {
        final d = flightHit.distance;
        final score = max(0, 10 - (d / _ringW).floor());
        arrows.add(_Arrow(turn, flightHit, score));
        events.add(score >= 9 ? 'great' : (score > 0 ? 'hit' : 'miss'));
        banner = score == 10 ? 'ONİKİDEN!' : (score == 0 ? 'ISKA' : '$score');
        bannerT = 1.1;
        flight = null;
        shot++;
        wait = 1.0;
        _newWind();
        aim = Offset.zero;
        draw = 0;
        botT = 0;
      }
      return;
    }
    if (wait > 0) {
      wait -= dt;
      return;
    }
    if (over) return;
    // El titremesi: iyi okçuda az, yay gerildikçe biraz artar (uzun tutma yorar).
    final sk = skill[turn];
    final shake = (0.55 - sk * 0.04).clamp(0.12, 0.6) * (1 + max(0.0, draw - 0.9) * 3);
    final sway = Offset(sin(time * 1.7 + shot) + 0.5 * sin(time * 4.3), cos(time * 1.3 + shot * 2) + 0.4 * sin(time * 3.7)) * shake;
    if (turn == 0) {
      aim += joy * dt * 1.6;
      if (drawing) draw = min(1.0, draw + dt * 0.8);
      aim = Offset(aim.dx.clamp(-4.0, 4.0), aim.dy.clamp(-4.0, 4.0));
      _live = aim + sway;
    } else {
      // Rakip: rüzgâra göre nişan alır, çeker ve bırakır.
      botT += dt;
      final err = (0.9 - sk * 0.07).clamp(0.15, 0.9);
      aim = Offset(-wind * 0.45, 0) + Offset(sin(botT * 2) * 0.2, cos(botT * 1.6) * 0.2);
      draw = min(1.0, botT / 1.6);
      _live = aim + sway * 0.6;
      if (botT >= 1.7) {
        _release(_live + Offset((rng.nextDouble() * 2 - 1) * err, (rng.nextDouble() * 2 - 1) * err));
      }
    }
  }

  Offset _live = Offset.zero;

  /// Ekranda görünen nişangâh (titreme dahil).
  Offset get live => _live;

  void press() {
    if (turn != 0 || flight != null || wait > 0 || intro > 0 || over) return;
    drawing = true;
    events.add('draw');
  }

  void release() {
    if (!drawing) return;
    drawing = false;
    if (turn != 0 || flight != null) return;
    if (draw < 0.25) {
      draw = 0;
      return;
    }
    _release(_live);
  }

  void _release(Offset at) {
    // Güç: 0.75-0.95 ideal; zayıf ok düşer (aşağı), rüzgâr kaydırır.
    final drop = draw < 0.75 ? (0.75 - draw) * 6 : (draw > 0.97 ? 0.4 : 0.0);
    flightHit = at + Offset(wind * 0.45, drop);
    flight = 0;
    events.add('shoot');
  }
}

class ArcheryMatchScreen extends StatefulWidget {
  const ArcheryMatchScreen({super.key, required this.me, required this.rival, this.tournament, this.sport = AimSport.archery});
  final MatchTeam me, rival;
  final String? tournament;
  final AimSport sport;

  @override
  State<ArcheryMatchScreen> createState() => _ArcheryMatchScreenState();
}

class _ArcheryMatchScreenState extends State<ArcheryMatchScreen> with SingleTickerProviderStateMixin {
  late final _ArcSim sim = _ArcSim(widget.me, widget.rival, seed: Random().nextInt(1 << 20));
  late final Ticker _loop = createTicker(_tick);
  final _audio = MatchAudio();
  Duration _last = Duration.zero;
  Offset _joy = Offset.zero;

  @override
  void initState() {
    super.initState();
    allowLandscape();
    _loop.start();
    _audio.start();
  }

  @override
  void dispose() {
    portraitOnly();
    _loop.dispose();
    _audio.dispose();
    super.dispose();
  }

  void _tick(Duration t) {
    final dt = ((t - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 20);
    _last = t;
    if (dt <= 0) return;
    sim.step(dt, _joy);
    for (final e in sim.events) {
      switch (e) {
        case 'shoot':
          _audio.play('stroke', volume: 0.8);
          HapticFeedback.lightImpact();
        case 'great':
          _audio.play('block', volume: 0.9);
          _audio.play('applause', volume: 0.7);
          HapticFeedback.mediumImpact();
        case 'hit':
          _audio.play('block', volume: 0.7);
        case 'miss':
          _audio.play('ooh', volume: 0.5);
      }
    }
    sim.events.clear();
    _audio.intensity(sim.turn == 0 ? 0.3 : 0.2);
    setState(() {});
  }

  String _name(int t) => shortName(sim.archers[t]?.name ?? (t == 0 ? widget.me.name : widget.rival.name));

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final (a, b) = sim.totals;
    final mine = sim.turn == 0 && sim.flight == null && sim.wait <= 0 && !sim.over;
    return Scaffold(
      backgroundColor: const Color(0xFF0E1014),
      body: Stack(
        children: [
          Positioned.fill(child: sportCanvas(context, (_) => _RangePainter(sim, widget.me.color, widget.rival.color, widget.sport), 0)),
          Positioned(top: pad.top + 8, left: 0, right: 0, child: Center(child: _scoreboard(a, b))),
          Positioned(
            top: pad.top + 4,
            left: 4,
            child: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close_rounded, color: Colors.white),
              style: IconButton.styleFrom(backgroundColor: const Color(0x66000000)),
            ),
          ),
          // Dürbün: hedefin yakın görünümü (nişangâh ve oklar)
          Positioned(top: pad.top + 74, right: 10, child: SizedBox(width: 132, height: 132, child: CustomPaint(painter: _ScopePainter(sim, widget.me.color, widget.rival.color, widget.sport)))),
          Positioned(top: pad.top + 78, left: 12, child: _windChip()),
          if (sim.bannerT > 0 && sim.banner != null)
            Positioned(
              top: pad.top + 220,
              left: 0,
              right: 0,
              child: Center(
                child: Text(
                  sim.banner!,
                  style: TextStyle(fontFamily: AppFonts.family, fontSize: 40, fontWeight: FontWeight.w900, color: const Color(0xFFFFE15A), shadows: const [Shadow(color: Colors.black, offset: Offset(2, 3), blurRadius: 4)]),
                ),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Padding(
              padding: EdgeInsets.fromLTRB(18, 10, 18, 14 + pad.bottom),
              child: sideRow(
                context,
                GameJoystick(size: 140, onChanged: (v) => _joy = v),
                Opacity(
                    opacity: mine ? 1 : 0.45,
                    child: GameOrb(
                      label: sim.drawing ? widget.sport.release : widget.sport.charge,
                      sprite: 'bolt',
                      size: 112,
                      ramp: rampRed,
                      charge: sim.turn == 0 ? sim.draw : null,
                      sweet: sim.draw >= 0.75 && sim.draw <= 0.97,
                      onDown: sim.press,
                      onUp: sim.release,
                    ),
                  ),
                inset: 18,
              ),
            ),
          ),
          if (sim.intro > 0) Positioned.fill(child: _introView()),
          if (sim.over) Positioned.fill(child: _endView(a, b)),
        ],
      ),
    );
  }

  Widget _windChip() {
    final w = sim.wind;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: const Color(0xCC0D0D11), borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('RÜZGÂR ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white54)),
          Icon(w >= 0 ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded, size: 16, color: const Color(0xFF7FD3FF)),
          Text(' ${w.abs().toStringAsFixed(1)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white)),
        ],
      ),
    );
  }

  Widget _scoreboard(int a, int b) {
    final n = (sim.shot ~/ 2 + 1).clamp(1, arrowsEach);
    Widget side(int t, int pts) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 4, height: 28, color: t == 0 ? widget.me.color : widget.rival.color),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_name(t).toUpperCase(), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: sim.turn == t ? const Color(0xFFFFE15A) : Colors.white70)),
            Text('$pts', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white, height: 1.1)),
          ],
        ),
      ],
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      decoration: BoxDecoration(color: const Color(0xE60D0D11), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x33FFFFFF))),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          side(0, a),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('OK', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Colors.white38)),
                Text('$n/$arrowsEach', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFFFFB13A))),
              ],
            ),
          ),
          side(1, b),
        ],
      ),
    );
  }

  Widget _introView() => Container(
    color: const Color(0xCC000000),
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Sprite('bolt', size: 54, cells: 12),
        const SizedBox(height: 8),
        Text(widget.sport.title, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 4, color: Color(0xFFFFB13A))),
        const SizedBox(height: 6),
        Text('${_name(0)}  vs  ${_name(1)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        Text(widget.sport.help, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.white60, fontWeight: FontWeight.w700)),
      ],
    ),
  );

  Widget _endView(int a, int b) {
    final win = a > b;
    return Container(
      color: const Color(0xDD000000),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(win ? 'KAZANDIN!' : (a == b ? 'BERABERE' : 'KAYBETTİN'), style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: win ? const Color(0xFFFFE15A) : Colors.white)),
          Text('$a - $b puan', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 18),
          FilledButton(onPressed: () => Navigator.pop(context, (a, b)), child: Text(widget.tournament != null ? 'Devam' : 'Bitir')),
        ],
      ),
    );
  }
}

// ======================================================================= atış alanı

class _RangePainter extends CustomPainter {
  _RangePainter(this.sim, this.c0, this.c1, this.sport);
  final _ArcSim sim;
  final Color c0, c1;
  final AimSport sport;

  @override
  void paint(Canvas canvas, Size size) {
    final (field, s) = paintFootballStadium(
      canvas,
      size,
      c0: c0,
      c1: c1,
      time: sim.time,
      surface: switch (sport) {
        AimSport.archery => const Color(0xFF3F8A45),
        AimSport.curling => const Color(0xFFDDEBF5),
        AimSport.weights => const Color(0xFF2A2730),
        AimSport.gym => const Color(0xFF243A6E),
      },
      excite: sim.bannerT > 0 ? 0.6 : 0.0,
      crowd: sport == AimSport.archery ? CrowdStyle.tennis : CrowdStyle.arena,
      stand: const Color(0xFF1A1C20),
    );
    Offset w(Offset p) => field.topLeft + p * s;
    switch (sport) {
      case AimSport.curling:
        _curling(canvas, s, w);
        return;
      case AimSport.weights || AimSport.gym:
        _stage(canvas, s, w);
        return;
      case AimSport.archery:
        break;
    }
    // Çim şeritleri ve mesafe çizgileri
    for (var y = 0.0; y < 60; y += 6) {
      canvas.drawRect(Rect.fromPoints(w(Offset(0, y)), w(Offset(40, y + 3))), Paint()..color = const Color(0xFF468F4B));
    }
    for (final y in [20.0, 30.0, 40.0, 48.0]) {
      canvas.drawLine(w(Offset(4, y)), w(Offset(36, y)), Paint()..color = const Color(0x88FFFFFF)..strokeWidth = 1.2);
      final tp = TextPainter(
        text: TextSpan(text: '${((_archerAt.dy - y) * 2).round()}m', style: TextStyle(fontFamily: AppFonts.family, fontSize: s * 0.9, fontWeight: FontWeight.w800, color: Colors.white54)),
        textDirection: TextDirection.ltr,
      )..layout();
      upright(canvas, w(Offset(5.5, y - 0.8)), () => tp.paint(canvas, w(Offset(5.5, y - 0.8)) - Offset(tp.width / 2, tp.height / 2)));
    }
    // Hedef: ayaklı, renkli halkalar (dışta beyaz → siyah → mavi → kırmızı → sarı)
    final tc = w(_target);
    canvas.drawRect(Rect.fromCenter(center: tc + Offset(0, s * 3.6), width: s * 0.3, height: s * 3), Paint()..color = const Color(0xFF6B4A2B));
    final tk = s * 0.5; // hedef ölçeği: hedefteki 1 m → ekranda
    _rings(canvas, tc, _ringW * 10 * tk);
    // Saplanmış oklar (küçük)
    for (final a in sim.arrows) {
      final p = tc + a.hit * tk;
      canvas.drawCircle(p, max(1.5, s * 0.12), Paint()..color = a.team == 0 ? c0 : c1);
    }
    // Uçan ok: okçudan hedefe
    final f = sim.flight;
    final arch = w(_archerAt + Offset(sim.turn == 0 ? -2.2 : 2.2, 0));
    if (f != null) {
      final end = tc + sim.flightHit * tk;
      final p = Offset.lerp(arch, end, f)!;
      final d = (end - arch) / (end - arch).distance;
      canvas.drawLine(p - d * s * 1.4, p, Paint()..color = const Color(0xFFF4F0E0)..strokeWidth = max(1.5, s * 0.12));
      canvas.drawLine(p - d * s * 1.4, p - d * s * 1.0, Paint()..color = sim.turn == 0 ? c0 : c1..strokeWidth = max(3, s * 0.3));
    }
    // Okçular: ikisi yan yana atış çizgisinde
    for (final t in [0, 1]) {
      final at = w(_archerAt + Offset(t == 0 ? -2.2 : 2.2, 0));
      upright(canvas, at, () => _archer(canvas, at, s, t));
    }
  }

  /// Curling: buz pisti, yukarıda "ev" (halkalar), atıcılar aşağıda; kayan taş.
  void _curling(Canvas canvas, double s, Offset Function(Offset) w) {
    final sheet = Rect.fromPoints(w(const Offset(12, 2)), w(const Offset(28, 58)));
    canvas.drawRect(sheet.inflate(3), Paint()..color = const Color(0xFF8FA5B8));
    canvas.drawRect(sheet, Paint()..color = const Color(0xFFF2F8FC));
    final r = Random(7);
    for (var i = 0; i < 160; i++) {
      canvas.drawCircle(Offset(sheet.left + r.nextDouble() * sheet.width, sheet.top + r.nextDouble() * sheet.height), 0.7, Paint()..color = const Color(0x22000000));
    }
    final line = Paint()..strokeWidth = 2;
    for (final (y, col) in [(_target.dy, const Color(0xFF15161A)), (_target.dy + 9, const Color(0xFFD7262E)), (_archerAt.dy - 4, const Color(0xFFD7262E))]) {
      canvas.drawLine(Offset(sheet.left, w(Offset(0, y)).dy), Offset(sheet.right, w(Offset(0, y)).dy), line..color = col);
    }
    canvas.drawLine(Offset(w(_target).dx, sheet.top), Offset(w(_target).dx, sheet.bottom), Paint()..color = const Color(0x6615161A)..strokeWidth = 1.2);
    final tc = w(_target);
    final tk = s * 1.4;
    final R = _ringW * 10 * tk;
    for (final (k, col) in [(1.0, const Color(0xFF1F5FD1)), (0.66, Colors.white), (0.33, const Color(0xFFD7262E)), (0.12, Colors.white)]) {
      canvas.drawCircle(tc, R * k, Paint()..color = col);
    }
    void stone(Offset p, Color col) {
      canvas.drawCircle(p + const Offset(1, 2), s * 0.55, Paint()..color = const Color(0x44000000));
      canvas.drawCircle(p, s * 0.55, Paint()..color = const Color(0xFF6E737C));
      canvas.drawCircle(p, s * 0.42, Paint()..color = const Color(0xFF8D939C));
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: p, width: s * 0.55, height: s * 0.22), const Radius.circular(3)), Paint()..color = col);
    }
    for (final a in sim.arrows) {
      stone(tc + a.hit * tk, a.team == 0 ? c0 : c1);
    }
    final start = w(_archerAt + Offset(sim.turn == 0 ? -1.5 : 1.5, -3));
    final f = sim.flight;
    if (f != null) {
      final e = 1 - pow(1 - f, 2).toDouble(); // yavaşlayarak durur
      stone(Offset.lerp(start, tc + sim.flightHit * tk, e)!, sim.turn == 0 ? c0 : c1);
    } else if (!sim.over) {
      stone(start + Offset(0, sim.draw * s * 1.5), sim.turn == 0 ? c0 : c1);
    }
    for (final t in [0, 1]) {
      final at = w(_archerAt + Offset(t == 0 ? -4.5 : 4.5, 2));
      upright(canvas, at, () => _person(canvas, at, s * 1.9, t, crouch: true));
    }
  }

  /// Halter / jimnastik: ortada platform ya da minder, sırası gelen sporcu sahnede.
  void _stage(Canvas canvas, double s, Offset Function(Offset) w) {
    final gym = sport == AimSport.gym;
    final mat = Rect.fromCenter(center: w(const Offset(20, 30)), width: s * (gym ? 30 : 14), height: s * (gym ? 30 : 14));
    if (gym) {
      canvas.drawRect(mat.inflate(s * 1.2), Paint()..color = const Color(0xFFD7262E));
      canvas.drawRect(mat, Paint()..color = const Color(0xFF2F6FB3));
      canvas.drawRect(mat.deflate(s * 1.0), Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 2);
    } else {
      canvas.drawRect(mat.inflate(s * 0.8), Paint()..color = const Color(0xFF15161A));
      canvas.drawRect(mat, Paint()..color = const Color(0xFFB98B5A));
      for (var i = 1; i < 7; i++) {
        final x = mat.left + mat.width * i / 7;
        canvas.drawLine(Offset(x, mat.top), Offset(x, mat.bottom), Paint()..color = const Color(0x33402010)..strokeWidth = 1);
      }
    }
    // Hakem masası ve puanlar (her denemenin puanı)
    final table = Rect.fromCenter(center: w(const Offset(20, 9)), width: s * 18, height: s * 2.2);
    canvas.drawRect(table, Paint()..color = const Color(0xFF2A2A32));
    canvas.drawRect(Rect.fromLTWH(table.left, table.top, table.width, s * 0.3), Paint()..color = const Color(0xFFFFB13A));
    for (var i = 0; i < 3; i++) {
      final p = Offset(table.left + table.width * (0.2 + i * 0.3), table.top - s * 0.6);
      canvas.drawCircle(p, s * 0.6, Paint()..color = const Color(0xFFD9A77E));
    }
    var x0 = 0;
    for (final a in sim.arrows) {
      final at = w(Offset(8.0 + x0 * 2.1, 14));
      x0++;
      canvas.drawCircle(at, s * 0.85, Paint()..color = a.team == 0 ? c0 : c1);
      final tp = TextPainter(
        text: TextSpan(text: '${a.score}', style: TextStyle(fontFamily: AppFonts.family, fontSize: s * 1.0, fontWeight: FontWeight.w900, color: Colors.white)),
        textDirection: TextDirection.ltr,
      )..layout();
      upright(canvas, at, () => tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2)));
    }
    // Sırası gelen sporcu sahnede, diğeri kenarda bekler
    for (final t in [0, 1]) {
      final on = sim.turn == t && !sim.over;
      final at = on ? mat.center : w(Offset(t == 0 ? 6 : 34, 50));
      upright(canvas, at, () => _person(canvas, at, s * (on ? 3.2 : 1.8), t, lift: on));
    }
  }

  /// Sporcu: halterde bar, jimnastikte salto, curlingde çömelmiş.
  void _person(Canvas canvas, Offset at, double s, int t, {bool crouch = false, bool lift = false}) {
    final r = s * 0.62;
    final kit = t == 0 ? c0 : c1;
    final face = faceFor(sim.archers[t]?.name ?? 'sporcu$t');
    final active = sim.turn == t && !sim.over;
    canvas.drawOval(Rect.fromCenter(center: at + Offset(0, r * 0.95), width: r * 2.0, height: r * 0.75), Paint()..color = const Color(0x55000000));
    if (active) {
      canvas.drawOval(Rect.fromCenter(center: at + Offset(0, r * 0.95), width: r * 2.8, height: r * 1.1), Paint()..color = const Color(0xFFFFE15A)..style = PaintingStyle.stroke..strokeWidth = 2);
    }
    // Jimnastik: uçuşta yükselir ve döner
    final f = active ? sim.flight : null;
    var body = at - Offset(0, r * (crouch ? 0.0 : 0.3));
    var spin = 0.0;
    if (sport == AimSport.gym && lift && f != null) {
      body -= Offset(0, sin(f * pi) * r * 3.2);
      spin = f * 2 * pi;
    }
    canvas.save();
    canvas.translate(body.dx, body.dy);
    canvas.rotate(spin);
    canvas.translate(-body.dx, -body.dy);
    final legs = Paint()..color = sport == AimSport.weights ? kit : const Color(0xFF2A2C33)..strokeWidth = r * 0.36..strokeCap = StrokeCap.round;
    final foot = crouch ? r * 0.35 : r * 0.85;
    canvas.drawLine(body + Offset(-r * 0.35, r * 0.5), body + Offset(-r * 0.55, foot + r * 0.3), legs);
    canvas.drawLine(body + Offset(r * 0.35, r * 0.5), body + Offset(r * 0.55, foot + r * 0.3), legs);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: body, width: r * 1.6, height: r * 1.4), Radius.circular(r * 0.35)), Paint()..color = kit);
    final arm = Paint()..color = const Color(0xFFE0B48A)..strokeWidth = r * 0.3..strokeCap = StrokeCap.round;
    if (sport == AimSport.weights && lift) {
      // Bar: güç toplarken göğüste, kaldırınca başın üstünde
      final up = f != null ? min(1.0, f * 2) : sim.draw * 0.4;
      final barY = body.dy - r * (0.2 + up * 2.2);
      for (final k in [-1.0, 1.0]) {
        canvas.drawLine(body + Offset(k * r * 0.7, -r * 0.5), Offset(body.dx + k * r * 1.1, barY), arm);
      }
      canvas.drawLine(Offset(body.dx - r * 3, barY), Offset(body.dx + r * 3, barY), Paint()..color = const Color(0xFFB8BEC8)..strokeWidth = r * 0.22);
      for (final k in [-1.0, 1.0]) {
        for (final (dx, col) in [(2.6, const Color(0xFFD7262E)), (2.2, const Color(0xFF1F5FD1))]) {
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(body.dx + k * r * dx, barY), width: r * 0.35, height: r * 1.6), const Radius.circular(2)), Paint()..color = col);
        }
      }
    } else if (sport == AimSport.gym) {
      for (final k in [-1.0, 1.0]) {
        canvas.drawLine(body + Offset(k * r * 0.7, -r * 0.5), body + Offset(k * r * 1.4, -r * 1.6), arm);
      }
    } else {
      // Curling: bir elde süpürge
      canvas.drawLine(body + Offset(r * 0.7, -r * 0.3), body + Offset(r * 1.2, -r * 1.8), Paint()..color = const Color(0xFF6B4A2B)..strokeWidth = r * 0.16);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: body + Offset(r * 1.25, -r * 1.95), width: r * 0.9, height: r * 0.35), const Radius.circular(3)), Paint()..color = const Color(0xFFFFD23F));
    }
    final head = r * 1.4;
    canvas.save();
    canvas.translate(body.dx - head / 2, body.dy - r * 0.7 - head);
    canvas.scale(head / 13);
    canvas.drawPicture(face.picture);
    canvas.restore();
    canvas.restore();
  }

  void _rings(Canvas canvas, Offset c, double r) {
    const cols = [Color(0xFFF4F4F4), Color(0xFF1B1B1F), Color(0xFF2E7FD8), Color(0xFFD7262E), Color(0xFFF2C21C)];
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(c, r * (1 - i / 5), Paint()..color = cols[i]);
      canvas.drawCircle(c, r * (1 - i / 5), Paint()..color = const Color(0x55000000)..style = PaintingStyle.stroke..strokeWidth = 0.8);
    }
  }

  void _archer(Canvas canvas, Offset at, double s, int t) {
    final r = s * 0.62;
    final kit = t == 0 ? c0 : c1;
    final face = faceFor(sim.archers[t]?.name ?? 'okcu$t');
    final active = sim.turn == t && !sim.over;
    canvas.drawOval(Rect.fromCenter(center: at + Offset(0, r * 0.95), width: r * 2.0, height: r * 0.75), Paint()..color = const Color(0x55000000));
    if (active) {
      canvas.drawOval(Rect.fromCenter(center: at + Offset(0, r * 0.95), width: r * 2.8, height: r * 1.1), Paint()..color = const Color(0xFFFFE15A)..style = PaintingStyle.stroke..strokeWidth = 2);
    }
    final body = at - Offset(0, r * 0.3);
    final legs = Paint()..color = const Color(0xFF2A2C33)..strokeWidth = r * 0.36..strokeCap = StrokeCap.round;
    canvas.drawLine(body + Offset(-r * 0.35, r * 0.5), at + Offset(-r * 0.45, r * 0.85), legs);
    canvas.drawLine(body + Offset(r * 0.35, r * 0.5), at + Offset(r * 0.45, r * 0.85), legs);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: body, width: r * 1.6, height: r * 1.4), Radius.circular(r * 0.35)), Paint()..color = kit);
    // Yay: yukarı (hedefe) doğru; gerginlikte kiriş geriye çekilir
    final pull = active ? sim.draw : 0.0;
    final bowC = body + Offset(0, -r * 1.3);
    final bow = Path()
      ..moveTo(bowC.dx - r * 1.1, bowC.dy + r * 0.2)
      ..quadraticBezierTo(bowC.dx, bowC.dy - r * 0.9, bowC.dx + r * 1.1, bowC.dy + r * 0.2);
    canvas.drawPath(bow, Paint()..color = const Color(0xFF6B4A2B)..style = PaintingStyle.stroke..strokeWidth = r * 0.22);
    final nock = bowC + Offset(0, r * (0.2 + pull * 0.9));
    canvas.drawLine(bowC + Offset(-r * 1.1, r * 0.2), nock, Paint()..color = Colors.white70..strokeWidth = 1);
    canvas.drawLine(bowC + Offset(r * 1.1, r * 0.2), nock, Paint()..color = Colors.white70..strokeWidth = 1);
    if (active && sim.flight == null) canvas.drawLine(nock, bowC - Offset(0, r * 1.2), Paint()..color = const Color(0xFFF4F0E0)..strokeWidth = 1.6);
    final head = r * 1.4;
    canvas.save();
    canvas.translate(body.dx - head / 2, body.dy - r * 0.7 - head);
    canvas.scale(head / 13);
    canvas.drawPicture(face.picture);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RangePainter o) => true;
}

/// Dürbün: hedefin yakın görünümü; nişangâh, rüzgâr ve atılan oklar.
class _ScopePainter extends CustomPainter {
  _ScopePainter(this.sim, this.c0, this.c1, this.sport);
  final _ArcSim sim;
  final Color c0, c1;
  final AimSport sport;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final R = size.width / 2;
    canvas.drawCircle(c, R, Paint()..color = sport == AimSport.curling ? const Color(0xFFF2F8FC) : (sport == AimSport.archery ? const Color(0xFF2F6E3A) : const Color(0xFF15161A)));
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: R)));
    final k = R / (_ringW * 10 * 1.15); // m → px
    final cols = switch (sport) {
      AimSport.archery => const [Color(0xFFF4F4F4), Color(0xFF1B1B1F), Color(0xFF2E7FD8), Color(0xFFD7262E), Color(0xFFF2C21C)],
      AimSport.curling => const [Color(0xFF1F5FD1), Color(0xFF1F5FD1), Colors.white, Color(0xFFD7262E), Colors.white],
      // Halter/jimnastik: denge göstergesi (dışta kırmızı, ortada yeşil)
      _ => const [Color(0xFFD7262E), Color(0xFFF08A24), Color(0xFFF2C21C), Color(0xFF8BD13A), Color(0xFF13A86B)],
    };
    for (var i = 0; i < 10; i++) {
      final rr = (10 - i) * _ringW * k;
      canvas.drawCircle(c, rr, Paint()..color = cols[i ~/ 2]);
      canvas.drawCircle(c, rr, Paint()..color = i ~/ 2 == 1 ? const Color(0x55FFFFFF) : const Color(0x44000000)..style = PaintingStyle.stroke..strokeWidth = 0.8);
    }
    for (final a in sim.arrows) {
      final p = c + a.hit * k;
      canvas.drawCircle(p, 4, Paint()..color = const Color(0xFF0B0A0E));
      canvas.drawCircle(p, 3, Paint()..color = a.team == 0 ? c0 : c1);
    }
    if (sim.flight == null && sim.wait <= 0 && !sim.over && sim.intro <= 0) {
      final p = c + sim.live * k;
      final col = sim.turn == 0 ? const Color(0xFFFFE15A) : const Color(0xFFFF6A6A);
      final pen = Paint()..color = col..strokeWidth = 2..style = PaintingStyle.stroke;
      canvas.drawCircle(p, 9, pen);
      canvas.drawLine(p - const Offset(15, 0), p - const Offset(5, 0), pen);
      canvas.drawLine(p + const Offset(5, 0), p + const Offset(15, 0), pen);
      canvas.drawLine(p - const Offset(0, 15), p - const Offset(0, 5), pen);
      canvas.drawLine(p + const Offset(0, 5), p + const Offset(0, 15), pen);
    }
    canvas.restore();
    canvas.drawCircle(c, R, Paint()..color = const Color(0xFF0B0A0E)..style = PaintingStyle.stroke..strokeWidth = 4);
  }

  @override
  bool shouldRepaint(_ScopePainter o) => true;
}

/// Test için: iki takımın okçuluk sonucu (otomatik oynanır, insan ortadan bırakır).
(int, int) debugArcheryRun(MatchTeam a, MatchTeam b, {int seed = 1, bool human = true}) {
  final sim = _ArcSim(a, b, seed: seed);
  var guard = 0;
  while (!sim.over && guard++ < 200000) {
    if (human && sim.turn == 0 && sim.flight == null && sim.wait <= 0 && sim.intro <= 0) {
      if (!sim.drawing) sim.press();
      // Rüzgâra karşı nişan al, yeşilde bırak.
      final want = Offset(-sim.wind * 0.45, 0);
      final joy = want - sim.aim;
      sim.step(1 / 120, joy.distance > 1 ? joy / joy.distance : joy);
      if (sim.draw >= 0.85) sim.release();
      continue;
    }
    sim.step(1 / 120, Offset.zero);
  }
  return sim.totals;
}
