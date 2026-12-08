import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../app/fonts.dart';
import '../core/models.dart';
import '../core/wallet.dart';
import '../match/football_match.dart' show MatchTeam;
import '../match/match_audio.dart';
import '../match/tournament_screen.dart' show trUpper, PixelFramePainter, PixelVs;
import '../widgets/character_avatar.dart';
import '../widgets/sprites.dart';
import 'pixel_fighter.dart';

/// Futbol dışı kategoriler için ortak, elle oynanan arena düellosu.
///
/// Her takım seçtiği (en çok 5) kartla çıkar. Aktif kartlar karşı karşıya
/// dövüşür; nakavt olan kartın yerine sıradaki gelir. Kart gücü kategorinin
/// ölçütlerinden gelir: 1. ölçüt saldırı, 2. ölçüt hız, 3. ölçüt dayanıklılık.
///  - SALDIR: kayan ibre altın bölgedeyken basarsan KRİTİK vurursun.
///  - ÖZEL: dolunca büyük vuruş.
///  - SAVUN: basılı tuttukça gelen hasar azalır.
///  - Yedek karta dokunarak oyuna sokarsın (yalnızca kendi kartların).
/// Arena görünümü kategorinin alanına göre değişir (orman, okyanus, gökyüzü…).
Future<(int, int)?> showArenaDuel(
  BuildContext context, {
  required Category category,
  required MatchTeam me,
  required MatchTeam rival,
  String? tournament,
}) => Navigator.of(context).push<(int, int)?>(
  MaterialPageRoute(
    builder: (_) => ArenaDuelScreen(category: category, me: me, rival: rival, tournament: tournament),
  ),
);

// ---------------------------------------------------------------- tema

enum ArenaDeco { savanna, ocean, sky, realm, generic }

class ArenaTheme {
  const ArenaTheme({
    required this.title,
    required this.top,
    required this.bottom,
    required this.ground,
    required this.groundDark,
    required this.accent,
    required this.deco,
    this.attack = 'SALDIR',
    this.special = 'ÖZEL',
    this.block = 'SAVUN',
    this.ko = 'NAKAVT!',
  });
  final String title, attack, special, block, ko;
  final Color top, bottom, ground, groundDark, accent;
  final ArenaDeco deco;
}

ArenaTheme arenaThemeFor(Category c) => switch (c.arena) {
  'wild' => const ArenaTheme(
    title: 'Vahşi Arena',
    top: Color(0xFFF2A65A),
    bottom: Color(0xFFFFD98A),
    ground: Color(0xFFC8A15A),
    groundDark: Color(0xFF8C6A33),
    accent: Color(0xFFE6B53A),
    deco: ArenaDeco.savanna,
    attack: 'SALDIR',
    special: 'KÜKRE',
    block: 'SAVUN',
  ),
  'ocean' => const ArenaTheme(
    title: 'Okyanus Arenası',
    top: Color(0xFF0E5A8A),
    bottom: Color(0xFF06243D),
    ground: Color(0xFFD9C08A),
    groundDark: Color(0xFF9C8556),
    accent: Color(0xFF3FA9F5),
    deco: ArenaDeco.ocean,
    special: 'DALGA',
  ),
  'sky' => const ArenaTheme(
    title: 'Gökyüzü Arenası',
    top: Color(0xFF3FA9F5),
    bottom: Color(0xFFBFE6FF),
    ground: Color(0xFFF4F4F6),
    groundDark: Color(0xFFB8C4D6),
    accent: Color(0xFF1F4FD1),
    deco: ArenaDeco.sky,
    attack: 'PİKE',
    special: 'FIRTINA',
  ),
  'realm' => const ArenaTheme(
    title: 'Efsaneler Diyarı',
    top: Color(0xFF1B0F3A),
    bottom: Color(0xFF4A1F7A),
    ground: Color(0xFF2E2350),
    groundDark: Color(0xFF181230),
    accent: Color(0xFFB57BFF),
    deco: ArenaDeco.realm,
    special: 'BÜYÜ',
  ),
  'ocean_ship' => const ArenaTheme(
    title: 'Arena',
    top: Color(0xFF0E5A8A),
    bottom: Color(0xFF06243D),
    ground: Color(0xFF6B4A2B),
    groundDark: Color(0xFF3E2A18),
    accent: Color(0xFFE6B53A),
    deco: ArenaDeco.generic,
  ),
  _ => ArenaTheme(
    title: '${c.coverTitle} Arenası',
    top: const Color(0xFF1C1B2A),
    bottom: const Color(0xFF3A2A4A),
    ground: const Color(0xFF2A2C33),
    groundDark: const Color(0xFF16171C),
    accent: const Color(0xFFE6B53A),
    deco: ArenaDeco.generic,
  ),
};

// ---------------------------------------------------------------- simülasyon

class _Fighter {
  _Fighter(this.item, Category c) {
    final keys = [
      for (final k in c.criteria)
        if (!k.computed) k.key,
    ];
    double s(int i) => (i < keys.length ? (item.scores[keys[i]] ?? 5) : 5).toDouble();
    atk = s(0);
    spd = s(1);
    def = s(2);
    maxHp = 70 + def * 6;
    hp = maxHp;
  }
  final Item item;
  late final double atk, spd, def, maxHp;
  late double hp;
  double atkCd = 0, special = 0; // special 0..1
  double shake = 0, flash = 0;
  bool get ko => hp <= 0;
  double get atkCooldown => 0.95 - spd * 0.045;
}

class _Float {
  _Float(this.text, this.color, this.mine, this.big);
  final String text;
  final Color color;
  final bool mine; // benim kartımın üstünde mi
  final bool big;
  double t = 0;
}

class ArenaSim {
  ArenaSim(Category c, MatchTeam me, MatchTeam rival, {int? seed})
    : rng = Random(seed),
      teams = [
        [
          for (final it in me.items)
            if (it != null) _Fighter(it, c),
        ],
        [
          for (final it in rival.items)
            if (it != null) _Fighter(it, c),
        ],
      ];

  final Random rng;
  final List<List<_Fighter>> teams;
  final active = [0, 0];
  final kos = [0, 0];
  final floats = <_Float>[];
  final events = <String>[];
  static const length = 90.0;
  double clock = 0, intro = 1.6, needle = 0, swapCd = 0, koPause = 0;
  double _botAtk = 1.2, _botBlock = 0;
  bool over = false;
  _Fighter? koFighter;
  int koSide = 0;
  String? banner;
  double bannerT = 0;

  _Fighter cur(int side) => teams[side][active[side]];
  bool get botBlocking => _botBlock > 0;
  double get timeLeft => max(0, length - clock);

  /// İbre konumu 0..1; 0.5 merkez (altın bölge).
  double get needlePos => (sin(needle) + 1) / 2;

  bool alive(int side) => teams[side].any((f) => !f.ko);

  void _say(String s) {
    banner = s;
    bannerT = 1.3;
  }

  void _hit(int from, double dmg, {required String label, required bool crit}) {
    final to = 1 - from;
    final f = cur(to);
    final blocking = to == 0 ? _blocking : botBlocking;
    if (blocking) dmg *= (0.4 - f.def * 0.02).clamp(0.15, 0.4);
    dmg = dmg.roundToDouble();
    f.hp -= dmg;
    f.shake = 0.3;
    f.flash = 0.15;
    floats.add(
      _Float(
        blocking ? '-${dmg.toInt()} SAVUNDU' : '-${dmg.toInt()}',
        crit ? const Color(0xFFFFE15A) : Colors.white,
        to == 0,
        crit,
      ),
    );
    if (label.isNotEmpty)
      floats.add(_Float(label, crit ? const Color(0xFFFFE15A) : const Color(0xFFB8C4D6), to == 0, false));
    events.add(crit ? 'crit' : 'hit');
    cur(from).special = min(1, cur(from).special + (crit ? 0.3 : 0.14));
    f.special = min(1, f.special + 0.08);
    if (f.ko) {
      f.hp = 0;
      kos[from]++;
      koFighter = f;
      koSide = to;
      events.add(from == 0 ? 'ko_them' : 'ko_me');
      koPause = 0.9;
      if (!alive(to)) {
        _finish();
      } else {
        active[to] = teams[to].indexWhere((x) => !x.ko);
      }
    }
  }

  bool _blocking = false;

  void _finish() {
    if (over) return;
    over = true;
    events.add('end');
  }

  /// Oyuncu [i] numaralı yedek kartını oyuna sokar.
  bool swapTo(int i) {
    if (over || intro > 0 || swapCd > 0 || i == active[0]) return false;
    if (i < 0 || i >= teams[0].length || teams[0][i].ko) return false;
    active[0] = i;
    swapCd = 2.0;
    events.add('swap');
    return true;
  }

  void step(double dt, {bool attack = false, bool special = false, bool block = false}) {
    if (over) return;
    for (final t in teams) {
      for (final f in t) {
        f.shake = max(0, f.shake - dt);
        f.flash = max(0, f.flash - dt);
      }
    }
    for (final fl in floats) {
      fl.t += dt;
    }
    floats.removeWhere((f) => f.t > 1.1);
    bannerT = max(0, bannerT - dt);
    if (intro > 0) {
      intro -= dt;
      if (intro <= 0) events.add('start');
      return;
    }
    if (koPause > 0) {
      koPause -= dt;
      return;
    }
    clock += dt;
    if (clock >= length) {
      _finish();
      return;
    }
    swapCd = max(0, swapCd - dt);
    _blocking = block;
    final me = cur(0), foe = cur(1);
    // İbre: hızlı kartlarda biraz daha yavaş (isabet kolaylaşır).
    needle += dt * (5.2 - me.spd * 0.18);
    me.atkCd = max(0, me.atkCd - dt);
    foe.atkCd = max(0, foe.atkCd - dt);
    if (!block) me.special = min(1, me.special + dt * 0.025);
    foe.special = min(1, foe.special + dt * 0.025);

    if (attack && me.atkCd <= 0 && !block) {
      final d = (needlePos - 0.5).abs();
      final (mult, label, crit) = d < 0.1
          ? (1.7, 'KRİTİK!', true)
          : d < 0.28
          ? (1.0, '', false)
          : (0.5, 'Sıyırdı', false);
      me.atkCd = me.atkCooldown;
      _hit(0, (5 + me.atk * 1.5) * mult * (0.9 + rng.nextDouble() * 0.2), label: label, crit: crit);
    }
    if (over) return;
    if (special && me.special >= 1 && !block) {
      me.special = 0;
      _say('ÖZEL!');
      events.add('special');
      _hit(0, (12 + me.atk * 2.6), label: '', crit: true);
    }
    if (over) return;

    // Bot: hızına göre vurur, bazen savunur, özel dolunca kullanır.
    _botBlock = max(0, _botBlock - dt);
    _botAtk -= dt;
    if (_botBlock <= 0 && me.atkCd < 0.15 && rng.nextDouble() < dt * (0.25 + foe.def * 0.03)) {
      _botBlock = 0.5 + rng.nextDouble() * 0.4;
    }
    if (_botAtk <= 0 && _botBlock <= 0) {
      _botAtk = foe.atkCooldown * (1.05 + rng.nextDouble() * 0.7);
      final r = rng.nextDouble();
      final skill = 0.08 + foe.spd * 0.02;
      final (mult, label, crit) = r < skill
          ? (1.7, 'KRİTİK!', true)
          : r < 0.75
          ? (1.0, '', false)
          : (0.5, 'Sıyırdı', false);
      _hit(1, (5 + foe.atk * 1.5) * mult * (0.9 + rng.nextDouble() * 0.2), label: label, crit: crit);
    }
    if (over) return;
    if (foe.special >= 1 && rng.nextDouble() < dt * 0.8) {
      foe.special = 0;
      events.add('special');
      _hit(1, (12 + foe.atk * 2.6), label: 'ÖZEL!', crit: true);
    }
  }

  /// Sonuç: nakavt sayıları; eşitse kalan can yüzdesi yüksek olana +1 değil,
  /// skor olduğu gibi döner (turnuvada eşitlik uzatmayla bozulur).
  (int, int) get score => (kos[0], kos[1]);

  double hpShare(int side) {
    final t = teams[side];
    if (t.isEmpty) return 0;
    return t.fold(0.0, (a, f) => a + max(0, f.hp) / f.maxHp) / t.length;
  }
}

// ---------------------------------------------------------------- ekran

class ArenaDuelScreen extends StatefulWidget {
  const ArenaDuelScreen({super.key, required this.category, required this.me, required this.rival, this.tournament});
  final Category category;
  final MatchTeam me, rival;
  final String? tournament;

  @override
  State<ArenaDuelScreen> createState() => _ArenaDuelScreenState();
}

class _ArenaDuelScreenState extends State<ArenaDuelScreen> with SingleTickerProviderStateMixin {
  late ArenaSim sim = ArenaSim(widget.category, widget.me, widget.rival);
  late final ArenaTheme theme = arenaThemeFor(widget.category);
  late final Ticker _ticker = createTicker(_tick);
  final _audio = MatchAudio();
  Duration _last = Duration.zero;
  bool _attack = false, _special = false, _block = false;
  double _time = 0;

  late final EmuCharacter? _myChar = () {
    try {
      return characterById(Wallet.instance.selected) ?? characters.first;
    } catch (_) {
      return null;
    }
  }();

  @override
  void initState() {
    super.initState();
    _ticker.start();
    _audio.start();
    ItemColors.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _audio.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 20);
    _last = now;
    _time += dt;
    sim.step(dt, attack: _attack, special: _special, block: _block);
    _attack = false;
    _special = false;
    for (final e in sim.events) {
      switch (e) {
        case 'hit':
          _audio.play('kick', volume: 0.8);
        case 'crit':
          _audio.play('kick');
          _audio.play('ooh', volume: 0.7);
          HapticFeedback.lightImpact();
        case 'special':
          _audio.play('ooh');
          HapticFeedback.mediumImpact();
        case 'ko_them':
          _audio.play('goal');
          HapticFeedback.heavyImpact();
        case 'ko_me':
          _audio.play('groan');
        case 'start':
          _audio.play('whistle');
        case 'end':
          _audio.play('whistle_end');
      }
    }
    sim.events.clear();
    final danger = 1 - min(sim.cur(0).hp / sim.cur(0).maxHp, sim.cur(1).hp / sim.cur(1).maxHp);
    _audio.intensity(danger.toDouble());
    setState(() {});
  }

  void _restart() => setState(() {
    sim = ArenaSim(widget.category, widget.me, widget.rival);
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: const Color(0xFF07080A),
      body: DefaultTextStyle(
        style: TextStyle(fontFamily: AppFonts.family, color: Colors.white),
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _ArenaPainter(theme, _time))),
            SafeArea(
              child: Column(
                children: [
                  _scoreboard(),
                  Expanded(child: _stage()),
                  _needleBar(),
                  const SizedBox(height: 10),
                  _bench(),
                  const SizedBox(height: 10),
                  _controls(),
                  SizedBox(height: 10 + bottomInset * 0),
                ],
              ),
            ),
            if (sim.intro > 0) _intro(),
            if (sim.over) _endView(),
          ],
        ),
      ),
    );
  }

  // -------- skorbord
  Widget _scoreboard() {
    Widget side(int s) {
      final team = s == 0 ? widget.me : widget.rival;
      final pips = [
        for (final f in sim.teams[s])
          Container(
            width: 9,
            height: 9,
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            color: f.ko ? const Color(0xFF3A3944) : team.color,
          ),
      ];
      return Expanded(
        child: Column(
          crossAxisAlignment: s == 0 ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (s == 0 && _myChar != null) ...[
                  CharacterAvatar(_myChar, size: 26, aura: false),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    s == 0 ? 'SEN' : trUpper(team.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 1.4),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(mainAxisSize: MainAxisSize.min, children: pips),
          ],
        ),
      );
    }

    final t = sim.timeLeft.ceil();
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 12, 0),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded, color: Colors.white),
          ),
          Expanded(
            child: CustomPaint(
              painter: PixelFramePainter(edge: const Color(0xFF3A3944), fill: const Color(0xEE0B0A0E), u: 3),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Row(
                  children: [
                    side(0),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Column(
                        children: [
                          Text(
                            '${sim.kos[0]} - ${sim.kos[1]}',
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFFFFE9A8)),
                          ),
                          Text(
                            '${t ~/ 60}:${(t % 60).toString().padLeft(2, '0')}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                    side(1),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -------- sahne: iki kart, can barları, uçan sayılar
  Widget _stage() => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      final fw = min(w * 0.28, h * 0.38);
      final fh = fw * 0.72;
      final groundY = h * 0.86;
      final frame = (_time * 4).floor();
      Widget fighter(int side) {
        final koing = sim.koPause > 0 && sim.koSide == side && sim.koFighter != null;
        final f = koing ? sim.koFighter! : sim.cur(side);
        final shake = f.shake > 0 ? sin(f.shake * 70) * 5 : 0.0;
        final lunge = _lunge(f) * w * 0.2;
        final knock = f.shake * 40;
        final bob = (frame.isOdd ? -1.5 : 0.0);
        final dx = side == 0 ? lunge - knock : -lunge + knock;
        final koK = koing ? (1 - sim.koPause / 0.9).clamp(0.0, 1.0) : 0.0;
        return Positioned(
          left: side == 0 ? w * 0.12 + dx + shake : null,
          right: side == 1 ? w * 0.12 - dx - shake : null,
          top: groundY - fh + bob,
          child: Opacity(
            opacity: 1 - koK * 0.6,
            child: SizedBox(
              width: fw,
              height: fh,
              child: CustomPaint(
                painter: PixelFighterPainter.forItem(
                  f.item,
                  widget.category,
                  fallback: side == 0 ? widget.me.color : widget.rival.color,
                  facingLeft: side == 1,
                  flash: f.flash,
                  frame: frame,
                  ko: koK,
                  shield: side == 0 ? _block : sim.botBlocking,
                ),
              ),
            ),
          ),
        );
      }

      return Stack(
        clipBehavior: Clip.none,
        children: [
          // Üstte dövüş oyunu tarzı can barları
          Positioned(
            left: 14,
            top: 8,
            width: w * 0.43,
            child: _HpBar(f: sim.cur(0), color: widget.me.color, width: w * 0.43),
          ),
          Positioned(
            right: 14,
            top: 8,
            width: w * 0.43,
            child: _HpBar(f: sim.cur(1), color: widget.rival.color, width: w * 0.43, right: true),
          ),
          fighter(0),
          fighter(1),
          for (final fl in sim.floats)
            Positioned(
              left: fl.mine ? w * 0.12 : null,
              right: fl.mine ? null : w * 0.12,
              width: fw,
              top: groundY - fh - 10 - fl.t * 55 + (fl.big ? 0 : 30),
              child: Opacity(
                opacity: (1.1 - fl.t).clamp(0.0, 1.0),
                child: Text(
                  fl.text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: fl.big ? 30 : 16,
                    fontWeight: FontWeight.w900,
                    color: fl.color,
                    shadows: const [Shadow(color: Colors.black, offset: Offset(2, 2))],
                  ),
                ),
              ),
            ),
          if (sim.bannerT > 0)
            Center(
              child: Text(
                sim.banner ?? '',
                style: TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w900,
                  color: theme.accent,
                  shadows: const [Shadow(color: Colors.black, offset: Offset(3, 3))],
                ),
              ),
            ),
          if (sim.koPause > 0)
            Center(
              child: Text(
                theme.ko,
                style: const TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFFFFE15A),
                  shadows: [Shadow(color: Colors.black, offset: Offset(3, 3))],
                ),
              ),
            ),
        ],
      );
    },
  );

  double _lunge(_Fighter f) {
    final cd = f.atkCooldown;
    final k = f.atkCd / cd; // 1 → 0 vurduktan sonra
    return k > 0.75 ? (1 - k) * 4 : (k > 0.5 ? (k - 0.5) * 4 : 0);
  }

  // -------- zamanlama ibresi
  Widget _needleBar() {
    final ready = sim.cur(0).atkCd <= 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: SizedBox(
        height: 26,
        child: CustomPaint(painter: _NeedlePainter(sim.needlePos, ready), size: Size.infinite),
      ),
    );
  }

  // -------- yedekler: dokunarak oyuna sok
  Widget _bench() {
    final team = sim.teams[0];
    return SizedBox(
      height: 58,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < team.length; i++)
            GestureDetector(
              onTap: () {
                if (sim.swapTo(i)) HapticFeedback.selectionClick();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Opacity(
                  opacity: team[i].ko ? 0.3 : (i == sim.active[0] ? 1 : (sim.swapCd > 0 ? 0.55 : 0.9)),
                  child: Stack(
                    children: [
                      PixelPortrait(
                        item: team[i].item,
                        size: 52,
                        edge: i == sim.active[0] ? const Color(0xFFE6B53A) : const Color(0xFF3A3944),
                        u: 2.5,
                      ),
                      if (team[i].ko)
                        const Positioned.fill(
                          child: Center(child: Icon(Icons.close_rounded, color: Colors.redAccent)),
                        ),
                      Positioned(
                        left: 4,
                        right: 4,
                        bottom: 4,
                        child: Container(
                          height: 4,
                          alignment: Alignment.centerLeft,
                          color: Colors.black54,
                          child: FractionallySizedBox(
                            widthFactor: (team[i].hp / team[i].maxHp).clamp(0.0, 1.0),
                            child: Container(color: const Color(0xFF13A86B)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // -------- tuşlar
  Widget _controls() {
    final me = sim.cur(0);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: _PixelButton(
              label: theme.block,
              color: const Color(0xFF1F4FD1),
              icon: 'shield',
              onDown: () => _block = true,
              onUp: () => _block = false,
              active: _block,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: _PixelButton(
              label: theme.attack,
              color: const Color(0xFFD7262E),
              icon: 'sword',
              height: 84,
              fill: me.atkCd <= 0 ? 1 : 1 - me.atkCd / me.atkCooldown,
              onDown: () => _attack = true,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _PixelButton(
              label: theme.special,
              color: const Color(0xFFE6B53A),
              icon: 'flame',
              fill: me.special,
              dim: me.special < 1,
              onDown: () => _special = true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _intro() {
    final n = sim.intro.ceil();
    return Positioned.fill(
      child: Container(
        color: Colors.black54,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.tournament != null)
              Text(
                trUpper(widget.tournament!),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 2.4, color: theme.accent),
              ),
            Text(
              trUpper(theme.title),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 2),
            ),
            const SizedBox(height: 10),
            const PixelVs(size: 70),
            Text(
              '$n',
              style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w900, color: Color(0xFFFFE9A8)),
            ),
            const SizedBox(height: 6),
            const Text(
              'İbre altın bölgedeyken vur · Yedeğe dokunup oyuna sok',
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }

  Widget _endView() {
    final (a, b) = sim.score;
    final win = a > b || (a == b && sim.hpShare(0) > sim.hpShare(1));
    final draw = a == b && (sim.hpShare(0) - sim.hpShare(1)).abs() < 0.001;
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.72),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              draw ? 'BERABERE' : (win ? 'KAZANDIN!' : 'KAYBETTİN'),
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
                color: win ? const Color(0xFFFFE15A) : Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            Text('$a - $b nakavt', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 22),
            if (widget.tournament != null)
              _endButton('Devam', () => Navigator.pop(context, (a, b)))
            else ...[
              _endButton('Rövanş', _restart),
              const SizedBox(height: 10),
              _endButton('Kapat', () => Navigator.pop(context, (a, b)), primary: false),
            ],
          ],
        ),
      ),
    );
  }

  Widget _endButton(String text, VoidCallback onTap, {bool primary = true}) => SizedBox(
    width: 220,
    child: FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        backgroundColor: primary ? const Color(0xFFE6B53A) : const Color(0xFF2A2C33),
        foregroundColor: primary ? const Color(0xFF15110A) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: onTap,
      child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
    ),
  );
}

// ---------------------------------------------------------------- parçalar

/// Kartın fotoğrafı düşük çözünürlükte, keskin piksellerle (emote tarzı).
class PixelPortrait extends StatelessWidget {
  const PixelPortrait({
    super.key,
    required this.item,
    required this.size,
    required this.edge,
    this.shield = false,
    this.u = 4,
  });
  final Item item;
  final double size, u;
  final Color edge;
  final bool shield;

  @override
  Widget build(BuildContext context) {
    final asset = item.image?.asset;
    final inner = asset == null
        ? Container(
            color: edge.withValues(alpha: 0.35),
            alignment: Alignment.center,
            child: Text(
              item.name.characters.first.toUpperCase(),
              style: TextStyle(fontSize: size * 0.4, fontWeight: FontWeight.w900),
            ),
          )
        : Image.asset(
            asset,
            fit: BoxFit.cover,
            cacheWidth: 28,
            filterQuality: FilterQuality.none,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => Container(color: edge.withValues(alpha: 0.35)),
          );
    return CustomPaint(
      foregroundPainter: shield ? _ShieldPainter() : null,
      painter: PixelFramePainter(edge: edge, u: u),
      child: SizedBox(
        width: size,
        height: size,
        child: Padding(
          padding: EdgeInsets.all(u * 1.5),
          child: ClipRect(child: inner),
        ),
      ),
    );
  }
}

class _ShieldPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).inflate(6);
    canvas.drawRect(r, Paint()..color = const Color(0x333FA9F5));
    canvas.drawRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0xCC3FA9F5),
    );
  }

  @override
  bool shouldRepaint(_ShieldPainter o) => false;
}

class _HpBar extends StatelessWidget {
  const _HpBar({required this.f, required this.color, required this.width, this.right = false});
  final _Fighter f;
  final bool right;
  final Color color;
  final double width;

  @override
  Widget build(BuildContext context) {
    final k = (f.hp / f.maxHp).clamp(0.0, 1.0);
    final c = k > 0.5 ? const Color(0xFF13A86B) : (k > 0.25 ? const Color(0xFFF08A24) : const Color(0xFFD7262E));
    const segs = 10;
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: right ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            textDirection: right ? TextDirection.rtl : TextDirection.ltr,
            children: [
              PixelPortrait(item: f.item, size: 30, edge: color, u: 2),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  f.item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    shadows: [Shadow(color: Colors.black, offset: Offset(1, 1))],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Container(
            height: 12,
            padding: const EdgeInsets.all(2),
            color: const Color(0xFF0B0A0E),
            child: Row(
              textDirection: right ? TextDirection.rtl : TextDirection.ltr,
              children: [
                for (var i = 0; i < segs; i++)
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.only(right: 1.5),
                      color: (i + 1) / segs <= k + 0.05 ? c : const Color(0xFF2A2C33),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          // Özel gücü
          Container(
            height: 4,
            color: const Color(0xFF0B0A0E),
            alignment: right ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: f.special,
              child: Container(color: const Color(0xFFE6B53A)),
            ),
          ),
        ],
      ),
    );
  }
}

class _NeedlePainter extends CustomPainter {
  _NeedlePainter(this.pos, this.ready);
  final double pos;
  final bool ready;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final r = Rect.fromLTWH(0, 4, w, h - 8);
    canvas.drawRect(r.inflate(3), Paint()..color = const Color(0xFF0B0A0E));
    canvas.drawRect(r, Paint()..color = const Color(0xFF3A2A2A));
    canvas.drawRect(Rect.fromLTRB(w * 0.22, r.top, w * 0.78, r.bottom), Paint()..color = const Color(0xFF13A86B));
    canvas.drawRect(Rect.fromLTRB(w * 0.4, r.top, w * 0.6, r.bottom), Paint()..color = const Color(0xFFE6B53A));
    canvas.drawRect(Rect.fromLTRB(w * 0.4, r.top, w * 0.6, r.top + 3), Paint()..color = const Color(0xFFFFE9A8));
    final x = pos * w;
    canvas.drawRect(Rect.fromLTWH(x - 4, 0, 8, h), Paint()..color = const Color(0xFF0B0A0E));
    canvas.drawRect(Rect.fromLTWH(x - 2, 1, 4, h - 2), Paint()..color = ready ? Colors.white : const Color(0xFF6B6B78));
  }

  @override
  bool shouldRepaint(_NeedlePainter o) => o.pos != pos || o.ready != ready;
}

class _PixelButton extends StatefulWidget {
  const _PixelButton({
    required this.label,
    required this.color,
    required this.icon,
    required this.onDown,
    this.onUp,
    this.fill = 1,
    this.dim = false,
    this.active = false,
    this.height = 72,
  });
  final String label;
  final Color color;
  final String icon;
  final VoidCallback onDown;
  final VoidCallback? onUp;
  final double fill, height;
  final bool dim, active;

  @override
  State<_PixelButton> createState() => _PixelButtonState();
}

class _PixelButtonState extends State<_PixelButton> {
  bool _down = false;

  void _set(bool v) {
    setState(() => _down = v);
    if (v) {
      widget.onDown();
    } else {
      widget.onUp?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.dim ? Color.lerp(widget.color, const Color(0xFF2A2C33), 0.55)! : widget.color;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: Transform.translate(
        offset: Offset(0, _down ? 3 : 0),
        child: CustomPaint(
          painter: PixelFramePainter(edge: Color.lerp(c, Colors.black, 0.45)!, fill: c, u: 4, glow: widget.active),
          child: SizedBox(
            height: widget.height,
            child: Stack(
              children: [
                if (widget.fill < 1)
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 7,
                    child: Container(
                      height: 5,
                      color: Colors.black45,
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: widget.fill.clamp(0.0, 1.0),
                        child: Container(color: Colors.white),
                      ),
                    ),
                  ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Sprite(widget.icon, size: widget.height * 0.4, cells: 16, shadow: false),
                      Text(
                        widget.label,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                          shadows: [Shadow(color: Colors.black54, offset: Offset(1, 1))],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Arena arka planı: alan türüne göre piksel manzara.
class _ArenaPainter extends CustomPainter {
  _ArenaPainter(this.t, this.time);
  final ArenaTheme t;
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final u = max(3.0, (w / 96).floorToDouble());
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [t.top, t.bottom],
        ).createShader(Offset.zero & size),
    );
    final horizon = h * 0.64;
    void px(double x, double y, Color c, [double s = 1]) =>
        canvas.drawRect(Rect.fromLTWH((x / u).floor() * u, (y / u).floor() * u, u * s, u * s), Paint()..color = c);

    switch (t.deco) {
      case ArenaDeco.savanna:
        // Güneş
        final sun = Offset(w * 0.78, h * 0.18);
        for (var y = -6; y <= 6; y++) {
          for (var x = -6; x <= 6; x++) {
            if (x * x + y * y <= 36) px(sun.dx + x * u, sun.dy + y * u, const Color(0xFFFFF1B8));
          }
        }
        // Uzak akasya ağaçları
        for (final ax in [0.12, 0.42, 0.88]) {
          final bx = w * ax, by = horizon;
          for (var i = 0; i < 9; i++) {
            px(bx, by - i * u, const Color(0xFF5A3A1E));
          }
          for (var x = -6; x <= 6; x++) {
            for (var y = 0; y < 2; y++) {
              px(bx + x * u, by - 9 * u - y * u, const Color(0xFF3E5A1E));
            }
          }
          for (var x = -4; x <= 4; x++) {
            px(bx + x * u, by - 11 * u, const Color(0xFF4E6E26));
          }
        }
      case ArenaDeco.ocean:
        // Işık hüzmeleri ve yükselen kabarcıklar
        for (var i = 0; i < 5; i++) {
          final x = w * (0.1 + i * 0.2) + sin(time * 0.5 + i) * 10;
          canvas.drawPath(
            Path()
              ..moveTo(x, 0)
              ..lineTo(x + 30, 0)
              ..lineTo(x + 80, horizon)
              ..lineTo(x + 20, horizon)
              ..close(),
            Paint()..color = const Color(0x143FA9F5),
          );
        }
        for (var i = 0; i < 18; i++) {
          final y = (h - ((time * (20 + i * 3) + i * 97) % h));
          final x = (i * 53.0) % w + sin(time * 2 + i) * 6;
          px(x, y, const Color(0x88BFE6FF));
        }
        for (var i = 0; i < 7; i++) {
          final bx = w * (0.05 + i * 0.15);
          for (var k = 0; k < 8; k++) {
            px(bx + sin(time * 1.5 + k * 0.6 + i) * u, horizon + h * 0.05 - k * u * 1.2, const Color(0xFF1E7A4A));
          }
        }
      case ArenaDeco.sky:
        for (var i = 0; i < 6; i++) {
          final cx = ((i * 0.37 + time * 0.012 * (1 + i % 3)) % 1.2 - 0.1) * w;
          final cy = h * (0.08 + (i % 3) * 0.14);
          for (var x = -5; x <= 5; x++) {
            for (var y = -1; y <= 1; y++) {
              if ((x.abs() + y.abs() * 3) <= 6) px(cx + x * u * 1.5, cy + y * u * 1.5, Colors.white, 1.5);
            }
          }
        }
      case ArenaDeco.realm:
        final rng = Random(7);
        for (var i = 0; i < 40; i++) {
          final x = rng.nextDouble() * w, y = rng.nextDouble() * horizon;
          final tw = (sin(time * 2 + i) + 1) / 2;
          px(x, y, Color.fromRGBO(255, 240, 200, 0.3 + tw * 0.7));
        }
        // Ay
        final moon = Offset(w * 0.2, h * 0.14);
        for (var y = -5; y <= 5; y++) {
          for (var x = -5; x <= 5; x++) {
            if (x * x + y * y <= 25 && (x - 2) * (x - 2) + y * y > 16)
              px(moon.dx + x * u, moon.dy + y * u, const Color(0xFFFFF1B8));
          }
        }
      case ArenaDeco.generic:
        for (var i = 0; i < 24; i++) {
          final x = (i * 41.0) % w, y = (i * 67.0) % horizon;
          px(x, y, t.accent.withValues(alpha: 0.18 + 0.12 * sin(time + i)));
        }
    }
    // Zemin: piksel karolar
    final ground = Rect.fromLTWH(0, horizon, w, h - horizon);
    canvas.drawRect(ground, Paint()..color = t.ground);
    for (var y = horizon; y < h; y += u * 4) {
      for (var x = ((y / u / 4).floor().isOdd ? u * 4 : 0.0); x < w; x += u * 8) {
        canvas.drawRect(Rect.fromLTWH(x, y, u * 4, u * 4), Paint()..color = t.groundDark.withValues(alpha: 0.35));
      }
    }
    canvas.drawRect(Rect.fromLTWH(0, horizon, w, u), Paint()..color = t.groundDark);
    // Hafif kararma (yazılar okunsun)
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0x33000000));
  }

  @override
  bool shouldRepaint(_ArenaPainter o) => true;
}

/// Testler için: oyuncu hiç oynamazsa bot kazanır; sürekli kritik vuran oyuncu kazanır.
@visibleForTesting
(int, int) debugArenaRun(Category c, MatchTeam a, MatchTeam b, {required bool play, int seed = 1}) {
  final s = ArenaSim(c, a, b, seed: seed);
  var t = 0.0;
  while (!s.over && t < 200) {
    final hit = play && (s.needlePos - 0.5).abs() < 0.08;
    s.step(1 / 60, attack: hit, special: play);
    t += 1 / 60;
  }
  return s.score;
}
