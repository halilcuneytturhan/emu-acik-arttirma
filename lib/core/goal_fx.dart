import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import '../l10n/lang.dart';

import '../app/config.dart';
import 'wallet.dart';

/// Gol anında ekranda patlayan, elmasla satın alınan kutlama efekti.
class GoalFx {
  const GoalFx(this.id, this.name, this.price, this.colors, this.kind);
  final String id, name;
  final int price;
  final List<Color> colors;

  /// confetti, fireworks, lightning, fire, hearts, gold
  final String kind;
}

const goalEffects = <GoalFx>[
  GoalFx('confetti', 'Konfeti', 0, [Color(0xFFFFD447), Color(0xFF4FC3F7), Color(0xFFFF6F91), Color(0xFF7CFC9A)], 'confetti'),
  GoalFx('fireworks', 'Havai Fişek', 60, [Color(0xFFFF4F8B), Color(0xFFFFD447), Color(0xFF7C6CF0), Color(0xFF39FF9E)], 'fireworks'),
  GoalFx('lightning', 'Şimşek', 80, [Color(0xFFFFF59D), Color(0xFF80D8FF), Colors.white], 'lightning'),
  GoalFx('fire', 'Alev', 80, [Color(0xFFFF5A36), Color(0xFFFFB300), Color(0xFFFFE082)], 'fire'),
  GoalFx('hearts', 'Kalpler', 60, [Color(0xFFFF4F8B), Color(0xFFFF8AB3), Color(0xFFFFC1D6)], 'hearts'),
  GoalFx('gold', 'Altın Yağmuru', 120, [Color(0xFFE6B53A), Color(0xFFFFF0C2), Color(0xFFB8860B)], 'gold'),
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
