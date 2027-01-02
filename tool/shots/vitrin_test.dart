// Karakter vitrini: bütün modeller ve mağaza ekranları.
//   flutter test tool/shots/vitrin_test.dart --update-goldens
import 'dart:math';

import 'package:emu_acik_artirma/core/outfit.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:emu_acik_artirma/screens/character_creator_screen.dart';
import 'package:emu_acik_artirma/screens/shop_screen.dart';
import 'package:emu_acik_artirma/screens/wardrobe_screen.dart';
import 'package:emu_acik_artirma/widgets/character_avatar.dart';
import 'package:emu_acik_artirma/widgets/kukla.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'salon_test.dart' show hazirla, resimler;

class _P extends CustomPainter {
  _P(this.k, this.a);
  final Kukla k;
  final double a;

  @override
  void paint(Canvas c, Size s) => k.ciz(c, Offset(s.width / 2, s.height * .93), s.width * .8, a);
  @override
  bool shouldRepaint(_P o) => false;
}

Future<void> bekle(WidgetTester t, [int n = 30]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  Future<void> tablo(WidgetTester t, String ad, List<(EmuCharacter, Outfit, double)> l, {int en = 8, double kutu = 190}) async {
    await hazirla(t, size: Size(en * kutu, (l.length / en).ceil() * kutu * 1.25));
    final ks = <(Kukla, double)>[];
    await t.runAsync(() async {
      for (final (c, o, a) in l) {
        ks.add(((await Kukla.karakter(c, o))!, a));
      }
    });
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: ColoredBox(
        color: const Color(0xFF4A3550),
        child: Wrap(children: [for (final (k, a) in ks) SizedBox(width: kutu, height: kutu * 1.25, child: CustomPaint(painter: _P(k, a)))]),
      ),
    ));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/vitrin_$ad.png'));
  }

  EmuCharacter ch(String id) => characterById(id)!;
  testWidgets('karakterler', (t) => tablo(t, 'karakter', [for (final c in characters) (c, const Outfit(), 0.0), for (final e in [0, 1, 2, 3, 4]) (ch('ozel_ef7b3d_ffe2c8_cat_${e}_1'), const Outfit(), 0.0)], en: 9));
  testWidgets('arkadan', (t) => tablo(t, 'yan', [for (final id in ['kral', 'kizil', 'roket', 'pamuk']) for (final a in [.8, pi / 2, 2.4, pi]) (ch(id), const Outfit(), a)]));
  testWidgets('uçuş', (t) async {
    await hazirla(t, size: const Size(800, 420));
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, home: ColoredBox(color: const Color(0xFF4A3550), child: Row(children: [for (final id in ['kral', 'bip']) CharacterAvatar(ch(id), size: 200, fly: true), for (final id in ['mirnav', 'gece']) CharacterAvatar(ch(id), size: 200, arms: id == 'gece', animate: false)]))));
    await bekle(t);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/vitrin_ucus.png'));
    await t.pumpWidget(const SizedBox());
  });
  for (final s in OutfitSlot.values) {
    testWidgets('giyim ${s.name}', (t) {
      final gor = <String>{};
      final it = [for (final i in outfitItems) if (i.slot == s && gor.add(i.style)) i];
      return tablo(t, 'giyim_${s.name}', [for (final i in it) for (final a in [0.0, s == OutfitSlot.hat ? .9 : .7]) (ch('pamuk'), Outfit({s: i}), a)]);
    });
  }

  Future<void> ekran(WidgetTester t, String ad, Widget w, {double kay = 0}) async {
    await hazirla(t);
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: w));
    await bekle(t, 10);
    await resimler(t);
    if (kay != 0) await t.drag(find.byType(Scrollable).first, Offset(0, -kay));
    await bekle(t, 45);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/vitrin_$ad.png'));
    await t.pumpWidget(const SizedBox());
  }

  testWidgets('mağaza', (t) => ekran(t, 'magaza', const ShopScreen()));
  testWidgets('mağaza alt', (t) => ekran(t, 'magaza2', const ShopScreen(), kay: 1150));
  testWidgets('dolap', (t) => ekran(t, 'dolap', const WardrobeScreen()));
  testWidgets('karakter yap', (t) => ekran(t, 'yap', const CharacterCreatorScreen()));
}
