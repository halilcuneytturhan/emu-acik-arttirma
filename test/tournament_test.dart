import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/match/tournament_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Item _p(String n, int v) => Item(
  id: n,
  categoryId: 'x',
  name: n,
  description: '',
  hint: '',
  scores: {'quality': v, 'attack': v, 'defense': v, 'form': v},
);

MatchTeam _team(String name, int v, Color c) => MatchTeam(
  name: name,
  color: c,
  formation: Formation.all.first,
  items: [for (var i = 0; i < 5; i++) _p('$name$i', v)],
);

void main() {
  test('3 kişi: sen + rakip, kazanan üçüncüyle final', () {
    final f = buildBracket([2, 0, 1]);
    expect(f.length, 2);
    expect([f[0].a, f[0].b], [2, 0]);
    expect([f[1].a, f[1].b], [null, 1]);
  });

  test('4 kişi: iki yarı final + final', () {
    final f = buildBracket([1, 0, 2, 3]);
    expect([f[0].a, f[0].b], [1, 0]);
    expect([f[1].a, f[1].b], [2, 3]);
    expect([f[2].a, f[2].b], [null, null]);
  });

  test('Güçlü kadro daha sık kazanır, penaltı berabere bitmez', () {
    final r = Random(1);
    final strong = _team('G', 9, Colors.amber), weak = _team('Z', 3, Colors.red);
    var wins = 0, losses = 0;
    for (var i = 0; i < 400; i++) {
      final (a, b) = simulateMatch(strong, weak, r);
      if (a > b) wins++;
      if (a < b) losses++;
      final (pa, pb) = penalties(strong, weak, r);
      expect(pa == pb, isFalse);
    }
    expect(wins, greaterThan(losses * 3));
  });

  testWidgets('Turnuva ekranı açılır', (t) async {
    final shot = Platform.environment['TOUR_SHOT'];
    if (shot != null || Platform.environment['DRAW_SHOT'] != null) {
      await t.runAsync(() async {
        final inter = FontLoader('Inter');
        for (final w in [700, 800, 900]) {
          inter.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Inter-$w.ttf').readAsBytesSync())));
        }
        await inter.load();
      });
    }
    await t.binding.setSurfaceSize(const Size(390, 844));
    final key = GlobalKey();
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Inter', brightness: Brightness.dark),
        home: RepaintBoundary(
          key: key,
          child: TournamentScreen(
            teams: [
              _team('Sen', 7, Colors.amber),
              _team('Ayşe', 6, Colors.red),
              _team('Mert', 8, Colors.blue),
              _team('Deniz', 5, Colors.green),
            ],
            human: 0,
            order: const [0, 1, 2, 3],
          ),
        ),
      ),
    );
    // Kura: kutular döner, durur, VS çıkar.
    expect(find.text('KURA'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(seconds: 4));
    expect(find.byType(PixelVs), findsNWidgets(2));
    final draw = Platform.environment['DRAW_SHOT'];
    if (draw != null) {
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final b = await img.toByteData(format: ui.ImageByteFormat.png);
        File(draw).writeAsBytesSync(b!.buffer.asUint8List());
      });
    }
    await t.tap(find.text('Turnuvaya başla'));
    await t.pump();
    expect(find.text('YARI FİNAL 1'), findsOneWidget);
    expect(find.text('Yarı final 1 · Maçı oyna'), findsOneWidget);
    if (shot != null) {
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final b = await img.toByteData(format: ui.ImageByteFormat.png);
        File(shot).writeAsBytesSync(b!.buffer.asUint8List());
      });
    }
  });
}
