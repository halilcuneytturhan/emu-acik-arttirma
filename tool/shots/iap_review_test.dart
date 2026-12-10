// App Store inceleme ekran görüntüleri (sezon, hediye, teklif/sınırlı, setler):
//   flutter test tool/shots/iap_review_test.dart --update-goldens
import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/store.dart';
import 'package:emu_acik_artirma/screens/season_screen.dart';
import 'package:emu_acik_artirma/screens/shop_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  final l = FontLoader('Inter');
  for (final w in [400, 500, 600, 700, 800, 900]) {
    final f = File('assets/fonts/Inter-$w.ttf');
    if (f.existsSync()) l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  }
  await l.load();
}

Future<void> _setup(WidgetTester t, Widget home) async {
  await t.runAsync(_fonts);
  SharedPreferences.setMockInitialValues({});
  await AppSettings.init();
  Sfx.disabled = true;
  Store.instance.debugSetPrices({
    for (final id in Store.allIds.difference(Store.characterIds))
      id: (Store.listPrices[id] ?? '₺29,99', double.parse((Store.listPrices[id] ?? '29,99').replaceAll(RegExp(r'[^0-9,]'), '').replaceAll(',', '.'))),
    Store.packForestId: ('₺29,99', 29.99),
    Store.packSpaceId: ('₺39,99', 39.99),
  });
  t.view.physicalSize = const Size(1290, 2796);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme().copyWith(textTheme: buildTheme().textTheme.apply(fontFamily: 'Inter')),
    home: home,
  ));
  await _settle(t);
}

Future<void> _settle(WidgetTester t) async {
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _tab(WidgetTester t, String label, {String? scrollTo}) async {
  await t.tap(find.text(label).first);
  await _settle(t);
  if (scrollTo != null) {
    await t.ensureVisible(find.text(scrollTo).first);
    await _settle(t);
  }
}

void main() {
  testWidgets('teklif ve sinirli', (t) async {
    await _setup(t, const ShopScreen());
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/inceleme_teklif_sinirli.png'));
  });
  testWidgets('hediye', (t) async {
    await _setup(t, const ShopScreen());
    await _tab(t, 'Elmas', scrollTo: 'HEDİYE ET');
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/inceleme_hediye.png'));
  });
  for (final (name, file) in [('Orman seti', 'orman'), ('Uzay seti', 'uzay')]) {
    testWidgets('set $file', (t) async {
      await _setup(t, const ShopScreen());
      await _tab(t, 'Karakterler', scrollTo: 'SETLER');
      await t.tap(find.text(name));
      await _settle(t);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/inceleme_set_$file.png'));
    });
  }
  testWidgets('sezon', (t) async {
    await _setup(t, const SeasonScreen());
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/inceleme_sezon.png'));
  });
}
