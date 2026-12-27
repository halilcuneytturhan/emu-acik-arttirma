// Bireysel sporlar çevrimiçi: iki telefon da kendi sporcusunu seçer, maça
// seçilenler çıkar (sahte Realtime sunucusu, iki ekran).
import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/action_match.dart';
import 'package:emu_acik_artirma/match/archery_match.dart';
import 'package:emu_acik_artirma/match/athletics_match.dart';
import 'package:emu_acik_artirma/match/football_match.dart' show MatchTeam;
import 'package:emu_acik_artirma/match/motor_match.dart';
import 'package:emu_acik_artirma/match/swimming_match.dart';
import 'package:emu_acik_artirma/match/tennis_match.dart';
import 'package:emu_acik_artirma/online/match_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers_realtime.dart';

class _Go extends StatefulWidget {
  const _Go(this.open);
  final void Function(BuildContext) open;
  @override
  State<_Go> createState() => _GoState();
}

class _GoState extends State<_Go> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.open(context));
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  final cat = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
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

  final games = <String, (String, Type, void Function(BuildContext, MatchTeam, MatchTeam, MatchLink))>{
    'tenis': ('tennis_stars', TennisMatchScreen, (c, a, b, l) => showTennisMatch(c, category: cat.category('tennis_stars')!, me: a, rival: b, link: l)),
    'okçuluk': ('archery_stars', ArcheryMatchScreen, (c, a, b, l) => showArcheryMatch(c, category: cat.category('archery_stars')!, me: a, rival: b, link: l)),
    'atletizm': ('athletics_stars', AthleticsMatchScreen, (c, a, b, l) => showAthleticsMatch(c, category: cat.category('athletics_stars')!, me: a, rival: b, link: l)),
    'yüzme': ('swimming_stars', SwimmingMatchScreen, (c, a, b, l) => showSwimmingMatch(c, category: cat.category('swimming_stars')!, me: a, rival: b, link: l)),
    'yarış': ('motorsport_stars', MotorMatchScreen, (c, a, b, l) => showMotorMatch(c, category: cat.category('motorsport_stars')!, me: a, rival: b, link: l)),
    'sörf': ('ski_stars', ActionMatchScreen, (c, a, b, l) => showActionMatch(c, sport: ActSport.surf, me: a, rival: b, link: l)),
  };
  for (final MapEntry(key: name, value: (id, screen, show)) in games.entries) {
    testWidgets('$name: seçilen sporcular çıkar, maç başlar', (t) async {
      final items = cat.category(id)!.items, mine = items.take(4).toList(), theirs = items.skip(4).take(4).toList();
      MatchTeam team(bool host) => MatchTeam(name: host ? 'Ali' : 'Veli', color: host ? Colors.red : Colors.blue, items: host ? mine : theirs, formation: Formation.diamond, arena: true);
      await phones(t, (host, l) => _Go((c) => show(c, team(host), team(!host), l)), (run) async {
        await run(2400);
        await t.tap(on(true, find.text(mine[1].name)).first);
        await run(1400);
        expect(on(true, find.textContaining('Veli seçiyor')), findsOneWidget, reason: 'rakibin yerine kimse seçmez');
        await t.tap(on(false, find.text(theirs[2].name)).first);
        await run(5000);
        for (final h in [true, false]) {
          if (on(h, find.text('Maça çık')).evaluate().isNotEmpty) await t.tap(on(h, find.text('Maça çık')));
          await run(400);
        }
        await run(4000);
        final a = t.widget(on(true, find.byType(screen))) as dynamic, b = t.widget(on(false, find.byType(screen))) as dynamic;
        expect((a.me.lead.id, a.rival.lead.id), (mine[1].id, theirs[2].id));
        expect((b.me.lead.id, b.rival.lead.id), (theirs[2].id, mine[1].id));
        expect((a.link.started, b.link.started), (true, true));
      });
    }, timeout: const Timeout(Duration(minutes: 2)));
  }

  test("oyunlar bağlantının ayrılmış alanlarını ('n', 'r') kullanamaz", () {
    final l = MatchLink(matchId: 'x', host: false, realtime: RealtimeClient('ws://127.0.0.1:9'));
    expect(() => l.sendInput({'n': 1}), throwsAssertionError);
    expect(() => l.sendState({'r': true}), throwsAssertionError);
  });
}
