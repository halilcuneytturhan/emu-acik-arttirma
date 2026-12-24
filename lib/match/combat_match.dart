import 'dart:async';
import 'dart:math';
import 'game_ticker.dart';

import 'package:flutter/material.dart';
import '../l10n/lang.dart';

import 'tournament_screen.dart' show trUpper;

import '../widgets/game_tutorial.dart' show PixelCard, PixelButton, PixelPanelPainter, PixelCloseButton;

import '../widgets/pixel_text.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../app/fonts.dart';
import '../core/models.dart';
import '../online/match_link.dart';
import '../online/online_verdict.dart';
import '../widgets/game_joystick.dart';
import '../widgets/joy_settings.dart';
import '../widgets/game_orb.dart';
import '../widgets/sprites.dart';
import 'football_match.dart' show MatchTeam, shortName;
import 'landscape.dart';
import 'combat_pick.dart';
import 'match_audio.dart';
import 'figure3d.dart';
import 'player_look.dart';
import 'sideline3d.dart';
import 'tennis_match.dart' show bestOf;
import 'venue3d.dart';
import 'view3d.dart';
import 'venue.dart';
import 'match_pause.dart';

part 'combat_moves.dart';
part 'combat_sim.dart';
part 'combat_body.dart';
part 'combat_scene.dart';

/// Dövüş maçı: futbol gibi tam stat, ortada ring (boks), kafes (MMA), minder
/// (güreş) ya da tatami (judo, taekwondo). Takımların en güçlü dövüşçüleri
/// 3 raunt karşılaşır; nakavt maçı bitirir, yoksa isabet puanı kazanır.
Future<(int, int)?> showCombatMatch(
  BuildContext context, {
  required Category category,
  required MatchTeam me,
  required MatchTeam rival,
  String? tournament,
  MatchLink? link,
}) => Navigator.of(context).push<(int, int)?>(
  MaterialPageRoute(
    // Çevrimiçide seçim, iki telefon bağlanınca maç ekranının içinde yapılır.
    builder: (_) => link == null && me.items.whereType<Item>().length > 1 && rival.items.any((i) => i != null)
        ? CombatPickScreen(me: me, rival: rival, tournament: tournament)
        : PausableMatch(link: link, child: CombatMatchScreen(me: me, rival: rival, tournament: tournament, link: link)),
  ),
);

const _branchCats = {'boxing_stars', 'mma_stars', 'wrestling_stars', 'judo_stars', 'taekwondo_stars'};

/// Dövüş kategorileri: karışık "Dövüş Sporları" + branş başına ayrı kategoriler.
bool isCombatCategory(Category c) => c.id == 'combat_stars' || _branchCats.contains(c.id);

/// Karışık kategoride (boks, MMA, güreş… bir arada) maç öncesi dövüşçü seçilir,
/// futbol takımları gibi; branş kategorilerinde en güçlü dövüşçü çıkar.
bool combatNeedsPick(Category c) => c.id == 'combat_stars';

/// Branş: ringin/minderin tipi, tuş adları, kıyafet.
enum Discipline {
  boxing('BOKS', 'YUMRUK', 'KROŞE'),
  mma('MMA', 'YUMRUK', 'TEKME'),
  wrestling('GÜREŞ', 'KAVRA', 'FIRLAT'),
  judo('JUDO', 'KAVRA', 'FIRLAT'),
  taekwondo('TAEKWONDO', 'TEKME', 'DÖNER'),
  fencing('ESKRİM', 'HAMLE', 'ATAK');

  const Discipline(this.title, this.light, this.heavy);
  final String title, light, heavy;

  static Discipline of(Item? it) {
    final r = '${it?.role ?? ''} ${it?.name ?? ''}'.toLowerCase();
    // Tam kelime: "Muhammad" gibi adlardaki "mma" MMA sayılmasın.
    if (RegExp(r'(^|[^a-zçğıöşü])mma([^a-zçğıöşü]|$)').hasMatch(r)) return mma;
    if (r.contains('güreş') || r.contains('gures')) return wrestling;
    if (r.contains('judo')) return judo;
    if (r.contains('taekwondo')) return taekwondo;
    if (r.contains('eskrim')) return fencing;
    return boxing;
  }

  /// Rahat vuruş mesafesi (m).
  double get apart => this == fencing ? 1.7 : (this == taekwondo ? 1.2 : 1.0);

  /// Vuruşların genel sertliği: maç ortalama iki raunt sürsün.
  double get power => switch (this) { boxing => 0.27, mma => 0.38, taekwondo => 0.4, _ => 0.8 };

  /// Botun hızı: ekranda tuşa basan bir insana denk gelsin.
  double get pace => switch (this) { boxing => 0.82, mma => 0.7, judo => 0.66, wrestling => 1.1, taekwondo => 1.1, fencing => 1.8 };

  bool get grapple => this == wrestling || this == judo;

  /// Yere alma (bacaklara dalış): MMA ve güreşte üçüncü hamle.
  bool get takedown => this == mma || this == wrestling;
  bool get kicksHeavy => this == mma || this == taekwondo;
  bool get kicksLight => this == taekwondo;
  bool get gloves => this == boxing || this == mma;
  bool get sword => this == fencing;
  bool get whiteSuit => this == judo || this == taekwondo || this == fencing;
}

const _ring = 7.0; // ring içi (metre)
const _rounds = 3;
const _roundSec = 30.0;
const _breakSec = 4.2;

/// Nakavttan sonra: önce olduğu gibi, sonra ağır çekim tekrar.
const _koSec = 5.6;

// ======================================================================= ekran

class CombatMatchScreen extends StatefulWidget {
  const CombatMatchScreen({super.key, required this.me, required this.rival, this.tournament, this.link});
  final MatchTeam me, rival;
  final String? tournament;

  /// Çevrimiçi: iki telefon aynı maçı görür. Maçı host (küçük koltuk)
  /// yönetir; misafir yalnız hareketini ve tuşlarını yollar.
  final MatchLink? link;

  /// Ekran görüntüsü testleri: belirli bir anı sabitler (bkz. [_CSim._pose]).
  @visibleForTesting
  static String? debugScene;

  @override
  State<CombatMatchScreen> createState() => _CombatMatchScreenState();
}

class _CombatMatchScreenState extends State<CombatMatchScreen> with SingleTickerProviderStateMixin {
  // Misafir: kendi bakışıyla kurulur ama ring/branş hostun dövüşçüsünden gelir.
  late _CSim sim = _newSim(widget.me, widget.rival);
  _CSim _newSim(MatchTeam me, MatchTeam rival) =>
      widget.link != null && !widget.link!.host ? _CSim(me, rival, discipline: Discipline.of(bestOf(rival))) : _CSim(me, rival);
  late final GameTicker _loop = GameTicker(_tick);
  final _audio = MatchAudio();
  Duration _last = Duration.zero;
  Offset _stick = Offset.zero, _joy = Offset.zero;
  final _replay = _FightReplay();
  double _aimT = 0;

  /// Maç biteli kaç saniye oldu: önce hakem töreni, sonra kart.
  double _shownOver = 0;
  bool get _cardUp => sim.over && _shownOver > _View.cerCard;
  bool _light = false, _heavy = false, _block = false, _take = false;

  // ------------------------------------------------------------ çevrimiçi
  bool _offline = false;

  /// Çevrimiçi maç erken bitti: 'disconnect' ya da 'noshow'.
  String? _cut;
  MatchLink? get _link => _offline ? null : widget.link;
  bool get _guest => _link != null && !_link!.host;
  int _lights = 0, _heavies = 0, _seenL = 0, _seenH = 0, _takes = 0, _seenT = 0;
  Timer? _net;

  // Dövüşçü seçimi: iki taraf da seçtiğinin kimliğini mesajlarına ('pk') ekler
  // ('' = henüz seçmedi). 'pk' göndermeyen eski sürüm seçemez: onunla eskisi
  // gibi iki taraf da en güçlüsüyle çıkar.
  late bool _picking = widget.link != null;
  Item? _myPick;
  String? _peerPick;
  double _pickLeft = 25;

  void _pick(Item f) {
    if (!_picking || _myPick != null) return;
    HapticFeedback.mediumImpact();
    setState(() => _myPick = f);
    _tryStart();
  }

  /// Karşıdan gelen mesaj: rakibin seçimi.
  void _hearPick(Map<String, dynamic> m) {
    if (!_picking || m.isEmpty) return;
    final pk = m['pk'];
    if (pk is! String) {
      setState(() => _picking = false);
      return;
    }
    _peerPick = pk;
    _tryStart();
  }

  /// İki seçim de belliyse maç o dövüşçülerle kurulur.
  void _tryStart() {
    final mine = _myPick, theirs = _peerPick;
    if (!_picking || mine == null || theirs == null || theirs.isEmpty) return;
    final foe = widget.rival.items.whereType<Item>().where((i) => i.id == theirs).firstOrNull ?? bestOf(widget.rival);
    setState(() {
      sim = _newSim(widget.me.withLead(mine), foe == null ? widget.rival : widget.rival.withLead(foe))..remote = widget.link!.host;
      _picking = false;
    });
  }

  void _pickTick(double dt) {
    if (_link?.host ?? false) _hearPick(_link!.input);
    if (!_picking || _peerPick == null || _myPick != null) return;
    final mine = widget.me.items.whereType<Item>().toList();
    _pickLeft -= dt;
    // Tek dövüşçün varsa ya da süre dolduysa seçim kendiliğinden yapılır.
    final auto = mine.length < 2 || _pickLeft <= 0 ? bestOf(widget.me) : null;
    if (auto != null) {
      _pick(auto);
    } else if (mine.isEmpty) {
      _picking = false;
    }
  }

  void _openLink() {
    final l = widget.link!;
    sim.remote = l.host;
    l.onChange = () {
      if (mounted) setState(() {});
    };
    l.onState = l.host
        ? null
        : (st) {
            if (_offline || !mounted) return;
            _hearPick(st);
            if (!_picking) sim.apply(st);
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
        l.sendState({...sim.snapshot(), 'pk': _myPick?.id ?? ''});
      } else {
        // Misafirin yönü hostun ringinde terstir.
        l.sendInput({'j': [-_joy.dx, -_joy.dy], 'l': _lights, 'h': _heavies, 't': _takes, 'b': _block, 'pk': _myPick?.id ?? ''});
      }
    });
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
    if (sim.over) {
      final was = _shownOver;
      _shownOver += dt;
      if (was < _View.cerRaise && _shownOver >= _View.cerRaise) {
        // Hakem kolu kaldırdı
        _audio.play(winner == 0 ? 'goal' : 'applause', volume: 0.8);
        HapticFeedback.mediumImpact();
      }
    }
    final l = _link;
    if (l != null && !l.started) {
      setState(() {});
      return; // rakip bekleniyor
    }
    if (l != null && _picking) {
      _pickTick(dt);
      setState(() {});
      return; // dövüşçüler seçiliyor
    }
    if (l != null && l.host) {
      final inp = l.input;
      final j = inp['j'] as List?;
      sim.rJoy = j == null ? Offset.zero : Offset((j[0] as num).toDouble(), (j[1] as num).toDouble());
      sim.rBlock = inp['b'] == true;
      final nl = (inp['l'] as num?)?.toInt() ?? 0, nh = (inp['h'] as num?)?.toInt() ?? 0;
      if (nl > _seenL) {
        _seenL = nl;
        sim.rLight = true;
      }
      if (nh > _seenH) {
        _seenH = nh;
        sim.rHeavy = true;
      }
      final nt = (inp['t'] as num?)?.toInt() ?? 0;
      if (nt > _seenT) {
        _seenT = nt;
        sim.rTake = true;
      }
    }
    // Kamera dövüşün etrafında döner: joystick hep ekrandaki yöne göre
    final cam = sim.view.cam;
    if (CombatMatchScreen.debugScene != null) sim._pose(CombatMatchScreen.debugScene!);
    _joy = JoySettings.view3d && cam != null ? Offset(-cam.fy, cam.fx) * _stick.dx - Offset(cam.fx, cam.fy) * _stick.dy : landJoy(context, _stick);
    // Kısa süre tutulur: misafirin yönü hosta saniyede 20 kez gider.
    _aimT = _light || _heavy || _take ? 0.07 : max(0, _aimT - dt);
    if (_aimT > 0) {
      // Vururken ekranda yukarı hep kafa, aşağı hep gövde/bacak demektir;
      // dövüşçün ekranın hangi yanında olursa olsun.
      final d = sim.axisOf(sim.me), u = d / max(0.01, d.distance);
      var fw = _joy.dx * u.dx + _joy.dy * u.dy;
      // Yerde yana itmek hangi açıdan bakılırsa bakılsın yana sayılır (Kimura)
      if (sim.foe.ground > 0) fw = _stick.dx.abs() * (fw < 0 ? -1 : 1);
      _joy = u * fw - Offset(u.dy, -u.dx) * _stick.dy;
    }
    if (_guest) {
      // Misafir hesaplamaz: maçı hosttan alır, basışlarını sayar.
      if (_light) _lights++;
      if (_heavy) _heavies++;
      if (_take) _takes++;
      _light = _heavy = _take = false;
      sim.glide(dt);
    } else {
      var left = dt;
      while (left > 0) {
        final s = min(1 / 120, left);
        sim.step(s, _joy, light: _light, heavy: _heavy, block: _block, take: _take);
        _light = _heavy = _take = false;
        left -= s;
      }
    }
    if (l != null && l.host) sim.share();
    _replay.tick(sim, dt);
    sim.view.tick(sim, dt);
    for (final e in sim.events) {
      switch (e) {
        case 'bell':
          _audio.play('bell', volume: 0.8);
        case 'hit':
          _audio.play('punch', volume: 0.8);
          _audio.play('ooh', volume: 0.15);
        case 'hit_heavy':
          _audio.play('punch_heavy', volume: 1);
          _audio.play('ooh', volume: 0.45);
          HapticFeedback.mediumImpact();
        case 'block':
          _audio.play('block', volume: 0.6);
        case 'dodge':
          _audio.play('step', volume: 0.5);
        case 'slam':
          _audio.play('punch_heavy', volume: 0.9);
          _audio.play('ooh', volume: 0.6);
          HapticFeedback.mediumImpact();
        case 'knockdown' || 'ko':
          _audio.play('goal', volume: 0.9);
          HapticFeedback.heavyImpact();
        case 'knocked' || 'concede':
          _audio.play('groan', volume: 0.6);
          HapticFeedback.heavyImpact();
        case 'end':
          _audio.play('bell', volume: 0.9);
          _audio.play('applause', volume: 0.7);
      }
    }
    sim.events.clear();
    final close = (sim.me.pos - sim.foe.pos).distance < 1.6, hot = sim.f.any((x) => x.lock > 0 || x.rocked || x.down);
    _audio.intensity(hot ? 1 : (close ? 0.7 : 0.35));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final d = sim.disc, lb = _labels();
    return Scaffold(
      backgroundColor: const Color(0xFF0E0E12),
      body: Stack(
        children: [
          Positioned.fill(child: sportCanvas(context, (_) => _RingPainter(_replay.ghost ?? sim, widget.me.color, widget.rival.color, ghost: _replay.ghost != null), 0)),
          scoreboardAt(context, _scoreboard()),
          Positioned(
            top: pad.top + 12,
            left: pad.left + 12,
            child: PixelCloseButton(onTap: () => Navigator.pop(context)),
          ),
          if (_replay.ghost == null) ...hints(context),
          if (sim.banner > 0 && sim.bannerText != null && _replay.ghost == null)
            Positioned(
              top: pad.top + (isLand(context) ? 66 : 76),
              left: 0,
              right: 0,
              child: Center(
                child: Opacity(
                  opacity: sim.banner.clamp(0.0, 1.0),
                  child: Text(
                    Lb(sim.bannerText!),
                    style: TextStyle(fontFamily: pixelFont, 
                      fontSize: 27,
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
            // Tekrarda ve maç bitince tuşlar gizlenir (kaldırılmaz: basılı parmak kopmasın)
            child: Opacity(opacity: _replay.ghost != null || sim.over || sim.koWinner != null ? 0 : 1, child: Container(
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
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: GameOrb(label: lb.$1, sprite: 'glove', size: 82, ramp: rampRed, onDown: () => _light = true),
                        ),
                        Positioned(
                          right: 88,
                          bottom: 0,
                          child: GameOrb(
                            label: lb.$2,
                            sprite: 'flame',
                            size: 70,
                            ramp: rampOrange,
                            charge: sim.me.stamina,
                            onDown: () => _heavy = true,
                          ),
                        ),
                        if (d.takedown)
                          Positioned(
                            right: 96,
                            bottom: 80,
                            child: GameOrb(label: lb.$3, sprite: 'up', size: 54, ramp: rampGold, onDown: () => _take = true),
                          ),
                        Positioned(
                          right: 24,
                          bottom: 90,
                          child: GameOrb(
                            label: L('BLOK'),
                            sprite: 'shield',
                            size: 54,
                            ramp: rampBlue,
                            onDown: () => _block = true,
                            onUp: () => _block = false,
                          ),
                        ),
                      ],
                    ),
                  ),
                inset: 14,
              ),
            )),
          ),
          if (_link != null && !_link!.started)
            Positioned.fill(
              child: ColoredBox(
                color: const Color(0xDD101014),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFFFF5A5A))),
                      const SizedBox(height: 16),
                      Text(
                        _link?.connected == false ? L('Bağlanılıyor…') : 'Rakip bekleniyor… ${_link?.waitLeft ?? 0} sn',
                        style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                      const SizedBox(height: 6),
                      Text(L('Aynı ringde karşılaşacaksınız'), style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 13, color: Colors.white70)),
                    ],
                  ),
                ),
              ),
            ),
          if (_replay.ghost != null) Positioned.fill(child: _replayView()),
          if (sim.intro > 0 && !_picking && (_link == null || _link!.started)) introCard(context),
          if (_picking && (_link?.started ?? false) && _peerPick != null && _cut == null)
            Positioned.fill(
              child: HidePause(
                child: OnlineFighterPick(me: widget.me, rival: widget.rival, host: widget.link!.host, left: max(0, _pickLeft.ceil()), picked: _myPick, onPick: _pick),
              ),
            ),
          if (sim.over && !_cardUp && _cut == null) ...[
            verdictBanner(context),
            // Dokununca tören geçilir; ilk anda sayılmaz (hâlâ tuşa basan parmak)
            Positioned.fill(
              top: MediaQuery.paddingOf(context).top + 64,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (_shownOver > 1) setState(() => _shownOver = _View.cerCard + 0.1);
                },
              ),
            ),
          ],
          if (_cardUp) Positioned.fill(child: HidePause(child: _endView())),
          if (widget.link != null && (_cut != null || _cardUp))
            Positioned.fill(
              child: Builder(builder: (_) {
                final (a, b) = sim.result();
                return OnlineVerdict(link: widget.link!, mine: _cut == 'noshow' ? 1 : a, theirs: _cut == 'noshow' ? 0 : b, reason: _cut ?? 'final');
              }),
            ),
        ],
      ),
    );
  }

  /// Futboldaki gibi isimler üstte: isim, can ve güç barları, raunt ve süre.
  Widget _scoreboard() {
    Widget side(MatchTeam team, _F x, bool left) {
      final hp = (x.hp / x.maxHp).clamp(0.0, 1.0);
      // Piksel can çubuğu: 12 blok, emote tarzı
      Widget bar(double v, Color c, double h) => Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: left ? TextDirection.ltr : TextDirection.rtl,
        children: [
          for (var i = 0; i < 12; i++)
            Container(width: 8, height: h, margin: const EdgeInsets.only(right: 1.5), color: i < (v * 12).ceil() ? c : const Color(0xFF2A2A30)),
        ],
      );
      return Column(
        crossAxisAlignment: left ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!left) Text('${x.points}', style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white70)),
              if (!left) const SizedBox(width: 6),
              Container(width: 4, height: 15, color: team.color),
              const SizedBox(width: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 96),
                child: Text(
                  shortName(x.name).toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  // Düz yazı tipi: piksel yazıda S ve Z ters gibi görünüyordu.
                  style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 15, height: 1, fontWeight: FontWeight.w900, color: left ? const Color(0xFFFFE15A) : Colors.white),
                ),
              ),
              if (left) const SizedBox(width: 6),
              if (left) Text('${x.points}', style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white70)),
            ],
          ),
          const SizedBox(height: 3),
          bar(hp, Color.lerp(const Color(0xFFE53935), const Color(0xFF5FD35F), hp)!, 8),
          const SizedBox(height: 1.5),
          bar(x.stamina, const Color(0xFFFFB13A), 3),
        ],
      );
    }

    return CustomPaint(
      painter: PixelPanelPainter(2.5, const Color(0xF0141019), rampGold, thin: true),
      child: Padding(
      padding: const EdgeInsets.fromLTRB(9, 6, 9, 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          side(widget.me, sim.me, true),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${sim.resting ? max(1, sim.pause.ceil()) : sim.clock.ceil()}', style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900, fontSize: 26, height: 1, color: Color(0xFFFFB13A))),
                Text(Lf('RAUNT {n}', {'n': '${sim.round}/$_rounds'}), style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white60)),
              ],
            ),
          ),
          side(widget.rival, sim.foe, false),
        ],
      ),
      ),
    );
  }

  /// Ne yapabileceğine göre tuş adları: yerde, kavramada ve ayakta farklı.
  (String, String, String) _labels() {
    final d = sim.disc, me = sim.me, foe = sim.foe;
    // Joystick yukarı/aşağı iken tuş nereye vuracağını söyler
    final dy = _stick.dy, aim = dy.abs() < 0.45 || dy.abs() < _stick.dx.abs() * 0.8 ? 0 : (dy < 0 ? 1 : -1);
    if (me.lock > 0) return (L('SIK!'), L('SIK!'), L('SIK!'));
    if (me.ground > 0 || foe.lock > 0) return (L('KURTUL'), L('KURTUL'), foe.lock <= 0 && d == Discipline.mma ? L('TERS DÖN') : L('KURTUL'));
    if (foe.grip > 0) return (L('KURTUL'), L('ÇEVİR'), L('KURTUL'));
    if (foe.ground > 0) {
      return switch (d) {
        Discipline.mma => (L(aim < 0 ? 'CİĞER' : 'KAFA'), L(aim < 0 ? 'KABURGA' : 'DİRSEK'), L(aim == 0 && _stick.distance <= 0.5 ? 'BOĞMA' : _CSim.lockFor(aim, true).label)),
        Discipline.wrestling => (L('ÇEVİR'), L('TUŞLA'), L('TUŞLA')),
        _ => (L('TUTUŞ'), L('TUTUŞ'), L('KİLİT')),
      };
    }
    if (me.grip > 0) return (L('ÇEK'), L('FIRLAT'), L('YERE AL'));
    if (aim != 0 && (d == Discipline.boxing || d == Discipline.mma || d == Discipline.taekwondo)) {
      return switch ((d, aim > 0)) {
        (_, true) => (L('KAFA'), L('KAFA'), L('YERE AL')),
        (Discipline.mma, _) => (L('CİĞER'), L('BACAK'), L('YERE AL')),
        (Discipline.boxing, _) => (L('GÖVDE'), L('CİĞER'), L('YERE AL')),
        _ => (L('GÖVDE'), L('BALTA TEKME'), L('YERE AL')),
      };
    }
    return (L(d.light), L(d.heavy), L('YERE AL'));
  }

  Widget _replayView() => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(_replay.skip),
    child: Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.only(bottom: 26 + MediaQuery.paddingOf(context).bottom),
        child: Text(L('TEKRAR · geçmek için dokun'), style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Colors.black, blurRadius: 4)])),
      ),
    ),
  );

  Widget _endView() {
    final (a, b) = sim.result();
    final win = a > b;
    return Container(
      color: const Color(0xCC000000),
      alignment: Alignment.center,
      child: FittedBox(fit: BoxFit.scaleDown, child: PixelCard(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            win ? L('KAZANDIN!') : L('KAYBETTİN'),
            style: TextStyle(fontFamily: pixelFont, fontSize: 28, letterSpacing: 2, color: win ? const Color(0xFFFFE15A) : Colors.white),
          ),
          const SizedBox(height: 6),
          Text(
            verdictText(),
            style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white54, letterSpacing: 2),
          ),
          const SizedBox(height: 8),
          Text('$a - $b', style: TextStyle(fontFamily: pixelFont, fontSize: 37, )),
          const SizedBox(height: 6),
          fightCard(),
          const SizedBox(height: 16),
          PixelButton(width: 240, label: trUpper(widget.tournament != null ? L('Devam') : L('Bitir')), onTap: () => Navigator.pop(context, (a, b))),
        ],
      ))),
    );
  }
}

// ======================================================================= ring

class _RingPainter extends CustomPainter {
  _RingPainter(this.sim, this.c0, this.c1, {this.ghost = false});

  /// Ağır çekim tekrar mı? (yakın ve alçak kamera)
  final bool ghost;
  final _CSim sim;
  final Color c0, c1;

  // ---------------------------------------------------------------- 3 boyut
  static const _k = 3.7;
  static Offset _f(Offset p) => const Offset(20, 30) + (p - const Offset(_ring / 2, _ring / 2)) * _k;

  /// Ring zemininin yerden yüksekliği.
  double get _floor => switch (sim.disc) {
    Discipline.boxing => 2.2,
    Discipline.mma => 1.8,
    _ => 0.4,
  };

  static List<Offset> _oct(double h) {
    final k = h * 0.42;
    return [for (final (x, y) in [(-k, -h), (k, -h), (h, -k), (h, k), (k, h), (-k, h), (-h, k), (-h, -k)]) const Offset(20, 30) + Offset(x, y)];
  }

  /// Ringin ipleri ve köşe direkleri ya da kafes teli. [near]: kameraya yakın
  /// kenarlar (dövüşçülerin önünde, daha saydam).
  void _fence3d(Canvas canvas, Cam3D cam, double z, {required bool near}) {
    final box = sim.disc == Discipline.boxing;
    final h = _ring / 2 * _k + (box ? 0.3 : 1.2);
    final pts = box ? [for (final (x, y) in [(-h, -h), (h, -h), (h, h), (-h, h)]) const Offset(20, 30) + Offset(x, y)] : _oct(h);
    final mid = cam.depth(const Offset(20, 30));
    const corner = [Color(0xFFD7262E), Colors.white, Color(0xFF1F4FD1), Colors.white];
    final hi = box ? 3.6 : 5.0;
    for (var i = 0; i < pts.length; i++) {
      final a = pts[i], b = pts[(i + 1) % pts.length];
      // Köşe direği
      if ((cam.depth(a) < mid) == near) {
        // Kameraya yakın direk saydam: dövüşün önünü kapatmasın
        final see = near ? 0.35 : 1.0;
        line3d(canvas, cam, a, z, a, z + hi + 0.2, box ? 0.55 : 0.4, (box ? const Color(0xFF26262E) : const Color(0xFF111114)).withValues(alpha: see), cap: near ? StrokeCap.butt : StrokeCap.round);
        if (box) line3d(canvas, cam, a, z + 0.6, a, z + hi - 0.2, 0.85, corner[i].withValues(alpha: see), cap: StrokeCap.butt);
      }
      final isNear = cam.depth(Offset.lerp(a, b, 0.5)!) < mid - 0.5;
      if (isNear != near) continue;
      final alpha = near ? 0.4 : 1.0;
      if (box) {
        for (final (zz, col) in [(1.1, const Color(0xFFD7262E)), (2.1, Colors.white), (3.1, const Color(0xFF1F4FD1))]) {
          line3d(canvas, cam, a, z + zz, b, z + zz, 0.2, col.withValues(alpha: alpha));
        }
        continue;
      }
      final mesh = Paint()
        ..color = Color.fromRGBO(20, 20, 26, near ? 0.13 : 0.6)
        ..strokeWidth = 1;
      const n = 14;
      for (var k = -5; k <= n; k++) {
        final t0 = k / n, t1 = (k + 5) / n;
        for (final flip in [false, true]) {
          // Baklava örgüsü: kenara taşan uçlar kırpılır
          final s0 = max(0.0, t0), s1 = min(1.0, t1);
          if (s0 >= s1) continue;
          double zz(double t) => (t - t0) / (t1 - t0) * hi;
          final z0 = flip ? hi - zz(s0) : zz(s0), z1 = flip ? hi - zz(s1) : zz(s1);
          canvas.drawLine(cam.at(Offset.lerp(a, b, s0)!, z + z0), cam.at(Offset.lerp(a, b, s1)!, z + z1), mesh);
        }
      }
      line3d(canvas, cam, a, z + hi, b, z + hi, 0.4, const Color(0xFFD7262E).withValues(alpha: near ? 0.22 : 1));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (sim.shake > 0) {
      final k = sim.shake * 18;
      canvas.translate(sin(sim.time * 90) * k, cos(sim.time * 70) * k);
    }
    if (view3dOn) return paint3d(canvas, size);
    final excite = sim.banner > 0 || sim.shake > 0 ? 0.8 : ((sim.me.pos - sim.foe.pos).distance < 1.5 ? 0.25 : 0);
    final (field, _) = paintFootballStadium(
      canvas,
      size,
      c0: c0,
      c1: c1,
      time: sim.time,
      surface: const Color(0xFF17171C),
      excite: excite.toDouble(),
      crowd: CrowdStyle.fight,
      stand: const Color(0xFF111116),
    );
    // Ring alanın ortasında; üstte/altta hakem masası ve ring kenarı koltukları.
    final s = min(field.width / (_ring + 1.5), field.height / (_ring + 5.5));
    final o = Offset(field.center.dx - _ring * s / 2, field.center.dy - _ring * s / 2);
    Offset w(Offset p) => o + p * s;
    final ring = Rect.fromLTWH(o.dx, o.dy, _ring * s, _ring * s);
    // Spot ışığı
    canvas.drawCircle(
      ring.center,
      ring.width * 0.95,
      Paint()..shader = RadialGradient(colors: const [Color(0x33FFF4D0), Color(0x00FFF4D0)]).createShader(Rect.fromCircle(center: ring.center, radius: ring.width * 0.95)),
    );
    _ringside(canvas, field, ring, s);
    switch (sim.disc) {
      case Discipline.boxing:
        _boxingRing(canvas, ring, s);
      case Discipline.mma:
        _cage(canvas, ring, s, under: true);
      case Discipline.wrestling:
        _wrestlingMat(canvas, ring, s);
      case Discipline.judo || Discipline.taekwondo:
        _tatami(canvas, ring, s);
      case Discipline.fencing:
        _piste(canvas, ring, s);
    }
    // Hakem: dövüşçülerin karşı tarafında
    final mid = Offset.lerp(sim.me.pos, sim.foe.pos, 0.5)!;
    final axis = sim.foe.pos - sim.me.pos;
    final n = axis.distance > 0 ? Offset(-axis.dy, axis.dx) / axis.distance : const Offset(1, 0);
    // Hakem kenarda durur: dövüşçülerin yanında, ortada değil, iplere yakın.
    var ref = mid + n * 2.6;
    if (ref.dx < 0.5 || ref.dx > _ring - 0.5 || ref.dy < 0.5 || ref.dy > _ring - 0.5) ref = mid - n * 2.6;
    ref = Offset(ref.dx.clamp(0.5, _ring - 0.5), ref.dy.clamp(0.6, _ring - 0.5));
    final v = sim.view;
    if (v.ceremony) ref = const Offset(_ring / 2, _ring / 2) + v.camF * 0.06;
    Offset spot(_F x) => v.ceremony ? v.cerSpot(x).$1 : x.pos;
    ref = sim.refPos = Offset.lerp(sim.refPos ?? ref, ref, 0.06)!; // yavaşça yürür
    final draw = <(double, VoidCallback)>[
      if (!sim.resting) (ref.dy, () => upright(canvas, w(ref), () => referee(canvas, flatCam(ref, w(ref), s), ref, 0))),
      for (final x in sim.f) (spot(x).dy, () => upright(canvas, w(spot(x)), () => fighter(canvas, flatCam(spot(x), w(spot(x)), s), x, 0))),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    for (final d in draw) {
      d.$2();
    }
    if (sim.disc == Discipline.mma) _cage(canvas, ring, s, under: false);
    if (sim.disc == Discipline.boxing) _ropes(canvas, ring, s, front: true);
    // Darbe kıvılcımları
    for (final (p, t, heavy) in sim.sparks) {
      burst(canvas, w(p) - uprightDir(Offset(0, s * 1.1)), t, heavy, s);
    }
  }

  void _ringside(Canvas c, Rect field, Rect ring, double s) {
    // Hakem/basın masası (alt) ve ring kenarı koltukları
    final table = Rect.fromCenter(center: Offset(ring.center.dx, ring.bottom + s * 1.35), width: ring.width * 0.7, height: s * 0.7);
    c.drawRect(table, Paint()..color = const Color(0xFF2A2A32));
    c.drawRect(Rect.fromLTWH(table.left, table.top, table.width, s * 0.12), Paint()..color = const Color(0xFFFFB13A));
    for (var i = 0; i < 3; i++) {
      final p = Offset(table.left + table.width * (0.2 + i * 0.3), table.bottom + s * 0.35);
      c.drawCircle(p, s * 0.22, Paint()..color = const Color(0xFF1A1A20));
      c.drawCircle(p - Offset(0, s * 0.05), s * 0.15, Paint()..color = const Color(0xFFD9A77E));
    }
    // Koltuk sıraları (ringin üstünde ve altında)
    final r = Random(5);
    final skins = [const Color(0xFFE8C39E), const Color(0xFFC68E5E), const Color(0xFF8D5A3B)];
    for (final (y0, dir) in [(ring.top - s * 1.6, -1.0), (table.bottom + s * 1.2, 1.0)]) {
      for (var row = 0; row < 3; row++) {
        final y = y0 + dir * row * s * 0.9;
        if (y < field.top + s * 0.3 || y > field.bottom - s * 0.3) continue;
        for (var x = field.left + s * 0.6; x < field.right - s * 0.4; x += s * 0.75) {
          c.drawRect(Rect.fromCenter(center: Offset(x, y + s * 0.15), width: s * 0.6, height: s * 0.35), Paint()..color = const Color(0xFF8A1E24));
          if (r.nextDouble() < 0.8) {
            c.drawCircle(Offset(x, y - s * 0.05), s * 0.17, Paint()..color = skins[r.nextInt(3)]);
          }
        }
      }
    }
  }

  void _boxingRing(Canvas c, Rect ring, double s) {
    final apron = ring.inflate(s * 0.55);
    c.drawRect(apron.shift(Offset(s * 0.15, s * 0.25)), Paint()..color = const Color(0x66000000));
    c.drawRect(apron, Paint()..color = const Color(0xFF1B2A6B));
    c.drawRect(ring, Paint()..color = const Color(0xFFD9DEE6));
    // Kanvas logosu
    _logo(c, ring.center, s * 1.3, const Color(0x331B2A6B));
    _ropes(c, ring, s, front: false);
    // Köşe direkleri: kırmızı/mavi köşe, beyaz nötr
    final corners = [
      (ring.topLeft, const Color(0xFFD7262E)),
      (ring.topRight, Colors.white),
      (ring.bottomLeft, Colors.white),
      (ring.bottomRight, const Color(0xFF1F4FD1)),
    ];
    for (final (p, col) in corners) {
      c.drawCircle(p, s * 0.28, Paint()..color = const Color(0xFF111114));
      c.drawCircle(p, s * 0.22, Paint()..color = col);
    }
  }

  void _ropes(Canvas c, Rect ring, double s, {required bool front}) {
    final cols = [const Color(0xFFD7262E), Colors.white, const Color(0xFF1F4FD1)];
    for (var i = 0; i < 3; i++) {
      final lift = s * (0.12 + i * 0.22);
      final p = Paint()
        ..color = cols[i]
        ..strokeWidth = max(1.5, s * 0.08);
      if (front) {
        // Ön ip (altta) dövüşçülerin önünde
        c.drawLine(ring.bottomLeft - Offset(0, lift), ring.bottomRight - Offset(0, lift), p);
      } else {
        c.drawLine(ring.topLeft - Offset(0, lift), ring.topRight - Offset(0, lift), p);
        c.drawLine(ring.topLeft - Offset(0, lift), ring.bottomLeft - Offset(0, lift), p);
        c.drawLine(ring.topRight - Offset(0, lift), ring.bottomRight - Offset(0, lift), p);
      }
    }
  }

  Path _octagon(Rect r) {
    final k = r.width * 0.29;
    return Path()
      ..moveTo(r.left + k, r.top)
      ..lineTo(r.right - k, r.top)
      ..lineTo(r.right, r.top + k)
      ..lineTo(r.right, r.bottom - k)
      ..lineTo(r.right - k, r.bottom)
      ..lineTo(r.left + k, r.bottom)
      ..lineTo(r.left, r.bottom - k)
      ..lineTo(r.left, r.top + k)
      ..close();
  }

  void _cage(Canvas c, Rect ring, double s, {required bool under}) {
    final oct = _octagon(ring.inflate(s * 0.3));
    if (under) {
      c.drawPath(_octagon(ring.inflate(s * 0.75)), Paint()..color = const Color(0xFF111114));
      c.drawPath(oct, Paint()..color = const Color(0xFFE9ECF0));
      _logo(c, ring.center, s * 1.4, const Color(0x33D7262E));
      c.drawPath(oct, Paint()..color = const Color(0xFF1A1A20)..style = PaintingStyle.stroke..strokeWidth = s * 0.25);
      return;
    }
    // Kafes teli: önde yarı saydam ağ, direkler
    final mesh = Paint()
      ..color = const Color(0x55222228)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.5;
    c.drawPath(oct.shift(Offset(0, -s * 0.25)), mesh);
    c.drawPath(oct.shift(Offset(0, -s * 0.5)), Paint()..color = const Color(0xFF2A2A32)..style = PaintingStyle.stroke..strokeWidth = max(1.5, s * 0.1));
    final m = oct.computeMetrics().first;
    for (var i = 0; i < 8; i++) {
      final p = m.getTangentForOffset(m.length * i / 8)!.position;
      c.drawLine(p, p - Offset(0, s * 0.55), Paint()..color = const Color(0xFF111114)..strokeWidth = max(2, s * 0.14));
    }
  }

  void _wrestlingMat(Canvas c, Rect ring, double s) {
    final mat = ring.inflate(s * 0.5);
    c.drawRect(mat, Paint()..color = const Color(0xFF1F4FD1));
    final r = ring.width / 2;
    c.drawCircle(ring.center, r, Paint()..color = const Color(0xFFE8772E));
    c.drawCircle(ring.center, r * 0.86, Paint()..color = const Color(0xFFF2C21B));
    c.drawCircle(ring.center, r * 0.14, Paint()..color = Colors.transparent..style = PaintingStyle.stroke..strokeWidth = 2);
    c.drawCircle(ring.center, r * 0.14, Paint()..color = const Color(0xFFD7262E)..style = PaintingStyle.stroke..strokeWidth = 2);
    _logo(c, ring.center + Offset(0, r * 0.55), s * 0.8, const Color(0x55FFFFFF));
  }

  void _tatami(Canvas c, Rect ring, double s) {
    final judo = sim.disc == Discipline.judo;
    final mat = ring.inflate(s * 0.6);
    c.drawRect(mat, Paint()..color = judo ? const Color(0xFFE8C21C) : const Color(0xFFD7262E));
    c.drawRect(ring, Paint()..color = judo ? const Color(0xFF2F6FB3) : const Color(0xFF1F4FD1));
    final seam = Paint()
      ..color = const Color(0x22000000)
      ..strokeWidth = 1;
    for (var i = 1; i < 7; i++) {
      final x = ring.left + ring.width * i / 7;
      c.drawLine(Offset(x, ring.top), Offset(x, ring.bottom), seam);
      final y = ring.top + ring.height * i / 7;
      c.drawLine(Offset(ring.left, y), Offset(ring.right, y), seam);
    }
    _logo(c, ring.center, s * 1.2, const Color(0x33FFFFFF));
  }

  void _piste(Canvas c, Rect ring, double s) {
    // Koyu salon zemini üstünde uzun, metal eskrim pisti (dövüşçüler boyunca
    // karşılıklı); uçlarda ışıklı skor lambaları. Yatayda saha dönünce pist yatay olur.
    c.drawRect(ring.inflate(s * 0.6), Paint()..color = const Color(0xFF23232B));
    final p = Rect.fromCenter(center: ring.center, width: s * 1.7, height: ring.height + s * 0.8);
    c.drawRect(p.inflate(2), Paint()..color = const Color(0xFF0B0A0E));
    c.drawRect(p, Paint()..shader = const LinearGradient(colors: [Color(0xFFB9C0CA), Color(0xFF8C939E)]).createShader(p));
    for (final f in [0.5, 0.36, 0.64, 0.1, 0.9]) {
      final y = p.top + p.height * f;
      c.drawLine(Offset(p.left, y), Offset(p.right, y), Paint()..color = Colors.white..strokeWidth = f == 0.5 ? 2.4 : 1.4);
    }
    for (final (f, col) in [(0.03, const Color(0xFF1F4FD1)), (0.97, const Color(0xFFD7262E))]) {
      final at = Offset(p.right + s * 0.55, p.top + p.height * f);
      c.drawCircle(at, s * 0.42, Paint()..color = col.withValues(alpha: 0.25));
      c.drawCircle(at, s * 0.22, Paint()..color = col);
    }
  }

  void _logo(Canvas c, Offset at, double size, Color col) {
    final tp = TextPainter(
      text: TextSpan(text: 'EMU', style: TextStyle(fontFamily: AppFonts.family, fontSize: size, fontWeight: FontWeight.w900, color: col, letterSpacing: size * 0.1)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

/// Testler için: maçı ekransız oynatır. [play] ise "insan" rakibe yürür,
/// menzildeyken vurur, bazen blok yapar ya da kaçar, yerde tuşlara basar.
(int, int, bool) debugCombatRun(MatchTeam a, MatchTeam b, {bool play = true, int seed = 1}) {
  final (x, y, how, _) = debugCombatInfo(a, b, play: play, seed: seed);
  return (x, y, how != '');
}

/// [debugCombatRun] gibi; ayrıca nasıl bittiği ('' puanla) ve kaç saniye sürdüğü.
@visibleForTesting
(int, int, String, double) debugCombatInfo(MatchTeam a, MatchTeam b, {bool play = true, int seed = 1}) {
  final sim = _CSim(a, b, seed: seed);
  final rng = Random(seed * 17 + 3);
  const dt = 1 / 120;
  var react = 0.0;
  var blocking = false, aim = 0.0;
  for (var i = 0; i < 120 * 300 && !sim.over; i++) {
    var joy = Offset.zero;
    var light = false, heavy = false, take = false;
    if (play) {
      final d = sim.foe.pos - sim.me.pos;
      final dist = d.distance, u = dist > 0 ? d / dist : Offset.zero;
      if (dist > sim.disc.apart) joy = u;
      react -= dt;
      final scramble = sim.me.ground > 0 || sim.me.lock > 0 || sim.foe.lock > 0 || sim.foe.grip > 0;
      if (react <= 0) {
        react = 0.12 + rng.nextDouble() * 0.22;
        if (scramble) {
          blocking = false;
          light = true;
        } else if (sim.me.lock <= 0) {
          blocking = sim.foe.atk > 0 && rng.nextDouble() < 0.4;
          final k = rng.nextDouble();
          aim = k < 0.2 ? 1 : (k < 0.4 ? -1 : 0);
          if (dist < sim.disc.apart + 0.25 && !blocking) {
            final k = rng.nextDouble();
            light = k < 0.55;
            heavy = k > 0.82 && sim.me.stamina > 0.4;
            take = sim.disc.takedown && k > 0.6 && k < (sim.foe.ground > 0 ? 0.8 : 0.66);
            // Önü boş savunmada eğilip kaçar
            if (sim.foe.atk > 0 && k > 0.95) blocking = true;
          }
        }
      }
      if (light || heavy) joy = Offset(u.dy, -u.dx) * aim;
    }
    sim.step(dt, joy, light: light, heavy: heavy, block: blocking, take: take);
    sim.events.clear();
  }
  final (x, y) = sim.result();
  return (x, y, sim.koWinner == null ? '' : sim.koHow, sim.time);
}

/// Test: düşünmeden tuşlara abanan oyuncu (saniyede ~9 basış, rastgele yön).
@visibleForTesting
(int, int) debugCombatMash(MatchTeam a, MatchTeam b, {int seed = 1}) {
  final sim = _CSim(a, b, seed: seed);
  final r = Random(seed * 31 + 7);
  var joy = Offset.zero, block = false;
  for (var i = 0; i < 120 * 300 && !sim.over; i++) {
    if (i % 100 == 0) joy = Offset.fromDirection(r.nextDouble() * 2 * pi);
    final tap = i % 14 == 0 ? r.nextInt(sim.disc.takedown ? 4 : 3) : -1;
    if (i % 14 == 0) block = tap == 2;
    sim.step(1 / 120, joy, light: tap == 0, heavy: tap == 1, block: block && i % 14 < 3, take: tap == 3);
    sim.events.clear();
  }
  return sim.result();
}

/// Test: kaçış karşı vuruş açar mı? Rakip vururken BLOK + joystick yana.
/// (kaçtı mı, kontra süresi, yediği hasar)
@visibleForTesting
(bool, double, double) debugCombatDodge(MatchTeam a, MatchTeam b, {bool dodge = true}) {
  final sim = _CSim(a, b, seed: 4)..remote = true;
  var dodged = false, counter = 0.0;
  const dt = 1 / 120;
  for (var i = 0; i < 120 * 12; i++) {
    final d = sim.foe.pos - sim.me.pos, dist = d.distance, u = d / dist;
    sim.rJoy = dist > 0.95 ? -u : Offset.zero;
    sim.rLight = i % 90 == 0 && dist < 1.15;
    final go = dodge && sim.foe.atk > 0;
    sim.step(dt, go ? Offset(-u.dy, u.dx) : Offset.zero, block: go);
    if (sim.events.contains('dodge')) dodged = true;
    counter = max(counter, sim.me.counter);
    sim.events.clear();
  }
  return (dodged, counter, 1 - sim.me.hp);
}

/// Test: joystick yönü ve tuş hangi hamleyi seçer (hamle adı).
@visibleForTesting
String debugCombatMove(MatchTeam a, int button, double aim, {bool back = false, double dist = 1.1, int chain = 0}) =>
    _Move.pick(Discipline.of(a.items.first), button, aim.round(), back, dist, chain).label;

/// Test için yerdeki durum: rakip yatıyor, ben üstündeyim. [dir] 1 yukarı, -1 aşağı, 2 yana.
_CSim _topSim(MatchTeam a, MatchTeam b, {int seed = 1}) {
  final sim = _CSim(a, b, seed: seed)
    ..intro = 0
    ..remote = true;
  sim.foe.ground = 3;
  sim.me.pos = sim.foe.pos + sim.foe.fwd * 0.12;
  sim.step(1 / 120, Offset.zero);
  return sim;
}

Offset _stickOf(_CSim sim, int dir) {
  final u = sim.axisOf(sim.me);
  return dir == 0 ? Offset.zero : (dir == 2 ? u : Offset(u.dy, -u.dx) * dir.toDouble());
}

/// Test: üstteyken tuş ve yön hangi hamleyi ya da kilidi başlatır.
@visibleForTesting
String debugCombatTop(MatchTeam a, MatchTeam b, int btn, int dir) {
  final sim = _topSim(a, b);
  sim.step(1 / 120, _stickOf(sim, dir), light: btn == 0, heavy: btn == 1, take: btn == 2);
  return btn == 2 ? sim.me.lockKind.label : sim.me.mv.label;
}

/// Test: kilit başlar; ya üstteki sıkar ya alttaki çırpınır. Pes ettirdi mi?
@visibleForTesting
bool debugCombatLock(MatchTeam a, MatchTeam b, int dir, {required bool squeeze}) {
  final sim = _topSim(a, b);
  sim.step(1 / 120, _stickOf(sim, dir), take: true);
  for (var i = 1; i < 120 * 6 && sim.me.lock > 0 && !sim.ko; i++) {
    if (!squeeze) sim.rLight = i % 25 == 0;
    sim.step(1 / 120, Offset.zero, light: squeeze && i % 25 == 0);
  }
  return sim.ko;
}

/// Test: altta kalan TERS DÖN'e basar; üste geçti mi?
@visibleForTesting
bool debugCombatSweep(MatchTeam a, MatchTeam b, int seed) {
  final sim = _topSim(a, b, seed: seed);
  for (var i = 0; i < 300 && sim.foe.ground > 0; i++) {
    sim.rTake = i % 40 == 0;
    sim.step(1 / 120, Offset.zero);
    if (sim.me.ground > 0) return true;
  }
  return false;
}

/// Test: eski sürümlü telefondan gelen (kısa) durum da okunur.
@visibleForTesting
(double, int, bool) debugCombatOldHost(MatchTeam a, MatchTeam b) {
  final host = _CSim(a, b, seed: 2), guest = _CSim(b, a, discipline: host.disc);
  for (var i = 0; i < 120 * 12; i++) {
    host.step(1 / 120, Offset.zero);
    final m = host.snapshot();
    m['f'] = [for (final x in m['f'] as List) (x as List).sublist(0, 19)];
    for (final k in ['kh', 'c', 'tp', 'ev']) {
      m.remove(k);
    }
    guest.apply(m);
    guest.glide(1 / 120);
  }
  return ((guest.me.pos - (const Offset(_ring, _ring) - host.foe.pos)).distance, guest.me.landed, guest.me.landed == host.foe.landed);
}

/// Test: çevrimiçi dövüş. İki taraf da rakibine yürüyüp vurur; misafirin
/// girdisi çevrilerek hosta gider. (hostun sonucu, misafirin gördüğü sonuç, misafirin isabeti)
@visibleForTesting
((int, int), (int, int), int) debugCombatOnline(MatchTeam a, MatchTeam b, {bool play = true, int seed = 1}) {
  final host = _CSim(a, b, seed: seed)..remote = true;
  final guest = _CSim(b, a, seed: seed + 3, discipline: host.disc);
  final rng = Random(seed * 5 + 1);
  (Offset, bool, bool) pilot(_CSim s) {
    final d = s.foe.pos - s.me.pos;
    final dist = d.distance;
    final hit = dist < 1.15 && rng.nextDouble() < 0.06;
    return (dist > 1.0 ? d / dist : Offset.zero, hit && rng.nextDouble() < 0.8, hit && rng.nextDouble() < 0.15);
  }
  const dt = 1 / 120;
  for (var i = 0; i < 120 * 200 && !host.over; i++) {
    final (hj, hl, hh) = pilot(host);
    if (play) {
      final (gj, gl, gh) = pilot(guest);
      host.rJoy = Offset(-gj.dx, -gj.dy);
      host.rLight = gl;
      host.rHeavy = gh;
    }
    host.step(dt, hj, light: hl, heavy: hh);
    host.events.clear();
    guest.apply(host.snapshot());
    guest.events.clear();
  }
  return (host.result(), guest.result(), host.foe.landed);
}
