import 'dart:ui';

import 'package:flutter/material.dart';

/// Yazı kutuları için emote tarzı piksel çerçeve: basamaklı köşe, koyu dış
/// kontur, renkli iç çizgi ve altta gölge. Dolgu da aynı basamaklı şekli izler.
class PixelInputBorder extends InputBorder {
  const PixelInputBorder({this.color = const Color(0xFF85858F), this.u = 3, super.borderSide = BorderSide.none});

  /// İç çizginin rengi (odakta altın, hatada kırmızı).
  final Color color;

  /// Piksel boyutu.
  final double u;

  static Path _stepped(Rect r, double s) => Path()
    ..moveTo(r.left + 2 * s, r.top)
    ..lineTo(r.right - 2 * s, r.top)
    ..lineTo(r.right - 2 * s, r.top + s)
    ..lineTo(r.right - s, r.top + s)
    ..lineTo(r.right - s, r.top + 2 * s)
    ..lineTo(r.right, r.top + 2 * s)
    ..lineTo(r.right, r.bottom - 2 * s)
    ..lineTo(r.right - s, r.bottom - 2 * s)
    ..lineTo(r.right - s, r.bottom - s)
    ..lineTo(r.right - 2 * s, r.bottom - s)
    ..lineTo(r.right - 2 * s, r.bottom)
    ..lineTo(r.left + 2 * s, r.bottom)
    ..lineTo(r.left + 2 * s, r.bottom - s)
    ..lineTo(r.left + s, r.bottom - s)
    ..lineTo(r.left + s, r.bottom - 2 * s)
    ..lineTo(r.left, r.bottom - 2 * s)
    ..lineTo(r.left, r.top + 2 * s)
    ..lineTo(r.left + s, r.top + 2 * s)
    ..lineTo(r.left + s, r.top + s)
    ..lineTo(r.left + 2 * s, r.top + s)
    ..close();

  @override
  bool get isOutline => true;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(u * 2);

  @override
  PixelInputBorder copyWith({BorderSide? borderSide}) => PixelInputBorder(color: color, u: u, borderSide: borderSide ?? this.borderSide);

  @override
  ShapeBorder scale(double t) => PixelInputBorder(color: color, u: u * t, borderSide: borderSide.scale(t));

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _stepped(rect.deflate(u * 2), u);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _stepped(rect, u);

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) =>
      a is PixelInputBorder ? PixelInputBorder(color: Color.lerp(a.color, color, t)!, u: lerpDouble(a.u, u, t)!) : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) =>
      b is PixelInputBorder ? PixelInputBorder(color: Color.lerp(color, b.color, t)!, u: lerpDouble(u, b.u, t)!) : super.lerpTo(b, t);

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) {
    // Dış koyu kontur + iç renkli çizgi (çift halka), altta koyu gölge şeridi.
    // Dolgunun üstüne yalnızca iki çizgi çizilir (şekil birleştirme yok: web'de
    // ve eski cihazlarda dolgunun tamamını boyayabiliyordu).
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = u
      ..strokeJoin = StrokeJoin.miter;
    canvas.drawPath(_stepped(rect.deflate(u / 2), u), line..color = const Color(0xFF0B0A0E));
    canvas.drawPath(_stepped(rect.deflate(u * 1.5), u), line..color = color);
    // İçeride üst gölge: kutu oyulmuş gibi dursun.
    final i = rect.deflate(u * 2);
    canvas.drawRect(Rect.fromLTWH(i.left + 2 * u, i.top, i.width - 4 * u, u), Paint()..color = const Color(0x55000000));
  }

  @override
  bool operator ==(Object other) => other is PixelInputBorder && other.color == color && other.u == u;

  @override
  int get hashCode => Object.hash(color, u);
}
