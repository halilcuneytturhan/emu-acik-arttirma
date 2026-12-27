// Futbol takımları ve öteki top oyunları çevrimiçi: iki telefon da kendi
// takımını seçer ve aynı maçı oynar (sahte Realtime sunucusu, iki ekran).
import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/club_match.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/online/match_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers_realtime.dart';

void main() {
  final cat = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  final c = cat.category('football_clubs')!;
  MatchTeam team(String n, Color col, List<Item> items) => MatchTeam(name: n, color: col, items: items, formation: Formation.diamond, arena: true);

  setUp(() async {
    Sfx.disabled = true;
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
  });

  Future<void> phones(WidgetTester t, Widget Function(bool host, MatchLink link) screen, Future<void> Function(Future<void> Function(int ms) run) body) async {
    t.view
      ..physicalSize = const Size(800, 844)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final server = FakeRealtime();
    await t.runAsync(server.start);
    MatchLink link(bool host) => MatchLink(matchId: 'oda', host: host, realtime: RealtimeClient(server.url, params: const {'apikey': 'x'}));
    final a = link(true), b = link(false);
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          children: [
            for (final (h, l) in [(true, a), (false, b)])
              SizedBox(
                key: ValueKey(h),
                width: 390,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(390, 844)),
                  child: MaterialApp(theme: ThemeData(brightness: Brightness.dark), home: screen(h, l)),
                ),
              ),
          ],
        ),
      ),
    );
    Future<void> run(int ms) async {
      for (var i = 0; i < ms; i += 40) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 12)));
        await t.pump(const Duration(milliseconds: 40));
      }
    }

    await body(run);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
    for (final l in [a, b]) {
      await t.runAsync(() async => l.realtime!.disconnect());
    }
    await t.pump(const Duration(seconds: 60)); // istemcinin bekleme zamanlayıcıları
    await t.runAsync(server.stop);
  }

  Finder on(bool host, Finder f) => find.descendant(of: find.byKey(ValueKey(host)), matching: f);

  testWidgets('takımlar: iki telefon kendi takımını seçer, aynı maç başlar', (t) async {
    final mine = c.items.take(3).toList(), theirs = c.items.skip(3).take(3).toList();
    await phones(
      t,
      (host, l) => ClubPickScreen(category: c, me: team(host ? 'Ali' : 'Veli', Colors.red, host ? mine : theirs), rival: team(host ? 'Veli' : 'Ali', Colors.blue, host ? theirs : mine), link: l),
      (run) async {
        await run(2400);
        await t.tap(on(true, find.text(mine[1].name)).first);
        await run(1600);
        // Arkadaşı seçene kadar bekler; rakibin yerine bilgisayar seçmez.
        expect(on(true, find.textContaining('Veli seçiyor')), findsOneWidget);
        await t.tap(on(false, find.text(theirs[2].name)).first);
        await run(6000);
        for (final h in [true, false]) {
          expect(on(h, find.text(mine[1].name)), findsWidgets);
          expect(on(h, find.text(theirs[2].name)), findsWidgets);
          await t.tap(on(h, find.text('Maça çık')));
          await run(400);
        }
        await run(4000);
        final a = t.widget<FootballMatchScreen>(on(true, find.byType(FootballMatchScreen))), b = t.widget<FootballMatchScreen>(on(false, find.byType(FootballMatchScreen)));
        expect((a.me.name, a.rival.name), (b.rival.name, b.me.name));
        expect((a.link!.started, b.link!.started), (true, true));
      },
    );
  });

  testWidgets('hokey, hentbol ve su topu da arkadaşla oynanır', (t) async {
    final l5 = cat.category('football_players')?.items.take(5).toList() ?? cat.categories.first.items.take(5).toList();
    for (final p in [PitchStyle.ice, PitchStyle.court, PitchStyle.water]) {
      await phones(
        t,
        (host, l) => FootballMatchScreen(me: team(host ? 'Ali' : 'Veli', Colors.red, l5), rival: team(host ? 'Veli' : 'Ali', Colors.blue, l5), link: l, pitch: p),
        (run) async {
          await run(9000);
          final a = t.widget<FootballMatchScreen>(on(true, find.byType(FootballMatchScreen))), b = t.widget<FootballMatchScreen>(on(false, find.byType(FootballMatchScreen)));
          expect((a.link!.started, b.link!.started), (true, true), reason: p.name);
        },
      );
    }
  });
}
