import 'dart:math';

import 'package:flutter/material.dart';

/// Teklif kesinleşme kum saati.
///
/// * [epoch] her değiştiğinde (her dokunuşta) animasyon baştan başlar ve
///   kum saati kısa bir dönüşle ters çevrilir.
/// * İçindeki kum yukarıdan aşağıya akar, çevresinde ince dairesel süre
///   göstergesi vardır, gövde hafifçe kendi ekseninde salınır.
/// * [running] false olduğunda süre dolmuşsa kısa bir parıltı oynar ve gizlenir.
class BidHourglass extends StatefulWidget {
  const BidHourglass({
    super.key,
    required this.epoch,
    required this.running,
    required this.duration,
    required this.color,
    this.size = 40,
  });

  final int epoch;
  final bool running;
  final Duration duration;
  final Color color;
  final double size;

  @override
  State<BidHourglass> createState() => _BidHourglassState();
}

class _BidHourglassState extends State<BidHourglass> with TickerProviderStateMixin {
  late final AnimationController _sand = AnimationController(vsync: this, duration: widget.duration);
  late final AnimationController _flip = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));
  late final AnimationController _burst = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  late final AnimationController _sway = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    if (widget.running) _start();
  }

  void _start() {
    _visible = true;
    _burst.value = 0;
    _sand
      ..duration = widget.duration
      ..forward(from: 0);
    _flip.forward(from: 0);
    if (!_sway.isAnimating) _sway.repeat();
  }

  @override
  void didUpdateWidget(BidHourglass old) {
    super.didUpdateWidget(old);
    if (widget.running && (widget.epoch != old.epoch || !old.running)) {
      _start();
    } else if (!widget.running && old.running) {
      final completed = _sand.value > 0.97 || _sand.isCompleted;
      _sand.stop();
      if (completed) {
        _burst.forward(from: 0).whenComplete(_hide);
      } else {
        _hide();
      }
    }
  }

  void _hide() {
    if (!mounted) return;
    _sway.stop();
    setState(() => _visible = false);
  }

  @override
  void dispose() {
    _sand.dispose();
    _flip.dispose();
    _burst.dispose();
    _sway.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return AnimatedOpacity(
      opacity: _visible ? 1 : 0,
      duration: const Duration(milliseconds: 180),
      child: SizedBox.square(
        dimension: s,
        child: !_visible && !_burst.isAnimating
            ? null
            : AnimatedBuilder(
                animation: Listenable.merge([_sand, _flip, _burst, _sway]),
                builder: (_, _) {
                  final flip = Curves.easeOutBack.transform(_flip.value);
                  final sway = sin(_sway.value * 2 * pi) * 0.12;
                  final b = _burst.value;
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      if (b > 0)
                        Container(
                          width: s * (1 + b * 0.9),
                          height: s * (1 + b * 0.9),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                widget.color.withValues(alpha: 0.55 * (1 - b)),
                                widget.color.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      CustomPaint(
                        size: Size.square(s),
                        painter: _RingPainter(progress: _sand.value, color: widget.color),
                      ),
                      Transform.rotate(
                        angle: pi * (1 - flip) + sway,
                        child: CustomPaint(
                          size: Size(s * 0.42, s * 0.6),
                          painter: _GlassPainter(sand: _sand.value, color: widget.color),
                        ),
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.color});
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 1.5;
    final c = size.center(Offset.zero);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: 0.12),
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -pi / 2,
      2 * pi * (1 - progress),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.color != color;
}

class _GlassPainter extends CustomPainter {
  _GlassPainter({required this.sand, required this.color});
  final double sand;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final cap = h * 0.09;
    final neck = w * 0.08;
    final mid = h / 2;
    final frame = Paint()..color = const Color(0xFFE9DFC4);
    // Üst ve alt kapak.
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, cap), Radius.circular(cap / 2)), frame);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, h - cap, w, cap), Radius.circular(cap / 2)), frame);

    final top = cap, bottom = h - cap;
    final inset = w * 0.1;
    Path bulb(bool upper) {
      final y0 = upper ? top : bottom;
      return Path()
        ..moveTo(inset, y0)
        ..lineTo(w - inset, y0)
        ..quadraticBezierTo(w - inset, (y0 + mid) / 2, w / 2 + neck, mid)
        ..lineTo(w / 2 - neck, mid)
        ..quadraticBezierTo(inset, (y0 + mid) / 2, inset, y0)
        ..close();
    }

    final glass = Paint()..color = Colors.white.withValues(alpha: 0.16);
    final upper = bulb(true), lower = bulb(false);
    canvas.drawPath(upper, glass);
    canvas.drawPath(lower, glass);

    final sandPaint = Paint()..color = Color.lerp(color, const Color(0xFFFFE9A8), 0.45)!;
    final remain = (1 - sand).clamp(0.0, 1.0);
    // Üstte kalan kum (boyun tarafında toplanır).
    canvas.save();
    canvas.clipPath(upper);
    final topLevel = mid - (mid - top) * 0.85 * remain;
    canvas.drawRect(Rect.fromLTRB(0, topLevel, w, mid), sandPaint);
    canvas.restore();
    // Altta biriken kum (tepecik).
    canvas.save();
    canvas.clipPath(lower);
    final pile = (bottom - mid) * 0.85 * sand;
    canvas.drawPath(
      Path()
        ..moveTo(0, bottom)
        ..lineTo(0, bottom - pile * 0.6)
        ..quadraticBezierTo(w / 2, bottom - pile * 1.5, w, bottom - pile * 0.6)
        ..lineTo(w, bottom)
        ..close(),
      sandPaint,
    );
    canvas.restore();
    // Akan ince kum çizgisi.
    if (sand > 0 && sand < 1) {
      canvas.drawLine(
        Offset(w / 2, mid),
        Offset(w / 2, bottom - pile),
        Paint()
          ..color = sandPaint.color
          ..strokeWidth = max(1, w * 0.05),
      );
    }
    canvas.drawPath(
      upper,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.4),
    );
    canvas.drawPath(
      lower,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.4),
    );
  }

  @override
  bool shouldRepaint(_GlassPainter old) => old.sand != sand || old.color != color;
}
