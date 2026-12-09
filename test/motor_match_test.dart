import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/match/motor_match.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MatchTeam _team(String n, int v, Color c) => MatchTeam(
  name: n,
  color: c,
  formation: Formation.all.first,
  arena: true,
  items: [
    for (var i = 0; i < 5; i++)
      Item(id: '$n$i', categoryId: 'motorsport_stars', name: '$n $i', description: '', hint: '', scores: {'hiz': v, 'zeka': v, 'sampiyonluk': v}),
  ],
);

void main() {
  test('Yarış biter, 10 aracın puanı dağıtılır, oynayan eşit güçte kazanabilir', () {
    var myWins = 0, rivalScored = 0;
    for (var seed = 0; seed < 10; seed++) {
      final (a, b) = debugMotorRun(_team('A', 7, Colors.red), _team('B', 7, Colors.blue), seed: seed);
      expect(a + b, 101, reason: 'F1 puanlarının toplamı');
      if (a > b) myWins++;
      if (b > 30) rivalScored++;
    }
    expect(myWins, greaterThanOrEqualTo(2));
    expect(rivalScored, greaterThanOrEqualTo(5));
  });

  test('Güçlü kadro çoğunlukla kazanır', () {
    var strong = 0;
    for (var seed = 0; seed < 10; seed++) {
      final (a, b) = debugMotorRun(_team('A', 9, Colors.red), _team('B', 4, Colors.blue), seed: seed);
      if (a > b) strong++;
    }
    expect(strong, greaterThanOrEqualTo(7));
  });

  test('Çevrimiçi motor: misafir aracını hostta sürer, iki telefon aynı puanı görür', () {
    final (h, g, t) = debugMotorOnline(_team('H', 7, Colors.red), _team('G', 7, Colors.blue));
    expect(g, h);
    expect(t, isNotNull); // misafirin aracı yarışı bitirdi
    final (h2, g2, t2) = debugMotorOnline(_team('H', 7, Colors.red), _team('G', 7, Colors.blue), drive: false);
    expect(g2, h2);
    expect(t2, isNull); // sürülmeyen araç bitiremez: girdi gerçekten hosta gidiyor
  });
}
