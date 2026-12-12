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

  test('art arda maçlarda aynı seçenekler gelmez, pas geçilen en sona kalır', () {
    for (final c in catalog.categories.where((c) => c.items.length < 25).take(10)) {
      final ids = c.items.map((i) => i.id).toList();
      final rng = Random(7);
      // 1. maç: ilk 10 seçenek görüldü, ilk ikisi pas geçildi.
      final g1 = LocalSession.preferredOrder(c, rng).take(10).toList();
      LocalSession.markSeen(c.id, g1);
      LocalSession.markPassed(c.id, g1.take(2), g1.skip(2));
      // 2. maç: önce hiç görülmemişler.
      final o2 = LocalSession.preferredOrder(c, rng);
      final unseen = ids.length - 10;
      expect(o2.take(unseen).toSet().intersection(g1.toSet()), isEmpty, reason: c.id);
      final g2 = o2.take(10).toList();
      LocalSession.markSeen(c.id, g2);
      // 3. maç: pas geçilen ikisi hâlâ en sonda.
      final o3 = LocalSession.preferredOrder(c, rng);
      expect(o3.length, ids.length);
      expect(o3.skip(ids.length - 2).toSet(), g1.take(2).toSet(), reason: c.id);
      // Satılan, sonra tekrar çıkan seçenek pas listesinden düşer.
      LocalSession.markPassed(c.id, const [], [g1.first]);
      expect(LocalSession.preferredOrder(c, rng).last, g1[1], reason: c.id);
    }
  });
}
