import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/modes/rank_screen.dart';
import 'package:emu_acik_artirma/modes/versus_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Catalog catalog;
  setUp(() async {
    SharedPreferences.setMockInitialValues({'tour_rank': true, 'tour_versus': true});
    await AppSettings.init();
    Sfx.disabled = true;
    catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  });

  test('turnuva havuzu isimleri tekilleştirir, en az 256 seçenek var', () {
    final all = versusPool(catalog, null);
    expect(all.length, greaterThanOrEqualTo(256));
    expect(all.map((e) => e.name.toLowerCase()).toSet().length, all.length);
    for (final g in catalog.groups) {
      expect(versusPool(catalog, g).length, greaterThanOrEqualTo(64));
    }
  });

  testWidgets('O mu bu mu: 32 seçenek 31 seçimde şampiyona iner', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: VersusScreen(catalog: catalog, pool: versusPool(catalog, null), size: 32, title: 'Hepsi', seed: 1),
      ),
    );
    for (var i = 0; i < 31; i++) {
      expect(find.text('ŞAMPİYON'), findsNothing);
      await t.tap(find.byType(GestureDetector).at(i.isEven ? 1 : 2), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 400));
    }
    expect(find.text('ŞAMPİYON'), findsWidgets);
  });

  testWidgets('1\'den 10\'a: 10 seçenek yerleşince sıralama biter', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final cat = catalog.categories.first;
    await t.pumpWidget(MaterialApp(home: RankScreen(category: cat, seed: 2)));
    for (var i = 0; i < 10; i++) {
      await t.tap(find.text('${10 - i}').first, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 400));
    }
    expect(find.text('Sıralama tamam'), findsWidgets);
  });
}
