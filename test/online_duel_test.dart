// Karakter, hayvan ve kahraman dövüşleri çevrimiçi: iki telefon aynı dövüşü
// görür, herkes kendi dövüşçüsünü oynar (sahte Realtime sunucusu, iki ekran).
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/arena/arena_duel.dart';
import 'package:emu_acik_artirma/match/match_pause.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/beast_match.dart';
import 'package:emu_acik_artirma/match/emu_match.dart';
import 'package:emu_acik_artirma/match/football_match.dart' show MatchTeam;
import 'package:emu_acik_artirma/online/match_link.dart';
import 'package:emu_acik_artirma/online/online_verdict.dart';
import 'package:emu_acik_artirma/widgets/game_orb.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers_realtime.dart';

void main() {
  final cat = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync()), emu = cat.category('emu_characters')!;
  MatchTeam team(String n, Color col, Iterable<Item> items) => MatchTeam(name: n, color: col, items: items.toList(), formation: Formation.diamond, arena: true);
  Map<String, dynamic> wire(Map<String, dynamic> m) => jsonDecode(jsonEncode(m)) as Map<String, dynamic>;
  Offset flip(Offset p) => const Offset(40, 60) - p;

  setUp(() async {
    Sfx.disabled = true;
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
  });

  test('karakterler: bütün güçlerde misafir aynı dövüşü kendi gözünden görür', () {
    final l = emu.items;
    var biggest = 0;
    for (var i = 0; i < l.length; i++) {
      final a = l[i], b = l[(i + 7) % l.length];
      final h = EmuSim(emu, team('a', Colors.red, [a]), team('b', Colors.blue, [b]), seed: i)..duo = true;
      final g = EmuSim(emu, team('b', Colors.blue, [b]), team('a', Colors.red, [a]), seed: 99)..duo = true;
      final heard = <String>[], told = <String>[];
      for (var n = 0; n < 14000 && !h.over; n++) {
        h.step(1 / 90, null);
        told.addAll(h.events);
        h.events.clear();
        g.glide(1 / 90);
        if (n % 5 == 0) {
          final s = jsonEncode(h.snapshot());
          biggest = max(biggest, s.length);
          // Haberlerin beşte biri yolda kaybolur.
          if (n % 25 != 0 || h.over) g.apply(jsonDecode(s) as Map<String, dynamic>);
          if (n % 25 != 0) {
            expect(g.cur(1).hp, closeTo(h.cur(0).hp, .02));
            expect(g.cur(0).act, h.cur(1).act);
            expect((g.cur(0).pos - flip(h.cur(1).pos)).distance, lessThan(4.6));
          }
        }
        heard.addAll(g.events);
        g.events.clear();
      }
      g.apply(wire(h.snapshot()));
      heard.addAll(g.events);
      expect(h.over, isTrue, reason: a.id);
      expect(g.over, isTrue);
      final (x, y) = h.result();
      expect(g.result(), (y, x));
      expect(heard.length, told.length, reason: 'her ses bir kez duyulur');
      expect(heard.contains('ko_me'), told.contains('ko_them'));
    }
    expect(biggest, lessThan(9000));
    // ignore: avoid_print
    print('en büyük haber: $biggest harf');
  });

  test('hayvan ve kahraman: aynı kadro sırası, aynı can, aynı sonuç; misafir de değiştirir', () {
    for (final id in ['dangerous_animals', 'superheroes']) {
      final c = cat.category(id)!, a = c.items.take(5), b = c.items.skip(5).take(5);
      final h = BeastSim(c, team('a', Colors.red, a), team('b', Colors.blue, b), seed: 3, duo: true);
      final g = BeastSim(c, team('b', Colors.blue, b), team('a', Colors.red, a), seed: 8, duo: true);
      final r = Random(4);
      var swapped = false;
      BeastInput play(int s) {
        final m = h.cur(s), o = h.cur(1 - s), d = o.pos - m.pos;
        return BeastInput(joy: d / max(.01, d.distance), bite: r.nextDouble() < .06, heavy: r.nextDouble() < .01, special: r.nextDouble() < .01);
      }

      for (var n = 0; n < 16000 && !h.over; n++) {
        h.step(1 / 90, play(0), foe: play(1));
        if (n > 600 && !swapped) swapped = h.swap(3, 1);
        g.glide(1 / 90);
        if (n % 5 == 0) {
          g.apply(wire(h.snapshot()));
          expect(g.cur(0).id, h.cur(1).id);
          expect(g.cur(1).hp, closeTo(h.cur(0).hp, .02));
        }
      }
      g.apply(wire(h.snapshot()));
      expect(swapped, isTrue);
      expect(h.over && g.over, isTrue);
      expect(g.result(), (h.result().$2, h.result().$1), reason: id);
    }
  });

  final key = GlobalKey();
  Future<void> shot(WidgetTester t, String name) async {
    final dir = Platform.environment['SHOT_DIR'];
    if (dir == null) return;
    await t.runAsync(() async {
      final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  }

  Future<void> phones(WidgetTester t, Widget Function(bool host, MatchLink link) screen, Future<void> Function(Future<void> Function(int ms) run, MatchLink a, MatchLink b) body) async {
    t.view
      ..physicalSize = const Size(800, 844)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final server = FakeRealtime();
    await t.runAsync(server.start);
    MatchLink link(bool host) => MatchLink(matchId: 'oda', host: host, realtime: RealtimeClient(server.url, params: const {'apikey': 'x'}));
    final a = link(true), b = link(false);
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: [
              for (final (h, l) in [(true, a), (false, b)])
                SizedBox(
                  key: ValueKey(h),
                  width: 390,
                  child: ClipRect(child: MediaQuery(
                    data: const MediaQueryData(size: Size(390, 844)),
                    child: MaterialApp(theme: ThemeData(brightness: Brightness.dark), home: screen(h, l)),
                  )),
                ),
            ],
          ),
        ),
      ),
    );
    Future<void> run(int ms) async {
      for (var i = 0; i < ms; i += 40) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 40));
      }
    }

    await body(run, a, b);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
    for (final l in [a, b]) {
      await t.runAsync(() async => l.realtime!.disconnect());
    }
    await t.pump(const Duration(seconds: 60));
    await t.runAsync(server.stop);
  }

  Finder on(bool host, Finder f) => find.descendant(of: find.byKey(ValueKey(host)), matching: f);
  void press(WidgetTester t, bool host, String label) => t.widget<GameOrb>(on(host, find.byWidgetPredicate((w) => w is GameOrb && w.label == label))).onDown!();

  testWidgets('karakter dövüşü: herkes kendi karakterini seçer, misafirin yumruğu rakibine işler', (t) async {
    final l = emu.items, mine = l.take(3).toList(), theirs = l.skip(3).take(3).toList();
    await phones(
      t,
      (host, link) => Builder(
        builder: (c) => TextButton(
          onPressed: () => showEmuMatch(c, category: emu, me: team(host ? 'Ali' : 'Veli', Colors.red, host ? mine : theirs), rival: team(host ? 'Veli' : 'Ali', Colors.blue, host ? theirs : mine), link: link),
          child: const Text('gir'),
        ),
      ),
      (run, a, b) async {
        for (final h in [true, false]) {
          await t.tap(on(h, find.text('gir')));
        }
        await run(2400);
        await t.tap(on(true, find.text(mine[1].name)).first);
        await run(1200);
        expect(on(true, find.textContaining('Veli seçiyor')), findsOneWidget, reason: 'yerine bilgisayar seçmez');
        await t.tap(on(false, find.text(theirs[2].name)).first);
        await run(3500);
        await t.tap(on(true, find.text('Maça çık')));
        // Misafir basmasa da maç birkaç saniyede kendiliğinden açılır.
        await run(8000);
        final h = t.state<EmuMatchScreenState>(on(true, find.byType(EmuMatchScreen))).sim, g = t.state<EmuMatchScreenState>(on(false, find.byType(EmuMatchScreen))).sim;
        expect((h.cur(0).item.id, h.cur(1).item.id), (mine[1].id, theirs[2].id));
        expect((g.cur(0).item.id, g.cur(1).item.id), (theirs[2].id, mine[1].id));
        expect((a.started, b.started), (true, true));
        await run(3000);
        // Kimse bir şeye basmazsa kimse kıpırdamaz: bilgisayar oynamıyor.
        expect((h.cur(0).dealt, h.cur(1).dealt), (0, 0));
        h.cur(0).pos = h.cur(1).pos + const Offset(-3, 0);
        for (var i = 0; i < 12; i++) {
          press(t, false, 'YUMRUK');
          await run(160);
          if (i == 3) await shot(t, 'emu_online');
        }
        expect(h.cur(1).dealt, greaterThan(0), reason: 'misafirin yumruğu ev sahibinde işler');
        expect(h.cur(0).dealt, 0);
        await run(200);
        expect(g.cur(1).hp, closeTo(h.cur(0).hp, 1), reason: 'iki telefonda aynı can');
        await shot(t, 'emu_online2');
      },
    );
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('kopunca maç iki telefonda da durur, kimsenin yerine bilgisayar oynamaz; dönmezse biter', (t) async {
    final c = cat.category('superheroes')!, x = c.items.take(5).toList(), y = c.items.skip(5).take(5).toList();
    await phones(
      t,
      (host, link) => PausableMatch(
        link: link,
        child: BeastMatchScreen(category: c, me: team(host ? 'Ali' : 'Veli', Colors.red, host ? x : y), rival: team(host ? 'Veli' : 'Ali', Colors.blue, host ? y : x), link: link),
      ),
      (run, a, b) async {
        await run(6000);
        expect((a.started, b.started), (true, true));
        expect(find.textContaining('Maç durdu'), findsNothing);
        await t.runAsync(b.close);
        // Yoldaki son haberler bitsin, sonra dört saniyelik sessizlik dolsun.
        for (var i = 0; i < 12 && !(a.peerLost && b.peerLost); i++) {
          await run(400);
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 800)));
        }
        await run(600);
        expect((a.peerLost, b.peerLost), (true, true));
        expect(on(true, find.textContaining('Maç durdu')), findsOneWidget);
        expect(on(false, find.textContaining('Maç durdu')), findsOneWidget);
        await shot(t, 'koptu');
        expect(find.byType(OnlineVerdict), findsNothing);
        await t.runAsync(() => Future<void>.delayed(const Duration(seconds: 27)));
        await run(1000);
        expect(on(true, find.byType(OnlineVerdict)), findsOneWidget);
      },
    );
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('kart düellosu: iki taraf da kendi oynar, misafir aynı düelloyu görür', () {
    for (final id in ['superpowers', 'spells', 'legendary_items', 'tale_heroes']) {
      final c = cat.category(id)!, a = c.items.take(5), b = c.items.skip(5).take(5);
      final h = ArenaSim(c, team('a', Colors.red, a), team('b', Colors.blue, b), seed: 3, duo: true);
      final g = ArenaSim(c, team('b', Colors.blue, b), team('a', Colors.red, a), seed: 8, duo: true);
      final r = Random(5);
      final told = <String>[], heard = <String>[];
      var idle = 0.0;
      for (var n = 0; n < 40000 && !h.over; n++) {
        if (h.phase == ArenaPhase.pick) {
          if (h.round == 0 && idle < 5) {
            idle += 1 / 60;
            expect(h.phase, ArenaPhase.pick, reason: 'kimse seçmeden bilgisayar seçmez');
          } else {
            h.choose([0, 1, 2, 3, 4].firstWhere((i) => !h.used[0].contains(i)));
            expect(h.phase, ArenaPhase.pick);
            h.propose(1, [4, 3, 2, 1, 0].firstWhere((i) => !h.used[1].contains(i)));
            expect(h.phase, ArenaPhase.reveal);
          }
        }
        // Misafir basmazsa ev sahibine hiç hasar gelmez.
        final play = h.round > 0;
        h.step(1 / 60, dir: 1, attack: r.nextDouble() < .1, special: true, foe0: play ? ArenaInput(dir: -1, attack: r.nextDouble() < .1, special: true, aim: .5) : const ArenaInput());
        if (h.round == 0 && h.fighting) expect(h.cur(0).hp, h.cur(0).maxHp);
        told.addAll(h.events);
        h.events.clear();
        g.glide(1 / 60);
        if (n % 3 == 0) {
          g.apply(wire(h.snapshot()));
          expect(g.active, [h.active[1], h.active[0]]);
          expect(g.cur(0).hp, closeTo(h.cur(1).hp, .02));
          expect(g.myX, closeTo(1 - h.foeX, .01));
        }
        heard.addAll(g.events);
        g.events.clear();
      }
      g.apply(wire(h.snapshot()));
      heard.addAll(g.events);
      expect(h.over && g.over, isTrue, reason: id);
      expect(g.result(), (h.result().$2, h.result().$1));
      expect(heard.length, told.length);
    }
  });

  testWidgets('kart düellosu ekranda: gizli seçim, misafirin vuruşu işler', (t) async {
    final c = cat.category('superpowers')!, x = c.items.take(5).toList(), y = c.items.skip(5).take(5).toList();
    await phones(
      t,
      (host, link) => PausableMatch(
        link: link,
        child: ArenaDuelScreen(category: c, me: team(host ? 'Ali' : 'Veli', Colors.red, host ? x : y), rival: team(host ? 'Veli' : 'Ali', Colors.blue, host ? y : x), link: link),
      ),
      (run, a, b) async {
        await run(5000);
        final h = (t.state(on(true, find.byType(ArenaDuelScreen))) as dynamic).sim as ArenaSim, g = (t.state(on(false, find.byType(ArenaDuelScreen))) as dynamic).sim as ArenaSim;
        expect((h.phase, g.phase), (ArenaPhase.pick, ArenaPhase.pick));
        await t.tap(on(false, find.text(y[2].name)).first);
        await run(500);
        expect(h.phase, ArenaPhase.pick, reason: 'ev sahibi seçene kadar beklenir');
        expect(on(true, find.textContaining('Rakibin hazır')), findsOneWidget);
        expect(on(false, find.text('Rakibin seçiyor…')), findsOneWidget);
        await shot(t, 'arena_secim');
        await t.tap(on(true, find.text(x[1].name)).first);
        await run(5000);
        expect((h.active[0], h.active[1], g.active[0], g.active[1]), (1, 2, 2, 1));
        expect(h.fighting && g.fighting, isTrue);
        h.myX = h.foeX - .28;
        for (var i = 0; i < 6; i++) {
          final btn = on(false, find.text('ENERJİ'));
          final gest = await t.startGesture(t.getCenter(btn));
          await run(80);
          await gest.up();
          await run(900);
          if (i == 1) await shot(t, 'arena_dovus');
        }
        expect(h.cur(0).hp, lessThan(h.cur(0).maxHp), reason: 'misafirin vuruşu işler');
        expect(h.cur(1).hp, h.cur(1).maxHp, reason: 'ev sahibi basmadı, kimse onun yerine vurmaz');
      },
    );
  }, timeout: const Timeout(Duration(minutes: 3)));
}
