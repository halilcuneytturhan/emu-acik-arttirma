/// Emu Açık Artırma oyun motoru.
///
/// Saf Dart, deterministik: aynı tohum ve aynı işlem dizisi her zaman aynı
/// durumu üretir. Bütçe, sıra, pas, satış ve maç bitişi kuralları burada
/// tek yerde uygulanır. Online oyunda aynı kurallar sunucuda (PL/pgSQL)
/// yeniden doğrulanır; bkz. `supabase/migrations`.
library;

import 'dart:math';

const int kStartBudget = 20;
const int kSlots = 5;

int lotsFor(int playerCount) => playerCount * kSlots;

/// Oyuncu kalan boş yerlerini doldurabilecek parayı korur:
/// maksimum teklif = kalan para − (kalan satın alma hakkı − 1).
int maxBidFor({required int budget, required int picks}) {
  final remaining = kSlots - picks;
  if (remaining <= 0) return 0;
  return budget - (remaining - 1);
}

class RuleError implements Exception {
  RuleError(this.message);
  final String message;
  @override
  String toString() => 'RuleError: $message';
}

class PlayerState {
  PlayerState({required this.budget, List<String>? picks, List<int>? prices})
    : picks = picks ?? [],
      prices = prices ?? [];

  int budget;
  final List<String> picks;
  final List<int> prices;

  bool get full => picks.length >= kSlots;
  int get maxBid => maxBidFor(budget: budget, picks: picks.length);

  Map<String, dynamic> toJson() => {'budget': budget, 'picks': picks, 'prices': prices};
  factory PlayerState.fromJson(Map<String, dynamic> j) => PlayerState(
    budget: j['budget'] as int,
    picks: (j['picks'] as List).cast<String>(),
    prices: (j['prices'] as List).cast<int>(),
  );
}

class Sale {
  const Sale({required this.lot, required this.itemId, required this.winner, required this.price});
  final int lot;
  final String itemId;
  final int winner;
  final int price;

  Map<String, dynamic> toJson() => {'lot': lot, 'item': itemId, 'winner': winner, 'price': price};
  factory Sale.fromJson(Map<String, dynamic> j) =>
      Sale(lot: j['lot'] as int, itemId: j['item'] as String, winner: j['winner'] as int, price: j['price'] as int);
}

enum Phase { bidding, finished }

class GameState {
  GameState({
    required this.players,
    required this.lots,
    required this.lotIndex,
    required this.nextOpener,
    required this.opener,
    required this.price,
    required this.highBidder,
    required this.passed,
    required this.turn,
    required this.version,
    required this.sales,
    List<int>? unsold,
    Set<String>? requeued,
    List<String>? reserve,
  }) : unsold = unsold ?? [],
       requeued = requeued ?? {},
       reserve = reserve ?? [];

  /// Maçta henüz çıkmamış yedek seçenekler (karışık sırada). Satılmayan
  /// seçeneğin yerine buradan yenisi gelir; aynı seçenek tekrar çıkmaz.
  final List<String> reserve;

  final List<PlayerState> players;

  /// Maç başında tekrarsız seçilmiş satış sırası (gizli bilgi; arayüz
  /// yalnızca [currentItemId]'yi moda göre gösterir).
  final List<String> lots;
  int lotIndex;

  /// Bir sonraki açılış için dönüşüm imleci (kazanana göre değişmez).
  int nextOpener;
  int opener;
  int price;
  int highBidder;
  final Set<int> passed;

  /// İşlem sırası olan oyuncu; satış hemen kesinleşecekse null.
  int? turn;

  /// Her geçerli işlemde artar; eski ekran durumundan gelen işlem reddedilir.
  int version;
  final List<Sale> sales;

  /// Kimsenin teklif vermediği (satılmadan geçilen) açık artırmaların sırası.
  final List<int> unsold;

  /// Satılmayıp kuyruğun sonuna bir kez geri konmuş seçenekler.
  final Set<String> requeued;

  int get playerCount => players.length;
  Phase get phase => lotIndex >= lots.length || players.every((p) => p.full) ? Phase.finished : Phase.bidding;
  bool get finished => phase == Phase.finished;
  String? get currentItemId => finished ? null : lots[lotIndex];

  Map<String, dynamic> toJson() => {
    'players': players.map((p) => p.toJson()).toList(),
    'lots': lots,
    'lotIndex': lotIndex,
    'nextOpener': nextOpener,
    'opener': opener,
    'price': price,
    'highBidder': highBidder,
    'passed': passed.toList()..sort(),
    'turn': turn,
    'version': version,
    'sales': sales.map((s) => s.toJson()).toList(),
    'unsold': unsold,
    'reserve': reserve,
    'requeued': requeued.toList()..sort(),
  };

  factory GameState.fromJson(Map<String, dynamic> j) => GameState(
    players: (j['players'] as List).map((e) => PlayerState.fromJson(e as Map<String, dynamic>)).toList(),
    lots: (j['lots'] as List).cast<String>(),
    lotIndex: j['lotIndex'] as int,
    nextOpener: j['nextOpener'] as int,
    opener: j['opener'] as int,
    price: j['price'] as int,
    highBidder: j['highBidder'] as int,
    passed: (j['passed'] as List).cast<int>().toSet(),
    turn: j['turn'] as int?,
    version: j['version'] as int,
    sales: (j['sales'] as List).map((e) => Sale.fromJson(e as Map<String, dynamic>)).toList(),
    unsold: (j['unsold'] as List?)?.cast<int>() ?? [],
    requeued: (j['requeued'] as List?)?.cast<String>().toSet() ?? {},
    reserve: (j['reserve'] as List?)?.cast<String>() ?? [],
  );
}

/// Bir işlemin sonucu: satış olduysa [sale] doludur; kimse teklif
/// vermediyse seçenek satılmadan geçilir ([GameState.unsold]).
class StepResult {
  const StepResult(this.state, {this.sale});
  final GameState state;
  final Sale? sale;
}

class AuctionEngine {
  const AuctionEngine();

  /// Havuzdan tekrarsız [playerCount]×5 seçenek seçer, ilk açacak oyuncuyu
  /// rastgele belirler ve ilk açık artırmayı başlatır.
  GameState start({
    required int playerCount,
    required List<String> pool,
    required int seed,
    List<String> extra = const [],
    List<String>? lots,
    List<String>? reserveOrder,
  }) {
    if (playerCount < 2 || playerCount > 4) {
      throw RuleError('Oyuncu sayısı 2-4 olmalı');
    }
    final unique = pool.toSet().toList()..sort();
    final need = lotsFor(playerCount);
    if (unique.length < need) {
      throw RuleError('Kategori havuzu yetersiz: ${unique.length} < $need');
    }
    unique.shuffle(Random(seed));
    // [lots] verildiyse (ör. futbolda mevkiye göre seçilmiş) açık artırmaya onlar çıkar.
    final chosen = lots != null && lots.toSet().length == need ? (lots.toSet().toList()..sort()..shuffle(Random(seed))) : unique.take(need).toList();
    // Yedekler: önce havuzun kalanı, sonra [extra] (ör. daha önce çıkmışlar).
    // [reserveOrder] verildiyse yedekler o sırayla gelir (ör. hiç çıkmamışlar,
    // sonra en uzun süredir görülmeyenler, en sonda pas geçilenler).
    final rest = reserveOrder != null
        ? reserveOrder.toSet().where((id) => !chosen.contains(id)).toList()
        : unique.where((id) => !chosen.contains(id)).toList();
    final more = reserveOrder != null
        ? <String>[]
        : ((extra.toSet()..removeAll(unique)).toList()
            ..sort()
            ..shuffle(Random(seed ^ 0x5bd1e995)));
    // İlk açılış rastgele; sonraki seçeneklerde sırayla döner.
    final first = Random(seed ^ 0x2545F491).nextInt(playerCount);
    final s = GameState(
      players: List.generate(playerCount, (_) => PlayerState(budget: kStartBudget)),
      lots: chosen,
      reserve: [...rest, ...more],
      lotIndex: 0,
      nextOpener: first,
      opener: first,
      price: 0,
      highBidder: -1,
      passed: {},
      turn: null,
      version: 0,
      sales: [],
    );
    _openLot(s);
    return s;
  }

  /// [player] için şu an geçerli en düşük ve en yüksek teklif.
  ({int min, int max}) bidRange(GameState s, int player) {
    final p = s.players[player];
    return (min: s.price + 1, max: p.maxBid);
  }

  bool canBid(GameState s, int player) {
    if (s.finished || s.turn != player) return false;
    final r = bidRange(s, player);
    return r.max >= r.min;
  }

  StepResult bid(GameState s, int player, int amount, {int? expectedVersion}) {
    _check(s, player, expectedVersion);
    final r = bidRange(s, player);
    if (amount < r.min) throw RuleError('Teklif mevcut fiyattan yüksek olmalı');
    if (amount > r.max) throw RuleError('Bu tur en fazla ${r.max} verebilirsin');
    final n = _copy(s);
    n.price = amount;
    n.highBidder = player;
    n.version++;
    return _advance(n, from: player);
  }

  StepResult pass(GameState s, int player, {int? expectedVersion}) {
    _check(s, player, expectedVersion);
    final n = _copy(s);
    n.passed.add(player);
    n.version++;
    return _advance(n, from: player);
  }

  // ---- iç işleyiş ----

  void _check(GameState s, int player, int? expectedVersion) {
    if (s.finished) throw RuleError('Maç bitti');
    if (expectedVersion != null && expectedVersion != s.version) {
      throw RuleError('Durum güncel değil');
    }
    if (s.turn != player) throw RuleError('Sıra bu oyuncuda değil');
  }

  /// Şu an teklif verebilecek (çekilmemiş, dolmamış, en yüksek teklif
  /// sahibi olmayan ve yeni fiyatı karşılayabilen) oyuncu mu?
  bool _eligible(GameState s, int i) {
    final p = s.players[i];
    return !p.full && i != s.highBidder && !s.passed.contains(i) && p.maxBid > s.price;
  }

  int? _nextTurn(GameState s, int from) {
    for (var k = 1; k <= s.playerCount; k++) {
      final i = (from + k) % s.playerCount;
      if (_eligible(s, i)) return i;
    }
    return null;
  }

  void _openLot(GameState s) {
    if (s.finished) {
      s.turn = null;
      return;
    }
    // Açılış sırası dönüşümlü; beş seçimi dolan oyuncular atlanır.
    var o = s.nextOpener % s.playerCount;
    for (var k = 0; k < s.playerCount && s.players[o].full; k++) {
      o = (o + 1) % s.playerCount;
    }
    s.opener = o;
    s.nextOpener = (o + 1) % s.playerCount;
    s.passed.clear();
    // Otomatik başlangıç teklifi yok: açan oyuncu teklif verir; pas geçerse
    // (ya da süresi dolarsa) 1 ile açmış sayılır.
    s.price = 0;
    s.highBidder = -1;
    s.turn = _eligible(s, o) ? o : _nextTurn(s, o);
  }

  StepResult _advance(GameState n, {required int from}) {
    // Pas yok sayılır: seçeneği ilk açan (henüz kimse teklif vermemişken)
    // çekilemez, en az 1 vermek zorundadır. Kötü bir seçenek gelse bile.
    if (n.highBidder < 0 && n.passed.contains(from) && n.players[from].maxBid >= 1) {
      n.passed.remove(from);
      n.price = 1;
      n.highBidder = from;
    }
    n.turn = _nextTurn(n, from);
    if (n.turn != null) return StepResult(n);
    return _settle(n);
  }

  /// Satışı kesinleştirir (tek sefer) ve sıradaki açık artırmayı açar.
  /// Kimse teklif vermediyse seçenek satılmadan geçilir; aynı seçenek
  /// kuyruğun sonuna yalnızca bir kez geri konur (sonsuz döngü olmaz).
  /// Yalnızca kazanan öder; diğerlerinin teklifleri bütçelerinden hiç düşmez.
  StepResult _settle(GameState n) {
    Sale? first;
    while (!n.finished && n.turn == null) {
      if (n.highBidder < 0) {
        n.unsold.add(n.lotIndex);
        // Satılmayan seçenek bir daha gelmez; yerine maçta hiç çıkmamış
        // yeni bir seçenek eklenir. Yedek bittiyse kuyruk kısalır.
        if (n.reserve.isNotEmpty) n.lots.add(n.reserve.removeAt(0));
        n.lotIndex++;
        _openLot(n);
        continue;
      }
      final w = n.players[n.highBidder];
      final sale = Sale(lot: n.lotIndex, itemId: n.lots[n.lotIndex], winner: n.highBidder, price: n.price);
      w.budget -= n.price;
      w.picks.add(sale.itemId);
      w.prices.add(sale.price);
      n.sales.add(sale);
      first ??= sale;
      n.lotIndex++;
      _openLot(n);
      // Birden fazla zincirleme satışta arayüz ilkini gösterir; diğerleri
      // `sales` listesinden okunur.
    }
    return StepResult(n, sale: first);
  }

  GameState _copy(GameState s) => GameState.fromJson(s.toJson());
}
