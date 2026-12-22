import '../widgets/joy_settings.dart';
import '../l10n/lang.dart';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app/fonts.dart';
import 'sport_core.dart';

/// Okçuluk (ve curling gibi nişan sporları): 3 ok. Nişangâh nefesle salınır,
/// rüzgâr oku yana iter. ◀ ▶ ile nişanı rüzgârın tersine kaydır, salınım
/// merkezden geçerken AT. Rakip de sırayla atar; toplam puanı yüksek olan
/// kazanır. Kart gücü: salınımın genişliği (eli ne kadar sabit), rakibin isabeti.
class ArcheryGame extends SportGame {
  ArcheryGame(super.me, super.foe, {super.seed}) {
    _newWind();
  }

  @override
  SportKind get kind => SportKind.archery;
  @override
  String get hint => L('Rüzgâr oku yana iter: ◀ ▶ ile nişanı rüzgârın tersine kaydır, nişangâh ortadan geçerken AT.');
  @override
  double get duration => 36;
  @override
  bool get usesDirection => true;
  @override
  List<SportButtonSpec> get buttons => const [SportButtonSpec('shoot', 'AT', 'star', Color(0xFFD7262E), flex: 2)];

  static const arrows = 3;
  final mine = <Offset>[], theirs = <Offset>[];
  double wind = 0, aimX = 0, phase = 0, flight = -1, wait = 0.4;
  Offset? lastShot;

  double get sway => 0.26 * (1.15 - me.k);
  Offset get cross => Offset(aimX + sin(phase * 1.3) * sway, sin(phase * 2.1 + 0.7) * sway * 0.55);
  int points(Offset p) => max(0, 10 - (p.distance * 10).floor());
  int get myTotal => mine.fold(0, (a, p) => a + points(p));
  int get foeTotal => theirs.fold(0, (a, p) => a + points(p));

  @override
  (num, num) get score => (myTotal, foeTotal);

  void _newWind() => wind = (rng.nextDouble() * 2 - 1) * 0.9;

  /// Rüzgârın oku ittiği yatay mesafe.
  double get drift => wind * 0.3;

  @override
  void update(double dt, SportInput input) {
    phase += dt * 1.9;
    if (wait > 0) {
      wait -= dt;
      return;
    }
    if (flight >= 0) {
      flight += dt * 3;
      if (flight >= 1) {
        flight = -1;
        final p = lastShot!;
        mine.add(p);
        final pt = points(p);
        float(pt == 10 ? 'TAM ORTA!' : '+$pt', pt >= 9 ? const Color(0xFFFFE15A) : Colors.white, Offset(0.5 + p.dx * 0.35, 0.38 + p.dy * 0.35), big: pt >= 9);
        events.add(pt >= 9 ? 'perfect' : 'hit');
        // Rakip atışı: gücüne göre dağılım.
        final spread = 0.4 - 0.3 * foe.k;
        final a = rng.nextDouble() * pi * 2;
        final rr = (rng.nextDouble() + rng.nextDouble()) / 2 * spread;
        theirs.add(Offset(cos(a) * rr, sin(a) * rr));
        if (mine.length >= arrows) {
          wait = 0.8;
          finish(myTotal > foeTotal ? 0 : (foeTotal > myTotal ? 1 : (foe.power > me.power ? 1 : 0)));
          events.add(winner == 0 ? 'score' : 'concede');
          return;
        }
        _newWind();
        wait = 0.6;
      }
      return;
    }
    aimX = (aimX + JoySettings.fine(input.dir) * 0.5 * dt).clamp(-0.8, 0.8);
    if (input.tap.contains('shoot')) {
      final c = cross;
      // El titremesi: zayıf kartta ok daha çok sapar.
      final j = 0.03 + 0.28 * (1 - me.k);
      double n() => (rng.nextDouble() + rng.nextDouble() + rng.nextDouble() - 1.5) / 1.5;
      lastShot = Offset(c.dx + drift + n() * j, c.dy + n() * j);
      flight = 0;
      events.add('shot');
    }
    if (clock >= duration) {
      while (mine.length < arrows) {
        mine.add(const Offset(1, 1));
        theirs.add(Offset.zero);
      }
      finishByScore();
    }
  }

  @override
  SportInput debugBestInput() {
    if (flight >= 0 || wait > 0) return SportInput.none;
    final want = -drift;
    if ((aimX - want).abs() > 0.02) return SportInput(dir: (want - aimX).sign);
    final c = cross;
    if ((c.dx + drift).abs() < 0.05 && c.dy.abs() < 0.06) return const SportInput(tap: {'shoot'});
    return SportInput.none;
  }

  @override
  CustomPainter painter(double time) => _RangePainter(this, time);
}

class _RangePainter extends CustomPainter {
  _RangePainter(this.g, this.time);
  final ArcheryGame g;
  final double time;

  @override
  void paint(Canvas c, Size s) {
    final u = (s.width / 90).floorToDouble().clamp(2.0, 8.0);
    c.px(0, 0, s.width, s.height * 0.55, const Color(0xFF7EC8E8));
    c.px(0, s.height * 0.55, s.width, s.height * 0.45, const Color(0xFF5DA34A));
    // bulutlar rüzgârla kayar
    for (var i = 0; i < 4; i++) {
      final x = ((i * 0.3 + time * 0.04 * g.wind) % 1.2 - 0.1) * s.width;
      c.px(x, s.height * (0.06 + i % 2 * 0.08), u * 12, u * 3, Colors.white70);
    }
    final center = Offset(s.width / 2, s.height * 0.38);
    final rad = min(s.width, s.height) * 0.3;
    // ayak + hedef
    c.px(center.dx - u, center.dy, u * 2, s.height * 0.3, const Color(0xFF6B4A2A));
    const rings = [Colors.white, Colors.white, Colors.black, Colors.black, Color(0xFF2B7FC2), Color(0xFF2B7FC2), Color(0xFFD7262E), Color(0xFFD7262E), Color(0xFFF2D14A), Color(0xFFF2D14A)];
    for (var i = 0; i < 10; i++) {
      c.drawCircle(center, rad * (1 - i / 10), Paint()..color = rings[i]);
    }
    Offset P(Offset o) => center + o * rad;
    for (final p in g.theirs) {
      c.px(P(p).dx - u, P(p).dy - u, u * 2, u * 2, g.foe.color);
    }
    for (final p in g.mine) {
      c.px(P(p).dx - u, P(p).dy - u, u * 2, u * 2, g.me.color);
      c.px(P(p).dx - u * 0.3, P(p).dy - u * 0.3, u * 0.6, u * 0.6, Colors.white);
    }
    // uçan ok
    if (g.flight >= 0) {
      final p = P(g.lastShot!);
      final k = 1 - g.flight;
      c.px(p.dx - u * 0.5, p.dy + k * s.height * 0.5, u, u * 4 * (1 + k * 2), const Color(0xFF5A3A1A));
    } else if (!g.done) {
      final cr = P(g.cross);
      final pen = Paint()..color = const Color(0xFFFF2E5B)..strokeWidth = u * 0.8;
      c.drawLine(cr - Offset(u * 4, 0), cr - Offset(u * 1.5, 0), pen);
      c.drawLine(cr + Offset(u * 4, 0), cr + Offset(u * 1.5, 0), pen);
      c.drawLine(cr - Offset(0, u * 4), cr - Offset(0, u * 1.5), pen);
      c.drawLine(cr + Offset(0, u * 4), cr + Offset(0, u * 1.5), pen);
      // rüzgârla düşeceği yer (soluk)
      final land = P(g.cross + Offset(g.drift, 0));
      c.drawCircle(land, u * 1.2, Paint()..color = const Color(0x66FFFFFF));
    }
    // rüzgâr göstergesi
    final wy = s.height * 0.92, wx = s.width / 2;
    final len = g.wind * s.width * 0.3;
    c.px(min(wx, wx + len), wy - u, len.abs(), u * 2, Colors.white);
    final tip = wx + len;
    c.px(tip + (len >= 0 ? 0 : -u * 2), wy - u * 2, u * 2, u * 4, Colors.white);
    final tp = TextPainter(
      text: TextSpan(text: '${L('RÜZGÂR')} ${(g.wind.abs() * 10).toStringAsFixed(1)} · ${L('OK')} ${min(g.mine.length + 1, ArcheryGame.arrows)}/${ArcheryGame.arrows}', style: TextStyle(fontFamily: AppFonts.family, fontSize: 12, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Colors.black, offset: Offset(1, 1))])),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(wx - tp.width / 2, wy - u * 3 - tp.height));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}
