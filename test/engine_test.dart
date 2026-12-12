import 'dart:io';
import 'dart:math';

import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/bot.dart';
import 'package:emu_acik_artirma/game/engine.dart';
import 'package:emu_acik_artirma/game/evaluator.dart';
import 'package:flutter_test/flutter_test.dart';

const engine = AuctionEngine();

List<String> pool(int n) => List.generate(n, (i) => 'item$i');

/// Rastgele ama kurallara uygun bir oyuncuyla maçı sonuna kadar oynatır.
GameState playRandom(int players, int seed, {void Function(GameState)? onStep}) {
  final rng = Random(seed);
  var s = engine.start(playerCount: players, pool: pool(60), seed: seed);
  var guard = 0;
  while (!s.finished) {
    if (++guard > 10000) fail('Maç kilitlendi (seed $seed)');
    final p = s.turn!;
    final r = engine.bidRange(s, p);
    if (r.max >= r.min && rng.nextDouble() < 0.6) {
      s = engine.bid(s, p, r.min + rng.nextInt(min(3, r.max - r.min + 1))).state;
    } else {
      s = engine.pass(s, p).state;
    }
    onStep?.call(s);
  }
  return s;
}

void main() {
  group('Satış sayısı ve bitiş', () {
    for (final n in [2, 3, 4]) {
      test('$n oyuncu: herkes açarsa tam ${n * 5} satış, herkes 5 seçim', () {
        var s = engine.start(playerCount: n, pool: pool(60), seed: 42);
        while (!s.finished) {
          final p = s.turn!;
          final r = engine.bidRange(s, p);
          s = (r.max >= r.min ? engine.bid(s, p, r.min) : engine.pass(s, p)).state;
        }
        expect(s.sales.length, n * 5);
        expect(s.unsold, isEmpty);
        for (final p in s.players) {
          expect(p.picks.length, 5);
        }
      });
      test('$n oyuncu: rastgele maçta en fazla ${n * 5} satış', () {
        final s = playRandom(n, 42);
        expect(s.sales.length, lessThanOrEqualTo(n * 5));
        for (final p in s.players) {
          expect(p.picks.length, lessThanOrEqualTo(5));
        }
      });
    }
  });

  test('Bütçe rezervi formülü: 20 para, 5 boş yer -> en fazla 16', () {
    expect(maxBidFor(budget: 20, picks: 0), 16);
    expect(maxBidFor(budget: 12, picks: 3), 11);
    expect(maxBidFor(budget: 1, picks: 4), 1);
    expect(maxBidFor(budget: 5, picks: 5), 0);
  });

  test('5000 rastgele maç: kilitlenme yok, negatif bütçe yok, rezerv korunur', () {
    for (var seed = 0; seed < 5000; seed++) {
      final n = 2 + seed % 3;
      final s = playRandom(
        n,
        seed,
        onStep: (st) {
          for (final p in st.players) {
            expect(
              p.budget,
              greaterThanOrEqualTo(kSlots - p.picks.length),
              reason: 'Kalan boş yerler için para korunmalı',
            );
            expect(p.budget, greaterThanOrEqualTo(0));
            expect(p.picks.length, lessThanOrEqualTo(5));
          }
        },
      );
      final sold = s.sales.map((x) => x.itemId).toList();
      expect(sold.toSet().length, sold.length, reason: 'Aynı seçenek iki kez satılmaz');
      final spent = s.players.fold<int>(0, (a, p) => a + (kStartBudget - p.budget));
      final paid = s.sales.fold<int>(0, (a, x) => a + x.price);
      expect(spent, paid, reason: 'Para yalnızca satışta ve bir kez düşer');
    }
  });

  test('Rezervi aşan teklif reddedilir', () {
    var s = engine.start(playerCount: 2, pool: pool(20), seed: 1);
    final p = s.turn!;
    expect(() => engine.bid(s, p, 17), throwsA(isA<RuleError>()));
    final r = engine.bid(s, p, 16);
    // Rakip 16'yı geçemez (o da en fazla 16 verebilir): satış hemen kesinleşir.
    expect(r.sale?.price, 16);
    expect(r.sale?.winner, p);
    expect(r.state.players[p].budget, 4);
  });

  test('Eşit veya düşük teklif kabul edilmez', () {
    var s = engine.start(playerCount: 3, pool: pool(20), seed: 2);
    expect(() => engine.bid(s, s.turn!, 0), throwsA(isA<RuleError>()));
    s = engine.bid(s, s.turn!, 3).state;
    expect(() => engine.bid(s, s.turn!, 3), throwsA(isA<RuleError>()));
    expect(engine.bidRange(s, s.turn!).min, 4);
  });

  test('Sırası olmayan oyuncu işlem yapamaz', () {
    final s = engine.start(playerCount: 3, pool: pool(20), seed: 3);
    final wrong = (s.turn! + 1) % 3;
    expect(() => engine.pass(s, wrong), throwsA(isA<RuleError>()));
    expect(() => engine.bid(s, wrong, 2), throwsA(isA<RuleError>()));
  });

  test('Eski durum sürümüyle gelen işlem reddedilir (çift tıklama)', () {
    var s = engine.start(playerCount: 2, pool: pool(20), seed: 4);
    final v = s.version;
    final p = s.turn!;
    s = engine.bid(s, p, 2, expectedVersion: v).state;
    expect(() => engine.bid(s, s.turn!, 3, expectedVersion: v), throwsA(isA<RuleError>()));
  });

  /// Açan oyuncu 1 verir, diğerleri pas geçer.
  GameState openerTakesAll(GameState s, {int lots = 1 << 30}) {
    final stop = s.lotIndex + lots;
    while (!s.finished && s.lotIndex < stop) {
      final p = s.turn!;
      s = (p == s.opener && s.highBidder < 0 ? engine.bid(s, p, 1) : engine.pass(s, p)).state;
    }
    return s;
  }

  test('Açılış sırası dönüşümlü; kazanana göre değişmez', () {
    var s = engine.start(playerCount: 3, pool: pool(30), seed: 5);
    final o = s.opener;
    final openers = <int>[o];
    for (var lot = 0; lot < 3; lot++) {
      s = openerTakesAll(s, lots: 1);
      openers.add(s.opener);
    }
    expect(openers, [o, (o + 1) % 3, (o + 2) % 3, o]);
    expect(s.sales.map((x) => x.winner).toList(), [o, (o + 1) % 3, (o + 2) % 3]);
  });

  test('İlk açılış rastgele: her koltuk açabiliyor', () {
    final seen = <int>{};
    for (var seed = 0; seed < 64; seed++) {
      seen.add(engine.start(playerCount: 4, pool: pool(20), seed: seed).opener);
    }
    expect(seen, {0, 1, 2, 3});
  });

  test('Otomatik açılış teklifi yok: sıra açan oyuncuda, en düşük teklif 1', () {
    final s = engine.start(playerCount: 4, pool: pool(20), seed: 6);
    expect(s.price, 0);
    expect(s.highBidder, -1);
    expect(s.turn, s.opener);
    expect(engine.bidRange(s, s.opener).min, 1);
  });

  test('Satılmayan seçenek tekrar gelmez; yerine yedekten yenisi gelir', () {
    var s = engine.start(playerCount: 3, pool: pool(15), seed: 9, extra: pool(20));
    final item = s.currentItemId!;
    final before = s.lots.length;
    for (var k = 0; k < 3; k++) {
      s = engine.pass(s, s.turn!).state;
    }
    expect(s.lotIndex, 1);
    expect(s.sales, isEmpty);
    expect(s.unsold, [0]);
    expect(s.lots.length, before + 1);
    expect(s.lots.last, isNot(item));
    expect(s.lots.toSet().length, s.lots.length, reason: 'Aynı seçenek iki kez çıkmaz');
    for (final p in s.players) {
      expect(p.budget, kStartBudget, reason: 'Satılmayan seçenekte kimse ödemez');
    }
    // Herkes hep pas geçse de maç biter (yedek bitince kuyruk kısalır).
    var guard = 0;
    while (!s.finished) {
      expect(++guard, lessThan(1000));
      s = engine.pass(s, s.turn!).state;
    }
    expect(s.lotIndex, 20, reason: '20 farklı seçeneğin hepsi bir kez çıkar');
    expect(s.sales, isEmpty);
  });

  test('Yalnızca kazanan öder; pas geçenin teklifi geri döner', () {
    var s = engine.start(playerCount: 3, pool: pool(15), seed: 10);
    final a = s.turn!;
    s = engine.bid(s, a, 2).state;
    final b = s.turn!;
    s = engine.bid(s, b, 5).state;
    while (s.lotIndex == 0) {
      s = engine.pass(s, s.turn!).state;
    }
    expect(s.sales.single.winner, b);
    expect(s.players[b].budget, 15);
    expect(s.players[a].budget, kStartBudget);
  });

  test('Dolan oyuncu açılışta atlanır ve satın alamaz', () {
    var s = engine.start(playerCount: 2, pool: pool(20), seed: 7);
    s = openerTakesAll(s);
    expect(s.players[0].picks.length, 5);
    expect(s.players[1].picks.length, 5);
    expect(s.finished, isTrue);
  });

  test('Pas yalnızca mevcut açık artırmayı etkiler', () {
    var s = engine.start(playerCount: 3, pool: pool(30), seed: 8);
    final first = s.turn!;
    s = engine.pass(s, first).state;
    expect(s.passed.contains(first), isTrue);
    while (s.lotIndex == 0) {
      s = engine.pass(s, s.turn!).state;
    }
    expect(s.passed.contains(first), isFalse);
  });

  test('Motor deterministik: aynı tohum aynı sonuç', () {
    final a = playRandom(4, 99).toJson();
    final b = playRandom(4, 99).toJson();
    expect(a.toString(), b.toString());
  });

  group('Katalog', () {
    final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());

    test('77 kategori, her birinde en az 20 benzersiz seçenek', () {
      expect(catalog.categories.length, 96);
      for (final c in catalog.categories) {
        expect(c.items.length, greaterThanOrEqualTo(20), reason: c.id);
        expect(c.items.map((i) => i.name).toSet().length, c.items.length, reason: c.id);
        final w = c.criteria.fold<double>(0, (a, x) => a + x.weight);
        expect((w - 1).abs() < 1e-6, isTrue, reason: c.id);
        for (final i in c.items) {
          expect(i.hint.isNotEmpty, isTrue);
          expect(i.description.isNotEmpty, isTrue);
        }
      }
    });

    test('Botlar her kategoride ve her zorlukta maçı kurallara uygun bitirir', () {
      for (final c in catalog.categories) {
        for (final level in BotLevel.values) {
          for (final mystery in [false, true]) {
            final n = 2 + c.id.length % 3;
            final bots = List.generate(n, (i) => BotBrain(level, i + 7));
            var s = engine.start(playerCount: n, pool: c.items.map((i) => i.id).toList(), seed: 3);
            var guard = 0;
            while (!s.finished) {
              expect(++guard, lessThan(5000));
              final p = s.turn!;
              final item = catalog.item(s.currentItemId!)!;
              final view = TableView(
                category: c,
                lot: mystery ? PublicLot.mystery(item.hint) : PublicLot.visible(item),
                price: s.price,
                me: p,
                budgets: s.players.map((x) => x.budget).toList(),
                revealedPicks: s.players.map((x) => x.picks.map((id) => catalog.item(id)!).toList()).toList(),
                lotsLeft: s.lots.length - s.lotIndex,
              );
              final a = bots[p].decide(view);
              s = switch (a) {
                BotBid(:final amount) => engine.bid(s, p, amount).state,
                BotPass() => engine.pass(s, p).state,
              };
            }
            expect(s.sales.length, n * 5);
          }
        }
      }
    });

    test('Gizemli görünüm gizli kimliği taşımaz', () {
      final item = catalog.categories.first.items.first;
      final lot = PublicLot.mystery(item.hint);
      expect(lot.item, isNull);
      expect(lot.hint, item.hint);
    });

    test('Yerel değerlendirme: isim/sıra/fiyattan bağımsız ve tutarlı', () {
      final c = catalog.category('island_bag')!;
      final a = c.items.sublist(0, 5);
      final b = c.items.sublist(5, 10);
      const ev = LocalEvaluator();
      final v1 = ev.evaluate(c, [a, b]);
      final v2 = ev.evaluate(c, [b, a]);
      // Takım sırası değişince kazanan takım içeriği aynı kalır.
      final w1 = v1.winners.map((i) => [a, b][i]).toList();
      final w2 = v2.winners.map((i) => [b, a][i]).toList();
      expect(w1.length, w2.length);
      expect(w1.first.map((e) => e.id).toSet(), w2.first.map((e) => e.id).toSet());
      for (final t in v1.teams) {
        expect(t.total, weightedTotal(c, t.criteria));
      }
      expect(v1.source, JudgeSource.local);
    });

    test('Eşitlik: ana ölçütle çözülür, yine eşitse beraberlik', () {
      final c = catalog.category('island_bag')!;
      final a = c.items.sublist(0, 5);
      final v = const LocalEvaluator().evaluate(c, [a, a]);
      expect(v.isDraw, isTrue);
      expect(v.tieBrokenBy, isNotNull);
    });
  });

  test('Satılmayanlar yerine yenisi gelir: herkes 5 seçimi tamamlar', () {
    var s = engine.start(playerCount: 2, pool: pool(30), seed: 3);
    var n = 0;
    while (!s.finished) {
      // Her üçüncü seçeneği kimse almaz; diğerlerini sıradaki alır.
      if (s.price == 0 && n++ % 3 != 0) {
        s = engine.bid(s, s.turn!, 1).state;
      } else {
        s = engine.pass(s, s.turn!).state;
      }
    }
    for (final p in s.players) {
      expect(p.picks.length, kSlots, reason: 'Boş kart kalmaz');
    }
    expect(s.lots.toSet().length, s.lots.length, reason: 'Hiçbir seçenek tekrar gelmez');
  });
}
