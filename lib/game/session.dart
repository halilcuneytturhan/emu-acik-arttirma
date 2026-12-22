import 'recipes.dart';
import 'package:flutter/foundation.dart' hide Category;

import '../core/models.dart';
import 'engine.dart';
import 'evaluator.dart';
import 'lineup.dart';

/// Açık artırma ekranının okuduğu ortak arayüz. Yerel (bot / aynı telefon)
/// ve online oturumlar bunu uygular; ekran kodu tek kalır.
class Seat {
  const Seat({required this.name, required this.color, this.isBot = false, this.isMe = false, this.userId});
  final String name;
  /// Online oyuncunun kullanıcı kimliği (karakteri sunucudan gelir).
  final String? userId;
  final int color;
  final bool isBot;
  final bool isMe;
}

/// Kesinleşmiş bir satışın ekranda gösterimi.
class SoldEvent {
  const SoldEvent({required this.item, required this.winner, required this.price, required this.serial});
  final Item item;
  final int winner;
  final int price;

  /// Aynı satış iki kez canlandırılmasın diye artan sayaç.
  final int serial;
}

enum JudgeState { idle, loading, done, failed }

abstract class AuctionSession extends ChangeNotifier {
  Category get category;
  bool get mystery;
  List<Seat> get seats;

  int budget(int seat);
  List<Item> picks(int seat);

  /// Seçimlerin satın alındığı fiyatlar ([picks] ile aynı sırada).
  List<int> pickPrices(int seat) => const [];
  int maxBid(int seat) => maxBidFor(budget: budget(seat), picks: picks(seat).length);

  int get lotIndex;
  int get totalLots;
  int get price;
  int get highBidder;
  int? get turn;
  Set<int> get passedSeats;

  /// Normal modda satıştaki seçenek; gizemli modda null.
  Item? get currentItem;

  /// Gizemli modda ipucu.
  String? get currentHint;

  bool get finished;

  /// Bu cihazın şu an işlem yapıp yapamayacağı.
  bool get canAct;

  /// Aynı telefonda: sıra başka bir insana geçti, cihaz el değiştirmeli.
  bool get needsHandoff => false;
  void confirmHandoff() {}

  /// Online teklif süresi.
  DateTime? get deadline => null;
  Duration get serverOffset => Duration.zero;

  /// Bağlantı durumu (online).
  bool get connected => true;
  String? get lastError;

  SoldEvent? get lastSold;

  /// Emoji tepkileri: online'da oyuncular, yerelde botlar.
  List<({int id, int seat, String emoji})> get reactions => const [];

  /// Liste modu: kadro dizilişi ve maç yok; sonuç doğrudan yapay zekâdan.
  bool get listMode => false;

  /// Maç ve kadro dizilişi olmadan doğrudan sonuç: liste modu ve tarif
  /// kategorileri (Burger Ustası…).
  bool get directResult => listMode || isRecipe(category);

  /// Ekran animasyonu (ürün tanıtımı, kazanma) bitene kadar botları bekletir.
  void holdFor(Duration d) {}

  /// Kimse teklif vermediği için satılmadan geçilen açık artırma sayısı.
  int get unsoldCount => 0;

  Future<void> bid(int amount);
  Future<void> pass();

  // ---- değerlendirme ----
  JudgeState get judgeState;
  Verdict? get verdict;
  String? get judgeMessage;
  Future<void> requestJudge();

  // ---- kadro dizilişi ----

  /// Oyuncunun dizilişi: yuva → seçim sırası (-1 boş). Bkz. [resolveLineup].
  List<int> lineup(int seat) => resolveLineup(category, picks(seat), null, formation(seat));

  /// Oyuncunun halısaha dizilişi (futbol kadrolarında).
  Formation formation(int seat) => Formation.diamond;
  bool canSetFormation(int seat) => false;
  Future<void> setFormation(int seat, Formation f) async {}
  List<Formation> get allFormations => [for (var i = 0; i < seats.length; i++) formation(i)];

  /// Bu cihaz [seat] oyuncusunun dizilişini değiştirebilir mi?
  bool canArrange(int seat) => false;
  Future<void> setLineup(int seat, List<int> lineup) async {}

  /// Gizemli üründe elmasla açılan ikinci ipucu; yalnız botlara karşı tek
  /// oyunculu maçta vardır (online ve aynı telefonda haksızlık olmasın).
  String? get secondHint => null;

  /// Maç bitti, kadro hakeme gitmeden önce son düzenlemeyi bekliyor (yerel).
  bool get awaitingLineup => false;

  /// "Kadro hazır": düzenleme biter ve değerlendirme başlar.
  Future<void> confirmLineup() async => requestJudge();

  List<List<int>> get allLineups => [for (var i = 0; i < seats.length; i++) lineup(i)];

  // ---- online oda durumu ----

  /// Odadan ayrılan (bağlantısı kopan ya da çıkan) oyuncular.
  Set<int> get leftSeats => const {};

  /// Maç sonu "Tekrar oyna"ya basan oyuncular (online).
  Set<int> get rematchSeats => const {};

  /// Herkes "Tekrar oyna" deyince sunucunun açtığı yeni maç (online).
  String? get nextMatchId => null;

  /// Oyuncu maçtan/sonuçtan çıkıyor (online: diğerleri "ayrıldı" görür).
  void leave() {}

  /// Yerel maçta AI yokken kullanıcı açıkça isterse yerel değerlendirme.
  bool get canUseLocalEvaluation => false;
  void useLocalEvaluation() {}
}
