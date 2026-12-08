import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/tennis_match.dart';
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
      Item(id: '$n$i', categoryId: 'tennis_stars', name: '$n $i', description: '', hint: '', scores: {'hucum': v, 'atletizm': v, 'savunma': v}),
  ],
);

void main() {
  test('Tenis maçı oynanır: iki taraf da sayı alır, oynayan eşit güçte kazanabilir', () {
    var myWins = 0, total = 0, rivalScored = 0;
    for (var seed = 0; seed < 10; seed++) {
      final (a, b) = debugTennisRun(_team('A', 7, Colors.red), _team('B', 7, Colors.blue), play: true, seed: seed);
      total += a + b;
      if (a > b) myWins++;
      if (b > 0) rivalScored++;
    }
    expect(rivalScored, greaterThanOrEqualTo(8), reason: 'rakip de sayı üretmeli');
    expect(total, greaterThan(10 * 4));
    expect(myWins, greaterThanOrEqualTo(2));
  });

  test('Güçlü kadro çoğunlukla kazanır', () {
    var strong = 0;
    for (var seed = 0; seed < 10; seed++) {
      final (a, b) = debugTennisRun(_team('A', 9, Colors.red), _team('B', 4, Colors.blue), play: true, seed: seed);
      if (a > b) strong++;
    }
    expect(strong, greaterThanOrEqualTo(7));
  });
}
