import 'dart:io';
import 'dart:math';

import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/local_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('futbolda her oyuncuya 1 kaleci, 1 defans, 2 orta, 1 forvet', () {
    final cat = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
    for (final id in ['superlig_best', 'world_best', 'superlig_legends', 'football_legends']) {
      final c = cat.categories.firstWhere((c) => c.id == id);
      final roles = {for (final it in c.items) it.id: it.role};
      for (var seed = 0; seed < 30; seed++) {
        final lots = LocalSession.footballLots(c, c.items.map((i) => i.id).toList(), 2, Random(seed))!;
        expect(lots.length, 10);
        expect(lots.toSet().length, 10);
        expect(lots.where((l) => roles[l] == 'GK').length, 2, reason: id);
        expect(lots.where((l) => {'CB', 'FB'}.contains(roles[l])).length, 2, reason: id);
        expect(lots.where((l) => roles[l] == 'FW').length, 2, reason: id);
      }
    }
  });
}
