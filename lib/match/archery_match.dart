import 'dart:async';
import 'dart:math';
import 'game_ticker.dart';
import 'combat_pick.dart' show pickOrPlay;

import 'package:flutter/material.dart';
import '../widgets/joy_settings.dart';
import '../l10n/lang.dart';

import 'tournament_screen.dart' show trUpper;

import '../widgets/game_tutorial.dart' show PixelCard, PixelButton, PixelCloseButton;

import '../widgets/pixel_text.dart';
import 'package:flutter/services.dart';

import '../app/fonts.dart';
import '../core/models.dart';
import '../dev/dev_shortcuts.dart' show devTools;
import '../online/match_link.dart';
import '../online/online_verdict.dart';
import '../widgets/game_joystick.dart';
import '../widgets/game_orb.dart';
import '../widgets/sprites.dart';
import 'football_match.dart' show MatchTeam, shortName;
import 'footballer_figure.dart';
import 'kit.dart';
import 'landscape.dart';
import 'match_audio.dart';
import 'venue3d.dart';
import 'player_look.dart';
import 'sideline3d.dart';
import 'view3d.dart';
import 'venue.dart';
import 'match_pause.dart';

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
  MatchLink? link,
}) => Navigator.of(context).push<(int, int)?>(
  MaterialPageRoute(builder: (_) => link != null ? PausableMatch(link: link, child: ArcheryMatchScreen(me: me, rival: rival, tournament: tournament, sport: sport, link: link)) : pickOrPlay(me: me, rival: rival, tournament: tournament, play: (a, b) => PausableMatch(child: ArcheryMatchScreen(me: a, rival: b, tournament: tournament, sport: sport)))),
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
  /// 3 boyutlu görünümün kamerası.
  final rig = CamRig();
  _ArcSim(MatchTeam a, MatchTeam b, {int seed = 3}) : rng = Random(seed) {
    Item? best(MatchTeam t) {
      if (t.lead != null) return t.lead;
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
  int shot = 0; // atılan ok sayısı (sırayla: çift = ilk okçu, tek = ikinci)

  /// Çevrimiçi misafir: hostun maçını kendi bakışından görür (ilk okçu rakiptir).
  int flip = 0;
  int get turn => (shot.isEven ? 0 : 1) ^ flip;

  /// Çevrimiçi host: rakibin okçusunu bot değil, misafirin girdisi yönetir.
  bool remote = false;
  Offset rJoy = Offset.zero;
  bool rDrawing = false;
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
      aim += JoySettings.fine2(joy) * dt * 1.6;
      if (drawing) draw = min(1.0, draw + dt * 0.8);
      aim = Offset(aim.dx.clamp(-4.0, 4.0), aim.dy.clamp(-4.0, 4.0));
      _live = aim + sway * 0.7;
    } else if (remote) {
      // Rakip gerçek oyuncu: misafirin joystick'i ve yayı.
      aim += JoySettings.fine2(rJoy) * dt * 1.6;
      aim = Offset(aim.dx.clamp(-4.0, 4.0), aim.dy.clamp(-4.0, 4.0));
      _live = aim + sway * 0.7;
      if (rDrawing) {
        if (!drawing) events.add('draw');
        drawing = true;
        draw = min(1.0, draw + dt * 0.8);
      } else if (drawing) {
        drawing = false;
        if (draw < 0.25) {
          draw = 0;
        } else {
          _release(_live);
        }
      }
    } else {
      // Rakip: rüzgâra göre nişan alır, çeker ve bırakır. Her ok farklı:
      // iyi okçu çoğunlukla 9-10 vurur ama her seferinde 12'den değil; ara
      // sıra kötü bir ok da çıkar. Maç başına "form" da değişir.
      botT += dt;
      aim = Offset(sin(botT * 2) * 0.2, cos(botT * 1.6) * 0.2);
      draw = min(0.88, botT / 1.6 * 0.88);
      _live = aim + sway * 0.6;
      if (botT >= 1.7) {
        var sigma = (0.3 + (10 - sk) * 0.09) * botForm;
        if (rng.nextDouble() < 0.12) sigma *= 2.6; // kaçan ok
        final ang = rng.nextDouble() * pi * 2;
        final rad = (sqrt(-2 * log(max(1e-9, rng.nextDouble())))) * sigma; // Rayleigh dağılımı
        // Rüzgâr düzeltmesi de kusursuz değil
        final windErr = wind * 0.45 * (rng.nextDouble() * 0.5 - 0.25);
        _release(Offset(-wind * 0.45 + cos(ang) * rad + windErr, sin(ang) * rad), bot: true);
      }
    }
  }

  /// Botun bu maçtaki formu: düşükse daha isabetli.
  late final double botForm = 0.85 + rng.nextDouble() * 0.45;

  Offset _live = Offset.zero;

  /// Host → misafir: çizim için gereken her şey.
  Map<String, dynamic> snapshot() => {
    'sh': shot,
    'w': wind,
    'dr': draw,
    'dg': drawing,
    'fl': flight,
    'fh': [flightHit.dx, flightHit.dy],
    'wt': wait,
    'in': intro,
    'lv': [_live.dx, _live.dy],
    'bn': banner,
    'bt': bannerT,
    't': time,
    'ar': [for (final x in arrows) [x.team, x.hit.dx, x.hit.dy, x.score]],
  };

  /// Misafir: hostun durumunu uygular; takımlar ters çevrilir (host = rakip).
  void apply(Map<String, dynamic> m) {
    List<double> v(String k) => [for (final x in (m[k] as List)) (x as num).toDouble()];
    final before = arrows.length;
    final wasFlying = flight != null;
    shot = (m['sh'] as num).toInt();
    wind = (m['w'] as num).toDouble();
    draw = (m['dr'] as num).toDouble();
    drawing = m['dg'] == true;
    flight = (m['fl'] as num?)?.toDouble();
    final fh = v('fh'), lv = v('lv');
    flightHit = Offset(fh[0], fh[1]);
    _live = Offset(lv[0], lv[1]);
    wait = (m['wt'] as num).toDouble();
    intro = (m['in'] as num).toDouble();
    banner = m['bn'] as String?;
    bannerT = (m['bt'] as num).toDouble();
    time = (m['t'] as num).toDouble();
    arrows
      ..clear()
      ..addAll([
        for (final r in (m['ar'] as List))
          _Arrow(1 - ((r as List)[0] as num).toInt(), Offset((r[1] as num).toDouble(), (r[2] as num).toDouble()), (r[3] as num).toInt()),
      ]);
    if (flight != null && !wasFlying) events.add('shoot');
    if (arrows.length > before) {
      final sc = arrows.last.score;
      events.add(sc >= 9 ? 'great' : (sc > 0 ? 'hit' : 'miss'));
    }
  }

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

  void _release(Offset at, {bool bot = false}) {
    // Güç: 0.75-0.95 ideal; zayıf ok düşer (aşağı), rüzgâr kaydırır.
    final drop = bot ? 0.0 : (draw < 0.75 ? (0.75 - draw) * 6 : (draw > 0.97 ? 0.4 : 0.0));
    flightHit = at + Offset(wind * 0.45, drop);
    flight = 0;
    events.add('shoot');
  }
}

class ArcheryMatchScreen extends StatefulWidget {
  const ArcheryMatchScreen({super.key, required this.me, required this.rival, this.tournament, this.sport = AimSport.archery, this.link});
  final MatchTeam me, rival;
  final String? tournament;
  final AimSport sport;

  /// Çevrimiçi: iki telefon aynı atışları görür. Maçı host (küçük koltuk)
  /// yönetir; misafir yalnız kendi nişanını ve yayını yollar.
  final MatchLink? link;

  @override
  State<ArcheryMatchScreen> createState() => _ArcheryMatchScreenState();
}

class _ArcheryMatchScreenState extends State<ArcheryMatchScreen> with SingleTickerProviderStateMixin {
  late final _ArcSim sim = _ArcSim(widget.me, widget.rival, seed: Random().nextInt(1 << 20));
  late final GameTicker _loop = GameTicker(_tick);
  final _audio = MatchAudio();
  Duration _last = Duration.zero;
  Offset _joy = Offset.zero;

  // ------------------------------------------------------------ çevrimiçi
  bool _offline = false;

  /// Çevrimiçi maç erken bitti: 'disconnect' ya da 'noshow'.
  String? _cut;
  MatchLink? get _link => _offline ? null : widget.link;
  bool get _guest => _link != null && !_link!.host;
  bool _guestDrawing = false;
  Timer? _net, _net2;

  void _openLink() {
    final l = widget.link!;
    if (!l.host) sim.flip = 1;
    sim.remote = l.host;
    l.onChange = () {
      if (mounted) setState(() {});
    };
    l.onState = l.host
        ? null
        : (st) {
            if (_offline || !mounted) return;
            sim.apply(st);
          };
    unawaited(l.open());
    _net = Timer.periodic(const Duration(milliseconds: 50), (_) {
      final l = _link;
      if (l != null && l.waitedTooLong) {
        // Rakip maça gelmedi: hükmen biter.
        _net?.cancel();
        setState(() => _cut = 'noshow');
        return;
      }
      if (l == null || !l.started) return;
      if (l.peerGone && !sim.over) {
        // Rakip koptu: maç o anki skorla biter, sonuç sunucuda tek olur.
        _net?.cancel();
        setState(() => _cut = 'disconnect');
        return;
      }
      if (l.host) {
        l.sendState(sim.snapshot());
      } else {
        l.sendInput({'j': [_joy.dx, _joy.dy], 'd': _guestDrawing});
      }
    });
  }

  void _press() {
    if (_guest) {
      if (sim.turn == 0 && sim.flight == null && sim.wait <= 0) _guestDrawing = true;
      return;
    }
    sim.press();
  }

  void _release() {
    if (_guest) {
      _guestDrawing = false;
      return;
    }
    sim.release();
  }

  @override
  void initState() {
    super.initState();
    allowLandscape();
    if (widget.link != null) _openLink();
    // Yalnız deneme derlemesi: `&auto=1` ile sıra gelince kendiliğinden atar.
    if (devTools && Uri.base.queryParameters['auto'] == '1') {
      _net2 = Timer.periodic(const Duration(milliseconds: 2400), (_) {
        if (sim.turn != 0 || sim.flight != null || sim.wait > 0 || sim.intro > 0 || sim.over) return;
        _press();
        Future.delayed(const Duration(milliseconds: 1100), _release);
      });
    }
    _loop.start();
    _audio.start();
  }

  @override
  void dispose() {
    portraitOnly();
    _net?.cancel();
    _net2?.cancel();
    widget.link?.close();
    _loop.dispose();
    _audio.dispose();
    super.dispose();
  }

  void _tick(Duration t) {
    if (_cut != null) return;
    final dt = ((t - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 20);
    _last = t;
    if (dt <= 0) return;
    final l = _link;
    if (l != null && !l.started) {
      setState(() {});
      return; // rakip bekleniyor
    }
    if (l != null && l.host) {
      final j = l.input['j'] as List?;
      sim.rJoy = j == null ? Offset.zero : Offset((j[0] as num).toDouble(), (j[1] as num).toDouble());
      sim.rDrawing = l.input['d'] == true;
    }
    // Misafir çizmez, hesaplamaz: durumu hosttan alır.
    if (!_guest) sim.step(dt, _joy);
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
            top: pad.top + 12,
            left: pad.left + 12,
            child: PixelCloseButton(onTap: () => Navigator.pop(context)),
          ),
          // Dürbün: hedefin yakın görünümü (nişangâh ve oklar)
          Positioned(top: pad.top + 74, right: pad.right + 10, child: SizedBox(width: 132, height: 132, child: CustomPaint(painter: _ScopePainter(sim, widget.me.color, widget.rival.color, widget.sport)))),
          Positioned(top: pad.top + 78, left: pad.left + 12, child: _windChip()),
          if (sim.bannerT > 0 && sim.banner != null)
            Positioned(
              top: pad.top + 220,
              left: 0,
              right: 0,
              child: Center(
                child: Text(
                  L(sim.banner!),
                  style: TextStyle(fontFamily: pixelFont, fontSize: 31, color: const Color(0xFFFFE15A), shadows: const [Shadow(color: Color(0xFF2A1A04), offset: Offset(3, 3))]),
                ),
              ),
            ),
          // Anahtar şart: yazı çıkıp kaybolunca kontroller yeniden kurulup basılı parmak kopmasın.
          Positioned(
            key: const ValueKey('controls'),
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
                      onDown: _press,
                      onUp: _release,
                    ),
                  ),
                inset: 18,
              ),
            ),
          ),
          if (_link != null && !_link!.started) Positioned.fill(child: _waitView()),
          if (sim.intro > 0 && (_link == null || _link!.started)) Positioned.fill(child: _introView()),
          if (sim.over) Positioned.fill(child: HidePause(child: _endView(a, b))),
          if (widget.link != null && (_cut != null || sim.over))
            Positioned.fill(
              child: Builder(builder: (_) {
                final (a, b) = sim.totals;
                return OnlineVerdict(link: widget.link!, mine: _cut == 'noshow' ? 1 : a, theirs: _cut == 'noshow' ? 0 : b, reason: _cut ?? 'final');
              }),
            ),
        ],
      ),
    );
  }

  Widget _waitView() => ColoredBox(
    color: const Color(0xDD0E1014),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFFFFE15A))),
          const SizedBox(height: 16),
          Text(
            _link?.connected == false ? L('Bağlanılıyor…') : 'Rakip bekleniyor… ${_link?.waitLeft ?? 0} sn',
            style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
          ),
          const SizedBox(height: 6),
          Text(L('Sırayla atış yapacaksınız'), style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 13, color: Colors.white70)),
        ],
      ),
    ),
  );

  Widget _windChip() {
    final w = sim.wind;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: const Color(0xCC0D0D11), borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(L('RÜZGÂR '), style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white54)),
          Icon(w >= 0 ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded, size: 16, color: const Color(0xFF7FD3FF)),
          Text(' ${w.abs().toStringAsFixed(1)}', style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white)),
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
            Text(_name(t).toUpperCase(), style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 11, fontWeight: FontWeight.w900, color: sim.turn == t ? const Color(0xFFFFE15A) : Colors.white70)),
            Text('$pts', style: TextStyle(fontFamily: pixelFont, fontSize: 22, color: Colors.white, height: 1.1)),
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
                const Text('OK', style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 9, fontWeight: FontWeight.w900, color: Colors.white38)),
                Text('$n/$arrowsEach', style: TextStyle(fontFamily: pixelFont, fontSize: 16, color: Color(0xFFFFB13A))),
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
        Text(widget.sport.title, style: TextStyle(fontFamily: pixelFont, fontSize: 27, letterSpacing: 4, color: Color(0xFFFFB13A))),
        const SizedBox(height: 6),
        Text('${_name(0)}  vs  ${_name(1)}', style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 16, fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        Text(widget.sport.help, textAlign: TextAlign.center, style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 12, color: Colors.white60, fontWeight: FontWeight.w700)),
      ],
    ),
  );

  Widget _endView(int a, int b) {
    final win = a > b;
    return Container(
      color: const Color(0xDD000000),
      alignment: Alignment.center,
      child: PixelCard(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(win ? L('KAZANDIN!') : (a == b ? L('BERABERE') : L('KAYBETTİN')), style: TextStyle(fontFamily: pixelFont, fontSize: 27, color: win ? const Color(0xFFFFE15A) : Colors.white)),
          Text('$a - $b puan', style: TextStyle(fontFamily: pixelFont, fontSize: 22, )),
          const SizedBox(height: 18),
          PixelButton(width: 240, label: trUpper(widget.tournament != null ? L('Devam') : L('Bitir')), onTap: () => Navigator.pop(context, (a, b))),
        ],
      )),
    );
  }
}

// ======================================================================= atış alanı

class _RangePainter extends CustomPainter {
  _RangePainter(this.sim, this.c0, this.c1, this.sport);
  final _ArcSim sim;
  final Color c0, c1;
  final AimSport sport;

  void _lawn(Canvas canvas, double s, Offset Function(Offset) w) {
    // Çim şeritleri ve mesafe çizgileri
    for (var y = 0.0; y < 60; y += 6) {
      canvas.drawRect(Rect.fromPoints(w(Offset(0, y)), w(Offset(40, y + 3))), Paint()..color = const Color(0xFF468F4B));
    }
    turf(canvas, Rect.fromPoints(w(Offset.zero), w(const Offset(40, 60))), s, n: 300, flowers: true);
    // Atış koridorları (kesik çizgi), atış ve bekleme çizgileri
    for (final x in [14.0, 26.0]) {
      for (var y = 15.0; y < 48; y += 2.4) {
        canvas.drawLine(w(Offset(x, y)), w(Offset(x, y + 1.3)), Paint()..color = const Color(0x77FFFFFF)..strokeWidth = max(1.2, s * 0.09));
      }
    }
    canvas.drawRect(Rect.fromPoints(w(const Offset(4, 49.6)), w(const Offset(36, 49.9))), Paint()..color = Colors.white);
    canvas.drawRect(Rect.fromPoints(w(const Offset(4, 53.4)), w(const Offset(36, 53.6))), Paint()..color = const Color(0xFFFFD23F));
    // Okçuların altındaki atış paspasları
    for (final (x, c) in [(16.4, c0), (23.6, c1)]) {
      final r = Rect.fromCenter(center: w(Offset(x, 51.1)), width: s * 3.4, height: s * 2.2);
      canvas.drawRect(r, Paint()..color = const Color(0x66101418));
      canvas.drawRect(r, Paint()..color = c.withValues(alpha: 0.8)..style = PaintingStyle.stroke..strokeWidth = max(1.2, s * 0.12));
    }
    for (final y in [20.0, 30.0, 40.0]) {
      canvas.drawLine(w(Offset(4, y)), w(Offset(36, y)), Paint()..color = const Color(0x88FFFFFF)..strokeWidth = 1.2);
      final tp = TextPainter(
        text: TextSpan(text: '${((_archerAt.dy - y) * 2).round()}m', style: TextStyle(fontFamily: AppFonts.family, fontSize: s * 0.9, fontWeight: FontWeight.w800, color: Colors.white54)),
        textDirection: TextDirection.ltr,
      )..layout();
      upright(canvas, w(Offset(5.5, y - 0.8)), () => tp.paint(canvas, w(Offset(5.5, y - 0.8)) - Offset(tp.width / 2, tp.height / 2)));
    }
  }

  // ---------------------------------------------------------------- 3 boyut
  /// Kamera her iki yönde de atıcıların arkasındadır.
  void _paint3d(Canvas canvas, Size size) {
    final land = size.width > size.height;
    final far = sport == AimSport.archery || sport == AimSport.curling;
    final f = sim.flight;
    // Ok/taş yoldayken kamera onunla gider.
    final slide = f == null ? 0.0 : (sport == AimSport.curling ? 1 - pow(1 - f, 2).toDouble() : f);
    final cam = sim.rig.broadcast(
      size,
      target: far ? Offset(20, 34 - 16 * slide) : const Offset(20, 30),
      span: switch (sport) {
        AimSport.archery => 24,
        AimSport.curling => 24,
        AimSport.weights => 25,
        AimSport.gym => 36,
      },
      landSpan: far ? 58 : (sport == AimSport.gym ? 72 : 52),
      follow: const Offset(1, 1),
      pitch: far ? 0.42 : 0.46,
      sideways: false,
      zoom: f != null ? 1.15 : 1,
      lift: land ? 10 : 0,
    );
    paintStadium3d(
      canvas,
      size,
      cam,
      c0: c0,
      c1: c1,
      time: sim.time,
      surface: switch (sport) {
        AimSport.archery => const Color(0xFF3F8A45),
        AimSport.curling => const Color(0xFFB9CEDF),
        AimSport.weights => const Color(0xFF2A2730),
        AimSport.gym => const Color(0xFF243A6E),
      },
      excite: sim.bannerT > 0 ? 0.6 : 0.0,
      crowd: sport == AimSport.archery ? CrowdStyle.tennis : CrowdStyle.arena,
      stand: const Color(0xFF2A2C34),
      indoor: sport != AimSport.archery,
    );
    Offset g(Offset p) => p * groundRes;
    final list = DepthList(cam);
    Sideline3d(canvas, cam, list, time: sim.time, c0: c0, c1: c1, excite: sim.bannerT > 0, wind: sim.wind).build(switch (sport) {
      AimSport.archery => SideScene.archery,
      AimSport.curling => SideScene.curling,
      AimSport.weights => SideScene.weights,
      AimSport.gym => SideScene.gym,
    });
    switch (sport) {
      case AimSport.archery:
        cam.onGround(canvas, () => _lawn(canvas, groundRes, g));
        _range3d(canvas, cam, list);
        list.add(_target, () => _target3d(canvas, cam));
        for (final t in [0, 1]) {
          final p = _archerAt + Offset(t == 0 ? -3.6 : 3.6, 0);
          list.add(p, () => _archer(canvas, cam.at(p), cam.scaleAt(p), t));
        }
        if (f != null) {
          final a = _archerAt + Offset(sim.turn == 0 ? -2.3 : 2.3, -0.6);
          (Offset, double) path(double t) => (
            Offset.lerp(a, _target + Offset(sim.flightHit.dx * _tk3, 0), t)!,
            4.4 + (_tz - sim.flightHit.dy * _tk3 - 4.4) * t + sin(t * pi) * 2.6,
          );
          final (p, z) = path(f);
          list.add(p, () {
            canvas.drawOval(Rect.fromCenter(center: cam.at(p), width: cam.scaleAt(p) * 0.5, height: cam.scaleAt(p) * 1.1), Paint()..color = const Color(0x44000000));
            // Hız izi
            for (var i = 1; i <= 5; i++) {
              final (e, ez) = path(max(0.0, f - 0.05 - i * 0.035));
              final (h, hz) = path(max(0.0, f - 0.02 - i * 0.035));
              line3d(canvas, cam, e, ez, h, hz, 0.26 - i * 0.04, Color.fromRGBO(255, 255, 255, 0.34 - i * 0.055));
            }
            final (q, qz) = path(max(0.0, f - 0.09));
            final tip = cam.at(p, z), u = cam.scaleAt(p, z) * 1.25;
            var dir = tip - cam.at(q, qz);
            dir = dir.distance < 0.5 ? const Offset(0, -1) : dir / dir.distance;
            final len = max(u * 1.7, (tip - cam.at(q, qz)).distance);
            _arrow(canvas, tip - dir * len, tip, u, sim.turn == 0 ? c0 : c1, spin: sim.time * 26);
          });
        }
      case AimSport.curling:
        cam.onGround(canvas, () => _ice(canvas, groundRes, g));
        for (final a in sim.arrows) {
          final p = _target + a.hit * 1.4;
          list.add(p, () => _stone3d(canvas, cam, p, a.team == 0 ? c0 : c1));
        }
        final start = _archerAt + Offset(sim.turn == 0 ? -1.5 : 1.5, -3);
        if (f != null || !sim.over) {
          final p = f != null ? Offset.lerp(start, _target + sim.flightHit * 1.4, slide)! : start + Offset(0, sim.draw * 1.5);
          list.add(p, () => _stone3d(canvas, cam, p, sim.turn == 0 ? c0 : c1));
        }
        for (final t in [0, 1]) {
          final p = _archerAt + Offset(t == 0 ? -4.5 : 4.5, 2);
          list.add(p, () => _person(canvas, cam.at(p), cam.scaleAt(p), t, crouch: true));
        }
      case AimSport.weights || AimSport.gym:
        _stage3d(canvas, cam, list);
    }
    list.paint();
    paintVignette3d(canvas, size);
  }

  /// Hedefin 3 boyuttaki yüksekliği ve ölçeği (1 m → saha birimi).
  static const _tz = 4.2, _tk3 = 0.85;

  void _target3d(Canvas canvas, Cam3D cam) {
    const wood = Color(0xFF6B4A2B);
    cam.decal(canvas, _target, () => canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 6.4 * groundRes, height: 2.2 * groundRes), Paint()..color = const Color(0x55000000)));
    line3d(canvas, cam, _target + const Offset(0, -2), 0, _target, _tz + 1, 0.4, Mesh3D.shade(wood, 0.7));
    for (final k in [-1.0, 1.0]) {
      line3d(canvas, cam, _target + Offset(k * 2.2, 0.2), 0, _target + Offset(k * 0.6, 0), _tz + 2.4, 0.4, wood);
    }
    final u = cam.scaleAt(_target, _tz), c = cam.at(_target, _tz);
    final r = _ringW * 10 * _tk3 * u;
    // Hasır gövdenin kalınlığı
    canvas.drawCircle(c + Offset(u * 0.12, u * 0.22), r * 1.08, Paint()..color = const Color(0xFF9A7A3E));
    canvas.drawCircle(c, r * 1.06, Paint()..color = const Color(0xFFD9BC74));
    // Hasır dokusu ve köşe iğneleri
    final straw = Paint()..color = const Color(0x558A6A30)..style = PaintingStyle.stroke..strokeWidth = max(0.8, u * 0.05);
    canvas.drawCircle(c, r * 1.03, straw);
    for (var i = 0; i < 28; i++) {
      final a = i * pi / 14, d = Offset(cos(a), sin(a));
      canvas.drawLine(c + d * r * 1.0, c + d * r * 1.06, straw);
    }
    _rings(canvas, c, r);
    for (var i = 0; i < 4; i++) {
      final a = pi / 4 + i * pi / 2;
      canvas.drawCircle(c + Offset(cos(a), sin(a)) * r * 0.97, max(1, u * 0.09), Paint()..color = const Color(0xFFD7262E));
    }
    for (final (i, a) in sim.arrows.indexed) {
      final p = c + a.hit * _tk3 * u;
      final fresh = i == sim.arrows.length - 1 && sim.flight == null && sim.wait > 0;
      if (fresh) {
        final k = (sim.time * 1.6) % 1;
        canvas.drawCircle(p, u * (0.3 + k * 1.3), Paint()..color = Colors.white.withValues(alpha: 0.7 * (1 - k))..style = PaintingStyle.stroke..strokeWidth = max(1.2, u * 0.12));
      }
      _stuck(canvas, p, u, a, fresh ? sin(sim.time * 38) * 0.06 : 0);
    }
    // Hedefin tepesindeki rüzgâr bayrağı
    final pole = c - Offset(0, r * 1.06), top = pole - Offset(0, u * 1.5), dir = sim.wind >= 0 ? 1.0 : -1.0, k = min(1.0, sim.wind.abs());
    canvas.drawLine(pole, top, Paint()..color = const Color(0xFFE6E9EE)..strokeWidth = max(1.2, u * 0.1));
    final tip = top + Offset(dir * u * (0.4 + k), u * (0.95 - k * 0.6) + sin(sim.time * 7) * u * 0.1);
    canvas.drawPath(Path()..addPolygon([top, tip, top + Offset(0, u * 0.75)], true), Paint()..color = const Color(0xFFFFC53A));
  }

  /// Hedefe saplanmış ok: gölgesi yüzeyde, sapı bize doğru uzanır.
  void _stuck(Canvas canvas, Offset p, double u, _Arrow a, double shake) {
    final tail = p + Offset(a.hit.dx * 0.16 + shake, 1.05) * u;
    canvas.drawLine(p, p + Offset(0.5, 0.75) * u, Paint()..color = const Color(0x55000000)..strokeWidth = max(1.2, u * 0.12)..strokeCap = StrokeCap.round);
    canvas.drawCircle(p, max(1.2, u * 0.12), Paint()..color = const Color(0xFF15151A));
    _arrow(canvas, tail, p, u * 0.8, a.team == 0 ? c0 : c1, head: false, vane: 0.85);
  }

  /// Ok: karbon gövde, çelik uç, üç tüy ve gez. [spin] uçarken tüyleri döndürür.
  void _arrow(Canvas canvas, Offset tail, Offset tip, double u, Color team, {bool head = true, double spin = 0, double vane = 1}) {
    final v = tip - tail, len = v.distance;
    if (len < 1) return;
    final d = v / len, n = Offset(-d.dy, d.dx);
    final w = max(1.6, u * 0.13), hl = head ? min(len * 0.28, max(4.0, u * 0.42)) : 0.0;
    final neck = tip - d * hl;
    canvas.drawLine(tail, neck, Paint()..color = const Color(0xFF14151A)..strokeWidth = w * 1.7..strokeCap = StrokeCap.round);
    canvas.drawLine(tail, neck, Paint()..color = const Color(0xFFC9A56A)..strokeWidth = w);
    canvas.drawLine(tail + n * w * 0.25, neck + n * w * 0.25, Paint()..color = const Color(0xFFF7E3B4)..strokeWidth = w * 0.35);
    // Gövdedeki takım halkaları
    for (final k in [0.42, 0.47]) {
      final q = tail + d * len * k;
      canvas.drawLine(q - n * w * 0.5, q + n * w * 0.5, Paint()..color = team..strokeWidth = max(1.0, w * 0.8));
    }
    if (head) {
      canvas.drawPath(Path()..addPolygon([tip, neck + n * w * 1.7, neck + d * hl * 0.25, neck - n * w * 1.7], true), Paint()..color = const Color(0xFF14151A));
      canvas.drawPath(Path()..addPolygon([tip - d * w * 0.5, neck + n * w * 1.05, neck - n * w * 1.05], true), Paint()..color = const Color(0xFFDDE3EA));
      canvas.drawPath(Path()..addPolygon([tip - d * w * 0.5, neck, neck - n * w * 1.05], true), Paint()..color = const Color(0xFF8E98A6));
    }
    // Tüyler: ikisi takım renginde, biri beyaz
    final fl = min(len * 0.36, max(5.0, u * 0.75)), fw = max(3.2, u * 0.36) * vane, f0 = tail + d * min(len * 0.06, u * 0.1);
    void feather(double side, Color c) => canvas.drawPath(
      Path()..addPolygon([f0 + d * fl, f0 + d * fl * 0.55 + n * side * fw, f0 - d * fl * 0.12 + n * side * fw, f0 + d * fl * 0.08], true),
      Paint()..color = c,
    );
    final s = cos(spin);
    feather(1.25, const Color(0xFF14151A));
    feather(-1.25, const Color(0xFF14151A));
    feather(s >= 0 ? 1 : -1, Colors.white);
    feather(s >= 0 ? -1 : 1, Color.lerp(team, Colors.black, 0.12)!);
    feather(sin(spin) * 0.5, Color.lerp(team, Colors.white, 0.35)!);
    canvas.drawCircle(tail, max(1.2, w * 0.75), Paint()..color = const Color(0xFFFF7A1A));
  }

  /// Atış alanının çevresi: yan hedefler, ok ağı, dürbünler, bayraklar.
  void _range3d(Canvas canvas, Cam3D cam, DepthList list) {
    final side = Sideline3d(canvas, cam, list, time: sim.time, c0: c0, c1: c1, excite: sim.bannerT > 0, wind: sim.wind);
    // Hedeflerin arkasındaki koruma ağı
    if (JoySettings.effects) {
      list.add(const Offset(20, 5), () {
        const x0 = 3.0, x1 = 37.0, y = 5.0, h = 4.6;
        for (var i = 0; i <= 6; i++) {
          final p = Offset(x0 + (x1 - x0) * i / 6, y);
          line3d(canvas, cam, p, 0, p, h, 0.2, const Color(0xFF3A4152));
        }
        final net = Paint()..color = const Color(0x55E6F0E6)..strokeWidth = 0.8;
        for (var i = 0; i <= 34; i++) {
          canvas.drawLine(cam.at(Offset(x0 + i.toDouble(), y), 0), cam.at(Offset(x0 + i.toDouble(), y), h), net);
        }
        for (var i = 0; i <= 5; i++) {
          canvas.drawLine(cam.at(const Offset(x0, y), h * i / 5), cam.at(const Offset(x1, y), h * i / 5), net);
        }
        line3d(canvas, cam, const Offset(x0, y), h, const Offset(x1, y), h, 0.16, const Color(0xFFFFC53A));
      });
    }
    for (final (i, x) in const [9.5, 30.5].indexed) {
      final p = Offset(x, 13);
      list.add(p, () {
        cam.decal(canvas, p, () => canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 5 * groundRes, height: 1.8 * groundRes), Paint()..color = const Color(0x44000000)));
        for (final k in [-1.0, 1.0]) {
          line3d(canvas, cam, p + Offset(k * 1.7, 0.2), 0, p + Offset(k * 0.4, 0), 5, 0.3, const Color(0xFF6B4A2B));
        }
        final u = cam.scaleAt(p, 3.4), c = cam.at(p, 3.4), r = u * 1.9;
        canvas.drawCircle(c + Offset(u * 0.1, u * 0.18), r * 1.09, Paint()..color = const Color(0xFF9A7A3E));
        canvas.drawCircle(c, r * 1.07, Paint()..color = const Color(0xFFD9BC74));
        _rings(canvas, c, r);
        for (final (hx, hy, t) in [(0.3, -0.5, 0), (-0.6, 0.2, 1), (0.7, 0.6, 0)]) {
          _stuck(canvas, c + Offset(hx * (i == 0 ? 1 : -1), hy) * u, u * 0.8, _Arrow(t, Offset(hx, hy), 0), 0);
        }
      });
    }
    if (!JoySettings.effects) return;
    // Mesafe tabelaları koridor çizgilerinin yanında
    for (final (x, t, c) in [(14.0, '1', c0), (26.0, '2', c1)]) {
      final p = Offset(x, 15.6);
      list.add(p, () {
        final m = Mesh3D(cam)..box(Rect.fromCenter(center: p, width: 1.5, height: 0.25), 0, 1.3, c);
        m.flush(canvas);
        final u = cam.scaleAt(p), tp = TextPainter(text: TextSpan(text: t, style: TextStyle(fontFamily: AppFonts.family, fontSize: u * 1.05, fontWeight: FontWeight.w900, color: Colors.white)), textDirection: TextDirection.ltr)..layout();
        tp.paint(canvas, cam.at(p + const Offset(0, 0.13), 0.68) - Offset(tp.width / 2, tp.height / 2));
      });
    }
    // Gözlem dürbünleri ve ok standları
    for (final (x, c) in [(12.9, c0), (27.1, c1)]) {
      final p = Offset(x, 50.2), q = Offset(x + (x < 20 ? -1.6 : 1.6), 51.4);
      list.add(p, () {
        for (final o in const [Offset(-0.5, 0.35), Offset(0.5, 0.35), Offset(0, -0.5)]) {
          line3d(canvas, cam, p + o, 0, p, 1.9, 0.1, const Color(0xFF22252E));
        }
        line3d(canvas, cam, p + const Offset(0, 0.65), 1.95, p + const Offset(0, -0.75), 2.2, 0.42, const Color(0xFF22252E), cap: StrokeCap.butt);
        line3d(canvas, cam, p + const Offset(0, -0.45), 2.13, p + const Offset(0, -0.7), 2.19, 0.52, c, cap: StrokeCap.butt);
      });
      list.add(q, () {
        final m = Mesh3D(cam)..box(Rect.fromCenter(center: q, width: 1.1, height: 0.8), 0, 1.1, const Color(0xFF8A6238), top: const Color(0xFF3A2A1C));
        m.flush(canvas);
        final u = cam.scaleAt(q);
        for (var i = 0; i < 4; i++) {
          final b = cam.at(q + Offset(-0.36 + i * 0.24, 0), 1.0);
          _arrow(canvas, b - Offset((i - 1.5) * -0.08, 1.1) * u, b, u * 0.55, i.isEven ? c : Colors.white, head: false);
        }
      });
    }
    side
      ..person(const Offset(10.6, 46), const Color(0xFFD7262E), look: 1, cap: Colors.white, arm: 2)
      ..person(const Offset(29.4, 46), Mesh3D.shade(c1, 0.75), look: 3, arm: 2, cheers: true)
      ..person(const Offset(12.4, 55), Mesh3D.shade(c0, 0.75), look: 2, cheers: true)
      ..flag(const Offset(6.5, 11), c0, Colors.white)
      ..flag(const Offset(33.5, 11), c1, Colors.white)
      ..parasol(const Offset(7.6, 53), c0)
      ..parasol(const Offset(32.4, 53), c1)
      ..flowers(const Offset(14.6, 7.4), w: 4)
      ..flowers(const Offset(25.4, 7.4), w: 4)
      ..camera(const Offset(34.4, 27), look: 2)
      ..bush(const Offset(4.6, 20))
      ..bush(const Offset(35.6, 19), 0.9)
      ..bush(const Offset(4.8, 34), 1.1);
  }

  void _stone3d(Canvas canvas, Cam3D cam, Offset p, Color col) {
    void disc(double z, double r, Color c) => cam.decal(canvas, p, () => canvas.drawCircle(Offset.zero, r * groundRes, Paint()..color = c), z: z);
    disc(0.02, 0.95, const Color(0x44000000));
    for (var i = 0; i < 5; i++) {
      disc(0.1 + i * 0.13, i == 0 || i == 4 ? 0.68 : 0.76, Mesh3D.shade(const Color(0xFF6E737C), 0.6 + i * 0.1));
    }
    disc(0.66, 0.5, col);
    line3d(canvas, cam, p + const Offset(-0.3, 0), 1.0, p + const Offset(0.3, 0), 1.0, 0.2, Mesh3D.shade(col, 0.7));
  }

  void _stage3d(Canvas canvas, Cam3D cam, DepthList list) {
    final gym = sport == AimSport.gym;
    final half = gym ? 16.2 : 7.8, z = gym ? 0.7 : 1.3;
    const c = Offset(20, 30);
    final m = Mesh3D(cam);
    m.box(Rect.fromCenter(center: c, width: half * 2, height: half * 2), 0, z, gym ? const Color(0xFFD7262E) : const Color(0xFF3A3C46));
    m.flush(canvas);
    final w = (gym ? 30 : 14) * groundRes;
    cam.onGround(canvas, () => _mat(canvas, Rect.fromCenter(center: c * groundRes, width: w, height: w), groundRes, gym), z: z);
    // Hakemler masanın arkasında oturur
    const ty = 10.5;
    for (var i = 0; i < 3; i++) {
      final p = Offset(20 + (i - 1) * 5.4, ty - 1.6);
      list.add(p, () => _judge(canvas, cam.at(p, 0.9), cam.scaleAt(p), i));
    }
    list.add(const Offset(20, ty), () {
      m.box(const Rect.fromLTWH(11, ty - 0.8, 18, 1.6), 0, 2.0, const Color(0xFF2A2A32), top: const Color(0xFFFFB13A));
      m.flush(canvas);
    });
    if (!gym) {
      // Üç hakem lambası: geçerli kaldırış beyaz, geçersiz kırmızı yanar
      list.add(const Offset(20, 8), () {
        final last = sim.arrows.isEmpty || sim.flight != null || sim.wait <= 0 ? null : sim.arrows.last.score;
        m.box(const Rect.fromLTWH(16.6, 7.6, 6.8, 0.5), 5.4, 7.6, const Color(0xFF15161A), top: const Color(0xFF3A3C46));
        m.flush(canvas);
        for (var j = 0; j < 3; j++) {
          final q = Offset(18 + j * 2.0, 8.1), u = cam.scaleAt(q, 6.5), at = cam.at(q, 6.5);
          final lit = last != null, ok = last != null && last > 3 + j * 2;
          if (lit) canvas.drawCircle(at, u * 1.1, Paint()..color = (ok ? Colors.white : const Color(0xFFFF3B3B)).withValues(alpha: 0.3));
          canvas.drawCircle(at, u * 0.7, Paint()..color = lit ? (ok ? Colors.white : const Color(0xFFFF3B3B)) : const Color(0xFF3A3C46));
        }
      });
    }
    var i = 0;
    for (final a in sim.arrows) {
      final p = Offset(8.45 + i++ * 2.1, ty + 0.9);
      list.add(p, () => _scoreBall(canvas, cam.at(p, 1.0), cam.scaleAt(p) * 0.95, a));
    }
    for (final t in [0, 1]) {
      final on = sim.turn == t && !sim.over;
      final p = on ? c : Offset(20 + (t == 0 ? -1 : 1) * (gym ? 13 : 9), gym ? 49 : 41);
      list.add(p, () => _person(canvas, cam.at(p, on ? z : 0), cam.scaleAt(p) * (on ? 1.25 : 1.0), t, lift: on));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (view3dOn) return _paint3d(canvas, size);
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
    _lawn(canvas, s, w);
    // Hedef: ayaklı, renkli halkalar (dışta beyaz → siyah → mavi → kırmızı → sarı)
    final tc = w(_target);
    canvas.drawRect(Rect.fromCenter(center: tc + Offset(0, s * 3.6), width: s * 0.3, height: s * 3), Paint()..color = const Color(0xFF6B4A2B));
    final tk = s * 0.5; // hedef ölçeği: hedefteki 1 m → ekranda
    _rings(canvas, tc, _ringW * 10 * tk);
    // Saplanmış oklar (küçük)
    for (final a in sim.arrows) {
      _stuck(canvas, tc + a.hit * tk, s * 0.7, a, 0);
    }
    // Uçan ok: okçudan hedefe
    final f = sim.flight;
    final arch = w(_archerAt + Offset(sim.turn == 0 ? -3.6 : 3.6, 0));
    if (f != null) {
      final end = tc + sim.flightHit * tk;
      final p = Offset.lerp(arch, end, f)!;
      final d = (end - arch) / (end - arch).distance;
      _arrow(canvas, p - d * s * 2.2, p, s, sim.turn == 0 ? c0 : c1, spin: sim.time * 26);
    }
    // Okçular: ikisi yan yana atış çizgisinde
    for (final t in [0, 1]) {
      final at = w(_archerAt + Offset(t == 0 ? -3.6 : 3.6, 0));
      upright(canvas, at, () => _archer(canvas, at, s, t));
    }
  }

  /// Curling: buz pisti, yukarıda "ev" (halkalar), atıcılar aşağıda; kayan taş.
  void _curling(Canvas canvas, double s, Offset Function(Offset) w) {
    _ice(canvas, s, w);
    final tc = w(_target);
    final tk = s * 1.4;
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
      upright(canvas, at, () => _person(canvas, at, s, t, crouch: true));
    }
  }

  void _ice(Canvas canvas, double s, Offset Function(Offset) w) {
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
  }

  /// Halter / jimnastik: ortada platform ya da minder, sırası gelen sporcu sahnede.
  void _stage(Canvas canvas, double s, Offset Function(Offset) w) {
    final gym = sport == AimSport.gym;
    final mat = Rect.fromCenter(center: w(const Offset(20, 30)), width: s * (gym ? 30 : 14), height: s * (gym ? 30 : 14));
    _mat(canvas, mat, s, gym);
    // Hakem masası ve puanlar (her denemenin puanı)
    final table = Rect.fromCenter(center: w(const Offset(20, 9)), width: s * 18, height: s * 2.2);
    canvas.drawRect(table, Paint()..color = const Color(0xFF2A2A32));
    canvas.drawRect(Rect.fromLTWH(table.left, table.top, table.width, s * 0.3), Paint()..color = const Color(0xFFFFB13A));
    for (var i = 0; i < 3; i++) {
      final p = Offset(table.left + table.width * (0.2 + i * 0.3), table.top + s * 0.2);
      upright(canvas, p, () => _judge(canvas, p, s, i));
    }
    var x0 = 0;
    for (final a in sim.arrows) {
      final at = w(Offset(8.0 + x0 * 2.1, 14));
      x0++;
      _scoreBall(canvas, at, s, a);
    }
    // Sırası gelen sporcu sahnede, diğeri kenarda bekler
    for (final t in [0, 1]) {
      final on = sim.turn == t && !sim.over;
      final at = on ? mat.center : w(Offset(t == 0 ? 6 : 34, 50));
      upright(canvas, at, () => _person(canvas, at, s * (on ? 1.25 : 1.0), t, lift: on));
    }
  }

  void _scoreBall(Canvas canvas, Offset at, double s, _Arrow a) {
    canvas.drawCircle(at, s * 0.85, Paint()..color = a.team == 0 ? c0 : c1);
    final tp = TextPainter(
      text: TextSpan(text: '${a.score}', style: TextStyle(fontFamily: AppFonts.family, fontSize: s * 1.0, fontWeight: FontWeight.w900, color: Colors.white)),
      textDirection: TextDirection.ltr,
    )..layout();
    upright(canvas, at, () => tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2)));
  }

  /// Halter platformu ya da jimnastik minderi.
  void _mat(Canvas canvas, Rect mat, double s, bool gym) {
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
  }

  /// Sporcu: futboldaki oyuncu çizimi, aynı boyda; halterde bar, jimnastikte
  /// salto, curlingde süpürge.
  void _person(Canvas canvas, Offset at, double u, int t, {bool crouch = false, bool lift = false}) {
    final kit = t == 0 ? c0 : c1;
    final name = sim.archers[t]?.name ?? 'sporcu$t';
    final active = sim.turn == t && !sim.over;
    final f = active ? sim.flight : null;
    var g = at;
    var hop = 0.0, spin = 0.0;
    if (sport == AimSport.gym && lift && f != null) {
      hop = sin(f * pi) * u * 3.2;
      spin = f * 2 * pi;
    }
    final (ls, rs) = footballerShoulders(g, u, lift: hop);
    (Offset, Offset) hands;
    var barY = 0.0;
    if (sport == AimSport.weights && lift) {
      final up = f != null ? min(1.0, f * 2) : sim.draw * 0.4;
      barY = ls.dy + u * 0.4 - up * u * 2.0;
      hands = (Offset(ls.dx - u * 0.35, barY), Offset(rs.dx + u * 0.35, barY));
    } else if (sport == AimSport.gym) {
      hands = (ls + Offset(-u * 0.4, -u * 1.0), rs + Offset(u * 0.4, -u * 1.0));
    } else if (sport == AimSport.curling) {
      hands = (ls + Offset(u * 0.2, u * 0.7), rs + Offset(u * 0.5, -u * 0.6));
    } else {
      hands = (ls + Offset(u * 0.3, u * 0.6), rs + Offset(-u * 0.3, u * 0.6));
    }
    canvas.save();
    if (spin != 0) {
      final c = g - Offset(0, u * 1.8 + hop);
      canvas.translate(c.dx, c.dy);
      canvas.rotate(spin);
      canvas.translate(-c.dx, -c.dy);
    }
    paintFootballer(
      canvas,
      g,
      u,
      kit: Kit.plain(kit),
      name: name,
      ctrl: active,
      lift: hop,
      hands: hands,
      shorts: sport == AimSport.weights ? kit : const Color(0xFF15141A),
    );
    canvas.restore();
    if (sport == AimSport.weights && lift) {
      canvas.drawLine(Offset(g.dx - u * 3.0, barY), Offset(g.dx + u * 3.0, barY), Paint()..color = const Color(0xFFB8BEC8)..strokeWidth = max(2.0, u * 0.2));
      for (final k in [-1.0, 1.0]) {
        for (final (dx, h, col) in [(1.7, 1.9, const Color(0xFFD7262E)), (2.02, 1.9, const Color(0xFF1F5FD1)), (2.3, 1.55, const Color(0xFFFFC53A)), (2.54, 1.15, const Color(0xFF2F8F5B))]) {
          final r = Rect.fromCenter(center: Offset(g.dx + k * u * dx, barY), width: u * 0.29, height: u * h);
          canvas.drawRRect(RRect.fromRectAndRadius(r.inflate(max(0.6, u * 0.04)), const Radius.circular(3)), Paint()..color = const Color(0xFF14151A));
          canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2)), Paint()..color = col);
          canvas.drawRect(Rect.fromLTWH(r.left + r.width * 0.15, r.top + 1, r.width * 0.25, r.height - 2), Paint()..color = const Color(0x55FFFFFF));
        }
        // Kelepçe ve bar ucu
        canvas.drawRect(Rect.fromCenter(center: Offset(g.dx + k * u * 2.78, barY), width: u * 0.2, height: u * 0.42), Paint()..color = const Color(0xFFDDE3EA));
      }
    }
    if (sport == AimSport.curling) {
      final h = hands.$2;
      canvas.drawLine(h, h + Offset(u * 0.5, u * 1.9), Paint()..color = const Color(0xFF6B4A2B)..strokeWidth = max(1.5, u * 0.14));
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: h + Offset(u * 0.55, u * 2.0), width: u * 0.9, height: u * 0.3), const Radius.circular(3)), Paint()..color = const Color(0xFFFFD23F));
    }
  }

  /// Hakem: futbol oyuncularıyla aynı boyda, takım elbiseli.
  void _judge(Canvas canvas, Offset at, double u, int i) {
    paintFootballer(canvas, at, u, kit: Kit.plain(const Color(0xFF1A1C24)), name: 'hakem$i', hands: (at + Offset(-u * 0.6, -u * 1.6), at + Offset(u * 0.6, -u * 1.6)), shorts: const Color(0xFF1A1C24), socks: const Color(0xFF1A1C24));
  }

  void _rings(Canvas canvas, Offset c, double r) {
    const cols = [Color(0xFFF4F4F4), Color(0xFF1B1B1F), Color(0xFF2E7FD8), Color(0xFFD7262E), Color(0xFFF2C21C)];
    for (var i = 0; i < 10; i++) {
      final q = r * (1 - i / 10);
      if (i.isEven) canvas.drawCircle(c, q, Paint()..color = cols[i ~/ 2]);
      canvas.drawCircle(c, q, Paint()..color = i ~/ 2 == 1 ? const Color(0x66FFFFFF) : const Color(0x66000000)..style = PaintingStyle.stroke..strokeWidth = 0.7);
    }
    canvas.drawCircle(c, r * 0.045, Paint()..color = const Color(0xFF7A5A00));
  }

  void _archer(Canvas canvas, Offset at, double s, int t) {
    // Futboldaki oyuncu çizimi, aynı boyda; yayı yukarı (hedefe) tutar.
    final u = s;
    final active = sim.turn == t && !sim.over;
    final pull = active ? sim.draw : 0.0;
    final (ls, rs) = footballerShoulders(at, u);
    final team = t == 0 ? c0 : c1;
    // Yay başın yanında, hedefe dönük: soldaki okçu sağında, sağdaki solunda tutar.
    final k = t == 0 ? 1.0 : -1.0, inner = t == 0 ? rs : ls, outer = t == 0 ? ls : rs;
    final d = Offset(k * 0.1, -1) / Offset(k * 0.1, -1).distance, n = Offset(-d.dy, d.dx);
    final grip = inner + Offset(k * 0.75, -2.1) * u;
    final nock = grip - d * u * (0.75 + pull * 1.15);
    // Sadak: dış kalçada, içinde yedek oklar
    final hip = Offset(at.dx - k * u * 0.95, at.dy - u * 1.35), up = Offset(-k * 0.3, -1) / Offset(-k * 0.3, -1).distance;
    for (var i = 0; i < 3; i++) {
      final o = Offset((i - 1) * u * 0.2, 0);
      _arrow(canvas, hip + up * u * (1.55 - (i - 1).abs() * 0.15) + o, hip + o, u * 0.55, i == 1 ? Colors.white : team, head: false);
    }
    canvas.drawLine(hip - up * u * 0.55, hip + up * u * 0.7, Paint()..color = const Color(0xFF2A1A10)..strokeWidth = u * 0.72);
    canvas.drawLine(hip - up * u * 0.48, hip + up * u * 0.62, Paint()..color = const Color(0xFF7A4E2A)..strokeWidth = u * 0.54);
    canvas.drawLine(hip + up * u * 0.42, hip + up * u * 0.58, Paint()..color = team..strokeWidth = u * 0.56);

    final hands = t == 0 ? (outer + Offset(-0.1, 0.8) * u, nock) : (nock, outer + Offset(0.1, 0.8) * u);
    paintFootballer(canvas, at, u, kit: Kit.plain(team), name: sim.archers[t]?.name ?? 'okcu$t', ctrl: active, hands: hands, shorts: const Color(0xFF2A2C33));
    // Göğüs koruyucu kayışı
    canvas.drawLine(inner + Offset(-k * 0.2, -0.3) * u, outer + Offset(k * 0.25, 0.75) * u, Paint()..color = const Color(0xCC2A1A10)..strokeWidth = u * 0.16);
    // Yayı tutan ön kol ve bileklik
    final skin = faceFor(sim.archers[t]?.name ?? 'okcu$t').look.skinColor;
    final elbow = inner + Offset(k * 0.55, -0.7) * u;
    canvas.drawLine(inner, elbow, Paint()..color = team..strokeWidth = u * 0.36..strokeCap = StrokeCap.round);
    canvas.drawLine(elbow, grip, Paint()..color = skin..strokeWidth = u * 0.3..strokeCap = StrokeCap.round);
    canvas.drawLine(Offset.lerp(elbow, grip, 0.25)!, Offset.lerp(elbow, grip, 0.7)!, Paint()..color = const Color(0xFF2A2C33)..strokeWidth = u * 0.36);

    // Olimpik yay: gerildikçe kolları bükülür, uçları dışa kıvrılır.
    final flex = 0.35 + pull * 0.45, span = 1.75 - pull * 0.22;
    Offset pt(double side, double fwd) => grip + n * (side * u) + d * (fwd * u);
    for (final (w, c) in [(0.36, const Color(0xFF14151A)), (0.21, team)]) {
      final limb = Path();
      for (final sd in [-1.0, 1.0]) {
        limb
          ..moveTo(pt(sd * 0.42, 0.12).dx, pt(sd * 0.42, 0.12).dy)
          ..cubicTo(pt(sd * 0.95, 0.16).dx, pt(sd * 0.95, 0.16).dy, pt(sd * span * 0.86, -flex * 0.9).dx, pt(sd * span * 0.86, -flex * 0.9).dy, pt(sd * span, -flex).dx, pt(sd * span, -flex).dy)
          ..lineTo(pt(sd * (span + 0.2), -flex + 0.26).dx, pt(sd * (span + 0.2), -flex + 0.26).dy);
      }
      canvas.drawPath(limb, Paint()..color = c..style = PaintingStyle.stroke..strokeWidth = max(1.4, u * w)..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
    }
    final string = Paint()..color = const Color(0xFFF4F4F1)..strokeWidth = max(1.0, u * 0.07);
    for (final sd in [-1.0, 1.0]) {
      // Ok çıktıktan sonra kiriş titrer
      final loose = active && sim.flight != null ? sin(sim.time * 60) * (1 - sim.flight!) * 0.12 : 0.0;
      canvas.drawLine(pt(sd * span, -flex), active && sim.flight == null ? nock : pt(0, -flex + loose), string);
    }
    // Kabza, nişangâh ve denge çubuğu
    canvas.drawLine(pt(0, 0.1), pt(0, 1.35), Paint()..color = const Color(0xFF14151A)..strokeWidth = max(1.4, u * 0.13));
    canvas.drawCircle(pt(0, 1.4), u * 0.16, Paint()..color = const Color(0xFFB9C0CA));
    canvas.drawLine(pt(-0.48, 0.1), pt(0.48, 0.1), Paint()..color = const Color(0xFF14151A)..strokeWidth = u * 0.46..strokeCap = StrokeCap.round);
    canvas.drawLine(pt(-0.42, 0.12), pt(0.42, 0.12), Paint()..color = const Color(0xFFB9C0CA)..strokeWidth = u * 0.26..strokeCap = StrokeCap.round);
    canvas.drawCircle(pt(k * 0.62, 0.42), u * 0.15, Paint()..color = const Color(0xFFFF7A1A)..style = PaintingStyle.stroke..strokeWidth = max(1.0, u * 0.08));
    if (active && sim.flight == null) {
      final tip = grip + d * u * 1.0;
      _arrow(canvas, nock, tip, u, team);
      // Tam gerginlikte uç parlar
      if (sim.draw >= 0.75 && sim.draw <= 0.97) canvas.drawCircle(tip, u * (0.35 + 0.1 * sin(sim.time * 14)), Paint()..color = const Color(0x88FFE15A));
    }
    canvas.drawCircle(grip, u * 0.21, Paint()..color = skin);
    canvas.drawCircle(active && sim.flight == null ? nock : pt(0, -flex - 0.1), u * 0.2, Paint()..color = skin);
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
      final col = a.team == 0 ? c0 : c1;
      if (sport == AimSport.archery) {
        // Arkadan görünen ok: üç tüy, ortada gez
        canvas.drawCircle(p + const Offset(1.5, 2), 4, Paint()..color = const Color(0x55000000));
        for (var i = 0; i < 3; i++) {
          final q = p + Offset(cos(-pi / 2 + i * 2 * pi / 3), sin(-pi / 2 + i * 2 * pi / 3)) * 6.5;
          canvas.drawLine(p, q, Paint()..color = const Color(0xFF0B0A0E)..strokeWidth = 4..strokeCap = StrokeCap.round);
          canvas.drawLine(p, q, Paint()..color = i == 0 ? Colors.white : col..strokeWidth = 2.2..strokeCap = StrokeCap.round);
        }
        canvas.drawCircle(p, 2, Paint()..color = const Color(0xFFFF7A1A));
      } else {
        canvas.drawCircle(p, 4.6, Paint()..color = const Color(0xFF0B0A0E));
        canvas.drawCircle(p, 3.4, Paint()..color = col);
        canvas.drawCircle(p - const Offset(1, 1), 1.1, Paint()..color = const Color(0xAAFFFFFF));
      }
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
    // Camın parlaması ve kenar kararması
    canvas.drawCircle(c, R, Paint()..shader = const RadialGradient(colors: [Color(0x00000000), Color(0x00000000), Color(0x66000000)], stops: [0, 0.78, 1]).createShader(Rect.fromCircle(center: c, radius: R)));
    canvas.drawArc(Rect.fromCircle(center: c, radius: R * 0.86), pi * 1.08, pi * 0.3, false, Paint()..color = const Color(0x55FFFFFF)..style = PaintingStyle.stroke..strokeWidth = 5..strokeCap = StrokeCap.round);
    canvas.restore();
    canvas.drawCircle(c, R, Paint()..color = const Color(0xFF0B0A0E)..style = PaintingStyle.stroke..strokeWidth = 6);
    canvas.drawCircle(c, R - 1, Paint()..color = const Color(0xFFB9C0CA)..style = PaintingStyle.stroke..strokeWidth = 1.6);
    for (var i = 0; i < 24; i++) {
      final d = Offset(cos(i * pi / 12), sin(i * pi / 12));
      canvas.drawLine(c + d * (R - 3), c + d * (R - (i % 6 == 0 ? 10 : 6)), Paint()..color = const Color(0xAAFFFFFF)..strokeWidth = 1.4);
    }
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

/// Test: çevrimiçi maç. Host maçı yönetir, misafir girdisini yollar ve
/// hostun durumunu ters bakışla uygular. (hostun skoru, misafirin skoru, ok sayısı)
@visibleForTesting
((int, int), (int, int), int) debugArcheryOnline(MatchTeam hostTeam, MatchTeam guestTeam, {int seed = 1}) {
  final host = _ArcSim(hostTeam, guestTeam, seed: seed)..remote = true;
  final guest = _ArcSim(guestTeam, hostTeam, seed: seed + 99)..flip = 1;
  var guard = 0;
  while (!host.over && guard++ < 200000) {
    final ready = host.flight == null && host.wait <= 0 && host.intro <= 0;
    // Host kendi sırasında çeker ve bırakır.
    if (ready && host.turn == 0) {
      if (!host.drawing) host.press();
      if (host.draw >= 0.85) host.release();
    }
    // Misafir kendi sırasında (kendi ekranında turn == 0) yayı basılı tutar.
    guest.apply(host.snapshot());
    final guestTurn = guest.turn == 0 && guest.flight == null && guest.wait <= 0;
    host.rDrawing = guestTurn && !(host.drawing && host.draw >= 0.85);
    host.step(1 / 120, Offset.zero);
  }
  guest.apply(host.snapshot());
  return (host.totals, guest.totals, host.arrows.length);
}
