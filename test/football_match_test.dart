import 'dart:io';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/match/kit.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Item _p(String n, int a, int d) => Item(
  id: n,
  categoryId: 'x',
  name: n,
  description: '',
  hint: '',
  scores: {'quality': 7, 'attack': a, 'defense': d, 'form': 7},
);

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
  });

  testWidgets('Maç ekranı çalışır, top sendeyken ÇALIM çıkar ve maç biter', (t) async {
    if (Platform.environment['MATCH_SHOT'] != null) {
      await t.runAsync(() async {
        final l = FontLoader('Roboto');
        for (final w in ['Bold', 'Black', 'BlackItalic', 'Medium']) {
          final f = File(
            '/tmp/claude-0/s/971260825987/scratchpad/flutter/bin/cache/artifacts/material_fonts/Roboto-$w.ttf',
          );
          l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        }
        await l.load();
        final inter = FontLoader('Inter');
        for (final w in [700, 800, 900]) {
          inter.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Inter-$w.ttf').readAsBytesSync())));
        }
        await inter.load();
        final ic = FontLoader('MaterialIcons')
          ..addFont(
            Future.value(
              ByteData.sublistView(
                File(
                  '/tmp/claude-0/s/971260825987/scratchpad/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
                ).readAsBytesSync(),
              ),
            ),
          );
        await ic.load();
      });
    }
    Sfx.disabled = true;
    await t.binding.setSurfaceSize(const Size(390, 844));
    final f = Formation.all.first;
    final me = MatchTeam(
      name: 'Sen',
      color: Colors.amber,
      formation: f,
      kit: const Kit(
        primary: Color(0xFF1F4FD1),
        secondary: Color(0xFFF4F4F6),
        pattern: KitPattern.stripes,
        number: Color(0xFFE6B53A),
      ),
      items: [
        _p('Victor Osimhen', 9, 3),
        _p('Ronaldinho', 9, 4),
        _p('Erling Haaland', 9, 3),
        _p('Virgil van Dijk', 4, 9),
        _p('Rüştü Reçber', 2, 8),
      ],
    );
    final rival = MatchTeam(
      name: 'Bot',
      color: Colors.redAccent,
      formation: f,
      items: [
        _p('Mohamed Salah', 9, 2),
        _p('Lucas Torreira', 5, 8),
        _p('Kevin De Bruyne', 8, 3),
        _p('Zinedine Zidane', 3, 9),
        _p('Ederson', 2, 9),
      ],
    );
    final key = GlobalKey();
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Roboto'),
        home: RepaintBoundary(
          key: key,
          child: FootballMatchScreen(me: me, rival: rival),
        ),
      ),
    );
    Future<void> snap(String path) async {
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    final shotDir = Platform.environment['MATCH_SHOT'];
    if (shotDir != null) await snap(shotDir.replaceAll('.png', '_intro.png'));
    for (var i = 0; i < 130; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    final shot = Platform.environment['MATCH_SHOT'];
    if (shot != null) {
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File(shot).writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }
    final seen = <String>{};
    var snapped = false;
    // Berabere biten maç uzatmaya ve penaltılara gider (skor rastgele), bu yüzden
    // sabit süre değil, bitiş ekranı beklenir. Üst sınır: 10 oyun dakikası.
    final end = find.text('MAÇ SONU');
    for (var i = 0; i < 18000 && end.evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 33));
      if (i % 5 == 0) {
        for (final s in ['TAÇ', 'KORNER', 'AUT ATIŞI', 'FAUL', 'ÇALIM']) {
          if (find.text(s).evaluate().isNotEmpty) {
            seen.add(s);
            if (!snapped && shotDir != null) {
              snapped = true;
              await snap(shotDir.replaceAll('.png', '_setpiece.png'));
            }
          }
        }
      }
    }
    // ignore: avoid_print
    print('Duran toplar: $seen');
    expect(end, findsOneWidget);
    expect(seen, contains('ÇALIM'));
  });

  test('Taç, aut atışı ve korner doğru takıma verilir', () {
    final f = Formation.all.first;
    final a = MatchTeam(name: 'A', color: Colors.amber, formation: f, items: List.filled(5, null));
    final b = MatchTeam(name: 'B', color: Colors.red, formation: f, items: List.filled(5, null));
    expect(debugOutOfBounds(a, b), ['throw:1', 'goalkick:1', 'corner:0']);
  });
  test('dokunarak yalnızca kendi oyuncunu seçersin', () {
    final f = Formation.all.first;
    final a = MatchTeam(name: 'A', color: Colors.amber, formation: f, items: List.filled(5, null));
    final b = MatchTeam(name: 'B', color: Colors.red, formation: f, items: List.filled(5, null));
    expect(debugPick(a, b), ['false', 'true', 'true']);
  });
  test('kaleciye geri pas: kaleci alır, kontrol ona geçer, pas atar', () {
    final f = Formation.all.first;
    final a = MatchTeam(name: 'A', color: Colors.amber, formation: f, items: List.filled(5, null));
    final b = MatchTeam(name: 'B', color: Colors.red, formation: f, items: List.filled(5, null));
    expect(debugBackPass(a, b), ['true', 'true', 'true', 'true', 'true']);
  });
}
