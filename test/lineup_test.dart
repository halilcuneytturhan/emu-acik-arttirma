import 'dart:io';

import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/evaluator.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  final cat = catalog.category('superlig_legends')!;
  final gk = cat.items.firstWhere((i) => i.role == 'GK');
  final fw = cat.items.firstWhere((i) => i.role == 'FW');
  final cb = cat.items.firstWhere((i) => i.role == 'CB');

  test('futbol kadrosu mevkili, hayvanlar mevkisiz', () {
    expect(isPositional(cat), isTrue);
    expect(isPositional(catalog.category('strongest_animals')!), isFalse);
  });

  test('yeni seçim en uygun boş yuvaya yerleşir: forvet defansa gitmez', () {
    final l = resolveLineup(cat, [cb, fw, gk]);
    expect(l[0], 1); // Forvet ← FW
    expect(l[3], 0); // Defans ← CB
    expect(l[4], 2); // Kaleci ← GK
  });

  test('elle diziliş korunur ve puanı etkiler', () {
    final picks = [cb, fw, gk];
    final good = resolveLineup(cat, picks);
    final bad = swapSlots(good, 0, 4); // forvet kaleye, kaleci forvete
    expect(resolveLineup(cat, picks, bad), bad);
    expect(lineupFit(cat, picks, bad), lessThan(lineupFit(cat, picks, good)));
    final v = const LocalEvaluator().evaluate(cat, [picks, picks], lineups: [good, bad]);
    expect(v.winners, [0]);
    expect(v.teams[1].total, lessThan(v.teams[0].total));
  });

  test('diziliş: iki stoperli kadroda 2-1-1 daha iyi kimya ve uyum verir', () {
    final cbs = cat.items.where((i) => i.role == 'CB').take(2).toList();
    final picks = [fw, ...cbs, gk];
    double chemOf(Formation f) => chemistry(cat, picks, resolveLineup(cat, picks, null, f), f);
    double fitOf(Formation f) => lineupFit(cat, picks, resolveLineup(cat, picks, null, f), f);
    final solid = resolveLineup(cat, picks, null, Formation.solid);
    expect({solid[2], solid[3]}, {1, 2}, reason: 'Stoperler stoper yuvalarına');
    expect(fitOf(Formation.solid), greaterThan(fitOf(Formation.diamond)));
    expect(chemOf(Formation.solid), greaterThanOrEqualTo(chemOf(Formation.diamond)));
  });
}
