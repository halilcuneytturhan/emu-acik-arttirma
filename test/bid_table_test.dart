import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/bid_table.dart';
import 'package:emu_acik_artirma/game/local_session.dart';
import 'package:emu_acik_artirma/screens/auction_screen.dart';
import 'package:emu_acik_artirma/widgets/auction_board.dart';
import 'package:emu_acik_artirma/widgets/auction_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());

  setUp(() async {
    SharedPreferences.setMockInitialValues({'tour_normal': true, 'tour_mystery': true, 'tour_list': true, 'tour_listMystery': true, 'list_style': false, 'table_style': false}); // masa (KADRO) görünümü
    await AppSettings.init();
    Sfx.disabled = true;
  });

  LocalSession humans(int n) => LocalSession.start(
    catalog: catalog,
    category: catalog.categories.first,
    players: [for (var i = 0; i < n; i++) LocalPlayer(name: 'Oyuncu ${i + 1}')],
    mystery: false,
  );

  /// Aynı telefonda sıradaki oyuncu cihazı alır.
  void handoff(LocalSession s) {
    if (s.needsHandoff) s.confirmHandoff();
  }

  testWidgets('Açılış 1 Ǝ; her dokunuş +1 Ǝ ve 3 sn sayacı yeniden başlatır; süre dolunca kesinleşir', (t) async {
    final s = humans(2);
    final table = BidTable(s);
    handoff(s);
    final me = s.turn!;
    expect(table.tap(), isTrue);
    expect(table.offer(me), 1, reason: 'Açılış fiyatı 1 Ǝ');
    expect(table.tap(), isTrue);
    expect(table.offer(me), 2);
    expect(table.available(me), 18, reason: 'Geçici teklif kullanılabilir bütçeden düşer');
    expect(s.budget(me), 20, reason: 'Gerçek bütçe değişmez');

    await t.pump(const Duration(milliseconds: 2900));
    expect(s.price, 0, reason: 'Süre dolmadan kesinleşmez');
    final epoch = table.epoch;
    expect(table.tap(), isTrue);
    expect(table.epoch, epoch + 1, reason: 'Yeni dokunuş sayacı baştan başlatır');
    await t.pump(const Duration(milliseconds: 2900));
    expect(s.price, 0);
    await t.pump(const Duration(milliseconds: 200));
    expect(s.price, 3);
    expect(s.highBidder, me);
    expect(s.turn, isNot(me), reason: 'Sıra sonraki oyuncuya geçer');
    table.dispose();
    s.dispose();
  });

  testWidgets('ONAYLA: teklif süreyi beklemeden gider, sıra rakibe geçer', (t) async {
    final s = humans(2);
    final table = BidTable(s);
    handoff(s);
    final me = s.turn!;
    expect(table.canConfirm, isFalse, reason: 'Para atılmadan onaylanamaz');
    table.tap();
    table.tap();
    expect(table.canConfirm, isTrue);
    table.confirm();
    await t.pump(const Duration(milliseconds: 50));
    expect(s.price, 2);
    expect(s.highBidder, me);
    expect(s.turn, isNot(me));
    expect(table.canConfirm, isFalse);
    table.dispose();
    s.dispose();
  });

  testWidgets('Sıradaki oyuncunun ilk dokunuşu en yüksek teklifi 1 Ǝ artırır', (t) async {
    final s = humans(3);
    final table = BidTable(s);
    handoff(s);
    for (var k = 0; k < 3; k++) {
      table.tap();
    }
    await t.pump(const Duration(seconds: 3));
    expect(s.price, 3);
    handoff(s);
    final next = s.turn!;
    table.tap();
    expect(table.offer(next), 4, reason: 'Kırmızı 3 Ǝ ise sarının ilk dokunuşu 4 Ǝ');
    expect(table.poolHigh, 4);
    expect(table.poolLeader, next);
    await t.pump(const Duration(seconds: 3));
    expect(s.price, 4);
    expect(s.highBidder, next);
    table.dispose();
    s.dispose();
  });

  testWidgets('Açan oyuncu teklif vermezse zorunlu 1 verir; sonraki pas sayılır', (t) async {
    final s = humans(3);
    final table = BidTable(s);
    handoff(s);
    final opener = s.turn!;
    expect(table.mustOpen, isTrue);
    expect(table.timing, isTrue, reason: 'Karar süresi başladı');
    await t.pump(table.decisionWindow + const Duration(milliseconds: 100));
    expect(s.passedSeats.contains(opener), isFalse, reason: 'Açan pas geçemez');
    expect(s.highBidder, opener);
    expect(s.price, 1);
    handoff(s);
    final me = s.turn!;
    expect(table.mustOpen, isFalse);
    await t.pump(table.decisionWindow + const Duration(milliseconds: 100));
    expect(s.passedSeats.contains(me), isTrue);
    expect(s.turn, isNot(me));
    table.dispose();
    s.dispose();
  });

  testWidgets('Duraklatılmışken sayaç işlemez ve dokunuş kabul edilmez', (t) async {
    final s = humans(2);
    final table = BidTable(s)..paused = true;
    handoff(s);
    expect(table.tap(), isFalse);
    await t.pump(const Duration(seconds: 10));
    expect(s.lotIndex, 0);
    expect(s.passedSeats, isEmpty);
    table.paused = false;
    expect(table.timing, isTrue);
    expect(table.tap(), isTrue);
    table.dispose();
    s.dispose();
  });

  testWidgets('Yalnızca kazanan öder: 5 Ǝ ile kazanan 15 Ǝ ile devam eder', (t) async {
    final s = humans(2);
    final table = BidTable(s);
    LotClosed? closed;
    table.onLotClosed = (e) => closed = e;
    handoff(s);
    final a = s.turn!;
    table.tap();
    table.tap();
    await t.pump(const Duration(seconds: 3));
    handoff(s);
    final b = s.turn!;
    for (var k = 0; k < 3; k++) {
      table.tap();
    }
    expect(table.offer(b), 5);
    await t.pump(const Duration(seconds: 3));
    handoff(s);
    await table.pass();
    expect(closed?.sold?.winner, b);
    expect(closed?.sold?.price, 5);
    expect(s.budget(b), 15);
    expect(s.budget(a), 20, reason: 'Kaybedenin bütçesinden para düşmez');
    expect(s.pickPrices(b), [5]);
    expect(table.offer(a), 0);
    expect(s.lotIndex, 1);
    table.dispose();
    s.dispose();
  });

  testWidgets('Bütçeden (rezerv dahil) fazla teklif verilemez', (t) async {
    final s = humans(2);
    final table = BidTable(s);
    handoff(s);
    final me = s.turn!;
    var added = 0;
    for (var k = 0; k < 25; k++) {
      if (table.tap()) added++;
    }
    expect(added, s.maxBid(me));
    expect(table.notice, BidNotice.budgetCap);
    expect(table.atCap, isTrue);
    table.dispose();
    s.dispose();
  });

  for (final n in [2, 3, 4]) {
    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      testWidgets('Oyun ekranı $n oyuncu ${size.width.toInt()}x${size.height.toInt()}: taşma yok, artı ile teklif', (
        t,
      ) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = humans(n);
        await t.pumpWidget(
          MaterialApp(
            theme: buildTheme(),
            home: AuctionScreen(session: s, isLocal: true),
          ),
        );
        await t.pump(const Duration(milliseconds: 300));
        expect(t.takeException(), isNull);
        expect(find.byType(PlayerRegion), findsNWidgets(n));
        expect(find.byType(AuctionPool), findsOneWidget);
        // 3-2-1 geri sayımı ve ürün tanıtımı biter, el değiştirme onaylanır.
        await t.pump(const Duration(milliseconds: 3600));
        await t.pump(const Duration(seconds: 3));
        await t.tap(find.textContaining('ekrana dokun'));
        await t.pump(const Duration(milliseconds: 300));
        final first = s.turn!;
        for (var k = 0; k < 3; k++) {
          await t.tap(find.byType(PlusButton));
          await t.pump(const Duration(milliseconds: 120));
        }
        expect(t.takeException(), isNull);
        await t.pump(const Duration(seconds: 3));
        await t.pump(const Duration(milliseconds: 600));
        expect(s.price, 3);
        expect(s.highBidder, first);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 1));
      });
    }
  }
}
