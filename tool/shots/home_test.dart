// flutter test tool/shots/home_test.dart --update-goldens
import 'dart:io';

import 'package:emu_acik_artirma/app/app.dart';
import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  final l = FontLoader('Inter');
  for (final w in [400, 500, 600, 700, 800, 900]) {
    final f = File('assets/fonts/Inter-$w.ttf');
    if (f.existsSync()) l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  }
  await l.load();
}

void main() {
  for (final p in AppPalette.all) {
    testWidgets('home ${p.id}', (t) async {
      await t.runAsync(_fonts);
      SharedPreferences.setMockInitialValues({'palette': p.id});
      await AppSettings.init();
      Sfx.disabled = true;
      final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
      t.view.physicalSize = const Size(390 * 2, 844 * 2);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(EmuApp(skipIntro: true, catalog: catalog));
      await t.pump(const Duration(seconds: 1));
      await t.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await t.pump(const Duration(seconds: 1));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/home_${p.id}.png'));
    });
  }
}
