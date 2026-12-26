// Aynı motoru kullanan dört dal (futbol, buz hokeyi, hentbol, su topu) kendi
// kurallarıyla oynanır; penaltıda top kimsenin elinde takılı kalmaz.
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/match/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MatchTeam _team(String n, Color c) => MatchTeam(name: n, color: c, formation: Formation.all.first, items: List.filled(5, null));

void main() {
  final a = _team('A', Colors.amber), b = _team('B', Colors.red);

  for (final p in PitchStyle.values) {
    for (final keeper in [0, 1]) {
      test('penaltı ${p.name}: top kaleci $keeper elinde takılı kalmaz', () {
        final r = debugPenaltyBall(a, b, p, team: keeper);
        expect(r.owned, isFalse);
        expect(r.off, lessThan(0.01));
        expect(r.shooterHolds, p.byHand ? isTrue : isNull);
        expect(r.extra, p != PitchStyle.water, reason: 'su topunda uzatma yok');
      });
    }

    test('kurallar ${p.name}', () {
      final r = debugRules(a, b, p);
      expect(r.periods, p.periods);
      expect(r.loose, lessThan(8), reason: 'top ortada kalmaz');
      expect(r.goals, greaterThan(0.3));
      switch (p) {
        case PitchStyle.ice:
          expect(r.pieces.difference({'free'}), isEmpty, reason: 'taç, korner, aut yok');
          expect(r.extraGoals, lessThanOrEqualTo(1), reason: 'altın gol');
        case PitchStyle.court:
          expect(r.inArea, isFalse, reason: 'kale alanına yalnız kaleci girer');
        case PitchStyle.water:
          expect(r.minute, lessThanOrEqualTo(32));
        case PitchStyle.grass:
          break;
      }
    });
  }

  test('rakip rengi seninkine benziyorsa değişir', () {
    final r = distinctRival(_team('A', const Color(0xFF1F4FD1)), _team('B', const Color(0xFF2456D6)));
    expect(kitColorsClash(r.color, const Color(0xFF1F4FD1)), isFalse);
    expect(distinctRival(a, b), same(b));
  });
}
