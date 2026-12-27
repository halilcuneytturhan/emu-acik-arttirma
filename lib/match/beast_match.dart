import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/character_duel.dart' show MatchCheer;
import '../app/fonts.dart';
import '../arena/arena_duel.dart' show PixelPortrait;
import '../core/models.dart';
import '../l10n/lang.dart';
import '../widgets/game_joystick.dart';
import '../widgets/game_orb.dart';
import '../widgets/game_tutorial.dart' show PixelButton, PixelCard, PixelCloseButton;
import '../widgets/joy_settings.dart';
import '../widgets/pixel_text.dart';
import '../widgets/sprites.dart';
import '../online/duel_net.dart';
import '../online/match_link.dart';
import 'athlete3d.dart';
import 'beast3d.dart';
import 'combat_pick.dart' show pickOrPlay;
import 'figure3d.dart';
import 'football_match.dart' show MatchTeam;
import 'game_ticker.dart';
import 'kit.dart';
import 'landscape.dart';
import 'match_audio.dart';
import 'match_pause.dart';
import 'player_look.dart';
import 'models3d.dart';
import 'tournament_screen.dart' show trUpper;
import 'tv_score.dart';
import 'venue3d.dart';
import 'view3d.dart';

part 'beast_sim.dart';
part 'hero_fight.dart';
part 'power_fight.dart';

/// Hayvan kategorileri: kart seçmece değil, arenada gerçek zamanlı dövüş.
/// (En hızlılar ve gökyüzü yarış, denizler yüzme olarak kalır.)
bool isBeastCategory(Category c) =>
    c.group.startsWith('Hayvan') && !const {'fastest_animals', 'sky_rulers', 'sea_rulers'}.contains(c.id);

Future<(int, int)?> showBeastMatch(BuildContext context, {required Category category, required MatchTeam me, required MatchTeam rival, String? tournament, MatchLink? link}) =>
    Navigator.of(context).push<(int, int)?>(
      MaterialPageRoute(
        builder: (_) => pickOrPlay(
          me: me,
          rival: rival,
          tournament: tournament,
          link: link,
          title: L('DÖVÜŞÇÜNÜ SEÇ'),
          question: L('Bu maça hangi dövüşçünle çıkıyorsun?'),
          info: (i) {
            final b = Beast(i, category, 0);
            // Kahramanlar arenaya kendi özgün adlarıyla çıkar.
            final own = b.hero != null && !isPowerCategory(category) ? '${b.name} • ' : '';
            return '$own${Lf('GÜÇ {0}', {'0': b.overall.toStringAsFixed(1)})}\n${L(b.kit.bite)} / ${L(b.kit.heavy)} / ${L(b.kit.special)}';
          },
          portrait: (i, size) => BeastPortrait(key: ValueKey('${i.id}$size'), item: i, category: category, size: size),
          play: (a, b) => PausableMatch(link: link, child: BeastMatchScreen(category: category, me: a, rival: b, tournament: tournament, link: link)),
        ),
      ),
    );

/// Dövüşçünün üç boyutlu duruşu (seçim ekranı).
class BeastPortrait extends StatefulWidget {
  const BeastPortrait({super.key, required this.item, required this.category, required this.size});
  final Item item;
  final Category category;
  final double size;

  @override
  State<BeastPortrait> createState() => _BeastPortraitState();
}

class _BeastPortraitState extends State<BeastPortrait> {
  late final _b = Beast(widget.item, widget.category, 0);

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SizedBox(width: widget.size, height: widget.size * (_b.hero == null ? .9 : 1.25), child: ClipRect(child: CustomPaint(painter: _BeastPortraitPainter(_b)))),
  );
}

class _BeastPortraitPainter extends CustomPainter {
  _BeastPortraitPainter(this.b);
  final Beast b;

  @override
  void paint(Canvas canvas, Size size) {
    const a = pi - .6;
    // Koyu renkli dövüşçü siyah kartta kaybolmasın: arkada yumuşak ışık.
    final o = Offset(size.width / 2, size.height * .52), r = size.longestSide * .56;
    canvas.drawCircle(o, r, Paint()..shader = const RadialGradient(colors: [Color(0xCC8FA2C4), Color(0x558FA2C4), Color(0x008FA2C4)]).createShader(Rect.fromCircle(center: o, radius: r)));
    // Fil de karga da çerçeveyi doldurur.
    final px = b.hero != null ? size.height / (b.hero!.has('f') ? 6.2 : 5.7) : min(size.width / (b.look.size * 3.6), size.height / (b.top + (b.look.flies ? 1.2 : 0)));
    final cam = Cam3D(focus: Offset.zero, forward: Offset(cos(a), sin(a)), pitch: .1, dist: 40, focal: px * 40, center: Offset(size.width / 2, size.height * .92));
    b.hero != null ? paintHero(canvas, cam, b, 1) : paintBeast(canvas, cam, b.pos, b.face, b.look, b.pose(1));
  }

  @override
  bool shouldRepaint(_BeastPortraitPainter old) => old.b != b;
}

class BeastMatchScreen extends StatefulWidget {
  const BeastMatchScreen({super.key, required this.category, required this.me, required this.rival, this.tournament, this.seed, this.link});
  final Category category;
  final MatchTeam me, rival;
  final String? tournament;
  final int? seed;

  /// Çevrimiçi: rakibi kendi telefonundan arkadaşın oynar.
  final MatchLink? link;

  @override
  State<BeastMatchScreen> createState() => _BeastMatchScreenState();
}

class _BeastMatchScreenState extends State<BeastMatchScreen> with SingleTickerProviderStateMixin, DuelNet<BeastMatchScreen> {
  late final BeastSim sim = BeastSim(widget.category, widget.me, widget.rival, seed: widget.seed, duo: widget.link != null);
  @override
  MatchLink? get link => widget.link;
  @override
  DuelSim get duel => sim;
  late final GameTicker _loop = GameTicker(_tick);
  final _audio = MatchAudio();
  final _view = _BeastCam();
  Duration _last = Duration.zero;
  Offset _stick = Offset.zero;
  bool _bite = false, _heavy = false, _special = false, _dodge = false;
  double _over = 0;

  Offset _aim = Offset.zero;

  // Misafirin arenası yarım tur dönük: yön ev sahibine ters gider.
  @override
  Map<String, dynamic> pad() => {'j': [net2(-_aim.dx), net2(-_aim.dy)]};

  /// Tuş: bota karşı ve ev sahibinde bu telefonda, misafirde öbür telefonda işler.
  void _press(String k) {
    if (guest && live) {
      if (sim.intro > 0 || waiting) return;
      if (k == 'special' && sim.cur(0).power < 1) sim.deny();
      return tap(k);
    }
    switch (k) {
      case 'bite':
        _bite = true;
      case 'heavy':
        _heavy = true;
      case 'special':
        _special = true;
      case 'dodge':
        _dodge = true;
    }
  }

  @override
  void initState() {
    super.initState();
    allowLandscape(this);
    openDuel();
    _loop.start();
    _audio.start(crowd: false); // doğada ve sokakta seyirci yok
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
    // Nakavtta kısa ağır çekim.
    var left = dt * (sim.slow > 0 ? .35 : 1);
    sim.slow = max(0, sim.slow - dt);
    // Çevrimiçide rakip kendi tuşlarıyla oynar; bilgisayar yalnız bota karşı.
    BeastInput? foe;
    if (guest && live) {
      sim.glide(left);
      left = 0;
    } else if (live) {
      foe = BeastInput(joy: peerStick, bite: tapped('bite'), heavy: tapped('heavy'), special: tapped('special'), dodge: tapped('dodge'));
    }
    while (left > 0) {
      final s = min(1 / 90, left);
      sim.step(s, BeastInput(joy: joy, bite: _bite, heavy: _heavy, special: _special, dodge: _dodge), foe: foe);
      if (foe != null) foe = BeastInput(joy: foe.joy);
      _bite = _heavy = _special = _dodge = false;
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
        case 'roar':
          _audio.play('punch_heavy', volume: .6);
          HapticFeedback.mediumImpact();
        case 'dodge':
          _audio.play('step', volume: .5);
        case 'ko_them':
          MatchCheer.score(true);
          _audio.play('punch_heavy');
          HapticFeedback.heavyImpact();
        case 'ko_me':
          MatchCheer.score(false);
          _audio.play('punch_heavy');
          HapticFeedback.heavyImpact();
        case 'end':
          _audio.play('bell', volume: .9);
      }
    }
    sim.events.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context), me = sim.cur(0);
    return Scaffold(
      backgroundColor: const Color(0xFF0E0E12),
      body: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _BeastPainter(sim, _view, widget.me.color, widget.rival.color, widget.category))),
          scoreboardAt(context, _scoreboard()),
          Positioned(top: pad.top + 12, left: pad.left + 12, child: PixelCloseButton(onTap: () => Navigator.maybePop(context))),
          if (sim.bannerT > 0)
            Positioned(
              top: pad.top + (isLand(context) ? 66 : 86),
              left: 20,
              right: 20,
              child: Opacity(
                opacity: sim.bannerT.clamp(0.0, 1.0),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(sim.banner, style: TextStyle(fontFamily: pixelFont, fontSize: 27, color: const Color(0xFFFFE15A), shadows: const [Shadow(color: Color(0xFF2A1A04), offset: Offset(3, 3))])),
                ),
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
                height: 180 + pad.bottom,
                padding: EdgeInsets.fromLTRB(14, 10, 14, 8 + pad.bottom),
                child: sideRow(
                  context,
                  GameJoystick(size: 128, onChanged: (v) => _stick = v),
                  SizedBox(
                    width: 176,
                    height: 158,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(right: 0, bottom: 0, child: GameOrb(label: L(me.kit.bite), sprite: me.hero == null ? 'paw' : (me.hero!.prop == 's' ? 'sword' : 'glove'), size: 82, ramp: rampRed, onDown: () => _press('bite'))),
                        Positioned(right: 88, bottom: 0, child: GameOrb(label: L(me.kit.heavy), sprite: 'flame', size: 70, ramp: rampOrange, charge: me.stamina, onDown: () => _press('heavy'))),
                        Positioned(right: 96, bottom: 80, child: GameOrb(label: L(me.kit.special), sprite: 'bolt', size: 58, ramp: rampGold, charge: me.power, sweet: me.power >= 1, onDown: () => _press('special'))),
                        Positioned(right: 24, bottom: 90, child: GameOrb(label: L('KAÇ'), sprite: 'up', size: 54, ramp: rampBlue, onDown: () => _press('dodge'))),
                      ],
                    ),
                  ),
                  inset: 14,
                ),
              ),
            ),
          ),
          if (sim.intro > 0) _intro(),
          if (link == null && sim.over && _over > 2.2) Positioned.fill(child: HidePause(child: _endView())),
          ...duelLayers(sim.over && _over > 2.2),
        ],
      ),
    );
  }

  Widget _scoreboard() {
    final a = sim.cur(0), b = sim.cur(1);
    return TvFight(
      colors: (widget.me.color, widget.rival.color),
      names: (trUpper(a.name), trUpper(b.name)),
      points: sim.score,
      health: (a.hp / a.maxHp, b.hp / b.maxHp),
      stamina: (a.power, b.power),
      round: sim.round,
      rounds: BeastSim.rounds,
      clock: tvClock(sim.left.ceil()),
      hot: sim.left <= 10,
    );
  }

  Widget _portrait(Beast b, double size, Color edge) => b.hero == null ? PixelPortrait(item: b.item, size: size, edge: edge, u: 2) : HeroIcon(b.hero!, size: size, edge: edge);

  Widget _intro() => Positioned.fill(
    child: IgnorePointer(
      child: Center(
        child: Text(
          sim.intro > .6 ? '${(sim.intro - .6).ceil()}' : L('DÖVÜŞ!'),
          style: TextStyle(fontFamily: pixelFont, fontSize: 58, color: const Color(0xFFFFE15A), shadows: const [Shadow(color: Color(0xFF2A1A04), offset: Offset(4, 4))]),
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
                sim.byTime ? L('Süre bitti: canı çok olan kazandı') : (isHeroCategory(widget.category) ? (win ? L('Rakibin yenildi') : L('Savaşçın yenildi')) : (win ? L('Rakibin pes etti') : L('Hayvanın pes etti'))),
                style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white70),
              ),
              const SizedBox(height: 8),
              Text('$a - $b', style: TextStyle(fontFamily: pixelFont, fontSize: 37, color: Colors.white)),
              const SizedBox(height: 10),
              for (final f in [...sim.teams[0]]..sort((x, y) => y.dealt.compareTo(x.dealt)))
                if (f.dealt > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: SizedBox(
                      width: 250,
                      child: Row(
                        children: [
                          _portrait(f, 26, widget.me.color),
                          const SizedBox(width: 8),
                          Expanded(child: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white))),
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

// ================================================================ görünüm

/// Dövüşü yandan izleyen kamera: ikisini de kadrajda tutar, ağır ağır döner.
class _BeastCam {
  double? _yaw, _px;
  Offset? _focus;
  Cam3D? cam;
  static double _arc(double a) => atan2(sin(a), cos(a));

  Cam3D shot(Size size, BeastSim s) {
    final land = size.width > size.height;
    final a = s.cur(0), b = s.cur(1), axis = b.pos - a.pos;
    var target = Offset.lerp(a.pos, b.pos, .5)!;
    var yaw = _yaw ?? -pi / 2, wide = axis.distance + a.look.reach + b.look.reach + 2.6;
    if (s.over) {
      final w = s.cur(s.result().$1 > s.result().$2 ? 0 : 1);
      target = w.pos;
      yaw = w.face + pi - .6;
      wide = a.hero != null ? 7.5 : 9.5;
    } else if (axis.distance > .5) {
      final p = Offset(axis.dy, -axis.dx).direction, q = p + pi;
      yaw = _arc(p - yaw).abs() <= _arc(q - yaw).abs() + .05 ? p : q;
      if (_yaw == null) yaw = p; // sen solda başlarsın
    }
    final want = land ? min(size.width * .74 / wide, size.height * .5 / (a.hero != null ? 5.4 : 3.4)) : size.width * .95 / wide;
    final e = CamRig.ease(.035), e2 = CamRig.ease(.07);
    _yaw = _yaw == null ? yaw : _yaw! + _arc(yaw - _yaw!) * e;
    _focus = _focus == null ? target : Offset.lerp(_focus!, target, e2 * 1.4);
    _px = _px == null ? (a.hero != null ? want : min(want, size.width / 9.5)) : _px! + (want.clamp(size.width / 26, size.width / (a.hero != null ? 6.5 : 9.5)) - _px!) * e2;
    final sh = JoySettings.effects ? s.shake * 9 : 0.0;
    const dist = 40.0;
    return cam = Cam3D(
      focus: _focus!,
      forward: Offset(cos(_yaw!), sin(_yaw!)),
      pitch: land ? .25 : .24,
      dist: dist,
      focal: _px! * dist,
      center: Offset(size.width / 2 + sin(s.time * 70) * sh, (land ? size.height * .66 : min(size.height * .56, size.height - 312)) + cos(s.time * 57) * sh),
    );
  }
}

class _BeastPainter extends CustomPainter {
  _BeastPainter(this.sim, this.view, this.c0, this.c1, this.cat);
  final BeastSim sim;
  final _BeastCam view;
  final Color c0, c1;
  final Category cat;

  /// Kategoriye göre arena: kum, orman, yanardağ, tapınak, çayır.
  (Color, Color, Color, bool) get _land => switch (cat.id) {
    'superheroes' || 'supervillains' => (const Color(0xFF565C6A), const Color(0xFF6E7585), const Color(0xFF3B4049), false),
    'superpowers' || 'flawed_powers' => (const Color(0xFF4E5A74), const Color(0xFF687693), const Color(0xFF353C50), false),
    'daily_powers' => (const Color(0xFF9A9488), const Color(0xFFB4AEA0), const Color(0xFF6E8A5A), false),
    'element_powers' => (const Color(0xFF4A3A44), const Color(0xFF6E5560), const Color(0xFF33262E), true),
    'spells' => (const Color(0xFF40386A), const Color(0xFF5C5290), const Color(0xFF262446), true),
    'legendary_items' => (const Color(0xFF7A6C52), const Color(0xFF988868), const Color(0xFF3A3E4A), true),
    'dinosaurs' => (const Color(0xFF6E5540), const Color(0xFF8A6A4C), const Color(0xFF3A5A32), true),
    'mythic_creatures' => (const Color(0xFF5A5670), const Color(0xFF77728E), const Color(0xFF2E2C46), true),
    'insect_army' => (const Color(0xFF6B7F3E), const Color(0xFF86994E), const Color(0xFF3E5A2A), false),
    'cute_animals' || 'pets' => (const Color(0xFF7DB05A), const Color(0xFF93C46C), const Color(0xFF4F8A40), false),
    'dangerous_animals' => (const Color(0xFF8A7448), const Color(0xFFA38A58), const Color(0xFF35602F), true),
    _ => (const Color(0xFFC29A5C), const Color(0xFFD4AE70), const Color(0xFF6E8A3E), false),
  };

  bool get _isCity => const {'superheroes', 'supervillains', 'superpowers', 'flawed_powers', 'daily_powers'}.contains(cat.id);
  static const _runes = {'mythic_creatures': 0xFF7FE0FF, 'dinosaurs': 0xFFFF7A2A, 'element_powers': 0xFFFF7A2A, 'spells': 0xFFC08AFF, 'legendary_items': 0xFFF4D060};

  static const _c = Offset(20, 30);

  static final _trees = () {
    final r = Random(4);
    return [
      for (var i = 0; i < 120; i++)
        (_c + Offset.fromDirection(i * 2.39996, 14.6 + i * .3 + r.nextDouble() * 1.5), 1 + r.nextDouble() * .6, i.isEven),
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final cam = view.shot(size, sim);
    final (ground, light, grass, pine) = _land;
    final city = _isCity;
    _horizon(canvas, size, cam, grass, city);
    const r = BeastSim.radius + .9;
    cam.onGround(canvas, () {
      final o = _c * groundRes;
      canvas.drawCircle(o, (r + .5) * groundRes, Paint()..color = const Color(0x44000000));
      canvas.drawCircle(o, r * groundRes, Paint()..shader = RadialGradient(colors: [light, ground]).createShader(Rect.fromCircle(center: o, radius: r * groundRes)));
      canvas.drawCircle(o, 3.2 * groundRes, Paint()..color = Colors.white.withValues(alpha: .16)..style = PaintingStyle.stroke..strokeWidth = 4);
      // Zemindeki izler: yer belli olsun, hareket hissedilsin
      final rnd = Random(8);
      for (var i = 0; i < 46; i++) {
        final p = _c + Offset.fromDirection(rnd.nextDouble() * 7, sqrt(rnd.nextDouble()) * (r - .6));
        canvas.drawOval(Rect.fromCenter(center: p * groundRes, width: (.4 + rnd.nextDouble()) * groundRes, height: (.2 + rnd.nextDouble() * .4) * groundRes), Paint()..color = (i.isEven ? Colors.black : Colors.white).withValues(alpha: .1));
      }
      if (_runes[cat.id] case final rune?) {
        final glow = Paint()..color = Color(rune).withValues(alpha: .4 + .15 * sin(sim.time * 2))..strokeWidth = 5..strokeCap = StrokeCap.round;
        for (var i = 0; i < 9; i++) {
          final a = i * 2 * pi / 9, p = _c + Offset.fromDirection(a, 7.5), q = p + Offset.fromDirection(a + .5, 2.2);
          canvas.drawLine(p * groundRes, q * groundRes, glow);
          canvas.drawLine(q * groundRes, (q + Offset.fromDirection(a - .4, 1.3)) * groundRes, glow);
        }
      }
      for (final s in [0, 1]) {
        final f = sim.cur(s);
        canvas.drawCircle(f.pos * groundRes, f.look.reach * groundRes * .95, Paint()..color = (s == 0 ? const Color(0xFFFFE15A) : c1).withValues(alpha: .8)..style = PaintingStyle.stroke..strokeWidth = 4);
        // Saldırı hazırlığı: rakibin vuracağı yer kızarır, kaçma vaktin belli olur
        if (f.act == _Act.windup && s == 1) {
          canvas.drawCircle(f.pos * groundRes, (f.look.reach + 1.4) * groundRes, Paint()..color = const Color(0x44FF3A2A));
        }
      }
      for (final w in sim.waves) {
        canvas.drawCircle(w.pos * groundRes, w.age * w.speed * groundRes, Paint()..color = w.color.withValues(alpha: (1 - w.age / w.life).clamp(0.0, 1.0) * .8)..style = PaintingStyle.stroke..strokeWidth = 12);
      }
    });
    final list = DepthList(cam), m = Mesh3D(cam);
    // Arkadaki ağaçlar ve taş çember; kameranın önünü kapatanlar çizilmez.
    final mid = cam.depth(_c);
    if (city) _city(canvas, size, cam, list, m, mid);
    for (final (p, s, k) in city ? const <(Offset, double, bool)>[] : _trees) {
      if (cam.depth(p) < mid + 3) continue;
      final x = cam.at(p).dx;
      if (x < -90 || x > size.width + 90) continue;
      list.add(p, () {
        addTree3d(m, p, s * 1.25, pine: pine && k);
        m.flush(canvas);
      });
    }
    for (var i = 0; i < 40; i++) {
      final a = i * pi / 20, p = _c + Offset.fromDirection(a, r + .25), h = .55 + (i * 7 % 5) * .1;
      if (cam.depth(p) < mid - 9) continue;
      list.add(p, () {
        List<(double, double, double)> sq(double k, double z) => [(p.dx - k, p.dy - k, z), (p.dx + k, p.dy - k, z), (p.dx + k, p.dy + k, z), (p.dx - k, p.dy + k, z)];
        m.hexa(sq(.62, 0), sq(.45, h), i.isEven ? const Color(0xFF8E8778) : const Color(0xFF7A7468));
        m.flush(canvas);
      });
    }
    for (final s in [0, 1]) {
      final f = sim.cur(s);
      list.add(f.pos, () => f.hero != null ? paintHero(canvas, cam, f, sim.time) : paintBeast(canvas, cam, f.pos, f.face, f.look, f.pose(sim.time)));
    }
    for (final d in sim.dust) {
      list.add(d.pos, () {
        final at = cam.at(d.pos, d.z), k = cam.scaleAt(d.pos) * d.r;
        canvas.drawRect(Rect.fromCenter(center: at, width: k, height: k), Paint()..color = d.c.withValues(alpha: (1 - d.age / d.life).clamp(0.0, 1.0)));
      }, bias: -.4);
    }
    list.paint();
    for (final x in sim.rays) {
      final k = (1 - x.age / .4).clamp(0.0, 1.0), a = cam.at(x.from, 3.7), b = cam.at(x.to, 3.2), u = cam.scaleAt(x.from);
      final p = Paint()..strokeCap = StrokeCap.round;
      canvas.drawLine(a, b, p..color = x.color.withValues(alpha: k * .45)..strokeWidth = u * .95 * k);
      canvas.drawLine(a, b, p..color = x.color.withValues(alpha: k)..strokeWidth = u * .5 * k);
      canvas.drawLine(a, b, p..color = Colors.white.withValues(alpha: k)..strokeWidth = u * .2 * k);
    }
    for (final x in sim.slashes) {
      _slash(canvas, cam, x);
    }
    for (final s in [0, 1]) {
      final f = sim.cur(s);
      if (f.stun > 0 && f.hp > 0) {
        for (var i = 0; i < 3; i++) {
          final a = sim.time * 5 + i * 2 * pi / 3;
          final at = cam.at(f.pos + Offset(cos(a), sin(a)) * .7, f.top);
          canvas.drawCircle(at, 4, Paint()..color = const Color(0xFFFFE15A));
        }
      }
    }
    for (final x in sim.floats) {
      final at = cam.at(x.pos, 3 + x.t * 1.6);
      final tp = TextPainter(
        text: TextSpan(text: L(x.text), style: TextStyle(fontFamily: pixelFont, fontSize: x.big ? 26 : 19, color: x.color.withValues(alpha: (1.3 - x.t).clamp(0.0, 1.0)), shadows: const [Shadow(color: Color(0xDD000000), offset: Offset(2, 2))])),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
    }
    paintVignette3d(canvas, size);
  }

  /// Gökyüzü, uzaktaki dağlar ve yer: tribün yok, dövüş doğada ya da sokakta.
  void _horizon(Canvas canvas, Size size, Cam3D cam, Color grass, bool city) {
    final y = cam.center.dy - cam.sinP / cam.cosP * cam.focal;
    final night = const {'mythic_creatures', 'element_powers', 'spells', 'legendary_items'}.contains(cat.id) || (city && cat.id != 'daily_powers');
    final sky = night ? const [Color(0xFF1B2148), Color(0xFF6A5A9A)] : (cat.id == 'dinosaurs' ? const [Color(0xFF6A3A3A), Color(0xFFF0A860)] : const [Color(0xFF4FA3E0), Color(0xFFCFEAF5)]);
    canvas.drawRect(Offset.zero & size, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sky).createShader(Rect.fromLTWH(0, 0, size.width, max(1, y))));
    if (!city) {
      final r = Random(12);
      for (var i = 0; i < 26; i++) {
        final a = i * 2 * pi / 26, w = .14 + r.nextDouble() * .1, h = 11 + r.nextDouble() * 13;
        Offset at(double t, double z) => cam.at(_c + Offset.fromDirection(t, 90), z);
        if (cam.depth(_c + Offset.fromDirection(a, 90)) < cam.dist + 30) continue;
        final base = Color.lerp(grass, sky[1], .55)!;
        canvas.drawPath(Path()..addPolygon([at(a - w, 0), at(a, h), at(a + w, 0)], true), Paint()..color = base);
        canvas.drawPath(Path()..addPolygon([at(a, h), at(a + w, 0), at(a + w * .1, 0)], true), Paint()..color = Color.lerp(base, Colors.black, .14)!);
      }
    }
    canvas.drawRect(Rect.fromLTRB(0, y, size.width, size.height), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(grass, sky[1], .4)!, grass], stops: const [0, .35]).createShader(Rect.fromLTRB(0, y, size.width, max(y + 1, size.height))));
  }

  static final _blocks = () {
    final r = Random(21);
    return [
      for (var ring = 0; ring < 2; ring++)
        for (var i = 0; i < 20; i++)
          (_c + Offset.fromDirection(i * pi / 10 + ring * .16, 19.0 + ring * 11 + r.nextDouble() * 2), 2.0 + r.nextDouble() * 1.1, 6 + r.nextDouble() * 8 + ring * 6, r.nextInt(5)),
    ];
  }();

  /// Kahramanların meydanı: ışıklı pencereli binalar ve sokak lambaları.
  void _city(Canvas canvas, Size size, Cam3D cam, DepthList list, Mesh3D m, double mid) {
    const walls = [Color(0xFF5C6E94), Color(0xFF8A6A72), Color(0xFF6D7A80), Color(0xFF7D6E98), Color(0xFF9A8468)];
    for (final (p, w, h, c) in _blocks) {
      if (cam.depth(p) < mid + 6) continue;
      final x = cam.at(p).dx, half = cam.scaleAt(p) * w * 1.6;
      if (x < -half || x > size.width + half) continue;
      list.add(p, () {
        m.box(Rect.fromCenter(center: p, width: w * 2, height: w * 2), 0, h, walls[c]);
        // Kameraya bakan iki yüzün pencereleri
        for (final (n, t) in const [(Offset(1, 0), Offset(0, 1)), (Offset(-1, 0), Offset(0, -1)), (Offset(0, 1), Offset(-1, 0)), (Offset(0, -1), Offset(1, 0))]) {
          if (n.dx * cam.fx + n.dy * cam.fy > -.12) continue;
          for (var z = 1.2; z < h - 1; z += 2) {
            for (var k = -1; k <= 1; k++) {
              final lit = ((p.dx * 7 + z * 13 + k * 5 + n.dx * 3).floor() % 5).abs() < 3;
              final o = p + n * (w + .02) + t * (k * w * .6), e = t * (w * .2);
              m.poly([(o.dx - e.dx, o.dy - e.dy, z), (o.dx + e.dx, o.dy + e.dy, z), (o.dx + e.dx, o.dy + e.dy, z + 1.1), (o.dx - e.dx, o.dy - e.dy, z + 1.1)], lit ? const Color(0xFFFFD98A) : const Color(0xFF2C3346));
            }
          }
        }
        m.flush(canvas);
      });
    }
    for (var i = 0; i < 10; i++) {
      final p = _c + Offset.fromDirection(i * pi / 5 + .2, 13.4);
      if (cam.depth(p) < mid + 4) continue;
      list.add(p, () {
        m.box(Rect.fromCenter(center: p, width: .25, height: .25), 0, 5.4, const Color(0xFF2A2E38));
        m.box(Rect.fromCenter(center: p, width: .8, height: .8), 5.4, 6, const Color(0xFFFFE9A8));
        m.flush(canvas);
      });
    }
  }

  /// Darbenin izi: üç pençe çizgisi ya da ısırık parlaması.
  void _slash(Canvas canvas, Cam3D cam, _Slash x) {
    final at = cam.at(x.pos, x.z), u = cam.scaleAt(x.pos) * x.r, t = x.age / .28;
    final p = Paint()..color = x.c.withValues(alpha: (1 - t).clamp(0.0, 1.0))..strokeCap = StrokeCap.round;
    if (x.claw) {
      for (var i = -1; i <= 1; i++) {
        final o = Offset(i * u * .42, 0), k = min(1.0, t * 3);
        canvas.drawLine(at + o + Offset(-u * .35, -u * .9), at + o + Offset(-u * .35 + u * .7 * k, -u * .9 + u * 1.8 * k), p..strokeWidth = u * .2 * (1 - t * .6));
      }
    } else {
      for (var i = 0; i < 8; i++) {
        final d = Offset.fromDirection(i * pi / 4 + .3);
        canvas.drawLine(at + d * u * (.35 + t * .7), at + d * u * (.7 + t * 1.1), p..strokeWidth = u * .18 * (1 - t));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BeastPainter old) => true;
}
