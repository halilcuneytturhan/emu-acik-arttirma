// Garaj kategorilerinde yarış gerçekten başlar: sonuç ekranındaki tuştan piste
// kadar bütün yol, her araç ve her parkur; joystick'e dokunmayana yol gösterilir.
import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/game/local_session.dart';
import 'package:emu_acik_artirma/match/emu_match.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/match/game_ticker.dart';
import 'package:emu_acik_artirma/match/motor_match.dart';
import 'package:emu_acik_artirma/screens/result_screen.dart';
import 'package:emu_acik_artirma/widgets/game_joystick.dart';
import 'package:emu_acik_artirma/widgets/game_orb.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  const ids = ['dream_garage', 'classic_cars', 'all_terrain', 'motorsport_stars'];

  MatchTeam team(Category c, int from) => MatchTeam(
    name: 'T$from',
    color: from.isEven ? Colors.red : Colors.amber,
    formation: Formation.diamond,
    arena: true,
    items: [for (var k = 0; k < 5; k++) c.items[(from + k) % c.items.length]],
  ).withLead(c.items[from % c.items.length]);

  Future<void> run(WidgetTester t, double s) async {
    for (var i = 0; i < s * 20; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> setUpView(WidgetTester t, [Size size = const Size(390, 844)]) async {
    SharedPreferences.setMockInitialValues({'lang': 'tr'});
    await AppSettings.init();
    Sfx.disabled = true;
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  for (final id in ids) {
    test('$id: her araç her parkurda kalkar', () {
      final c = catalog.category(id)!;
      for (var i = 0; i < c.items.length; i++) {
        for (var l = 0; l < 4; l++) {
          for (final duel in [true, false]) {
            final (mine, theirs) = debugMotorStart(team(c, i), team(c, i + 5), layout: l, duel: duel);
            expect(mine, greaterThan(60), reason: '${c.items[i].name} parkur $l');
            expect(theirs, greaterThan(60), reason: '${c.items[i].name} rakibi, parkur $l');
          }
        }
      }
    });
  }

  Future<LocalSession> finished(String id, int players) async {
    final s = LocalSession.start(
      catalog: catalog,
      category: catalog.category(id)!,
      players: [for (var i = 0; i < players; i++) LocalPlayer(name: 'O$i')],
      mystery: false,
    );
    for (var i = 0; i < 9000 && !s.finished; i++) {
      if (s.needsHandoff) s.confirmHandoff();
      final t = s.turn;
      if (!s.canAct || t == null) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
        continue;
      }
      if (s.highBidder != t && s.price + 1 <= s.maxBid(t)) {
        await s.bid(s.price + 1);
      } else {
        await s.pass();
      }
    }
    expect(s.finished, isTrue);
    return s;
  }

  for (final (n, size) in [(2, const Size(390, 844)), (2, const Size(844, 390)), (4, const Size(390, 844))]) {
    testWidgets('Rüya Garajı $n kişi ${size.width.toInt()}: sonuç ekranından piste çıkılır', (t) async {
      await setUpView(t, size);
      final s = await t.runAsync(() => finished('dream_garage', n));
      await t.pumpWidget(MaterialApp(home: ResultScreen(session: s!, isLocal: true)));
      await run(t, 3);
      final go = find.text(n == 2 ? 'Piste çık' : 'Turnuvayı oyna').first;
      await t.ensureVisible(go);
      await t.tap(go);
      await run(t, 1);
      for (var step = 0; step < 8 && find.byType(MotorMatchScreen).evaluate().isEmpty; step++) {
        final names = [for (final x in s.picks(0)) RegExp.escape(x.name)];
        for (final l in ['ANLADIM, BAŞLA', 'Maça çık', 'Turnuvaya başla', 'Maçı oyna', 'Sonucu gör', ...names]) {
          final f = find.textContaining(RegExp(l)).hitTestable();
          if (f.evaluate().isEmpty) continue;
          await t.tap(f.first);
          break;
        }
        await run(t, 4);
      }
      expect(find.byType(MotorMatchScreen), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await run(t, 3);
    });
  }

  for (final (n, size) in [(2, const Size(390, 844)), (4, const Size(390, 844)), (2, const Size(320, 568)), (2, const Size(844, 390))]) {
    testWidgets('EMU Karakterleri $n kişi ${size.width.toInt()}: sonuç ekranından adaya çıkılır', (t) async {
      await setUpView(t, size);
      final s = await t.runAsync(() => finished('emu_characters', n));
      await t.pumpWidget(MaterialApp(home: ResultScreen(session: s!, isLocal: true)));
      await run(t, 3);
      final go = find.text(n == 2 ? 'Adaya çık' : 'Turnuvayı oyna').first;
      await t.ensureVisible(go);
      await t.tap(go);
      await run(t, 1);
      for (var step = 0; step < 8 && find.byType(EmuMatchScreen).evaluate().isEmpty; step++) {
        final names = [for (final x in s.picks(0)) RegExp.escape(x.name)];
        for (final l in ['ANLADIM, BAŞLA', 'Maça çık', 'Turnuvaya başla', 'Maçı oyna', 'Sonucu gör', ...names]) {
          final f = find.textContaining(RegExp(l)).hitTestable();
          if (f.evaluate().isEmpty) continue;
          await t.tap(f.first);
          break;
        }
        await run(t, 4);
      }
      expect(find.byType(EmuMatchScreen), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await run(t, 3);
    });
  }

  testWidgets('joystick\'e dokunulmazsa ne yapılacağı yazar, itilince kaybolur', (t) async {
    await setUpView(t);
    final c = catalog.category('dream_garage')!;
    await t.pumpWidget(MaterialApp(home: MotorMatchScreen(me: team(c, 0), rival: team(c, 5), layout: 0)));
    final hint = find.text('JOYSTICK\'İ İLERİ İT');
    await run(t, 3);
    expect(hint, findsNothing, reason: 'geri sayımda yok');
    await run(t, 3);
    expect(hint, findsOneWidget);
    final g = await t.startGesture(t.getCenter(find.byType(GameJoystick)));
    await g.moveBy(const Offset(0, -50));
    await run(t, 1);
    expect(hint, findsNothing);
    await g.up();
    await t.pumpWidget(const SizedBox());
    await run(t, 3);
  });

  testWidgets('duran araba NİTRO ile kalkar', (t) async {
    await setUpView(t);
    final c = catalog.category('dream_garage')!;
    await t.pumpWidget(MaterialApp(home: MotorMatchScreen(me: team(c, 0), rival: team(c, 5), layout: 0)));
    await run(t, 6);
    expect(find.text('JOYSTICK\'İ İLERİ İT'), findsOneWidget);
    final g = await t.startGesture(t.getCenter(find.byType(GameOrb).first));
    await run(t, 0.5);
    expect(find.text('JOYSTICK\'İ İLERİ İT'), findsNothing, reason: 'araba yürüyor');
    await g.up();
    await t.pumpWidget(const SizedBox());
    await run(t, 3);
  });

  testWidgets('bir karedeki hata oyunu dondurmaz', (t) async {
    var n = 0;
    final ticker = GameTicker((_) {
      if (++n == 1) throw StateError('tek kare');
    })..start();
    await t.pump(const Duration(milliseconds: 50));
    expect(t.takeException(), isStateError);
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 50));
    ticker.dispose();
    expect(n, greaterThan(1));
  });
}
