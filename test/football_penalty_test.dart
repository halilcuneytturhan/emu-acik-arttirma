import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/match/match_pause.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Berabere maç uzatmaya, sonra penaltılara gider ve kazanan çıkar', () {
    final f = Formation.all.first;
    final a = MatchTeam(name: 'A', color: Colors.amber, formation: f, items: List.filled(5, null));
    final b = MatchTeam(name: 'B', color: Colors.red, formation: f, items: List.filled(5, null));
    final (extra, pens, pg, res) = debugDrawToPenalties(a, b);
    expect(extra, isTrue);
    expect(pens, isTrue);
    expect(pg[0] != pg[1], isTrue);
    expect(res.$1 != res.$2, isTrue);
  });

  test('Penaltıyı oyuncu atar: joystick yönü atışın yönü olur, kaleciyi de oyuncu yönetir', () {
    final f = Formation.all.first;
    final a = MatchTeam(name: 'A', color: Colors.amber, formation: f, items: List.filled(5, null));
    final b = MatchTeam(name: 'B', color: Colors.red, formation: f, items: List.filled(5, null));
    final (mine, dives, done) = debugHumanPenalties(a, b);
    expect(done, isTrue);
    expect(mine, isNotEmpty);
    expect(mine.every((d) => d == -1), isTrue, reason: 'sola nişan alındı');
    expect(dives.every((d) => d == -1), isTrue, reason: 'kaleci sola atladı');
  });

  testWidgets('Maç sonu ekranında duraklat tuşu gizlenir, rövanşta geri gelir', (t) async {
    final over = ValueNotifier(false);
    await t.pumpWidget(MaterialApp(
      home: PausableMatch(
        child: ValueListenableBuilder(
          valueListenable: over,
          builder: (_, v, _) => Stack(children: [if (v) const HidePause(child: SizedBox.expand())]),
        ),
      ),
    ));
    final pause = find.byWidgetPredicate((w) => w is SizedBox && w.width == 40 && w.height == 40);
    expect(pause, findsOneWidget);
    over.value = true;
    await t.pump();
    await t.pump();
    expect(pause, findsNothing);
    over.value = false;
    await t.pump();
    await t.pump();
    expect(pause, findsOneWidget);
  });
}
