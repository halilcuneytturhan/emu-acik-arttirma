import 'package:emu_acik_artirma/core/ball_skin.dart';
import 'package:emu_acik_artirma/core/goal_fx.dart';
import 'package:emu_acik_artirma/core/outfit.dart';
import 'package:emu_acik_artirma/core/profile_style.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:emu_acik_artirma/l10n/en_strings.dart';
import 'package:emu_acik_artirma/match/kit.dart';
import 'package:emu_acik_artirma/widgets/character_avatar.dart';
import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/screens/shop_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('mağaza ürünlerinin kimliği tek, İngilizce adı var', () {
    for (final ids in [
      [for (final x in outfitItems) x.id],
      [for (final x in ballSkins) x.id],
      [for (final x in goalEffects) x.id],
      [for (final x in kitSets) x.id],
      [for (final x in profileFrames) x.id],
      [for (final x in profileTitles) x.id],
    ]) {
      expect(ids.toSet().length, ids.length);
    }
    for (final n in [for (final x in outfitItems) x.trName, for (final x in ballSkins) x.name, for (final x in goalEffects) x.name, for (final x in kitSets) x.name, for (final x in profileFrames) x.name]) {
      expect(enStrings, contains(n));
    }
    for (final s in OutfitSlot.values) {
      expect(outfitShelf(s).toSet(), outfitItems.where((i) => i.slot == s).toSet());
      expect(outfitShelf(s).first.price, 0);
    }
  });

  test('günün fırsatı: her gün değişir, indirimli alınır; kombin kaydedilir', () async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    final days = [for (var d = 0; d < 30; d++) DailyDeal.of(DateTime(2026, 12, 20 + d)).id];
    for (var d = 1; d < 30; d++) {
      expect(days[d], isNot(days[d - 1]));
    }
    expect(days.toSet().length, 30);
    final w = Wardrobe.instance, deal = DailyDeal.item;
    Wallet.instance.addGems(500);
    final gems = Wallet.instance.gems;
    expect(w.priceOf(deal), lessThan(deal.price));
    expect(w.buy(deal), isTrue);
    expect(Wallet.instance.gems, gems - (deal.price * 0.6).round());
    w.saveCombo(0, Outfit.mine);
    w.wearAll(const Outfit());
    expect(Outfit.mine.isEmpty, isTrue);
    w.wearAll(w.combo(0)!);
    expect(Outfit.mine[deal.slot]?.id, deal.id);
    for (var k = 0; k < 20; k++) {
      expect(w.randomOutfit().items.values.every(w.owns), isTrue);
    }
  });

  testWidgets('mağazada Yeni gelenler açılır, yeni parça alınıp giyilir', (t) async {
    SharedPreferences.setMockInitialValues({for (final k in ['tour_shop', 'tut_shop', 'shop_tour']) k: true});
    await AppSettings.init();
    Sfx.disabled = true;
    t.view.physicalSize = const Size(430, 932);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Wallet.instance.addGems(500);
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: const ShopScreen()));
    await t.pump(const Duration(milliseconds: 300));
    final box = find.text('Yeni gelenler');
    for (var i = 0; i < 60 && box.evaluate().isEmpty; i++) {
      final list = tester(t);
      list.jumpTo((list.pixels + 300).clamp(0, list.maxScrollExtent));
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.ensureVisible(box);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(box);
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    if (const bool.fromEnvironment('SHOT')) await expectLater(find.byType(MaterialApp), matchesGoldenFile('../tool/shots/out/yeni_gelenler.png'));
    final cowboy = outfitItems.firstWhere((i) => i.id == 'cowboy');
    final gems = Wallet.instance.gems;
    final price = Wardrobe.instance.priceOf(cowboy);
    // Satıra dokunmak satın almaz: ürün kartta önizlenir.
    await t.tap(find.text(cowboy.trName));
    await t.pump(const Duration(milliseconds: 300));
    expect(Wallet.instance.gems, gems);
    expect(Wardrobe.instance.owns(cowboy), isFalse);
    // Vazgeç: hiçbir şey alınmaz, önizleme kapanır.
    await t.tap(find.text('Vazgeç'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Al'), findsNothing);
    expect(Wallet.instance.gems, gems);
    // Al: ancak bu düğmeyle alınır ve giyilir.
    await t.tap(find.text(cowboy.trName));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Al'));
    await t.pump(const Duration(milliseconds: 300));
    expect(Outfit.mine[OutfitSlot.hat]?.id, 'cowboy');
    expect(Wallet.instance.gems, gems - price);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('bütün parçalar hatasız çizilir', (t) async {
    t.view.physicalSize = const Size(1200, 1500);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final items = const bool.fromEnvironment('SHOT') ? outfitItems.where((i) => i.isNew) : outfitItems;
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: ColoredBox(
        color: const Color(0xFF2C2440),
        child: Wrap(
          children: [
            for (final (k, i) in items.indexed)
              SizedBox.square(dimension: 170, child: Padding(padding: const EdgeInsets.only(top: 30, left: 10), child: CharacterAvatar(characters[k % 5], size: 135, animate: false, aura: false, outfit: Outfit({i.slot: i})))),
            for (final b in ballSkins) SizedBox.square(dimension: 85, child: CustomPaint(painter: _Ball(b))),
            for (final x in goalEffects) SizedBox(width: 118, height: 170, child: ClipRect(child: CustomPaint(painter: GoalFxPainter(x, 0.45)))),
          ],
        ),
      ),
    ));
    expect(t.takeException(), const bool.fromEnvironment('SHOT') ? anything : isNull);
    if (const bool.fromEnvironment('SHOT')) await expectLater(find.byType(MaterialApp), matchesGoldenFile('../tool/shots/out/giyim.png'));
  });
}

ScrollPosition tester(WidgetTester t) => t.state<ScrollableState>(find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first).position;

class _Ball extends CustomPainter {
  _Ball(this.s);
  final BallSkin s;
  @override
  void paint(Canvas c, Size z) => paintBallSkin(c, z.center(Offset.zero), 30, 0.4, s);
  @override
  bool shouldRepaint(_Ball o) => false;
}
