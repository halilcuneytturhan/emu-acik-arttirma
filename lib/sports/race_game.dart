import 'dart:math';

import 'package:flutter/material.dart';
import '../l10n/lang.dart';

import 'sport_core.dart';

enum RaceLook { track, water, ice, road }

RaceLook raceLookOf(String branch) {
  final b = branch.toLowerCase();
  if (b.contains('yüz') || b.contains('kürek') || b.contains('su')) return RaceLook.water;
  if (b.contains('kayak') || b.contains('paten') || b.contains('buz')) return RaceLook.ice;
  if (b.contains('bisiklet')) return RaceLook.road;
  return RaceLook.track;
}

/// Ritim yarışı (atletizm, yüzme, kürek, bisiklet, kayak…). SOL ve SAĞ'a
/// sırayla, ritimle bas: her doğru adım hız verir. Aynı tuşu art arda döversen
/// tökezlersin, çok hızlı basmak da işe yaramaz; ritim çizgisi yeşilken bas.
/// Kart gücü en yüksek hızı ve ivmeyi belirler.
class RaceGame extends SportGame {
  RaceGame(super.me, super.foe, {super.seed, String branch = ''}) : look = raceLookOf(branch);
  final RaceLook look;

  @override
  SportKind get kind => SportKind.race;
  @override
  String get hint => L('SOL ve SAĞ\'a sırayla bas. Ritim çubuğu yeşilken basmak en çok hızı verir.');
  @override
  double get duration => 25;
  @override
  List<SportButtonSpec> get buttons => const [
    SportButtonSpec('l', 'SOL', 'paw', Color(0xFF1F4FD1)),
    SportButtonSpec('r', 'SAĞ', 'paw', Color(0xFFD7262E)),
  ];

  static const length = 100.0;
  double myX = 0, foeX = 0, myV = 0, foeV = 0, sinceTap = 1, stumble = 0;
  String? lastKey;
  int steps = 0;

  double maxV(SportAthlete a) => 7.5 + 4.5 * a.k;
  double get beat => 0.15; // ideal adım aralığı

  /// Ritim: 0 iyi, 1 erken.
  bool get inRhythm => sinceTap > beat * 0.6;

  @override
  (num, num) get score => (myX.clamp(0, length).round(), foeX.clamp(0, length).round());

  @override
  void update(double dt, SportInput input) {
    sinceTap += dt;
    stumble = max(0, stumble - dt);
    final key = input.tap.contains('l') ? 'l' : (input.tap.contains('r') ? 'r' : null);
    final top = maxV(me);
    if (key != null) {
      if (key == lastKey && sinceTap < 0.12) {
        // Aynı tuşu art arda dövmek: tökezler.
        stumble = 0.35;
        myV *= 0.7;
        float('TÖKEZLEDİ', const Color(0xFFFF8A8A), Offset(0.3, 0.3));
      } else if (key == lastKey) {
        // Adım kaçtı (ör. bir dokunuş tutmadı): hız kazanılmaz, ceza yok.
      } else if (stumble <= 0) {
        final q = inRhythm ? (sinceTap < beat * 1.6 ? 1.0 : 0.6) : 0.25;
        myV = min(top, myV + top * 0.16 * q);
        steps++;
        events.add('step');
      }
      lastKey = key;
      sinceTap = 0;
    }
    myV = max(0, myV - dt * (stumble > 0 ? 6 : 2.2));
    // Rakip: gücüne göre hızlanır, arada küçük düşüşler.
    final foeTop = maxV(foe) * (0.88 + 0.06 * rng.nextDouble());
    foeV += (foeTop - foeV) * dt * (0.9 + 0.6 * foe.k);
    if (rng.nextDouble() < dt * 0.25) foeV *= 0.9;
    myX += myV * dt;
    foeX += foeV * dt;
    if (myX >= length || foeX >= length) {
      say(myX >= foeX ? L('FOTO FİNİŞ!') : '');
      finish(myX >= foeX ? 0 : 1);
      events.add(myX >= foeX ? 'score' : 'concede');
    } else if (clock >= duration) {
      finish(myX >= foeX ? 0 : 1);
    }
  }

  @override
  SportInput debugBestInput() {
    if (sinceTap >= beat) return SportInput(tap: {lastKey == 'l' ? 'r' : 'l'});
    return SportInput.none;
  }

  @override
  CustomPainter painter(double time) => _RacePainter(this, time);
}

class _RacePainter extends CustomPainter {
  _RacePainter(this.g, this.time);
  final RaceGame g;
  final double time;

  @override
  void paint(Canvas c, Size s) {
    final u = (s.width / 60).floorToDouble().clamp(2.0, 8.0);
    final (bg, lane, line) = switch (g.look) {
      RaceLook.track => (const Color(0xFF2F6B35), const Color(0xFFB4533A), Colors.white70),
      RaceLook.water => (const Color(0xFF1A3A5C), const Color(0xFF2B7FC2), const Color(0xFFF2D14A)),
      RaceLook.ice => (const Color(0xFFDDE8F2), const Color(0xFFBFD6EA), const Color(0xFF6A8BB0)),
      RaceLook.road => (const Color(0xFF3B6E3B), const Color(0xFF4A4C52), Colors.white),
    };
    c.px(0, 0, s.width, s.height, bg);
    // tribün
    c.px(0, 0, s.width, s.height * 0.25, const Color(0xFF1A1424));
    for (var i = 0; i < 50; i++) {
      final x = ((i * 41 + g.myX * 12) % 100) / 100 * s.width;
      c.px(x, (i * 17 % 20) / 100 * s.height + 4, u * 2, u * 2, [const Color(0xFF6B4A8C), const Color(0xFFB0485A), const Color(0xFF4A7AB0)][i % 3]);
    }
    // kamera: önde olanı takip eder
    final cam = max(g.myX, g.foeX) - 30;
    double sx(double m) => (m - cam) / 40 * s.width;
    final laneH = s.height * 0.28;
    for (var k = 0; k < 2; k++) {
      final y = s.height * 0.32 + k * (laneH + u * 4);
      c.px(0, y, s.width, laneH, lane);
      if (g.look == RaceLook.water) {
        for (var x = -((time * 30) % (u * 10)); x < s.width; x += u * 10) {
          c.px(x, y + laneH * 0.3, u * 4, u, Colors.white24);
        }
      }
      c.px(0, y + laneH, s.width, u, line);
      // mesafe işaretleri
      for (var m = (cam ~/ 10) * 10.0; m < cam + 45; m += 10) {
        c.px(sx(m), y, u * 0.6, laneH, Colors.white12);
      }
      // bitiş
      final fx = sx(RaceGame.length);
      for (var j = 0; j < laneH / u; j++) {
        c.px(fx, y + j * u, u * 1.5, u, j.isEven ? Colors.white : Colors.black);
      }
    }
    void runner(double m, double v, double y, Color kit, String name) {
      final pose = (m / 1.6) % 1;
      if (g.look == RaceLook.water) {
        final x = sx(m);
        c.px(x - u * 6, y - u * 2, u * 10, u * 3, Colors.white24);
        c.px(x, y - u * 3, u * 4, u * 3, const Color(0xFFD9A066));
        c.px(x, y - u * 3, u * 4, u, kit);
        final arm = sin(pose * pi * 2) * u * 3;
        c.px(x - u * 2, y - u * 4 - arm, u, u * 3, const Color(0xFFD9A066));
        c.px(x - u * 5, y - u, u * 5, u, kit);
      } else {
        paintAthlete(c, sx(m), y, u, kit, pose: pose, name: name);
        if (g.look == RaceLook.road) {
          c.drawCircle(Offset(sx(m) - u * 4, y), u * 2.5, Paint()..color = Colors.black..style = PaintingStyle.stroke..strokeWidth = u * 0.7);
          c.drawCircle(Offset(sx(m) + u * 4, y), u * 2.5, Paint()..color = Colors.black..style = PaintingStyle.stroke..strokeWidth = u * 0.7);
        }
      }
    }

    runner(g.foeX, g.foeV, s.height * 0.32 + laneH * 0.8, g.foe.color, g.foe.name);
    runner(g.myX, g.myV, s.height * 0.32 + laneH + u * 4 + laneH * 0.8, g.me.color, g.me.name);
    // ritim çubuğu
    final bx = s.width * 0.1, by = s.height * 0.9, bw = s.width * 0.8, bh = u * 3;
    c.px(bx - u, by - u, bw + u * 2, bh + u * 2, Colors.black);
    final k = (g.sinceTap / (g.beat * 2)).clamp(0.0, 1.0);
    c.px(bx + bw * 0.3, by, bw * 0.5, bh, const Color(0xFF2F7D4A));
    c.px(bx, by, bw * k, bh, g.inRhythm ? const Color(0xFF3BD16F) : const Color(0xFFE6B53A));
    // hız göstergesi
    c.px(bx, by - u * 4, bw * (g.myV / g.maxV(g.me)), u * 1.5, const Color(0xFFFFE15A));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}
