import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app/config.dart';
import 'wallet.dart';

/// Gol anında ekranda patlayan, elmasla satın alınan kutlama efekti.
class GoalFx {
  const GoalFx(this.id, this.name, this.price, this.colors, this.kind);
  final String id, name;
  final int price;
  final List<Color> colors;

  /// confetti, fireworks, lightning, fire, hearts, gold, stars, snow, bubbles, balloons
  final String kind;
}

const goalEffects = <GoalFx>[
  GoalFx('confetti', 'Konfeti', 0, [Color(0xFFFFD447), Color(0xFF4FC3F7), Color(0xFFFF6F91), Color(0xFF7CFC9A)], 'confetti'),
  GoalFx('fireworks', 'Havai Fişek', 60, [Color(0xFFFF4F8B), Color(0xFFFFD447), Color(0xFF7C6CF0), Color(0xFF39FF9E)], 'fireworks'),
  GoalFx('lightning', 'Şimşek', 80, [Color(0xFFFFF59D), Color(0xFF80D8FF), Colors.white], 'lightning'),
  GoalFx('fire', 'Alev', 80, [Color(0xFFFF5A36), Color(0xFFFFB300), Color(0xFFFFE082)], 'fire'),
  GoalFx('hearts', 'Kalpler', 60, [Color(0xFFFF4F8B), Color(0xFFFF8AB3), Color(0xFFFFC1D6)], 'hearts'),
  GoalFx('gold', 'Altın Yağmuru', 120, [Color(0xFFE6B53A), Color(0xFFFFF0C2), Color(0xFFB8860B)], 'gold'),
  GoalFx('stars', 'Yıldız Yağmuru', 70, [Color(0xFFFFE27A), Color(0xFFFFFFFF), Color(0xFF8FD8FF)], 'stars'),
  GoalFx('snow', 'Kar Fırtınası', 60, [Color(0xFFFFFFFF), Color(0xFFCFEFFF), Color(0xFF9FD4FF)], 'snow'),
  GoalFx('bubbles', 'Baloncuklar', 50, [Color(0xFF8FE8FF), Color(0xFFC9B8FF), Color(0xFFFFB8DC)], 'bubbles'),
  GoalFx('balloons', 'Balon Şöleni', 90, [Color(0xFFFF4F5E), Color(0xFFFFD447), Color(0xFF3FA9F5), Color(0xFF4AD66D), Color(0xFF8A5CF0)], 'balloons'),
];

abstract final class GoalFxStore {
  static const _ownKey = 'fx_owned', _selKey = 'fx_sel';

  static Set<String> get owned {
    final raw = AppSettings.instance.prefs.getString(_ownKey);
    return {'confetti', if (raw != null) ...(jsonDecode(raw) as List).cast<String>()};
  }

  static bool owns(String id) => owned.contains(id);

  static GoalFx get selected {
    final id = AppSettings.instance.prefs.getString(_selKey) ?? 'confetti';
    return goalEffects.firstWhere((e) => e.id == id && owns(e.id), orElse: () => goalEffects.first);
  }

  static void select(String id) {
    if (!owns(id)) return;
    AppSettings.instance.prefs.setString(_selKey, id);
    Wallet.instance.touch();
  }

  static bool buy(GoalFx fx) {
    final w = Wallet.instance;
    if (owns(fx.id) || w.gems < fx.price) return false;
    w.addGems(-fx.price);
    AppSettings.instance.prefs.setString(_ownKey, jsonEncode([...owned.where((e) => e != 'confetti'), fx.id]));
    select(fx.id);
    return true;
  }
}

/// Efektin çizimi: [t] 0..1 arası ilerleme.
class GoalFxPainter extends CustomPainter {
  GoalFxPainter(this.fx, this.t, {this.seed = 7});
  final GoalFx fx;
  final double t;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Random(seed);
    final fade = t < 0.8 ? 1.0 : (1 - t) / 0.2;
    final w = size.width, h = size.height;
    Color col(int i) => fx.colors[i % fx.colors.length].withValues(alpha: fade.clamp(0.0, 1.0));
    switch (fx.kind) {
      case 'fireworks':
        for (var b = 0; b < 5; b++) {
          final c = Offset(w * (0.15 + r.nextDouble() * 0.7), h * (0.15 + r.nextDouble() * 0.4));
          final start = b * 0.12;
          final lt = ((t - start) / 0.5).clamp(0.0, 1.0);
          if (lt <= 0) continue;
          for (var i = 0; i < 18; i++) {
            final a = i / 18 * 2 * pi;
            final d = lt * w * 0.18;
            final p = c + Offset(cos(a), sin(a)) * d + Offset(0, lt * lt * 30);
            canvas.drawCircle(p, 3.2 * (1 - lt) + 1, Paint()..color = col(b + i).withValues(alpha: (1 - lt) * fade));
          }
        }
      case 'lightning':
        final flash = (sin(t * 40) > 0.6 && t < 0.6) ? 0.25 : 0.0;
        if (flash > 0) canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white.withValues(alpha: flash));
        for (var b = 0; b < 4; b++) {
          final path = Path();
          var x = w * (0.1 + 0.25 * b + r.nextDouble() * 0.1);
          var y = 0.0;
          path.moveTo(x, y);
          while (y < h * 0.7) {
            x += (r.nextDouble() - 0.5) * 50;
            y += 25 + r.nextDouble() * 30;
            path.lineTo(x, y);
          }
          if ((t * 6 + b) % 2 < 1.1) {
            canvas.drawPath(path, Paint()..color = col(b).withValues(alpha: 0.4 * fade)..strokeWidth = 9..style = PaintingStyle.stroke..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
            canvas.drawPath(path, Paint()..color = Colors.white.withValues(alpha: fade)..strokeWidth = 2.5..style = PaintingStyle.stroke);
          }
        }
      case 'fire':
        for (var i = 0; i < 70; i++) {
          final x = r.nextDouble() * w;
          final sp = 0.6 + r.nextDouble();
          final ph = r.nextDouble();
          final lt = (t * sp * 1.6 + ph) % 1;
          final p = Offset(x + sin(lt * 9 + i) * 10, h - lt * h * 0.6);
          canvas.drawCircle(p, 10 * (1 - lt) + 2, Paint()..color = col(i).withValues(alpha: (1 - lt) * 0.8 * fade)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
        }
      case 'hearts':
        for (var i = 0; i < 26; i++) {
          final x = r.nextDouble() * w;
          final lt = (t * (0.8 + r.nextDouble()) + r.nextDouble()) % 1;
          final p = Offset(x + sin(lt * 6 + i) * 14, h * (1 - lt));
          _heart(canvas, p, 9 + r.nextDouble() * 8, col(i).withValues(alpha: (1 - lt) * fade));
        }
      case 'stars': // çapraz kayan, kuyruklu yıldızlar
        for (var i = 0; i < 34; i++) {
          final x0 = r.nextDouble() * w * 1.4 - w * 0.1, ph = r.nextDouble(), sp = 0.9 + r.nextDouble() * 0.8, s = 5 + r.nextDouble() * 7;
          final lt = (t * sp * 1.5 + ph) % 1;
          final p = Offset(x0 - lt * w * 0.35, lt * h * 1.1 - h * 0.05);
          final a = (1 - lt) * fade;
          canvas.drawLine(p, p + Offset(w * 0.06, -h * 0.05), Paint()..color = col(i).withValues(alpha: a * 0.45)..strokeWidth = s * 0.35..strokeCap = StrokeCap.round);
          final star = Path();
          for (var k = 0; k < 10; k++) {
            final an = -pi / 2 + k * pi / 5 + lt * 4, rr = k.isEven ? s : s * 0.45;
            final q = p + Offset(cos(an), sin(an)) * rr;
            k == 0 ? star.moveTo(q.dx, q.dy) : star.lineTo(q.dx, q.dy);
          }
          canvas.drawPath(star..close(), Paint()..color = col(i).withValues(alpha: a));
        }
      case 'snow': // savrulan kar taneleri
        for (var i = 0; i < 90; i++) {
          final x0 = r.nextDouble() * w, ph = r.nextDouble(), sp = 0.5 + r.nextDouble() * 0.6, s = 2.0 + r.nextDouble() * 5;
          final lt = (t * sp * 1.6 + ph) % 1;
          final p = Offset((x0 + lt * w * 0.4 + sin(lt * 8 + i) * 16) % w, lt * h);
          final paint = Paint()..color = col(i).withValues(alpha: 0.9 * fade)..strokeWidth = 1.4..strokeCap = StrokeCap.round;
          if (s < 4.5) {
            canvas.drawCircle(p, s * 0.6, paint);
          } else {
            for (var k = 0; k < 3; k++) {
              final d = Offset(cos(k * pi / 3 + lt * 3), sin(k * pi / 3 + lt * 3)) * s * 1.2;
              canvas.drawLine(p - d, p + d, paint);
            }
          }
        }
      case 'bubbles':
        for (var i = 0; i < 34; i++) {
          final x0 = r.nextDouble() * w, ph = r.nextDouble(), sp = 0.6 + r.nextDouble() * 0.7, s = 7 + r.nextDouble() * 16;
          final lt = (t * sp * 1.4 + ph) % 1;
          final p = Offset(x0 + sin(lt * 7 + i) * 16, h * (1.05 - lt * 1.1));
          final a = min(1.0, (1 - lt) * 3) * fade;
          canvas.drawCircle(p, s, Paint()..color = col(i).withValues(alpha: 0.22 * a));
          canvas.drawCircle(p, s, Paint()..color = col(i).withValues(alpha: 0.9 * a)..style = PaintingStyle.stroke..strokeWidth = 1.6);
          canvas.drawCircle(p + Offset(-s * 0.35, -s * 0.38), s * 0.18, Paint()..color = Colors.white.withValues(alpha: 0.9 * a));
        }
      case 'balloons':
        for (var i = 0; i < 18; i++) {
          final x0 = r.nextDouble() * w, ph = r.nextDouble() * 0.5, sp = 1.0 + r.nextDouble() * 0.5, s = 15 + r.nextDouble() * 9;
          final p = Offset(x0 + sin(t * 6 + i) * 12, h * (1.15 + ph - t * sp * 1.5));
          final string = Path()
            ..moveTo(p.dx, p.dy + s * 1.2)
            ..quadraticBezierTo(p.dx + s * 0.4 * sin(t * 9 + i), p.dy + s * 1.9, p.dx, p.dy + s * 2.6);
          canvas.drawPath(string, Paint()..color = Colors.white.withValues(alpha: 0.6 * fade)..style = PaintingStyle.stroke..strokeWidth = 1.2);
          canvas.drawOval(Rect.fromCenter(center: p, width: s * 1.9, height: s * 2.3), Paint()..color = col(i));
          canvas.drawPath(Path()..addPolygon([p + Offset(0, s * 1.08), p + Offset(-s * 0.2, s * 1.35), p + Offset(s * 0.2, s * 1.35)], true), Paint()..color = col(i));
          canvas.drawOval(Rect.fromCenter(center: p + Offset(-s * 0.35, -s * 0.45), width: s * 0.4, height: s * 0.65), Paint()..color = Colors.white.withValues(alpha: 0.45 * fade));
        }
      default: // confetti, gold
        final gold = fx.kind == 'gold';
        for (var i = 0; i < (gold ? 90 : 80); i++) {
          final x = r.nextDouble() * w;
          final sp = 0.7 + r.nextDouble() * 0.8;
          final y = (r.nextDouble() * -h * 0.5) + t * sp * h * 1.4;
          if (y < -20 || y > h + 20) continue;
          final rot = t * 12 * (r.nextBool() ? 1 : -1) + i;
          canvas.save();
          canvas.translate(x + sin(t * 8 + i) * 12, y);
          canvas.rotate(rot);
          if (gold) {
            canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 10 * cos(rot).abs() + 2, height: 10), Paint()..color = col(i));
          } else {
            canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 8, height: 4), Paint()..color = col(i));
          }
          canvas.restore();
        }
    }
  }

  void _heart(Canvas c, Offset p, double s, Color color) {
    final path = Path()
      ..moveTo(p.dx, p.dy + s * 0.35)
      ..cubicTo(p.dx - s, p.dy - s * 0.4, p.dx - s * 0.4, p.dy - s, p.dx, p.dy - s * 0.4)
      ..cubicTo(p.dx + s * 0.4, p.dy - s, p.dx + s, p.dy - s * 0.4, p.dx, p.dy + s * 0.35);
    c.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(GoalFxPainter o) => o.t != t || o.fx != fx;
}
