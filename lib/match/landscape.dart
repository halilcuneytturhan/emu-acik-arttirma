import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Futboldaki gibi isteğe bağlı yatay oynama: telefon yan çevrilince saha
/// 90° döner (kendi kalen solda), joystick de sahaya göre çevrilir.
bool isLand(BuildContext c) {
  final s = MediaQuery.sizeOf(c);
  return s.width > s.height;
}

void allowLandscape() => unawaited(
  SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]),
);

void portraitOnly() => unawaited(SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]));

/// Dikte olduğu gibi; yatayda skorbordun altında dönmüş saha.
Widget sportCanvas(BuildContext c, CustomPainter Function(double top) make, double top) {
  sportLand = isLand(c);
  if (!sportLand) return CustomPaint(painter: make(top));
  final pad = MediaQuery.paddingOf(c);
  return Padding(
    // Futboldaki gibi: üstte skorbord payı (64), altta 12.
    padding: EdgeInsets.only(top: pad.top + 64, bottom: 12),
    child: RotatedBox(quarterTurns: 1, child: CustomPaint(painter: make(0), size: Size.infinite)),
  );
}

/// Ekrandaki joystick yönü → saha yönü.
Offset landJoy(BuildContext c, Offset j) => isLand(c) ? Offset(j.dy, -j.dx) : j;

/// Yatayda saha dönükken insanlar (yüzlü figürler) ekranda dik kalsın diye
/// kendi ayak noktaları etrafında geri döndürülür.
bool sportLand = false;

void upright(Canvas c, Offset at, void Function() draw) {
  if (!sportLand) return draw();
  c.save();
  c.translate(at.dx, at.dy);
  c.rotate(-pi / 2);
  c.translate(-at.dx, -at.dy);
  draw();
  c.restore();
}

/// [upright] içinde, ekranda aynı yönü göstermesi gereken bir vektör.
Offset uprightDir(Offset d) => sportLand ? Offset(-d.dy, d.dx) : d;

/// [upright] içinde, ekranda aynı yerde kalması gereken bir nokta.
Offset uprightPt(Offset at, Offset p) => sportLand ? at + uprightDir(p - at) : p;
