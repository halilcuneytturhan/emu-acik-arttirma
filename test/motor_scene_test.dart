// Yarışın görüntüsü telefonu yormamalı; efektler kapalıyken de çizilmeli.
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/match/motor_match.dart';
import 'package:emu_acik_artirma/match/tv_score.dart';
import 'package:emu_acik_artirma/widgets/joy_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'motor_match_test.dart' show team;

void main() {
  testWidgets('yarış çizim süresi (LOG ile yazdırılır)', (t) async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    Sfx.disabled = true;
    addTearDown(() => JoySettings.effects = true);
    addTearDown(t.view.reset);
    t.view.devicePixelRatio = 1;
    for (final (fx, size, dirt) in [(true, const Size(844, 390), false), (false, const Size(844, 390), false), (true, const Size(375, 667), true)]) {
      t.view.physicalSize = size;
      JoySettings.effects = fx;
      await t.pumpWidget(MaterialApp(key: UniqueKey(), home: MotorMatchScreen(me: team('A', 7, Colors.red), rival: team('B', 7, Colors.blue), layout: 0, dirt: dirt)));
      for (var i = 0; i < 150; i++) {
        await t.pump(const Duration(milliseconds: 33));
      }
      expect(find.byType(TvTower).evaluate().length + find.byType(TvRace).evaluate().length, greaterThan(0));
      final p = t.widgetList<CustomPaint>(find.byType(CustomPaint)).firstWhere((w) => '${w.painter.runtimeType}' == '_CircuitPainter').painter!;
      void draw() {
        final r = ui.PictureRecorder();
        p.paint(Canvas(r), size);
        r.endRecording().dispose();
      }

      for (var i = 0; i < 150; i++) {
        draw();
      }
      final w = Stopwatch()..start();
      for (var i = 0; i < 150; i++) {
        draw();
      }
      final ms = w.elapsedMicroseconds / 150000;
      if (const bool.fromEnvironment('LOG')) debugPrint('efekt $fx $size: ${ms.toStringAsFixed(2)} ms');
      expect(ms, lessThan(60)); // yalnız kaba sınır: makine yoğun olabilir
      expect(t.takeException(), isNull);
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  });
}
