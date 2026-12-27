// EMU Karakterleri: açık artırmadaki kendi karakterlerimiz ve ada kapışması.
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/l10n/en_strings.dart';
import 'package:emu_acik_artirma/match/beast_match.dart';
import 'package:emu_acik_artirma/match/football_match.dart' show MatchTeam;
import 'package:emu_acik_artirma/widgets/character_duel.dart';
import 'package:emu_acik_artirma/widgets/game_orb.dart';
import 'package:emu_acik_artirma/widgets/game_tutorial.dart' show PixelButton;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final cat = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync()), c = cat.category('emu_characters')!;
  Item item(String id) => c.items.firstWhere((i) => i.id == 'emu_characters.$id');
  MatchTeam team(Iterable<Item> items, [Color col = Colors.amber]) => MatchTeam(name: 'T', color: col, formation: Formation.all.first, arena: true, items: items.toList());
  double pow(Item i) => c.criteria.where((k) => !k.computed).fold(0.0, (a, k) => a + (i.scores[k.key] ?? 5) * k.weight);

  setUp(() async {
    Sfx.disabled = true;
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
  });

  test('mağazadaki her karakter açık artırmada: resmi, hareketi ve İngilizcesi var', () {
    expect({for (final i in c.items) i.id.split('.').last}, {for (final x in characters) x.id});
    final specials = <String>{};
    for (final i in c.items) {
      final b = Beast(i, c, 0);
      expect(i.trName, characterById(b.id)!.trName);
      expect(b.emu, isNotNull);
      expect(File(i.image!.asset).existsSync(), isTrue, reason: i.id);
      expect(enStrings, contains(b.kit.special));
      expect(specials.add(b.kit.special), isTrue, reason: 'özel hareket yalnız ona ait');
    }
  });

  test('parayla güç satılmaz: bedava karakterler paralılardan zayıf değil', () {
    double avg(Iterable<Item> l) => l.fold(0.0, (a, i) => a + pow(i)) / l.length;
    bool free(Item i) => characterById(i.id.split('.').last)!.pack == packStarter;
    expect(avg(c.items.where(free)), greaterThanOrEqualTo(avg(c.items.where((i) => !free(i)))));
  });

  test('kapışma biter; güçlü takım daha çok kazanır, tek özel hareket üstün değil', () {
    (int, int) play(List<Item> a, List<Item> b, int seed) {
      final s = BeastSim(c, team(a), team(b), seed: seed), r = Random(seed + 99);
      var t = 0.0, think = 0.0;
      while (!s.over && t < 400) {
        think -= 1 / 60;
        final me = s.cur(0), d = s.cur(1).pos - me.pos, n = d / max(.01, d.distance), gap = d.distance - (me.look.reach + s.cur(1).look.reach) * .76;
        var inp = BeastInput(joy: gap > .3 ? n : Offset.zero);
        if (think <= 0) {
          think = .35 + r.nextDouble() * .3;
          inp = BeastInput(joy: n, bite: gap < .8 && r.nextDouble() < .6, heavy: r.nextDouble() < .15, special: me.power >= 1, dodge: r.nextDouble() < .08);
        }
        s.step(1 / 60, inp);
        t += 1 / 60;
      }
      expect(s.over, isTrue);
      return s.result();
    }

    final list = [...c.items]..sort((a, b) => pow(b).compareTo(pow(a)));
    var strong = 0, weak = 0;
    for (var i = 0; i < 12; i++) {
      final x = play(list.take(5).toList(), list.skip(25).toList(), i), y = play(list.skip(25).toList(), list.take(5).toList(), i);
      if (x.$1 > x.$2) strong++;
      if (y.$1 > y.$2) weak++;
    }
    debugPrint('güçlü $strong/12, zayıf $weak/12');
    expect(strong, greaterThan(weak + 3));
    // Aynı puanla yalnız özel hareketler yarışır.
    final by = <BeastPower, (int, int)>{};
    Item same(Item i) => Item(id: i.id, categoryId: i.categoryId, name: i.name, description: '', hint: '', scores: {for (final k in c.criteria) k.key: 7}, role: i.role);
    final one = <BeastPower, Item>{for (final i in c.items) Beast(i, c, 0).kit.power: same(i)};
    for (final a in one.entries) {
      for (final b in one.entries) {
        if (a.key == b.key) continue;
        for (var k = 0; k < 8; k++) {
          final r = play([a.value], [b.value], k * 31 + a.key.index * 7 + b.key.index), w = r.$1 > r.$2 ? a.key : b.key;
          for (final p in [a.key, b.key]) {
            final v = by[p] ?? (0, 0);
            by[p] = (v.$1 + (p == w ? 1 : 0), v.$2 + 1);
          }
        }
      }
    }
    for (final e in by.entries) {
      debugPrint('${e.key.name}: %${100 * e.value.$1 ~/ e.value.$2}');
      expect(e.value.$1 / e.value.$2, inInclusiveRange(.3, .7), reason: e.key.name);
    }
  });

  testWidgets('ada kapışması ekranı; sahip olmadığın yıldız önerilir', (t) async {
    final dir = Platform.environment['SHOT_DIR'];
    await t.runAsync(() async {
      for (final (f, files) in [('Inter', ['Inter-800']), ('Baloo2', ['Baloo2-800'])]) {
        final l = FontLoader(f);
        for (final x in files) {
          l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$x.ttf').readAsBytesSync())));
        }
        await l.load();
      }
    });
    final mine = [for (final id in ['kor', 'pamuk', 'roket', 'dalga', 'buzul']) item(id)];
    final foes = [for (final id in ['vrak', 'neon', 'gece', 'kral', 'sakura']) item(id)];
    for (final (name, w, h) in [('dikey', 390.0, 844.0), ('kucuk', 320.0, 568.0), ('yatay', 844.0, 390.0)]) {
      t.view
        ..physicalSize = Size(w, h)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final key = GlobalKey();
      MatchCheer.star = null;
      await t.pumpWidget(MaterialApp(theme: ThemeData(brightness: Brightness.dark), home: RepaintBoundary(key: key, child: BeastMatchScreen(key: ValueKey(name), category: c, me: team(mine), rival: team(foes, Colors.blue), seed: 5))));
      var n = 0;
      Future<void> shot() async {
        n++;
        if (dir == null) return;
        await t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
          File('$dir/emu_${name}_$n.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
      }

      for (var i = 0; i < 175; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      await shot();
      for (var i = 0; i < 500; i++) {
        if (i % 24 == 0) {
          final g = await t.startGesture(t.getCenter(find.byType(GameOrb).at(i % 72 == 48 ? 1 : (i % 120 == 0 ? 2 : 0))));
          await t.pump(const Duration(milliseconds: 16));
          await g.up();
        }
        await t.pump(const Duration(milliseconds: 16));
        if (i % 82 == 60) await shot();
      }
      expect(t.takeException(), isNull);
      for (var i = 0; i < 4200 && find.byType(PixelButton).evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      await shot();
      expect(find.byType(PixelButton), findsOneWidget);
      expect(MatchCheer.star, isNotNull);
      expect(MatchCheer.star!.id, isNot('pamuk'));
      expect(CharacterOffer.pick(characterById('mirnav')!, MatchCheer.star)!.id, MatchCheer.star!.id);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
    }
  });
}
