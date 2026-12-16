import 'dart:io';
import 'dart:math';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/local_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Catalog catalog;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  });

  test('her oyun havuzdan rastgele seçilir, önceki oyunda çıkanlar tekrar gelmez', () {
    for (final c in catalog.categories.take(20)) {
      final ids = c.items.map((i) => i.id).toList();
      final rng = Random(7);
      final g1 = LocalSession.preferredOrder(c, rng).take(10).toList();
      LocalSession.markLastGame(c.id, g1);
      final o2 = LocalSession.preferredOrder(c, rng);
      expect(o2.length, ids.length, reason: c.id);
      // Önceki oyundakiler, başka seçenek kaldıkça öne gelmez.
      expect(o2.take(ids.length - 10).toSet().intersection(g1.toSet()), isEmpty, reason: c.id);
    }
  });

  test('sabit bir döngü yok: üç oyunda dönüşümlü aynı gruplar gelmez', () {
    final c = catalog.categories.firstWhere((c) => c.items.length <= 22);
    final rng = Random(11);
    final games = <Set<String>>[];
    for (var g = 0; g < 6; g++) {
      final lots = LocalSession.preferredOrder(c, rng).take(10).toList();
      LocalSession.markLastGame(c.id, lots);
      games.add(lots.toSet());
    }
    // 1. ve 3. oyun birebir aynı olmamalı (eski sistemde A, B, A, B dönüyordu).
    var same = 0;
    for (var g = 2; g < games.length; g++) {
      if (games[g].containsAll(games[g - 2])) same++;
    }
    expect(same, lessThan(2));
  });
}
