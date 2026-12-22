import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/action_match.dart';
import 'package:emu_acik_artirma/match/archery_match.dart';
import 'package:emu_acik_artirma/match/athletics_match.dart';
import 'package:emu_acik_artirma/match/club_match.dart';
import 'package:emu_acik_artirma/match/combat_match.dart';
import 'package:emu_acik_artirma/match/combat_pick.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/match/motor_match.dart';
import 'package:emu_acik_artirma/match/swimming_match.dart';
import 'package:emu_acik_artirma/match/tennis_match.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Maç öncesi seçim ekranları da maç gibi yan çevrilebilir. PICK_SHOT verilirse
/// ekran görüntüsü alır.
void main() {
  final cats = {
    for (final j in (jsonDecode(File('assets/data/catalog.json').readAsStringSync())['categories'] as List))
      (j as Map<String, dynamic>)['id'] as String: Category.fromJson(j),
  };
  final shot = Platform.environment['PICK_SHOT'];

  for (final id in ['combat_stars', 'football_clubs']) {
    for (final size in const [Size(844, 390), Size(568, 320), Size(390, 844)]) {
      testWidgets('$id seçimi ${size.width.toInt()}x${size.height.toInt()} ekrana sığar', (t) async {
        final asked = <List<dynamic>>[];
        t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
          if (c.method == 'SystemChrome.setPreferredOrientations') asked.add(c.arguments as List);
          return null;
        });
        addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
        if (shot != null) {
          await t.runAsync(() async {
            final inter = FontLoader('Inter');
            for (final w in [700, 800, 900]) {
              inter.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Inter-$w.ttf').readAsBytesSync())));
            }
            await inter.load();
          });
        }
        final c = cats[id]!;
        MatchTeam team(String n, int off) => MatchTeam(
          name: n,
          color: Colors.amber,
          formation: Formation.all.first,
          arena: true,
          items: [for (var i = 0; i < 5; i++) c.items[off + i]],
        );
        // MediaQuery de gerçek ekranı görsün (setSurfaceSize onu değiştirmez).
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = size;
        addTearDown(t.view.reset);
        final key = GlobalKey();
        final me = team('Sen', 0), rival = team('Bot Kerem', 8);
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(fontFamily: 'Inter', brightness: Brightness.dark),
            home: RepaintBoundary(
              key: key,
              child: id == 'combat_stars' ? CombatPickScreen(me: me, rival: rival) : ClubPickScreen(category: c, me: me, rival: rival),
            ),
          ),
        );
        Future<void> snap(String name) => t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1);
          final b = await img.toByteData(format: ui.ImageByteFormat.png);
          File('$shot-$id-${size.width.toInt()}-$name.png').writeAsBytesSync(b!.buffer.asUint8List());
        });
        expect(asked.last, contains('DeviceOrientation.landscapeLeft'));
        if (shot != null) await snap('pick');
        await t.tap(find.text(c.items.first.name));
        await t.pump();
        await t.pump(const Duration(milliseconds: 1500));
        await t.pump(const Duration(milliseconds: 400));
        expect(t.widget<FilledButton>(find.byType(FilledButton)).enabled, isTrue);
        final btn = t.getRect(find.byType(FilledButton));
        expect((Offset.zero & size).contains(btn.bottomRight), isTrue);
        if (shot != null) await snap('reveal');
        await t.pumpWidget(const SizedBox());
        expect(asked.last, ['DeviceOrientation.portraitUp']);
      });
    }
  }

  // Tek sporcuyla oynanan her branş aynı seçim ekranından geçer.
  final c = cats['combat_stars']!;
  final sports = <String, void Function(BuildContext, MatchTeam, MatchTeam)>{
    'dövüş': (x, a, b) => showCombatMatch(x, category: c, me: a, rival: b),
    'tenis': (x, a, b) => showTennisMatch(x, category: c, me: a, rival: b),
    'voleybol': (x, a, b) => showTennisMatch(x, category: c, me: a, rival: b, volley: true),
    'motor': (x, a, b) => showMotorMatch(x, category: c, me: a, rival: b),
    'okçuluk': (x, a, b) => showArcheryMatch(x, category: c, me: a, rival: b),
    'atletizm': (x, a, b) => showAthleticsMatch(x, category: c, me: a, rival: b),
    'yüzme': (x, a, b) => showSwimmingMatch(x, category: c, me: a, rival: b),
    for (final sp in ActSport.values) sp.name: (x, a, b) => showActionMatch(x, sport: sp, me: a, rival: b),
  };
  for (final MapEntry(key: name, value: open) in sports.entries) {
    testWidgets('$name: seçim ekranı yatayda açılır ve sığar', (t) async {
      final asked = <List<dynamic>>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (m) async {
        if (m.method == 'SystemChrome.setPreferredOrientations') asked.add(m.arguments as List);
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(844, 390);
      addTearDown(t.view.reset);
      MatchTeam team(String n, int off) => MatchTeam(
        name: n,
        color: Colors.amber,
        formation: Formation.all.first,
        arena: true,
        items: [for (var i = 0; i < 5; i++) c.items[off + i]],
      );
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const SizedBox()));
      open(nav.currentState!.overlay!.context, team('Sen', 0), team('Bot', 8));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(AthletePickScreen), findsOneWidget);
      expect(asked.last, contains('DeviceOrientation.landscapeRight'));
      await t.tap(find.text(c.items.first.name));
      await t.pump();
      await t.pump(const Duration(milliseconds: 1500));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(FilledButton), findsOneWidget);
    });
  }
}
