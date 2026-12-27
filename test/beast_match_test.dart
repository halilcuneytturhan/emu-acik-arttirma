import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/beast_match.dart';
import 'package:emu_acik_artirma/match/football_match.dart' show MatchTeam;
import 'package:emu_acik_artirma/widgets/game_orb.dart';
import 'package:emu_acik_artirma/widgets/game_tutorial.dart' show PixelButton;
import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final cat = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  MatchTeam team(String c, Iterable<Item> items, [Color col = Colors.amber]) => MatchTeam(name: 'T', color: col, formation: Formation.all.first, arena: true, items: items.toList());
  double pow(Category c, Item i) => c.criteria.where((k) => !k.computed).fold(0.0, (a, k) => a + (i.scores[k.key] ?? 5) * k.weight);

  /// İki tarafı da aynı basit oyuncu oynatır.
  (int, int, double, bool) play(Category c, List<Item> a, List<Item> b, int seed) {
    final s = BeastSim(c, team(c.id, a.sublist(seed % a.length)), team(c.id, b.sublist(seed % b.length)), seed: seed), r = Random(seed + 99);
    var t = 0.0, think = 0.0;
    var inp = const BeastInput();
    while (!s.over && t < 400) {
      think -= 1 / 60;
      final me = s.cur(0), d = s.cur(1).pos - me.pos, n = d / max(.01, d.distance);
      if (think <= 0) {
        think = .35 + r.nextDouble() * .3;
        inp = BeastInput(joy: n, bite: d.distance - (me.look.reach + s.cur(1).look.reach) * .76 < .8 && r.nextDouble() < .6, heavy: r.nextDouble() < .15, special: me.power >= 1, dodge: r.nextDouble() < .08);
      } else {
        inp = BeastInput(joy: d.distance - (me.look.reach + s.cur(1).look.reach) * .76 > .3 ? n : Offset.zero);
      }
      s.step(1 / 60, inp);
      t += 1 / 60;
    }
    final (x, y) = s.result();
    return (x, y, t, s.byTime);
  }

  test('hayvan dövüşü biter, güçlü takım daha çok kazanır, berabere kalmaz', () {
    for (final id in ['strongest_animals', 'dangerous_animals', 'dinosaurs', 'mythic_creatures', 'insect_army', 'superheroes', 'supervillains', 'superpowers', 'element_powers', 'daily_powers', 'flawed_powers', 'spells', 'legendary_items', 'tale_heroes']) {
      final c = cat.category(id)!;
      expect(isBeastCategory(c) || isHeroCategory(c), isTrue);
      final list = [...c.items]..sort((a, b) => pow(c, b).compareTo(pow(c, a)));
      final best = list.take(5).toList(), worst = list.skip(list.length - 5).toList(), mid = list.skip(8).take(5).toList(), mid2 = list.skip(13).take(5).toList();
      var strong = 0, weak = 0, even = 0, timeouts = 0;
      var secs = 0.0;
      const n = 12;
      for (var i = 0; i < n; i++) {
        final x = play(c, best, worst, i), y = play(c, worst, best, i), z = play(c, mid, mid2, i);
        expect(max(x.$1, x.$2), 2);
        expect(min(x.$1, x.$2), lessThan(2));
        if (x.$1 > x.$2) strong++;
        if (y.$1 > y.$2) weak++;
        if (z.$1 > z.$2) even++;
        if (z.$4) timeouts++;
        secs += z.$3 / n;
      }
      debugPrint('$id güçlü $strong/$n zayıf $weak/$n denk $even/$n süre ${secs.round()} sn, süreyle biten $timeouts');
      expect(strong, greaterThan(weak));
      expect(strong, greaterThan(n ~/ 2));
    }
  });

  test('kaçarken vurulmaz; ağır vuruş devirir', () {
    final c = cat.category('strongest_animals')!;
    final s = BeastSim(c, team('a', c.items.take(5)), team('b', c.items.skip(5).take(5)), seed: 1);
    const idle = BeastInput();
    while (s.intro > 0) {
      s.step(1 / 60, idle, foe: idle);
    }
    final a = s.cur(0), b = s.cur(1);
    b.pos = a.pos + const Offset(3.5, 0);
    b.safe = 1;
    s.step(1 / 60, const BeastInput(bite: true), foe: idle);
    for (var i = 0; i < 25; i++) {
      s.step(1 / 60, idle, foe: idle);
    }
    expect(b.hp, b.maxHp);
    b.safe = 0;
    s.step(1 / 60, const BeastInput(heavy: true), foe: idle);
    for (var i = 0; i < 40; i++) {
      s.step(1 / 60, idle, foe: idle);
    }
    expect(b.hp, lessThan(b.maxHp));
    expect(s.teams.map((x) => x.length), [1, 1], reason: 'yalnız seçilen dövüşür');
  });

  test('kahramanlar arenada kendi özgün adlarıyla dövüşür', () {
    for (final id in ['superheroes', 'supervillains']) {
      final c = cat.category(id)!;
      for (final i in c.items) {
        final h = HeroLook.of(i.id.split('.').last);
        expect(h, isNotNull, reason: i.id);
        expect(Beast(i, c, 0).name, h!.name);
        expect(c.items.any((x) => x.name.toLowerCase().contains(h.name.toLowerCase())), isFalse, reason: h.name);
      }
    }
  });

  test('güç, büyü, eşya ve masal kartlarının hepsi savaşçı olur; kart düellosu kullanılmaz', () {
    for (final c in cat.categories.where(isPowerCategory)) {
      for (final i in c.items) {
        final b = Beast(i, c, 0);
        expect(b.hero, isNotNull, reason: i.id);
        expect(b.name.length, lessThan(34), reason: b.name);
      }
      expect({for (final i in c.items) Beast(i, c, 0).kit.special}.length, greaterThan(6), reason: c.id);
    }
  });

  testWidgets('maçtan önce seçim: seçtiğin tek dövüşçü çıkar', (t) async {
    Sfx.disabled = true;
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(AppSettings.init);
    final dir = Platform.environment['SHOT_DIR'];
    for (final (id, w, h) in [('strongest_animals', 390.0, 844.0), ('superheroes', 390.0, 844.0), ('legendary_items', 390.0, 844.0), ('insect_army', 320.0, 568.0), ('tale_heroes', 844.0, 390.0)]) {
      t.view
        ..physicalSize = Size(w, h)
        ..devicePixelRatio = 1;
      final c = cat.category(id)!, key = GlobalKey();
      late BuildContext ctx;
      await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(key: ValueKey(id), theme: ThemeData(brightness: Brightness.dark), home: Builder(builder: (x) {
        ctx = x;
        return const SizedBox();
      }))));
      unawaited(showBeastMatch(ctx, category: c, me: team('Ben', c.items.take(5)), rival: team('Rakip', c.items.skip(5).take(5), Colors.blue)));
      Future<void> run(int n) async {
        for (var i = 0; i < n; i++) {
          await t.pump(const Duration(milliseconds: 50));
        }
      }

      Future<void> shot(String n) async {
        if (dir == null) return;
        await t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
          File('$dir/sec_${id}_$n.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
      }

      await run(12);
      await shot('0');
      final pick = find.text(c.items[1].name);
      await t.tap(pick.first);
      await run(40);
      await shot('1');
      await t.tap(find.text('Maça çık'));
      await run(20);
      final sim = (t.state(find.byType(BeastMatchScreen)) as dynamic).sim as BeastSim;
      expect(sim.cur(0).item.id, c.items[1].id);
      expect(t.takeException(), isNull, reason: id);
    }
    t.view.reset();
  });

  testWidgets('güç savaşçıları ekranda', (t) async {
    Sfx.disabled = true;
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(AppSettings.init);
    final dir = Platform.environment['SHOT_DIR'];
    if (dir != null) {
      await t.runAsync(() async {
        for (final (f, files) in [('Inter', ['Inter-700', 'Inter-800', 'Inter-900']), ('Baloo2', ['Baloo2-700', 'Baloo2-800'])]) {
          final l = FontLoader(f);
          for (final x in files) {
            l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$x.ttf').readAsBytesSync())));
          }
          await l.load();
        }
      });
    }
    for (final (n, c) in cat.categories.where(isPowerCategory).indexed) {
      final land = n == 6;
      t.view
        ..physicalSize = land ? const Size(844, 390) : const Size(390, 844)
        ..devicePixelRatio = 1;
      final key = GlobalKey();
      await t.pumpWidget(MaterialApp(home: RepaintBoundary(key: key, child: BeastMatchScreen(key: ValueKey(c.id), category: c, me: team('Ben', c.items.take(5)), rival: team('O', c.items.skip(10).take(5), Colors.blue), seed: 5))));
      for (var i = 0; i < 260; i++) {
        if (i == 230) await (await t.startGesture(t.getCenter(find.byType(GameOrb).first))).up();
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(t.takeException(), isNull, reason: c.id);
      if (dir != null) {
        await t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
          File('$dir/guc_$n.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
      }
    }
    t.view.reset();
  });

  testWidgets('hayvan dövüşü ekranı: dikey, yatay, küçük telefon', (t) async {
    Sfx.disabled = true;
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(AppSettings.init);
    final dir = Platform.environment['SHOT_DIR'];
    if (dir != null) {
      await t.runAsync(() async {
        for (final (f, files) in [('Inter', ['Inter-700', 'Inter-800', 'Inter-900']), ('Baloo2', ['Baloo2-700', 'Baloo2-800'])]) {
          final l = FontLoader(f);
          for (final x in files) {
            l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$x.ttf').readAsBytesSync())));
          }
          await l.load();
        }
      });
    }
    for (final (name, w, h, id) in [('dikey', 390.0, 844.0, 'strongest_animals'), ('kucuk', 320.0, 568.0, 'dinosaurs'), ('kahraman', 390.0, 844.0, 'superheroes'), ('kotu', 844.0, 390.0, 'supervillains'), ('yatay', 844.0, 390.0, 'mythic_creatures'), ('zehir', 390.0, 844.0, 'dangerous_animals'), ('bocek', 844.0, 390.0, 'insect_army')]) {
      t.view
        ..physicalSize = Size(w, h)
        ..devicePixelRatio = 1;
      final c = cat.category(id)!;
      final key = GlobalKey();
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: RepaintBoundary(
            key: key,
            child: BeastMatchScreen(key: ValueKey(name), category: c, me: team(id, c.items.take(5)), rival: team(id, c.items.skip(5).take(5), Colors.blue), seed: 5),
          ),
        ),
      );
      Future<void> shot(String n) async {
        if (dir == null) return;
        await t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
          File('$dir/beast_${name}_$n.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
      }

      for (var i = 0; i < 190; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      await shot('0');
      var n = 0;
      for (var i = 0; i < 520; i++) {
        if (i % 24 == 0) {
          final g = await t.startGesture(t.getCenter(find.byType(GameOrb).at(i % 72 == 48 ? 1 : (i % 120 == 0 ? 2 : 0))));
          await t.pump(const Duration(milliseconds: 16));
          await g.up();
        }
        await t.pump(const Duration(milliseconds: 16));
        if (i % 130 == 60) await shot('${++n}');
      }
      expect(t.takeException(), isNull);
      // Maç sonu kartı
      if (name == 'dikey' || name == 'yatay') {
        for (var i = 0; i < 4200 && find.byType(PixelButton).evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 50));
        }
        await shot('son');
        expect(find.byType(PixelButton), findsOneWidget);
      }
    }
    t.view.reset();
  });
}
