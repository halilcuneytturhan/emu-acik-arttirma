// Futbolda yarı sonlarında ek süre: hakem süren atağı kesmez, atak bitince düdüğü çalar.
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MatchTeam _team(String n, Color c) => MatchTeam(name: n, color: c, formation: Formation.all.first, items: List.filled(5, null));

void main() {
  final a = _team('A', Colors.amber), b = _team('B', Colors.red);

  for (final (half, minute) in [(1, 45), (2, 90), (3, 105), (4, 120)]) {
    test("$minute. dakikada ek süre verilir ve süren atak beklenir", () {
      final idle = debugAdded(a, b, attack: false, half: half, goals: 3);
      expect(idle.shown, 3);
      expect(idle.clock, "$minute+3'");
      expect(idle.played, closeTo(3, 0.2), reason: 'atak yoksa süre dolunca biter');

      final cut = debugAdded(a, b, attack: true, half: half, goals: 3, lose: 7);
      expect(cut.played, closeTo(7, 0.2), reason: 'atak bitince hemen düdük');
      expect(cut.clock, startsWith('$minute+'));

      final hold = debugAdded(a, b, attack: true, half: half, goals: 3);
      expect(hold.played, closeTo(15, 0.3), reason: 'top saklayarak maç sonsuza uzamaz');
    });
  }

  test('ek süre 1 ile 6 dakika arasında', () {
    expect(debugAdded(a, b, attack: false).shown, 1);
    expect(debugAdded(a, b, attack: false, goals: 20).shown, 6);
  });

  test('diğer dallarda ek süre yok', () {
    for (final p in PitchStyle.values.where((p) => p != PitchStyle.grass)) {
      final r = debugAdded(a, b, attack: true, pitch: p);
      expect(r.shown, 0);
      expect(r.over, isTrue);
      expect(r.played, lessThan(0.1));
    }
  });
}
