import 'dart:io';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/arena/arena_duel.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/sports/sport_core.dart';
import 'package:emu_acik_artirma/sports/sport_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Item _it(String name, String role, {int v = 7}) => Item(
  id: name,
  categoryId: 'other_sports',
  name: name,
  description: '',
  hint: '',
  role: role,
  scores: {'greatness': v, 'titles': v, 'icon': v},
);

Category _sportsCat() => Category(
  id: 'other_sports',
  title: 'Diğer Sporlar',
  group: 'Spor',
  arena: 'stadium',
  goal: '',
  criteria: [
    Criterion(key: 'greatness', label: 'Büyüklük', weight: 0.4, description: ''),
    Criterion(key: 'titles', label: 'Unvan', weight: 0.3, description: ''),
    Criterion(key: 'icon', label: 'İkon', weight: 0.3, description: ''),
  ],
  primary: 'greatness',
  assumptions: '',
  ruleVersion: 1,
  dataVersion: '1',
  items: const [],
);

SportAthlete _a(double p, [Color c = Colors.amber]) => SportAthlete(name: 'A$p', power: p, color: c);

/// Oyunu sonuna kadar oynatır; [skilled] ise iyi oyuncu girdisiyle.
int _play(SportKind k, double me, double foe, {required bool skilled, int seed = 1}) {
  final g = makeSportGame(k, _a(me), _a(foe, Colors.blue), seed: seed);
  var t = 0.0;
  while (!g.done && t < 120) {
    g.step(1 / 60, skilled ? g.debugBestInput() : SportInput.none);
    t += 1 / 60;
  }
  expect(g.done, isTrue, reason: '$k bitmedi');
  return g.winner!;
}

int _wins(SportKind k, double me, double foe, {required bool skilled, int n = 12}) {
  var w = 0;
  for (var s = 0; s < n; s++) {
    if (_play(k, me, foe, skilled: skilled, seed: s) == 0) w++;
  }
  return w;
}

Future<void> _loadInter(WidgetTester t) => t.runAsync(() async {
  final inter = FontLoader('Inter');
  for (final w in [700, 800, 900]) {
    inter.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Inter-$w.ttf').readAsBytesSync())));
  }
  await inter.load();
});

Future<void> _shot(WidgetTester t, GlobalKey key, String path) => t.runAsync(() async {
  final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
  final b = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(b!.buffer.asUint8List());
});

void main() {
  group('Branş eşleme', () {
    test('role ya da ad branşı verir', () {
      expect(sportOf(branchOf(_it('Michael Jordan', 'Basketbol'))), SportKind.basketball);
      expect(sportOf(branchOf(_it('Serena Williams', 'Tenis'))), SportKind.tennis);
      expect(sportOf(branchOf(_it('Eda Erdem', 'Voleybol'))), SportKind.tennis);
      expect(sportOf(branchOf(_it('Usain Bolt', 'Atletizm'))), SportKind.race);
      expect(sportOf(branchOf(_it('Phelps', 'Yüzme'))), SportKind.race);
      expect(sportOf(branchOf(_it('Ali', 'Boks'))), SportKind.fight);
      expect(sportOf(branchOf(_it('Hamza', 'Güreş'))), SportKind.fight);
      expect(sportOf(branchOf(_it('Senna', 'Motor'))), SportKind.motor);
      expect(sportOf(branchOf(_it('Mete Gazoz', 'Okçuluk'))), SportKind.archery);
      expect(sportOf(branchOf(_it('Naim', 'Halter'))), SportKind.lift);
      // Olimpik kategoride role genel, branş adda.
      expect(sportOf(branchOf(_it('Atletizm 100 metre', 'Bireysel'))), SportKind.race);
      expect(sportOf(branchOf(_it('Masa tenisi', 'Bireysel'))), SportKind.tennis);
      expect(sportOf(branchOf(_it('Eskrim', 'Bireysel'))), SportKind.fight);
      expect(sportOf(branchOf(_it('Kürek', 'Su'))), SportKind.race);
      expect(sportOf(branchOf(_it('Curling', 'Kış'))), SportKind.archery);
    });

    test('farklı branşlarda ev sahipliği sırayla döner', () {
      final j = _it('Jordan', 'Basketbol'), s = _it('Serena', 'Tenis'), l = _it('LeBron', 'Basketbol');
      expect(roundSport(0, j, s).$1, SportKind.basketball);
      expect(roundSport(0, j, s).$3, 0);
      expect(roundSport(1, j, s).$1, SportKind.tennis);
      expect(roundSport(1, j, s).$3, 1);
      expect(roundSport(1, j, l).$3, isNull); // aynı oyun, ev sahibi yok
    });
  });

  for (final k in SportKind.values) {
    group('Mini oyun: ${k.title}', () {
      test('iyi oynayan eşit güçte çoğunlukla kazanır, boş duran kaybeder', () {
        expect(_wins(k, 6, 6, skilled: true), greaterThanOrEqualTo(8));
        expect(_wins(k, 6, 6, skilled: false), lessThanOrEqualTo(2));
      });
      test('kartın gücü fark eder', () {
        final strong = _wins(k, 9, 6, skilled: true);
        final weak = _wins(k, 3, 6, skilled: true);
        expect(strong, greaterThan(weak));
        expect(strong, greaterThanOrEqualTo(10));
      });
    });
  }

  testWidgets('Spor kategorisinde round mini oyunla oynanır', (t) async {
    Sfx.disabled = true;
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(AppSettings.init);
    await t.binding.setSurfaceSize(const Size(390, 844));
    MatchTeam team(String n, List<(String, String)> cards, Color c) => MatchTeam(
      name: n,
      color: c,
      formation: Formation.all.first,
      arena: true,
      items: [for (final (name, role) in cards) _it(name, role)],
    );
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: ArenaDuelScreen(
          category: _sportsCat(),
          me: team('Sen', [('Jordan', 'Basketbol'), ('Serena', 'Tenis'), ('Bolt', 'Atletizm'), ('Ali', 'Boks'), ('Senna', 'Motor')], Colors.amber),
          rival: team('Mert', [('LeBron', 'Basketbol'), ('Federer', 'Tenis'), ('Phelps', 'Yüzme'), ('Naim', 'Halter'), ('Gazoz', 'Okçuluk')], Colors.blue),
        ),
      ),
    );
    for (var i = 0; i < 150; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Bu round kimi gönderiyorsun?'), findsOneWidget);
    expect(find.text('SALDIR'), findsNothing);
    await t.tap(find.text('Jordan'));
    for (var i = 0; i < 110; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(find.byType(SportGameView), findsOneWidget);
    final view = t.widget<SportGameView>(find.byType(SportGameView));
    // Round 1 senin sahan: Jordan'ın branşı.
    expect(view.game.kind, SportKind.basketball);
    // Oyunu bitir → round sonucu işlenir.
    view.game.finish(0);
    for (var i = 0; i < 140; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('ROUND SENİN!'), findsWidgets);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Mini oyun ekranları açılır, tuşlar çalışır (SPORT_SHOT ile görüntü)', (t) async {
    Sfx.disabled = true;
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(AppSettings.init);
    final dir = Platform.environment['SPORT_SHOT'];
    if (dir != null) await _loadInter(t);
    await t.binding.setSurfaceSize(const Size(390, 700));
    for (final k in SportKind.values) {
      final g = makeSportGame(
        k,
        const SportAthlete(name: 'Michael Jordan', power: 8.4, color: Color(0xFFE6B53A)),
        const SportAthlete(name: 'LeBron James', power: 8.1, color: Color(0xFF3B7BEA)),
        seed: 3,
        branch: k == SportKind.race ? 'Yüzme' : '',
      );
      final key = GlobalKey();
      int? done;
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'Inter', brightness: Brightness.dark),
          home: Scaffold(
            backgroundColor: const Color(0xFF07080A),
            body: RepaintBoundary(
              key: key,
              child: DefaultTextStyle(
                style: const TextStyle(fontFamily: 'Inter', color: Colors.white),
                child: SportGameView(game: g, title: k.title, onDone: (w) => done = w),
              ),
            ),
          ),
        ),
      );
      // Giriş kartı + birkaç saniye iyi oyuncu girdisiyle oyun.
      for (var i = 0; i < 110; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      final first = g.buttons.first.label;
      await t.tap(find.text(first).first);
      for (var i = 0; i < 200 && !g.done; i++) {
        g.step(1 / 60, g.debugBestInput());
      }
      await t.pump(const Duration(milliseconds: 16));
      if (dir != null) await _shot(t, key, '$dir/sport_${k.name}.png');
      g.finish(0);
      for (var i = 0; i < 120; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(done, 0, reason: '$k sonucu bildirilmedi');
    }
    await t.pumpWidget(const SizedBox());
  });
}
