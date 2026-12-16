import '../l10n/lang.dart';
import 'dart:math';

import 'package:flutter/material.dart';

import 'sport_core.dart';

enum FoeState { idle, windup, strike, open, guard }

/// Boks / güreş / eskrim / taekwondo: zamanlamalı vuruş ve blok. Rakip
/// vurmadan önce kolunu çeker (kırmızı ünlem): o anda BLOK'u basılı tut.
/// Bloktan sonra rakip açık kalır, hemen VUR → KONTRA (iki kat hasar).
/// Gardı kapalıyken vurmak az işler. Süre bitince canı fazla olan kazanır.
/// Kart gücü: hasar, dayanıklılık, rakibin hamle hızı.
class FightGame extends SportGame {
  FightGame(super.me, super.foe, {super.seed}) {
    myHp = myMax = 90 + 30 * me.k;
    foeHp = foeMax = (90 + 30 * foe.k) * 1.25; // rakip gardlı ve dayanıklı oynar
    _next = 1.0;
  }

  @override
  SportKind get kind => SportKind.fight;
  @override
  String get hint => L('Rakip kolunu çekince BLOK\'u basılı tut, bloktan sonra hemen VUR: KONTRA!');
  @override
  double get duration => 25;
  @override
  List<SportButtonSpec> get buttons => const [
    SportButtonSpec('block', 'BLOK', 'shield', Color(0xFF1F4FD1), holdable: true),
    SportButtonSpec('hit', 'VUR', 'glove', Color(0xFFD7262E), flex: 2),
  ];

  late double myHp, myMax, foeHp, foeMax;
  FoeState state = FoeState.idle;
  double _next = 1, cd = 0, myFlash = 0, foeFlash = 0, punch = 0, foePunch = 0;
  bool blocking = false;

  bool get telegraph => state == FoeState.windup;
  bool get foeOpen => state == FoeState.open;
  bool get foeGuard => state == FoeState.guard;
  /// Güç oranı: dövüşte kartlar arasındaki fark doğrudan hasara yansır.
  double get rel => ((me.power + 1) / (foe.power + 1)).clamp(0.3, 3.0);
  double get hitCd => 0.75 - 0.3 * me.k;
  double get windup => 0.8 - 0.28 * foe.k; // en hızlısı ~0.52 s

  @override
  (num, num) get score => ((myHp / myMax * 100).round(), (foeHp / foeMax * 100).round());

  @override
  double fill(String id) => id == 'hit' ? (cd <= 0 ? 1 : 1 - cd / hitCd) : 1;

  void _foeState(FoeState s, double t) {
    state = s;
    _next = t;
  }

  @override
  void update(double dt, SportInput input) {
    cd = max(0, cd - dt);
    myFlash = max(0, myFlash - dt);
    foeFlash = max(0, foeFlash - dt);
    punch = max(0, punch - dt);
    foePunch = max(0, foePunch - dt);
    blocking = input.hold.contains('block');
    if (input.tap.contains('hit') && cd <= 0 && !blocking) {
      cd = hitCd;
      punch = 0.18;
      var dmg = (3 + 6 * me.k) * pow(rel, 1.2);
      if (foeOpen) {
        dmg *= 2.0;
        float('KONTRA!', const Color(0xFFFFE15A), const Offset(0.68, 0.25), big: true);
        events.add('smash');
        _foeState(FoeState.idle, 0.6);
      } else if (foeGuard || rng.nextDouble() < 0.65 + 0.4 * foe.k - 0.25 * me.k) {
        dmg *= 0.25;
        float('GARD', Colors.white70, const Offset(0.68, 0.3));
        events.add('hit');
        // Gardı dövmek cezalı: rakip hızlı bir karşı yumruk sallar.
        if (rng.nextDouble() < 0.35 + 0.3 * foe.k) {
          final jab = (3 + 6 * foe.k) * pow(1 / rel, 0.6);
          myHp -= jab;
          myFlash = 0.15;
          foePunch = 0.15;
          float('-${jab.round()}', const Color(0xFFFF8A8A), const Offset(0.3, 0.42));
        }
      } else {
        events.add('hit');
      }
      foeHp -= dmg;
      foeFlash = 0.15;
      float('-${dmg.round()}', Colors.white, const Offset(0.7, 0.4));
    }
    _next -= dt;
    if (_next <= 0) {
      switch (state) {
        case FoeState.idle || FoeState.guard || FoeState.open:
          final r = rng.nextDouble();
          if (r < 0.65 + 0.15 * foe.k) {
            _foeState(FoeState.windup, windup);
          } else {
            _foeState(FoeState.guard, 0.6 + rng.nextDouble() * 0.5);
          }
        case FoeState.windup:
          _foeState(FoeState.strike, 0.12);
          foePunch = 0.2;
          var dmg = (5 + 11 * foe.k) * pow(1 / rel, 0.6);
          if (blocking && rng.nextDouble() < 0.6 + 0.45 * me.k - 0.3 * foe.k) {
            dmg *= 0.15;
            float('BLOK!', const Color(0xFF7FB2FF), const Offset(0.3, 0.3), big: true);
            events.add('block');
            _foeState(FoeState.open, 0.55 + 0.25 * me.k);
          } else {
            if (blocking) float('GARD KIRILDI', const Color(0xFFFF8A8A), const Offset(0.3, 0.3));
            events.add('concede');
          }
          myHp -= dmg;
          myFlash = 0.15;
          float('-${dmg.round()}', const Color(0xFFFF8A8A), const Offset(0.3, 0.42));
        case FoeState.strike:
          _foeState(FoeState.idle, 0.3 + rng.nextDouble() * (0.7 - 0.35 * foe.k));
      }
    }
    if (foeHp <= 0 || myHp <= 0) {
      say('NAKAVT!', t: 1.4);
      foeHp = max(0, foeHp);
      myHp = max(0, myHp);
      finish(foeHp <= 0 ? 0 : 1);
    } else if (clock >= duration) {
      finishByScore();
    }
  }

  @override
  SportInput debugBestInput() {
    if (telegraph && _next < windup * 0.8) return const SportInput(hold: {'block'});
    if (foeOpen || (state == FoeState.idle && _next > 0.3)) return const SportInput(tap: {'hit'});
    return SportInput.none;
  }

  @override
  CustomPainter painter(double time) => _RingPainter(this, time);
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.g, this.time);
  final FightGame g;
  final double time;

  @override
  void paint(Canvas c, Size s) {
    final u = (s.width / 70).floorToDouble().clamp(2.0, 9.0);
    c.px(0, 0, s.width, s.height, const Color(0xFF120E18));
    // spot ışığı
    c.drawOval(Rect.fromCenter(center: Offset(s.width / 2, s.height * 0.8), width: s.width * 0.95, height: s.height * 0.35), Paint()..color = const Color(0x33FFF2C0));
    final floor = s.height * 0.78;
    c.px(0, floor, s.width, s.height - floor, const Color(0xFF2C4F8C));
    c.px(0, floor, s.width, u, const Color(0xFF3E68B0));
    // halatlar
    for (var i = 0; i < 3; i++) {
      final y = floor - s.height * (0.18 + i * 0.12);
      c.px(0, y, s.width, u * 0.8, [const Color(0xFFD7262E), Colors.white, const Color(0xFF1F4FD1)][i]);
    }
    c.px(u * 2, floor - s.height * 0.45, u * 2, s.height * 0.45, const Color(0xFF8A8F99));
    c.px(s.width - u * 4, floor - s.height * 0.45, u * 2, s.height * 0.45, const Color(0xFF8A8F99));
    // dövüşçüler (büyük)
    final mx = s.width * 0.34 + (g.punch > 0 ? u * 4 : 0) - (g.myFlash > 0 ? u * 2 : 0);
    final fx = s.width * 0.66 - (g.foePunch > 0 ? u * 4 : 0) + (g.foeFlash > 0 ? u * 2 : 0);
    final bob = sin(time * 6) * u * 0.5;
    paintAthlete(c, mx, floor + bob, u, g.me.color, pose: 0.1, arm: g.punch > 0 || g.blocking ? 1 : 0.3, name: g.me.name);
    paintAthlete(c, fx, floor - bob, u, g.foe.color, pose: 0.1, facingLeft: true, arm: g.telegraph ? -0.3 : (g.foePunch > 0 || g.foeGuard ? 1 : 0.3), name: g.foe.name);
    // eldivenler
    final glove = Paint()..color = const Color(0xFFD7262E);
    c.drawRect(Rect.fromLTWH(mx + u * (g.punch > 0 ? 6 : 3.5), floor - u * (g.blocking ? 15 : 11), u * 2.5, u * 2.5), glove);
    c.drawRect(Rect.fromLTWH(fx - u * (g.foePunch > 0 ? 8.5 : 6), floor - u * (g.foeGuard ? 15 : 11), u * 2.5, u * 2.5), Paint()..color = const Color(0xFF1F4FD1));
    if (g.blocking) {
      c.drawRect(Rect.fromLTWH(mx + u * 4, floor - u * 17, u, u * 10), Paint()..color = const Color(0x997FB2FF));
    }
    if (g.telegraph) {
      final k = (sin(time * 30) + 1) / 2;
      c.px(fx - u * 0.75, floor - u * 23, u * 1.5, u * 4, Color.lerp(const Color(0xFFD7262E), Colors.white, k)!);
      c.px(fx - u * 0.75, floor - u * 18, u * 1.5, u * 1.5, Color.lerp(const Color(0xFFD7262E), Colors.white, k)!);
    }
    if (g.foeOpen) {
      c.px(fx - u * 4, floor - u * 22, u * 8, u * 2, const Color(0xFFFFE15A));
    }
    // can barları
    void bar(double x, double frac, Color col, bool right) {
      final w = s.width * 0.4, h = u * 2.5;
      c.px(x - u * 0.5, u * 2 - u * 0.5, w + u, h + u, Colors.black);
      c.px(x, u * 2, w, h, const Color(0xFF2A2C33));
      final fw = w * frac.clamp(0.0, 1.0);
      c.px(right ? x + w - fw : x, u * 2, fw, h, col);
    }

    bar(s.width * 0.05, g.myHp / g.myMax, g.me.color, false);
    bar(s.width * 0.55, g.foeHp / g.foeMax, g.foe.color, true);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}
