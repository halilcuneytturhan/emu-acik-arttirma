import 'dart:io';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/online/match_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Item _p(String n, int a, int d) =>
    Item(id: n, categoryId: 'x', name: n, description: '', hint: '', scores: {'quality': 7, 'attack': a, 'defense': d, 'form': 7});

final _f = Formation.all.first;
final _me = MatchTeam(
  name: 'Sen',
  color: Colors.amber,
  formation: _f,
  items: [
    _p('Victor Osimhen', 9, 3),
    _p('Ronaldinho', 9, 4),
    _p('Erling Haaland', 9, 3),
    _p('Virgil van Dijk', 4, 9),
    _p('Rüştü Reçber', 2, 8),
  ],
);
final _rival = MatchTeam(
  name: 'Arkadaş',
  color: Colors.redAccent,
  formation: _f,
  items: [
    _p('Mohamed Salah', 9, 2),
    _p('Lucas Torreira', 5, 8),
    _p('Kevin De Bruyne', 8, 3),
    _p('Zinedine Zidane', 3, 9),
    _p('Ederson', 2, 9),
  ],
);

Future<void> _fonts(WidgetTester t) async {
  final dir = Platform.environment['FONT_DIR'];
  if (dir == null) return;
  await t.runAsync(() async {
    final l = FontLoader('Roboto');
    for (final w in ['bold', 'black', 'blackitalic', 'medium']) {
      final f = File('$dir/roboto-$w.ttf');
      if (f.existsSync()) l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();
    final inter = FontLoader('Inter');
    for (final w in [700, 800, 900]) {
      inter.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Inter-$w.ttf').readAsBytesSync())));
    }
    await inter.load();
    final ic = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(File('$dir/materialicons-regular.otf').readAsBytesSync())));
    await ic.load();
  });
}

Future<void> _run(WidgetTester t, Size size, Widget screen, String name) async {
  Sfx.disabled = true;
  await _fonts(t);
  await t.binding.setSurfaceSize(size);
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final key = GlobalKey();
  await t.pumpWidget(
    MaterialApp(
      theme: ThemeData(fontFamily: 'Roboto'),
      home: RepaintBoundary(key: key, child: screen),
    ),
  );
  for (var i = 0; i < 200; i++) {
    await t.pump(const Duration(milliseconds: 33));
  }
  final err = t.takeException();
  if (err is FlutterError) debugPrint(err.diagnostics.map((d) => d.toString()).join(' | '));
  expect(err, isNull);
  final dir = Platform.environment['SHOT_DIR'];
  if (dir != null) {
    await t.runAsync(() async {
      final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }
  // Maçı bitir (zamanlayıcı kalmasın).
  for (var i = 0; i < 2400; i++) {
    await t.pump(const Duration(milliseconds: 33));
  }
  expect(t.takeException(), isNull);
}

void main() {
  test('uzaktan şut çoğunlukla kurtarılır, yakından gol olur', () {
    expect(debugShotGoalRate(_me, _rival, 26), lessThan(0.25));
    expect(debugShotGoalRate(_me, _rival, 8), greaterThan(0.6));
  });

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
  });

  test('çevrimiçi: misafir aynalanmış durumu görür', () {
    expect(debugMirror(_me, _rival), ['1-2', 'true', 'true', isA<String>()]);
    final own = debugMirror(_me, _rival)[3].split(':');
    expect(own[0], own[1]);
  });

  test('kontrol edilen oyuncu joystickle koşarken sürekli başkasına atlamaz', () {
    expect(debugControlSwitches(_me, _rival), lessThanOrEqualTo(8));
  });

  test('KAP: insan bilgisayardan belirgin şekilde daha etkili', () {
    final (hu, ai) = debugTackleRates(_me, _rival);
    expect(hu, greaterThan(0.55));
    expect(hu, greaterThan(ai + 0.15));
  });

  testWidgets('yan ekran maç taşmadan çalışır', (t) async {
    await _run(t, const Size(844, 390), FootballMatchScreen(me: _me, rival: _rival), 'yan_ekran');
  });

  test('top rakipteyken oyuncu değişir ve seçilen oyuncuda kalır (kuran da katılan da)', () {
    for (final team in [0, 1]) {
      for (final tap in [false, true]) {
        final (stays, seen, same, walked) = debugSwitch(_me, _rival, team: team, tap: tap);
        expect(stays, isTrue, reason: 'takım $team dokunma $tap');
        expect(walked, isTrue, reason: 'seçilen oyuncu joystickle yürür: $team $tap');
        expect(same, isTrue, reason: 'iki telefon aynı oyuncuyu işaretler: $team $tap');
        expect(seen, 4, reason: 'art arda basınca bütün oyuncular gezilir: $team $tap');
      }
    }
  });

  testWidgets('aynı telefonda iki kişilik maç çalışır', (t) async {
    await _run(t, const Size(390, 844), FootballMatchScreen(me: _me, rival: _rival, twoPlayer: true), 'iki_kisilik');
  });

  testWidgets('çevrimiçi: bağlantı göstergesi, emoji ve rövanş', (t) async {
    Sfx.disabled = true;
    await _fonts(t);
    await t.binding.setSurfaceSize(const Size(390, 844));
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final link = MatchLink(matchId: 'test', host: true)
      ..started = true
      ..connected = true
      ..rtt = 86;
    final key = GlobalKey();
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Roboto'),
        home: RepaintBoundary(
          key: key,
          child: FootballMatchScreen(me: _me, rival: _rival, link: link),
        ),
      ),
    );
    for (var i = 0; i < 90; i++) {
      link.lastPeer = DateTime.now();
      await t.pump(const Duration(milliseconds: 33));
    }
    expect(find.text('86 ms'), findsOneWidget);
    await t.tap(find.byIcon(Icons.emoji_emotions_outlined));
    await t.pump();
    await t.tap(find.text('🔥'));
    for (var i = 0; i < 12; i++) {
      link.lastPeer = DateTime.now();
      await t.pump(const Duration(milliseconds: 33));
    }
    expect(find.text('🔥'), findsNWidgets(2)); // çubukta + uçuşan
    final dir = Platform.environment['SHOT_DIR'];
    if (dir != null) {
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$dir/online.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }
    // Berabere biterse uzatma ve penaltılar (oyuncular atış yapmazsa
    // her atış süre dolunca yapılır) eklenir.
    for (var i = 0; i < 9000 && find.text('MAÇ SONU').evaluate().isEmpty; i++) {
      link.lastPeer = DateTime.now();
      await t.pump(const Duration(milliseconds: 33));
    }
    expect(find.text('MAÇ SONU'), findsOneWidget);
    expect(find.text('Rövanş'), findsOneWidget);
    await t.tap(find.text('Rövanş'));
    await t.pump();
    expect(find.text('Rakip bekleniyor…'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  });
}
