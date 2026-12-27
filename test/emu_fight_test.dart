// EMU Karakterleri: açık artırmadaki kendi karakterlerimiz ve ada kapışması.
import 'dart:convert';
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
import 'package:emu_acik_artirma/match/emu_match.dart';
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

  test('mağazadaki her karakter açık artırmada: resmi, kendine özel gücü ve İngilizcesi var', () {
    expect({for (final i in c.items) i.id.split('.').last}, {for (final x in characters) x.id});
    expect(emuKits.keys.toSet(), {for (final x in characters) x.id});
    expect({for (final k in emuKits.values) k.name}.length, 30, reason: 'güç yalnız ona ait');
    for (final i in c.items) {
      final b = EmuFighter(i, c, 0);
      expect(i.trName, b.c.trName);
      expect(File(i.image!.asset).existsSync(), isTrue, reason: i.id);
      expect(enStrings, contains(b.kit.name));
      expect(enStrings, contains(b.kit.desc));
      expect(i.description, b.kit.desc, reason: 'kartta yazan güç gerçek güç');
    }
  });

  test('her güç rakibi etkiler ya da canını azaltır', () {
    for (final i in c.items) {
      final s = EmuSim(c, team([i]), team([item(i.id.endsWith('tarcin') ? 'pamuk' : 'tarcin')]), seed: 4)..intro = .01;
      s.step(.02, const EmuInput(), foe: const EmuInput());
      s.cur(0)
        ..pos = EmuSim.center - const Offset(1.6, 0)
        ..power = 1;
      s.cur(1).pos = EmuSim.center + const Offset(1.6, 0);
      final hp = s.cur(1).hp, mine = s.cur(0).hp;
      s.step(1 / 60, const EmuInput(power: true), foe: const EmuInput());
      expect(s.cur(0).act, EmuAct.power, reason: i.id);
      expect(s.cur(0).power, lessThan(.1));
      var low = hp, touched = false;
      for (var k = 0; k < 240; k++) {
        s.step(1 / 60, const EmuInput(), foe: const EmuInput());
        low = min(low, s.cur(1).hp);
        touched |= s.cur(1).fx.isNotEmpty || s.cur(0).fx.isNotEmpty;
      }
      expect(low < hp || touched, isTrue, reason: i.id);
      expect(s.cur(0).hp, greaterThanOrEqualTo(mine), reason: i.id);
    }
  });

  EmuSim duel() {
    final s = EmuSim(c, team([item('mirnav')]), team([item('tarcin')]), seed: 2)..intro = .01;
    s.step(.02, const EmuInput(), foe: const EmuInput());
    s.cur(0).pos = EmuSim.center - const Offset(1.4, 0);
    s.cur(1).pos = EmuSim.center + const Offset(1.4, 0);
    s.step(.02, const EmuInput(), foe: const EmuInput());
    return s;
  }

  test('üç yumruk zinciri rakibi havaya kaldırır', () {
    final s = duel();
    var top = 0.0, combo = 0;
    for (var k = 0; k < 90; k++) {
      s.step(1 / 60, EmuInput(jab: k < 50 && k % 6 == 0), foe: const EmuInput());
      top = max(top, s.cur(1).z);
      combo = max(combo, s.cur(0).combo);
    }
    expect(combo, greaterThanOrEqualTo(3));
    expect(top, greaterThan(.8));
  });

  test('kalkan korur, tam zamanında açılan sersemletir, tekme kırar', () {
    var s = duel();
    for (var k = 0; k < 60; k++) {
      s.step(1 / 60, EmuInput(jab: k == 30), foe: const EmuInput(guard: true));
    }
    expect(s.cur(1).hp, greaterThan(s.cur(1).maxHp - 2));
    s = duel();
    for (var k = 0; k < 20; k++) {
      s.step(1 / 60, EmuInput(jab: k == 0), foe: EmuInput(guard: k > 0));
    }
    expect(s.cur(0).has(EmuFx.stun), isTrue);
    expect(s.cur(1).hp, s.cur(1).maxHp);
    s = duel();
    for (var k = 0; k < 60; k++) {
      s.step(1 / 60, EmuInput(heavy: k == 30), foe: const EmuInput(guard: true));
    }
    expect(s.cur(1).has(EmuFx.stun), isTrue);
  });

  test('yere alma kalkanı tanımaz; üstteki vurur, alttaki art arda basınca kurtulur', () {
    int held(bool mash) {
      final s = duel();
      var n = 0;
      for (var k = 0; k < 300; k++) {
        s.step(1 / 60, EmuInput(take: k == 30, jab: k > 60 && k % 5 == 0), foe: EmuInput(guard: k < 40, jab: mash && k % 8 == 0));
        if (s.cur(1).act == EmuAct.pinned) n++;
      }
      expect(s.cur(1).hp, lessThan(s.cur(1).maxHp - 3));
      return n;
    }

    final still = held(false), mashed = held(true);
    expect(still, greaterThan(60));
    expect(mashed, lessThan(still - 20));
  });

  test('üç raunt: arada nefeslenilir, çok raunt alan kazanır', () {
    final s = duel()..left = .05;
    s.cur(0).dealt = 20;
    for (var k = 0; k < 10; k++) {
      s.step(1 / 60, const EmuInput(), foe: const EmuInput());
    }
    expect(s.score, (1, 0));
    expect(s.rest, greaterThan(0));
    for (var r = 0; r < 2; r++) {
      for (var k = 0; k < 240; k++) {
        s.step(1 / 60, const EmuInput(), foe: const EmuInput());
      }
      s.left = .01;
      s.step(.05, const EmuInput(), foe: const EmuInput());
    }
    expect(s.over && s.byTime, isTrue);
    final r = s.result();
    expect(r.$1 + r.$2, 3);
  });

  test('kenarda savrulan adadan düşer, canı azalır ve geri döner; yürüyen düşmez', () {
    final s = duel();
    s.cur(1).pos = EmuSim.center + const Offset(10, 0);
    s.cur(0).pos = EmuSim.center + const Offset(7.4, 0);
    final hp = s.cur(1).hp;
    var fell = false;
    for (var k = 0; k < 120; k++) {
      s.step(1 / 60, EmuInput(heavy: k == 1), foe: const EmuInput());
      fell |= s.cur(1).act == EmuAct.fall;
    }
    expect(fell, isTrue);
    expect(s.cur(1).hp, lessThan(hp - s.cur(1).maxHp * .15));
    expect((s.cur(1).pos - EmuSim.center).distance, lessThan(EmuSim.radius));
    for (var k = 0; k < 200; k++) {
      s.step(1 / 60, const EmuInput(joy: Offset(-1, 0)), foe: const EmuInput());
      expect(s.cur(0).act, isNot(EmuAct.fall));
    }
  });

  test('parayla güç satılmaz: bedava karakterler paralılardan zayıf değil', () {
    double avg(Iterable<Item> l) => l.fold(0.0, (a, i) => a + pow(i)) / l.length;
    bool free(Item i) => characterById(i.id.split('.').last)!.pack == packStarter;
    expect(avg(c.items.where(free)), greaterThanOrEqualTo(avg(c.items.where((i) => !free(i)))));
  });

  test('kapışma biter; güçlü karakter daha çok kazanır', () {
    final list = [...c.items]..sort((a, b) => pow(b).compareTo(pow(a)));
    var strong = 0;
    for (var i = 0; i < 24; i++) {
      final a = [list[i % 5]], b = [list[29 - i % 5]];
      final s = EmuSim(c, team(i.isEven ? a : b), team(i.isEven ? b : a), seed: i)..effects = false;
      while (!s.over) {
        s.step(1 / 45, null);
        s.events.clear();
      }
      expect(s.time, lessThan(230));
      final r = s.result();
      if ((r.$1 > r.$2) == i.isEven) strong++;
    }
    debugPrint('güçlü karakter $strong/24');
    expect(strong, inInclusiveRange(16, 24));
  });

  test('denge: puan eşitken 30 güçten hiçbiri öne geçmez, paralı üstün değildir', () {
    final j = jsonDecode(File('assets/data/catalog.json').readAsStringSync()) as Map<String, dynamic>;
    for (final x in (j['categories'] as List).where((x) => x['id'] == 'emu_characters')) {
      for (final i in x['items'] as List) {
        i['role'] = 'Vurucu';
        i['s'] = {for (final k in (i['s'] as Map).keys) k: 7};
      }
    }
    final flat = Catalog.fromJsonString(jsonEncode(j)).category('emu_characters')!, l = flat.items, win = List.filled(30, 0);
    const rounds = 3;
    for (var a = 0; a < 30; a++) {
      for (var b = 0; b < 30; b++) {
        if (a == b) continue;
        for (var r = 0; r < rounds; r++) {
          final s = EmuSim(flat, team([l[a]]), team([l[b]]), seed: a * 997 + b * 31 + r)..effects = false;
          while (!s.over) {
            s.step(1 / 45, null);
            s.events.clear();
          }
          final x = s.result();
          win[x.$1 > x.$2 ? a : b]++;
        }
      }
    }
    double rate(int i) => win[i] / (29 * 2 * rounds);
    debugPrint([for (var i = 0; i < 30; i++) '${l[i].name} %${(rate(i) * 100).round()}'].join(', '));
    var free = 0.0, nf = 0, paid = 0.0;
    for (var i = 0; i < 30; i++) {
      expect(rate(i), inInclusiveRange(.36, .64), reason: l[i].name);
      if (characterById(l[i].id.split('.').last)!.pack == packStarter) {
        free += rate(i);
        nf++;
      } else {
        paid += rate(i);
      }
    }
    expect(free / nf, greaterThan(paid / (30 - nf) - .05));
  }, timeout: const Timeout(Duration(minutes: 3)));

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
      await t.pumpWidget(MaterialApp(theme: ThemeData(brightness: Brightness.dark), home: RepaintBoundary(key: key, child: EmuMatchScreen(key: ValueKey(name), category: c, me: team(mine), rival: team(foes, Colors.blue), seed: 5))));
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
        if (i % 14 == 0) {
          final g = await t.startGesture(t.getCenter(find.byType(GameOrb).at(i % 70 == 56 ? 1 : (i % 98 == 0 ? 2 : (i % 112 == 42 ? 3 : 0)))));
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
