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
        image: File('assets/items/$i.webp').existsSync()
            ? ImageCredit(asset: 'assets/items/$i.webp', source: '', author: '', license: '', attribution: '')
            : null,
      ),
  ],
);

void main() {
  test('5 round oynanır; oynamayan kaybeder, güçlü kadro çoğunlukla kazanır', () {
    final c = _cat('wild');
    MatchTeam five(String n, int v) => MatchTeam(
      name: n,
      color: Colors.amber,
      formation: Formation.all.first,
      arena: true,
      items: [for (var i = 0; i < 5; i++) _it('$n $i', v)],
    );
    final (x1, y1) = debugArenaRun(c, five('A', 6), five('B', 6), play: false);
    expect(x1 + y1, 5);
    expect(y1, greaterThan(x1));
    var strongWins = 0;
    for (var s = 0; s < 20; s++) {
      final (x, y) = debugArenaRun(c, five('G', 9), five('Z', 4), play: true, seed: s);
      if (x > y) strongWins++;
    }
    expect(strongWins, greaterThanOrEqualTo(18));
    var weakWins = 0;
    for (var s = 0; s < 20; s++) {
      final (x, y) = debugArenaRun(c, five('Z', 4), five('G', 9), play: true, seed: s);
      if (x > y) weakWins++;
    }
    expect(weakWins, lessThanOrEqualTo(3));
  });

  test('Uyum (kimya): farklı türlerden kadro, tek türden kadrodan güçlü', () {
    final c = _cat('wild');
    MatchTeam squad(List<String> roles) => MatchTeam(
      name: 'T',
      color: Colors.amber,
      formation: Formation.all.first,
      arena: true,
      items: [
        for (var i = 0; i < 5; i++)
          Item(
            id: 'x$i',
            categoryId: 'x',
            name: 'x$i',
            description: '',
            hint: '',
            role: roles[i],
            scores: {'power': 6 + i % 3, 'speed': 8 - i % 3, 'endurance': 6},
          ),
      ],
    );
    final mixed = squad(['Kara', 'Su', 'Hava', 'Deniz', 'Zehir']);
    final same = squad(['Kara', 'Kara', 'Kara', 'Kara', 'Kara']);
    final s = ArenaSim(c, mixed, same);
    expect(s.chem(0), greaterThan(s.chem(1)));
  });

  testWidgets('Arena ekranı açılır ve tuşlar çalışır', (t) async {
    Sfx.disabled = true;
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(AppSettings.init);
    final shot = Platform.environment['ARENA_SHOT'];
    if (shot != null || Platform.environment['PICK_SHOT'] != null) {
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
            me: _real(['afrika_fili', 'aslan', 'kutup_ayisi', 'kartal', 'anakonda'], 'Sen', Colors.amber),
            rival: _real(['goril', 'kaplan', 'gergedan', 'kurt', 'bizon'], 'Mert', Colors.blue),
          ),
        ),
      ),
    );
    for (var i = 0; i < 150; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Bu round kimi gönderiyorsun?'), findsOneWidget);
    if (Platform.environment['PICK_SHOT'] != null) {
      for (final e in find.byType(Image).evaluate()) {
        await t.runAsync(() => precacheImage((e.widget as Image).image, e));
      }
      await t.pump(const Duration(milliseconds: 16));
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final b = await img.toByteData(format: ui.ImageByteFormat.png);
        File(Platform.environment['PICK_SHOT']!).writeAsBytesSync(b!.buffer.asUint8List());
      });
    }
    await t.tap(find.text('aslan'));
    for (var i = 0; i < 110; i++) {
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
