// Dönen vitrinin farklı açıları:
//   flutter test tool/shots/turntable_test.dart --update-goldens
import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/core/ball_skin.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:emu_acik_artirma/core/outfit.dart';
import 'package:emu_acik_artirma/match/kit.dart';
import 'package:emu_acik_artirma/widgets/character_avatar.dart';
import 'package:emu_acik_artirma/widgets/turntable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('dönen vitrin açıları', (t) async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    OutfitItem it(String n) => outfitItems.firstWhere((i) => i.trName == n);
    EmuCharacter ch(String kind) => characters.firstWhere((c) => c.kind == kind);
    final subjects = [
      TurnSubject.character(ch('bunny'), Outfit({OutfitSlot.shoes: it('Tavşan Terlik')})),
      TurnSubject.character(ch('bear'), Outfit({OutfitSlot.hat: it('Kovboy Şapkası'), OutfitSlot.shoes: it('Damalı Kaykay')})),
      TurnSubject.character(ch('cat'), Outfit({OutfitSlot.hat: it('Düz Siperlik (Kırmızı)'), OutfitSlot.watch: it('Klasik Altın')})),
      TurnSubject(id: 'ball', paint: (c, _) => paintBallSkin(c, const Offset(200, 212), 140, 0, ballSkins[0])),
      TurnSubject(id: 'kit', depth: 0.5, paint: (c, l) {
        if (l == CharLayer.back) {
          c.translate(400, 0);
          c.scale(-1, 1);
        }
        kitSets[1].kit.paintShirt(c, const Rect.fromLTWH(50, 40, 300, 310), numberText: '10');
      }),
    ];
    t.view.physicalSize = const Size(1500, 1500);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: ColoredBox(
          color: const Color(0xFF101018),
          child: GridView.count(crossAxisCount: 5, children: [
            for (var a = 0; a < 5; a++)
              for (final s in subjects) Turntable(key: ValueKey((a, s.id)), subject: s, accent: const Color(0xFFFFB03A), hint: false),
          ]),
        ),
      ),
    ));
    // Modeller ayrı iş parçacığında kurulur: gerçek zaman ve kare sırayla ilerler.
    for (var i = 0; i < 30; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await t.pump();
    }
    // Parmakla çevir: her satır başka açıda.
    for (var a = 1; a < 5; a++) {
      for (final s in subjects) {
        final g = await t.startGesture(t.getCenter(find.byKey(ValueKey((a, s.id)))));
        await g.moveBy(const Offset(20, 0));
        await g.moveBy(Offset(const [0.0, 0.7, 1.57, 2.4, 3.14][a] / 0.013, 0));
      }
    }
    await t.pump();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/turntable.png'));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
