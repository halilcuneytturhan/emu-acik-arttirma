import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/app/game_setup.dart';
import 'package:emu_acik_artirma/screens/categories_screen.dart';
import 'package:emu_acik_artirma/screens/setup_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
  });

  Future<void> pumpAt(WidgetTester t, Size size, Widget w) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: buildTheme(), home: w));
    await t.pump(const Duration(milliseconds: 300));
  }

  for (final size in const [Size(320, 568), Size(412, 915)]) {
    testWidgets('Kurulum ${size.width.toInt()}px ekranda taşmadan açılır', (t) async {
      await pumpAt(t, size, SetupScreen(catalog: catalog));
      expect(t.takeException(), isNull);
      expect(find.text('Nasıl oynayalım?'), findsOneWidget);
      for (final type in PlayType.values) {
        GameSetup.instance.type = type;
        await t.pump(const Duration(milliseconds: 300));
        expect(t.takeException(), isNull);
      }
      GameSetup.instance.onlineAction = OnlineAction.join;
      await t.pump(const Duration(milliseconds: 300));
      expect(t.takeException(), isNull);
      GameSetup.instance.type = PlayType.bots;
    });

    testWidgets('Kategoriler ${size.width.toInt()}px ekranda gruplar hâlinde açılır', (t) async {
      await pumpAt(t, size, CategoriesScreen(catalog: catalog));
      expect(t.takeException(), isNull);
      expect(find.text('KATEGORILER'), findsNothing);
      expect(find.text('FUTBOL VE SPOR'), findsOneWidget);
      expect(find.text('Ara'), findsOneWidget);
    });
  }

  test('Her grubun öne çıkan dört kategorisi var ve katalog korunmuş', () {
    expect(catalog.categories.length, 60);
    expect(catalog.groupInfo.length, 8);
    for (final g in catalog.groupInfo) {
      expect(catalog.featured(g).length, 4, reason: g.name);
      expect(catalog.featured(g).every((c) => c.group == g.name), isTrue, reason: g.name);
    }
    final grouped = catalog.groupInfo.expand((g) => catalog.inGroup(g.name)).length;
    expect(grouped, catalog.categories.length);
  });
}
