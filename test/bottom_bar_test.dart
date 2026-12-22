// Ana sayfa alt barı: dolgu dokunulan sekmeye kayar, dönünce eve gelir.
import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/match/player_look.dart';
import 'package:emu_acik_artirma/screens/setup_screen.dart';
import 'package:emu_acik_artirma/screens/stats_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('dolgu dokunulan sekmede, dönünce ana sayfada', (t) async {
    SharedPreferences.setMockInitialValues({'nickname': 'Kral', 'my_name': 'Kral'});
    await AppSettings.init();
    Sfx.disabled = true;
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
    await t.pumpWidget(MaterialApp(theme: buildTheme(), home: SetupScreen(catalog: catalog)));
    await t.pump(const Duration(milliseconds: 500));
    final fill = find.byKey(const ValueKey('altbar_dolgu'));
    void on(String tip, String why) => expect(t.getCenter(fill).dx, closeTo(t.getCenter(find.byTooltip(tip)).dx, 1), reason: why);
    on('Ana sayfa', 'açılış');
    // Dolgu barın içinde kalır
    final bar = t.getRect(find.ancestor(of: fill, matching: find.byType(LayoutBuilder)).first);
    expect(bar.inflate(0.5).contains(t.getRect(fill).topLeft) && bar.inflate(0.5).contains(t.getRect(fill).bottomRight), isTrue);
    for (final tip in ['İstatistik', 'Kurallar', 'Profil']) {
      await t.tap(find.byTooltip(tip));
      await t.pump();
      await t.pump(const Duration(milliseconds: 140));
      expect((t.getCenter(fill).dx - t.getCenter(find.byTooltip(tip)).dx).abs(), lessThan(40), reason: tip);
      await t.pump(const Duration(milliseconds: 60));
      await t.pump(const Duration(milliseconds: 600));
      if (tip == 'İstatistik') expect(find.byType(StatsScreen), findsOneWidget);
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await t.pump();
      await t.pump(const Duration(milliseconds: 800));
      on('Ana sayfa', '$tip dönüş');
    }
    // Sayfa kayınca bar küçülmez.
    final full = t.getRect(fill);
    await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -200));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(t.getRect(fill), full);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 12));
  });

  test('her saç biçiminin arkası ve yanı çizilir', () {
    for (final h in Hair.values) {
      for (final a in Acc.values) {
        final f = PixelFace(PlayerLook(3, h, 'brown', Beard.full, a));
        expect(f.back, isNotNull);
        expect(f.side, isNotNull);
      }
    }
  });
}
