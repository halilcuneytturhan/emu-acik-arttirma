// EMU Karakterleri dövüşü: bütün duruşlar, seçim ekranı pozu ve maçtan anlar.
//   flutter test tool/shots/dovus_test.dart --update-goldens
import 'dart:io';
import 'dart:math';

import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/core/outfit.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/emu_match.dart';
import 'package:emu_acik_artirma/match/football_match.dart' show MatchTeam;
import 'package:emu_acik_artirma/match/view3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'salon_test.dart' show hazirla, resimler;

class _D extends CustomPainter {
  _D(this.l);
  final List<(EmuFighter, double, bool)> l;
  @override
  void paint(Canvas c, Size s) {
    const en = 8, k = 190.0;
    for (final (i, (f, a, win)) in l.indexed) {
      final at = Offset((i % en + .5) * k, (i ~/ en + .86) * k * 1.25);
      paintEmu(c, Cam3D(focus: Offset.zero, forward: Offset(cos(a), sin(a)), pitch: .25, dist: 40, focal: 40 * 40, center: at), f, 1, win: win);
    }
  }

  @override
  bool shouldRepaint(_D o) => true;
}

void main() {
  final cat = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync()), c = cat.category('emu_characters')!;
  EmuFighter f(String id, [void Function(EmuFighter)? g]) {
    final b = EmuFighter(c.items.firstWhere((i) => i.id == 'emu_characters.$id'), c, 0);
    g?.call(b);
    return b;
  }

  testWidgets('duruşlar', (t) async {
    await hazirla(t, size: const Size(8 * 190, 4 * 237.5));
    void Function(EmuFighter) act(EmuAct a, double q, [int st = 0]) => (b) => b
      ..act = a
      ..len = .5
      ..t = q * .5
      ..stage = st;
    final hepsi = Outfit({for (final s in OutfitSlot.values) s: outfitItems.where((i) => i.slot == s).skip(1).first});
    final l = <(EmuFighter, double, bool)>[
      for (final id in ['pamuk', 'kral', 'roket', 'vrak', 'altin_bip', 'gece', 'simsek', 'zibo']) (f(id), pi - .55, false),
      (f('kizil', act(EmuAct.jab, .37)), pi - .9, false),
      (f('kizil', act(EmuAct.jab, .37, 1)), pi - .9, false),
      (f('kizil', act(EmuAct.jab, .6, 2)), pi - .9, false),
      (f('tarcin', act(EmuAct.guard, .5)), pi - .7, false),
      (f('mirnav', act(EmuAct.heavy, .72)), pi - 1.1, false),
      (f('mirnav', act(EmuAct.heavy, .72, 1)), pi - 1.1, false),
      (f('bulut', act(EmuAct.dodge, .3)), pi - 1.2, false),
      (f('kor', act(EmuAct.hurt, .5)), pi - .7, false),
      (f('fistik', act(EmuAct.shoot, .5)), pi - 1.2, false),
      (f('duman', act(EmuAct.down, .3)), pi - 1.2, false),
      (f('pamuk'), pi - .2, true),
      (f('mercan'), pi - .2, true),
      (f('kral', act(EmuAct.jab, .37)), .5, false),
      (f('lokum', (b) => b.flash = .1), pi - .55, false),
      (f('inci', (b) => b.fx[EmuFx.freeze] = 2), pi - .55, false),
      (f('pamuk', (b) => b.outfit = hepsi), pi - .55, false),
    ];
    for (final (b, _, _) in l) {
      await t.runAsync(() async {
        emuKukla(b);
        for (var i = 0; i < 40 && emuKukla(b) == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
    }
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, home: ColoredBox(color: const Color(0xFF6E8FB8), child: CustomPaint(size: Size.infinite, painter: _D(l)))));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/dovus_durus.png'));
  });

  for (final (ad, s) in [('dikey', const Size(390, 844)), ('yatay', const Size(844, 390))]) {
    testWidgets('maç $ad', (t) async {
      await hazirla(t, size: s);
      MatchTeam team(List<String> l, Color col) => MatchTeam(name: 'T', color: col, formation: Formation.all.first, arena: true, items: [for (final id in l) c.items.firstWhere((i) => i.id == 'emu_characters.$id')]);
      await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(brightness: Brightness.dark), home: EmuMatchScreen(category: c, me: team(['kor'], Colors.amber), rival: team(['pamuk'], Colors.blue), seed: 5)));
      for (var i = 0; i < 20; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await t.pump(const Duration(milliseconds: 16));
      }
      await resimler(t);
      for (var i = 0; i < 330; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/dovus_$ad.png'));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    });
  }
}
