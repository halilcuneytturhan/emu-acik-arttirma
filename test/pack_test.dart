import 'dart:io';

import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/evaluator.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  final cats = catalog.categories;
  final c = catalog.category('fastest_animals')!;

  test('hayvan kategorileri sürü kartı kullanır, futbol kullanmaz', () {
    expect(isPack(c), isTrue);
    expect(cats.where(isPack).map((c) => c.id).toSet(),
        containsAll(['sea_rulers', 'sky_rulers', 'dinosaurs', 'cute_animals']));
    expect(cats.where((c) => c.arena == 'pitch').any(isPack), isFalse);
  });

  test('çeşitli sürünün ekosistemi tek türlü sürüden yüksek, puanı da', () {
    final kara = c.items.where((i) => i.role == 'Kara').take(3).toList();
    final mixed = [
      kara.first,
      c.items.firstWhere((i) => i.role == 'Su'),
      c.items.firstWhere((i) => i.role == 'Hava'),
    ];
    expect(ecosystem(c, mixed), greaterThan(ecosystem(c, kara)));
    expect(ecosystem(c, mixed), lessThanOrEqualTo(10));
    expect(packStats(c, mixed).length, 3);
    final v = const LocalEvaluator().evaluate(c, [kara, kara]);
    expect(v.teams[0].total, v.teams[1].total);
  });
}
