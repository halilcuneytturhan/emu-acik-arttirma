import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/fonts.dart';
import '../widgets/pixel_portrait.dart';
import '../core/models.dart';
import '../core/outfit.dart';
import '../core/wallet.dart';
import '../l10n/lang.dart';
import '../online/duel_net.dart';
import '../online/match_link.dart';
import '../widgets/character_duel.dart' show MatchCheer;
import '../widgets/game_joystick.dart';
import '../widgets/game_orb.dart';
import '../widgets/game_tutorial.dart' show PixelButton, PixelCard, PixelCloseButton;
import '../widgets/joy_settings.dart';
import '../widgets/kukla.dart';
import '../widgets/pixel_text.dart';
import '../widgets/sprites.dart' show rampRed, rampOrange, rampGold, rampBlue, rampGreen;
import 'emu_sim.dart';
import 'combat_pick.dart' show pickOrPlay;
import 'football_match.dart' show MatchTeam;
import 'game_ticker.dart';
import 'landscape.dart';
import 'match_audio.dart';
import 'match_pause.dart';
import 'soft3d.dart';
import 'tournament_screen.dart' show trUpper;
import 'tv_score.dart';
import 'venue3d.dart';
import 'view3d.dart';

export 'emu_sim.dart';

part 'emu_body.dart';
part 'emu_paint.dart';

Future<(int, int)?> showEmuMatch(BuildContext context, {required Category category, required MatchTeam me, required MatchTeam rival, String? tournament, MatchLink? link}) =>
    Navigator.of(context).push<(int, int)?>(
      MaterialPageRoute(
        builder: (_) => pickOrPlay(
          me: me,
          rival: rival,
          tournament: tournament,
          link: link,
          title: L('KARAKTERİNİ SEÇ'),
          question: L('Bu maça hangi karakterinle çıkıyorsun?'),
          info: (i) => '${L(EmuFighter(i, category, 0).kit.name)}\n${L(EmuFighter(i, category, 0).kit.desc)}',
          portrait: (i, size) => EmuPortrait(key: ValueKey('${i.id}$size'), item: i, category: category, size: size),
          play: (a, b) => PausableMatch(link: link, child: EmuMatchScreen(category: category, me: a, rival: b, tournament: tournament, link: link)),
        ),
      ),
    );

/// Karakterin üç boyutlu, dövüşe hazır duruşu (seçim ekranı).
class EmuPortrait extends StatefulWidget {
  const EmuPortrait({super.key, required this.item, required this.category, required this.size});
  final Item item;
  final Category category;
  final double size;

  @override
  State<EmuPortrait> createState() => _EmuPortraitState();
}

class _EmuPortraitState extends State<EmuPortrait> {
  late final _f = EmuFighter(widget.item, widget.category, 0)..face = 0;

  @override
  void initState() {
    super.initState();
    emuKukla(_f, () {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SizedBox(width: widget.size, height: widget.size * 1.25, child: CustomPaint(painter: _PortraitPainter(_f, emuKukla(_f)))),
  );
}

class _PortraitPainter extends CustomPainter {
  _PortraitPainter(this.f, this.kukla);
  final EmuFighter f;
  final Kukla? kukla;

  @override
  void paint(Canvas canvas, Size size) {
    const a = pi - .55;
    final px = size.height / 5.4;
    paintEmu(canvas, Cam3D(focus: Offset.zero, forward: Offset(cos(a), sin(a)), pitch: .1, dist: 40, focal: px * 40, center: Offset(size.width / 2, size.height * .94)), f, 1);
  }

  @override
  bool shouldRepaint(_PortraitPainter old) => old.f != f || old.kukla != kukla;
}

class EmuMatchScreen extends StatefulWidget {
  const EmuMatchScreen({super.key, required this.category, required this.me, required this.rival, this.tournament, this.seed, this.link});
  final Category category;
  final MatchTeam me, rival;
  final String? tournament;
  final int? seed;

  /// Çevrimiçi: rakibi kendi telefonundan arkadaşın oynar.
  final MatchLink? link;

  @override
  State<EmuMatchScreen> createState() => EmuMatchScreenState();
}

class EmuMatchScreenState extends State<EmuMatchScreen> with SingleTickerProviderStateMixin, DuelNet<EmuMatchScreen> {
  late final EmuSim sim = EmuSim(widget.category, widget.me, widget.rival, seed: widget.seed)..duo = widget.link != null;
  @override
  MatchLink? get link => widget.link;
  @override
  DuelSim get duel => sim;
  late final GameTicker _loop = GameTicker(_tick);
  final _audio = MatchAudio();
  final _view = _EmuCam();
  Duration _last = Duration.zero;
  Offset _stick = Offset.zero;
  bool _jab = false, _heavy = false, _power = false, _take = false, _guard = false;
  double _over = 0;

  Offset _aim = Offset.zero;

  // Misafirin arenası yarım tur dönük: yön ev sahibine ters gider.
  @override
  Map<String, dynamic> pad() => {'j': [net2(-_aim.dx), net2(-_aim.dy)], 'g': _guard, 'o': sim.cur(0).own};

  /// Tuş: bota karşı ve ev sahibinde bu telefonda, misafirde öbür telefonda işler.
  void _press(String k) {
    if (guest && live) {
      if (sim.intro > 0) return;
      if (k == 'power' && sim.cur(0).power < 1) sim.deny();
      return tap(k);
    }
    switch (k) {
      case 'jab':
        _jab = true;
      case 'heavy':
        _heavy = true;
      case 'power':
        _power = true;
      case 'take':
        _take = true;
    }
  }

  @override
  void initState() {
    super.initState();
    openDuel();
    // Senin olan karakter kendi kıyafeti ve sevinciyle çıkar.
    final f = sim.cur(0);
    if (Wallet.instance.owns(f.id)) {
      f
        ..own = true
        ..outfit = Outfit.mine;
    }
    sim.effects = JoySettings.effects;
    sim.fighters.forEach(emuKukla);
    allowLandscape(this);
    _loop.start();
    _audio.start(crowd: false);
  }

  @override
  void dispose() {
    portraitOnly(this);
    closeDuel();
    _loop.dispose();
    _audio.dispose();
    super.dispose();
  }

  void _tick(Duration t) {
    final dt = ((t - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 20);
    _last = t;
    if (dt <= 0 || waiting) return;
    final cam = _view.cam;
    // Kamera dövüşün etrafında döner: joystick hep ekrandaki yöne göre.
    final joy = cam == null ? _stick : Offset(-cam.fy, cam.fx) * _stick.dx - Offset(cam.fx, cam.fy) * _stick.dy;
    _aim = joy.distance > 1 ? joy / joy.distance : joy;
    var left = dt * (sim.slow > 0 ? .35 : 1);
    sim.slow = max(0, sim.slow - dt);
    // Rakip bağlıysa kendi tuşlarıyla oynar, koptuysa yerine bilgisayar.
    EmuInput? foe;
    if (guest && live) {
      sim.glide(left);
      left = 0;
    } else if (live) {
      sim.cur(1).own = link!.input['o'] == true;
      foe = EmuInput(joy: peerStick, jab: tapped('jab'), heavy: tapped('heavy'), power: tapped('power'), take: tapped('take'), guard: link!.input['g'] == true);
    }
    while (left > 0) {
      final s = min(1 / 90, left);
      sim.step(s, EmuInput(joy: joy, jab: _jab, heavy: _heavy, power: _power, take: _take, guard: _guard), foe: foe);
      if (foe != null) foe = EmuInput(joy: foe.joy, guard: foe.guard);
      _jab = _heavy = _power = _take = false;
      left -= s;
    }
    if (sim.over) _over += dt;
    for (final e in sim.events) {
      switch (e) {
        case 'start':
          _audio.play('bell', volume: .7);
        case 'hit':
          _audio.play('punch', volume: .8);
        case 'heavy':
          _audio.play('punch_heavy');
          HapticFeedback.mediumImpact();
        case 'block':
          _audio.play('block', volume: .8);
        case 'parry':
          _audio.play('racket');
          HapticFeedback.mediumImpact();
        case 'power':
          _audio.play('turn');
          HapticFeedback.mediumImpact();
        case 'gift':
          _audio.play('tick_hi');
        case 'fall':
          _audio.play('whistle', volume: .6);
          HapticFeedback.heavyImpact();
        case 'dodge':
          _audio.play('step', volume: .5);
        case 'ko_them' || 'ko_me':
          MatchCheer.score(e == 'ko_them');
          _audio.play('punch_heavy');
          HapticFeedback.heavyImpact();
        case 'end':
          MatchCheer.star = _star();
          _audio.play('bell', volume: .9);
      }
    }
    sim.events.clear();
    setState(() {});
  }

  /// Oynadığı karakter kendisinin değilse maç sonunda önerilir.
  EmuCharacter? _star() => sim.cur(0).own ? null : sim.cur(0).c;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context), me = sim.cur(0), land = isLand(context);
    return Scaffold(
      backgroundColor: const Color(0xFF9CCBFF),
      body: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _EmuPainter(sim, _view, widget.rival.color))),
          scoreboardAt(context, _scoreboard()),
          Positioned(top: pad.top + 12, left: pad.left + 12, child: PixelCloseButton(onTap: () => Navigator.maybePop(context))),
          if (sim.bannerT > 0)
            Positioned(
              top: pad.top + (land ? 66 : 86),
              left: 20,
              right: 20,
              child: Opacity(
                opacity: sim.bannerT.clamp(0.0, 1.0),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(sim.banner, style: _ink(27, const Color(0xFFFFE15A)))),
              ),
            ),
          if (me.act == EmuAct.pinned)
            Align(
              alignment: const Alignment(0, .12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(L('KURTUL: ART ARDA BAS!'), style: _ink(22, const Color(0xFF7CE38B))),
                  const SizedBox(height: 4),
                  Container(width: 170, height: 10, color: const Color(0xCC14182A), alignment: Alignment.centerLeft, child: FractionallySizedBox(widthFactor: me.grip.clamp(0.0, 1.0), child: Container(color: const Color(0xFF5BE07A)))),
                ],
              ),
            ),
          if (me.act == EmuAct.mount)
            Align(alignment: const Alignment(0, .12), child: Text(L('VUR, VUR!'), style: _ink(24, const Color(0xFFFFB13A)))),
          if (me.combo > 1 && !sim.over)
            Positioned(
              left: pad.left + 16,
              top: pad.top + (land ? 96 : 128),
              child: Transform.scale(
                scale: 1 + max(0, me.comboT - .95) * 2.4,
                alignment: Alignment.centerLeft,
                child: Text(Lf('{0} KOMBO', {'0': me.combo}), style: _ink(24, const Color(0xFFFFB13A))),
              ),
            ),
          Positioned(
            key: const ValueKey('controls'),
            left: 0,
            right: 0,
            bottom: 0,
            child: Opacity(
              opacity: sim.over ? 0 : 1,
              child: Container(
                height: 188 + pad.bottom,
                padding: EdgeInsets.fromLTRB(14, 10, 14, 8 + pad.bottom),
                child: sideRow(
                  context,
                  GameJoystick(size: 128, onChanged: (v) => _stick = v),
                  SizedBox(
                    width: 176,
                    height: 166,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(right: 0, bottom: 0, child: GameOrb(label: L('YUMRUK'), sprite: 'glove', size: 82, ramp: rampRed, onDown: () => _press('jab'))),
                        Positioned(right: 88, bottom: 0, child: GameOrb(label: L('TEKME'), sprite: 'flame', size: 68, ramp: rampOrange, charge: me.stamina, onDown: () => _press('heavy'))),
                        Positioned(right: 108, bottom: 78, child: GameOrb(label: L('ÖZEL GÜÇ'), sprite: 'bolt', size: 66, ramp: rampGold, charge: me.power, sweet: me.power >= 1, onDown: () => _press('power'))),
                        Positioned(right: 50, bottom: 92, child: GameOrb(label: L('KALKAN'), sprite: 'shield', size: 54, ramp: rampBlue, charge: me.guard, onDown: () => _guard = true, onUp: () => _guard = false)),
                        Positioned(right: -6, bottom: 90, child: GameOrb(label: L('YERE AL'), sprite: 'up', size: 54, ramp: rampGreen, charge: me.stamina, onDown: () => _press('take'))),
                      ],
                    ),
                  ),
                  inset: 14,
                ),
              ),
            ),
          ),
          if (sim.intro > 0) _intro(me),
          if (link == null && sim.over && _over > 2.2) Positioned.fill(child: HidePause(child: _endView())),
          ...duelLayers(sim.over && _over > 2.2),
        ],
      ),
    );
  }

  static TextStyle _ink(double size, Color c) => TextStyle(fontFamily: pixelFont, fontSize: size, color: c, shadows: const [Shadow(color: Color(0xFF2A1A04), offset: Offset(2.5, 2.5))]);

  Widget _scoreboard() {
    final a = sim.cur(0), b = sim.cur(1);
    return TvFight(
      colors: (widget.me.color, widget.rival.color),
      names: (trUpper(a.item.trName), trUpper(b.item.trName)),
      points: sim.score,
      health: (a.hp / a.maxHp, b.hp / b.maxHp),
      stamina: (a.stamina, b.stamina),
      round: sim.round,
      rounds: EmuSim.rounds,
      clock: tvClock(sim.left.ceil()),
      hot: sim.left <= 10,
    );
  }

  Widget _portrait(EmuFighter b, double size, Color edge) => PixelPortrait(item: b.item, size: size, edge: edge, u: 2);

  /// Geri sayım; altında karakterinin gücü ne yapar.
  Widget _intro(EmuFighter me) => Positioned.fill(
    child: IgnorePointer(
      child: Align(
        alignment: const Alignment(0, -.35),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(sim.intro > .6 ? '${(sim.intro - .6).ceil()}' : L('DÖVÜŞ!'), style: _ink(58, const Color(0xFFFFE15A))),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 24),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              constraints: const BoxConstraints(maxWidth: 330),
              color: const Color(0xCC14182A),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(L(me.kit.name), textAlign: TextAlign.center, style: _ink(18, const Color(0xFFFFE15A))),
                  const SizedBox(height: 2),
                  Text(L(me.kit.desc), textAlign: TextAlign.center, style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _endView() {
    final (a, b) = sim.result();
    final win = a > b;
    return Container(
      color: const Color(0xCC000000),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: PixelCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(win ? L('KAZANDIN!') : L('KAYBETTİN'), style: TextStyle(fontFamily: pixelFont, fontSize: 28, letterSpacing: 2, color: win ? const Color(0xFFFFE15A) : Colors.white)),
              const SizedBox(height: 6),
              Text(
                sim.byTime ? L('Üç raunt bitti: çok raunt alan kazandı') : Lf('{0} pes etti', {'0': sim.cur(win ? 1 : 0).item.trName}),
                style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white70),
              ),
              const SizedBox(height: 8),
              Text('$a - $b', style: TextStyle(fontFamily: pixelFont, fontSize: 37, color: Colors.white)),
              const SizedBox(height: 10),
              for (final f in sim.fighters)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: SizedBox(
                      width: 250,
                      child: Row(
                        children: [
                          _portrait(f, 26, f.side == 0 ? widget.me.color : widget.rival.color),
                          const SizedBox(width: 8),
                          Expanded(child: Text(f.item.trName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white))),
                          Text(Lf('{0} hasar', {'0': f.dealt.round()}), style: TextStyle(fontFamily: pixelFont, fontSize: 14, color: const Color(0xFFFFE15A))),
                        ],
                      ),
                    ),
                  ),
              const SizedBox(height: 14),
              PixelButton(width: 240, label: trUpper(widget.tournament != null ? L('Devam') : L('Bitir')), onTap: () => Navigator.pop(context, (a, b))),
            ],
          ),
        ),
      ),
    );
  }
}

