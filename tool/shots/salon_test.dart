// Müzayede salonu görünümü: ana ekran, maç ve satış anı.
//   flutter test tool/shots/salon_test.dart --update-goldens
import 'dart:convert';
import 'dart:io';

import 'package:emu_acik_artirma/app/app.dart';
import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/app/game_setup.dart';
import 'package:emu_acik_artirma/game/local_session.dart';
import 'package:emu_acik_artirma/screens/auction_screen.dart';
import 'package:emu_acik_artirma/widgets/common.dart';
import 'package:emu_acik_artirma/widgets/game_tutorial.dart';
import 'package:emu_acik_artirma/widgets/pixel_dialog.dart';
import 'package:emu_acik_artirma/widgets/salon.dart';
import 'package:emu_acik_artirma/widgets/sprites.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> hazirla(WidgetTester t, {String palette = 'siyahaltin', Size size = const Size(390, 844)}) async {
  await t.runAsync(() async {
    for (final ad in ['Inter', 'Baloo2']) {
      final l = FontLoader(ad);
      for (final f in Directory('assets/fonts').listSync().whereType<File>().where((f) => f.path.contains(ad) && f.path.endsWith('ttf'))) {
        l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
      await l.load();
    }
    await Salon.instance.load();
  });
  SharedPreferences.setMockInitialValues({
    'palette': palette,
    for (final k in ['tour_shop', 'tour_list', 'tour_normal', 'tour_mystery', 'tut_shop', 'tut_list', 'tut_normal']) k: true,
  });
  await AppSettings.init();
  Sfx.disabled = true;
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  t.view.padding = const FakeViewPadding(top: 94, bottom: 68); // çentikli telefon
  addTearDown(t.view.reset);
}

Future<void> resimler(WidgetTester t) => t.runAsync(() async {
  for (final e in find.byType(Image).evaluate()) {
    await precacheImage((e.widget as Image).image, e);
  }
});

void _bos() {}

void main() {
  final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  for (final p in ['siyahaltin', 'bordo', 'mavi', 'zumrut']) {
    testWidgets('ana $p', (t) async {
      await hazirla(t, palette: p);
      await t.pumpWidget(EmuApp(skipIntro: true, catalog: catalog));
      await t.pump(const Duration(seconds: 1));
      await resimler(t);
      await t.pump(const Duration(seconds: 1));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/salon_ana_$p.png'));
    });
  }

  // Pencere, düğme, yazı kutusu ve geri sayım harfleri tek ekranda.
  testWidgets('parçalar', (t) async {
    await hazirla(t);
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: Scaffold(
        body: TexturedSurface(
          theme: const GroupTheme(Color(0xFF6B1424), Color(0xFF1A0408), Color(0xFFE3A0AA), Color(0xFF2A050C)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const PixelText('321', height: 90),
            const PixelText('BAŞLA!', height: 60),
            const PixelText('EMU PRO', height: 40),
            const SizedBox(height: 300, child: PixelAlertDialog(title: Text('Maçtan çık?'), content: Text('Çıkarsan rakibin kazanır.'), actions: [TextButton(onPressed: null, child: Text('Vazgeç')), FilledButton(onPressed: _bos, child: Text('Çık'))])),
            const PixelCloseButton(),
            const Padding(padding: EdgeInsets.all(24), child: TextField(decoration: InputDecoration(hintText: 'Oda kodu'))),
          ]),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/salon_parca.png'));
  });

  for (final (ad, cat, n, liste, tablo) in [
    ('tablo2', 'superlig_best', 2, true, true),
    ('liste2', 'classic_cars', 2, true, false),
    ('kadro2', 'superlig_best', 2, false, false),
    ('kadro4', 'fastest_animals', 4, false, false),
    ('kadro3', 'inventions', 3, false, false),
  ]) {
    testWidgets('maç $ad', (t) async {
      await hazirla(t);
      GameSetup.instance.tableStyle = tablo;
      final s0 = LocalSession.start(
        catalog: catalog,
        category: catalog.category(cat)!,
        players: [for (var i = 0; i < n; i++) LocalPlayer(name: 'Oyuncu ${i + 1}')],
        mystery: false,
        list: liste,
      );
      final prefs = AppSettings.instance.prefs;
      final key = prefs.getKeys().firstWhere((k) => k.startsWith('local_match'));
      final j = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
      final st = j['state'] as Map<String, dynamic>;
      final lots = (st['lots'] as List).cast<String>();
      var k = 1;
      for (final p in st['players'] as List) {
        final picks = [for (var x = 0; x < 2; x++) lots[k++]];
        p['picks'] = picks;
        p['prices'] = [for (final _ in picks) 3];
        p['budget'] = 14;
      }
      await prefs.setString(key, jsonEncode(j));
      final s = LocalSession.restore(catalog)!;
      await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: AuctionScreen(session: s, isLocal: true)));
      await resimler(t);
      await t.pump(const Duration(milliseconds: 1000));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/salon_${ad}_0.png'));
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 500));
      }
      await resimler(t);
      if (s.needsHandoff) s.confirmHandoff();
      for (var i = 0; i < 4 && find.text('Tanıtımı geç').evaluate().isNotEmpty; i++) {
        await t.tap(find.text('Tanıtımı geç'));
        await t.pump(const Duration(milliseconds: 500));
      }
      await t.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/salon_${ad}_1.png'));
      // Teklif ver, sayaç dolsun, tokmak insin.
      final plus = find.text('+1 EMU');
      if (plus.evaluate().isNotEmpty) {
        await t.tapAt(t.getCenter(plus) - const Offset(0, 50));
        for (var i = 0; i < 400 && find.byType(TokmakVurusu).evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 50));
          if (s.needsHandoff) s.confirmHandoff();
        }
        if (find.byType(TokmakVurusu).evaluate().isNotEmpty) {
          for (final (i, ms) in [(2, 60), (3, 130)]) {
            await t.pump(Duration(milliseconds: ms));
            await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/salon_${ad}_$i.png'));
          }
        }
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
      s0.dispose();
    });
  }
}
