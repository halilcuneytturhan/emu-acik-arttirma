import 'dart:async';
import 'dart:math';
import 'game_ticker.dart';
import 'combat_pick.dart' show pickOrPlay;

import 'package:flutter/material.dart';
import '../l10n/lang.dart';

import 'tournament_screen.dart' show trUpper;

import '../widgets/joy_settings.dart';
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
import 'athlete3d.dart';
import 'figure3d.dart';
import 'kit.dart';
import 'landscape.dart';
import 'match_audio.dart';
import 'creatures.dart';
import 'models3d.dart';
import 'venue3d.dart';
import 'sideline3d.dart';
import 'view3d.dart';
import 'venue.dart';
import 'match_pause.dart';

/// Atletizm yarışı: futbol stadının içinde 8 kulvarlı pist. Her takımın en
/// güçlü 4 atleti koşar; sen en güçlünü SOL / SAĞ tuşlarına sırayla basarak
/// koşturursun (ne kadar ritmik ve hızlı, o kadar hızlı). Sıralamaya göre
/// takım puanı: 10-8-6-5-4-3-2-1.
Future<(int, int)?> showAthleticsMatch(
  BuildContext context, {
  required Category category,
  required MatchTeam me,
  required MatchTeam rival,
  String? tournament,
  MatchLink? link,
  RaceTheme? theme,
}) => Navigator.of(context).push<(int, int)?>(
  MaterialPageRoute(builder: (_) => link != null ? PausableMatch(link: link, child: AthleticsMatchScreen(me: me, rival: rival, tournament: tournament, theme: theme ?? RaceTheme.of(category), link: link)) : pickOrPlay(me: me, rival: rival, tournament: tournament, question: L('Bu yarışta hangi sporcuyu sen yöneteceksin?'), play: (a, b) => PausableMatch(child: AthleticsMatchScreen(me: a, rival: b, tournament: tournament, theme: theme ?? RaceTheme.of(category))))),
);

bool isAthleticsCategory(Category c) => const {'athletics_stars', 'fastest_animals', 'sky_rulers'}.contains(c.id);

/// Yarışanlar: atletler, pistte hayvanlar ya da gökyüzünde kuşlar.
enum RaceTheme {
  humans,
  animals,
  sky,
  cycling,
  ski,
  skating;

  static RaceTheme of(Category c) => switch (c.id) {
    'fastest_animals' => animals,
    'sky_rulers' => sky,
    _ => humans,
  };

  bool get creatures => this == animals || this == sky;
  bool get winter => this == ski || this == skating;
}

/// Hayvanlarda isim kısaltılmaz (parantez atılır).
String _nm(String n, RaceTheme t) => t.creatures ? n.replaceAll(RegExp(r'\s*\(.*?\)'), '') : shortName(n);

/// Yarış türü: en güçlü atletin branşına göre.
enum RaceKind {
  sprint('400 METRE', 1, 400),
  hurdles('400 METRE ENGELLİ', 1, 400),
  distance('800 METRE', 2, 800);

  const RaceKind(this.title, this.laps, this.meters);
  final String title;
  final int laps, meters;

  static RaceKind of(Item? it) {
    final d = '${it?.description ?? ''} ${it?.hint ?? ''}'.toLowerCase();
    if (d.contains('engelli')) return hurdles;
    if (d.contains('maraton') || d.contains('mesafe') || d.contains('kros')) return distance;
    return sprint;
  }
}

// Pist ölçüleri (metre; futbol sahası 40 x 60 içine sığar). Sağ düzlük yukarı
// koşulur, bitiş sağ düzlüğün üst ucunda.
const _lanes = 8;
const _lw = 1.1;
const _r0 = 10.6; // iç kulvar iç yarıçapı
const _ls = 20.6; // düzlük uzunluğu
const _cx = 20.0, _cy = 30.0;
const _points = [10, 8, 6, 5, 4, 3, 2, 1];

double _radius(int lane) => _r0 + (lane + 0.5) * _lw;
double _laneLen(int lane) => 2 * _ls + 2 * pi * _radius(lane);
final _lap = _laneLen(0);

/// Kulvardaki [s] (bitişten itibaren, koşu yönünde metre) noktası ve yönü.
(Offset, Offset) _lanePos(int lane, double s) {
  final r = _radius(lane);
  final len = _laneLen(lane);
  s %= len;
  if (s < 0) s += len;
  final arc = pi * r;
  const top = Offset(_cx, _cy - _ls / 2), bot = Offset(_cx, _cy + _ls / 2);
  if (s < arc) {
    // üst viraj: sağdan sola, üstten
    final a = s / r; // 0..π
    final p = top + Offset(cos(a) * r, -sin(a) * r);
    return (p, Offset(-sin(a), -cos(a)));
  }
  s -= arc;
  if (s < _ls) return (Offset(_cx - r, top.dy + s), const Offset(0, 1));
  s -= _ls;
  if (s < arc) {
    final a = s / r;
    final p = bot + Offset(-cos(a) * r, sin(a) * r);
    return (p, Offset(sin(a), cos(a)));
  }
  s -= arc;
  return (Offset(_cx + r, bot.dy - s), const Offset(0, -1));
}

class _R {
  _R(this.team, this.item, this.lane)
    : hiz = _score(item, 0),
      day = _score(item, 1),
      tek = _score(item, 2);
  final int team, lane;
  final Item? item;
  final double hiz, day, tek;
  bool human = false;

  /// Çevrimiçi host: bu koşucuyu misafir yönetir (bot değil).
  bool remote = false;
  double d = 0, v = 0, stamina = 1, factor = 0, jump = 0, trip = 0, boost = 0, stride = 0;
  double? finish;
  int nextHurdle = 0;
  double aiBias = 0;

  static double _score(Item? it, int i) {
    if (it == null) return 5;
    final v = it.scores.values.toList();
    return (i < v.length ? v[i] : 5).toDouble();
  }

  double get vmax => 4.3 + hiz * 0.12;
  String get name => item?.name ?? '';
}

class _ASim {
  /// 3 boyutlu görünümün kamerası.
  final rig = CamRig();
  _ASim(MatchTeam a, MatchTeam b, {int seed = 7, bool sprintOnly = false, RaceKind? force}) : rng = Random(seed) {
    List<Item?> top4(MatchTeam t) {
      final list = t.items.whereType<Item>().toList()
        ..sort((x, y) => y.scores.values.fold<int>(0, (p, q) => p + q).compareTo(x.scores.values.fold<int>(0, (p, q) => p + q)));
      // Seçilen sporcu öne: oyuncunun kendisi o olur.
      if (t.lead != null && list.remove(t.lead)) list.insert(0, t.lead!);
      return [for (var i = 0; i < 4; i++) i < list.length ? list[i] : null];
    }

    final ta = top4(a), tb = top4(b);
    kind = force ?? (sprintOnly ? RaceKind.sprint : RaceKind.of(ta.first));
    // Kulvarlar: sen 4. kulvarda (en iyi), diğerleri dönüşümlü
    const mineLanes = [3, 1, 5, 7], theirLanes = [4, 2, 6, 0];
    for (var i = 0; i < 4; i++) {
      runners.add(_R(0, ta[i], mineLanes[i])..human = i == 0);
      runners.add(_R(1, tb[i], theirLanes[i]));
    }
    for (final r in runners) {
      r.aiBias = (rng.nextDouble() - 0.5) * 0.06;
    }
    race = kind.laps * _lap;
    if (kind == RaceKind.hurdles) {
      for (var i = 1; i <= 10; i++) {
        hurdles.add(race * i / 11.2);
      }
    }
  }

  final Random rng;
  late final RaceKind kind;
  final runners = <_R>[];
  final hurdles = <double>[]; // her kulvarda aynı mesafede
  final knocked = <(int, int)>{}; // (kulvar, engel)
  late final double race;
  double time = 0, intro = 2.4, countdown = 3.0, banner = 0, raceTime = 0;
  String? bannerText;
  bool started = false;
  bool _done = false;
  double _endWait = 0;
  int _lastFoot = -1;
  double _sinceTap = 9;
  final events = <String>[];

  bool get over => _done;
  _R get me => runners.firstWhere((r) => r.human);

  void _say(String s, [double t = 1.2]) {
    bannerText = s;
    banner = t;
  }

  /// Bitiş sırası (bitirenler zamana göre, diğerleri mesafeye göre).
  List<_R> standings() => [...runners]..sort((a, b) {
    if (a.finish != null && b.finish != null) return a.finish!.compareTo(b.finish!);
    if (a.finish != null) return -1;
    if (b.finish != null) return 1;
    return b.d.compareTo(a.d);
  });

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

  int position(_R r) => standings().indexOf(r) + 1;

  /// Ayak tuşu: sırayla basılırsa ritim artar; aynı ayak iki kez = tökezleme.
  void tap(int foot) {
    if (!started || me.finish != null) return;
    if (foot == _lastFoot && _sinceTap < 0.09) return; // parmak sekmesi: ceza yok
    if (foot == _lastFoot && _sinceTap < 1.2) {
      me.trip = max(me.trip, 0.25);
      events.add('stumble');
    } else {
      final inst = (1 / max(0.06, _sinceTap)).clamp(0.0, 12.0);
      me.factor = me.factor * 0.55 + (inst / 7.0) * 0.45;
      events.add('step');
    }
    _lastFoot = foot;
    _sinceTap = 0;
  }

  void action() => _actionFor(me);

  /// Çevrimiçi host: misafirin koşucusu (atak / zıplama).
  void remoteAction() {
    for (final r in runners.where((r) => r.remote)) {
      _actionFor(r);
    }
  }

  /// Çevrimiçi host: misafir aynı ayağa iki kez bastı.
  void remoteStumble() {
    for (final r in runners.where((r) => r.remote)) {
      if (started && r.finish == null) r.trip = max(r.trip, 0.25);
    }
  }

  /// Çevrimiçi host: misafirin ritmi (0..1.08).
  double rFactor = 0;

  /// Çevrimiçi misafir: hesaplama yok, yalnız ritim sayacı akar.
  void guestTick(double dt) {
    _sinceTap += dt;
    if (_sinceTap > 0.28) me.factor = max(0, me.factor - dt * 2.2);
  }

  void _actionFor(_R m) {
    if (!started || m.finish != null) return;
    if (kind == RaceKind.hurdles) {
      if (m.jump <= 0) {
        m.jump = 0.5;
        events.add('jump');
      }
    } else if (m.boost <= 0 && m.stamina > 0.3) {
      m.boost = 1.8;
      m.stamina -= 0.25;
      events.add('boost');
    }
  }

  void step(double dt) {
    time += dt;
    banner = max(0, banner - dt);
    if (_done) return;
    if (intro > 0) {
      intro -= dt;
      if (intro <= 0) _say('YERLERİNİZE', 1.1);
      return;
    }
    if (!started) {
      final before = countdown;
      countdown -= dt;
      if (before > 1.6 && countdown <= 1.6) _say('HAZIR', 1.2);
      if (countdown <= 0) {
        started = true;
        events.add('gun');
        _say('KOŞ!', 0.9);
      }
      return;
    }
    raceTime += dt;
    _sinceTap += dt;
    final leader = runners.map((r) => r.d).reduce(max);
    for (final r in runners) {
      if (r.finish != null) {
        r.v *= pow(0.3, dt).toDouble();
        r.d += r.v * dt;
        continue;
      }
      r.jump = max(0, r.jump - dt);
      r.trip = max(0, r.trip - dt);
      r.boost = max(0, r.boost - dt);
      if (r.human) {
        if (_sinceTap > 0.28) r.factor = max(0, r.factor - dt * 2.2);
      } else if (r.remote) {
        r.factor = rFactor;
      } else {
        _ai(r, dt, leader);
      }
      final f = r.factor.clamp(0.0, 1.08);
      // Kondisyon: yüksek temponun bedeli; dayanıklılık geri kazandırır
      final cruise = 0.7 + r.day * 0.018 + (kind == RaceKind.distance ? -0.06 : 0);
      final drain = (f - cruise) * (kind == RaceKind.distance ? 0.11 : 0.16);
      r.stamina = (r.stamina - drain * dt + (f < cruise ? (0.04 + r.day * 0.004) * dt : 0)).clamp(0.0, 1.0);
      final tired = r.stamina <= 0.02 ? 0.78 : 1.0;
      var target = r.vmax * f * tired * (r.boost > 0 ? 1.12 : 1) * (r.trip > 0 ? 0.45 : 1);
      if (kind == RaceKind.distance) target *= 1.12;
      final acc = target > r.v ? 3.5 + r.tek * 0.1 : 5.0;
      r.v += (target - r.v).clamp(-acc * dt, acc * dt);
      r.d += r.v * dt;
      r.stride += r.v * dt;
      // Engeller
      if (r.nextHurdle < hurdles.length && r.d >= hurdles[r.nextHurdle]) {
        if (r.jump <= 0) {
          knocked.add((r.lane, r.nextHurdle));
          r.trip = 0.45;
          r.v *= 0.55;
          if (r.human) events.add('hurdle');
        }
        r.nextHurdle++;
      }
      if (r.d >= race) {
        r.finish = raceTime;
        final pos = runners.where((x) => x.finish != null).length;
        if (r.human) {
          events.add(pos <= 3 ? 'podium' : 'finish');
          _say(pos == 1 ? L('BİRİNCİ!') : '$pos. SIRADA BİTİRDİN', 1.8);
        } else if (pos == 1) {
          events.add('leader');
        }
      }
    }
    if (runners.every((r) => r.finish != null) || (me.finish != null && raceTime - me.finish! > 6)) {
      // insan bitirdikten sonra geride kalanlar da tamamlanır
      for (final r in runners.where((r) => r.finish == null)) {
        r.finish = raceTime + (race - r.d) / max(1, r.v);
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
    'kn': [for (final (l, h) in knocked) [l, h]],
    'rs': [
      for (final r in runners)
        [r.d, r.v, r.stamina, r.factor, r.jump, r.trip, r.boost, r.stride, r.finish ?? -1, r.nextHurdle],
    ],
  };

  /// Misafir: hostun durumunu uygular (kendi ritmi yerelde kalır).
  void apply(Map<String, dynamic> m) {
    final wasStarted = started, wasDone = _done;
    final myFinish = me.finish;
    final myKnocks = knocked.where((k) => k.$1 == me.lane).length;
    time = (m['t'] as num).toDouble();
    intro = (m['in'] as num).toDouble();
    countdown = (m['cd'] as num).toDouble();
    banner = (m['bn'] as num).toDouble();
    bannerText = m['bt'] as String?;
    started = m['st'] == true;
    _done = m['dn'] == true;
    raceTime = (m['rt'] as num).toDouble();
    knocked
      ..clear()
      ..addAll([for (final k in (m['kn'] as List)) (((k as List)[0] as num).toInt(), (k[1] as num).toInt())]);
    final rs = m['rs'] as List;
    for (var i = 0; i < runners.length && i < rs.length; i++) {
      final r = runners[i], x = (rs[i] as List).cast<num>();
      r.d = x[0].toDouble();
      r.v = x[1].toDouble();
      r.stamina = x[2].toDouble();
      if (!r.human) r.factor = x[3].toDouble();
      r.jump = x[4].toDouble();
      r.trip = x[5].toDouble();
      r.boost = x[6].toDouble();
      r.stride = x[7].toDouble();
      r.finish = x[8] < 0 ? null : x[8].toDouble();
      r.nextHurdle = x[9].toInt();
    }
    if (started && !wasStarted) events.add('gun');
    if (_done && !wasDone) events.add('end');
    if (knocked.where((k) => k.$1 == me.lane).length > myKnocks) events.add('hurdle');
    if (myFinish == null && me.finish != null) {
      final pos = runners.where((x) => x.finish != null && x.finish! <= me.finish!).length;
      events.add(pos <= 3 ? 'podium' : 'finish');
      _say(pos == 1 ? L('BİRİNCİ!') : '$pos. SIRADA BİTİRDİN', 1.8);
    }
  }

  void _ai(_R r, double dt, double leader) {
    final frac = r.d / race;
    final m = me;
    // İnsan çok öndeyse/gerideyse azıcık esne (yarış kopmasın)
    final gap = m.d - r.d;
    final rubber = gap > 10 ? 0.05 : (gap < -12 ? -0.04 : 0.0);
    var f = 0.86 + r.aiBias + rubber + r.tek * 0.004;
    if (kind == RaceKind.distance) f -= 0.05;
    if (frac > 0.72) f += 0.12; // son düzlük atağı
    if (r.stamina < 0.2) f = min(f, 0.72 + r.day * 0.01);
    r.factor += (f - r.factor) * min(1, dt * 3);
    if (r.boost <= 0 && frac > 0.8 && r.stamina > 0.35 && rng.nextDouble() < dt * 0.6) {
      r.boost = 1.6;
      r.stamina -= 0.25;
    }
    // Engel: teknik iyi olan zamanında atlar
    if (r.nextHurdle < hurdles.length) {
      final ahead = hurdles[r.nextHurdle] - r.d;
      if (ahead > 0 && ahead < r.v * 0.32 && r.jump <= 0) {
        if (rng.nextDouble() < 0.72 + r.tek * 0.022) r.jump = 0.5;
      }
    }
  }
}

// ======================================================================= ekran

class AthleticsMatchScreen extends StatefulWidget {
  const AthleticsMatchScreen({super.key, required this.me, required this.rival, this.tournament, this.theme = RaceTheme.humans, this.link});
  final RaceTheme theme;
  final MatchTeam me, rival;
  final String? tournament;

  /// Çevrimiçi: iki telefon aynı yarışı görür. Yarışı host (küçük koltuk)
  /// yönetir; misafir yalnız ritmini, atak/zıplama ve tökezlemelerini yollar.
  final MatchLink? link;

  @override
  State<AthleticsMatchScreen> createState() => _AthleticsMatchScreenState();
}

class _AthleticsMatchScreenState extends State<AthleticsMatchScreen> with SingleTickerProviderStateMixin {
  /// Misafir: yarış hostun sırasıyla kurulur (0 = host), görünüm buna göre çevrilir.
  bool get _guestView => widget.link != null && !widget.link!.host;
  late final _ASim sim = _ASim(_guestView ? widget.rival : widget.me, _guestView ? widget.me : widget.rival, sprintOnly: widget.theme.creatures, force: widget.theme == RaceTheme.cycling || widget.theme.winter ? RaceKind.distance : null);
  late final GameTicker _loop = GameTicker(_tick);
  final _audio = MatchAudio();
  Duration _last = Duration.zero;
  double _stepT = 0;

  // ------------------------------------------------------------ çevrimiçi
  bool _offline = false;

  /// Çevrimiçi maç erken bitti: 'disconnect' ya da 'noshow'.
  String? _cut;
  MatchLink? get _link => _offline ? null : widget.link;
  bool get _guest => _link != null && !_link!.host;
  int _acts = 0, _stumbles = 0, _seenActs = 0, _seenStumbles = 0;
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
      sim.runners[1].remote = true;
    } else {
      sim.runners[0].human = false;
      sim.runners[1].human = true;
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
        l.sendInput({'f': sim.me.factor, 'a': _acts, 's': _stumbles});
      }
    });
  }

  void _tap(int foot) {
    final before = sim.me.trip;
    sim.tap(foot);
    if (_guest && sim.me.trip > before) _stumbles++;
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
      final a = (inp['a'] as num?)?.toInt() ?? 0, st = (inp['s'] as num?)?.toInt() ?? 0;
      while (_seenActs < a) {
        _seenActs++;
        sim.remoteAction();
      }
      while (_seenStumbles < st) {
        _seenStumbles++;
        sim.remoteStumble();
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
        case 'gun':
          _audio.play('gun', volume: 1);
          HapticFeedback.mediumImpact();
        case 'step':
          HapticFeedback.selectionClick();
        case 'stumble':
          _audio.play('ooh', volume: 0.3);
        case 'hurdle':
          _audio.play('hurdle', volume: 0.8);
          _audio.play('ooh', volume: 0.4);
        case 'jump' || 'boost':
          _audio.play('kick', volume: 0.3);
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
    // Ayak sesleri: alandaki koşucuların ritmi
    if (sim.started && !sim.over) {
      _stepT -= dt;
      final v = sim.me.v;
      if (v > 1 && _stepT <= 0) {
        _audio.play('step', volume: 0.35);
        _stepT = 1.2 / v;
      }
    }
    final close = sim.me.finish == null && sim.me.d > sim.race * 0.7;
    _audio.intensity(close ? 0.9 : (sim.started ? 0.5 : 0.25));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final hurdles = sim.kind == RaceKind.hurdles;
    return Scaffold(
      backgroundColor: const Color(0xFF101418),
      body: Stack(
        children: [
          Positioned.fill(child: sportCanvas(context, (_) => _TrackPainter(sim, _col(0), _col(1), widget.theme), 0)),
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
                  GameOrb(label: widget.theme == RaceTheme.sky ? 'KANAT' : (widget.theme == RaceTheme.cycling ? 'PEDAL' : widget.theme == RaceTheme.ski ? L('İT') : widget.theme == RaceTheme.skating ? 'KAY' : 'SOL'), sprite: widget.theme == RaceTheme.sky ? 'cloud' : 'bolt', size: 104, ramp: rampBlue, onDown: () => _tap(0)),
                  GameOrb(
                      label: hurdles ? L('ZIPLA') : 'ATAK',
                      sprite: hurdles ? 'flag' : 'flame',
                      size: 74,
                      ramp: hurdles ? rampGreen : rampOrange,
                      charge: hurdles ? null : sim.me.stamina,
                      onDown: _act,
                    ),
                  GameOrb(label: widget.theme == RaceTheme.sky ? 'KANAT' : (widget.theme == RaceTheme.cycling ? 'PEDAL' : widget.theme == RaceTheme.ski ? L('İT') : widget.theme == RaceTheme.skating ? 'KAY' : L('SAĞ')), sprite: widget.theme == RaceTheme.sky ? 'cloud' : 'bolt', size: 104, ramp: rampRed, onDown: () => _tap(1)),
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
    final left = max(0, ((sim.race - m.d) / _lap * 400).round());
    final pos = sim.position(m);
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
              Text(_nm(m.name, widget.theme).toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFFFFE15A))),
              const SizedBox(height: 3),
              Container(
                width: 90,
                height: 5,
                decoration: BoxDecoration(color: const Color(0xFF2A2A30), borderRadius: BorderRadius.circular(2)),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: m.stamina.clamp(0.0, 1.0),
                  child: Container(color: Color.lerp(const Color(0xFFE53935), const Color(0xFFFFB13A), m.stamina)),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('P$pos', style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900, fontSize: 24, color: Color(0xFFFFB13A))),
              Text(sim.kind.title, style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 8, fontWeight: FontWeight.w800, color: Colors.white54)),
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
      final col = _col(r.team);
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
            Container(width: 3, height: 9, color: col),
            const SizedBox(width: 3),
            Text(
              _nm(r.name, widget.theme),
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
        Text(switch (widget.theme) { RaceTheme.humans => L('ATLETİZM'), RaceTheme.animals => L('HAYVAN YARIŞI'), RaceTheme.sky => L('GÖKYÜZÜ YARIŞI'), RaceTheme.cycling => L('BİSİKLET'), RaceTheme.ski => 'KAYAK', RaceTheme.skating => L('SÜRAT PATENİ') }, style: TextStyle(fontFamily: pixelFont, fontSize: 27, letterSpacing: 4, color: Color(0xFFFFB13A))),
        const SizedBox(height: 6),
        Text(sim.kind.title, style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 18, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(widget.theme.creatures ? L('Takımların en hızlı 4 hayvanı yarışıyor') : (widget.theme == RaceTheme.cycling ? L('Velodromda 800 metre: sırayla bas, pedal çevir') : widget.theme == RaceTheme.ski ? L('Karlı parkurda: sırayla bas, batonlarla it') : widget.theme == RaceTheme.skating ? L('Buz pistinde: sırayla bas, kaymaya devam et') : L('Takımların en güçlü 4 atleti piste çıkıyor')), style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 12, color: Colors.white54, fontWeight: FontWeight.w700)),
        const SizedBox(height: 18),
        Text(
          'SOL ve SAĞ tuşlarına sırayla bas: ne kadar hızlı, o kadar hızlı koşarsın\nAynı tuşa iki kez basarsan tökezlersin\n${sim.kind == RaceKind.hurdles ? L('Engele gelince ZIPLA') : L('Son düzlükte ATAK ile hızlan (güç harcar)')}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 13.5, height: 1.5, color: Colors.white70, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );

  Widget _waitView() => ColoredBox(
    color: const Color(0xDD101418),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFFFFB13A))),
          const SizedBox(height: 16),
          Text(
            _link?.connected == false ? L('Bağlanılıyor…') : 'Rakip bekleniyor… ${_link?.waitLeft ?? 0} sn',
            style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
          ),
          const SizedBox(height: 6),
          Text(L('Aynı yarışta koşacaksınız'), style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 13, color: Colors.white70)),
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
                        _nm(st[i].name, widget.theme),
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

// ======================================================================= pist

class _TrackPainter extends CustomPainter {
  _TrackPainter(this.sim, this.c0, this.c1, this.theme);
  final _ASim sim;
  final Color c0, c1;
  final RaceTheme theme;

  /// Pist, iç saha, kulvar çizgileri (3 boyutta yere serilir).
  void _ground(Canvas canvas, double s, Offset Function(Offset) w) {
    // Pist (tartan) ve iç saha
    final outerR = _r0 + _lanes * _lw;
    RRect oval(double r) => RRect.fromRectAndRadius(
      Rect.fromCenter(center: w(const Offset(_cx, _cy)), width: 2 * r * s, height: (2 * r + _ls) * s),
      Radius.circular(r * s),
    );
    final velo = theme == RaceTheme.cycling;
    final ski = theme == RaceTheme.ski, skate = theme == RaceTheme.skating;
    canvas.drawRRect(oval(outerR + 0.3), Paint()..color = velo ? const Color(0xFFC8925A) : ski ? const Color(0xFFF4F8FC) : skate ? const Color(0xFFCFE6F5) : const Color(0xFFC4553A));
    canvas.drawRRect(oval(_r0), Paint()..color = velo ? const Color(0xFF2F5E9A) : ski ? const Color(0xFFFFFFFF) : skate ? const Color(0xFFE6F3FB) : const Color(0xFF2F7A3E));
    if (ski) {
      // Kayak izleri: her kulvarda iki oluk
      for (var l = 0; l < _lanes; l++) {
        for (final k in [-0.18, 0.18]) {
          canvas.drawRRect(oval(_r0 + (l + 0.5 + k) * _lw), Paint()..color = const Color(0x339AB4CC)..style = PaintingStyle.stroke..strokeWidth = max(1.0, s * 0.08));
        }
      }
    }
    if (skate) {
      // Buz parlaması
      final r = Random(9);
      for (var i = 0; i < 40; i++) {
        final p = w(Offset(_cx + (r.nextDouble() - 0.5) * 2 * outerR, _cy + (r.nextDouble() - 0.5) * (2 * outerR + _ls)));
        canvas.drawLine(p, p + Offset(s * 0.6, -s * 0.2), Paint()..color = const Color(0x55FFFFFF)..strokeWidth = 1);
      }
    }
    if (velo) {
      // Ahşap velodrom: tahta çizgileri ve virajlarda eğim gölgesi
      for (var i = 0; i < _lanes * 3; i++) {
        canvas.drawRRect(oval(_r0 + i * _lw / 3), Paint()..color = const Color(0x18402010)..style = PaintingStyle.stroke..strokeWidth = 1);
      }
    }
    // iç saha çim şeritleri
    canvas.save();
    canvas.clipRRect(oval(_r0 - 0.2));
    if (ski && !view3dOn) {
      // İç sahada çam ağaçları
      final r = Random(4);
      for (var i = 0; i < 9; i++) {
        final p = w(Offset(_cx + (r.nextDouble() - 0.5) * _r0 * 1.3, _cy + (r.nextDouble() - 0.5) * (_ls + _r0)));
        for (final (k, col) in [(1.6, const Color(0xFF1F5E3A)), (1.1, const Color(0xFF2E7D4F)), (0.55, const Color(0xFF3F9A62)), (0.25, Colors.white)]) {
          canvas.drawCircle(p, s * 1.1 * k, Paint()..color = col);
        }
      }
    }
    for (var i = 0; i < (velo || theme.winter ? 0 : 12); i++) {
      if (i.isOdd) continue;
      final y0 = _cy - _ls / 2 - _r0 + i * (2 * _r0 + _ls) / 12;
      canvas.drawRect(Rect.fromPoints(w(Offset(_cx - _r0, y0)), w(Offset(_cx + _r0, y0 + (2 * _r0 + _ls) / 12))), Paint()..color = const Color(0xFF368546));
    }
    // Uzun atlama kum havuzu ve gülle atma çemberi (velodromda yok)
    if (!velo && !theme.winter) {
    final pit = Rect.fromCenter(center: w(const Offset(_cx - 5.5, _cy)), width: 2.2 * s, height: 7 * s);
    canvas.drawRect(Rect.fromLTWH(pit.left + pit.width * 0.35, pit.top - 9 * s, pit.width * 0.3, 9 * s), Paint()..color = const Color(0xFFC4553A));
    canvas.drawRect(pit, Paint()..color = const Color(0xFFE8D29A));
    final ring = w(const Offset(_cx + 5, _cy - 4));
    canvas.drawCircle(ring, 1.1 * s, Paint()..color = const Color(0xFF9AA0A8));
    canvas.drawCircle(ring, 1.1 * s, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 1.5);
    final sector = Path()
      ..moveTo(ring.dx, ring.dy)
      ..lineTo(ring.dx - 3 * s, ring.dy + 9 * s)
      ..moveTo(ring.dx, ring.dy)
      ..lineTo(ring.dx + 3 * s, ring.dy + 9 * s);
    canvas.drawPath(sector, Paint()..color = Colors.white70..style = PaintingStyle.stroke..strokeWidth = 1.2);
    }
    _text(canvas, 'EMU', w(const Offset(_cx + 3, _cy + 6)), s * 2.6, const Color(0x33FFFFFF));
    canvas.restore();
    // Kulvar çizgileri
    final line = Paint()
      ..color = const Color(0xDDFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.0, s * 0.06);
    for (var i = 0; i <= _lanes; i++) {
      canvas.drawRRect(oval(_r0 + i * _lw), line);
    }
    canvas.drawRRect(oval(_r0), Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = max(2.0, s * 0.15)); // iç bordür
    // Bitiş çizgisi (dama) ve kulvar numaraları
    final fy = w(const Offset(_cx, _cy - _ls / 2)).dy;
    final x0 = w(const Offset(_cx + _r0, 0)).dx, x1 = w(Offset(_cx + outerR, 0)).dx;
    final sq = (x1 - x0) / 16;
    for (var i = 0; i < 16; i++) {
      for (var j = 0; j < 2; j++) {
        if ((i + j).isEven) canvas.drawRect(Rect.fromLTWH(x0 + i * sq, fy - (j + 1) * sq, sq, sq), Paint()..color = Colors.white);
      }
    }
    for (var l = 0; l < _lanes; l++) {
      _text(canvas, '${l + 1}', w(Offset(_cx + _radius(l), _cy - _ls / 2 + 2.2)), s * 0.75, Colors.white);
      // Başlangıç (kademeli) çizgisi
      final (sp, dir) = _lanePos(l, -sim.race);
      final n = Offset(-dir.dy, dir.dx) * _lw * 0.5;
      canvas.drawLine(w(sp - n), w(sp + n), Paint()..color = Colors.white..strokeWidth = max(1.5, s * 0.1));
    }
  }

  // ---------------------------------------------------------------- 3 boyut
  static final _pines = () {
    final r = Random(4);
    const keep = [Offset(15.5, 23), Offset(15.5, 27.5), Offset(22, 29), Offset(20, 41), Offset(20, 46)]; // kulübe, kardan adam, seyirci, kürsü
    return [
      for (var i = 0; i < 18; i++)
        if (Offset(_cx + (r.nextDouble() - 0.5) * _r0 * 1.3, _cy + (r.nextDouble() - 0.5) * (_ls + _r0)) case final p when keep.every((k) => (k - p).distance > 3.4)) p,
    ];
  }();

  void _paint3d(Canvas canvas, Size size) {
    final sky = theme == RaceTheme.sky, velo = theme == RaceTheme.cycling;
    final (mine, _) = _lanePos(sim.me.lane, -sim.race + sim.me.d);
    final cam = sim.rig.broadcast(size, target: mine, span: 27, landSpan: 60, follow: const Offset(0.7, 0.72), pitch: 0.56, zoom: sim.started ? 1 : 0.92);
    paintStadium3d(
      canvas,
      size,
      cam,
      c0: c0,
      c1: c1,
      time: sim.time,
      surface: sky ? const Color(0xFF6EB6E8) : (theme.winter ? const Color(0xFFDCE8F2) : const Color(0xFFB5482F)),
      excite: sim.banner > 0 && sim.started ? 0.6 : 0.0,
      crowd: CrowdStyle.track,
      stand: const Color(0xFF2A303A),
      indoor: velo || theme == RaceTheme.skating,
    );
    cam.onGround(canvas, () => (sky ? _skyGround : _ground)(canvas, groundRes, (p) => p * groundRes));

    final list = DepthList(cam);
    Sideline3d(canvas, cam, list, time: sim.time, c0: c0, c1: c1, excite: sim.banner > 0 && sim.started).build(switch (theme) {
      RaceTheme.cycling => SideScene.velo,
      RaceTheme.ski => SideScene.ski,
      RaceTheme.skating => SideScene.skating,
      RaceTheme.animals => SideScene.animals,
      RaceTheme.sky => SideScene.sky,
      _ => SideScene.track,
    });
    // Bitiş kapısı
    const fy = _cy - _ls / 2;
    for (final (x, over) in [(_cx + _r0 - 0.4, false), (_cx + _r0 + _lanes * _lw + 0.4, true)]) {
      final g = Offset(x, fy);
      list.add(g, () {
        line3d(canvas, cam, g, 0, g, 5.6, 0.4, sky ? const Color(0xFFFFD54A) : const Color(0xFFE6E9EE));
        if (over) return;
        const x0 = _cx + _r0 - 0.4, x1 = _cx + _r0 + _lanes * _lw + 0.4;
        for (var i = 0; i < 14; i++) {
          for (var j = 0; j < 2; j++) {
            final a = x0 + (x1 - x0) * i / 14, b = x0 + (x1 - x0) * (i + 1) / 14, z = 4.4 + j * 0.6;
            canvas.drawPath(
              Path()..addPolygon([cam.at(Offset(a, fy), z), cam.at(Offset(b, fy), z), cam.at(Offset(b, fy), z + 0.62), cam.at(Offset(a, fy), z + 0.62)], true),
              Paint()..color = (i + j).isEven ? (sky ? const Color(0xFFFFD54A) : Colors.white) : const Color(0xFF15161A),
            );
          }
        }
      }, bias: 0.6);
    }
    if (theme == RaceTheme.ski) {
      final m = Mesh3D(cam);
      for (final t in _pines) {
        list.add(t, () {
          addTree3d(m, t, 1.3, pine: true, snow: true);
          m.flush(canvas);
        });
      }
    }
    for (var h = 0; h < sim.hurdles.length; h++) {
      for (var l = 0; l < _lanes; l++) {
        final (p, dir) = _lanePos(l, -sim.race + sim.hurdles[h]);
        final n = Offset(-dir.dy, dir.dx) * _lw * 0.42;
        final down = sim.knocked.contains((l, h));
        list.add(p, () => _hurdle3d(canvas, cam, p - n, p + n, dir, down), bias: 0.2);
      }
    }
    for (final r in sim.runners) {
      final (p, dir) = _lanePos(r.lane, -sim.race + r.d);
      list.add(p, () {
        if (theme.creatures) {
          _creature3d(canvas, cam, r, p, dir, sky);
        } else if (velo) {
          _cyclist3d(canvas, cam, r, p, dir);
        } else {
          if (theme.winter) cam.decal(canvas, p, () => _winterGear(canvas, r, Offset.zero, dir, groundRes * 1.2, poles: false), z: 0.03);
          _runnerRaw(canvas, cam, r, p, dir);
        }
      });
    }
    list.paint();
    paintVignette3d(canvas, size);
  }

  void _hurdle3d(Canvas canvas, Cam3D cam, Offset a, Offset b, Offset dir, bool down) {
    const z = 1.35;
    if (down) {
      // Devrilmiş: koşu yönünde yere yatık
      line3d(canvas, cam, a + dir * z, 0.1, b + dir * z, 0.1, 0.32, const Color(0xCCFFFFFF), cap: StrokeCap.butt);
      for (final p in [a, b]) {
        line3d(canvas, cam, p, 0.1, p + dir * z, 0.1, 0.1, const Color(0xFF3A3E48));
      }
      return;
    }
    for (final p in [a, b]) {
      line3d(canvas, cam, p, 0, p - dir * 0.6, 0, 0.1, const Color(0xFF3A3E48));
      line3d(canvas, cam, p, 0, p, z, 0.1, const Color(0xFF3A3E48));
    }
    line3d(canvas, cam, a, z, b, z, 0.36, Colors.white, cap: StrokeCap.butt);
    line3d(canvas, cam, Offset.lerp(a, b, 0.33)!, z, Offset.lerp(a, b, 0.67)!, z, 0.36, const Color(0xFFD7262E), cap: StrokeCap.butt);
  }

  void _creature3d(Canvas canvas, Cam3D cam, _R x, Offset p, Offset dir, bool sky) {
    final look = CreatureLook.of(x.name);
    final kit = x.team == 0 ? c0 : c1;
    final u = (sky ? 0.42 : 0.37) / look.size.clamp(0.7, 1.6);
    final z = sky ? 2.4 + sin(sim.time * 2 + x.lane) * 0.3 : null;
    cam.decal(canvas, p, () {
      canvas.drawCircle(Offset.zero, groundRes * 0.8, Paint()..color = (x.human ? const Color(0xFFFFE15A) : kit).withValues(alpha: x.human ? 1 : 0.6)..style = PaintingStyle.stroke..strokeWidth = x.human ? 4 : 3);
    }, z: 0.02);
    paintCreature3d(canvas, cam, p, dir, u, look, x.stride * 3.2 + x.lane, z: z);
    if (x.boost > 0) {
      final zz = z ?? 1.0;
      for (final k in [-0.35, 0.35]) {
        final o = p - dir * 1.4 + Offset(-dir.dy, dir.dx) * k;
        line3d(canvas, cam, o, zz, o - dir * 1.4, zz, 0.12, const Color(0xAAFFB13A));
      }
    }
    if (x.human) {
      final s = cam.scaleAt(p), at = cam.at(p, (z ?? 1.4) + 1.8);
      canvas.drawPath(Path()..addPolygon([at, at + Offset(-s * 0.45, -s * 0.65), at + Offset(s * 0.45, -s * 0.65)], true), Paint()..color = const Color(0xFFFFE15A));
    }
  }

  /// Bisikletçi: dönen iki teker, kadro, öne eğilmiş sürücü.
  void _cyclist3d(Canvas canvas, Cam3D cam, _R x, Offset p, Offset dir) {
    final kit = x.team == 0 ? c0 : c1;
    final n = Offset(-dir.dy, dir.dx);
    const l = 1.05, r = 0.76, b = 1.23;
    Offset at(double f, double z, [double side = 0]) => p + dir * f + n * side;
    void bar(double f0, double z0, double f1, double z1, double w, Color c, [double s0 = 0, double? s1]) => line3d(canvas, cam, at(f0, z0, s0), z0, at(f1, z1, s1 ?? s0), z1, w, c);
    cam.decal(canvas, p, () {
      canvas.drawLine(-dir * l * 1.6 * groundRes, dir * l * 1.6 * groundRes, Paint()..color = const Color(0x55000000)..strokeWidth = groundRes * 0.7..strokeCap = StrokeCap.round);
      if (x.human) canvas.drawCircle(Offset.zero, groundRes * 1.3, Paint()..color = const Color(0xFFFFE15A)..style = PaintingStyle.stroke..strokeWidth = 4);
    }, z: 0.02);
    final u = cam.scaleAt(p);
    for (final f in [-l, l]) {
      final wheel = Path()..addPolygon([for (var i = 0; i < 16; i++) cam.at(at(f + cos(i * pi / 8) * r, 0), r + sin(i * pi / 8) * r)], true);
      canvas.drawPath(wheel, Paint()..color = const Color(0x55C9D0DA));
      canvas.drawPath(wheel, Paint()..color = const Color(0xFF15161A)..style = PaintingStyle.stroke..strokeWidth = max(1.5, u * 0.16));
      final sp = x.stride * 4;
      bar(f - cos(sp) * r, r - sin(sp) * r, f + cos(sp) * r, r + sin(sp) * r, 0.05, const Color(0xAAFFFFFF));
    }
    bar(-l, r, -0.3 * b, 1.45 * b, 0.15, Colors.white);
    bar(-0.3 * b, 1.45 * b, 0.6 * b, 1.4 * b, 0.15, kit);
    bar(-0.1 * b, 0.6 * b, 0.6 * b, 1.4 * b, 0.15, Colors.white);
    bar(0.6 * b, 1.55 * b, l, r, 0.15, Colors.white);
    bar(0.6 * b, 1.55 * b, 0.86 * b, 1.6 * b, 0.13, const Color(0xFF15161A));
    // Sürücü: selede, gidona eğilmiş; ayaklar pedalla döner
    const k = 2.45;
    V3 g(double side, double f, double z) => (side / k, f / k, z / k);
    final sway = sin(x.stride * 3.2) * (x.boost > 0 ? 0.12 : 0.04), stand = x.boost > 0 ? 0.35 : 0.0;
    V3 pedal(int i) {
      final a = x.stride * 3.2 + (i == 1 ? 0 : pi);
      return g((i == 0 ? -1 : 1) * 0.24, -0.12 + cos(a) * 0.36, 0.78 + sin(a) * 0.36);
    }

    final j = framePose(
      pelvis: g(sway, -0.42 + stand * 0.8, 2.02 + stand),
      chest: g(sway * 0.6, 0.42 + stand * 0.6, 2.78 + stand * 0.6),
      head: g(sway * 0.5, 0.92 + stand * 0.6, 3.18 + stand * 0.6),
      feet: [pedal(0), pedal(1)],
      hands: [g(-0.4, 1.02, 1.98), g(0.4, 1.02, 1.98)],
      knee: const [(-0.15, 1, 0.5), (0.15, 1, 0.5)],
      elbow: const [(-0.6, -0.4, -0.6), (0.6, -0.4, -0.6)],
      face: const (0, 1, -0.05),
      chestF: const (0, 0.5, -0.85),
      across: const (1, 0, 0),
    );
    final rider = AthletePainter(canvas, cam, j, AthleteLook(name: x.item?.name ?? 'bisiklet${x.lane}', kit: Kit.plain(kit), shorts: const Color(0xFF15161A), socks: Colors.white, shoes: const Color(0xFFF1F2F5), helmet: kit, number: '${x.lane + 1}', bulk: 0.9), p, dir, 0, k)..paint();
    if (x.human) athleteArrow(canvas, rider.s[Joint.head] - Offset(0, rider.u * 0.44), rider.u);
    if (x.boost > 0) {
      for (final z in [0.9, 1.6]) {
        bar(-1.8, z, -3.0, z, 0.12, const Color(0xAAFFB13A));
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (view3dOn) return _paint3d(canvas, size);
    final excite = sim.banner > 0 && sim.started ? 0.6 : 0.0;
    final (field, s) = paintFootballStadium(
      canvas,
      size,
      c0: c0,
      c1: c1,
      time: sim.time,
      surface: theme == RaceTheme.sky ? const Color(0xFF6EB6E8) : (theme.winter ? const Color(0xFFDCE8F2) : const Color(0xFFB5482F)),
      excite: excite,
      crowd: CrowdStyle.track,
      stand: const Color(0xFF1A1F26),
    );
    Offset w(Offset p) => field.topLeft + p * s;
    if (theme == RaceTheme.sky) {
      _skyCourse(canvas, s, w);
      return;
    }
    _ground(canvas, s, w);
    // Engeller
    for (var h = 0; h < sim.hurdles.length; h++) {
      for (var l = 0; l < _lanes; l++) {
        final (p, dir) = _lanePos(l, -sim.race + sim.hurdles[h]);
        final n = Offset(-dir.dy, dir.dx) * _lw * 0.42;
        final down = sim.knocked.contains((l, h));
        final a = w(p - n), b = w(p + n);
        if (down) {
          canvas.drawLine(a + Offset(0, s * 0.3), b + Offset(0, s * 0.3), Paint()..color = const Color(0x99FFFFFF)..strokeWidth = max(2, s * 0.16));
        } else {
          canvas.drawLine(a, b, Paint()..color = const Color(0xFF111114)..strokeWidth = max(3, s * 0.24));
          canvas.drawLine(a, b, Paint()..color = Colors.white..strokeWidth = max(2, s * 0.16));
          canvas.drawLine(Offset.lerp(a, b, 0.35)!, Offset.lerp(a, b, 0.65)!, Paint()..color = const Color(0xFF111114)..strokeWidth = max(2, s * 0.16));
        }
      }
    }
    // Koşucular (aşağıdakiler önde çizilir)
    final order = [...sim.runners]
      ..sort((a, b) => _lanePos(a.lane, -sim.race + a.d).$1.dy.compareTo(_lanePos(b.lane, -sim.race + b.d).$1.dy));
    for (final r in order) {
      final (p, dir) = _lanePos(r.lane, -sim.race + r.d);
      if (theme.creatures) {
        _creature(canvas, r, w(p), dir, s);
      } else if (theme == RaceTheme.cycling) {
        _cyclist(canvas, r, w(p), dir, s);
      } else if (theme.winter) {
        _winterGear(canvas, r, w(p), dir, s);
        _runner(canvas, r, p, w(p), dir, s);
      } else {
        _runner(canvas, r, p, w(p), dir, s);
      }
    }
  }

  void _creature(Canvas canvas, _R x, Offset at, Offset dir, double s, {bool sky = false}) {
    final look = CreatureLook.of(x.name);
    final kit = x.team == 0 ? c0 : c1;
    final u = s * 0.24 / look.size.clamp(0.7, 1.6);
    if (x.human) {
      canvas.drawCircle(at, s * 0.9, Paint()..color = const Color(0xFFFFE15A)..style = PaintingStyle.stroke..strokeWidth = 2);
    }
    // takım rengi halka (forma yerine)
    canvas.drawCircle(at, s * 0.62, Paint()..color = kit.withValues(alpha: 0.55)..style = PaintingStyle.stroke..strokeWidth = 2.5);
    paintCreature(canvas, at, dir, u, look, x.stride * 3.2 + x.lane, shadow: !sky);
    if (x.boost > 0) {
      final back = at - dir * s * 1.2;
      canvas.drawLine(back, back - dir * s * 0.8, Paint()..color = const Color(0xAAFFB13A)..strokeWidth = 2);
    }
  }

  /// Gökyüzü parkuru: bulutlar arasında halka kapılarla işaretli 8 hava kulvarı.
  void _skyCourse(Canvas canvas, double s, Offset Function(Offset) w) {
    _skyGround(canvas, s, w);
    for (final r in sim.runners) {
      final (p, dir) = _lanePos(r.lane, -sim.race + r.d);
      // yerdeki gölge (aşağıda)
      canvas.drawOval(Rect.fromCenter(center: w(p) + Offset(s * 1.5, s * 2.5), width: s * 1.2, height: s * 0.6), Paint()..color = const Color(0x22000000));
      _creature(canvas, r, w(p), dir, s * 1.2, sky: true);
    }
  }

  void _skyGround(Canvas canvas, double s, Offset Function(Offset) w) {
    final field = Rect.fromPoints(w(Offset.zero), w(const Offset(40, 60)));
    canvas.save();
    canvas.clipRect(field);
    canvas.drawRect(field, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4F9EDB), Color(0xFFA8D8F2)]).createShader(field));
    // aşağıda kayan bulutlar ve yeryüzü lekeleri
    final rr = Random(3);
    for (var i = 0; i < 14; i++) {
      final x = rr.nextDouble() * 40, y0 = rr.nextDouble() * 60, sz = 1.5 + rr.nextDouble() * 3;
      final y = (y0 + sim.time * (0.6 + sz * 0.15)) % 64 - 2;
      final p = w(Offset(x, y));
      final cl = Paint()..color = const Color(0x66FFFFFF);
      canvas.drawCircle(p, sz * s, cl);
      canvas.drawCircle(p + Offset(sz * s * 0.9, sz * s * 0.2), sz * s * 0.75, cl);
      canvas.drawCircle(p - Offset(sz * s * 0.9, -sz * s * 0.3), sz * s * 0.65, cl);
    }
    canvas.restore();
    final outerR = _r0 + _lanes * _lw;
    RRect oval(double r) => RRect.fromRectAndRadius(
      Rect.fromCenter(center: w(const Offset(_cx, _cy)), width: 2 * r * s, height: (2 * r + _ls) * s),
      Radius.circular(r * s),
    );
    // hava kulvarları: yarı saydam bant, kesikli çizgiler
    final band = Path()
      ..addRRect(oval(outerR))
      ..addRRect(oval(_r0))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(band, Paint()..color = const Color(0x33FFFFFF));
    for (var l = 0; l <= _lanes; l++) {
      final m = (Path()..addRRect(oval(_r0 + l * _lw))).computeMetrics().first;
      for (var d = 0.0; d < m.length; d += s * 1.6) {
        canvas.drawPath(m.extractPath(d, d + s * 0.8), Paint()..color = const Color(0x99FFFFFF)..style = PaintingStyle.stroke..strokeWidth = 1.2);
      }
    }
    // bitiş: altın kapı
    final x0 = w(const Offset(_cx + _r0, _cy - _ls / 2)), x1 = w(Offset(_cx + outerR, _cy - _ls / 2));
    canvas.drawLine(x0, x1, Paint()..color = const Color(0xFFFFD54A)..strokeWidth = s * 0.5);
    canvas.drawCircle(x0, s * 0.6, Paint()..color = const Color(0xFFFF8A1E));
    canvas.drawCircle(x1, s * 0.6, Paint()..color = const Color(0xFFFF8A1E));
    _text(canvas, 'EMU', w(const Offset(_cx, _cy)), s * 4, const Color(0x44FFFFFF));
  }

  void _text(Canvas c, String t, Offset at, double size, Color col) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: TextStyle(fontFamily: AppFonts.family, fontSize: size, fontWeight: FontWeight.w900, color: col, height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, at - Offset(tp.width / 2, tp.height / 2));
  }

  void _runner(Canvas canvas, _R x, Offset p, Offset at, Offset dir, double s) => upright(canvas, at, () => _runnerRaw(canvas, flatCam3d(p, at, s, land: sportLand), x, p, dir));

  /// Yukarıdan bisikletçi: iki teker, kadro, takım renginde forma ve kask; pedal çevirirken bacaklar oynar.
  void _cyclist(Canvas canvas, _R x, Offset at, Offset dir, double s) {
    final kit = x.team == 0 ? c0 : c1;
    final n = Offset(-dir.dy, dir.dx);
    final L = s * 0.95;
    if (x.human) canvas.drawCircle(at, s * 1.2, Paint()..color = const Color(0xFFFFE15A)..style = PaintingStyle.stroke..strokeWidth = 2);
    canvas.drawLine(at - dir * L + n * s * 0.12, at + dir * L + n * s * 0.12, Paint()..color = const Color(0x55000000)..strokeWidth = s * 0.3);
    final tyre = Paint()..color = const Color(0xFF15161A)..strokeWidth = s * 0.22..strokeCap = StrokeCap.round;
    for (final k in [-1.0, 1.0]) {
      canvas.drawLine(at + dir * (k * L - s * 0.32), at + dir * (k * L + s * 0.32), tyre);
    }
    canvas.drawLine(at - dir * L * 0.7, at + dir * L * 0.8, Paint()..color = Colors.white70..strokeWidth = s * 0.1);
    final ph = x.stride * 3.2;
    for (final sd in [-1.0, 1.0]) {
      final knee = at + n * sd * s * 0.28 + dir * (sin(ph + (sd > 0 ? 0 : pi)) * s * 0.25);
      canvas.drawLine(at - dir * s * 0.15 + n * sd * s * 0.12, knee, Paint()..color = const Color(0xFF15161A)..strokeWidth = s * 0.16..strokeCap = StrokeCap.round);
    }
    canvas.drawOval(Rect.fromCenter(center: at + dir * s * 0.05, width: s * 0.75, height: s * 0.75), Paint()..color = kit);
    for (final sd in [-1.0, 1.0]) {
      canvas.drawLine(at + dir * s * 0.2 + n * sd * s * 0.22, at + dir * L * 0.75 + n * sd * s * 0.25, Paint()..color = kit..strokeWidth = s * 0.14..strokeCap = StrokeCap.round);
    }
    final head = at + dir * s * 0.45;
    canvas.drawCircle(head, s * 0.3, Paint()..color = kit);
    canvas.drawLine(head - dir * s * 0.28, head + dir * s * 0.28, Paint()..color = Colors.white..strokeWidth = s * 0.08);
    canvas.drawCircle(head, s * 0.3, Paint()..color = const Color(0xFF0B0A0E)..style = PaintingStyle.stroke..strokeWidth = 1.2);
  }

  /// Kayakta ayak altında iki kayak ve batonlar; patende buz izi.
  void _winterGear(Canvas canvas, _R x, Offset at, Offset dir, double s, {bool poles = true}) {
    final n = Offset(-dir.dy, dir.dx);
    if (theme == RaceTheme.ski) {
      final ph = sin(x.stride * 3.2);
      for (final k in [-1.0, 1.0]) {
        final c = at + n * k * s * 0.2 + dir * ph * k * s * 0.3;
        canvas.drawLine(c - dir * s * 1.0, c + dir * s * 1.1, Paint()..color = const Color(0xFF15161A)..strokeWidth = s * 0.16 + 1.5..strokeCap = StrokeCap.round);
        canvas.drawLine(c - dir * s * 1.0, c + dir * s * 1.1, Paint()..color = x.team == 0 ? c0 : c1..strokeWidth = s * 0.1..strokeCap = StrokeCap.round);
        if (!poles) continue; // 3 boyutta batonlar elde
        // baton
        final h = at + n * k * s * 0.55 - dir * (0.2 + ph * k * 0.4) * s;
        canvas.drawLine(at + n * k * s * 0.3, h, Paint()..color = const Color(0xFF555A66)..strokeWidth = 1.5);
        canvas.drawCircle(h, s * 0.08, Paint()..color = const Color(0xFF15161A));
      }
    } else {
      canvas.drawLine(at - dir * s * 1.8, at - dir * s * 0.3, Paint()..color = const Color(0x66FFFFFF)..strokeWidth = s * 0.12);
    }
  }

  /// Koşucu, kayakçı, patenci: numaralı atlet forması, engelde uzun adım.
  void _runnerRaw(Canvas canvas, Cam3D cam, _R x, Offset p, Offset dir) {
    const k = athleteK;
    final color = x.team == 0 ? c0 : c1, t = sim.time + x.lane * 0.9;
    final m = AthleteMotion.of(x)..tick(p, look: dir, turnRate: 0.35);
    m.yaw = dir.direction;
    final ski = theme == RaceTheme.ski, skate = theme == RaceTheme.skating;
    final ph = x.stride * 2.6, going = x.v > 0.3, sp = going ? 1.4 + x.v * 0.42 : 0.0;
    final q = Pose.idle(t);
    if (!sim.started) {
      if (ski || skate) {
        q
          ..pz = 0.78
          ..lean = 0.55
          ..hands = [(-0.3, 0.4, 0.95), (0.3, 0.4, 0.95)];
      } else {
        // Çıkış takozu: eller yerde, kalça yukarıda
        final up = 0.06 * sin(t * 1.5);
        q
          ..pz = 0.7 + up
          ..py = -0.12
          ..lean = 1.42
          ..headF = 0.0
          ..hands = [(-0.24, 0.42, 0.06), (0.24, 0.42, 0.06)]
          ..elbow = [(-1, 0, 0), (1, 0, 0)]
          ..feet = [(-0.1, -0.12, 0.09), (0.1, -0.5, 0.12)];
      }
    } else if (skate) {
      // Sürat pateni: alçak duruş, bacaklar yana iter, bir kol sırtta
      final s = sin(ph);
      q
        ..pz = 0.66
        ..lean = going ? 0.98 : 0.5
        ..px = s * 0.1
        ..feet = [(-0.12 - max(0.0, -s) * 0.42, 0.05 - max(0.0, -s) * 0.26, 0.09 + max(0.0, -s) * 0.06), (0.12 + max(0.0, s) * 0.42, 0.05 - max(0.0, s) * 0.26, 0.09 + max(0.0, s) * 0.06)]
        ..hands = [(-0.08, -0.12, 0.98), (0.34 + s * 0.12, 0.3 - s * 0.45, 0.95)];
    } else if (ski) {
      // Klasik kayak: çapraz itiş, batonlar geriye uzar
      final s = going ? sin(ph) : 0.0;
      q
        ..pz = 0.83 + 0.03 * cos(ph * 2)
        ..lean = going ? 0.52 : 0.2
        ..feet = [(-0.12, -s * 0.36, 0.09 + max(0.0, s) * 0.08), (0.12, s * 0.36, 0.09 + max(0.0, -s) * 0.08)]
        ..hands = [(-0.27, 0.16 + s * 0.42, 1.02 + s * 0.14), (0.27, 0.16 - s * 0.42, 1.02 - s * 0.14)];
    } else {
      q.run(ph, sp);
    }
    final hop = x.jump > 0 ? sin(x.jump / 0.5 * pi) : 0.0;
    if (hop > 0) {
      // Engel: öndeki bacak düz, arkadaki yana kıvrık
      q
        ..lift = hop * 0.42
        ..lean = q.lean + 0.34 * hop
        ..step(0, (-0.08, 0.68, 0.74), hop)
        ..step(1, (0.34, -0.34, 0.66), hop)
        ..mix(1, (0.24, 0.62, 1.2), hop)
        ..mix(0, (-0.42, -0.2, 1.05), hop);
      q.knee[1] = (1, 0.7, 0.4);
    } else if (x.trip > 0) {
      final e = min(1.0, x.trip * 2);
      q
        ..lean += 0.5 * e
        ..pz -= 0.12 * e
        ..mix(0, (-0.55, 0.5, 0.95), e)
        ..mix(1, (0.55, 0.45, 1.1), e);
    } else if (x.finish != null && sim.runners.every((r) => r == x || r.finish == null || r.finish! >= x.finish!)) {
      // Birinci: kollar havada
      q
        ..hands = [(-0.42, 0.05, 1.95), (0.42, 0.05, 1.95)]
        ..lean = 0;
    }
    final a = AthletePainter(
      canvas,
      cam,
      m.ease(q.build(), going ? 0.62 : 0.3),
      AthleteLook(
        name: x.item?.name ?? 'atlet${x.lane}',
        kit: Kit.plain(color),
        shorts: const Color(0xFF15151A),
        socks: null,
        shoes: skate ? const Color(0xFFE8ECF2) : (color.computeLuminance() > 0.5 ? const Color(0xFFE5484D) : const Color(0xFFFFE15A)),
        sleeveless: !theme.winter,
        longSleeves: theme.winter,
        trousers: theme.winter ? (skate ? color : const Color(0xFF1C1F29)) : null,
        helmet: skate ? color : null,
        number: '${x.lane + 1}',
        bulk: 0.94,
      ),
      p,
      dir,
      0,
      k,
    );
    if (x.human) athleteRing(canvas, cam, p, const Color(0xFFFFE9A8), r: 0.9);
    if (!skate && !ski && going && JoySettings.effects) {
      // Pistten kalkan toz
      for (var i = 0; i < 3; i++) {
        final f = (sim.time * 3 + i * 0.33 + x.lane * 0.2) % 1, o = p - dir * (0.4 + f * 1.5);
        canvas.drawCircle(cam.at(o, f * 0.6), max(0.8, a.u * 0.05 * (1 + f)), Paint()..color = Color.fromRGBO(255, 226, 200, 0.4 * (1 - f)));
      }
    }
    a
      ..ground()
      ..paint(extra: [
        if (ski)
          for (var i = 0; i < 2; i++)
            (a.depthOf(Joint.ha + i) - 0.05, () {
              final h = a.hand(i), o = Offset(h.$1, h.$2), e = o - dir * 1.5;
              line3d(canvas, cam, o, h.$3 + 0.2, e, 0.05, 0.1, const Color(0xFF2B2F38));
            }),
      ]);
    if (x.boost > 0) {
      for (final s in const [-0.35, 0.0, 0.35]) {
        final o = p - dir * 1.5 + Offset(-dir.dy, dir.dx) * s, z = 2.6 + s * 2;
        line3d(canvas, cam, o, z, o - dir * 1.8, z, 0.12, const Color(0xAAFFB13A));
      }
    }
    if (x.human) athleteArrow(canvas, a.s[Joint.head] - Offset(0, a.u * 0.44), a.u);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

/// Testler için: yarışı ekransız koşar. "İnsan" saniyede [cadence] kez
/// sırayla basar (bazen ritmi kaçırır), engelde zamanında zıplar.
(int, int, int) debugAthleticsRun(MatchTeam a, MatchTeam b, {double cadence = 7, int seed = 1}) {
  final sim = _ASim(a, b, seed: seed);
  final rng = Random(seed * 13 + 1);
  const dt = 1 / 120;
  var next = 0.0, foot = 0;
  for (var i = 0; i < 120 * 200 && !sim.over; i++) {
    if (sim.started) {
      next -= dt;
      if (next <= 0) {
        sim.tap(foot);
        foot = 1 - foot;
        next = 1 / cadence * (0.85 + rng.nextDouble() * 0.3);
      }
      final m = sim.me;
      if (sim.kind == RaceKind.hurdles && m.nextHurdle < sim.hurdles.length) {
        final ahead = sim.hurdles[m.nextHurdle] - m.d;
        if (ahead > 0 && ahead < m.v * 0.3 && rng.nextDouble() < 0.5) sim.action();
      } else if (sim.kind != RaceKind.hurdles && m.d > sim.race * 0.8) {
        sim.action();
      }
    }
    sim.step(dt);
    sim.events.clear();
  }
  final (x, y) = sim.teamPoints();
  return (x, y, sim.position(sim.me));
}

/// Test: çevrimiçi yarış. Misafir ritmini yollar, host yarışı yönetir, misafir
/// hostun durumunu uygular. (hostun puanları, misafirin gördüğü puanlar, misafir koşucusunun bitiş süresi)
@visibleForTesting
((int, int), (int, int), double?) debugAthleticsOnline(MatchTeam a, MatchTeam b, {double cadence = 7}) {
  final host = _ASim(a, b)..runners[1].remote = true;
  final guest = _ASim(a, b);
  guest.runners[0].human = false;
  guest.runners[1].human = true;
  const dt = 1 / 120;
  var foot = 0;
  var next = 0.0;
  for (var i = 0; i < 120 * 200 && !host.over; i++) {
    if (guest.started) {
      next -= dt;
      if (next <= 0) {
        guest.tap(foot);
        host.tap(foot); // host da koşar (6-7 vuruş/sn)
        foot = 1 - foot;
        next = 1 / cadence;
      }
    }
    guest.guestTick(dt);
    host.rFactor = guest.me.factor.clamp(0.0, 1.08);
    host.step(dt);
    host.events.clear();
    guest.apply(host.snapshot());
    guest.events.clear();
  }
  return (host.teamPoints(), guest.teamPoints(), host.runners[1].finish);
}
