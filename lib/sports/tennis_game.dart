import 'dart:math';

import 'package:flutter/material.dart';
import '../l10n/lang.dart';

import 'sport_core.dart';

/// Tenis rallisi (üstten görünüş, sen alttasın). ◀ ▶ ile topun düşeceği
/// yere koş, top vuruş bölgesine gelince VUR. Vururken ◀ ya da ▶ basılıysa
/// topu o köşeye yollarsın; tam zamanlama daha sert vuruş demek. Rakip
/// yetişemezse ya da hata yaparsa sayı senin. 4 sayıyı alan kazanır.
/// Kart gücü: koşu hızı, raket menzili, vuruş sertliği, tam zamanlama penceresi.
class TennisGame extends SportGame {
  TennisGame(super.me, super.foe, {super.seed}) {
    _serve(rng.nextBool() ? 0 : 1);
  }

  @override
  SportKind get kind => SportKind.tennis;
  @override
  String get hint => L('◀ ▶ topa koş, top sarı bölgedeyken VUR. Vururken yön basılıysa köşeye gider.');
  @override
  double get duration => 40;
  @override
  bool get usesDirection => true;
  @override
  List<SportButtonSpec> get buttons => const [SportButtonSpec('hit', 'VUR', 'bolt', Color(0xFF3BA55C), flex: 2)];

  final pts = [0, 0];
  @override
  (num, num) get score => (pts[0], pts[1]);

  double meX = 0.5, foeX = 0.5;

  /// Top: y 0 rakip çizgisi, 1 senin çizgin. [toMe] bana doğru mu geliyor.
  double bx = 0.5, by = 0.1, fromX = 0.5, toX = 0.5, pace = 0.8;
  bool toMe = true, live = false, swung = false;
  double pause = 0, swingT = 0;
  int rally = 0;

  double get hitY => 0.88;
  // İnsan tepki süresine göre: vuruş bölgesi ±~140 ms, tam vuruş ±~60-90 ms.
  double get perfect => 0.06 + 0.04 * me.k;
  double get reach => 0.1 + 0.06 * me.k;

  void _serve(int server) {
    live = true;
    rally = 0;
    swung = false;
    if (server == 1) {
      _launch(fromRival: true, x: foeX, target: 0.2 + rng.nextDouble() * 0.6, p: 0.55 + 0.25 * foe.k);
    } else {
      // Sen servis atarsın: kolay bir top rakibe.
      _launch(fromRival: false, x: meX, target: 0.35 + rng.nextDouble() * 0.3, p: 0.6 + 0.2 * me.k);
    }
    pause = 0.8;
  }

  void _launch({required bool fromRival, required double x, required double target, required double p}) {
    toMe = fromRival;
    fromX = x;
    toX = target.clamp(0.06, 0.94);
    bx = x;
    by = fromRival ? 0.1 : hitY;
    pace = p;
    swung = false;
  }

  void _point(int w, String why) {
    pts[w]++;
    float(why, w == 0 ? const Color(0xFFFFE15A) : const Color(0xFFFF8A8A), const Offset(0.5, 0.45), big: true);
    events.add(w == 0 ? 'score' : 'concede');
    live = false;
    pause = 1.0;
    if (pts[w] >= 4) finish(w);
  }

  @override
  void update(double dt, SportInput input) {
    swingT = max(0, swingT - dt);
    meX = (meX + input.dir * (0.55 + 0.4 * me.k) * dt).clamp(0.04, 0.96);
    if (clock >= duration && !live) return finishByScore();
    if (pause > 0) {
      pause -= dt;
      if (pause <= 0 && !live) _serve((pts[0] + pts[1]).isEven ? 1 : 0);
      return;
    }
    if (!live) return;
    final travel = hitY - 0.1;
    if (toMe) {
      by += dt * pace * 1.1;
      final t = ((by - 0.1) / travel).clamp(0.0, 1.0);
      bx = fromX + (toX - fromX) * t;
      if (input.tap.contains('hit') && !swung) {
        swung = true;
        swingT = 0.25;
        final dy = (by - hitY).abs();
        final dx = (bx - meX).abs();
        if (dy < 0.16 && dx < reach) {
          final great = dy < perfect;
          final aim = input.dir < 0 ? 0.15 : (input.dir > 0 ? 0.85 : 0.5);
          final err = (great ? 0.03 + 0.12 * (1 - me.k) : 0.16) * (rng.nextDouble() - 0.5) * 2;
          final p = (0.5 + 0.7 * me.k) * (great ? 1.2 : 0.9);
          // Sert gelen topu karşılamak zayıf kart için zor: file riski.
          if (rng.nextDouble() < (0.03 + pace * 0.16 - 0.16 * me.k) * (great ? 0.7 : 1.3)) {
            _point(1, L('FİLE'));
            return;
          }
          rally++;
          events.add(great ? 'smash' : 'hit');
          if (great) float('TAM!', const Color(0xFFFFE15A), Offset(meX, 0.8));
          _launch(fromRival: false, x: bx, target: aim + err, p: p);
          // Kenar dışı riski: köşeye zayıf vuruş
          if (toX <= 0.06 || toX >= 0.94) {
            _point(1, 'AUT');
          }
          return;
        }
      }
      if (by > 1.02) _point(1, rally == 0 ? 'AS!' : L('SAYI RAKİBİN'));
    } else {
      by -= dt * pace * 1.1;
      final t = ((hitY - by) / travel).clamp(0.0, 1.0);
      bx = fromX + (toX - fromX) * t;
      // Rakip topa koşar
      final speed = 0.58 + 0.42 * foe.k;
      foeX += (toX - foeX).clamp(-speed * dt, speed * dt);
      if (by <= 0.1) {
        final gap = (foeX - toX).abs();
        final foeReach = 0.11 + 0.06 * foe.k;
        if (gap > foeReach) return _point(0, L('KAZANAN VURUŞ!'));
        final errP = (pace * 0.12 + gap * 1.0 - 0.24 * foe.k).clamp(0.02, 0.8);
        if (rng.nextDouble() < errP) return _point(0, rng.nextBool() ? L('FİLE!') : 'AUT!');
        rally++;
        events.add('hit');
        final aggr = 0.22 + 0.3 * foe.k;
        final target = rng.nextBool() ? 0.5 - aggr - rng.nextDouble() * 0.2 : 0.5 + aggr + rng.nextDouble() * 0.2;
        _launch(fromRival: true, x: foeX, target: target, p: 0.55 + 0.4 * foe.k + min(rally, 10) * 0.02);
      }
    }
  }

  @override
  SportInput debugBestInput() {
    if (!live || !toMe) return SportInput(dir: ((0.5 - meX) * 6).clamp(-1.0, 1.0).roundToDouble());
    final dir = ((toX - meX) * 12).clamp(-1.0, 1.0);
    final aimDir = foeX > 0.5 ? -1.0 : 1.0;
    if ((by - hitY).abs() < perfect * 0.8 && !swung) return SportInput(dir: aimDir, tap: const {'hit'});
    return SportInput(dir: dir.abs() < 0.2 ? 0 : dir);
  }

  @override
  CustomPainter painter(double time) => _TennisPainter(this, time);
}

class _TennisPainter extends CustomPainter {
  _TennisPainter(this.g, this.time);
  final TennisGame g;
  final double time;

  @override
  void paint(Canvas c, Size s) {
    final u = (s.width / 90).floorToDouble().clamp(2.0, 8.0);
    c.px(0, 0, s.width, s.height, const Color(0xFF2E6E3A)); // çim dışı
    final l = s.width * 0.1, r = s.width * 0.9, t = s.height * 0.06, b = s.height * 0.96;
    c.px(l, t, r - l, b - t, const Color(0xFF3F8F4C));
    for (var y = t; y < b; y += u * 6) {
      c.px(l, y, r - l, u * 3, const Color(0xFF449A52));
    }
    final line = Colors.white.withValues(alpha: 0.9);
    c.px(l, t, r - l, u * 0.7, line);
    c.px(l, b - u * 0.7, r - l, u * 0.7, line);
    c.px(l, t, u * 0.7, b - t, line);
    c.px(r - u * 0.7, t, u * 0.7, b - t, line);
    c.px(s.width / 2 - u * 0.35, t + (b - t) * 0.22, u * 0.7, (b - t) * 0.56, line);
    c.px(l, t + (b - t) * 0.22, r - l, u * 0.5, line);
    c.px(l, t + (b - t) * 0.78, r - l, u * 0.5, line);
    // file
    final ny = t + (b - t) * 0.5;
    c.px(l - u * 2, ny - u, r - l + u * 4, u * 2, const Color(0xFFEDEDED));
    for (var x = l; x < r; x += u * 2) {
      c.px(x, ny - u * 0.5, u, u, Colors.black26);
    }
    double X(double v) => l + (r - l) * v;
    double Y(double v) => t + (b - t) * v;
    // vuruş bölgesi
    if (g.toMe && g.live) {
      c.px(l, Y(g.hitY - 0.04), r - l, Y(0.08) - t, const Color(0x33FFE15A));
      c.px(l, Y(g.hitY - g.perfect), r - l, Y(g.perfect * 2) - t, const Color(0x55FFE15A));
    }
    paintAthlete(c, X(g.foeX), Y(0.1), u, g.foe.color, pose: time * 2, name: g.foe.name);
    paintAthlete(c, X(g.meX), Y(0.97), u, g.me.color, pose: time * 2, arm: g.swingT > 0 ? 1 : 0.2, name: g.me.name);
    // raket
    c.px(X(g.meX) + u * 3, Y(0.97) - u * (g.swingT > 0 ? 15 : 11), u * 2, u * 3, const Color(0xFF222222));
    // top ve gölgesi (yükseklik yayı)
    final prog = g.toMe ? (g.by - 0.1) / (g.hitY - 0.1) : (g.hitY - g.by) / (g.hitY - 0.1);
    final h = sin(prog.clamp(0.0, 1.0) * pi) * u * 8;
    if (g.live) {
      c.drawOval(Rect.fromCenter(center: Offset(X(g.bx), Y(g.by)), width: u * 3, height: u * 1.2), Paint()..color = Colors.black38);
      c.drawCircle(Offset(X(g.bx), Y(g.by) - h), u * 1.4, Paint()..color = const Color(0xFFD7F03A));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}
