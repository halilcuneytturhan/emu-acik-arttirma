import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/archery_match.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MatchTeam _team(String n, int v, Color c) => MatchTeam(
  name: n,
  color: c,
  formation: Formation.all.first,
  arena: true,
  items: [
    for (var i = 0; i < 5; i++)
      Item(id: '$n$i', categoryId: 'olympic_sports', name: 'Okçuluk', description: '', hint: '', role: 'Okçuluk', scores: {'guc': v, 'teknik': v}),
  ],
);

void main() {
  test('Okçuluk maçı biter, puanlar 0-60 arası', () {
    for (var seed = 0; seed < 6; seed++) {
      final (a, b) = debugArcheryRun(_team('A', 8, Colors.red), _team('B', 8, Colors.blue), seed: seed);
      expect(a, inInclusiveRange(0, 60));
      expect(b, inInclusiveRange(0, 60));
    }
  });

  test('Çevrimiçi okçuluk: iki telefon aynı skoru ters bakışla görür', () {
    for (var seed = 0; seed < 4; seed++) {
      final (h, g, n) = debugArcheryOnline(_team('H', 7, Colors.red), _team('G', 7, Colors.blue), seed: seed);
      expect(n, arrowsEach * 2);
      expect(g, (h.$2, h.$1));
      expect(h.$2, greaterThan(0)); // misafirin okları gerçekten atıldı
    }
  });
}
