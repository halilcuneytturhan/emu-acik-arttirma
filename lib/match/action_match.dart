import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/fonts.dart';
import '../l10n/lang.dart';
import '../online/match_link.dart';
import '../online/online_verdict.dart';
import '../widgets/game_joystick.dart';
import '../widgets/game_orb.dart';
import '../widgets/game_tutorial.dart' show PixelCard, PixelButton, PixelCloseButton;
import '../widgets/pixel_text.dart';
import '../widgets/sprites.dart';
import 'action_paint.dart';
import 'action_sim.dart';
import 'combat_pick.dart' show pickOrPlay;
import 'football_match.dart' show MatchTeam, shortName;
import 'game_ticker.dart';
import 'landscape.dart';
import 'match_audio.dart';
import 'match_pause.dart';
import 'tournament_screen.dart' show trUpper;
import 'view3d.dart';

export 'action_sim.dart' show ActSport;

/// Kendi oyunu olan olimpik dallar: sörf, kaykay, binicilik, yelken, modern
/// pentatlon, spor tırmanış, triatlon, snowboard ve kayakla atlama.
Future<(int, int)?> showActionMatch(
  BuildContext context, {
  required ActSport sport,
  required MatchTeam me,
  required MatchTeam rival,
  String? tournament,
  MatchLink? link,
}) => Navigator.of(context).push<(int, int)?>(
  MaterialPageRoute(
    builder: (_) => link != null
        ? PausableMatch(link: link, child: ActionMatchScreen(sport: sport, me: me, rival: rival, tournament: tournament, link: link))
        : pickOrPlay(
            me: me,
            rival: rival,
            tournament: tournament,
            question: L('Bu yarışta hangi sporcuyu sen yöneteceksin?'),
            play: (a, b) => PausableMatch(child: ActionMatchScreen(sport: sport, me: a, rival: b, tournament: tournament)),
          ),
  ),
);

TextStyle _st(double size, {FontWeight w = FontWeight.w800, Color c = Colors.white, double? h}) =>
    TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: size, fontWeight: w, color: c, height: h);

const _gold = Color(0xFFFFE15A), _amber = Color(0xFFFFB13A), _green = Color(0xFF3CC46A);

class ActionMatchScreen extends StatefulWidget {
  const ActionMatchScreen({super.key, required this.sport, required this.me, required this.rival, this.tournament, this.link, this.seed});
  final ActSport sport;
  final MatchTeam me, rival;
  final String? tournament;
  final MatchLink? link;
  final int? seed;

  /// Testler ve ekran görüntüleri: senin sporcunu da bot oynar.
  @visibleForTesting
  static bool debugAuto = false;

  @override
  State<ActionMatchScreen> createState() => _ActionMatchScreenState();
}

class _ActionMatchScreenState extends State<ActionMatchScreen> {
  ActSport get sport => widget.sport;

  /// Misafir: yarış hostun sırasıyla kurulur (0 = host), görünüm buna göre çevrilir.
  bool get _guestView => widget.link != null && !widget.link!.host;
  late final ActSim sim = ActSim(
    sport,
    _guestView ? widget.rival : widget.me,
    _guestView ? widget.me : widget.rival,
    seed: widget.seed ?? DateTime.now().microsecond,
  );
  late final GameTicker _loop = GameTicker(_tick);
  final _rig = CamRig(), _audio = MatchAudio(), _ctl = Ctl();
  Duration _last = Duration.zero;
  double _stepT = 0;

  // ------------------------------------------------------------ çevrimiçi
  String? _cut;
  MatchLink? get _link => widget.link;
  bool get _guest => _link != null && !_link!.host;
  Timer? _net;

  /// Misafirin toplam basışları (gönderilen) ve hostun işledikleri.
  final _sent = [0, 0, 0], _seen = [0, 0, 0];

  Color _col(int team) => (team == 0) != _guestView ? widget.me.color : widget.rival.color;
  (int, int) _myPoints() {
    final (a, b) = sim.teamPoints();
    return _guestView ? (b, a) : (a, b);
  }

  void _openLink() {
    final l = widget.link!;
    if (l.host) {
      sim.ps[1].remote = true;
    } else {
      sim.ps[0].human = false;
      sim.ps[1].human = true;
    }
    l.onChange = () {
      if (mounted) setState(() {});
    };
    l.onState = l.host
        ? null
        : (st) {
            if (mounted) sim.apply(st);
          };
    unawaited(l.open());
    _net = Timer.periodic(const Duration(milliseconds: 50), (_) {
      final l = _link;
      if (l != null && l.waitedTooLong) {
        _net?.cancel();
        setState(() => _cut = 'noshow');
        return;
      }
      if (l == null || !l.started) return;
      if (l.peerGone && !sim.over) {
        _net?.cancel();
        setState(() => _cut = 'disconnect');
        return;
      }
      if (l.host) {
        l.sendState(sim.snapshot());
      } else {
        l.sendInput({'x': _ctl.joy.dx, 'y': _ctl.joy.dy, 'h': _ctl.held, 'k': [..._sent]});
      }
    });
  }

  /// Tuş: 0 sol, 1 orta, 2 sağ.
  void _press(int k) {
    if (!sim.started || sim.over) return;
    HapticFeedback.selectionClick();
    if (_guest) {
      _sent[k]++;
      return;
    }
    k == 0 ? _ctl.l++ : (k == 1 ? _ctl.m++ : _ctl.r++);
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

  void _readRemote(MatchLink l) {
    final i = l.input, c = sim.remoteCtl;
    double n(String k) => ((i[k] as num?)?.toDouble() ?? 0).clamp(-1.0, 1.0);
    c.joy = Offset(n('x'), n('y'));
    c.held = i['h'] == true;
    final k = i['k'];
    if (k is! List || k.length < 3) return;
    int fresh(int j) {
      // Bozuk veri gelse de bir karede en çok üç basış işlenir.
      final d = ((k[j] as num).toInt() - _seen[j]).clamp(0, 3);
      _seen[j] += d;
      return d;
    }

    c
      ..l += fresh(0)
      ..m += fresh(1)
      ..r += fresh(2);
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
    if (l != null && l.host) _readRemote(l);
    if (_guest) {
      sim.glide(dt);
    } else {
      var left = dt;
      while (left > 1e-6) {
        final s = min(1 / 120, left);
        sim.step(s, ActionMatchScreen.debugAuto && sim.started && sim.me.finish == null ? sim.ai(sim.me, s) : _ctl);
        _ctl
          ..l = 0
          ..m = 0
          ..r = 0;
        left -= s;
      }
    }
    final wet = sport == ActSport.surf || sport == ActSport.sail;
    for (final e in sim.events) {
      switch (e) {
        case 'gun':
          _audio.play('gun');
          HapticFeedback.mediumImpact();
        case 'step':
          _audio.play(sport == ActSport.climb ? 'block' : (_swimming ? 'stroke' : 'step'), volume: 0.35);
        case 'hit':
          _audio.play('beep', volume: 0.5);
        case 'stumble':
          _audio.play('ooh', volume: 0.3);
        case 'hurdle':
          _audio.play(wet ? 'splash' : 'hurdle', volume: 0.8);
          _audio.play('ooh', volume: 0.4);
          HapticFeedback.heavyImpact();
        case 'jump' || 'boost':
          _audio.play(wet ? 'splash' : 'kick', volume: 0.35);
        case 'podium':
          _audio.play('goal', volume: 0.7);
          HapticFeedback.mediumImpact();
        case 'finish':
          _audio.play('applause', volume: 0.6);
        case 'end':
          _audio.play('applause', volume: 0.8);
      }
    }
    sim.events.clear();
    // Nal sesi
    if (_riding && sim.me.v > 1) {
      _stepT -= dt;
      if (_stepT <= 0 && sim.me.z < 0.1) {
        _audio.play('step', volume: 0.4);
        _stepT = 1.5 / sim.me.v;
      }
    }
    _audio.intensity(sim.started && !sim.over ? 0.6 : 0.25);
    setState(() {});
  }

  bool get _swimming => sport == ActSport.triathlon && sim.me.stage == 0 || sport == ActSport.pentathlon && sim.me.stage == 1;
  bool get _riding => sport == ActSport.horse || sport == ActSport.pentathlon && sim.me.stage == 2;

  // -------------------------------------------------------------- kontroller

  void _joy(Offset v) {
    // Yelkende yön sahaya göredir; yatayda kamera yandan bakar.
    _ctl.joy = sport == ActSport.sail ? landJoy(context, v) : v;
  }

  GameOrb _orb(int k, String label, String sprite, double size, List<Color> ramp, {double? charge, bool sweet = false}) => GameOrb(
    key: ValueKey('orb$k'),
    label: L(label),
    sprite: sprite,
    size: size,
    ramp: ramp,
    charge: charge,
    sweet: sweet,
    onDown: () {
      if (k == 2) _ctl.held = true;
      _press(k);
    },
    onUp: k == 2 ? () => _ctl.held = false : null,
  );

  Widget _controls() {
    final me = sim.me;
    if (sport.joystick) {
      final (label, sprite, charge, sweet) = switch (sport) {
        ActSport.surf => ('FİGÜR', 'star', me.e, me.u > 0.78 && me.e > 0.22),
        ActSport.horse => ('ZIPLA', 'flag', null, _fenceNear(horseFences, horseCourse.length, 0.6)),
        ActSport.sail => ('ASIL', 'flame', me.e, me.e >= 0.99),
        ActSport.snowboard => ('FİGÜR', 'star', null, snowKickers.any((x) => x > me.d && x - me.d < me.v * 0.45)),
        _ => (me.stage == 2 ? 'İNİŞ' : 'SIÇRA', 'flag', null, me.stage == 2 ? me.z - hillZ(me.p.dy) < 1.7 : me.stage == 1 && (me.p.dy - jumpEdge) / me.v < 0.14),
      };
      return sideRow(
        context,
        GameJoystick(size: 150, onChanged: _joy),
        Padding(padding: const EdgeInsets.only(bottom: 12), child: _orb(2, label, sprite, 112, sweet ? rampGreen : rampOrange, charge: charge, sweet: sweet)),
      );
    }
    if (sport == ActSport.skate) {
      final pump = me.stage == 0 && me.n == 0 && (me.t1 - 0.5).abs() < 0.2;
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _orb(0, 'POMPA', 'flame', 112, pump ? rampGreen : rampOrange, sweet: pump),
          _orb(2, 'DÖN', 'star', 112, rampBlue, sweet: me.stage == 1),
        ],
      );
    }
    if (sport == ActSport.climb) {
      final next = me.n < climbHolds ? sim.holds[me.n] : -1;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: orbRow(
          context,
          _orb(0, 'SOL', 'glove', 100, rampRed, sweet: next == 0),
          _orb(1, 'SIÇRA', 'flame', 84, rampOrange, sweet: next == 2),
          _orb(2, 'SAĞ', 'glove', 100, rampGreen, sweet: next == 1),
        ),
      );
    }
    final (side, mid) = sport == ActSport.triathlon
        ? (['KULAÇ', 'PEDAL', 'KOŞ'][me.stage], me.w > 0 ? 'DEĞİŞTİR' : 'ATAK')
        : (['HAMLE', 'KULAÇ', 'ZIPLA', 'ATIŞ', 'KOŞ'][me.stage], const ['HAMLE', 'ATAK', 'ZIPLA', 'ATIŞ', 'ATAK'][me.stage]);
    final now = sport == ActSport.triathlon
        ? false
        : switch (me.stage) {
            0 => _fenceNow,
            2 => _fenceNear(pentFences, double.infinity, 0.58),
            3 => sin(me.u).abs() < 0.36 && me.t1 <= 0,
            _ => false,
          };
    final beat = sport == ActSport.triathlon ? me.w <= 0 : me.stage == 1 || me.stage == 4;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: orbRow(
        context,
        _orb(0, side, 'bolt', 100, rampBlue, sweet: now || beat && me.foot != 0),
        _orb(1, mid, 'flame', 78, rampOrange, charge: beat ? me.e : null, sweet: now || sport == ActSport.triathlon && me.w > 0),
        _orb(2, side, 'bolt', 100, rampBlue, sweet: now || beat && me.foot == 0),
      ),
    );
  }

  bool get _fenceNow => sim.started && sim.me.n < 3 && sim.raceTime >= sim.signals[sim.me.n] && sim.raceTime <= sim.signals[sim.me.n] + 1;

  /// Engel, zıplama aralığında mı (tuş parlar)?
  bool _fenceNear(List<double> at, double lap, double window) {
    final me = sim.me, x = lap.isFinite ? me.d % lap : me.d;
    return me.t2 <= 0 && at.any((f) => f > x && (f - x) / max(1, me.v) < window && (f - x) / max(1, me.v) > 0.12);
  }

  /// Dala göre kısa gösterge: çubuk ve yazı.
  Widget? _gauge() {
    if (!sim.started || sim.over || sim.me.finish != null) return null;
    final me = sim.me;
    Widget bar(double at, double lo, double hi, {String? text, Color? tint}) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (text != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: _tag(text, tint ?? Colors.white)),
        SizedBox(width: 190, height: 16, child: CustomPaint(painter: _GaugePainter(at.clamp(0.0, 1.0), lo, hi))),
      ],
    );
    switch (sport) {
      case ActSport.pentathlon:
        return switch (me.stage) {
          0 when me.n < 3 => _tag(_fenceNow ? 'ŞİMDİ!' : 'BEKLE…', _fenceNow ? _green : Colors.white, big: _fenceNow),
          0 => null,
          1 when me.w > 0 => _tag('${L('BEKLE…')} ${me.w.toStringAsFixed(1)}', Colors.white),
          3 => bar((sin(me.u) + 1) / 2, 0.32, 0.68, text: '${L('ATIŞ')} ${me.n}/5'),
          _ => null,
        };
      case ActSport.skijump:
        if (me.stage == 2) return bar((me.w + 1) / 2, 0.36, 0.64, text: 'DENGE');
        if (me.stage == 1 && me.foot == 0) return bar(1 - ((me.p.dy - jumpEdge) / me.v).clamp(0.0, 1.2) / 1.2, 0.88, 1);
        return me.n > 0 ? _tag('${L('ATLAYIŞ')} ${min(2, me.n + (me.stage < 3 ? 1 : 0))}/2', Colors.white) : null;
      case ActSport.skate:
        if (me.stage == 0) return me.trip > 0 ? null : bar(me.t1, 0.3, 0.7);
        final off = (me.u - (me.u / pi).round() * pi).abs(), ok = me.u < 0.5 || off < 0.85;
        return _tag('${(me.u * 180 / pi).round()}°', ok ? _green : const Color(0xFFFF6B5A), big: true);
      case ActSport.sail:
        final speed = sailPolar(me.u);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Rüzgârın ekrandaki yönü
            Transform.rotate(angle: sim.wind + pi + (isLand(context) ? pi / 2 : 0), child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 30, shadows: [Shadow(blurRadius: 4)])),
            const SizedBox(width: 6),
            _tag(speed < 0.35 ? 'RÜZGÂRA KARŞI' : (speed > 0.9 ? 'TAM YOL' : 'RÜZGÂR'), speed < 0.35 ? const Color(0xFFFF6B5A) : (speed > 0.9 ? _green : Colors.white)),
          ],
        );
      case ActSport.surf:
        return me.w < 2.6 ? null : (me.w > 7.5 ? _tag('KÖPÜĞE YAKLAŞ', Colors.white) : null);
      case ActSport.snowboard:
        return _tag('${L('KAPI')} ${me.n}/${snowGates.length}', me.miss > 0 ? _amber : _green);
      case ActSport.horse:
        return _tag('${L('TUR')} ${min(horseLaps, me.d ~/ horseCourse.length + 1)}/$horseLaps${me.miss > 0 ? '   +${me.miss * 4}' : ''}', me.miss > 0 ? _amber : Colors.white);
      case ActSport.climb || ActSport.triathlon:
        return null;
    }
  }

  Widget _tag(String t, Color c, {bool big = false}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: const Color(0xB3101418), borderRadius: BorderRadius.circular(8), border: Border.all(color: c.withValues(alpha: 0.5))),
    child: Text(L(t), style: _st(big ? 20 : 12, w: FontWeight.w900, c: c)),
  );

  // ------------------------------------------------------------------ görünüm
  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context), land = isLand(context), gauge = _gauge();
    sportLand = false; // kamera kendisi döner, tuval dönmez
    return Scaffold(
      backgroundColor: const Color(0xFF101418),
      body: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: ActionPainter(sim, _rig, _col(0), _col(1)), size: Size.infinite)),
          scoreboardAt(context, _scoreboard()),
          nameStripAt(context, _nameStrip()),
          Positioned(top: pad.top + 12, left: pad.left + 12, child: PixelCloseButton(onTap: () => Navigator.pop(context))),
          if (sim.banner > 0 && sim.bannerText != null)
            Positioned(
              top: pad.top + (land ? 74 : 150),
              left: 0,
              right: 0,
              child: Center(
                child: Opacity(
                  opacity: sim.banner.clamp(0.0, 1.0),
                  child: Text(
                    L(sim.bannerText!),
                    style: TextStyle(fontFamily: pixelFont, fontSize: 25, color: _gold, shadows: const [Shadow(color: Color(0xFF2A1A04), offset: Offset(3, 3))]),
                  ),
                ),
              ),
            ),
          if (gauge != null) Positioned(left: 0, right: 0, bottom: pad.bottom + (land ? 14 : 214), child: IgnorePointer(child: Center(child: gauge))),
          // Anahtar şart: yazı çıkıp kaybolunca basılı parmak kopmasın.
          Positioned(
            key: const ValueKey('controls'),
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: (land && !sport.joystick ? 236 : 206) + pad.bottom,
              padding: EdgeInsets.fromLTRB(14, 10, 14, 10 + pad.bottom),
              child: Align(alignment: Alignment.bottomCenter, child: _controls()),
            ),
          ),
          if (_link != null && !_link!.started) Positioned.fill(child: _waitView()),
          if (sim.intro > 0 && (_link == null || _link!.started)) Positioned.fill(child: _introView()),
          if (sim.over) Positioned.fill(child: HidePause(child: _endView())),
          if (widget.link != null && (_cut != null || sim.over))
            Positioned.fill(
              child: Builder(
                builder: (_) {
                  final (a, b) = _myPoints();
                  return OnlineVerdict(link: widget.link!, mine: _cut == 'noshow' ? 1 : a, theirs: _cut == 'noshow' ? 0 : b, reason: _cut ?? 'final');
                },
              ),
            ),
        ],
      ),
    );
  }

  /// Tablodaki değer: puan, metre ya da süre.
  String _value(ActP p) {
    if (sport.judged) return '${p.score.round()}';
    if (p.finish != null) return (p.finish! + (sport == ActSport.horse ? p.miss * 4 : 0)).toStringAsFixed(1);
    return switch (sport) {
      ActSport.climb => '${(p.n * 15 / climbHolds).toStringAsFixed(1)} m',
      ActSport.sail => '${p.n}/${sim.sailGoal}',
      ActSport.horse => '%${(p.d / horseCourse.length / horseLaps * 100).round()}',
      _ => '%${(p.d / serpentine.length * 100).round()}',
    };
  }

  String get _phase => switch (sport) {
    ActSport.triathlon => const ['YÜZME', 'BİSİKLET', 'KOŞU'][sim.me.stage],
    ActSport.pentathlon => const ['ESKRİM', 'YÜZME', 'BİNİCİLİK', 'ATIŞ', 'KOŞU'][sim.me.stage],
    _ => sport.title,
  };

  Widget _scoreboard() {
    final m = sim.me, clock = sport.limit > 0 ? max(0.0, sport.limit - sim.raceTime) : sim.raceTime;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: BoxDecoration(color: const Color(0xE60D0D11), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x33FFFFFF))),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 4, height: 30, color: widget.me.color),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(trUpper(shortName(m.name)), maxLines: 1, overflow: TextOverflow.ellipsis, style: _st(12, w: FontWeight.w900)),
              const SizedBox(height: 2),
              Text(L(_phase), style: _st(9, c: Colors.white54)),
            ],
          ),
          const SizedBox(width: 14),
          Text('P${sim.position(m)}', style: _st(24, w: FontWeight.w900, c: _amber)),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_value(m), style: _st(16, w: FontWeight.w900)),
              Text(clock.toStringAsFixed(1), style: _st(10, c: Colors.white54)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _nameStrip() {
    final st = sim.standings();
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        for (final (i, p) in st.indexed)
          Container(
            margin: const EdgeInsets.all(1.5),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              color: p.human ? const Color(0xFF3A3010) : const Color(0xCC111418),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: p.human ? _gold : const Color(0x22FFFFFF)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${i + 1}', style: _st(9, w: FontWeight.w900, c: Colors.white54, h: 1)),
                const SizedBox(width: 3),
                Container(width: 3, height: 9, color: _col(p.team)),
                const SizedBox(width: 3),
                Text(shortName(p.name), style: _st(9, h: 1, c: p.human ? _gold : Colors.white)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _introView() => Container(
    color: const Color(0xAA000000),
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(L(sport.title), textAlign: TextAlign.center, style: TextStyle(fontFamily: pixelFont, fontSize: 26, color: _gold)),
        const SizedBox(height: 8),
        Text(L(sport.sub), textAlign: TextAlign.center, style: _st(15)),
        const SizedBox(height: 18),
        Text(L(sport.how), textAlign: TextAlign.center, style: _st(13.5, w: FontWeight.w600, c: Colors.white70, h: 1.5)),
      ],
    ),
  );

  Widget _waitView() => ColoredBox(
    color: const Color(0xDD101418),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: _amber)),
          const SizedBox(height: 16),
          Text(_link?.connected == false ? L('Bağlanılıyor…') : Lf('Rakip bekleniyor… {n} sn', {'n': _link?.waitLeft ?? 0}), style: _st(18, w: FontWeight.w900)),
          const SizedBox(height: 6),
          Text(L('Aynı yarışta yarışacaksınız'), style: _st(13, c: Colors.white70)),
        ],
      ),
    ),
  );

  Widget _endView() {
    final (a, b) = _myPoints();
    final win = a > b, st = sim.standings();
    return Container(
      color: const Color(0xDD000000),
      alignment: Alignment.center,
      child: SingleChildScrollView(
        child: PixelCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(win ? L('KAZANDIN!') : L('KAYBETTİN'), style: TextStyle(fontFamily: pixelFont, fontSize: 27, color: win ? _gold : Colors.white)),
              Text(Lf('{a} - {b} puan', {'a': a, 'b': b}), style: TextStyle(fontFamily: pixelFont, fontSize: 22)),
              const SizedBox(height: 12),
              for (final (i, p) in st.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 1.5),
                  child: SizedBox(
                    width: 270,
                    child: Row(
                      children: [
                        SizedBox(width: 26, child: Text('${i + 1}.', style: _st(14, w: FontWeight.w900, c: Colors.white70))),
                        Container(width: 8, height: 16, color: _col(p.team)),
                        const SizedBox(width: 8),
                        Expanded(child: Text(shortName(p.name), overflow: TextOverflow.ellipsis, style: _st(14, c: p.human ? _gold : Colors.white))),
                        Text(_value(p), style: _st(14, w: FontWeight.w700, c: Colors.white54)),
                        SizedBox(width: 36, child: Text('+${sim.points[i]}', textAlign: TextAlign.right, style: _st(14, w: FontWeight.w900, c: _amber))),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              PixelButton(width: 240, label: trUpper(widget.tournament != null ? L('Devam') : L('Bitir')), onTap: () => Navigator.pop(context, (a, b))),
            ],
          ),
        ),
      ),
    );
  }
}

/// Yeşil bölgeli ibre.
class _GaugePainter extends CustomPainter {
  _GaugePainter(this.at, this.lo, this.hi);
  final double at, lo, hi;
  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(5));
    canvas.drawRRect(r, Paint()..color = const Color(0xE6101418));
    canvas.drawRect(Rect.fromLTRB(size.width * lo, 2, size.width * hi, size.height - 2), Paint()..color = _green);
    canvas.drawRRect(r, Paint()..color = Colors.white54..style = PaintingStyle.stroke..strokeWidth = 1.5);
    final x = size.width * at;
    canvas.drawRect(Rect.fromLTRB(x - 2.5, -3, x + 2.5, size.height + 3), Paint()..color = _gold);
  }

  @override
  bool shouldRepaint(_GaugePainter o) => o.at != at || o.lo != lo || o.hi != hi;
}
