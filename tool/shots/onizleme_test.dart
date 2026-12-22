// Mağazada satın almadan önce kart içi önizleme görüntüleri:
//   flutter test tool/shots/onizleme_test.dart --update-goldens
import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:emu_acik_artirma/screens/shop_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final (file, card, row, size) in [
    ('ayakkabi', 'Ayakkabılar', 'Tavşan Terlik', const Size(393, 852)),
    ('ayakkabi_kucuk', 'Ayakkabılar', 'Yağmur Çizmesi', const Size(320, 568)),
    ('sapka', 'Şapkalar', 'Kovboy Şapkası', const Size(393, 852)),
    ('saat', 'Saatler', 'Klasik Altın', const Size(393, 852)),
    ('gol', 'Gol efektleri', null, const Size(393, 852)),
    ('top', 'Toplar', null, const Size(393, 852)),
    ('forma', 'Formalar', 'Ateş', const Size(393, 852)),
    ('cerceve', 'Profil', 'Alev çerçeve', const Size(393, 852)),
    ('jeton', 'Jeton', '1 jeton', const Size(393, 852)),
    ('firsat', 'Günün fırsatı', null, const Size(393, 852)),
  ]) {
    testWidgets('önizleme $file', (t) async {
      await t.runAsync(() async {
        final l = FontLoader('Baloo2');
        for (final e in Directory('assets/fonts').listSync().whereType<File>().where((f) => f.path.contains('Baloo'))) {
          l.addFont(Future.value(ByteData.sublistView(e.readAsBytesSync())));
        }
        await l.load();
      });
      SharedPreferences.setMockInitialValues({for (final k in ['tour_shop', 'tut_shop', 'shop_tour']) k: true});
      await AppSettings.init();
      Sfx.disabled = true;
      Wallet.instance.addGems(500);
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: const ShopScreen()));
      await t.pump(const Duration(milliseconds: 300));
      final box = find.text(card);
      final list = t.state<ScrollableState>(find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first).position;
      for (var i = 0; i < 60 && box.evaluate().isEmpty; i++) {
        list.jumpTo((list.pixels + 300).clamp(0, list.maxScrollExtent));
        await t.pump(const Duration(milliseconds: 50));
      }
      await t.ensureVisible(box);
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(box);
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      if (row != null) {
        await t.ensureVisible(find.text(row));
        await t.pump();
        await t.tap(find.text(row));
      } else if (file != 'firsat') {
        await t.tap(find.textContaining(' elmas').first);
      }
      await t.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      // Dönen model ayrı iş parçacığında kurulur: gerçek zaman ve kare sırayla ilerler.
      for (var i = 0; i < 12; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
        await t.pump();
      }
      for (var i = 0; i < 50; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(find.text('Vazgeç'), findsOneWidget);
      expect(find.text('Al'), findsOneWidget);
      expect(Wallet.instance.gems, greaterThanOrEqualTo(500));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/onizleme_$file.png'));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  }
}
