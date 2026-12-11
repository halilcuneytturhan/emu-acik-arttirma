import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/bot.dart';
import 'package:emu_acik_artirma/game/local_session.dart';
import 'package:emu_acik_artirma/onboarding/coach.dart';
import 'package:emu_acik_artirma/screens/auction_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());

  testWidgets('Mod tanıtımı açıkken oyun durur; bitince devam eder', (t) async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    Sfx.disabled = true;
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = LocalSession.start(
      catalog: catalog,
      category: catalog.category('pets')!,
      players: const [LocalPlayer(name: 'Sen'), LocalPlayer(name: 'Bot', bot: BotLevel.easy)],
      mystery: false,
    );
    await t.pumpWidget(MaterialApp(theme: buildTheme(), home: AuctionScreen(session: s, isLocal: true)));
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(CoachOverlay), findsOneWidget);
    // Tanıtım açıkken uzun süre beklense de hiçbir satış olmaz.
    final lot = s.lotIndex;
    for (var i = 0; i < 300; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(s.lotIndex, lot);
    expect(find.byType(CoachOverlay), findsOneWidget);
    // Tanıtım geçilince oyun akar.
    await t.tap(find.text('Tanıtımı geç'));
    for (var i = 0; i < 400 && s.lotIndex == lot; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(CoachOverlay), findsNothing);
    expect(s.lotIndex, greaterThan(lot));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });
}
