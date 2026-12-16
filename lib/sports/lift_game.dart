import 'dart:math';

import 'package:flutter/material.dart';
import '../l10n/lang.dart';

import '../app/fonts.dart';
import 'sport_core.dart';

/// Halter (ve jimnastik): ritimle kaldırma. Notalar çizgiye geldiğinde
/// KALDIR'a bas. Tam vuruş barı yükseltir, kaçan nota barı sallar. Sonunda
/// kaldırılan ağırlık = kartın gücü × ritim isabeti; ağır kaldıran kazanır.
class LiftGame extends SportGame {
  LiftGame(super.me, super.foe, {super.seed}) {
    for (var i = 0; i < count; i++) {
      notes.add(1.2 + i * gap + (i % 4 == 3 ? gap * 0.5 : 0));
    }
    foeLift = maxLift(foe) * (0.86 + 0.12 * rng.nextDouble() + 0.08 * foe.k);
  }

  @override
  SportKind get kind => SportKind.lift;
  @override
  String get hint => L('Notalar sarı çizgiye geldiğinde KALDIR. Ritmi tuttukça bar yükselir.');
  @override
  double get duration => 1.2 + count * gap + 2;
  @override
  List<SportButtonSpec> get buttons => const [SportButtonSpec('lift', 'KALDIR', 'medal', Color(0xFFE6B53A), flex: 2)];

  static const count = 12;
  double get gap => 0.62 - 0.08 * me.k;
  final notes = <double>[];
  final judged = <int, int>{}; // nota → 0 kaçtı, 1 iyi, 2 tam
  late final double foeLift;
  double shake = 0;

  double maxLift(SportAthlete a) => 120 + 90 * a.k;
  int get earned => judged.values.fold(0, (a, b) => a + b);
  double get accuracy => 0.6 + 0.45 * earned / (count * 2);
  double get myLift => maxLift(me) * accuracy;

  /// Barın yüksekliği 0..1.
  double get raise => (earned / (count * 2)).clamp(0.0, 1.0);

  @override
  (num, num) get score => (done || judged.length == count ? myLift.round() : earned, done ? foeLift.round() : 0);

  @override
  void update(double dt, SportInput input) {
    shake = max(0, shake - dt);
    if (input.tap.contains('lift')) {
      int? best;
      for (var i = 0; i < notes.length; i++) {
        if (judged.containsKey(i)) continue;
        if ((notes[i] - clock).abs() < 0.24) {
          best = i;
          break;
        }
      }
      if (best != null) {
        final d = (notes[best] - clock).abs();
        final q = d < 0.09 + 0.03 * me.k ? 2 : (d < 0.2 ? 1 : 0);
        judged[best] = q;
        events.add(q == 2 ? 'perfect' : 'step');
        float(q == 2 ? 'TAM!' : (q == 1 ? L('İYİ') : L('GEÇ')), q == 2 ? const Color(0xFFFFE15A) : Colors.white, const Offset(0.5, 0.2));
        if (q == 0) shake = 0.3;
      }
    }
    for (var i = 0; i < notes.length; i++) {
      if (!judged.containsKey(i) && clock - notes[i] > 0.24) {
        judged[i] = 0;
        shake = 0.3;
        float('KAÇTI', const Color(0xFFFF8A8A), const Offset(0.5, 0.2));
      }
    }
    if (judged.length == count && clock > notes.last + 0.8) {
      final w = myLift >= foeLift ? 0 : 1;
      say('${myLift.round()} KG', t: 1.4);
      events.add(w == 0 ? 'score' : 'concede');
      finish(w);
    }
  }

  @override
  SportInput debugBestInput() {
    for (var i = 0; i < notes.length; i++) {
      if (!judged.containsKey(i) && (notes[i] - clock).abs() < 0.03) return const SportInput(tap: {'lift'});
    }
    return SportInput.none;
  }

  @override
  CustomPainter painter(double time) => _GymPainter(this, time);
}

class _GymPainter extends CustomPainter {
  _GymPainter(this.g, this.time);
  final LiftGame g;
  final double time;

  @override
  void paint(Canvas c, Size s) {
    final u = (s.width / 70).floorToDouble().clamp(2.0, 9.0);
    c.px(0, 0, s.width, s.height, const Color(0xFF1C1A22));
    final floor = s.height * 0.62;
    c.px(0, floor, s.width, s.height - floor, const Color(0xFF6B4A2A));
    c.px(s.width * 0.2, floor - u, s.width * 0.6, u * 2, const Color(0xFF8C6A42));
    // sporcu ve bar
    final cx = s.width / 2;
    final shake = g.shake > 0 ? sin(time * 60) * u : 0.0;
    paintAthlete(c, cx, floor, u, g.me.color, arm: g.raise * 1.2, name: g.me.name);
    final barY = floor - u * (6 + g.raise * 14) + shake;
    c.px(cx - s.width * 0.32, barY, s.width * 0.64, u, const Color(0xFFCCCCCC));
    for (final side in [-1, 1]) {
      final px = cx + side * s.width * 0.3;
      c.px(px - u * 1.5, barY - u * 5, u * 3, u * 11, const Color(0xFFD7262E));
      c.px(px + side * u * 1.5 - u, barY - u * 4, u * 2, u * 9, const Color(0xFF1F4FD1));
    }
    // ritim şeridi
    final laneY = s.height * 0.8, laneH = u * 5;
    final hitX = s.width * 0.2;
    c.px(0, laneY, s.width, laneH, Colors.black54);
    c.px(hitX - u * 0.5, laneY - u, u, laneH + u * 2, const Color(0xFFFFE15A));
    final pxPerSec = s.width * 0.35;
    for (var i = 0; i < g.notes.length; i++) {
      final x = hitX + (g.notes[i] - g.clock) * pxPerSec;
      if (x < -u * 4 || x > s.width + u * 4) continue;
      final j = g.judged[i];
      final col = j == null ? Colors.white : (j == 2 ? const Color(0xFFFFE15A) : (j == 1 ? const Color(0xFF3BD16F) : const Color(0xFFD7262E)));
      c.px(x - u * 1.5, laneY + u, u * 3, laneH - u * 2, col);
    }
    // rakibin hedefi (bitince)
    final tp = TextPainter(
      text: TextSpan(
        text: g.done ? 'SEN ${g.myLift.round()} KG · RAKİP ${g.foeLift.round()} KG' : L('Hedef: rakipten ağır kaldır'),
        style: TextStyle(fontFamily: AppFonts.family, fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: s.width);
    tp.paint(c, Offset((s.width - tp.width) / 2, s.height * 0.93));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}
