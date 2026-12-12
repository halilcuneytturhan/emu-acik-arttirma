import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/athletics_match.dart';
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
      Item(id: '$n$i', categoryId: 'athletics_stars', name: '$n $i', description: desc, hint: '', role: 'Atletizm', scores: {'hiz': v, 'dayaniklilik': v, 'teknik': v}),
  ],
);

void main() {
  test('Atletizm yarışı biter, puanlar doğru, ritmik koşan kazanabilir, yavaş basan geride kalır', () {
    for (final desc in ['Sprinter.', 'Engelli koşucu.', 'Uzun mesafeci.']) {
      var wins = 0, slowWins = 0;
      for (var seed = 0; seed < 8; seed++) {
        final (a, b, pos) = debugAthleticsRun(_team('A', 8, Colors.red, desc), _team('B', 8, Colors.blue, desc), seed: seed);
        expect(a + b, 39);
        expect(pos, inInclusiveRange(1, 8));
        if (a > b) wins++;
        final (c, d, _) = debugAthleticsRun(_team('A', 8, Colors.red, desc), _team('B', 8, Colors.blue, desc), cadence: 3, seed: seed);
        if (c > d) slowWins++;
      }
      // ignore: avoid_print
      print('$desc ritmik $wins/8, yavaş $slowWins/8');
      expect(wins, inInclusiveRange(2, 8), reason: desc);
      expect(slowWins, lessThan(wins), reason: desc);
    }
  });

  test('Çevrimiçi atletizm: misafirin ritmi hostta koşar, iki telefon aynı puanı görür', () {
    final a = _team('H', 7, Colors.red, '100 metre'), b = _team('G', 7, Colors.blue, '100 metre');
    final (fast, fastSeen, fastTime) = debugAthleticsOnline(a, b, cadence: 7.5);
    expect(fastSeen, fast);
    expect(fastTime, isNotNull);
    final (slow, slowSeen, slowTime) = debugAthleticsOnline(a, b, cadence: 2);
    expect(slowSeen, slow);
    // Hızlı basan misafir yavaş basandan önce bitirir: ritim gerçekten hosta gidiyor.
    expect(fastTime!, lessThan(slowTime ?? double.infinity));
  });
}
