// Ürün kartı ekran görüntüsü: flutter test tool/shots/card_test.dart --update-goldens
// --dart-define=IDS=superheroes.batman,classic_cars.devrim
import 'dart:io';

import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/widgets/auction_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _ids = String.fromEnvironment('IDS', defaultValue: 'superheroes.batman,classic_cars.devrim');

void main() {
  testWidgets('kartlar', (t) async {
    final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
    t.view.physicalSize = const Size(1500, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final cards = <Widget>[];
    for (final id in _ids.split(',')) {
      final cat = catalog.category(id.split('.').first)!;
      final item = cat.items.firstWhere((i) => i.id == id);
      cards.addAll([
        SizedBox(width: 260, height: 340, child: LotArt(item: item, category: cat, mystery: false)),
        SizedBox(width: 200, height: 200, child: LotArt(item: item, category: cat, mystery: false, radius: 999)),
        SizedBox(width: 60, height: 60, child: LotArt(item: item, category: cat, mystery: false, compact: true, radius: 8)),
      ]);
    }
    await t.pumpWidget(MaterialApp(home: Material(color: const Color(0xFF14110D), child: Wrap(spacing: 12, runSpacing: 12, children: cards))));
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await t.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/kartlar.png'));
  });
}
