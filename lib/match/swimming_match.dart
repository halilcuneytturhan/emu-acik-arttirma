import 'dart:async';
import 'dart:math';
import 'game_ticker.dart';
import 'combat_pick.dart' show pickOrPlay;

import 'package:flutter/material.dart';
import '../l10n/lang.dart';

import 'tournament_screen.dart' show trUpper;

import '../widgets/game_tutorial.dart' show PixelCard, PixelButton, PixelCloseButton;

import '../widgets/pixel_text.dart';
import 'package:flutter/services.dart';

import '../app/fonts.dart';
import '../core/models.dart';
import '../online/match_link.dart';
import '../online/online_verdict.dart';
import '../widgets/game_orb.dart';
import '../widgets/sprites.dart';
import 'football_match.dart' show MatchTeam, shortName;
import 'landscape.dart';
import 'match_audio.dart';
import 'player_look.dart';
import 'creatures.dart';
import 'athlete3d.dart';
import 'figure3d.dart';
import 'kit.dart';
import 'models3d.dart';
import 'venue3d.dart';
import 'sideline3d.dart';
import 'view3d.dart';
import 'venue.dart';
import 'match_pause.dart';

/// Yüzme yarışı: futbol stadının içinde 8 kulvarlı olimpik havuz (50 m).
/// Her takımın en güçlü 4 yüzücüsü 100 metre (gidiş-dönüş) yüzer. SOL / SAĞ
/// sırayla kulaç; oksijen biterse yavaşlarsın, NEFES al; duvara gelince
/// zamanında DÖNÜŞ yap. Sıralamaya göre puan: 10-8-6-5-4-3-2-1.
Future<(int, int)?> showSwimmingMatch(
  BuildContext context, {
  required Category category,
  required MatchTeam me,
  required MatchTeam rival,
  String? tournament,
  bool rowing = false,
  MatchLink? link,
}) => Navigator.of(context).push<(int, int)?>(
  MaterialPageRoute(builder: (_) => link != null ? PausableMatch(link: link, child: SwimmingMatchScreen(me: me, rival: rival, tournament: tournament, sea: category.id == 'sea_rulers', rowing: rowing, link: link)) : pickOrPlay(me: me, rival: rival, tournament: tournament, title: category.id == 'sea_rulers' ? L('YÜZÜCÜNÜ SEÇ') : L('SPORCUNU SEÇ'), question: L('Bu yarışta hangisini sen yöneteceksin?'), play: (a, b) => PausableMatch(child: SwimmingMatchScreen(me: a, rival: b, tournament: tournament, sea: category.id == 'sea_rulers', rowing: rowing)))),
);

bool isSwimmingCategory(Category c) => c.id == 'swimming_stars' || c.id == 'sea_rulers';

bool _sea = false;

/// Kürek/kano: yüzücü yerine tekne çizilir.
bool _row = false;
String _snm(String n) => _sea ? n.replaceAll(RegExp(r'\s*\(.*?\)'), '') : shortName(n);

/// Stil: en güçlü yüzücünün branşına göre.
enum SwimStroke {
  free('100 M SERBEST'),
  breast('100 M KURBAĞALAMA'),
  back('100 M SIRTÜSTÜ'),
  fly('100 M KELEBEK');

  const SwimStroke(this.title);
  final String title;

  static SwimStroke of(Item? it) {
    final d = '${it?.description ?? ''} ${it?.hint ?? ''}'.toLowerCase();
    if (d.contains('kurbağa')) return breast;
    if (d.contains('sırtüstü') || d.contains('sirtustu')) return back;
    if (d.contains('kelebek')) return fly;
    return free;
  }
}

// Havuz (metre; futbol sahası 40 x 60 içinde). Kulvarlar dikey, start altta.
const _lanes = 8;
const _lw = 4.2;
const _poolL = 50.0;
const _px = 20.0 - _lanes * _lw / 2, _py = 5.0; // havuz sol üst
const _race = 100.0;
const _points = [10, 8, 6, 5, 4, 3, 2, 1];

class _S {
  _S(this.team, this.item, this.lane)
    : hiz = _score(item, 0),
      day = _score(item, 1),
      tek = _score(item, 2);
  final int team, lane;
  final Item? item;
  final double hiz, day, tek;
  bool human = false;

  /// Çevrimiçi host: bu yüzücüyü misafir yönetir (bot değil).
  bool remote = false;
  double d = 0, v = 0, oxygen = 1, factor = 0, breathe = 0, stroke = 0, push = 0, turnSlow = 0;
  bool turned = false;
  double? finish;
  double aiBias = 0;

  static double _score(Item? it, int i) {
    if (it == null) return 5;
    final v = it.scores.values.toList();
    return (i < v.length ? v[i] : 5).toDouble();
  }

  double get vmax => 2.4 + hiz * 0.1; // yarış ≈ 30 sn
  String get name => item?.name ?? '';

  /// Havuzdaki y (metre): 0-50 yukarı, 50-100 aşağı.
  double get y => d <= _poolL ? _poolL - d : d - _poolL;
  bool get goingUp => d <= _poolL;
}

class _WSim {
  /// 3 boyutlu görünümün kamerası.
  final rig = CamRig();
  _WSim(MatchTeam a, MatchTeam b, {int seed = 7}) : rng = Random(seed) {
    List<Item?> top4(MatchTeam t) {
      final list = t.items.whereType<Item>().toList()
        ..sort((x, y) => y.scores.values.fold<int>(0, (p, q) => p + q).compareTo(x.scores.values.fold<int>(0, (p, q) => p + q)));
      // Seçilen sporcu öne: oyuncunun kendisi o olur.
      if (t.lead != null && list.remove(t.lead)) list.insert(0, t.lead!);
      return [for (var i = 0; i < 4; i++) i < list.length ? list[i] : null];
    }

    final ta = top4(a), tb = top4(b);
    style = SwimStroke.of(ta.first);
    const mine = [3, 1, 5, 7], theirs = [4, 2, 6, 0];
    for (var i = 0; i < 4; i++) {
      swimmers.add(_S(0, ta[i], mine[i])..human = i == 0);
      swimmers.add(_S(1, tb[i], theirs[i]));
    }
    for (final s in swimmers) {
      s.aiBias = (rng.nextDouble() - 0.5) * 0.06;
    }
  }

  final Random rng;
  late final SwimStroke style;
  final swimmers = <_S>[];
  double time = 0, intro = 2.4, countdown = 2.6, banner = 0, raceTime = 0;
  String? bannerText;
  bool started = false, _done = false;
  double _endWait = 0, _sinceTap = 9;
  int _lastArm = -1;
  final events = <String>[];

  bool get over => _done;
  _S get me => swimmers.firstWhere((s) => s.human);

  /// Duvara yakın mı (dönüş zamanı)?
  bool get nearWall => !me.turned && me.d > _poolL - 3.2 && me.d < _poolL;

  void _say(String s, [double t = 1.2]) {
    bannerText = s;
    banner = t;
  }

  List<_S> standings() => [...swimmers]..sort((a, b) {
    if (a.finish != null && b.finish != null) return a.finish!.compareTo(b.finish!);
    if (a.finish != null) return -1;
    if (b.finish != null) return 1;
    return b.d.compareTo(a.d);
  });

  int position(_S s) => standings().indexOf(s) + 1;

  (int, int) teamPoints() {
    final st = standings();
    var a = 0, b = 0;
    for (var i = 0; i < st.length; i++) {
      if (st[i].team == 0) {
        a += _points[i];
      } else {
        b += _points[i];
      }
    }
    return (a, b);
  }

  void tap(int arm) {
    if (!started || me.finish != null) return;
    if (arm == _lastArm && _sinceTap < 0.09) return; // parmak sekmesi: ceza yok
    if (arm == _lastArm && _sinceTap < 1.2) {
      me.factor *= 0.7; // ritim bozuldu
      events.add('miss');
    } else {
      final inst = (1 / max(0.08, _sinceTap)).clamp(0.0, 10.0);
      me.factor = me.factor * 0.55 + (inst / 5.5) * 0.45;
      events.add('stroke');
    }
    _lastArm = arm;
    _sinceTap = 0;
  }

  /// Orta tuş: duvarda DÖNÜŞ, yoksa NEFES.
  void action() => _actionFor(me);

  /// Çevrimiçi host: misafirin yüzücüsü (dönüş / nefes).
  void remoteAction() {
    for (final s in swimmers.where((s) => s.remote)) {
      _actionFor(s);
    }
  }

  /// Çevrimiçi host: misafirin ritmi.
  double rFactor = 0;

  /// Çevrimiçi misafir: hesaplama yok, yalnız ritim sayacı akar.
  void guestTick(double dt) {
    _sinceTap += dt;
    if (_sinceTap > 0.35) me.factor = max(0, me.factor - dt * 2.0);
  }

  bool _nearWall(_S m) => !m.turned && m.d > _poolL - 3.2 && m.d < _poolL;

  void _actionFor(_S m) {
    if (!started || m.finish != null) return;
    if (_nearWall(m)) {
      _turn(m, quality: 1 - ((_poolL - m.d) - 0.8).abs() / 2.4);
    } else if (m.breathe <= 0) {
      m.breathe = 0.45;
      events.add('breath');
    }
  }

  void _turn(_S s, {required double quality}) {
    if (s.turned) return;
    s.turned = true;
    final q = quality.clamp(0.0, 1.0);
    s.d = max(s.d, _poolL);
    s.push = 0.6 + q * 0.9; // duvardan itiş
    s.turnSlow = 0;
    if (s.human) {
      events.add(q > 0.6 ? 'turn_good' : 'turn');
      if (q > 0.75) _say('SÜPER DÖNÜŞ!', 0.8);
    }
  }

  void step(double dt) {
    time += dt;
    banner = max(0, banner - dt);
    if (_done) return;
    if (intro > 0) {
      intro -= dt;
      if (intro <= 0) _say('YERLERİNİZE', 1.0);
      return;
    }
    if (!started) {
      final before = countdown;
      countdown -= dt;
      if (before > 1.3 && countdown <= 1.3) _say('HAZIR', 1.0);
      if (countdown <= 0) {
        started = true;
        events.add('start');
        _say('BAŞLA!', 0.8);
        for (final s in swimmers) {
          s.v = 2.6 + s.tek * 0.08; // atlayış
          s.d = 1.5;
        }
      }
      return;
    }
    raceTime += dt;
    _sinceTap += dt;
    for (final s in swimmers) {
      if (s.finish != null) {
        s.v *= pow(0.2, dt).toDouble();
        continue;
      }
      s.breathe = max(0, s.breathe - dt);
      s.push = max(0, s.push - dt);
      if (s.human || s.remote) {
        if (s.human && _sinceTap > 0.35) s.factor = max(0, s.factor - dt * 2.0);
        if (s.remote) s.factor = rFactor;
        if (!s.turned && s.d >= _poolL) {
          // dönüşü kaçırdı: duvarda yavaş dönüş
          _turn(s, quality: 0);
          s.turnSlow = 0.5;
          if (s.human) {
            events.add('turn_bad');
            _say('GEÇ DÖNDÜN', 0.7);
          }
        }
      } else {
        _ai(s, dt);
      }
      // Oksijen: hızlı kulaç tüketir, nefes doldurur (sırtüstünde daha rahat)
      final f = s.factor.clamp(0.0, 1.08);
      final use = (0.05 + f * 0.09) * (style == SwimStroke.back ? 0.5 : 1) * (1.2 - s.day * 0.03);
      s.oxygen = (s.oxygen - use * dt + (s.breathe > 0 ? 1.6 * dt : 0)).clamp(0.0, 1.0);
      final out = s.oxygen <= 0.02 ? 0.55 : 1.0;
      var target = s.vmax * f * out * (s.breathe > 0 ? 0.75 : 1);
      if (s.push > 0) target += s.push * 1.1;
      if (s.turnSlow > 0) {
        s.turnSlow -= dt;
        target *= 0.2;
      }
      final acc = target > s.v ? 1.4 + s.tek * 0.05 : 2.5;
      s.v += (target - s.v).clamp(-acc * dt, acc * dt);
      s.d += s.v * dt;
      s.stroke += s.v * dt;
      if (s.d >= _race) {
        s.finish = raceTime;
        s.d = _race;
        final pos = swimmers.where((x) => x.finish != null).length;
        if (s.human) {
          events.add(pos <= 3 ? 'podium' : 'finish');
          _say(pos == 1 ? L('BİRİNCİ!') : '$pos. SIRADA BİTİRDİN', 1.8);
        } else {
          events.add('touch');
        }
      }
    }
    if (swimmers.every((s) => s.finish != null) || (me.finish != null && raceTime - me.finish! > 6)) {
      for (final s in swimmers.where((s) => s.finish == null)) {
        s.finish = raceTime + (_race - s.d) / max(0.5, s.v);
      }
      _endWait += dt;
      if (_endWait > 1.4) {
        _done = true;
        events.add('end');
      }
    }
  }

  /// Host → misafir: yarışın tüm durumu.
  Map<String, dynamic> snapshot() => {
    't': time,
    'in': intro,
    'cd': countdown,
    'bn': banner,
    'bt': bannerText,
    'st': started,
    'dn': _done,
    'rt': raceTime,
    'sw': [
      for (final x in swimmers)
        [x.d, x.v, x.oxygen, x.factor, x.breathe, x.stroke, x.push, x.turnSlow, x.turned ? 1 : 0, x.finish ?? -1],
    ],
  };

  /// Misafir: hostun durumunu uygular (kendi ritmi yerelde kalır).
  void apply(Map<String, dynamic> m) {
    final wasStarted = started, wasDone = _done, wasTurned = me.turned;
    final myFinish = me.finish;
    time = (m['t'] as num).toDouble();
    intro = (m['in'] as num).toDouble();
    countdown = (m['cd'] as num).toDouble();
    banner = (m['bn'] as num).toDouble();
    bannerText = m['bt'] as String?;
    started = m['st'] == true;
    _done = m['dn'] == true;
    raceTime = (m['rt'] as num).toDouble();
    final sw = m['sw'] as List;
    for (var i = 0; i < swimmers.length && i < sw.length; i++) {
      final s = swimmers[i], x = (sw[i] as List).cast<num>();
      s.d = x[0].toDouble();
      s.v = x[1].toDouble();
      s.oxygen = x[2].toDouble();
      if (!s.human) s.factor = x[3].toDouble();
      s.breathe = x[4].toDouble();
      s.stroke = x[5].toDouble();
      s.push = x[6].toDouble();
      s.turnSlow = x[7].toDouble();
      s.turned = x[8] == 1;
      s.finish = x[9] < 0 ? null : x[9].toDouble();
    }
    if (started && !wasStarted) events.add('start');
    if (_done && !wasDone) events.add('end');
    if (me.turned && !wasTurned) events.add('turn');
    if (myFinish == null && me.finish != null) {
      final pos = swimmers.where((x) => x.finish != null && x.finish! <= me.finish!).length;
      events.add(pos <= 3 ? 'podium' : 'finish');
      _say(pos == 1 ? L('BİRİNCİ!') : '$pos. SIRADA BİTİRDİN', 1.8);
    }
  }

  void _ai(_S s, double dt) {
    final gap = me.d - s.d;
    final rubber = gap > 5 ? 0.05 : (gap < -6 ? -0.04 : 0.0);
    var f = 0.86 + s.aiBias + rubber + s.tek * 0.004;
    if (s.d > _race * 0.75) f += 0.1;
    s.factor += (f - s.factor) * min(1, dt * 3);
    if (s.oxygen < 0.3 + s.tek * 0.01 && s.breathe <= 0) s.breathe = 0.45;
    if (!s.turned && s.d >= _poolL - 0.9 + rng.nextDouble() * 0.2) {
      final q = 0.35 + s.tek * 0.05 + (rng.nextDouble() - 0.5) * 0.4;
      _turn(s, quality: q);
    }
  }
}

// ======================================================================= ekran

class SwimmingMatchScreen extends StatefulWidget {
  const SwimmingMatchScreen({super.key, required this.me, required this.rival, this.tournament, this.sea = false, this.rowing = false, this.link});
  final MatchTeam me, rival;
  final bool sea, rowing;
  final String? tournament;

  /// Çevrimiçi: iki telefon aynı yarışı görür. Yarışı host (küçük koltuk)
  /// yönetir; misafir yalnız ritmini ve dönüş/nefes basışlarını yollar.
  final MatchLink? link;

  @override
  State<SwimmingMatchScreen> createState() => _SwimmingMatchScreenState();
}

class _SwimmingMatchScreenState extends State<SwimmingMatchScreen> with SingleTickerProviderStateMixin {
  late final _WSim sim = (() {
    _sea = widget.sea;
    _row = widget.rowing;
    return _WSim(_guestView ? widget.rival : widget.me, _guestView ? widget.me : widget.rival);
  })();

  /// Misafir: yarış hostun sırasıyla kurulur (0 = host), görünüm buna göre çevrilir.
  bool get _guestView => widget.link != null && !widget.link!.host;
  late final GameTicker _loop = GameTicker(_tick);
  final _audio = MatchAudio();
  Duration _last = Duration.zero;

  // ------------------------------------------------------------ çevrimiçi
  bool _offline = false;

  /// Çevrimiçi maç erken bitti: 'disconnect' ya da 'noshow'.
  String? _cut;
  MatchLink? get _link => _offline ? null : widget.link;
  bool get _guest => _link != null && !_link!.host;
  int _acts = 0, _seenActs = 0;
  Timer? _net;

  Color _col(int team) => (team == 0) != _guestView ? widget.me.color : widget.rival.color;

  /// Benim puanım önce.
  (int, int) _myPoints() {
    final (a, b) = sim.teamPoints();
    return _guestView ? (b, a) : (a, b);
  }

  void _openLink() {
    final l = widget.link!;
    if (l.host) {
      sim.swimmers[1].remote = true;
    } else {
      sim.swimmers[0].human = false;
      sim.swimmers[1].human = true;
    }
    l.onChange = () {
      if (mounted) setState(() {});
    };
    l.onState = l.host
        ? null
        : (st) {
            if (!_offline && mounted) sim.apply(st);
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
        l.sendInput({'f': sim.me.factor, 'a': _acts});
      }
    });
  }

  void _act() {
    if (_guest) {
      if (sim.started) _acts++;
      return;
    }
    sim.action();
  }

  @override
  void initState() {
    super.initState();
    allowLandscape();
    if (widget.link != null) _openLink();
    _loop.start();
    _audio.start();
  }

  @override
  void dispose() {
    portraitOnly();
    _net?.cancel();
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
      final inp = l.input;
      sim.rFactor = ((inp['f'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.08);
      final a = (inp['a'] as num?)?.toInt() ?? 0;
      while (_seenActs < a) {
        _seenActs++;
        sim.remoteAction();
      }
    }
    if (_guest) {
      // Misafir hesaplamaz: yarışı hosttan alır, yalnız ritmi yerelde akar.
      sim.guestTick(dt);
    } else {
      var left = dt;
      while (left > 0) {
        final s = min(1 / 120, left);
        sim.step(s);
        left -= s;
      }
    }
    for (final e in sim.events) {
      switch (e) {
        case 'start':
          _audio.play('buzzer', volume: 0.6);
          _audio.play('splash', volume: 1);
          HapticFeedback.mediumImpact();
        case 'stroke':
          _audio.play('stroke', volume: 0.5);
          HapticFeedback.selectionClick();
        case 'miss':
          _audio.play('stroke', volume: 0.2);
        case 'breath':
          _audio.play('stroke', volume: 0.3);
        case 'turn_good':
          _audio.play('splash', volume: 0.6);
          _audio.play('ooh', volume: 0.3);
        case 'turn' || 'turn_bad':
          _audio.play('splash', volume: 0.4);
        case 'podium':
          _audio.play('goal', volume: 0.9);
          HapticFeedback.heavyImpact();
        case 'finish':
          _audio.play('applause', volume: 0.6);
        case 'end':
          _audio.play('applause', volume: 0.8);
      }
    }
    sim.events.clear();
    final close = sim.me.finish == null && sim.me.d > _race * 0.7;
    _audio.intensity(close ? 0.9 : (sim.started ? 0.5 : 0.25));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final wall = sim.nearWall;
    return Scaffold(
      backgroundColor: const Color(0xFF0E1620),
      body: Stack(
        children: [
          Positioned.fill(child: sportCanvas(context, (_) => _PoolPainter(sim, _col(0), _col(1)), 0)),
          scoreboardAt(context, _scoreboard()),
          nameStripAt(context, _nameStrip()),
          Positioned(
            top: pad.top + 12,
            left: pad.left + 12,
            child: PixelCloseButton(onTap: () => Navigator.pop(context)),
          ),
          if (sim.banner > 0 && sim.bannerText != null)
            Positioned(
              top: pad.top + (isLand(context) ? 74 : 150),
              left: 0,
              right: 0,
              child: Center(
                child: Opacity(
                  opacity: sim.banner.clamp(0.0, 1.0),
                  child: Text(
                    L(sim.bannerText!),
                    style: TextStyle(fontFamily: pixelFont, 
                      fontSize: 25,
                      color: const Color(0xFFFFE15A),
                      shadows: const [Shadow(color: Color(0xFF2A1A04), offset: Offset(3, 3))],
                    ),
                  ),
                ),
              ),
            ),
          // Anahtar şart: yazı çıkıp kaybolunca kontroller yeniden kurulup basılı parmak kopmasın.
          Positioned(
            key: const ValueKey('controls'),
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: (isLand(context) ? 236 : 200) + pad.bottom,
              padding: EdgeInsets.fromLTRB(18, 10, 18, 12 + pad.bottom),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: orbRow(
                  context,
                  GameOrb(label: L('SOL'), sprite: 'fish', size: 104, ramp: rampBlue, onDown: () => sim.tap(0)),
                  GameOrb(
                      label: wall ? L('DÖNÜŞ') : 'NEFES',
                      sprite: wall ? 'bolt' : 'cloud',
                      size: 74,
                      ramp: wall ? rampOrange : rampGreen,
                      charge: wall ? null : sim.me.oxygen,
                      sweet: wall,
                      onDown: _act,
                    ),
                  GameOrb(label: L('SAĞ'), sprite: 'fish', size: 104, ramp: rampRed, onDown: () => sim.tap(1)),
                ),
              ),
            ),
          ),
          if (_link != null && !_link!.started) Positioned.fill(child: _waitView()),
          if (sim.intro > 0 && (_link == null || _link!.started)) Positioned.fill(child: _introView()),
          if (sim.over) Positioned.fill(child: HidePause(child: _endView())),
          if (widget.link != null && (_cut != null || sim.over))
            Positioned.fill(
              child: Builder(builder: (_) {
                final (a, b) = _myPoints();
                return OnlineVerdict(link: widget.link!, mine: _cut == 'noshow' ? 1 : a, theirs: _cut == 'noshow' ? 0 : b, reason: _cut ?? 'final');
              }),
            ),
        ],
      ),
    );
  }

  Widget _scoreboard() {
    final m = sim.me;
    final left = max(0, (_race - m.d).round());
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
          Container(width: 4, height: 30, color: widget.me.color),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_snm(m.name).toUpperCase(), style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFFFFE15A))),
              const SizedBox(height: 3),
              Container(
                width: 90,
                height: 5,
                decoration: BoxDecoration(color: const Color(0xFF2A2A30), borderRadius: BorderRadius.circular(2)),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: m.oxygen.clamp(0.0, 1.0),
                  child: Container(color: Color.lerp(const Color(0xFFE53935), const Color(0xFF5FC8F0), m.oxygen)),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('P${sim.position(m)}', style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900, fontSize: 24, color: Color(0xFF5FC8F0))),
              Text(_sea ? L('AÇIK DENİZ') : (_row ? L('KÜREK') : sim.style.title), style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 8, fontWeight: FontWeight.w800, color: Colors.white54)),
            ],
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$left m', style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 16, fontWeight: FontWeight.w900)),
              Text(sim.raceTime.toStringAsFixed(1), style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white54)),
            ],
          ),
        ],
      ),
    );
  }

  /// Futboldaki gibi isimler üstte: canlı sıralama.
  Widget _nameStrip() {
    final st = sim.standings();
    Widget chip(int i) {
      final r = st[i];
      return Container(
        margin: const EdgeInsets.all(1.5),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: r.human ? const Color(0xFF3A3010) : const Color(0xCC111418),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: r.human ? const Color(0xFFFFE15A) : const Color(0x22FFFFFF)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${i + 1}', style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 9, fontWeight: FontWeight.w900, color: Colors.white54, height: 1)),
            const SizedBox(width: 3),
            Container(width: 3, height: 9, color: _col(r.team)),
            const SizedBox(width: 3),
            Text(
              _snm(r.name),
              style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 9, fontWeight: FontWeight.w800, height: 1, color: r.human ? const Color(0xFFFFE15A) : Colors.white),
            ),
          ],
        ),
      );
    }

    return Wrap(alignment: WrapAlignment.center, children: [for (var i = 0; i < st.length; i++) chip(i)]);
  }

  Widget _introView() => Container(
    color: const Color(0xAA000000),
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(L('YÜZME'), style: TextStyle(fontFamily: pixelFont, fontSize: 27, letterSpacing: 4, color: Color(0xFF5FC8F0))),
        const SizedBox(height: 6),
        Text(_sea ? L('AÇIK DENİZ') : (_row ? L('KÜREK') : sim.style.title), style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 18, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(L('Takımların en güçlü 4 yüzücüsü havuzda'), style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 12, color: Colors.white54, fontWeight: FontWeight.w700)),
        const SizedBox(height: 18),
        const Text(
          'SOL ve SAĞ ile sırayla kulaç at: hızlı ve ritmik = hızlı\nOksijen biterse yavaşlarsın, NEFES al\nDuvara gelince zamanında DÖNÜŞ yap',
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 13.5, height: 1.5, color: Colors.white70, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );

  Widget _waitView() => ColoredBox(
    color: const Color(0xDD0E1620),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFF7FD3FF))),
          const SizedBox(height: 16),
          Text(
            _link?.connected == false ? L('Bağlanılıyor…') : 'Rakip bekleniyor… ${_link?.waitLeft ?? 0} sn',
            style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
          ),
          const SizedBox(height: 6),
          Text(L('Aynı yarışta yüzeceksiniz'), style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 13, color: Colors.white70)),
        ],
      ),
    ),
  );

  Widget _endView() {
    final (a, b) = _myPoints();
    final win = a > b;
    final st = sim.standings();
    return Container(
      color: const Color(0xDD000000),
      alignment: Alignment.center,
      child: PixelCard(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            win ? L('KAZANDIN!') : L('KAYBETTİN'),
            style: TextStyle(fontFamily: pixelFont, fontSize: 27, color: win ? const Color(0xFFFFE15A) : Colors.white),
          ),
          Text('$a - $b puan', style: TextStyle(fontFamily: pixelFont, fontSize: 22, )),
          const SizedBox(height: 12),
          for (var i = 0; i < st.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1.5),
              child: SizedBox(
                width: 270,
                child: Row(
                  children: [
                    SizedBox(width: 26, child: Text('${i + 1}.', style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900, color: Colors.white70))),
                    Container(width: 8, height: 16, color: _col(st[i].team)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _snm(st[i].name),
                        style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w800, color: st[i].human ? const Color(0xFFFFE15A) : Colors.white),
                      ),
                    ),
                    Text(st[i].finish!.toStringAsFixed(2), style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w700, color: Colors.white54)),
                    SizedBox(width: 36, child: Text('+${_points[i]}', textAlign: TextAlign.right, style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900, color: Colors.white70))),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 18),
          PixelButton(width: 240, label: trUpper(widget.tournament != null ? L('Devam') : L('Bitir')), onTap: () => Navigator.pop(context, (a, b))),
        ],
      )),
    );
  }
}

// ======================================================================= havuz

class _PoolPainter extends CustomPainter {
  _PoolPainter(this.sim, this.c0, this.c1);
  final _WSim sim;
  final Color c0, c1;

  /// Havuz başı, su, dip çizgileri ve kulvar halatları (3 boyutta yere serilir).
  void _ground(Canvas canvas, double s, Offset Function(Offset) w) {
    // Havuz başı karo deseni
    final tile = Paint()
      ..color = const Color(0x18000000)
      ..strokeWidth = 1;
    for (var x = 0.0; x <= 40; x += 2) {
      canvas.drawLine(w(Offset(x, 0)), w(Offset(x, 60)), tile);
    }
    for (var y = 0.0; y <= 60; y += 2) {
      canvas.drawLine(w(Offset(0, y)), w(Offset(40, y)), tile);
    }
    final pool = Rect.fromPoints(w(const Offset(_px, _py)), w(const Offset(_px + _lanes * _lw, _py + _poolL)));
    canvas.drawRect(pool.inflate(s * 0.5), Paint()..color = Colors.white);
    canvas.drawRect(
      pool,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: _sea ? const [Color(0xFF0B3E6E), Color(0xFF13679A), Color(0xFF0B3E6E)] : const [Color(0xFF1D8FD0), Color(0xFF1D8FD0)],
        ).createShader(pool),
    );
    // Su ışıltısı (hareketli)
    canvas.save();
    canvas.clipRect(pool);
    final shine = Paint()..color = const Color(0x22FFFFFF);
    if (_sea) {
      // Dalgalar ve yosunlu kayalar
      final wave = Paint()
        ..color = const Color(0x40FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      for (var k = 0; k < 26; k++) {
        final y = pool.top + (k / 26) * pool.height;
        final path = Path()..moveTo(pool.left, y);
        for (var x = pool.left; x <= pool.right; x += 6) {
          path.lineTo(x, y + sin(x * 0.05 + sim.time * 1.6 + k) * s * 0.35);
        }
        canvas.drawPath(path, wave);
      }
      for (var i = 0; i < 9; i++) {
        final r = Random(100 + i);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(pool.left + r.nextDouble() * pool.width, pool.top + r.nextDouble() * pool.height), width: s * (2 + r.nextDouble() * 2), height: s * (1.2 + r.nextDouble())),
          Paint()..color = const Color(0x30052238),
        );
      }
    }
    for (var i = 0; i < 70; i++) {
      final r = Random(i);
      final x = pool.left + r.nextDouble() * pool.width;
      final y = pool.top + ((r.nextDouble() * pool.height + sim.time * (8 + r.nextDouble() * 10)) % pool.height);
      canvas.drawOval(Rect.fromCenter(center: Offset(x + sin(sim.time * 2 + i) * 4, y), width: s * (0.8 + r.nextDouble()), height: s * 0.18), shine);
    }
    // Dip çizgileri (T uçlu) ve EMU logosu
    final bottom = Paint()..color = const Color(0xFF14527E);
    for (var l = 0; l < (_sea ? 0 : _lanes); l++) {
      final cx = _px + (l + 0.5) * _lw;
      canvas.drawRect(Rect.fromPoints(w(Offset(cx - 0.12, _py + 2)), w(Offset(cx + 0.12, _py + _poolL - 2))), bottom);
      for (final y in [_py + 2.0, _py + _poolL - 2.0]) {
        canvas.drawRect(Rect.fromPoints(w(Offset(cx - 0.5, y - 0.12)), w(Offset(cx + 0.5, y + 0.12))), bottom);
      }
    }
    _text(canvas, 'EMU', w(const Offset(20, _py + _poolL / 2)), s * 4, const Color(0x22FFFFFF));
    canvas.restore();
    // Kulvar halatları: uçlar kırmızı, orta mavi-beyaz
    for (var l = 1; l < _lanes; l++) {
      final x = _px + l * _lw;
      for (var y = _py + 0.4; y < _py + _poolL; y += 0.8) {
        final end = y < _py + 5 || y > _py + _poolL - 5;
        final col = _sea ? ((y * 0.5).floor().isEven ? const Color(0xFFFF8A1C) : const Color(0xFFFFD84A)) : end ? const Color(0xFFD7262E) : ((y * 1.25).floor().isEven ? const Color(0xFF1F4FD1) : Colors.white);
        canvas.drawCircle(w(Offset(x, y)), s * 0.2, Paint()..color = col);
      }
    }
  }

  // ---------------------------------------------------------------- 3 boyut
  void _paint3d(Canvas canvas, Size size) {
    final land = size.width > size.height;
    Offset pos(_S x) => Offset(_px + (x.lane + 0.5) * _lw, _py + (sim.started ? x.y : _poolL + 1.0));
    final mine = pos(sim.me);
    final cam = sim.rig.broadcast(size, target: mine, span: 33, landSpan: 66, follow: const Offset(0.4, 0.62), pitch: 0.56, lift: land ? 0 : 20);
    paintStadium3d(canvas, size, cam, c0: c0, c1: c1, time: sim.time, surface: const Color(0xFFDCD6C8), excite: sim.banner > 0 && sim.started ? 0.6 : 0.0, crowd: CrowdStyle.pool, stand: const Color(0xFF25384A), indoor: !_sea);
    cam.onGround(canvas, () => _ground(canvas, groundRes, (p) => p * groundRes));
    // Start blokları
    final m = Mesh3D(cam);
    for (var l = 0; l < _lanes; l++) {
      final c = Offset(_px + (l + 0.5) * _lw, _py + _poolL + 1.4);
      m.box(Rect.fromCenter(center: c, width: 2.0, height: 1.6), 0, 1.5, const Color(0xFF2A2F38), top: Colors.white);
    }
    final list = DepthList(cam);
    Sideline3d(canvas, cam, list, time: sim.time, c0: c0, c1: c1, excite: sim.banner > 0 && sim.started).build(_sea ? SideScene.sea : SideScene.pool);
    if (land) m.flush(canvas);
    for (final x in sim.swimmers) {
      final p = pos(x);
      list.add(p, () => _racer3d(canvas, cam, x, p));
    }
    // Sırtüstü bayrakları: havuzun üstünde gerili ip
    for (final y in _sea ? const <double>[] : [_py + 5.0, _py + _poolL - 5.0]) {
      const x0 = _px - 0.8, x1 = _px + _lanes * _lw + 0.8, z = 5.4;
      list.add(Offset(20, y), () {
        for (final x in [x0, x1]) {
          line3d(canvas, cam, Offset(x, y), 0, Offset(x, y), z + 0.3, 0.25, const Color(0xFFC9CED6));
        }
        line3d(canvas, cam, Offset(x0, y), z, Offset(x1, y), z, 0.08, Colors.white);
        for (var i = 0; i < 18; i++) {
          final a = x0 + (x1 - x0) * (i + 0.15) / 18, b = x0 + (x1 - x0) * (i + 0.85) / 18;
          canvas.drawPath(
            Path()..addPolygon([cam.at(Offset(a, y), z), cam.at(Offset(b, y), z), cam.at(Offset((a + b) / 2, y), z - 1.1 + sin(sim.time * 3 + i) * 0.15)], true),
            Paint()..color = i.isEven ? const Color(0xFFD7262E) : Colors.white,
          );
        }
      });
    }
    if (!land) {
      // Bloklar yüzücülerin arkasında kalır (kamera start tarafında)
      m.flush(canvas);
    }
    list.paint();
    for (var l = 0; l < _lanes && !land; l++) {
      final c = Offset(_px + (l + 0.5) * _lw, _py + _poolL + 2.25);
      if (cam.inFront(c)) _text(canvas, '${l + 1}', cam.at(c, 0.75), cam.scaleAt(c) * 1.1, Colors.white);
    }
    paintVignette3d(canvas, size);
  }

  void _racer3d(Canvas canvas, Cam3D cam, _S x, Offset p) {
    final u = cam.scaleAt(p);
    final kit = x.team == 0 ? c0 : c1;
    final dir = Offset(0, !sim.started || x.goingUp ? -1.0 : 1.0);
    final moving = sim.started && x.v > 0.2 && x.finish == null;
    if (_sea) {
      final look = CreatureLook.of(x.item?.name ?? 'yunus');
      cam.decal(canvas, p, () => _wake(canvas, x, dir, moving, kit), z: 0.02);
      paintCreature3d(canvas, cam, p, dir, 0.62 / look.size.clamp(0.7, 1.8), look, x.stroke * 1.6 + x.lane, z: 0.05 + max(0.0, sin(sim.time * 1.4 + x.lane)) * 0.3, shadow: false);
      if (x.human) _marker(canvas, cam.at(p, 3.2), u);
      return;
    }
    if (_row) {
      cam.decal(canvas, p, () => _wake(canvas, x, dir, moving, kit), z: 0.02);
      // Tekne: üst üste katmanlarla hacimli gövde
      for (var i = 0; i < 4; i++) {
        cam.decal(canvas, p, () => _hull(canvas, dir, i == 3 ? kit : Color.lerp(kit, Colors.black, 0.45 - i * 0.1)!, i == 3), z: 0.1 + i * 0.22);
      }
      final sweep = sin(x.stroke * 1.6) * 0.6;
      for (final sd in [-1.0, 1.0]) {
        final lock = p + Offset(sd * 0.5, 0);
        final blade = lock + Offset(sd * 2.0 * cos(sweep), -dir.dy * 2.0 * sin(sweep));
        final lift = max(0.0, cos(x.stroke * 1.6)) * 0.5;
        line3d(canvas, cam, lock, 1.0, blade, 0.1 + lift, 0.16, const Color(0xFFE8E2D0));
        line3d(canvas, cam, Offset.lerp(lock, blade, 0.8)!, 0.2 + lift, blade, 0.1 + lift, 0.45, kit);
      }
      // Kürekçi: sırtı gidiş yönüne dönük oturur, bacaklarıyla iter
      final pull = (1 - sin(x.stroke * 1.6)) / 2;
      final q = Pose()
        ..pz = 0.34
        ..py = 0.1 - 0.3 * pull
        ..lean = 0.42 - 0.75 * pull
        ..feet = [(-0.14, 0.62, 0.3), (0.14, 0.62, 0.3)]
        ..hands = [(-0.2, 0.62 - 0.52 * pull, 0.72), (0.2, 0.62 - 0.52 * pull, 0.72)];
      final a = AthletePainter(canvas, cam, AthleteMotion.of(x).ease(q.build(), 0.6), AthleteLook(name: x.item?.name ?? 'kurek${x.lane}', kit: Kit.plain(kit), sleeveless: true, shorts: const Color(0xFF15161A), socks: Colors.white, bulk: 1.05), p, -dir, 0.6, 2.4)..paint();
      if (x.human) athleteArrow(canvas, a.s[Joint.head] - Offset(0, a.u * 0.44), a.u);
      return;
    }
    final look = AthleteLook(name: x.item?.name ?? 'yuzucu${x.lane}', kit: Kit.plain(kit), bare: true, shorts: kit, helmet: kit, bulk: 1.04);
    final m = AthleteMotion.of(x);
    if (!sim.started) {
      // Blokta: çömelmiş, parmaklar blokun ucunda
      final q = Pose()
        ..pz = 0.74 + 0.02 * sin(sim.time * 2 + x.lane)
        ..py = -0.1
        ..lean = 1.25
        ..feet = [(-0.12, 0.1, 0.07), (0.12, -0.16, 0.07)]
        ..hands = [(-0.17, 0.34, 0.1), (0.17, 0.34, 0.1)];
      final at = p + const Offset(0, 0.4);
      final a = AthletePainter(canvas, cam, m.ease(q.build(), 0.3), look, at, dir, 1.5, 2.45)
        ..ground(1.5)
        ..paint();
      if (x.human) athleteArrow(canvas, a.s[Joint.head] - Offset(0, a.u * 0.44), a.u);
      return;
    }
    if (x.d < 3.2) {
      // Atlayış: bloktan yay çizerek suya
      final e = (x.d / 3.2).clamp(0.0, 1.0);
      final q = Pose()
        ..lean = 0
        ..hands = [(-0.07, 0.05, 2.05), (0.07, 0.05, 2.05)]
        ..feet = [(-0.07, -0.05, 0.05), (0.07, -0.05, 0.05)]
        ..tilt = 1.2 + 0.7 * e
        ..lift = 0.35 * sin(pi * min(1, e * 1.2)) - 0.9 * e;
      AthletePainter(canvas, cam, m.ease(q.build(), 0.5), look, p, dir, 1.5 * (1 - e), 2.45).paint();
      return;
    }
    const k = 2.45;
    final ph = x.stroke * 1.6, st = sim.style, back = st == SwimStroke.back, both = st == SwimStroke.fly || st == SwimStroke.breast;
    final wave = both ? sin(ph) : 0.0, rollS = both ? 0.0 : sin(ph) * 0.35;
    final hands = <V3>[], elbows = <V3>[];
    for (var i = 0; i < 2; i++) {
      final sd = i == 0 ? -1.0 : 1.0, a = both ? ph : ph + i * pi;
      if (!moving) {
        hands.add((sd * 0.5, 0.35, 0.0));
      } else if (st == SwimStroke.breast) {
        final o = (1 - cos(a)) / 2; // öne uzan, yana aç, topla
        hands.add((sd * (0.08 + 0.46 * sin(o * pi)), 0.98 - 0.6 * o, -0.02));
      } else {
        final dirA = back ? -a : a; // sırtüstünde kol geriye döner
        hands.add((sd * (0.22 + 0.2 * max(0.0, sin(dirA))), 0.42 + cos(dirA) * 0.54, 0.05 + sin(dirA) * 0.46));
      }
      elbows.add((sd * 0.9, 0, 0.7));
    }
    final kick = moving ? sin(ph * 3) * 0.12 : 0.0;
    final breath = x.breathe > 0 || st == SwimStroke.breast && wave > 0.2;
    final j = framePose(
      pelvis: (0, -0.4, -0.02 - wave * 0.05),
      chest: (0, 0.04, 0.03 + wave * 0.09),
      head: (0, 0.33, 0.13 + (breath ? 0.09 : 0) + wave * 0.08),
      feet: [(-0.09, -1.22, 0.0 + kick), (0.09, -1.22, 0.0 - kick)],
      hands: hands,
      knee: const [(0, 0, -1), (0, 0, -1)],
      elbow: elbows,
      face: back ? const (0, 0.15, 1) : (breath && !both ? const (0.8, 0.5, 0.15) : const (0, 0.75, 0.25)),
      chestF: back ? const (0, 0, 1) : const (0, 0, -1),
      across: vUnit((1, 0, rollS)),
    );
    final a = AthletePainter(canvas, cam, m.ease(j, 0.6), look, p, dir, 0.1, k);
    cam.decal(canvas, p, () => _wake(canvas, x, dir, moving, kit), z: 0.02);
    a.leg(0);
    a.leg(1);
    a.trunk();
    // Gövdenin üstünden geçen su
    cam.decal(canvas, p - dir * 1.35, () {
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 2.1 * groundRes, height: 4.2 * groundRes), Paint()..color = const Color(0x8C2A97DA));
      if (moving) {
        final f = Paint()..color = const Color(0x99FFFFFF);
        for (var i = 0; i < 6; i++) {
          canvas.drawCircle(Offset(sin(ph * 2 + i * 1.7) * 9, dir.dy * -(20.0 + i * 5)), 4.5 + sin(ph * 3 + i * 2) * 2, f);
        }
      }
    }, z: 0.12);
    final low = [0, 1]..sort((p, q) => a.hand(p).$3.compareTo(a.hand(q).$3));
    a.arm(low[0]);
    a.head();
    a.arm(low[1]);
    // Suya giren elin sıçrattığı damlalar
    for (var i = 0; i < 2 && moving; i++) {
      final h = a.hand(i);
      if (h.$3 > 0.5 || h.$3 < -0.4) continue;
      final o = Offset(h.$1, h.$2);
      for (var n = 0; n < 4; n++) {
        canvas.drawCircle(cam.at(o + Offset(sin(n * 2.1 + ph) * 0.4, cos(n * 1.7) * 0.3), 0.15 + n * 0.12), max(0.8, u * 0.09), Paint()..color = const Color(0xBBFFFFFF));
      }
    }
    if (x.human) athleteArrow(canvas, a.s[Joint.head] - Offset(0, a.u * 0.5), a.u);
  }

  /// Senin yüzücünün üstündeki altın ok.
  void _marker(Canvas canvas, Offset at, double u) => canvas.drawPath(
    Path()..addPolygon([at, at + Offset(-u * 0.5, -u * 0.7), at + Offset(u * 0.5, -u * 0.7)], true),
    Paint()..color = const Color(0xFFFFE15A),
  );

  void _wake(Canvas canvas, _S x, Offset dir, bool moving, Color kit) {
    const s = groundRes;
    for (var i = 1; i <= 7 && moving; i++) {
      canvas.drawCircle(-dir * s * (1.2 + i * 0.6) + Offset(sin(sim.time * 6 + i) * s * 0.3, 0), s * (0.42 - i * 0.04), Paint()..color = Color.fromRGBO(255, 255, 255, 0.5 - i * 0.06));
    }
    canvas.drawCircle(Offset.zero, s * 1.7, Paint()..color = (x.human ? const Color(0xFFFFE15A) : kit).withValues(alpha: 0.6)..style = PaintingStyle.stroke..strokeWidth = 3);
  }

  void _hull(Canvas canvas, Offset dir, Color c, bool top) {
    const s = groundRes, l = s * 3.0;
    Path shape(double w) => Path()
      ..moveTo(0, -l)
      ..quadraticBezierTo(s * w, 0, 0, l)
      ..quadraticBezierTo(-s * w, 0, 0, -l)
      ..close();
    canvas.drawPath(shape(1.5), Paint()..color = c);
    if (top) canvas.drawPath(shape(0.95), Paint()..color = const Color(0xFF3A2A1C));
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
      surface: const Color(0xFFDCD6C8), // havuz başı karo
      excite: sim.banner > 0 && sim.started ? 0.6 : 0.0,
      crowd: CrowdStyle.pool,
      stand: const Color(0xFF16202A),
    );
    Offset w(Offset p) => field.topLeft + p * s;
    _ground(canvas, s, w);
    // Sırtüstü bayrakları (5 m) ve 15 m çizgisi
    for (final y in _sea ? const <double>[] : [_py + 5.0, _py + _poolL - 5.0]) {
      final a = w(Offset(_px - 0.5, y)), b = w(Offset(_px + _lanes * _lw + 0.5, y));
      canvas.drawLine(a, b, Paint()..color = const Color(0x88FFFFFF)..strokeWidth = 1);
      for (var i = 0; i < 16; i++) {
        final p = Offset.lerp(a, b, (i + 0.5) / 16)!;
        canvas.drawPath(
          Path()
            ..moveTo(p.dx - s * 0.5, p.dy)
            ..lineTo(p.dx + s * 0.5, p.dy)
            ..lineTo(p.dx, p.dy + s * 0.6)
            ..close(),
          Paint()..color = i.isEven ? const Color(0xFFD7262E) : Colors.white,
        );
      }
    }
    // Start blokları (altta) ve kulvar numaraları
    for (var l = 0; l < _lanes; l++) {
      final c = w(Offset(_px + (l + 0.5) * _lw, _py + _poolL + 1.0));
      canvas.drawRect(Rect.fromCenter(center: c, width: s * 1.6, height: s * 1.2), Paint()..color = const Color(0xFF2A2F38));
      canvas.drawRect(Rect.fromCenter(center: c - Offset(0, s * 0.3), width: s * 1.4, height: s * 0.4), Paint()..color = Colors.white);
      _text(canvas, '${l + 1}', c + Offset(0, s * 0.25), s * 0.7, Colors.white);
    }
    // Yüzücüler
    for (final x in sim.swimmers) {
      final p = w(Offset(_px + (x.lane + 0.5) * _lw, _py + (sim.started ? x.y : _poolL + 1.0)));
      if (_sea) {
        _creature(canvas, x, p, s);
      } else if (_row) {
        _boat(canvas, x, p, s);
      } else {
        _swimmer(canvas, x, p, s);
      }
    }
  }

  void _text(Canvas c, String t, Offset at, double size, Color col) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: TextStyle(fontFamily: AppFonts.family, fontSize: size, fontWeight: FontWeight.w900, color: col, height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, at - Offset(tp.width / 2, tp.height / 2));
  }

  /// Yukarıdan kürek teknesi: takım renginde ince gövde, kürekçi ve iki kürek; kürek çektikçe kürekler süpürür.
  void _boat(Canvas canvas, _S x, Offset at, double s) {
    final kit = x.team == 0 ? c0 : c1;
    final up = sim.started && x.goingUp || !sim.started;
    final dir = Offset(0, up ? -1.0 : 1.0);
    final L = s * 2.2;
    if (sim.started && x.v > 0.2 && x.finish == null) {
      for (var i = 1; i <= 5; i++) {
        canvas.drawCircle(at - dir * (L + i * s * 0.5), s * (0.3 - i * 0.04), Paint()..color = Color.fromRGBO(255, 255, 255, 0.45 - i * 0.07));
      }
    }
    if (x.human) canvas.drawOval(Rect.fromCenter(center: at, width: s * 2.6, height: L * 2.4), Paint()..color = const Color(0xFFFFE15A)..style = PaintingStyle.stroke..strokeWidth = 2);
    final hull = Path()
      ..moveTo(at.dx, at.dy + dir.dy * L)
      ..quadraticBezierTo(at.dx + s * 0.45, at.dy, at.dx, at.dy - dir.dy * L)
      ..quadraticBezierTo(at.dx - s * 0.45, at.dy, at.dx, at.dy + dir.dy * L)
      ..close();
    canvas.drawPath(hull, Paint()..color = kit);
    canvas.drawPath(hull, Paint()..color = const Color(0xFF0B0A0E)..style = PaintingStyle.stroke..strokeWidth = 1.2);
    final sweep = sin(x.stroke * 1.6) * 0.6;
    for (final sd in [-1.0, 1.0]) {
      final lock = at + Offset(sd * s * 0.3, 0);
      final blade = lock + Offset(sd * s * 1.5 * cos(sweep), -dir.dy * s * 1.5 * sin(sweep) * sd * sd);
      canvas.drawLine(lock, blade, Paint()..color = const Color(0xFFE8E2D0)..strokeWidth = s * 0.12);
      canvas.drawOval(Rect.fromCenter(center: blade, width: s * 0.5, height: s * 0.28), Paint()..color = kit);
    }
    canvas.drawCircle(at, s * 0.36, Paint()..color = Colors.white);
    canvas.drawCircle(at, s * 0.28, Paint()..color = kit);
  }

  void _creature(Canvas canvas, _S x, Offset at, double s) {
    final look = CreatureLook.of(x.item?.name ?? 'yunus');
    final kit = x.team == 0 ? c0 : c1;
    final dir = Offset(0, sim.started && x.goingUp ? -1.0 : 1.0) * (sim.started ? 1 : -1);
    final moving = sim.started && x.v > 0.2 && x.finish == null;
    if (moving) {
      for (var i = 1; i <= 6; i++) {
        final o = at - dir * s * (1.2 + i * 0.6) + Offset(sin(sim.time * 6 + i) * s * 0.3, 0);
        canvas.drawCircle(o, s * (0.34 - i * 0.04), Paint()..color = Color.fromRGBO(255, 255, 255, 0.5 - i * 0.07));
      }
    }
    if (x.human) {
      canvas.drawCircle(at, s * 1.9, Paint()..color = const Color(0xFFFFE15A)..style = PaintingStyle.stroke..strokeWidth = 2);
    }
    canvas.drawCircle(at, s * 1.5, Paint()..color = kit.withValues(alpha: 0.55)..style = PaintingStyle.stroke..strokeWidth = 2.5);
    paintCreature(canvas, at, dir, s * 0.5 / look.size.clamp(0.7, 1.8), look, x.stroke * 1.6 + x.lane, shadow: false);
  }

  void _swimmer(Canvas canvas, _S x, Offset at, double s) {
    final r = s * 1.0;
    final kit = x.team == 0 ? c0 : c1;
    final face = faceFor(x.item?.name ?? 'yuzucu${x.lane}');
    if (!sim.started) {
      // Blok üstünde bekliyor
      if (x.human) {
        canvas.drawCircle(at, r * 1.3, Paint()..color = const Color(0xFFFFE15A)..style = PaintingStyle.stroke..strokeWidth = 2);
      }
      final hs = r * 1.4;
      canvas.save();
      canvas.translate(at.dx - hs / 2, at.dy - hs / 2);
      canvas.scale(hs / 13);
      canvas.drawPicture(face.picture);
      canvas.restore();
      canvas.drawArc(Rect.fromCenter(center: at - Offset(0, hs * 0.18), width: hs * 1.02, height: hs * 0.9), pi, pi, true, Paint()..color = kit);
      return;
    }
    final dir = x.goingUp ? -1.0 : 1.0; // ekranda yön
    final ph = x.stroke * 1.6;
    final moving = x.v > 0.2 && x.finish == null;
    // İz ve köpük
    if (moving) {
      for (var i = 1; i <= 6; i++) {
        final o = at + Offset(sin(ph * 2 + i) * r * 0.3, -dir * r * (0.9 + i * 0.55));
        canvas.drawCircle(o, r * (0.32 - i * 0.04), Paint()..color = Color.fromRGBO(255, 255, 255, 0.55 - i * 0.07));
      }
    }
    if (x.human) {
      canvas.drawOval(Rect.fromCenter(center: at, width: r * 2.6, height: r * 3.6), Paint()..color = const Color(0xFFFFE15A)..style = PaintingStyle.stroke..strokeWidth = 2);
    }
    _swimBody(canvas, x, at, s, dir, moving, foam: false);
    _swimHead(canvas, x, at + Offset(0, dir * r * 0.15), s);
  }

  /// Sudaki gövde ve kulaç atan kollar.
  void _swimBody(Canvas canvas, _S x, Offset at, double s, double dir, bool moving, {bool foam = true}) {
    final r = s * 1.0;
    final kit = x.team == 0 ? c0 : c1;
    final skin = faceFor(x.item?.name ?? 'yuzucu${x.lane}').look.skinColor;
    final ph = x.stroke * 1.6;
    if (foam) {
      for (var i = 1; i <= 7 && moving; i++) {
        canvas.drawCircle(at + Offset(sin(ph * 2 + i) * r * 0.35, -dir * r * (1.4 + i * 0.5)), r * (0.42 - i * 0.045), Paint()..color = Color.fromRGBO(255, 255, 255, 0.6 - i * 0.07));
      }
    }
    // Gövde: suyun içinde (yarı saydam)
    final body = RRect.fromRectAndRadius(Rect.fromCenter(center: at - Offset(0, dir * r * 0.55), width: r * 1.1, height: r * 2.2), Radius.circular(r * 0.5));
    canvas.drawRRect(body, Paint()..color = skin.withValues(alpha: 0.55));
    canvas.drawRect(Rect.fromCenter(center: at - Offset(0, dir * r * 1.2), width: r * 0.9, height: r * 0.5), Paint()..color = kit.withValues(alpha: 0.6)); // mayo
    // Kollar: stile göre
    final arm = Paint()
      ..color = skin
      ..strokeWidth = r * 0.3
      ..strokeCap = StrokeCap.round;
    final sh = at + Offset(0, dir * r * 0.1);
    for (final k in [-1.0, 1.0]) {
      double a;
      switch (sim.style) {
        case SwimStroke.free || SwimStroke.back:
          a = ph + (k > 0 ? 0 : pi); // dönüşümlü
        case SwimStroke.fly:
          a = ph; // ikisi birlikte
        case SwimStroke.breast:
          a = sin(ph) * 0.8; // ileri-yana süpürme
      }
      final reach = moving ? r * 1.25 : r * 0.6;
      final hand = sim.style == SwimStroke.breast
          ? sh + Offset(k * r * (0.5 + (1 - cos(a)) * 0.6), dir * r * (0.6 + sin(a.abs()) * 0.5))
          : sh + Offset(k * r * (0.55 + sin(a).abs() * 0.15), dir * cos(a) * reach);
      canvas.drawLine(sh + Offset(k * r * 0.45, 0), hand, arm);
      if (moving && sim.style != SwimStroke.breast && cos(a) > 0.9) {
        canvas.drawCircle(hand + Offset(0, dir * r * 0.2), r * 0.35, Paint()..color = const Color(0x99FFFFFF)); // şıpırtı
      }
    }
  }

  void _swimHead(Canvas canvas, _S x, Offset head, double s) {
    final r = s * 1.0;
    final kit = x.team == 0 ? c0 : c1;
    final face = faceFor(x.item?.name ?? 'yuzucu${x.lane}');
    // Kafa: yüz + bone + gözlük
    final hs = r * 1.25;
    canvas.save();
    canvas.translate(head.dx - hs / 2, head.dy - hs / 2);
    canvas.scale(hs / 13);
    canvas.drawPicture(face.picture);
    canvas.restore();
    canvas.drawArc(Rect.fromCenter(center: head - Offset(0, hs * 0.18), width: hs * 1.02, height: hs * 0.9), pi, pi, true, Paint()..color = kit);
    canvas.drawRect(Rect.fromCenter(center: head + Offset(0, -hs * 0.02), width: hs * 0.8, height: hs * 0.12), Paint()..color = const Color(0xCC111418));
    if (x.breathe > 0) {
      canvas.drawCircle(head + Offset(hs * 0.6, 0), r * 0.18, Paint()..color = const Color(0xCCFFFFFF));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

/// Testler için: yarışı ekransız yüzer. "İnsan" saniyede [cadence] kulaç atar,
/// oksijeni azalınca nefes alır, duvarda (bazen geç) döner.
(int, int, int) debugSwimRun(MatchTeam a, MatchTeam b, {double cadence = 5.5, int seed = 1}) {
  final sim = _WSim(a, b, seed: seed);
  final rng = Random(seed * 7 + 2);
  const dt = 1 / 120;
  var next = 0.0, arm = 0;
  for (var i = 0; i < 120 * 200 && !sim.over; i++) {
    if (sim.started) {
      next -= dt;
      if (next <= 0) {
        sim.tap(arm);
        arm = 1 - arm;
        next = 1 / cadence * (0.85 + rng.nextDouble() * 0.3);
      }
      final m = sim.me;
      if (sim.nearWall && _poolL - m.d < 1.0 + rng.nextDouble() * 0.6 && rng.nextDouble() < 0.3) sim.action();
      if (!sim.nearWall && m.oxygen < 0.25 && m.breathe <= 0) sim.action();
    }
    sim.step(dt);
    sim.events.clear();
  }
  final (x, y) = sim.teamPoints();
  return (x, y, sim.position(sim.me));
}

/// Test: çevrimiçi yüzme. (hostun puanları, misafirin gördüğü puanlar, misafir yüzücüsünün bitiş süresi)
@visibleForTesting
((int, int), (int, int), double?) debugSwimmingOnline(MatchTeam a, MatchTeam b, {double cadence = 4.5}) {
  final host = _WSim(a, b)..swimmers[1].remote = true;
  final guest = _WSim(a, b);
  guest.swimmers[0].human = false;
  guest.swimmers[1].human = true;
  const dt = 1 / 120;
  var arm = 0;
  var next = 0.0;
  var acts = 0;
  for (var i = 0; i < 120 * 200 && !host.over; i++) {
    if (guest.started) {
      next -= dt;
      if (next <= 0) {
        guest.tap(arm);
        host.tap(arm); // host da yüzer
        arm = 1 - arm;
        next = 1 / cadence;
      }
      // Misafir duvarda zamanında döner, oksijen azalınca nefes alır.
      final m = guest.me;
      if ((guest.nearWall && 50 - m.d < 1.2) || (!guest.nearWall && m.oxygen < 0.25 && m.breathe <= 0)) acts++;
      final hm = host.me;
      if ((host.nearWall && 50 - hm.d < 1.2) || (!host.nearWall && hm.oxygen < 0.25 && hm.breathe <= 0)) host.action();
    }
    guest.guestTick(dt);
    host.rFactor = guest.me.factor.clamp(0.0, 1.08);
    for (; acts > 0; acts--) {
      host.remoteAction();
    }
    host.step(dt);
    host.events.clear();
    guest.apply(host.snapshot());
    guest.events.clear();
  }
  return (host.teamPoints(), guest.teamPoints(), host.swimmers[1].finish);
}
