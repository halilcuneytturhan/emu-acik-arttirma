// Ortak Oyuncu ekranları: flutter test tool/shots/ortak_test.dart --update-goldens
import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/modes/common_player.dart';
import 'package:emu_acik_artirma/modes/common_player_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final (name, size, local) in [
    ('bot', const Size(390, 844), false),
    ('iki', const Size(390, 844), true),
    ('yatay', const Size(844, 390), false),
  ]) {
    testWidgets(name, (t) async {
      final l = FontLoader('Baloo2');
      for (final f in Directory('assets/fonts').listSync().whereType<File>().where((f) => f.path.contains('Baloo'))) {
        l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
      await l.load();
      SharedPreferences.setMockInitialValues({});
      await AppSettings.init();
      Sfx.disabled = true;
      final data = CommonData.parse(File(CommonData.asset).readAsStringSync());
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: CommonPlayerScreen(sport: data.sports['football']!, local: local, seed: 3, intro: false),
      ));
      Finder cards() => find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('team'));
      Future<void> shot(String s) => expectLater(find.byType(MaterialApp), matchesGoldenFile('out/ortak_${name}_$s.png'));
      await t.tap(cards().first);
      await t.pump(const Duration(milliseconds: 100));
      await shot('secim');
      if (local) await t.tap(cards().first);
      for (var i = 0; i < 80 && find.text('HAZIR OL').evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      await t.pump(const Duration(milliseconds: 400));
      await shot('sayim');
      for (var i = 0; i < 80 && find.text('BAS!').evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      await shot('bas');
      await t.pumpWidget(const SizedBox());
    });
  }
}
