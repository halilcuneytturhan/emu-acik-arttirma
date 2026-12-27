import 'dart:math';

import 'package:flutter/material.dart';

import '../core/emu_moves.dart';
import '../core/outfit.dart';
import '../core/wallet.dart';
import 'character_avatar.dart';
import 'slow_loop.dart';

/// Karakter kendi sevincini yapar: gövde hareketi ve parçacıkları.
/// [sad] ise başı öne düşer, üstünde yağmur bulutu gezer.
class CheerAvatar extends StatefulWidget {
  const CheerAvatar(this.character, {super.key, required this.size, this.outfit, this.sad = false});
  final EmuCharacter character;
  final double size;
  final Outfit? outfit;
  final bool sad;

  @override
  State<CheerAvatar> createState() => _CheerAvatarState();
}

class _CheerAvatarState extends State<CheerAvatar> with SingleTickerProviderStateMixin {
  late final _c = SlowLoop(vsync: this, duration: const Duration(milliseconds: 1700), fps: 45);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cheer = EmuCheer.of(widget.character), s = widget.size;
    final still = MediaQuery.disableAnimationsOf(context);
    final body = CharacterAvatar(widget.character, size: s, animate: false, aura: false, outfit: widget.outfit);
    return SizedBox.square(
      dimension: s,
      child: AnimatedBuilder(
        animation: _c,
        child: body,
        builder: (_, child) {
          final t = still ? .12 : _c.value;
          final p = widget.sad ? EmuPoseT(rot: sin(t * 2 * pi) * .05 + .1, sy: .86, sx: 1.06) : cheer.pose(t);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              if (!widget.sad) Positioned.fill(child: CustomPaint(painter: _SparkPainter(cheer.spark, Color(widget.character.body), t, false))),
              Transform.translate(
                offset: Offset(p.x * s, p.y * s),
                child: Transform(
                  // Ayak hizasından esner; dönüşler gövdenin ortasından.
                  alignment: Alignment(0, p.rot.abs() > .4 ? .1 : .8),
                  transform: Matrix4.identity()
                    ..rotateZ(p.rot)
                    ..rotateY(p.turn)
                    ..scaleByDouble(p.sx, p.sy, 1, 1),
                  child: child,
                ),
              ),
              Positioned.fill(child: CustomPaint(painter: widget.sad ? _RainPainter(t) : _SparkPainter(cheer.spark, Color(widget.character.body), t, true))),
            ],
          );
        },
      ),
    );
  }
}

/// Sevinç parçacıklarını arenadaki karakterin çevresine çizer.
void paintCheerSparks(Canvas canvas, Size size, EmuSpark spark, Color tint, double t, {bool front = true}) => _SparkPainter(spark, tint, t, front).paint(canvas, size);

/// Yenilenin tepesindeki yağmur bulutu.
void paintSadCloud(Canvas canvas, Size size, double t) => _RainPainter(t).paint(canvas, size);

/// Karakterin çevresine fışkıran parçacıklar. [front] önde kalan yarısını çizer.
class _SparkPainter extends CustomPainter {
  _SparkPainter(this.spark, this.tint, this.t, this.front);
  final EmuSpark spark;
  final Color tint;
  final double t;
  final bool front;

  static const _confetti = [Color(0xFFFFD447), Color(0xFFFF4F8B), Color(0xFF39D9FF), Color(0xFF7CE38B), Color(0xFFB08CFF)];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    for (var i = front ? 0 : 1; i < 18; i += 2) {
      final r = Random(i * 97 + spark.index), a = -pi / 2 + (r.nextDouble() - .5) * 2.7;
      final q = (t + r.nextDouble()) % 1, far = w * (.34 + r.nextDouble() * .34);
      final falls = spark == EmuSpark.leaf || spark == EmuSpark.petal || spark == EmuSpark.snow || spark == EmuSpark.candy || spark == EmuSpark.coin;
      final at = falls
          ? Offset(w * (-.12 + r.nextDouble() * 1.24 + sin(q * 5 + i) * .05), w * (-.2 + q * 1.15))
          : Offset(w / 2, w * .58) + Offset(cos(a), sin(a)) * far * (.35 + q * .95);
      final u = w * .055 * (.7 + r.nextDouble() * .7), fade = (q < .15 ? q / .15 : (1 - q) / .85).clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(switch (spark) { EmuSpark.heart || EmuSpark.bubble || EmuSpark.flame || EmuSpark.bolt || EmuSpark.drop => 0, _ => q * 6 + i });
      _one(canvas, u, i, fade.toDouble());
      canvas.restore();
    }
  }

  void _one(Canvas c, double u, int i, double o) {
    Paint p(Color k) => Paint()..color = k.withValues(alpha: o);
    Path star(int n, double a, double b) {
      final path = Path();
      for (var k = 0; k < n * 2; k++) {
        final g = -pi / 2 + k * pi / n, r = k.isEven ? a : b;
        k == 0 ? path.moveTo(cos(g) * r, sin(g) * r) : path.lineTo(cos(g) * r, sin(g) * r);
      }
      return path..close();
    }

    switch (spark) {
      case EmuSpark.confetti:
        c.drawRect(Rect.fromCenter(center: Offset.zero, width: u * 1.3, height: u * .7), p(_confetti[i % 5]));
      case EmuSpark.leaf || EmuSpark.petal:
        final col = spark == EmuSpark.leaf ? [const Color(0xFF5BC46A), const Color(0xFFF2A33A)][i ~/ 2 % 2] : [const Color(0xFFFFB3D1), const Color(0xFFFF7FB0)][i ~/ 2 % 2];
        c.drawPath(Path()..moveTo(-u, 0)..quadraticBezierTo(0, -u, u, 0)..quadraticBezierTo(0, u, -u, 0), p(col));
      case EmuSpark.star:
        c.drawPath(star(5, u * 1.1, u * .45), p(i % 4 < 2 ? const Color(0xFFFFE36A) : Colors.white));
      case EmuSpark.bolt:
        c.drawPath(Path()..moveTo(u * .3, -u * 1.4)..lineTo(-u * .7, u * .2)..lineTo(0, u * .2)..lineTo(-u * .3, u * 1.4)..lineTo(u * .8, -u * .3)..lineTo(u * .05, -u * .3)..close(), p(i % 4 < 2 ? const Color(0xFFFFE94A) : const Color(0xFF7DF9FF)));
      case EmuSpark.candy:
        final col = _confetti[i % 5];
        c.drawPath(Path()..moveTo(-u * 1.6, -u * .6)..lineTo(-u * .5, 0)..lineTo(-u * 1.6, u * .6)..close()..moveTo(u * 1.6, -u * .6)..lineTo(u * .5, 0)..lineTo(u * 1.6, u * .6)..close(), p(Color.lerp(col, Colors.white, .4)!));
        c.drawCircle(Offset.zero, u * .85, p(col));
      case EmuSpark.heart:
        c.drawPath(Path()..moveTo(0, u)..cubicTo(-u * 2, -u * .4, -u * .8, -u * 1.5, 0, -u * .5)..cubicTo(u * .8, -u * 1.5, u * 2, -u * .4, 0, u), p(const Color(0xFFFF4F6E)));
      case EmuSpark.bubble:
        c.drawCircle(Offset.zero, u, p(const Color(0xFFBDEBFF))..style = PaintingStyle.stroke..strokeWidth = u * .28);
        c.drawCircle(Offset(-u * .35, -u * .35), u * .22, p(Colors.white));
      case EmuSpark.drop || EmuSpark.wave:
        c.drawPath(Path()..moveTo(0, -u * 1.3)..quadraticBezierTo(u * 1.2, u * .3, 0, u)..quadraticBezierTo(-u * 1.2, u * .3, 0, -u * 1.3), p(spark == EmuSpark.wave ? const Color(0xFF38C6F0) : const Color(0xFF9AD8FF)));
      case EmuSpark.flame:
        c.drawPath(Path()..moveTo(0, -u * 1.7)..quadraticBezierTo(u * 1.5, u * .2, 0, u)..quadraticBezierTo(-u * 1.5, u * .2, 0, -u * 1.7), p(const Color(0xFFFF6A2A)));
        c.drawCircle(Offset(0, u * .25), u * .42, p(const Color(0xFFFFE07A)));
      case EmuSpark.snow:
        final q = p(Colors.white)..strokeWidth = u * .28..strokeCap = StrokeCap.round;
        for (var k = 0; k < 3; k++) {
          final d = Offset(cos(k * pi / 3), sin(k * pi / 3)) * u;
          c.drawLine(-d, d, q);
        }
      case EmuSpark.coin:
        c.drawOval(Rect.fromCenter(center: Offset.zero, width: u * 2, height: u * 1.6), p(const Color(0xFFB5781A)));
        c.drawOval(Rect.fromCenter(center: Offset(-u * .1, -u * .1), width: u * 1.5, height: u * 1.15), p(const Color(0xFFFFD75A)));
      case EmuSpark.gem:
        c.drawPath(Path()..moveTo(0, -u * 1.2)..lineTo(u, -u * .2)..lineTo(0, u * 1.2)..lineTo(-u, -u * .2)..close(), p(tint));
        c.drawPath(Path()..moveTo(0, -u * 1.2)..lineTo(u * .3, -u * .2)..lineTo(0, u * 1.2)..lineTo(-u, -u * .2)..close(), p(Color.lerp(tint, Colors.white, .55)!));
      case EmuSpark.moon:
        c.drawPath(Path.combine(PathOperation.difference, Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: u * 1.1)), Path()..addOval(Rect.fromCircle(center: Offset(u * .5, -u * .3), radius: u * .95))), p(const Color(0xFFFFE9A0)));
    }
  }

  @override
  bool shouldRepaint(_SparkPainter o) => o.t != t || o.spark != spark;
}

/// Kaybeden karakterin tepesindeki küçük yağmur bulutu.
class _RainPainter extends CustomPainter {
  _RainPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, x = w * (.5 + sin(t * 2 * pi) * .04);
    final drop = Paint()..color = const Color(0xFF8FC8F0)..strokeWidth = w * .018..strokeCap = StrokeCap.round;
    for (var i = 0; i < 5; i++) {
      final q = (t * 2 + i * .37) % 1, at = Offset(x + (i - 2) * w * .09, w * (.02 + q * .26));
      canvas.drawLine(at, at + Offset(0, w * .05), drop);
    }
    final c = Paint()..color = const Color(0xFF7D8798);
    canvas.drawCircle(Offset(x - w * .13, -w * .02), w * .085, c);
    canvas.drawCircle(Offset(x + w * .13, -w * .02), w * .08, c);
    canvas.drawCircle(Offset(x, -w * .06), w * .12, c);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(x - w * .22, -w * .05, x + w * .22, w * .06), Radius.circular(w * .06)), c);
  }

  @override
  bool shouldRepaint(_RainPainter o) => o.t != t;
}
