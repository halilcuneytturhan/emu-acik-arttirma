import 'dart:io';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/arena/arena_duel.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Category _cat(String arena) => Category(
  id: 'x',
  title: 'En Güçlü Hayvanlar',
  group: 'Hayvanlar',
  arena: arena,
  goal: '',
  criteria: [
    Criterion(key: 'power', label: 'Güç', weight: 0.4, description: ''),
    Criterion(key: 'speed', label: 'Hız', weight: 0.3, description: ''),
    Criterion(key: 'endurance', label: 'Day', weight: 0.3, description: ''),
  ],
  primary: 'power',
  assumptions: '',
  ruleVersion: 1,
  dataVersion: '1',
  items: const [],
);

Item _it(String n, int v) =>
    Item(id: n, categoryId: 'x', name: n, description: '', hint: '', scores: {'power': v, 'speed': v, 'endurance': v});

MatchTeam _team(String n, int v, Color c) => MatchTeam(
  name: n,
  color: c,
  formation: Formation.all.first,
  arena: true,
  items: [for (var i = 0; i < 3; i++) _it('$n $i', v)],
);

MatchTeam _real(List<String> imgs, String n, Color c) => MatchTeam(
  name: n,
  color: c,
  formation: Formation.all.first,
  arena: true,
  items: [
    for (final i in imgs)
      Item(
        id: i,
        categoryId: 'x',
        name: i.replaceAll('_', ' '),
        description: '',
        hint: '',
        scores: const {'power': 8, 'speed': 6, 'endurance': 7},
        image: File('assets/items/$i.jpg').existsSync()
            ? ImageCredit(asset: 'assets/items/$i.jpg', source: '', author: '', license: '', attribution: '')
            : null,
      ),
  ],
);

void main() {
  test('Oynamayan oyuncu kaybeder, iyi zamanlayan kazanır', () {
    final c = _cat('wild');
    final a = _team('A', 6, Colors.amber), b = _team('B', 6, Colors.red);
    final (x1, y1) = debugArenaRun(c, a, b, play: false);
    expect(y1, greaterThan(x1));
    final (x2, y2) = debugArenaRun(c, a, b, play: true);
    expect(x2, greaterThan(y2));
  });

  testWidgets('Arena ekranı açılır ve tuşlar çalışır', (t) async {
    Sfx.disabled = true;
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(AppSettings.init);
    final shot = Platform.environment['ARENA_SHOT'];
    if (shot != null) {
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
          child: ArenaDuelScreen(
            category: _cat(Platform.environment['ARENA'] ?? 'wild'),
            me: _real(['afrika_fili', 'aslan', 'kutup_ayisi'], 'Sen', Colors.amber),
            rival: _real(['goril', 'kaplan', 'gergedan'], 'Mert', Colors.blue),
          ),
        ),
      ),
    );
    for (var i = 0; i < 150; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    await t.tap(find.text('SALDIR'));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    if (shot != null) {
      for (final e in find.byType(Image).evaluate()) {
        await t.runAsync(() => precacheImage((e.widget as Image).image, e));
      }
      await t.pump(const Duration(milliseconds: 16));
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final b = await img.toByteData(format: ui.ImageByteFormat.png);
        File(shot).writeAsBytesSync(b!.buffer.asUint8List());
      });
    }
    await t.pumpWidget(const SizedBox());
  });
}
