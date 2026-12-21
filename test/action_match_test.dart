import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/l10n/en_strings.dart';
import 'package:emu_acik_artirma/match/action_match.dart';
import 'package:emu_acik_artirma/match/action_paint.dart';
import 'package:emu_acik_artirma/match/action_sim.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/widgets/game_joystick.dart';
import 'package:emu_acik_artirma/widgets/game_orb.dart';
import 'package:emu_acik_artirma/widgets/game_tutorial.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

MatchTeam _team(String n, int v, Color c) => MatchTeam(
  name: n,
  color: c,
  formation: Formation.all.first,
  arena: true,
  items: [
    for (var i = 0; i < 5; i++) Item(id: '$n$i', categoryId: 'olympic_sports', name: '$n $i', description: '', hint: '', scores: {'thrill': v, 'skill': v, 'fame': v}),
  ],
);

void main() {
  for (final s in ActSport.values) {
    test('${s.title}: biter, puanlar dağılır, güçlü kadro kazanır, oynamayan geride kalır', () {
      var strong = 0, even = 0, idle = 0;
      final total = s.count == 8 ? 39 : 23;
      for (var seed = 0; seed < 10; seed++) {
        final e = debugActionRun(s, _team('A', 7, Colors.red), _team('B', 7, Colors.blue), seed: seed);
        if (const bool.fromEnvironment('LOG')) debugPrint('${s.name} $seed ${e.time.toStringAsFixed(1)} ${e.a}-${e.b} ${e.log}');
        expect(e.a + e.b, total);
        expect(e.time, inInclusiveRange(12, 110), reason: '${s.name} $seed: ${e.log}');
        if (e.a > e.b) even++;
        final g = debugActionRun(s, _team('A', 9, Colors.red), _team('B', 4, Colors.blue), seed: seed);
        if (g.a > g.b) strong++;
        final z = debugActionRun(s, _team('A', 7, Colors.red), _team('B', 7, Colors.blue), seed: seed, drive: false);
        if (z.place == s.count) idle++;
      }
      if (const bool.fromEnvironment('LOG')) debugPrint('${s.name} güçlü $strong eşit $even oynamayan-son $idle');
      expect(strong, greaterThanOrEqualTo(7));
      expect(even, inInclusiveRange(1, 9));
      expect(idle, greaterThanOrEqualTo(8));
    });

    test('${s.title}: çevrimiçi iki telefon aynı sonucu görür', () {
      final (h, g, r) = debugActionOnline(s, _team('H', 7, Colors.red), _team('G', 7, Colors.blue));
      expect(g, h);
      final (h2, g2, r2) = debugActionOnline(s, _team('H', 7, Colors.red), _team('G', 7, Colors.blue), drive: false);
      expect(g2, h2);
      expect(r, greaterThan(r2)); // misafirin tuşları gerçekten hosta gidiyor
    });
  }

  test('Her dalın anlatımı ve İngilizcesi var', () {
    for (final s in ActSport.values) {
      expect(gameHelps, contains(s.name));
      for (final t in [s.title, s.sub, s.how]) {
        expect(enStrings, contains(t));
      }
    }
    expect(gameHelps, contains('pingpong'));
  });

  group('Ekrandaki tuşlarla oynanır', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await AppSettings.init();
      Sfx.disabled = true;
    });
    ActSim simOf(WidgetTester t) => t.widgetList<CustomPaint>(find.byType(CustomPaint)).map((c) => c.painter).whereType<ActionPainter>().first.sim;

    Future<ActSim> open(WidgetTester t, ActSport s) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(home: Material(child: ActionMatchScreen(sport: s, me: _team('A', 7, Colors.red), rival: _team('B', 7, Colors.blue), seed: 4))));
      final sim = simOf(t);
      while (!sim.started) {
        await t.pump(const Duration(milliseconds: 50));
      }
      return sim;
    }

    Future<void> close(WidgetTester t) async {
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    }

    // Yalnız parlayan tuşa basan oyuncu yarışı bitirir: ipuçları doğru.
    for (final s in [ActSport.climb, ActSport.pentathlon, ActSport.triathlon, ActSport.horse]) {
      testWidgets('${s.title}: parlayan tuşa basan bitirir', (t) async {
        final sim = await open(t, s);
        for (var i = 0; i < 1200 && sim.me.finish == null && !sim.over; i++) {
          await t.pump(const Duration(milliseconds: 60));
          final lit = find.byWidgetPredicate((w) => w is GameOrb && w.sweet);
          if (lit.evaluate().isNotEmpty) await t.tap(lit.first, warnIfMissed: false);
        }
        expect(sim.me.finish, isNotNull);
        expect(sim.me.miss, lessThanOrEqualTo(1));
        await close(t);
      });
    }

    testWidgets('Snowboard ve yelken: joystick ekrandaki yöne götürür', (t) async {
      var sim = await open(t, ActSport.snowboard);
      final lat = sim.me.lat;
      var g = await t.startGesture(t.getCenter(find.byType(GameJoystick)));
      await g.moveBy(const Offset(50, 0));
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(sim.me.lat, greaterThan(lat + 0.8));
      await g.up();
      await close(t);
      sim = await open(t, ActSport.sail);
      g = await t.startGesture(t.getCenter(find.byType(GameJoystick)));
      await g.moveBy(const Offset(50, 0));
      final x = sim.me.p.dx;
      for (var i = 0; i < 50; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(sim.me.p.dx, greaterThan(x + 3));
      await g.up();
      await close(t);
    });
  });
}
