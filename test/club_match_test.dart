import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/club_match.dart';
import 'package:emu_acik_artirma/match/club_rosters.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final cats = {
    for (final j in (jsonDecode(File('assets/data/catalog.json').readAsStringSync())['categories'] as List))
      (j as Map<String, dynamic>)['id'] as String: Category.fromJson(j),
  };

  test('Her kulüp ve millî takımın 5 kişilik kadrosu ve forması var', () {
    for (final id in ['football_clubs', 'national_teams']) {
      final c = cats[id]!;
      expect(isClubCategory(c), isTrue);
      expect(debugMissingRosters(c.items), isEmpty, reason: id);
      for (final t in c.items) {
        final s = clubSquad(t)!;
        expect(s.length, 5);
        expect(s.last.role, 'GK');
        expect(s.first.role, 'FW');
      }
    }
  });

  testWidgets('Takım seçimi: 5 takım listelenir, seçince açılır', (t) async {
    final shot = Platform.environment['CLUB_SHOT'];
    if (shot != null) {
      await t.runAsync(() async {
        final inter = FontLoader('Inter');
        for (final w in [700, 800, 900]) {
          inter.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Inter-$w.ttf').readAsBytesSync())));
        }
        await inter.load();
      });
    }
    final c = cats['football_clubs']!;
    MatchTeam team(int off) => MatchTeam(
      name: off == 0 ? 'Sen' : 'Mert',
      color: Colors.amber,
      formation: Formation.all.first,
      arena: true,
      items: [for (var i = 0; i < 5; i++) c.items[off + i]],
    );
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Inter', brightness: Brightness.dark),
        home: RepaintBoundary(
          key: key,
          child: ClubPickScreen(category: c, me: team(0), rival: team(12)),
        ),
      ),
    );
    Future<void> snap(String path) => t.runAsync(() async {
      final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final b = await img.toByteData(format: ui.ImageByteFormat.png);
      File(path).writeAsBytesSync(b!.buffer.asUint8List());
    });
    expect(find.text('Real Madrid'), findsOneWidget);
    if (shot != null) await snap('$shot-pick.png');
    await t.tap(find.text('Liverpool'));
    await t.pump(const Duration(milliseconds: 800));
    await t.pump(const Duration(milliseconds: 800));
    expect(find.text('Mohamed Salah'), findsOneWidget);
    expect(find.text('Maça çık'), findsOneWidget);
    if (shot != null) await snap('$shot-reveal.png');
  });
}
