/// Yerel bot karar motoru.
///
/// Botlar yalnızca HERKESE AÇIK bilgiyle karar verir: [PublicLot] normal
/// modda seçeneği, gizemli modda yalnızca ipucunu taşır; gizli kimlik bu
/// sınıfa hiç girmez. Kurallar oyun motorunda zaten doğrulanır; bot kural
/// aşamaz.
library;

import '../l10n/lang.dart';
import 'recipes.dart';
import 'dart:math';

import '../core/models.dart';
import 'engine.dart';

enum BotLevel { easy, normal, hard }

extension BotLevelTr on BotLevel {
  String get label => switch (this) {
    BotLevel.easy => L('Kolay'),
    BotLevel.normal => L('Normal'),
    BotLevel.hard => L('Zor'),
  };
}

/// Satıştaki seçeneğin herkese açık görünümü.
class PublicLot {
  const PublicLot.visible(Item this.item) : hint = null;
  const PublicLot.mystery(String this.hint) : item = null;

  /// Normal modda görünen seçenek; gizemli modda null.
  final Item? item;

  /// Gizemli modda ipucu.
  final String? hint;
}

/// Bir botun gördüğü masa: kendi ve rakiplerin açıklanmış seçimleri,
/// bütçeler, fiyat. (Açıklanmış seçimler satıştan sonra herkese açıktır.)
class TableView {
  const TableView({
    required this.category,
    required this.lot,
    required this.price,
    required this.me,
    required this.budgets,
    required this.revealedPicks,
    required this.lotsLeft,
  });

  final Category category;
  final PublicLot lot;
  final int price;
  final int me;
  final List<int> budgets;
  final List<List<Item>> revealedPicks;
  final int lotsLeft;
}

sealed class BotAction {}

class BotBid extends BotAction {
  BotBid(this.amount);
  final int amount;
}

class BotPass extends BotAction {}

class BotBrain {
  BotBrain(this.level, int seed) : _rng = Random(seed);

  final BotLevel level;
  final Random _rng;

  /// Seçeneğin bu ekip için 0..1 arası değeri.
  double _value(TableView v) {
    final c = v.category;
    final base = c.criteria.where((cr) => !cr.computed).toList();
    final item = v.lot.item;
    final mine = v.revealedPicks[v.me];
    double q;
    if (item == null) {
      // Gizemli: yalnızca kategori ortalaması bilinir (herkese açık genel
      // bilgi). Belirsizlik nedeniyle hafif iskonto.
      q = 0.5;
    } else {
      var s = 0.0;
      for (final cr in base) {
        s += (item.scores[cr.key] ?? 5) * cr.weight;
      }
      final wsum = base.fold<double>(0, (a, cr) => a + cr.weight);
      q = ((s / wsum) - 1) / 9; // 1..10 → 0..1
      if (level != BotLevel.easy && mine.isNotEmpty) {
        // Ekibin en zayıf ölçütünü güçlendiriyorsa bonus.
        final weakest = base.reduce((a, b) {
          double avg(Criterion k) => mine.map((i) => i.scores[k.key] ?? 5).reduce((x, y) => x + y) / mine.length;
          return avg(a) <= avg(b) ? a : b;
        });
        if ((item.scores[weakest.key] ?? 5) >= 7) q += 0.08;
        // Tarif: eksik yuvayı dolduran malzeme değerli, aynı yuvadan ikincisi değersiz.
        if (isRecipe(c) && item.role != null) {
          q += mine.any((i) => i.role == item.role) ? -0.3 : 0.1;
          final pairs = recipePairs(c, [...mine, item]).where((p) => p.$1 == item || p.$2 == item);
          q += pairs.fold(0, (s, p) => s + p.$3) * 0.06;
        }
        // Aynı rol tekrarı (kombinasyon planlaması)
        if (level == BotLevel.hard && item.role != null && mine.where((i) => i.role == item.role).length >= 2) {
          q -= 0.12;
        }
      }
    }
    return q.clamp(0.0, 1.0);
  }

  BotAction decide(TableView v) {
    final budget = v.budgets[v.me];
    final picks = v.revealedPicks[v.me].length;
    final maxBid = maxBidFor(budget: budget, picks: picks);
    final minBid = v.price + 1;
    if (maxBid < minBid) return BotPass();

    final remaining = kSlots - picks;
    final fair = budget / remaining;
    final q = _value(v);
    final noise = switch (level) {
      BotLevel.easy => 0.45,
      BotLevel.normal => 0.2,
      BotLevel.hard => 0.08,
    };
    final appetite = switch (level) {
      BotLevel.easy => 0.6 + q * 1.4,
      BotLevel.normal => 0.5 + q * 1.5,
      BotLevel.hard => 0.4 + q * 1.8,
    };
    var willing = fair * appetite * (1 + (_rng.nextDouble() * 2 - 1) * noise);

    if (level == BotLevel.hard) {
      // Kalan satışlar azaldıysa ve bütçe boşta kalacaksa daha cesur.
      final othersNeed = [
        for (var i = 0; i < v.budgets.length; i++)
          if (i != v.me) kSlots - v.revealedPicks[i].length,
      ].fold(0, (a, b) => a + b);
      if (v.lotsLeft <= othersNeed + remaining && remaining > 0) {
        willing = max(willing, fair * 1.1);
      }
    }
    if (level == BotLevel.easy) {
      // Kolay bot bazen dürtüsel davranır ama yine de kurallar içindedir.
      if (_rng.nextDouble() < 0.1) willing += 2;
    }
    var cap = min(maxBid, willing.floor());
    // Açılışta (henüz teklif yokken) 1 EMU her zaman değer: boş yeri olan bot
    // seçeneği satılmadan geçirmez, rakipler yine de üstüne çıkabilir.
    if (v.price == 0) cap = max(cap, 1);
    if (cap < minBid) return BotPass();
    // Zor bot bazen 2-3 artırarak rakibi eler.
    var step = 1;
    if (level == BotLevel.hard && cap - minBid >= 3 && _rng.nextDouble() < 0.3) {
      step = 2 + _rng.nextInt(2);
    }
    return BotBid(min(cap, minBid + step - 1));
  }

  /// Doğal düşünme süresi.
  Duration thinkTime() => Duration(milliseconds: 700 + _rng.nextInt(level == BotLevel.hard ? 900 : 700));
}
