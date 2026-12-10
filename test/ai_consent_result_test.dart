// Maç sonunda yapay zekâ hakemi izni bir kez sorulur:
//   flutter test --dart-define=AI_JUDGE=true test/ai_consent_result_test.dart
import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/local_session.dart';
import 'package:emu_acik_artirma/screens/result_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());

  Future<LocalSession> finishedMatch() async {
    final s = LocalSession.start(
      catalog: catalog,
      category: catalog.categories.first,
      players: [LocalPlayer(name: 'A'), LocalPlayer(name: 'B')],
      mystery: false,
    );
    for (var i = 0; i < 5000 && !s.finished; i++) {
      if (s.needsHandoff) s.confirmHandoff();
      final t = s.turn;
      if (!s.canAct || t == null) continue;
      if (s.highBidder != t && s.price + 1 <= s.maxBid(t)) {
        await s.bid(s.price + 1);
      } else {
        await s.pass();
      }
    }
    expect(s.finished, isTrue);
    return s;
  }

  for (final allow in [true, false]) {
    testWidgets('maç sonu izin: ${allow ? 'izin ver' : 'cihazda hesapla'}', (t) async {
      SharedPreferences.setMockInitialValues({});
      await AppSettings.init();
      Sfx.disabled = true;
      t.view.physicalSize = const Size(1170, 2532);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final s = await t.runAsync(finishedMatch);
      await t.pumpWidget(MaterialApp(home: ResultScreen(session: s!, isLocal: true)));
      await t.pump();
      await t.pump();
      if (!AppConfig.aiJudge) {
        expect(find.text('İzin ver'), findsNothing);
        return;
      }
      expect(find.textContaining('Gemini'), findsOneWidget);
      await t.tap(find.text(allow ? 'İzin ver' : 'Cihazda hesapla'));
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(AppSettings.instance.prefs.getBool(aiJudgeConsentKey), allow);
      // Sunucu yok: her iki durumda da sonuç cihazda hesaplanıp gösterilir.
      expect(s!.verdict, isNotNull);
      // İkinci maçta tekrar sorulmaz.
      await t.pumpWidget(const SizedBox());
      final s2 = await t.runAsync(finishedMatch);
      await t.pumpWidget(MaterialApp(home: ResultScreen(session: s2!, isLocal: true)));
      await t.pump();
      await t.pump();
      expect(find.textContaining('Gemini'), findsNothing);
      await t.pumpWidget(const SizedBox());
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
    });
  }
}
