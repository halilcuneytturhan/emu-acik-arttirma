import 'dart:io';

import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/evaluator.dart';
import 'package:emu_acik_artirma/game/session.dart';
import 'package:emu_acik_artirma/widgets/result_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Kart yalnızca kategori, oyuncular ve kadroları okur.
class _FakeSession extends AuctionSession {
  _FakeSession(this.category, this.seats, this.teams);
  @override
  final Category category;
  @override
  final List<Seat> seats;
  final List<List<Item>> teams;
  @override
  List<Item> picks(int seat) => teams[seat];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  testWidgets('sonuç kartı 4 oyuncuda taşmadan çizilir', (tester) async {
    final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
    final cat = catalog.category('superlig_legends')!;
    final items = cat.items;
    final seats = [
      for (var i = 0; i < 4; i++)
        Seat(name: ['Halil', 'Uzun İsimli Oyuncu', 'Ayşe', 'Bot Can'][i], color: i, isMe: i == 0),
    ];
    final s = _FakeSession(cat, seats, [for (var t = 0; t < 4; t++) items.sublist(t * 5, t * 5 + 5)]);
    final v = Verdict(
      source: JudgeSource.local,
      teams: [
        for (var t = 0; t < 4; t++)
          TeamScore(team: t, criteria: const {}, total: 80.0 - t * 7.3, strength: '', weakness: ''),
      ],
      winners: const [0],
      summary: '',
    );
    await tester.binding.setSurfaceSize(const Size(400, 900));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SingleChildScrollView(
              child: ResultCard(session: s, verdict: v),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Kazanan: Halil'), findsOneWidget);
  });
}
