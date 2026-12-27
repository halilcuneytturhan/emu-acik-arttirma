import 'creator_parts.dart';
import '../l10n/lang.dart';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/config.dart';

/// Günlük çarkın bir dilimi.
class WheelPrize {
  const WheelPrize(this._label, {this.tokens = 0, this.gems = 0, this.character});
  final String _label;

  /// "+5 Elmas": sayı aynen, sözcük seçili dilde.
  String get label => _label.startsWith('+') ? '${_label.split(' ').first} ${L(_label.split(' ').last)}' : L(_label);
  final int tokens;
  final int gems;

  /// Kazanılabilecek ücretsiz/ücretli karakter (zaten sahipse yerine elmas verilir).
  final String? character;
}

/// Oyuncunun cüzdanı: jeton (oynama hakkı), elmas, günlük çark, karakterler.
///
/// * Her maç 1 jeton harcar. Günde en fazla [dailyTokens] jetona kadar
///   ücretsiz dolar; fazlası çark, reklam ya da Pro ile gelir.
/// * Pro üyelikte jeton harcanmaz.
/// Tüm durum cihazda saklanır.
class Wallet extends ChangeNotifier {
  Wallet._();
  static final Wallet instance = Wallet._();

  static const dailyTokens = 5;
  static const maxTokens = 99;
  static const startGems = 20;

  static const prizes = <WheelPrize>[
    WheelPrize('+1 Jeton', tokens: 1),
    WheelPrize('+5 Elmas', gems: 5),
    WheelPrize('+2 Jeton', tokens: 2),
    WheelPrize('+10 Elmas', gems: 10),
    WheelPrize('+1 Jeton', tokens: 1),
    WheelPrize('Karakter', character: 'roket'),
    WheelPrize('+3 Jeton', tokens: 3),
    WheelPrize('+25 Elmas', gems: 25),
  ];

  /// Dilim olasılık ağırlıkları (büyük ödüller daha nadir).
  static const _weights = [22, 20, 14, 12, 18, 4, 7, 3];

  /// Ödül olasılıkları (yüzde), aynı ödülün dilimleri toplanır. App Store
  /// kuralı (3.1.1): rastgele ödül veren mekanizmalarda oranlar gösterilir.
  static Map<String, double> get odds {
    final total = _weights.reduce((a, b) => a + b);
    final out = <String, double>{};
    for (var i = 0; i < prizes.length; i++) {
      out[prizes[i].label] = (out[prizes[i].label] ?? 0) + _weights[i] * 100 / total;
    }
    return out;
  }

  SharedPreferences get _p => AppSettings.instance.prefs;

  static String _day(DateTime d) => '${d.year}-${d.month}-${d.day}';
  String get _today => _day(DateTime.now());

  /// Başka bir mağaza kaydı (top, efekt, çerçeve…) değişti: dinleyenler yenilensin.
  void touch() => notifyListeners();

  /// Gün değiştiyse ücretsiz jetonları tamamla.
  void refresh() {
    if (_p.getString('w_refill_day') != _today) {
      _p.setString('w_refill_day', _today);
      if (tokens < dailyTokens) _p.setInt('w_tokens', dailyTokens);
      notifyListeners();
    }
  }

  int get tokens => _p.getInt('w_tokens') ?? dailyTokens;
  int get gems => _p.getInt('w_gems') ?? startGems;

  /// Pro, sunucunun doğruladığı bitiş anına kadar açıktır.
  bool get pro => proUntil != null && proUntil!.isAfter(DateTime.now());

  DateTime? get proUntil {
    final ms = _p.getInt('w_pro_until');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  void _setTokens(int v) => _p.setInt('w_tokens', v.clamp(0, maxTokens));
  void _setGems(int v) => _p.setInt('w_gems', max(0, v));

  bool get canPlay => pro || tokens > 0;

  /// Maç başlarken 1 jeton harcar. Jeton yoksa false.
  bool spendToken() {
    refresh();
    if (pro) return true;
    if (tokens <= 0) return false;
    _setTokens(tokens - 1);
    notifyListeners();
    return true;
  }

  void addTokens(int n) {
    _setTokens(tokens + n);
    notifyListeners();
  }

  /// Maç sonu elmas ödülünün günlük üst sınırı (bot maçlarıyla elmas
  /// kasılmasın diye).
  static const matchGemsPerDay = 30;

  /// Bugün maçlardan kazanılabilecek kalan elmas.
  int get matchGemsLeft {
    final used = _p.getString('w_mg_day') == _today ? (_p.getInt('w_mg_n') ?? 0) : 0;
    return max(0, matchGemsPerDay - used);
  }

  /// Maç sonu ödülü: [n] elmas verir, günlük sınırı aşmaz. [matchId] verilirse
  /// aynı maç için yalnızca bir kez verilir. Dönüş: verilen elmas.
  int grantMatchGems(int n, {String? matchId}) {
    if (matchId != null) {
      final done = _p.getStringList('w_rewarded') ?? const [];
      if (done.contains(matchId)) return 0;
      _p.setStringList('w_rewarded', [...done.skip(done.length > 50 ? done.length - 50 : 0), matchId]);
    }
    final g = min(n, matchGemsLeft);
    if (g <= 0) return 0;
    final used = _p.getString('w_mg_day') == _today ? (_p.getInt('w_mg_n') ?? 0) : 0;
    _p.setString('w_mg_day', _today);
    _p.setInt('w_mg_n', used + g);
    addGems(g);
    return g;
  }

  /// [n] elmas harcar; yetmezse false.
  bool spendGems(int n) {
    if (n < 0 || gems < n) return false;
    _setGems(gems - n);
    notifyListeners();
    return true;
  }

  void addGems(int n) {
    _setGems(gems + n);
    notifyListeners();
  }

  /// Gizemli maçta ikinci ipucunun elmas fiyatı (Pro'da ücretsiz).
  static const hintGemPrice = 5;
  bool get canPayHint => pro || gems >= hintGemPrice;
  bool payHint() => pro || spendGems(hintGemPrice);

  /// 10 elmas = 1 jeton.
  static const gemsPerToken = 10;
  bool buyTokenWithGems() {
    if (gems < gemsPerToken) return false;
    _setGems(gems - gemsPerToken);
    _setTokens(tokens + 1);
    notifyListeners();
    return true;
  }

  // ---- Pro (abonelik) ----
  // Store, mağaza doğrulamasından gelen bitiş anını yazar; null Pro'yu kapatır.
  set proUntil(DateTime? v) {
    if (v == null) {
      _p.remove('w_pro_until');
    } else {
      _p.setInt('w_pro_until', v.millisecondsSinceEpoch);
    }
    notifyListeners();
  }

  // ---- Günlük çark ----
  /// Günde 1 ücretsiz çevirme; Pro'da 2.
  /// Reklam izlenince günde bu kadar ek çevirme açılır.
  static const adSpinsPerDay = 1;
  int get _adSpins => _p.getInt('w_adspins_$_today') ?? 0;
  bool get canSpin => (_p.getInt('w_spins_$_today') ?? 0) < (pro ? 2 : 1) + _adSpins;

  /// Ücretsiz hak bitti, reklamla bir çevirme daha açılabilir mi.
  bool get canAdSpin => !pro && !canSpin && _adSpins < adSpinsPerDay;

  /// Reklam izlendi: bugün bir çevirme hakkı daha.
  void grantAdSpin() {
    _p.setInt('w_adspins_$_today', _adSpins + 1);
    notifyListeners();
  }

  /// Çarkı çevirir: kazanılan dilimin sırasını döndürür ve ödülü verir.
  int spin([Random? rng]) {
    final r = rng ?? Random();
    final total = _weights.reduce((a, b) => a + b);
    var x = r.nextInt(total);
    var i = 0;
    while (x >= _weights[i]) {
      x -= _weights[i];
      i++;
    }
    _p.setInt('w_spins_$_today', (_p.getInt('w_spins_$_today') ?? 0) + 1);
    final prize = prizes[i];
    if (prize.tokens > 0) _setTokens(tokens + prize.tokens);
    if (prize.gems > 0) _setGems(gems + prize.gems);
    if (prize.character != null) {
      if (owns(prize.character!)) {
        _setGems(gems + 15);
      } else {
        _own(prize.character!);
      }
    }
    notifyListeners();
    return i;
  }

  // ---- Günlük sandık (ödüllü reklam) ----
  /// Her reklamla sıradaki sandık açılır; ödüller sabittir ve giderek büyür.
  static const chestGems = [5, 8, 12];

  /// Bugün açılan sandık sayısı.
  int get chestsOpened => _p.getString('w_chest_day') == _today ? (_p.getInt('w_chest_n') ?? 0) : 0;
  int get chestsLeft => max(0, chestGems.length - chestsOpened);

  /// Sıradaki sandığı açar. Dönüş: verilen elmas (hak yoksa 0).
  int openChest() {
    final n = chestsOpened;
    if (n >= chestGems.length) return 0;
    _p.setString('w_chest_day', _today);
    _p.setInt('w_chest_n', n + 1);
    addGems(chestGems[n]);
    return chestGems[n];
  }

  // ---- Karakterler ----
  Set<String> get owned {
    final raw = _p.getString('w_chars');
    final base = {
      for (final c in characters)
        if (c.pack.price == 0 && !c.pack.pro && !c.pack.special) c.id,
    };
    if (raw == null) return base;
    return {...base, ...(jsonDecode(raw) as List).cast<String>()};
  }

  bool owns(String id) => (id.startsWith(customPrefix) && characterById(id) != null) || owned.contains(id) || (pro && characterById(id)?.pack.pro == true);

  void _own(String id) => _p.setString('w_chars', jsonEncode([...owned, id]));

  String get selected => trialCharacter ?? _p.getString('w_char') ?? characters.first.id;

  /// Reklamla denenen kilitli karakter: bir maç boyunca (en geç gün sonuna
  /// kadar) seçili görünür, sonra eski karakter geri gelir.
  String? get trialCharacter => _p.getString('w_trial_day') == _today ? _p.getString('w_trial') : null;

  /// Denenebilir mi: sahip olunmayan, satılan ya da Pro karakterleri.
  bool canTry(EmuCharacter c) => !owns(c.id) && trialCharacter != c.id && (c.pack.pro || shopGemPrice(c) > 0);

  void startTrial(EmuCharacter c) {
    if (!canTry(c)) return;
    _p.setString('w_trial_day', _today);
    _p.setString('w_trial', c.id);
    notifyListeners();
  }

  void endTrial() {
    if (_p.getString('w_trial') == null) return;
    _p.remove('w_trial');
    _p.remove('w_trial_day');
    notifyListeners();
  }

  set selected(String id) {
    if (!owns(id)) return;
    CreatorParts.keep(_p.getString('w_char'));
    _p.setString('w_char', id);
    _p.remove('w_trial');
    _p.remove('w_trial_day');
    notifyListeners();
  }

  /// Paketi elmasla açar. Pro paketleri elmasla açılmaz.
  bool buyPack(CharacterPack pack) {
    if (pack.pro || gems < pack.price) return false;
    _setGems(gems - pack.price);
    for (final c in characters.where((c) => c.pack == pack)) {
      _own(c.id);
    }
    notifyListeners();
    return true;
  }

  /// Tek karakterin elmas fiyatı: setin yarısı (set almak daha kârlı).
  static int characterPrice(EmuCharacter c) => c.pack.pro || c.pack.special || c.pack.price == 0 ? 0 : (c.pack.price / 2).round();

  /// Mağazadaki elmas fiyatı: set karakterleri yarım set fiyatı; bu haftanın
  /// sınırlı karakteri [limitedGemPrice]; vitrinde olmayan sınırlı ve teklif
  /// karakterleri [rareGemPrice]. Başlangıç (ücretsiz) ve Pro karakterleri 0.
  static int shopGemPrice(EmuCharacter c) {
    if (c.pack.pro || c.pack.price == 0 && !c.pack.special) return 0;
    if (c.pack == packLimited) return c.id == limitedThisWeek().id ? limitedGemPrice : rareGemPrice;
    if (c.pack.special) return rareGemPrice;
    return characterPrice(c);
  }

  static const rareGemPrice = 150;

  /// Mağazadan herhangi bir karakteri elmasla alır.
  bool buyWithGems(EmuCharacter c) {
    final price = shopGemPrice(c);
    if (price == 0 || owns(c.id) || gems < price) return false;
    _setGems(gems - price);
    _own(c.id);
    notifyListeners();
    return true;
  }

  /// Tek karakteri elmasla açar. Pro ve ücretsiz karakterler satılmaz.
  /// Bu haftanın sınırlı karakterini elmasla alır.
  bool buyLimited() {
    final c = limitedThisWeek();
    if (owns(c.id) || gems < limitedGemPrice) return false;
    _setGems(gems - limitedGemPrice);
    _own(c.id);
    notifyListeners();
    return true;
  }

  /// Başlangıç paketi: ilk açılıştan sonra 48 saat, bir kez alınabilir.
  static const offerWindow = Duration(hours: 48);
  static const offerGems = 200, offerTokens = 10;

  DateTime get firstOpen {
    final v = _p.getInt('w_first_open');
    if (v != null) return DateTime.fromMillisecondsSinceEpoch(v);
    final now = DateTime.now();
    _p.setInt('w_first_open', now.millisecondsSinceEpoch);
    return now;
  }

  bool get offerBought => _p.getBool('w_offer_bought') ?? false;
  Duration get offerLeft => offerWindow - DateTime.now().difference(firstOpen);
  bool get offerVisible => !offerBought && offerLeft > Duration.zero;

  /// Başlangıç paketi satın alındı: elmas, jeton ve özel karakter.
  void grantStarterOffer() {
    if (offerBought) return;
    _p.setBool('w_offer_bought', true);
    _setGems(gems + offerGems);
    addTokens(offerTokens);
    if (!owns('simsek')) _own('simsek');
    notifyListeners();
  }

  /// Geri yüklenen başlangıç paketi: teklif kapanır, Şimşek açılır; elmas ve
  /// jeton ilk satın almada verildiği için yeniden verilmez.
  void restoreStarterOffer() {
    _p.setBool('w_offer_bought', true);
    if (!owns('simsek')) _own('simsek');
    notifyListeners();
  }

  bool buyCharacter(EmuCharacter c) {
    final price = characterPrice(c);
    if (price == 0 || owns(c.id) || gems < price) return false;
    _setGems(gems - price);
    _own(c.id);
    notifyListeners();
    return true;
  }

  /// Mağazadan (gerçek para ile) alınan tek karakteri açar.
  void unlockCharacter(String id) {
    if (characterById(id) == null) return;
    _own(id);
    notifyListeners();
  }

  /// Mağazadan (gerçek para ile) alınan seti açar.
  void unlockPack(CharacterPack pack) {
    for (final c in characters.where((c) => c.pack == pack)) {
      _own(c.id);
    }
    notifyListeners();
  }

  bool ownsPack(CharacterPack pack) => characters.where((c) => c.pack == pack).every((c) => owns(c.id));
}

/// Karakter seti. Karakterler tek tek değil, set olarak açılır.
class CharacterPack {
  const CharacterPack(
    this.name, {
    this.price = 0,
    this.tl,
    this.pro = false,
    required this.color,
    required String tagline,
    List<String> perks = const [],
    this.special = false,
  }) : _tagline = tagline,
       _perks = perks;

  /// Setin kimliği (mağaza ürünleriyle eşleşir; çevrilmez).
  final String name;

  /// Ekranda görünen ad (seçili dilde).
  String get title => L(name);

  /// Özel (sınırlı süreli ya da teklif) karakterler: mağaza ızgarasında ve
  /// rastgele rakiplerde görünmez, yalnızca kendi vitrininden alınır.
  final bool special;

  /// Elmas fiyatı; 0 ise ücretsiz.
  final int price;

  /// Mağazada gerçek para fiyatı (ör. '₺24,99'); null ise yalnızca elmasla.
  final String? tl;

  /// Yalnızca Pro üyelere açık.
  final bool pro;

  /// Setin rengi: parıltı, iris ve vitrin kartı.
  final int color;
  final String _tagline;
  String get tagline => L(_tagline);

  /// Setle gelen ekstralar (karakterlerin yanında).
  final List<String> _perks;
  List<String> get perks => [for (final p in _perks) L(p)];
}

const packStarter = CharacterPack('Başlangıç', color: 0xFF9D9AA8, tagline: 'Herkesin ilk dostları.');
const packForest = CharacterPack(
  'Orman',
  price: 60,
  tl: '₺24,99',
  color: 0xFF4CC26A,
  tagline: 'Ormandan üç yaramaz dost.',
  perks: ['Yeşil set parıltısı', 'Renkli gözler', 'Kendine özel aksesuarlar'],
);
const packSpace = CharacterPack(
  'Uzay',
  price: 120,
  tl: '₺39,99',
  color: 0xFF7C6CF0,
  tagline: 'Galaksiden gelen tayfa.',
  perks: ['Mor set parıltısı', 'Hareketli ışıklar ve jet alevi', 'Astronot kaskı'],
);
const packLegend = CharacterPack(
  'Efsane',
  pro: true,
  color: 0xFFE6B53A,
  tagline: 'Sadece Pro üyelere özel.',
  perks: ['Etrafında dönen altın parıltılar', 'Taç ve pelerin', 'Gece gibi parlayan gözler'],
);
const packTreats = CharacterPack(
  'Şekerleme',
  price: 100,
  color: 0xFFFF8FB8,
  tagline: 'Tatlıcı dükkânından altı tatlı dost.',
  perks: ['Pastel set parıltısı', 'Şeker renkli gövdeler'],
);
const packOcean = CharacterPack(
  'Okyanus',
  price: 100,
  color: 0xFF2BB3D9,
  tagline: 'Dalgaların arasından altı deniz dostu.',
  perks: ['Turkuaz set parıltısı', 'Deniz renkli gövdeler'],
);
const packs = [packStarter, packForest, packSpace, packTreats, packOcean, packLegend];

/// Haftalık sınırlı karakterler (her hafta biri vitrinde).
const packLimited = CharacterPack(
  'Sınırlı',
  special: true,
  color: 0xFFFF4F8B,
  tagline: 'Sadece bu hafta. Bir daha gelmeyebilir.',
);

/// Başlangıç teklifine özel karakter.
const packOffer = CharacterPack(
  'Teklif',
  special: true,
  color: 0xFFFFC23A,
  tagline: 'Yalnızca başlangıç paketinde.',
);

/// Tatlı, yuvarlak karakter: gövde rengi, kulak/aksesuar türü.
class EmuCharacter {
  const EmuCharacter(this.id, this.trName, this.pack, this.body, this.belly, this.kind, {this.eyes = 0, this.iris});

  /// Göz biçimi: 0 normal, 1 mutlu, 2 iri, 3 uykulu, 4 yıldız.
  final int eyes;

  /// Göz rengi (iris). Boşsa ücretli setlerin rengi kullanılır.
  final int? iris;

  /// Oyuncunun kendi yaptığı karakter mi.
  bool get custom => id.startsWith(customPrefix);
  final String id;

  /// Türkçe ad (kaynak); ekranda [name] seçili dilde görünür.
  final String trName;
  String get name => L(trName);
  final CharacterPack pack;
  final int body;
  final int belly;

  /// Kulak/aksesuar: cat, bear, bunny, frog, chick, alien, robot, crown, roket.
  final String kind;
}

const characters = <EmuCharacter>[
  EmuCharacter('pamuk', 'Pamuk', packStarter, 0xFFF6F1E7, 0xFFFFFFFF, 'bunny'),
  EmuCharacter('tarcin', 'Tarçın', packStarter, 0xFFE0A15E, 0xFFF7D9B0, 'bear'),
  EmuCharacter('mirnav', 'Mırnav', packStarter, 0xFF9AA0AE, 0xFFE4E6EC, 'cat'),
  EmuCharacter('vak', 'Vak', packForest, 0xFFFFD447, 0xFFFFF0A8, 'chick'),
  EmuCharacter('vrak', 'Vrak', packForest, 0xFF6CCB6F, 0xFFC9F2B5, 'frog'),
  EmuCharacter('kizil', 'Kızıl', packForest, 0xFFEF7B3D, 0xFFFFE2C8, 'cat'),
  EmuCharacter('zibo', 'Zibo', packSpace, 0xFF8BE0D4, 0xFFDDFBF6, 'alien'),
  EmuCharacter('bip', 'Bip', packSpace, 0xFFB7C3D6, 0xFFEFF3F9, 'robot'),
  EmuCharacter('roket', 'Roket', packSpace, 0xFF7C6CF0, 0xFFD9D3FF, 'roket'),
  EmuCharacter('kral', 'Kral Emu', packLegend, 0xFFE6B53A, 0xFFFFF0C2, 'crown'),
  EmuCharacter('gece', 'Gece', packLegend, 0xFF2E2A4F, 0xFF6C66A8, 'cat'),
  EmuCharacter('lokum', 'Lokum', packTreats, 0xFFFFB3CF, 0xFFFFEAF2, 'bunny'),
  EmuCharacter('fistik', 'Fıstık', packTreats, 0xFFA8C97A, 0xFFEAF5D6, 'bear'),
  EmuCharacter('duman', 'Duman', packTreats, 0xFF5E6472, 0xFFB9BECB, 'cat'),
  EmuCharacter('kiraz', 'Kiraz', packTreats, 0xFFE8434F, 0xFFFFD2D6, 'chick'),
  EmuCharacter('bulut', 'Bulut', packTreats, 0xFF8EC5FF, 0xFFE6F3FF, 'frog'),
  EmuCharacter('piril', 'Pırıl', packTreats, 0xFFF4F0FF, 0xFFFFFFFF, 'alien'),
  EmuCharacter('mercan', 'Mercan', packOcean, 0xFFFF7F6B, 0xFFFFE1DA, 'cat'),
  EmuCharacter('dalga', 'Dalga', packOcean, 0xFF2BB3D9, 0xFFD3F3FB, 'frog'),
  EmuCharacter('inci', 'İnci', packOcean, 0xFFEDE7F6, 0xFFFFFFFF, 'bunny'),
  EmuCharacter('yosun', 'Yosun', packOcean, 0xFF3E9C6E, 0xFFC7EBD6, 'bear'),
  EmuCharacter('lacivert', 'Lacivert', packOcean, 0xFF27407A, 0xFF8FA6DA, 'robot'),
  EmuCharacter('kopuk', 'Köpük', packOcean, 0xFFBDEBFF, 0xFFFFFFFF, 'chick'),
  // Sınırlı süreli (haftalık dönen) karakterler
  EmuCharacter('kor', 'Kor', packLimited, 0xFFFF5A36, 0xFFFFD08A, 'cat'),
  EmuCharacter('buzul', 'Buzul', packLimited, 0xFF9FE6FF, 0xFFF2FCFF, 'bear'),
  EmuCharacter('sakura', 'Sakura', packLimited, 0xFFFF9EC7, 0xFFFFE6F1, 'bunny'),
  EmuCharacter('neon', 'Neon', packLimited, 0xFF39FF9E, 0xFFCFFFE6, 'alien'),
  EmuCharacter('altin_bip', 'Altın Bip', packLimited, 0xFFFFC94A, 0xFFFFF1C4, 'robot'),
  EmuCharacter('zumrut', 'Zümrüt', packLimited, 0xFF1FB57A, 0xFFB9F5D8, 'frog'),
  // Başlangıç paketine özel
  EmuCharacter('simsek', 'Şimşek', packOffer, 0xFFFFE04A, 0xFFFFF7C2, 'chick'),
];

/// Bu haftanın sınırlı karakteri (her pazartesi değişir).
EmuCharacter limitedThisWeek([DateTime? now]) {
  final list = characters.where((c) => c.pack == packLimited).toList();
  final d = (now ?? DateTime.now()).toUtc();
  final week = d.difference(DateTime.utc(2024, 1, 1)).inDays ~/ 7; // 1 Oca 2024 pazartesi
  return list[week % list.length];
}

/// Sınırlı karakterin vitrinden kalkmasına kalan süre.
Duration limitedTimeLeft([DateTime? now]) {
  final d = (now ?? DateTime.now()).toUtc();
  final days = d.difference(DateTime.utc(2024, 1, 1)).inSeconds / 86400;
  final next = DateTime.utc(2024, 1, 1).add(Duration(days: ((days ~/ 7) + 1) * 7));
  return next.difference(d);
}

/// Sınırlı karakterin elmas fiyatı.
const limitedGemPrice = 90;

/// Kendi yapılan karakterin kimliği bu önekle başlar; ayarları kimliğin
/// içindedir (renk, karın, kulak, göz, iris). Böylece sunucuya yalnızca
/// kimlik gider ve diğer oyuncular da aynı karakteri görür.
const customPrefix = 'ozel_';

const customKinds = ['bunny', 'bear', 'cat', 'frog', 'chick', 'alien', 'robot'];
const customIris = [0xFF6B4A2B, 0xFF3FA9F5, 0xFF3FD07A, 0xFFE8434F, 0xFF9B6CF0, 0xFFF2C14E, 0xFFFF7FB0, 0xFF1E1A24];

String encodeCustom({required int body, required int belly, required String kind, required int eyes, required int iris}) {
  String hx(int c) => (c & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
  return '$customPrefix${hx(body)}_${hx(belly)}_${kind}_${eyes}_$iris';
}

EmuCharacter? _decodeCustom(String id) {
  final p = id.substring(customPrefix.length).split('_');
  if (p.length != 5) return null;
  final body = int.tryParse(p[0], radix: 16), belly = int.tryParse(p[1], radix: 16);
  final eyes = int.tryParse(p[3]), iris = int.tryParse(p[4]);
  if (body == null || belly == null || eyes == null || iris == null || !customKinds.contains(p[2])) return null;
  return EmuCharacter(id, 'Benim Karakterim', packStarter, 0xFF000000 | body, 0xFF000000 | belly, p[2],
      eyes: eyes.clamp(0, 4), iris: customIris[iris.clamp(0, customIris.length - 1)]);
}

EmuCharacter? characterById(String id) {
  if (id.startsWith(customPrefix)) return _decodeCustom(id);
  for (final c in characters) {
    if (c.id == id) return c;
  }
  return null;
}

/// Online oyuncuların sunucudan gelen gerçek karakterleri (kullanıcı kimliği → karakter).
final Map<String, String> remoteCharacters = {};

/// Tek bir oyuncunun karakteri (klan ve arkadaş listesi): sen seçtiğinle,
/// diğerleri sunucudan gelen karakterle; bilinmiyorsa kimliğe göre sabit biri.
EmuCharacter characterForUser(String user, {bool me = false}) {
  if (me) return characterById(Wallet.instance.selected) ?? characters.first;
  final known = characterById(remoteCharacters[user] ?? '');
  if (known != null) return known;
  final pool = characters.where((c) => !c.pack.pro && !c.pack.special).toList();
  var h = 0;
  for (final u in user.codeUnits) {
    h = (h * 31 + u) & 0x7fffffff;
  }
  return pool[h % pool.length];
}

/// Maçtaki her koltuğun karakteri: sen seçtiğin karakterle görünürsün.
/// Online oyuncular sunucuya bildirdikleri kendi karakterleriyle görünür
/// ([remoteCharacters]); bilinmeyenler (botlar, eski sürümler) adlarına göre
/// her maçta aynı kalan bir karakter alır.
List<EmuCharacter> seatCharacters(List<({String name, bool me})> seats) {
  final mine = characterById(Wallet.instance.selected) ?? characters.first;
  final pool = characters.where((c) => !c.pack.pro && !c.pack.special && c != mine).toList();
  final used = <EmuCharacter>{mine};
  return [
    for (final s in seats)
      if (s.me)
        mine
      else if (remoteCharacters[s.name] case final id? when characterById(id) != null)
        () {
          final c = characterById(id)!;
          used.add(c);
          return c;
        }()
      else
        () {
          var h = 0;
          for (final u in s.name.codeUnits) {
            h = (h * 31 + u) & 0x7fffffff;
          }
          for (var k = 0; k < pool.length; k++) {
            final c = pool[(h + k) % pool.length];
            if (used.add(c)) return c;
          }
          return pool[h % pool.length];
        }(),
  ];
}
