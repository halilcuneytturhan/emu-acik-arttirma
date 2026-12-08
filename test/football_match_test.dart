import 'dart:io';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Item _p(String n, int a, int d) => Item(
    id: n, categoryId: 'x', name: n, description: '', hint: '', scores: {'quality': 7, 'attack': a, 'defense': d, 'form': 7});

void main() {
  testWidgets('Maç ekranı çalışır ve 60 sn sonra biter', (t) async {
    if (Platform.environment['MATCH_SHOT'] != null) {
      await t.runAsync(() async {
        final l = FontLoader('Roboto');
        for (final w in ['Bold', 'Black', 'BlackItalic', 'Medium']) {
          final f = File('/tmp/claude-0/s/971260825987/scratchpad/flutter/bin/cache/artifacts/material_fonts/Roboto-$w.ttf');
          l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        }
        await l.load();
        final ic = FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(
              File('/tmp/claude-0/s/971260825987/scratchpad/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync())));
        await ic.load();
      });
    }
    await t.binding.setSurfaceSize(const Size(390, 844));
    final f = Formation.all.first;
    final me = MatchTeam(name: 'Sen', color: Colors.amber, formation: f, items: [
      _p('Arda Güler', 9, 3), _p('Hakan Çalhanoğlu', 7, 6), _p('Kenan Yıldız', 8, 3), _p('Merih Demiral', 4, 9), _p('Uğurcan Çakır', 2, 8)
    ]);
    final rival = MatchTeam(name: 'Bot', color: Colors.redAccent, formation: f, items: [
      _p('Icardi', 9, 2), _p('Torreira', 5, 8), _p('Zaha', 8, 3), _p('Skriniar', 3, 9), _p('Ederson', 2, 9)
    ]);
    final key = GlobalKey();
    await t.pumpWidget(MaterialApp(theme: ThemeData(fontFamily: 'Roboto'), home: RepaintBoundary(key: key, child: FootballMatchScreen(me: me, rival: rival))));
    for (var i = 0; i < 160; i++) {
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
    for (var i = 0; i < 2600; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    expect(find.text('MAÇ SONU'), findsOneWidget);
  });
}
