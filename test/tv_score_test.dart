// Yayın grafikleri: dar telefonda taşma yok; TV_SHOT klasörü verilirse gerçek yazıyla görüntü yazar.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/basketball_match.dart';
import 'package:emu_acik_artirma/match/combat_match.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/match/athletics_match.dart';
import 'package:emu_acik_artirma/match/motor_match.dart';
import 'package:emu_acik_artirma/match/swimming_match.dart';
import 'package:emu_acik_artirma/match/tennis_match.dart';
import 'package:emu_acik_artirma/match/tv_score.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

MatchTeam _team(String n, Color c) => MatchTeam(name: n, color: c, formation: Formation.all.first, items: [
  for (var i = 0; i < 5; i++) Item(id: '$n$i', categoryId: 'x', name: ['Arda Yılmaz', 'Can Demir', 'Efe Kaya', 'Mert Aslan', 'Ozan Tunç'][i], description: '', hint: '', scores: const {'quality': 7, 'attack': 7, 'defense': 7, 'form': 7}),
]);

void main() {
  final a = _team('Yıldızlar', const Color(0xFFFFB300)), b = _team('Kartal Spor', const Color(0xFF1E5BD8)), dir = Platform.environment['TV_SHOT'];
  final key = GlobalKey();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    Sfx.disabled = true;
    for (final f in ['Inter', 'Baloo2']) {
      final l = FontLoader(f);
      for (final w in f == 'Inter' ? [500, 600, 700, 800, 900] : [600, 700, 800]) {
        l.addFont(rootBundle.load('assets/fonts/$f-$w.ttf'));
      }
      await l.load();
    }
  });

  Future<void> shot(WidgetTester t, String name) async {
    if (dir == null) return;
    await t.runAsync(() async {
      final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
      File('$dir/$name.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }

  Future<void> show(WidgetTester t, Size size, Widget w) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(debugShowCheckedModeBanner: false, home: w)));
  }

  for (final size in const [Size(320, 568), Size(390, 1240)]) {
    testWidgets('grafikler ${size.width.toInt()} genişlikte taşmaz', (t) async {
      final long = _team('Çok Uzun İsimli Mahalle Takımı', const Color(0xFF101010));
      await show(
        t,
        size,
        Material(
          color: const Color(0xFF3E8E41),
          child: SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: 12),
                TvScore(me: a, rival: b, a: '2', b: '1', clock: "67'", note: "Arda Yılmaz 61'"),
                const SizedBox(height: 12),
                TvHoops(me: a, rival: long, a: 88, b: 104, clock: tvClock(8), hot: true),
                const SizedBox(height: 12),
                FittedBox(child: TvFight(colors: (a.color, b.color), names: const ('YILMAZ', 'NURMAGOMEDOV'), points: const (12, 9), health: const (0.7, 0.2), stamina: const (0.5, 0.9), round: 2, rounds: 3, clock: tvClock(41))),
                const SizedBox(height: 12),
                TvTower(lap: 2, laps: 3, rows: [(a.color, 'Yılmaz', false, ''), (b.color, 'Demir', true, '+0.8'), (long.color, 'Kaya', false, '')]),
                const SizedBox(height: 12),
                TvStack(colors: (a.color, long.color), names: const ('Yılmaz', 'van der Sloot'), scores: const (6, 4), turn: 1, head: 'TIE-BREAK', headRight: tvClock(65)),
                const SizedBox(height: 12),
                const TvRace(color: Color(0xFFFFB300), name: 'Yılmaz', position: 2, value: '140 m', clock: '23.4', power: 0.6),
                const SizedBox(height: 12),
                const Wrap(children: [TvChip(color: Color(0xFFFFB300), name: 'Yılmaz', position: 1, me: true), TvChip(color: Color(0xFF1E5BD8), name: 'Demir', position: 2), TvChip(color: Color(0xFF1E5BD8), name: 'Kaya', ball: true)]),
                const SizedBox(height: 12),
                TvFullTime(title: 'MAÇ SONU', sub: 'Penaltılar 4 - 3', me: long, rival: b, a: 2, b: 2, goals: const [(0, "Yılmaz 12'"), (0, "Demir 61'"), (1, "Kaya 30'"), (1, "Aslan 88'")], stats: const [('Topla oynama', 58, 42, '%'), ('Şut', 9, 11, ''), ('Faul', 3, 3, '')]),
                const SizedBox(height: 12),
                const TvTableRow(rank: '#', name: 'Oyuncu', cells: ['O', 'G', 'P'], head: true),
                const TvTableRow(rank: '1', name: 'Kaptan', cells: ['14', '11', '36'], mark: Tv.mint),
                const TvTableRow(rank: '2', name: 'Sen', cells: ['12', '9', '30'], me: true, mark: Tv.mint),
                const TvTableRow(rank: '3', name: 'Çok uzun takma adlı bir oyuncu', cells: ['112', '100', '312']),
              ],
            ),
          ),
        ),
      );
      await t.pump(const Duration(seconds: 1));
      expect(t.takeException(), isNull);
      await shot(t, 'kit_${size.width.toInt()}');
    });
  }

  testWidgets('maçlarda şerit çizilir', (t) async {
    final games = <String, Widget>{
      'futbol': FootballMatchScreen(me: a, rival: b),
      'basketbol': BasketballMatchScreen(me: a, rival: b),
      'tenis': TennisMatchScreen(me: a, rival: b),
      'dovus': CombatMatchScreen(me: a, rival: b),
      'motor': MotorMatchScreen(me: a, rival: b),
      'yuzme': SwimmingMatchScreen(me: a, rival: b),
      'atletizm': AthleticsMatchScreen(me: a, rival: b),
    };
    for (final e in games.entries) {
      for (final size in const [Size(390, 844), Size(844, 390)]) {
        await show(t, size, e.value);
        for (var i = 0; i < (e.key == 'futbol' ? 330 : 150); i++) {
          await t.pump(const Duration(milliseconds: 33));
        }
        expect(t.takeException(), isNull, reason: '${e.key} $size');
        await shot(t, '${e.key}_${size.width.toInt()}');
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 3));
      }
    }
  });
}
