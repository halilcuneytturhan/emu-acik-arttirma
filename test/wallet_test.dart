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
}
