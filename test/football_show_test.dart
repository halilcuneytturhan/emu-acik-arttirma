// Futbolun yayın akışı: çıkış töreni, gol sevinci, tekrar, geçme, efektsiz stat.
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/match/venue3d.dart';
import 'package:emu_acik_artirma/match/view3d.dart';
import 'package:emu_acik_artirma/widgets/joy_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

MatchTeam _team(String n, Color c) => MatchTeam(name: n, color: c, formation: Formation.all.first, items: [
  for (var i = 0; i < 5; i++) Item(id: '$n$i', categoryId: 'x', name: '$n Oyuncu$i', description: '', hint: '', scores: const {'quality': 7, 'attack': 7, 'defense': 7, 'form': 7}),
]);

void main() {
  final a = _team('Sen', Colors.amber), b = _team('Bot', Colors.red);
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    Sfx.disabled = true;
  });

  for (final guest in [false, true]) {
    test('gol: sevinç, tekrar, sonra golü yiyen başlar (${guest ? 'misafir' : 'ev sahibi'})', () {
      final r = debugGoalFlow(a, b, guest: guest);
      expect(r.goals, 1);
      expect(r.run, greaterThan(4), reason: 'golcü koşar');
      expect(r.start, inInclusiveRange(2.0, 2.6));
      expect(r.end, inInclusiveRange(5.0, 6.8));
      expect(r.nearGoal, lessThan(5), reason: 'tekrarda gol görünür');
      expect(r.kickoff, guest ? 0 : 1);
    });
  }

  Future<void> open(WidgetTester t, Size size, {bool two = false}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: FootballMatchScreen(me: a, rival: b, twoPlayer: two)));
  }

  Future<void> run(WidgetTester t, int frames) async {
    for (var i = 0; i < frames; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
  }

  for (final (size, two) in [(const Size(375, 667), false), (const Size(667, 375), false), (const Size(390, 844), true)]) {
    testWidgets('çıkış töreni ve tekrar dokununca geçilir $size iki kişi: $two', (t) async {
      await open(t, size, two: two);
      await run(t, 10);
      expect(find.textContaining('HALISAHA DERBİSİ'), findsOneWidget);
      await t.tapAt(size.center(Offset.zero));
      await run(t, 2);
      expect(find.textContaining('Diziliş'), findsOneWidget); // kadro ekranı
      await t.tapAt(size.center(Offset.zero));
      await run(t, 20);
      expect(find.textContaining('Diziliş'), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());

      FootballMatchScreen.debugGoal = true;
      addTearDown(() => FootballMatchScreen.debugGoal = false);
      await open(t, size, two: two);
      var n = 0;
      while (find.text('TEKRAR').evaluate().isEmpty && n++ < 200) {
        await run(t, 1);
      }
      expect(find.text('TEKRAR'), findsOneWidget);
      await run(t, 5);
      await t.tapAt(size.center(Offset.zero));
      await run(t, 4);
      expect(find.text('TEKRAR'), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    });
  }

  testWidgets('hava durumu ve efektsiz stat çizilir', (t) async {
    addTearDown(() {
      FootballMatchScreen.debugWeather = null;
      JoySettings.effects = true;
    });
    for (final (w, fx) in [(MatchWeather.rain, true), (MatchWeather.snow, true), (MatchWeather.rain, false)]) {
      FootballMatchScreen.debugWeather = w;
      JoySettings.effects = fx;
      await open(t, const Size(390, 844));
      await run(t, 260);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    }
  });

  test('stat çizim süresi (LOG ile yazdırılır)', () {
    double cost(bool fx) {
      JoySettings.effects = fx;
      final rig = CamRig();
      void draw(int i) {
        const size = Size(390, 844);
        final cam = rig.broadcast(size, target: const Offset(26, 30), middle: const Offset(26, 39), span: 38, landSpan: 76);
        final rec = ui.PictureRecorder();
        paintStadium3d(Canvas(rec), size, cam, c0: Colors.amber, c1: Colors.red, time: i / 60, surface: Colors.green, grow: 1.3,
            show: const StadiumShow(names: ['SEN', 'BOT'], score: '1 - 0', clock: "12'"));
        rec.endRecording().dispose();
      }

      for (var i = 0; i < 150; i++) {
        draw(i);
      }
      final w = Stopwatch()..start();
      for (var i = 0; i < 200; i++) {
        draw(i);
      }
      return w.elapsedMicroseconds / 200 / 1000;
    }

    final full = cost(true), lite = cost(false);
    JoySettings.effects = true;
    if (const bool.fromEnvironment('LOG')) debugPrint('tam $full ms, sade $lite ms');
    expect(full, lessThan(25));
  });
}
