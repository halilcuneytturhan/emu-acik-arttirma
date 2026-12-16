import 'dart:math';

import 'package:flutter/material.dart';
import '../l10n/lang.dart';

import 'sport_core.dart';

/// 1'e 1 basketbol (yandan görünüş, sağdaki pota). Top sırayla el değiştirir.
///  - Hücumda: ◀ ▶ ile pota/rakip arasında boşluk ara, ŞUT basılı tut, şut
///    ibresi yeşil bölgedeyken bırak. Potanın dibinde ŞUT → SMAÇ (yüksek
///    isabet ama rakip blok deneyebilir). Uzaktan 3 sayı.
///  - Savunmada: rakip top sürerken top yerden sekerken ÇAL; rakip şuta
///    kalkınca hemen BLOK.
/// Kart gücü: yeşil bölgenin genişliği, adım hızı, çalma/blok şansı.
class BasketballGame extends SportGame {
  BasketballGame(super.me, super.foe, {super.seed}) {
    _newPossession(0);
  }

  @override
  SportKind get kind => SportKind.basketball;
  @override
  String get hint => L('Hücum: ŞUT basılı tut, ibre yeşildeyken bırak. Savunma: top sekerken ÇAL, şutta BLOK.');
  @override
  double get duration => 40;
  @override
  double get pace => 0.6;
  @override
  bool get usesDirection => true;

  @override
  List<SportButtonSpec> get buttons => attacking == 0
      ? const [SportButtonSpec('shoot', 'ŞUT', 'ball', Color(0xFFE5731F), flex: 2, holdable: true)]
      : const [
          SportButtonSpec('steal', 'ÇAL', 'palm', Color(0xFF1F9D55)),
          SportButtonSpec('block', 'BLOK', 'shield', Color(0xFF1F4FD1)),
        ];

  final pts = [0, 0];
  @override
  (num, num) get score => (pts[0], pts[1]);

  /// Saha 0 (sol, orta saha) … 1 (pota altı). Pota x = 1.
  double atkX = 0.3, defX = 0.6;
  int attacking = 0;
  double dribble = 0; // top sekme fazı
  double meter = 0; // şut ibresi 0..1
  bool charging = false;
  double shotT = -1; // havadaki top 0..1
  bool shotIn = false, dunk = false;
  int shotPts = 2;
  double cooldown = 0; // hücum değişimi sonrası kısa ara
  double botShootAt = 0, botStealCd = 0, blockWindow = 0, stealCd = 0, possClock = 0;

  SportAthlete get _atk => attacking == 0 ? me : foe;
  double get greenWidth => 0.14 + 0.12 * _atk.k;
  double get greenCenter => 0.72;
  bool get inPaint => atkX > 0.84;

  void _newPossession(int side) {
    attacking = side;
    atkX = 0.15;
    defX = 0.62;
    charging = false;
    meter = 0;
    shotT = -1;
    cooldown = 0.7;
    possClock = 0;
    botShootAt = 2.2 + rng.nextDouble() * 2.5;
    blockWindow = 0;
  }

  void _release() {
    charging = false;
    final dist = 1 - atkX;
    dunk = inPaint;
    shotPts = dist > 0.55 ? 3 : 2;
    final miss = (meter - greenCenter).abs();
    final timing = dunk ? 0.92 : (miss < greenWidth / 2 ? 0.88 : max(0.05, 0.5 - miss * 2.2));
    final open = ((atkX - defX).abs() * 4).clamp(dunk ? 0.75 : 0.35, 1.0); // savunmacı uzaksa rahat
    final range = dunk ? 1.0 : (1 - dist * 0.45);
    final p = timing * open * range * (0.45 + 0.7 * _atk.k);
    shotIn = rng.nextDouble() < p;
    // Rakip yakınsa blok dener.
    if (attacking == 0 && (atkX - defX).abs() < 0.1 && rng.nextDouble() < 0.1 + 0.3 * foe.k - 0.12 * me.k) {
      shotIn = false;
      float('BLOKLANDI', const Color(0xFFFF8A8A), Offset(atkX * 0.8 + 0.1, 0.35));
    }
    shotT = 0;
    blockWindow = dunk ? 0.32 : 0.22;
    events.add('shot');
  }

  @override
  void update(double dt, SportInput input) {
    if (clock >= duration && shotT < 0) return finishByScore();
    dribble += dt * 7;
    possClock += dt;
    stealCd = max(0, stealCd - dt);
    if (cooldown > 0) {
      cooldown -= dt;
      return;
    }
    // Havadaki top
    if (shotT >= 0) {
      blockWindow -= dt;
      if (attacking == 1 && blockWindow > 0 && input.tap.contains('block')) {
        blockWindow = 0;
        final near = (atkX - defX).abs() < 0.2;
        if (near && rng.nextDouble() < 0.2 + 0.5 * me.k - 0.35 * foe.k) {
          float('BLOK!', const Color(0xFF7FB2FF), Offset(atkX * 0.8 + 0.1, 0.35), big: true);
          events.add('block');
          _newPossession(0);
          return;
        }
      }
      shotT += dt * (dunk ? 2.4 : 1.4);
      if (shotT >= 1) {
        if (shotIn) {
          pts[attacking] += shotPts;
          float(dunk ? '${L('SMAÇ!')} +$shotPts' : '+$shotPts', const Color(0xFFFFE15A), const Offset(0.86, 0.25), big: true);
          events.add(attacking == 0 ? 'score' : 'concede');
        } else {
          float('KAÇTI', Colors.white70, const Offset(0.86, 0.3));
          events.add('miss');
        }
        _newPossession(1 - attacking);
      }
      return;
    }

    if (attacking == 0) {
      // Oyuncu hücumda
      final spd = 0.32 + 0.22 * me.k;
      atkX = (atkX + input.dir * spd * dt).clamp(0.05, 0.95);
      // Savunmacı araya girer, gücüyle hızlanır
      final target = min(0.92, atkX + 0.12);
      defX += (target - defX).clamp(-1.0, 1.0) * dt * (1.4 + 1.6 * foe.k);
      if (input.hold.contains('shoot')) {
        charging = true;
        meter += dt * (0.95 + 0.2 * (1 - me.k));
        if (meter > 1.05) {
          meter = 1.05;
          _release();
        }
      } else if (charging) {
        _release();
      } else {
        meter = 0;
        // Savunmacı yakındaysa top çalabilir
        botStealCd -= dt;
        if (botStealCd <= 0 && (atkX - defX).abs() < 0.1) {
          botStealCd = 1.2;
          if (rng.nextDouble() < 0.12 + 0.25 * foe.k - 0.15 * me.k) {
            float('ÇALDI!', const Color(0xFFFF8A8A), Offset(atkX * 0.8 + 0.1, 0.4), big: true);
            events.add('stolen');
            _newPossession(1);
          }
        }
      }
      if (possClock > 8 && !charging) {
        float('24 SANİYE!', Colors.white70, const Offset(0.5, 0.3));
        _newPossession(1);
      }
    } else {
      // Bot hücumda: potaya sürer, uygun anda şut çeker.
      final spd = 0.22 + 0.2 * foe.k;
      final blocked = (defX - atkX) < 0.08 && defX > atkX;
      atkX = (atkX + (blocked ? 0.25 : 1) * spd * dt).clamp(0.05, 0.93);
      defX = (defX + input.dir * (0.34 + 0.2 * me.k) * dt).clamp(0.05, 0.98);
      if (input.tap.contains('steal') && stealCd <= 0) {
        stealCd = 0.9;
        final low = sin(dribble) < -0.4; // top yerdeyken
        final near = (atkX - defX).abs() < 0.14;
        if (near && low && rng.nextDouble() < 0.15 + 0.5 * me.k - 0.35 * foe.k) {
          float('ÇALDIN!', const Color(0xFF7CFFB0), Offset(atkX * 0.8 + 0.1, 0.4), big: true);
          events.add('steal');
          _newPossession(0);
          return;
        }
        float('KAÇIRDIN', Colors.white54, Offset(atkX * 0.8 + 0.1, 0.45));
      }
      if (possClock > botShootAt || atkX > 0.9) {
        meter = greenCenter + (rng.nextDouble() - 0.5) * (0.5 - 0.35 * foe.k);
        _release();
      }
    }
  }

  @override
  SportInput debugBestInput() {
    if (attacking == 0 && shotT < 0) {
      if (charging) {
        return (meter - greenCenter).abs() < greenWidth * 0.3 ? const SportInput() : const SportInput(hold: {'shoot'});
      }
      return atkX < 0.86 ? const SportInput(dir: 1) : const SportInput(hold: {'shoot'});
    }
    if (attacking == 1) {
      if (shotT >= 0) return const SportInput(tap: {'block'});
      final d = (atkX + 0.05 - defX).sign;
      return SportInput(dir: d, tap: sin(dribble) < -0.6 && stealCd <= 0 ? {'steal'} : const {});
    }
    return const SportInput();
  }

  @override
  CustomPainter painter(double time) => _CourtPainter(this, time);
}

class _CourtPainter extends CustomPainter {
  _CourtPainter(this.g, this.time);
  final BasketballGame g;
  final double time;

  @override
  void paint(Canvas c, Size s) {
    final u = (s.width / 64).floorToDouble().clamp(2.0, 9.0);
    // tribün
    c.px(0, 0, s.width, s.height, const Color(0xFF1A1424));
    for (var i = 0; i < 40; i++) {
      final x = (i * 37 % 100) / 100 * s.width;
      final y = (i * 53 % 60) / 100 * s.height * 0.4 + 6;
      c.px(x, y + (sin(time * 6 + i) > 0.6 ? -u : 0), u * 2, u * 2, [const Color(0xFF6B4A8C), const Color(0xFFB0485A), const Color(0xFF4A7AB0)][i % 3]);
    }
    // parke
    final floorY = s.height * 0.86 - u * 18;
    c.px(0, floorY, s.width, s.height - floorY, const Color(0xFFC98A4B));
    for (var x = 0.0; x < s.width; x += u * 8) {
      c.px(x, floorY, u * 0.5, s.height - floorY, const Color(0xFFB57A3E));
    }
    // boya alanı ve 3'lük çizgisi
    double px(double v) => s.width * (0.04 + v * 0.84);
    c.px(px(0.84), floorY + u * 6, s.width - px(0.84), u * 8, const Color(0xFFB0485A).withValues(alpha: 0.7));
    c.px(px(0.45), floorY + u * 4, u, s.height - floorY - u * 8, Colors.white70);
    // pota
    final groundY = s.height * 0.86;
    final rimX = px(1.0) - u * 2, rimY = groundY - u * 30;
    c.px(s.width - u * 3, rimY - u * 10, u * 2, groundY - rimY + u * 10, const Color(0xFF8A8F99));
    c.px(s.width - u * 4, rimY - u * 10, u * 2, u * 12, Colors.white);
    c.px(rimX - u * 6, rimY, u * 7, u, const Color(0xFFE5731F));
    for (var i = 0; i < 4; i++) {
      c.px(rimX - u * 5.5 + i * u * 1.5, rimY + u, u * 0.5, u * 4, Colors.white70);
    }
    final atkKit = g.attacking == 0 ? g.me.color : g.foe.color;
    final defKit = g.attacking == 0 ? g.foe.color : g.me.color;
    final ax = px(g.atkX), dx = px(g.defX);
    final jump = g.shotT >= 0 ? sin(min(1.0, g.shotT * 2) * pi) * u * 8 : 0.0;
    paintAthlete(c, dx, groundY - (g.blockWindow > 0 ? u * 4 : 0), u, defKit, pose: time * 1.5, facingLeft: true, arm: g.blockWindow > 0 ? 1 : 0.3, name: g.attacking == 0 ? g.foe.name : g.me.name);
    paintAthlete(c, ax, groundY - jump, u, atkKit, pose: g.shotT >= 0 ? 0 : time * 2, arm: g.charging || g.shotT >= 0 ? 1 : 0, name: g.attacking == 0 ? g.me.name : g.foe.name);
    // top
    Offset ball;
    if (g.shotT >= 0) {
      final t = g.shotT.clamp(0.0, 1.0);
      final from = Offset(ax + u * 3, groundY - jump - u * 16);
      final to = Offset(rimX - u * 2.5, rimY - u * 2 + (g.shotIn ? 0 : -u * 3));
      ball = Offset.lerp(from, to, t)! - Offset(0, sin(t * pi) * (g.dunk ? u * 4 : s.height * 0.18));
      if (t > 0.95 && g.shotIn) ball = ball + Offset(0, u * 3);
    } else if (g.charging) {
      ball = Offset(ax + u * 3, groundY - u * 18);
    } else {
      final b = (sin(g.dribble) + 1) / 2;
      ball = Offset(ax + u * 4, groundY - u * 2 - b * u * 7);
    }
    c.drawCircle(ball, u * 2.2, Paint()..color = const Color(0xFFE5731F));
    c.px(ball.dx - u * 2, ball.dy - u * 0.25, u * 4, u * 0.5, const Color(0xFF5A2A0A));
    // şut ibresi
    if (g.attacking == 0 && (g.charging || g.shotT < 0)) {
      final bx = s.width * 0.08, by = u * 3, bw = s.width * 0.5, bh = u * 4;
      c.px(bx - u, by - u, bw + u * 2, bh + u * 2, Colors.black);
      c.px(bx, by, bw, bh, const Color(0xFF2A2C33));
      c.px(bx + bw * (g.greenCenter - g.greenWidth / 2), by, bw * g.greenWidth, bh, const Color(0xFF3BD16F));
      c.px(bx + bw * min(1.0, g.meter) - u * 0.5, by - u, u * 1.5, bh + u * 2, Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}
