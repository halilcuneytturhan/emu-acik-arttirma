import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/app/game_setup.dart';
import 'package:emu_acik_artirma/screens/categories_screen.dart';
import 'package:emu_acik_artirma/screens/setup_screen.dart';
import 'package:emu_acik_artirma/widgets/game_tutorial.dart';
import 'package:emu_acik_artirma/widgets/pixel_dialog.dart';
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
      expect(find.text('ODA KUR'), findsOneWidget);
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
      expect(find.text('Kategori ara…'), findsOneWidget);
      // Grup çipine dokununca o bölüme kayar.
      final last = catalog.groupInfo[1];
      await t.ensureVisible(find.text(last.name).first);
      await t.pump();
      await t.tap(find.text(last.name).first);
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(t.takeException(), isNull);
      expect(find.text(last.name.toUpperCase()), findsOneWidget);
    });
  }

  testWidgets('Hemen Oyna penceresi dinamik adanın altında açılır, çarpıyla kapanır', (t) async {
    t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    t.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    await pumpAt(t, const Size(393, 852), SetupScreen(catalog: catalog));
    await t.tap(find.text('HEMEN OYNA').first, warnIfMissed: false);
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 60));
    }
    expect(t.takeException(), isNull);
    expect(t.getTopLeft(find.byType(PixelSheetFrame)).dy, greaterThanOrEqualTo(59));
    await t.tap(find.descendant(of: find.byType(PixelSheetFrame), matching: find.byType(PixelCloseButton)));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 60));
    }
    expect(find.byType(PixelSheetFrame), findsNothing);
  });

  test('Her grubun öne çıkan dört kategorisi var ve katalog korunmuş', () {
    expect(catalog.categories.length, 105);
    expect(catalog.groupInfo.length, 8);
    for (final g in catalog.groupInfo) {
      expect(catalog.featured(g).length, 4, reason: g.name);
      expect(catalog.featured(g).every((c) => c.group == g.name), isTrue, reason: g.name);
    }
    final grouped = catalog.groupInfo.expand((g) => catalog.inGroup(g.name)).length;
    expect(grouped, catalog.categories.length);
  });
}
