import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/outfit.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:emu_acik_artirma/screens/wardrobe_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Dolap: alınca çıkan mesaj kartların üstüne binmez, sonra kaybolur', (t) async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    Sfx.disabled = true;
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Wallet.instance.addGems(500);
    await t.pumpWidget(MaterialApp(theme: buildTheme(), home: const WardrobeScreen()));
    await t.pump();
    final item = outfitItems.firstWhere((i) => i.slot == OutfitSlot.hat && !Wardrobe.instance.owns(i));
    await t.tap(find.text(item.trName).first);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.textContaining('${item.trName} al'));
    await t.pump(const Duration(milliseconds: 300));
    final msg = find.text('${item.trName} giyildi');
    expect(msg, findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(t.getRect(find.byType(GridView)).bottom, lessThanOrEqualTo(t.getRect(msg).top));
    if (const bool.fromEnvironment('SHOT')) await expectLater(find.byType(MaterialApp), matchesGoldenFile('../tool/shots/out/dolap.png'));
    await t.pump(const Duration(seconds: 3));
    expect(msg, findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
