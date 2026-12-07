// flutter test tool/shots/modes_test.dart --update-goldens [--dart-define=CREATOR=true]
import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/creator/creator_layout.dart';
import 'package:emu_acik_artirma/modes/rank_screen.dart';
import 'package:emu_acik_artirma/modes/solo_modes_screen.dart';
import 'package:emu_acik_artirma/modes/versus_screen.dart';
import 'package:emu_acik_artirma/core/history.dart';
import 'package:emu_acik_artirma/screens/rules_screen.dart';
import 'package:emu_acik_artirma/screens/stats_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _creator = bool.fromEnvironment('CREATOR');

Future<void> _fonts() async {
  final l = FontLoader('Inter');
  for (final w in [400, 500, 600, 700, 800, 900]) {
    final f = File('assets/fonts/Inter-$w.ttf');
    if (f.existsSync()) l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  }
  await l.load();
}

Future<void> _shot(WidgetTester t, Widget home, String name, Future<void> Function()? act) async {
  t.view.physicalSize = const Size(390 * 2, 844 * 2);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    builder: (c, ch) => CreatorLayout(child: ch!),
    theme: buildTheme().copyWith(textTheme: buildTheme().textTheme.apply(fontFamily: 'Inter')),
    home: home,
  ));
  await t.pump(const Duration(milliseconds: 100));
  if (act != null) await act();
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await t.pump(const Duration(milliseconds: 600));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/mode_$name${_creator ? '_cekim' : ''}.png'));
}

void main() {
  late Catalog catalog;
  setUp(() async {
    await _fontsOnce;
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    Sfx.disabled = true;
    CreatorMode.useCamera = false;
    CreatorMode.instance.on = _creator;
    catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  });

  testWidgets('menu', (t) async {
    await t.runAsync(_fonts);
    await _shot(t, VersusSetupScreen(catalog: catalog), 'menu', null);
  });
  testWidgets('rank', (t) async {
    await t.runAsync(_fonts);
    final cat = catalog.category('superlig_best')!;
    await _shot(t, RankScreen(category: cat, seed: 3), 'rank', () async {
      for (final r in [3, 1, 7, 9]) {
        await t.tap(find.text('$r').first, warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 400));
      }
    });
  });
  testWidgets('home', (t) async {
    await t.runAsync(_fonts);
    await _shot(t, Builder(builder: (c) => const SizedBox()), 'unused', null);
  }, skip: true);
  testWidgets('champ', (t) async {
    await t.runAsync(_fonts);
    await _shot(t, VersusScreen(catalog: catalog, pool: versusPool(catalog, 'Futbol ve Spor'), size: 32, title: 'Futbol ve Spor', seed: 4), 'champ', () async {
      for (var i = 0; i < 31; i++) {
        await t.tap(find.byType(AspectRatio).first, warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 400));
      }
    });
  });
  testWidgets('share', (t) async {
    await t.runAsync(_fonts);
    final cat = catalog.category('superlig_best')!;
    await _shot(t, RankScreen(category: cat, seed: 3), 'share', () async {
      for (var r = 1; r <= 10; r++) {
        await t.tap(find.text('$r').first, warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 400));
      }
      await t.tap(find.text('PAYLAŞ').first);
      await t.pump(const Duration(milliseconds: 500));
    });
  });
  testWidgets('rules', (t) async {
    await t.runAsync(_fonts);
    await _shot(t, const RulesScreen(playerCount: 3), 'rules', null);
  });
  testWidgets('stats', (t) async {
    await t.runAsync(_fonts);
    final cats = catalog.categories;
    for (var i = 0; i < 9; i++) {
      await MatchHistory.add(MatchRecord(
        at: DateTime(2026, 12, 7 - i),
        categoryId: cats[i % 4].id,
        categoryTitle: cats[i % 4].title,
        kind: i.isEven ? 'bots' : 'online',
        players: 3,
        winners: const ['Ben'],
        myResult: i % 3 == 0 ? 'loss' : 'win',
      ));
    }
    await _shot(t, const StatsScreen(), 'stats', null);
  });
  testWidgets('versus', (t) async {
    await t.runAsync(_fonts);
    await _shot(t, VersusScreen(catalog: catalog, pool: versusPool(catalog, 'Futbol ve Spor'), size: 64, title: 'Futbol ve Spor', seed: 4), 'versus', null);
  });
}

final _fontsOnce = Future<void>.value();
