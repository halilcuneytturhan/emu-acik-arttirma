import 'dart:async';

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
  if (!isLand(c)) return CustomPaint(painter: make(top));
  final pad = MediaQuery.paddingOf(c);
  return Padding(
    padding: EdgeInsets.only(top: pad.top + 64),
    child: RotatedBox(quarterTurns: 1, child: CustomPaint(painter: make(0), size: Size.infinite)),
  );
}

/// Ekrandaki joystick yönü → saha yönü.
Offset landJoy(BuildContext c, Offset j) => isLand(c) ? Offset(j.dy, -j.dx) : j;
