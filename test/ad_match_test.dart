import 'dart:async';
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
  for (final (list, count) in [(false, 2), (true, 2), (true, 3), (true, 4)])
  testWidgets('ikinci ipucu: reklam boyunca oyun durur, maçta bir kez verilir (liste: $list, $count kişi)', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final ad = Completer<bool>();
    Ads.fakeWatch = () => ad.future;
    final s = start(bots: true, mystery: true, list: list, count: count);
    await t.pumpWidget(MaterialApp(theme: buildTheme(), home: AuctionScreen(session: s, isLocal: true)));
    Future<void> wait(int n) async {
      for (var i = 0; i < n; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    for (var i = 0; i < 80 && find.text('Tanıtımı geç').evaluate().isEmpty; i++) {
      await wait(1);
    }
    await t.tap(find.text('Tanıtımı geç'));
    await wait(5);
    for (var i = 0; i < 200 && find.text('2. İPUCU').evaluate().isEmpty; i++) {
      await wait(1);
    }
    await t.tap(find.text('2. İPUCU'));
    await wait(1);
    final lot = s.lotIndex, price = s.price, hint = s.secondHint!;
    await wait(300); // 30 sn reklam
    expect((s.lotIndex, s.price), (lot, price));
    ad.complete(true);
    await wait(5);
    expect(find.textContaining(hint), findsOneWidget);
    await t.tapAt(const Offset(10, 10));
    await wait(5);
    expect(find.text('DURAKLATILDI'), findsNothing);
    expect(find.text('2. İPUCU'), findsNothing);
    for (var i = 0; i < 400 && s.lotIndex == lot; i++) {
      await wait(1);
    }
    expect(s.lotIndex, greaterThan(lot));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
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
