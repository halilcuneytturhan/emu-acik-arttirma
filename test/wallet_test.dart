import 'dart:math';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
  });

  test('Her maç 1 jeton harcar, jeton bitince oynanamaz', () {
    final w = Wallet.instance..refresh();
    expect(w.tokens, Wallet.dailyTokens);
    for (var i = 0; i < Wallet.dailyTokens; i++) {
      expect(w.spendToken(), isTrue);
    }
    expect(w.canPlay, isFalse);
    expect(w.spendToken(), isFalse);
  });

  test('Çark günde bir kez döner ve ödül verir', () {
    final w = Wallet.instance..refresh();
    final before = w.tokens + w.gems;
    expect(w.canSpin, isTrue);
    w.spin(Random(1));
    expect(w.canSpin, isFalse);
    expect(w.tokens + w.gems, greaterThan(before - 1));
  });

  test('Çark: ikinci çevirme yalnız reklamla, üçüncüsü yok', () {
    final w = Wallet.instance..refresh();
    expect(w.canAdSpin, isFalse); // önce ücretsiz hak
    w.spin(Random(1));
    expect(w.canSpin, isFalse);
    expect(w.canAdSpin, isTrue);
    w.grantAdSpin();
    expect(w.canSpin, isTrue);
    w.spin(Random(2));
    expect(w.canSpin, isFalse);
    expect(w.canAdSpin, isFalse);
  });

  test('Günlük sandık: 3 hak, ödül giderek artar', () {
    final w = Wallet.instance..refresh();
    final before = w.gems;
    expect([for (var i = 0; i < 4; i++) w.openChest()], [5, 8, 12, 0]);
    expect(w.chestsLeft, 0);
    expect(w.gems, before + 25);
  });

  test('Ücretsiz karakterler açık, paket elmasla açılır, Pro paketi açılmaz', () {
    final w = Wallet.instance;
    expect(w.owns('pamuk'), isTrue);
    expect(w.owns('vak'), isFalse);
    expect(w.buyPack(packForest), isFalse); // 20 elmas yetmez
    w.addGems(100);
    expect(w.buyPack(packForest), isTrue);
    expect(w.owns('vak'), isTrue);
    expect(w.buyPack(packLegend), isFalse);
    expect(w.owns('kral'), isFalse);
    expect(w.ownsPack(packLegend), isFalse);
  });

  test('Pro yalnız doğrulanan bitiş anına kadar açık', () {
    final w = Wallet.instance..refresh();
    expect(w.pro, isFalse);
    w.proUntil = DateTime.now().add(const Duration(days: 7));
    expect(w.pro, isTrue);
    final before = w.tokens;
    expect(w.spendToken(), isTrue);
    expect(w.tokens, before);
    w.proUntil = DateTime.now().subtract(const Duration(minutes: 1));
    expect(w.pro, isFalse);
    w.proUntil = null;
    expect(w.pro, isFalse);
  });

  test('Başlangıç paketi geri yüklenince elmas/jeton tekrar verilmez', () {
    final w = Wallet.instance..refresh();
    final gems = w.gems, tokens = w.tokens;
    w.restoreStarterOffer();
    expect(w.owns('simsek'), isTrue);
    expect(w.offerBought, isTrue);
    expect(w.offerVisible, isFalse);
    expect(w.gems, gems);
    expect(w.tokens, tokens);
    // Sonra satın alma akışı gelse bile ikinci kez verilmez.
    w.grantStarterOffer();
    expect(w.gems, gems);
  });
}
