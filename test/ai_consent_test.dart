// Yapay zekâ hakemi izni (Hakkında). AI_JUDGE açıkken çalışır:
//   flutter test --dart-define=AI_JUDGE=true test/ai_consent_test.dart
import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/legal/legal_screens.dart';
import 'package:emu_acik_artirma/screens/result_screen.dart' show aiJudgeConsentKey;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Hakkında: yapay zekâ izni verilip kapatılabilir', (t) async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
    await t.pumpWidget(MaterialApp(home: AboutScreen(catalog: catalog)));
    if (!AppConfig.aiJudge) {
      expect(find.text('Yapay zekâ hakemi'), findsNothing);
      return;
    }
    expect(find.text('İlk maç sonunda sorulur'), findsOneWidget);
    await t.tap(find.text('Yapay zekâ hakemi'));
    await t.pumpAndSettle();
    expect(find.textContaining('Gemini'), findsOneWidget);
    await t.tap(find.text('İzin ver'));
    await t.pumpAndSettle();
    expect(AppSettings.instance.prefs.getBool(aiJudgeConsentKey), isTrue);
    expect(find.textContaining('İzin verildi'), findsOneWidget);
    await t.tap(find.text('Yapay zekâ hakemi'));
    await t.pumpAndSettle();
    await t.tap(find.text('Kapat'));
    await t.pumpAndSettle();
    expect(AppSettings.instance.prefs.getBool(aiJudgeConsentKey), isFalse);
    expect(find.textContaining('cihazda hesaplanır'), findsOneWidget);
  });
}
