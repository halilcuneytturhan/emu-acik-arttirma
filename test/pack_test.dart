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
    expect(
      cats.where(isPack).map((c) => c.id).toSet(),
      containsAll(['sea_rulers', 'sky_rulers', 'dinosaurs', 'cute_animals']),
    );
    expect(cats.where((c) => c.arena == 'pitch').any(isPack), isFalse);
  });

  test('spor dışı kategorilerde uyum aranmaz: her yuva eşit, diziliş puanı değiştirmez', () {
    expect(hasChemistry(c), isFalse);
    expect(hasChemistry(catalog.category('superlig_best')!), isTrue);
    expect(hasChemistry(catalog.category('basketball_stars')!), isTrue);
    final kara = c.items.where((i) => i.role == 'Kara').take(3).toList();
    final mixed = [kara.first, c.items.firstWhere((i) => i.role == 'Su'), c.items.firstWhere((i) => i.role == 'Hava')];
    for (var s = 0; s < kSlots; s++) {
      expect(slotFit(c, kara.first, s), 1);
    }
    expect(chemistry(c, mixed, resolveLineup(c, mixed)), 10);
    final ev = const LocalEvaluator();
    final a = ev.evaluate(c, [mixed, mixed], lineups: [resolveLineup(c, mixed), swapSlots(resolveLineup(c, mixed), 0, 4)]);
    expect(a.teams[0].total, a.teams[1].total);
    // Yuva türleri yine katalogdan çıkar (sunucuyla aynı).
    final roles = slotRoles(c);
    expect(roles.length, 5);
    expect(roles.last, isNull);
  });

  test('aynı ülkeden yan yana oynayanlar kimyayı artırır; uyruk verisi katalogda', () {
    final f = catalog.category('superlig_best')!;
    final withNation = f.items.where((i) => i.nation != null).length;
    expect(withNation, greaterThan(20));
    final tr = f.items.where((i) => i.nation == 'Türkiye').toList();
    expect(tr.length, greaterThanOrEqualTo(2));
    expect(sameNation(tr[0], tr[1]), isTrue);
  });
}
