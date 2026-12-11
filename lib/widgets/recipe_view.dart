import 'dart:math';

import 'package:flutter/material.dart';

import '../core/models.dart';
import '../game/recipes.dart';

/// Tek bir malzemenin piksel tarzı simgesi (açık artırma kartı, listeler).
class IngredientIcon extends StatelessWidget {
  const IngredientIcon({super.key, required this.item, required this.spec, this.size = 64});
  final Item item;
  final RecipeSpec spec;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _IconPainter(spec.kindOf(item), Color(spec.colorOf(item)), item.id.hashCode)),
  );
}

/// Oyuncunun topladığı malzemelerle çizilen tarif: burger katmanları,
/// üstten pizza, makarna kâsesi ya da waffle tabağı.
class RecipeView extends StatelessWidget {
  const RecipeView({super.key, required this.items, required this.spec, this.height = 150});
  final List<Item> items;
  final RecipeSpec spec;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: CustomPaint(painter: _RecipePainter(items, spec)),
  );
}

const _ink = Color(0xFF1A1014);

Color _shade(Color c, double f) => Color.lerp(c, f < 0 ? Colors.black : Colors.white, f.abs())!;

void _blob(Canvas cv, RRect r, Color c, {double edge = 2}) {
  cv.drawRRect(r.inflate(edge), Paint()..color = _ink);
  cv.drawRRect(r, Paint()..color = c);
  final hi = RRect.fromLTRBR(r.left + r.width * .12, r.top + r.height * .12, r.right - r.width * .12, r.top + max(2, r.height * .32), r.tlRadius * .6);
  cv.drawRRect(hi, Paint()..color = _shade(c, .28).withValues(alpha: .7));
}

void _circle(Canvas cv, Offset o, double rad, Color c, {double edge = 1.6}) {
  cv.drawCircle(o, rad + edge, Paint()..color = _ink);
  cv.drawCircle(o, rad, Paint()..color = c);
  cv.drawCircle(o + Offset(-rad * .3, -rad * .3), rad * .32, Paint()..color = _shade(c, .35).withValues(alpha: .8));
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.kind, this.color, this.seed);
  final IngredientKind kind;
  final Color color;
  final int seed;

  @override
  void paint(Canvas cv, Size s) {
    final w = s.width, h = s.height;
    final rng = Random(seed);
    switch (kind) {
      case IngredientKind.bread:
        _blob(cv, RRect.fromLTRBAndCorners(w * .12, h * .2, w * .88, h * .56, topLeft: Radius.circular(w * .4), topRight: Radius.circular(w * .4), bottomLeft: Radius.circular(w * .06), bottomRight: Radius.circular(w * .06)), color);
        _blob(cv, RRect.fromLTRBR(w * .12, h * .64, w * .88, h * .8, Radius.circular(w * .06)), color);
        for (var i = 0; i < 6; i++) {
          cv.drawOval(Rect.fromCenter(center: Offset(w * (.28 + .09 * i), h * (.3 + (i.isEven ? .04 : 0))), width: w * .05, height: h * .03), Paint()..color = const Color(0xFFFFF4D8));
        }
      case IngredientKind.patty:
        _blob(cv, RRect.fromLTRBR(w * .1, h * .36, w * .9, h * .64, Radius.circular(h * .12)), color);
        for (var i = 0; i < 5; i++) {
          cv.drawRect(Rect.fromLTWH(w * (.2 + .13 * i), h * .48, w * .07, h * .03), Paint()..color = _shade(color, -.35));
        }
      case IngredientKind.cheese:
        final p = Path()
          ..moveTo(w * .12, h * .34)
          ..lineTo(w * .88, h * .34)
          ..lineTo(w * .88, h * .5)
          ..lineTo(w * .7, h * .5)
          ..lineTo(w * .66, h * .66)
          ..lineTo(w * .58, h * .5)
          ..lineTo(w * .36, h * .5)
          ..lineTo(w * .3, h * .6)
          ..lineTo(w * .24, h * .5)
          ..lineTo(w * .12, h * .5)
          ..close();
        cv.drawPath(p, Paint()
          ..color = _ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeJoin = StrokeJoin.round);
        cv.drawPath(p, Paint()..color = color);
        for (var i = 0; i < 3; i++) {
          cv.drawCircle(Offset(w * (.3 + .2 * i), h * .41), w * .03, Paint()..color = _shade(color, -.18));
        }
      case IngredientKind.sauce || IngredientKind.disc:
        final p = Path()
          ..moveTo(w * .5, h * .14)
          ..quadraticBezierTo(w * .82, h * .5, w * .72, h * .7)
          ..arcToPoint(Offset(w * .28, h * .7), radius: Radius.circular(w * .24))
          ..quadraticBezierTo(w * .18, h * .5, w * .5, h * .14)
          ..close();
        cv.drawPath(p, Paint()
          ..color = _ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);
        cv.drawPath(p, Paint()..color = color);
        cv.drawCircle(Offset(w * .42, h * .5), w * .07, Paint()..color = _shade(color, .4).withValues(alpha: .8));
      case IngredientKind.leaf:
        final p = Path()..moveTo(w * .12, h * .5);
        for (var i = 0; i <= 6; i++) {
          p.quadraticBezierTo(w * (.12 + .127 * i - .06), h * (i.isEven ? .34 : .66), w * (.12 + .127 * i), h * .5);
        }
        p
          ..lineTo(w * .88, h * .62)
          ..lineTo(w * .12, h * .62)
          ..close();
        cv.drawPath(p, Paint()
          ..color = _ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);
        cv.drawPath(p, Paint()..color = color);
        cv.drawLine(Offset(w * .18, h * .55), Offset(w * .82, h * .55), Paint()
          ..color = _shade(color, .35)
          ..strokeWidth = 2);
      case IngredientKind.crust:
        _circle(cv, Offset(w / 2, h / 2), w * .38, color);
        cv.drawCircle(Offset(w / 2, h / 2), w * .27, Paint()..color = _shade(color, .22));
      case IngredientKind.slices || IngredientKind.fruit:
        for (final o in [Offset(w * .34, h * .4), Offset(w * .64, h * .38), Offset(w * .48, h * .64)]) {
          _circle(cv, o, w * .14, color);
          if (kind == IngredientKind.slices) {
            cv.drawCircle(o + Offset(w * .03, h * .02), w * .025, Paint()..color = _shade(color, -.3));
          }
        }
      case IngredientKind.bits || IngredientKind.sprinkle:
        for (var i = 0; i < 9; i++) {
          final o = Offset(w * (.22 + rng.nextDouble() * .56), h * (.24 + rng.nextDouble() * .52));
          final r = Rect.fromCenter(center: o, width: w * (kind == IngredientKind.sprinkle ? .1 : .13), height: h * .08);
          cv.drawRRect(RRect.fromRectAndRadius(r.inflate(1.5), const Radius.circular(3)), Paint()..color = _ink);
          cv.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)), Paint()..color = kind == IngredientKind.sprinkle && i.isOdd ? _shade(color, .3) : color);
        }
      case IngredientKind.noodle:
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;
        for (var k = 0; k < 2; k++) {
          for (var i = 0; i < 4; i++) {
            final p = Path()..moveTo(w * .18, h * (.32 + .12 * i));
            for (var j = 0; j < 4; j++) {
              p.quadraticBezierTo(w * (.24 + .16 * j), h * (.24 + .12 * i + (j.isEven ? -.05 : .05)), w * (.32 + .16 * j), h * (.32 + .12 * i));
            }
            cv.drawPath(p, paint
              ..color = k == 0 ? _ink : color
              ..strokeWidth = k == 0 ? 7 : 4);
          }
        }
      case IngredientKind.grid:
        _blob(cv, RRect.fromLTRBR(w * .14, h * .14, w * .86, h * .86, Radius.circular(w * .1)), color);
        for (var i = 1; i < 4; i++) {
          final t = .14 + .18 * i;
          cv.drawLine(Offset(w * t, h * .18), Offset(w * t, h * .82), Paint()
            ..color = _shade(color, -.3)
            ..strokeWidth = 3);
          cv.drawLine(Offset(w * .18, h * t), Offset(w * .82, h * t), Paint()
            ..color = _shade(color, -.3)
            ..strokeWidth = 3);
        }
      case IngredientKind.scoop:
        _blob(cv, RRect.fromLTRBR(w * .38, h * .58, w * .62, h * .86, Radius.circular(w * .04)), const Color(0xFFD8A060));
        _circle(cv, Offset(w * .5, h * .44), w * .26, color, edge: 2);
    }
  }

  @override
  bool shouldRepaint(covariant _IconPainter old) => old.kind != kind || old.color != color;
}

class _RecipePainter extends CustomPainter {
  _RecipePainter(this.items, this.spec);
  final List<Item> items;
  final RecipeSpec spec;

  List<(IngredientKind, Color, int)> get _layers => [for (final i in items) (spec.kindOf(i), Color(spec.colorOf(i)), i.id.hashCode)];

  @override
  void paint(Canvas cv, Size s) {
    switch (spec.style) {
      case RecipeStyle.stack:
        _stack(cv, s);
      case RecipeStyle.pizza:
        _pizza(cv, s);
      case RecipeStyle.bowl:
        _bowl(cv, s);
      case RecipeStyle.waffle:
        _waffle(cv, s);
    }
  }

  void _plate(Canvas cv, Size s, double w) {
    final c = Offset(s.width / 2, s.height * .9);
    cv.drawOval(Rect.fromCenter(center: c, width: w + 6, height: s.height * .14 + 6), Paint()..color = _ink);
    cv.drawOval(Rect.fromCenter(center: c, width: w, height: s.height * .14), Paint()..color = const Color(0xFFEDE6DA));
    cv.drawOval(Rect.fromCenter(center: c - const Offset(0, 2), width: w * .7, height: s.height * .07), Paint()..color = const Color(0xFFFFFBF2));
  }

  void _stack(Canvas cv, Size s) {
    final w = min(s.width * .7, s.height * 1.5);
    final x0 = (s.width - w) / 2, x1 = x0 + w;
    _plate(cv, s, w * 1.25);
    final ls = _layers;
    final breads = ls.where((l) => l.$1 == IngredientKind.bread).toList();
    const order = [IngredientKind.sauce, IngredientKind.patty, IngredientKind.cheese, IngredientKind.leaf, IngredientKind.bits];
    final mids = [for (final k in order) ...ls.where((l) => l.$1 == k)];
    var y = s.height * .86;
    final unit = s.height * .085;
    void layer((IngredientKind, Color, int) l) {
      final c = l.$2;
      switch (l.$1) {
        case IngredientKind.patty:
          _blob(cv, RRect.fromLTRBR(x0 + 2, y - unit * 1.3, x1 - 2, y, Radius.circular(unit * .5)), c);
          y -= unit * 1.3 + 3;
        case IngredientKind.cheese:
          final p = Path()
            ..moveTo(x0 - 4, y - unit * .55)
            ..lineTo(x1 + 4, y - unit * .55)
            ..lineTo(x1 + 4, y)
            ..lineTo(x1 - w * .2, y)
            ..lineTo(x1 - w * .25, y + unit * .6)
            ..lineTo(x1 - w * .32, y)
            ..lineTo(x0 + w * .3, y)
            ..lineTo(x0 + w * .25, y + unit * .5)
            ..lineTo(x0 + w * .2, y)
            ..lineTo(x0 - 4, y)
            ..close();
          cv.drawPath(p, Paint()
            ..color = _ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4
            ..strokeJoin = StrokeJoin.round);
          cv.drawPath(p, Paint()..color = c);
          y -= unit * .55 + 2;
        case IngredientKind.sauce:
          final p = Path()..moveTo(x0 + 6, y);
          for (var i = 0; i <= 8; i++) {
            p.lineTo(x0 + 6 + (w - 12) * i / 8, y - unit * (i.isEven ? .5 : .25));
          }
          p
            ..lineTo(x1 - 6, y)
            ..close();
          cv.drawPath(p, Paint()
            ..color = _ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3);
          cv.drawPath(p, Paint()..color = c);
          y -= unit * .45;
        case IngredientKind.leaf:
          final p = Path()..moveTo(x0 - 6, y);
          for (var i = 0; i <= 10; i++) {
            p.quadraticBezierTo(x0 - 6 + (w + 12) * (i - .5) / 10, y - unit * (i.isEven ? .9 : .3), x0 - 6 + (w + 12) * i / 10, y - unit * .5);
          }
          p
            ..lineTo(x1 + 6, y)
            ..close();
          cv.drawPath(p, Paint()
            ..color = _ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3);
          cv.drawPath(p, Paint()..color = c);
          y -= unit * .6;
        default:
          final rng = Random(l.$3);
          for (var i = 0; i < 7; i++) {
            final r = Rect.fromCenter(center: Offset(x0 + w * (.1 + .8 * i / 6), y - unit * .3 - rng.nextDouble() * 3), width: w * .1, height: unit * .5);
            cv.drawRRect(RRect.fromRectAndRadius(r.inflate(1.5), const Radius.circular(3)), Paint()..color = _ink);
            cv.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)), Paint()..color = c);
          }
          y -= unit * .6;
      }
    }

    if (breads.isNotEmpty) {
      _blob(cv, RRect.fromLTRBR(x0, y - unit * .9, x1, y, Radius.circular(unit * .3)), breads.first.$2);
      y -= unit * .9 + 3;
    }
    for (final l in mids) {
      layer(l);
    }
    for (final b in breads) {
      final top = RRect.fromLTRBAndCorners(x0, y - unit * 2.1, x1, y, topLeft: Radius.circular(w * .45), topRight: Radius.circular(w * .45), bottomLeft: Radius.circular(unit * .3), bottomRight: Radius.circular(unit * .3));
      _blob(cv, top, b.$2);
      final rng = Random(b.$3);
      for (var i = 0; i < 9; i++) {
        cv.drawOval(Rect.fromCenter(center: Offset(x0 + w * (.18 + .64 * rng.nextDouble()), y - unit * (1.1 + .7 * rng.nextDouble())), width: w * .045, height: unit * .22), Paint()..color = const Color(0xFFFFF4D8));
      }
      y -= unit * 2.1 + 3;
    }
  }

  void _pizza(Canvas cv, Size s) {
    final c = Offset(s.width / 2, s.height / 2);
    final r = s.height * .46;
    final ls = _layers;
    Color pick(IngredientKind k, Color d) => ls.where((l) => l.$1 == k).firstOrNull?.$2 ?? d;
    cv.drawCircle(c, r + 4, Paint()..color = _ink);
    cv.drawCircle(c, r, Paint()..color = pick(IngredientKind.crust, const Color(0xFFE0B060)));
    cv.drawCircle(c, r * .84, Paint()..color = pick(IngredientKind.disc, const Color(0xFFE8D0A0)));
    final cheese = ls.where((l) => l.$1 == IngredientKind.cheese).firstOrNull;
    if (cheese != null) {
      final rng = Random(cheese.$3);
      for (var i = 0; i < 9; i++) {
        final a = rng.nextDouble() * pi * 2, d = rng.nextDouble() * r * .6;
        cv.drawCircle(c + Offset(cos(a) * d, sin(a) * d), r * (.16 + rng.nextDouble() * .1), Paint()..color = cheese.$2.withValues(alpha: .92));
      }
    }
    for (final l in ls.where((l) => l.$1 == IngredientKind.slices || l.$1 == IngredientKind.bits)) {
      final rng = Random(l.$3);
      for (var i = 0; i < 7; i++) {
        final a = rng.nextDouble() * pi * 2, d = r * (.15 + rng.nextDouble() * .6);
        final o = c + Offset(cos(a) * d, sin(a) * d);
        if (l.$1 == IngredientKind.slices) {
          _circle(cv, o, r * .11, l.$2);
        } else {
          cv.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: r * .14, height: r * .09).inflate(1.5), const Radius.circular(3)), Paint()..color = _ink);
          cv.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: r * .14, height: r * .09), const Radius.circular(3)), Paint()..color = l.$2);
        }
      }
    }
  }

  void _bowl(Canvas cv, Size s) {
    final w = min(s.width * .7, s.height * 1.6);
    final c = Offset(s.width / 2, s.height * .5);
    final ls = _layers;
    final rim = Rect.fromCenter(center: c, width: w, height: s.height * .34);
    final body = Path()
      ..moveTo(rim.left, c.dy)
      ..quadraticBezierTo(rim.left + w * .05, s.height * .95, c.dx, s.height * .95)
      ..quadraticBezierTo(rim.right - w * .05, s.height * .95, rim.right, c.dy)
      ..close();
    cv.drawPath(body, Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6);
    cv.drawPath(body, Paint()..color = const Color(0xFF3B6EA8));
    cv.drawOval(rim.inflate(3), Paint()..color = _ink);
    cv.drawOval(rim, Paint()..color = const Color(0xFFEDE6DA));
    final food = rim.deflate(8);
    final noodle = ls.where((l) => l.$1 == IngredientKind.noodle).firstOrNull;
    final sauce = ls.where((l) => l.$1 == IngredientKind.disc).firstOrNull;
    cv.drawOval(food, Paint()..color = sauce?.$2 ?? noodle?.$2 ?? const Color(0xFFF0D080));
    if (noodle != null) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 4
        ..color = noodle.$2;
      final rng = Random(noodle.$3);
      for (var i = 0; i < 10; i++) {
        final o = Offset(food.left + food.width * (.15 + .7 * rng.nextDouble()), food.top + food.height * (.2 + .6 * rng.nextDouble()));
        cv.drawArc(Rect.fromCenter(center: o, width: food.width * .22, height: food.height * .3), rng.nextDouble() * pi, pi * 1.2, false, paint);
      }
    }
    for (final l in ls.where((l) => const {IngredientKind.slices, IngredientKind.bits, IngredientKind.cheese}.contains(l.$1))) {
      final rng = Random(l.$3);
      for (var i = 0; i < (l.$1 == IngredientKind.cheese ? 14 : 5); i++) {
        final o = Offset(food.left + food.width * (.2 + .6 * rng.nextDouble()), food.top + food.height * (.25 + .5 * rng.nextDouble()));
        if (l.$1 == IngredientKind.slices) {
          _circle(cv, o, food.height * .1, l.$2);
        } else {
          final sz = l.$1 == IngredientKind.cheese ? food.height * .06 : food.height * .12;
          cv.drawRect(Rect.fromCenter(center: o, width: sz, height: sz).inflate(l.$1 == IngredientKind.cheese ? 0 : 1.5), Paint()..color = l.$1 == IngredientKind.cheese ? l.$2 : _ink);
          if (l.$1 != IngredientKind.cheese) cv.drawRect(Rect.fromCenter(center: o, width: sz, height: sz), Paint()..color = l.$2);
        }
      }
    }
  }

  void _waffle(Canvas cv, Size s) {
    final ls = _layers;
    _plate(cv, s, min(s.width * .8, s.height * 1.8));
    final side = s.height * .62;
    final rect = Rect.fromCenter(center: Offset(s.width / 2, s.height * .55), width: side * 1.15, height: side);
    final base = ls.where((l) => l.$1 == IngredientKind.grid).firstOrNull;
    final bc = base?.$2 ?? const Color(0xFFE0A850);
    _blob(cv, RRect.fromRectAndRadius(rect, Radius.circular(side * .12)), bc);
    for (var i = 1; i < 5; i++) {
      cv.drawLine(Offset(rect.left + rect.width * i / 5, rect.top + 6), Offset(rect.left + rect.width * i / 5, rect.bottom - 6), Paint()
        ..color = _shade(bc, -.3)
        ..strokeWidth = 3);
      cv.drawLine(Offset(rect.left + 6, rect.top + rect.height * i / 5), Offset(rect.right - 6, rect.top + rect.height * i / 5), Paint()
        ..color = _shade(bc, -.3)
        ..strokeWidth = 3);
    }
    for (final l in ls.where((l) => l.$1 == IngredientKind.sauce)) {
      final p = Path()..moveTo(rect.left + 8, rect.top + rect.height * .3);
      for (var i = 1; i <= 6; i++) {
        p.lineTo(rect.left + 8 + (rect.width - 16) * i / 6, rect.top + rect.height * (i.isEven ? .3 : .55));
      }
      cv.drawPath(p, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeJoin = StrokeJoin.round
        ..color = _ink);
      cv.drawPath(p, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round
        ..color = l.$2);
    }
    for (final l in ls.where((l) => l.$1 == IngredientKind.fruit)) {
      final rng = Random(l.$3);
      for (var i = 0; i < 4; i++) {
        _circle(cv, Offset(rect.left + rect.width * (.15 + .7 * rng.nextDouble()), rect.top + rect.height * (.6 + .25 * rng.nextDouble())), side * .07, l.$2);
      }
    }
    for (final l in ls.where((l) => l.$1 == IngredientKind.sprinkle || l.$1 == IngredientKind.bits)) {
      final rng = Random(l.$3);
      for (var i = 0; i < 14; i++) {
        cv.drawRect(Rect.fromCenter(center: Offset(rect.left + rect.width * (.1 + .8 * rng.nextDouble()), rect.top + rect.height * (.1 + .8 * rng.nextDouble())), width: 5, height: 3), Paint()..color = i.isEven ? l.$2 : _shade(l.$2, .35));
      }
    }
    for (final l in ls.where((l) => l.$1 == IngredientKind.scoop)) {
      _circle(cv, Offset(rect.right - side * .28, rect.top + side * .1), side * .22, l.$2, edge: 2.5);
    }
  }

  @override
  bool shouldRepaint(covariant _RecipePainter old) => old.items != items;
}
