import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/basketball_match.dart';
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
      Item(id: '$n$i', categoryId: 'basketball_stars', name: '$n $i', description: '', hint: '', scores: {'hucum': v, 'atletizm': v, 'savunma': v}),
  ],
);

void main() {
  test('Basketbol maçı oynanır: iki taraf da sayı atar, oynayan eşit güçte kazanabilir', () {
    var myWins = 0, total = 0, shutouts = 0, rival = 0;
    for (var seed = 0; seed < 30; seed++) {
      final (a, b) = debugBasketballRun(_team('A', 7, Colors.red), _team('B', 7, Colors.blue), play: true, seed: seed);
      total += a + b;
      if (a > b) myWins++;
      if (b == 0) shutouts++;
      rival += b;
    }
    // Rakip de sayı üretmeli (ÇAL işe yaradığı için maçların beşte birinde sıfırda kalır).
    expect(shutouts, lessThanOrEqualTo(10));
    expect(rival, greaterThan(45));
    expect(total, greaterThan(30 * 8));
    expect(myWins, greaterThanOrEqualTo(6));
  });

  test('Güçlü kadro çoğunlukla kazanır', () {
    var strong = 0;
    for (var seed = 0; seed < 10; seed++) {
      final (a, b) = debugBasketballRun(_team('A', 9, Colors.red), _team('B', 4, Colors.blue), play: true, seed: seed);
      if (a > b) strong++;
    }
    expect(strong, greaterThanOrEqualTo(7));
  });

  test('Çevrimiçi basket: misafir çevrilmiş sahada oynar, iki telefon aynı skoru ters görür', () {
    var guestPts = 0;
    for (var seed = 1; seed <= 4; seed++) {
      final (h, g) = debugBasketballOnline(_team('H', 7, Colors.red), _team('G', 7, Colors.blue), seed: seed);
      expect(g, (h.$2, h.$1));
      guestPts += h.$2;
    }
    expect(guestPts, greaterThan(0)); // misafir gerçekten sayı atıyor
    // Misafir oynamazsa host açık ara kazanır: girdi gerçekten hosta gidiyor.
    final (h, _) = debugBasketballOnline(_team('H', 7, Colors.red), _team('G', 7, Colors.blue), play: false);
    expect(h.$1, greaterThan(h.$2));
  });

  test('ÇAL tuşu işe yarar: savunmada basan oyuncu maç boyunca top çalar', () {
    debugTally.clear();
    for (var seed = 0; seed < 16; seed++) {
      debugBasketballRun(_team('A', 7, Colors.red), _team('B', 7, Colors.blue), play: true, seed: seed);
    }
    // Rakip hücumdayken benim çalmalarım: maç başına en az 1,5 (16 maçta).
    expect(debugTally['1:steal'] ?? 0, greaterThanOrEqualTo(24));
  });
}
