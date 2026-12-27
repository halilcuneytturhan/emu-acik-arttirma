// Çevrimiçi turnuva: dört telefon aynı kurayı görür, her maçı iki gerçek
// oyuncu oynar, sonuçlar herkese ulaşır (sahte Realtime sunucusu).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/football_match.dart' show MatchTeam;
import 'package:emu_acik_artirma/match/tournament_screen.dart';
import 'package:emu_acik_artirma/online/match_link.dart';
import 'package:emu_acik_artirma/online/room_wire.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers_realtime.dart';

void main() {
  final cat = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  setUp(() async {
    Sfx.disabled = true;
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
  });

  testWidgets('dört gerçek oyuncu: aynı kura, karşılıklı maçlar, hazır kutusu, tek şampiyon', (t) async {
    t.view
      ..physicalSize = const Size(1600, 844)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final server = FakeRealtime();
    await t.runAsync(server.start);
    RealtimeClient rt() => RealtimeClient(server.url, params: const {'apikey': 'x'});
    final names = ['Ali', 'Veli', 'Ayşe', 'Can'];
    final items = cat.category('superpowers')!.items;
    final teams = [
      for (var i = 0; i < 4; i++) MatchTeam(name: names[i], color: Colors.primaries[i * 3], items: items.skip(i * 5).take(5).toList(), formation: Formation.diamond, arena: true),
    ];
    final wires = [for (var i = 0; i < 4; i++) RoomWire(matchId: 'oda', seat: i, realtime: rt())];
    for (final w in wires) {
      await t.runAsync(w.open);
    }
    final met = <String>[];
    // Maç yerine: iki telefon buluşunca küçük numaralı koltuk kazanır.
    Future<(int, int)?> play(int me, MatchTeam rival, MatchLink l) async {
      await l.open();
      while (!l.started) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      met.add('${l.lane} ${names[me]}-${rival.name}');
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      await l.close();
      return me < names.indexOf(rival.name) ? (3, 1) : (1, 3);
    }

    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: [
              for (var i = 0; i < 4; i++)
                SizedBox(
                  key: ValueKey(i),
                  width: 390,
                  child: MediaQuery(
                    data: const MediaQueryData(size: Size(390, 844)),
                    child: MaterialApp(
                      theme: ThemeData(brightness: Brightness.dark),
                      home: TournamentScreen(
                        teams: teams,
                        human: i,
                        net: CupNet(wire: wires[i], seats: const [0, 1, 2, 3], bots: const [false, false, false, false]),
                        play: (_, me, rival, title, link) => play(i, rival, link!),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    Finder on(int i, Finder f) => find.descendant(of: find.byKey(ValueKey(i)), matching: f);
    Future<void> run(int ms) async {
      for (var i = 0; i < ms; i += 40) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await t.pump(const Duration(milliseconds: 40));
      }
    }

    Future<void> shot(String name) async {
      final dir = Platform.environment['SHOT_DIR'];
      if (dir == null) return;
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$dir/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    }

    await run(5000);
    for (var i = 0; i < 4; i++) {
      await t.tap(on(i, find.text('Turnuvaya başla')));
    }
    await run(600);
    for (var i = 0; i < 4; i++) {
      expect(on(i, find.textContaining('Maçı oyna')), findsOneWidget, reason: 'iki yarı final aynı anda');
    }
    // Biri maça girer: yalnız onun rakibinde kutu çıkar.
    await t.tap(on(0, find.textContaining('Maçı oyna')));
    await run(1800);
    final calls = [for (var i = 0; i < 4; i++) if (on(i, find.text('HAZIRIM')).evaluate().isNotEmpty) i];
    expect(calls.length, 1);
    expect(calls, isNot(contains(0)));
    expect(find.text('Ali HAZIR!'), findsOneWidget);
    await shot('kupa_hazir');
    await t.tap(on(calls.first, find.text('HAZIRIM')));
    await run(4500);
    expect(met.length, 2, reason: '$met');
    // Öbür yarı final kendi oyuncularını bekler; bilgisayar oynatmaz.
    expect(wires[0].results.length, 1);
    final rest = [for (var i = 1; i < 4; i++) if (i != calls.first) i];
    for (final i in rest) {
      await t.tap(on(i, find.textContaining('Maçı oyna')));
    }
    await run(4500);
    expect(wires[0].results.length, 2);
    final fin = [for (var i = 0; i < 4; i++) if (on(i, find.textContaining('Maçı oyna')).evaluate().isNotEmpty) i];
    expect(fin.length, 2);
    for (final i in fin) {
      await t.tap(on(i, find.textContaining('Maçı oyna')));
    }
    await run(5000);
    expect(met.length, 6, reason: '$met');
    expect(on(0, find.text('ŞAMPİYONSUN!')), findsOneWidget);
    for (var i = 1; i < 4; i++) {
      expect(on(i, find.text('ŞAMPİYON')), findsOneWidget);
    }
    for (final w in wires) {
      expect(w.results.toString(), wires[0].results.toString());
    }
    await shot('kupa_son');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    for (final w in wires) {
      w.dispose();
    }
    await t.pump(const Duration(seconds: 5));
    for (final w in wires) {
      await t.runAsync(() async => w.realtime!.disconnect());
    }
    await t.pump(const Duration(seconds: 60));
    await t.runAsync(server.stop);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
