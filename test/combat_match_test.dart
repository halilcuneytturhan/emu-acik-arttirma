import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/combat_match.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MatchTeam _team(String n, int v, Color c, String role) => MatchTeam(
  name: n,
  color: c,
  formation: Formation.all.first,
  arena: true,
  items: [
    for (var i = 0; i < 5; i++)
      Item(id: '$n$i', categoryId: 'combat_stars', name: '$n $i', description: '', hint: '', role: role, scores: {'guc': v, 'ceviklik': v, 'dayaniklilik': v}),
  ],
);

void main() {
  test('Dövüş maçı oynanır: iki taraf da vurur, eşit güçte iki taraf da kazanabilir', () {
    for (final role in ['Boks', 'MMA', 'Güreş', 'Judo', 'Taekwondo', 'Eskrim']) {
      var myWins = 0, rivalHits = 0, kos = 0;
      for (var seed = 0; seed < 10; seed++) {
        final (a, b, ko) = debugCombatRun(_team('A', 7, Colors.red, role), _team('B', 7, Colors.blue, role), seed: seed);
        expect(a == b, isFalse);
        if (a > b) myWins++;
        if (b > 3) rivalHits++;
        if (ko) kos++;
      }
      // ignore: avoid_print
      print('$role: kazanma $myWins/10, nakavt $kos');
      expect(rivalHits, greaterThanOrEqualTo(8), reason: '$role: rakip de vurmalı');
      expect(myWins, inInclusiveRange(2, 9), reason: '$role: dengeli olmalı');
    }
  });

  test('Çevrimiçi dövüş: misafir çevrilmiş ringde dövüşür, iki telefon aynı sonucu ters görür', () {
    for (var seed = 1; seed <= 3; seed++) {
      final (h, g, landed) = debugCombatOnline(_team('H', 7, Colors.red, 'Boks'), _team('G', 7, Colors.blue, 'Boks'), seed: seed);
      expect(g, (h.$2, h.$1));
      expect(landed, greaterThan(0)); // misafir gerçekten vurdu
    }
    // Misafir hiç oynamazsa hiç vuramaz: girdi gerçekten hosta gidiyor.
    final (h, _, landed) = debugCombatOnline(_team('H', 7, Colors.red, 'Boks'), _team('G', 7, Colors.blue, 'Boks'), play: false);
    expect(landed, 0);
    expect(h.$1, greaterThan(h.$2));
  });

  test('Kaçış: BLOK + joystick yana darbeyi boşa çıkarır, karşı vuruş açar', () {
    final a = _team('A', 7, Colors.red, 'Boks'), b = _team('B', 7, Colors.blue, 'Boks');
    final (dodged, counter, hurt) = debugCombatDodge(a, b);
    final (none, _, full) = debugCombatDodge(a, b, dodge: false);
    expect(dodged, isTrue);
    expect(counter, greaterThan(0));
    expect(none, isFalse);
    expect(hurt, lessThan(full));
  });

  test('Joystick yönü vuruşu değiştirir', () {
    for (final role in ['Boks', 'MMA', 'Taekwondo']) {
      final t = _team('A', 7, Colors.red, role);
      for (final b in [0, 1]) {
        expect({for (final aim in [-1.0, 0.0, 1.0]) debugCombatMove(t, b, aim)}.length, greaterThanOrEqualTo(2), reason: '$role $b');
      }
    }
  });

  test('Eski sürümlü rakiple de oynanır', () {
    for (final role in ['Boks', 'MMA', 'Güreş', 'Judo', 'Taekwondo', 'Eskrim']) {
      final (gap, _, same) = debugCombatOldHost(_team('H', 7, Colors.red, role), _team('G', 7, Colors.blue, role));
      expect(gap, lessThan(0.2));
      expect(same, isTrue);
    }
  });

  test('Düşünmeden tuşa abanmak her maçı kazandırmaz', () {
    for (final role in ['Boks', 'MMA', 'Güreş', 'Judo', 'Taekwondo', 'Eskrim']) {
      var wins = 0;
      for (var seed = 0; seed < 40; seed++) {
        final (a, b) = debugCombatMash(_team('A', 7, Colors.red, role), _team('B', 7, Colors.blue, role), seed: seed);
        if (a > b) wins++;
      }
      expect(wins, lessThanOrEqualTo(34), reason: role);
    }
  });
}
