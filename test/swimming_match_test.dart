import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/swimming_match.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MatchTeam _team(String n, int v, Color c, String desc) => MatchTeam(
  name: n,
  color: c,
  formation: Formation.all.first,
  arena: true,
  items: [
    for (var i = 0; i < 5; i++)
      Item(id: '$n$i', categoryId: 'swimming_stars', name: '$n $i', description: desc, hint: '', role: 'Yüzme', scores: {'hiz': v, 'dayaniklilik': v, 'teknik': v}),
  ],
);

void main() {
  test('Yüzme yarışı biter, puanlar doğru, ritmik koşan kazanabilir, yavaş basan geride kalır', () {
    for (final desc in ['Serbest stil.', 'Kurbağalama süratçisi.', 'Sırtüstü efsanesi.', 'Kelebek ustası.']) {
      var wins = 0, slowWins = 0;
      for (var seed = 0; seed < 8; seed++) {
        final (a, b, pos) = debugSwimRun(_team('A', 8, Colors.red, desc), _team('B', 8, Colors.blue, desc), seed: seed);
        expect(a + b, 39);
        expect(pos, inInclusiveRange(1, 8));
        if (a > b) wins++;
        final (c, d, _) = debugSwimRun(_team('A', 8, Colors.red, desc), _team('B', 8, Colors.blue, desc), cadence: 2.5, seed: seed);
        if (c > d) slowWins++;
      }
      // ignore: avoid_print
      print('$desc ritmik $wins/8, yavaş $slowWins/8');
      expect(wins, inInclusiveRange(2, 8), reason: desc);
      expect(slowWins, lessThan(wins), reason: desc);
    }
  });
}
