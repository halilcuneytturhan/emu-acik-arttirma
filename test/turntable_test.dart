import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/core/outfit.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:emu_acik_artirma/widgets/turntable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('vitrindeki karakter 3B kurulur ve parmakla döner', (t) async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    final shoe = outfitItems.firstWhere((i) => i.slot == OutfitSlot.shoes);
    await t.pumpWidget(MaterialApp(
      home: Center(child: SizedBox(width: 340, height: 300, child: Turntable(subject: TurnSubject.character(characters.first, Outfit({OutfitSlot.shoes: shoe})), accent: Colors.orange))),
    ));
    expect(find.text('Döndür'), findsOneWidget);
    for (var i = 0; i < 12; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await t.pump();
    }
    await t.fling(find.byType(Turntable), const Offset(120, 0), 900);
    final w = Stopwatch()..start();
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    debugPrint('kare: ${w.elapsedMilliseconds / 60} ms');
    await t.pump(const Duration(seconds: 1));
    expect(t.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity, 0);
    expect(t.takeException(), isNull);
    // Model kurulurken kapanırsa hata vermez.
    await t.pumpWidget(MaterialApp(home: Turntable(subject: TurnSubject.character(characters[1], const Outfit()), accent: Colors.blue)));
    await t.pumpWidget(const SizedBox());
    await t.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
    await t.pump(const Duration(seconds: 1));
    expect(t.takeException(), isNull);
  });
}
