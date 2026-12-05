import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/screens/home_screen.dart';
import 'package:emu_acik_artirma/screens/setup_sheet.dart';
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
    testWidgets('Ana menü ${size.width.toInt()}px ekranda taşmadan açılır', (t) async {
      await pumpAt(t, size, HomeScreen(catalog: catalog));
      expect(t.takeException(), isNull);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('Kurulum ${size.width.toInt()}px ekranda taşmadan açılır', (t) async {
      await pumpAt(t, size, Scaffold(body: SetupSheet(catalog: catalog, category: catalog.categories.first)));
      expect(t.takeException(), isNull);
    });
  }
}
