import 'dart:math';
import '../match/game_ticker.dart';

import 'package:flutter/material.dart';
import '../l10n/lang.dart';
import 'package:flutter/services.dart';

import '../match/match_audio.dart';
import '../match/tv_score.dart';
import '../match/tournament_screen.dart' show PixelFramePainter, trUpper;
import 'archery_game.dart';
import 'basketball_game.dart';
import 'fight_game.dart';
import 'lift_game.dart';
import 'motor_game.dart';
import 'race_game.dart';
import '../widgets/game_joystick.dart';
import 'sport_core.dart';
import 'tennis_game.dart';

/// Branşa göre mini oyunu kurar.
SportGame makeSportGame(SportKind k, SportAthlete me, SportAthlete foe, {int? seed, String branch = ''}) =>
    switch (k) {
      SportKind.basketball => BasketballGame(me, foe, seed: seed),
      SportKind.tennis => TennisGame(me, foe, seed: seed),
      SportKind.race => RaceGame(me, foe, seed: seed, branch: branch),
      SportKind.fight => FightGame(me, foe, seed: seed),
      SportKind.motor => MotorGame(me, foe, seed: seed),
      SportKind.archery => ArcheryGame(me, foe, seed: seed),
      SportKind.lift => LiftGame(me, foe, seed: seed),
    };

/// Tek roundluk mini oyun ekranı: üstte skorbord, ortada piksel saha, altta
/// piksel tuşlar (gerekirse ◀ ▶). Bitince [onDone] kazananla çağrılır.
class SportGameView extends StatefulWidget {
  const SportGameView({super.key, required this.game, required this.onDone, this.audio, this.title = ''});
  final SportGame game;
  final ValueChanged<int> onDone;
  final MatchAudio? audio;
  final String title;

  @override
  State<SportGameView> createState() => _SportGameViewState();
}

class _SportGameViewState extends State<SportGameView> with SingleTickerProviderStateMixin {
  late final GameTicker _ticker = GameTicker(_tick);
  Duration _last = Duration.zero;
  double _time = 0, _intro = 1.6, _outro = 1.6;
  double _dir = 0;
  final _tap = <String>{}, _hold = <String>{};
  bool _reported = false;

  SportGame get g => widget.game;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 20);
    _last = now;
    _time += dt;
    if (_intro > 0) {
      _intro -= dt;
      if (_intro <= 0) widget.audio?.play('whistle');
    } else if (!g.done) {
      g.step(dt, SportInput(dir: _dir, tap: {..._tap}, hold: {..._hold}));
    } else {
      _outro -= dt;
      if (_outro <= 0 && !_reported) {
        _reported = true;
        widget.onDone(g.winner!);
      }
    }
    _tap.clear();
    final a = widget.audio;
    for (final e in g.events) {
      switch (e) {
        case 'hit' || 'shot' || 'step':
          a?.play('kick', volume: 0.7);
        case 'smash' || 'steal' || 'block' || 'perfect':
          a?.play('kick');
          a?.play('ooh', volume: 0.6);
          HapticFeedback.lightImpact();
        case 'score':
          a?.play('goal', volume: 0.8);
          HapticFeedback.mediumImpact();
        case 'concede' || 'stolen' || 'crash':
          a?.play('groan', volume: 0.7);
        case 'miss':
          a?.play('ooh', volume: 0.5);
        case 'win':
          a?.play('whistle_end');
          HapticFeedback.heavyImpact();
        case 'lose':
          a?.play('whistle_end');
      }
    }
    g.events.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _board(),
        const SizedBox(height: 6),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: CustomPaint(
              painter: PixelFramePainter(edge: const Color(0xFF3A3944), fill: const Color(0xFF0B0A0E), u: 3),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: ClipRect(
                  child: LayoutBuilder(
                    builder: (context, box) => Stack(
                      children: [
                        Positioned.fill(child: CustomPaint(painter: g.painter(_time))),
                        for (final f in g.floats)
                          Positioned(
                            left: box.maxWidth * f.at.dx - 90,
                            width: 180,
                            top: box.maxHeight * f.at.dy - f.t * 40,
                            child: Opacity(
                              opacity: (1.1 - f.t).clamp(0.0, 1.0),
                              child: Text(
                                f.text,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: f.big ? 26 : 15,
                                  fontWeight: FontWeight.w900,
                                  color: f.color,
                                  shadows: const [Shadow(color: Colors.black, offset: Offset(2, 2))],
                                ),
                              ),
                            ),
                          ),
                        if (g.bannerT > 0) Center(child: _big(g.banner ?? '', const Color(0xFFFFE15A), 34)),
                        if (_intro > 0) _introCard(),
                        if (g.done)
                          Center(
                            child: _big(
                              g.winner == 0 ? L('ROUND SENİN!') : L('ROUND RAKİBİN'),
                              const Color(0xFFFFE15A),
                              40,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _controls(),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _big(String s, Color c, double size) => Text(
    s,
    textAlign: TextAlign.center,
    style: TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w900,
      color: c,
      shadows: const [Shadow(color: Colors.black, offset: Offset(3, 3))],
    ),
  );

  Widget _introCard() => Positioned.fill(
    child: Container(
      color: Colors.black54,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _big(trUpper(widget.title.isEmpty ? g.kind.title : widget.title), const Color(0xFFFFE15A), 34),
          const SizedBox(height: 10),
          Text(
            g.hint,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, height: 1.35),
          ),
          const SizedBox(height: 14),
          _big('${_intro.ceil()}', Colors.white, 44),
        ],
      ),
    ),
  );

  Widget _board() {
    final (a, b) = g.score;
    String fmt(num v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
    Widget side(SportAthlete s, bool right) {
      final bar = Container(width: 5, height: 44, color: Tv.team(s.color));
      final info = Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: right ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tv.text(13)),
              const SizedBox(height: 2),
              Text(Lf('GÜÇ {0}', {'0': s.power.toStringAsFixed(1)}), style: Tv.text(10, color: Tv.soft, weight: FontWeight.w600)),
            ],
          ),
        ),
      );
      return Expanded(child: Container(height: 44, color: Tv.plum, child: Row(children: right ? [info, bar] : [bar, info])));
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              side(g.me, false),
              Container(
                height: 44,
                constraints: const BoxConstraints(minWidth: 78),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                color: Tv.paper,
                alignment: Alignment.center,
                child: Text('${fmt(a)} - ${fmt(b)}', style: Tv.text(20, color: Tv.plum, weight: FontWeight.w900)),
              ),
              side(g.foe, true),
            ],
          ),
          Container(
            color: Tv.deep,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Text('${trUpper(widget.title.isEmpty ? g.kind.title : widget.title)}  ${tvClock(g.timeLeft.ceil())}', maxLines: 1, style: Tv.text(11, weight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _controls() {
    final btns = g.buttons;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          // Futboldaki gibi joystick: sürükle, oyuncun yürüsün.
          if (g.usesDirection) ...[
            GameJoystick(size: 116, horizontalOnly: true, onChanged: (v) => _dir = v.dx.abs() < 0.2 ? 0 : v.dx),
            const SizedBox(width: 10),
          ],
          for (var i = 0; i < btns.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              flex: btns[i].flex,
              child: SportPixelButton(
                key: ValueKey(btns[i].id),
                label: btns[i].label,
                color: btns[i].color,
                icon: btns[i].icon,
                height: 76,
                fill: max(0.0, g.fill(btns[i].id)),
                onDown: () {
                  _tap.add(btns[i].id);
                  _hold.add(btns[i].id);
                },
                onUp: () => _hold.remove(btns[i].id),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
