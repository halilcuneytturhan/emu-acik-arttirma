import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/ads.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:emu_acik_artirma/game/bot.dart';
import 'package:emu_acik_artirma/game/local_session.dart';
import 'package:emu_acik_artirma/screens/auction_screen.dart';
import 'package:emu_acik_artirma/screens/result_screen.dart';
import 'package:emu_acik_artirma/widgets/ad_offer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    Sfx.disabled = true;
  });
  tearDown(() => Ads.fakeWatch = null);

  Future<void> wait(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  LocalSession start({required bool bots, required bool mystery, bool list = false, int count = 2}) => LocalSession.start(
    catalog: catalog,
    category: catalog.category('pets')!,
    players: [const LocalPlayer(name: 'Sen'), bots ? const LocalPlayer(name: 'Bot', bot: BotLevel.easy) : const LocalPlayer(name: 'B'),
      for (var i = 2; i < count; i++) LocalPlayer(name: 'Bot $i', bot: BotLevel.easy)],
    mystery: mystery,
    list: list,
  );

  test('ikinci ipucu yalnız botlara karşı gizemli maçta', () {
    for (final (bots, mystery) in [(true, true), (false, true), (true, false)]) {
      final s = start(bots: bots, mystery: mystery);
      expect(s.secondHint != null, bots && mystery);
      s.dispose();
    }
  });

  // GİZEMLİ (liste/tablo) ve GİZEMLİ KUR VE OYNA ayrı ekran düzeni kullanır.
  Future<LocalSession> openMystery(WidgetTester t, {bool list = false, int count = 2}) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = start(bots: true, mystery: true, list: list, count: count);
    await t.pumpWidget(MaterialApp(theme: buildTheme(), home: AuctionScreen(session: s, isLocal: true)));
    for (var i = 0; i < 80 && find.text('Tanıtımı geç').evaluate().isEmpty; i++) {
      await wait(t, 1);
    }
    await t.tap(find.text('Tanıtımı geç'));
    await wait(t, 5);
    return s;
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  }

  for (final (list, count) in [(false, 2), (true, 2), (true, 3), (true, 4)]) {
    testWidgets('ikinci ipucu elmasla: oyun durur, maçta bir kez verilir (liste: $list, $count kişi)', (t) async {
      Ads.fakeWatch = () => fail('ipucu reklam göstermemeli');
      final w = Wallet.instance;
      w.addGems(10 - w.gems);
      final s = await openMystery(t, list: list, count: count);
      for (var i = 0; i < 200 && find.text('2. İPUCU').evaluate().isEmpty; i++) {
        await wait(t, 1);
      }
      expect(find.text('${Wallet.hintGemPrice}'), findsWidgets);
      final lot = s.lotIndex, price = s.price, hint = s.secondHint!;
      await t.tap(find.text('2. İPUCU'));
      await wait(t, 5);
      expect(find.textContaining(hint), findsOneWidget);
      expect(w.gems, 10 - Wallet.hintGemPrice);
      await wait(t, 300); // ipucu okunurken oyun durur
      expect((s.lotIndex, s.price), (lot, price));
      await t.tapAt(const Offset(10, 10));
      await wait(t, 5);
      expect(find.text('DURAKLATILDI'), findsNothing);
      expect(find.text('2. İPUCU'), findsNothing);
      for (var i = 0; i < 400 && s.lotIndex == lot; i++) {
        await wait(t, 1);
      }
      expect(s.lotIndex, greaterThan(lot));
      expect(find.text('2. İPUCU'), findsNothing);
      expect(w.gems, 10 - Wallet.hintGemPrice);
      await close(t);
    });
  }

  testWidgets('ikinci ipucu: elması yetmeyene düğme çıkmaz', (t) async {
    final w = Wallet.instance;
    w.addGems(Wallet.hintGemPrice - 1 - w.gems);
    await openMystery(t);
    for (var i = 0; i < 100; i++) {
      await wait(t, 1);
      expect(find.text('2. İPUCU'), findsNothing);
    }
    // Elmas gelince aynı maçta çıkar: gizlenmesinin sebebi elmastı.
    w.addGems(1);
    for (var i = 0; i < 200 && find.text('2. İPUCU').evaluate().isEmpty; i++) {
      await wait(t, 1);
    }
    expect(find.text('2. İPUCU'), findsOneWidget);
    await close(t);
  });

  test('ikinci ipucu Pro oyuncuya ücretsiz', () {
    final w = Wallet.instance;
    w.addGems(-w.gems);
    expect(w.payHint(), isFalse);
    w.proUntil = DateTime.now().add(const Duration(days: 1));
    expect((w.canPayHint, w.payHint(), w.gems), (true, true, 0));
  });

  testWidgets('deneme karakteri sonuç ekranında önerilir, ekran kapanınca biter', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final w = Wallet.instance;
    w.startTrial(characters.firstWhere(w.canTry));
    final s = await t.runAsync(() async {
      final s = start(bots: false, mystery: false);
      for (var i = 0; i < 5000 && !s.finished; i++) {
        if (s.needsHandoff) s.confirmHandoff();
        final turn = s.turn;
        if (!s.canAct || turn == null) continue;
        s.highBidder != turn && s.price + 1 <= s.maxBid(turn) ? await s.bid(s.price + 1) : await s.pass();
      }
      return s;
    });
    s!.useLocalEvaluation();
    await t.pumpWidget(MaterialApp(home: ResultScreen(session: s, isLocal: true)));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(TrialBuyCard), findsOneWidget);
    expect(find.textContaining('beğendin mi'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
    expect(w.trialCharacter, isNull);
    expect(t.takeException(), isNull);
  });
}
