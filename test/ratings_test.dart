import 'dart:io';

import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/match/club_rosters.dart';
import 'package:emu_acik_artirma/match/ratings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  Rating r(String id) => Rating.of(catalog.item(id))!;

  test('elle yazılan sporcuların hepsi tabloda, puanlar 40-99 arası', () {
    final missing = <String>[];
    for (final c in ['superlig_best', 'superlig_legends', 'world_best', 'football_legends', 'future_stars', 'top_scorers', 'goalkeepers', 'basketball_stars', 'volleyball_stars']) {
      for (final i in catalog.category(c)!.items) {
        if (!hasOwnRating(i)) missing.add(i.id);
      }
    }
    for (final c in ['football_clubs', 'national_teams']) {
      for (final t in catalog.category(c)!.items) {
        for (final p in clubSquad(t) ?? const <Item>[]) {
          if (!hasOwnRating(p)) missing.add('${t.id}: ${p.name}');
        }
      }
    }
    expect(missing, isEmpty);
    for (final c in catalog.categories) {
      for (final i in c.items) {
        final x = Rating.of(i);
        if (x == null) continue;
        expect(x.values.length, 3, reason: i.id);
        expect(x.labels.length, 3, reason: i.id);
        for (final v in [x.overall, ...x.values]) {
          expect(v, inInclusiveRange(40, 99), reason: i.id);
        }
      }
    }
  });

  test('sezon reytingi ve zirve dönemi ayrılır', () {
    expect(r('superlig_best.victor_osimhen').overall, 90);
    expect(r('superlig_best.victor_osimhen').line, 'HIZ 92 · ŞUT 90 · GÜÇ 90');
    expect(r('superlig_best.victor_osimhen').seasonLabel, ratingSeason);
    expect(r('football_legends.pele').peak, isTrue);
    expect(r('football_legends.lionel_messi').overall, greaterThan(95)); // zirvesi
    expect(r('superlig_best.ederson').labels.first, 'REFLEKS');
  });

  test('spor grubundaki bütün kartların reytingi var', () {
    for (final c in catalog.categories.where((c) => c.group == 'Futbol ve Spor')) {
      expect(c.items.where((i) => Rating.of(i) == null).map((i) => i.id), isEmpty, reason: c.id);
    }
  });

  test('sporcu olmayan kartta reyting yok; güç isteyen her dalda var', () {
    expect(Rating.of(catalog.category('strongest_animals')!.items.first), isNull);
    for (final c in ['boxing_stars', 'athletics_stars', 'swimming_stars', 'tennis_stars', 'handball_stars', 'rowing_stars']) {
      expect(catalog.category(c)!.items.every((i) => Rating.of(i) != null), isTrue, reason: c);
    }
  });

  test('99 ve 10 ölçekleri birbirini tutar', () {
    for (var s = 1; s <= 10; s++) {
      expect(Rating.to10(Rating.to99(s)), closeTo(s.toDouble(), 0.01));
    }
  });
}
