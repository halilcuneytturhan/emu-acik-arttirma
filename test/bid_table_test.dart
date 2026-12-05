import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/bid_table.dart';
import 'package:emu_acik_artirma/game/local_session.dart';
import 'package:emu_acik_artirma/screens/auction_screen.dart';
import 'package:emu_acik_artirma/widgets/auction_widgets.dart';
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

  testWidgets('Her dokunuş 1 EMU ekler, sayacı 3 sn yeniden başlatır; süre dolunca kesinleşir', (t) async {
    final s = humans(2);
    final table = BidTable(s);
    handoff(s);
    final me = s.turn!;
    expect(table.tap(), isTrue);
    expect(table.tap(), isTrue);
    expect(table.offer(me), 2);
    expect(table.available(me), 18);
    expect(table.timing, isTrue);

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
    expect(table.offer(me), 3, reason: 'Paralar masada kalır');
    expect(table.timing, isFalse);
    table.dispose();
    s.dispose();
  });

  testWidgets('Geçersiz (düşük/eşit) teklif onaylanmaz; önceki teklifin üzerinden devam edilir', (t) async {
    final s = humans(2);
    final table = BidTable(s);
    handoff(s);
    final a = s.turn!;
    table.tap();
    table.tap();
    await t.pump(const Duration(seconds: 3));
    expect(s.price, 2);

    handoff(s);
    final b = s.turn!;
    for (var k = 0; k < 2; k++) {
      table.tap();
    }
    await t.pump(const Duration(seconds: 3));
    expect(s.price, 2, reason: 'Eşit teklif kesinleşmez');
    expect(s.turn, b);
    expect(table.notice, BidNotice.belowMin);
    table.tap();
    await t.pump(const Duration(seconds: 3));
    expect(s.price, 3);
    expect(s.highBidder, b);

    handoff(s);
    expect(s.turn, a);
    expect(table.offer(a), 2, reason: 'Önceki geçerli teklif masada');
    table.tap();
    table.tap();
    expect(table.offer(a), 4);
    await t.pump(const Duration(seconds: 3));
    expect(s.price, 4);
    expect(s.highBidder, a);
    table.dispose();
    s.dispose();
  });

  testWidgets('Pas: paralar döner, yalnızca kazanan öder', (t) async {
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
    for (var k = 0; k < 5; k++) {
      table.tap();
    }
    await t.pump(const Duration(seconds: 3));
    handoff(s);
    await table.pass();
    expect(closed?.sold?.winner, b);
    expect(closed?.sold?.price, 5);
    expect(s.budget(b), 15, reason: '5 EMU\'ya kazanan sonraki tura 15 ile başlar');
    expect(s.budget(a), 20, reason: 'Kaybedenin teklifi bütçesine döner');
    expect(table.offer(a), 0);
    expect(table.offer(b), 0);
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

  testWidgets('Pas sayacı başlatmaz; ilk dokunuştan önce sayaç yok', (t) async {
    final s = humans(3);
    final table = BidTable(s);
    handoff(s);
    expect(table.timing, isFalse);
    await t.pump(const Duration(seconds: 10));
    expect(s.price, 0);
    expect(s.lotIndex, 0);
    table.dispose();
    s.dispose();
  });

  for (final size in const [Size(320, 568), Size(390, 844), Size(412, 915)]) {
    testWidgets('Oyun ekranı ${size.width.toInt()}px: taşma yok, artı ile teklif verilir', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = LocalSession.start(
        catalog: catalog,
        category: catalog.categories.first,
        players: const [
          LocalPlayer(name: 'Ayşe'),
          LocalPlayer(name: 'Can'),
          LocalPlayer(name: 'Deniz'),
          LocalPlayer(name: 'Ece'),
        ],
        mystery: false,
      );
      await t.pumpWidget(MaterialApp(theme: buildTheme(), home: AuctionScreen(session: s, isLocal: true)));
      await t.pump(const Duration(milliseconds: 300));
      expect(t.takeException(), isNull);
      // El değiştirme ekranı.
      await t.tap(find.textContaining('devam'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byType(PlayerPanel), findsNWidgets(4));
      expect(find.text('PAS'), findsWidgets);
      final first = s.turn!;
      final plus = find.byType(PlusButton);
      for (var k = 0; k < 3; k++) {
        await t.tap(plus);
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
