import 'dart:io';
import 'dart:math';

import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/evaluator.dart';
import 'package:emu_acik_artirma/game/recipes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final cat = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  final recipes = cat.categories.where(isRecipe).toList();

  test('altı tarif kategorisi var, her birinde 5 yuva ve her yuvada 5 malzeme', () {
    expect(recipes.map((c) => c.id).toSet(), {'recipe_burger', 'recipe_pizza', 'recipe_durum', 'recipe_pasta', 'recipe_toast', 'recipe_waffle'});
    for (final c in recipes) {
      final spec = recipeOf(c)!;
      expect(spec.slots.length, 5, reason: c.id);
      for (final s in spec.slots) {
        expect(c.items.where((i) => i.role == s.role).length, 5, reason: '${c.id} ${s.role}');
      }
      for (final it in c.items) {
        expect(spec.colors.containsKey(it.id), isTrue, reason: it.id);
      }
      final ids = c.items.map((i) => i.id).toSet();
      for (final (a, b, _) in spec.pairs) {
        expect(ids.contains(a) && ids.contains(b), isTrue, reason: '$a $b');
      }
    }
  });

  test('açık artırmaya her oyuncu başına her yuvadan bir malzeme çıkar', () {
    for (final c in recipes) {
      for (final n in [2, 3, 4]) {
        for (var seed = 0; seed < 10; seed++) {
          final lots = recipeLots(c, c.items.map((i) => i.id).toList(), n, Random(seed))!;
          expect(lots.length, n * 5);
          expect(lots.toSet().length, n * 5);
          final roles = {for (final it in c.items) it.id: it.role};
          for (final s in recipeOf(c)!.slots) {
            expect(lots.where((l) => roles[l] == s.role).length, n, reason: '${c.id} ${s.role}');
          }
        }
      }
    }
  });

  test('uyumlu ve eksiksiz tarif, eksik ve uyumsuz tariften daha çok puan alır', () {
    final c = recipes.firstWhere((c) => c.id == 'recipe_burger');
    Item i(String name) => c.items.firstWhere((x) => x.name == name);
    final classic = [i('Susamlı ekmek'), i('Dana köfte'), i('Cheddar'), i('Barbekü sos'), i('Dana füme')];
    final messy = [i('Susamlı ekmek'), i('Pretzel ekmeği'), i('Falafel köftesi'), i('Ranch sos'), i('Dana füme')];
    expect(recipeHarmony(c, classic), greaterThan(recipeHarmony(c, messy)));
    final v = const LocalEvaluator().evaluate(c, [classic, messy], plain: true);
    expect(v.winners, [0]);
    expect(v.teams[0].strength, contains('Cheddar'));
    expect(v.teams[1].weakness, isNotNull);
    expect(v.summary, isNotEmpty);
  });
}
