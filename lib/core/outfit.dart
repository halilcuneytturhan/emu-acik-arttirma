import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../app/config.dart';
import 'wallet.dart';

/// Karakterin giyebildiği parçaların yuvası.
enum OutfitSlot { hat, glasses, neck, watch, shoes }

/// Dolaptaki tek parça. Marka adı ya da logosu kullanılmaz; parçalar yalnızca
/// genel bir tarzı andırır.
class OutfitItem {
  const OutfitItem(this.id, this.slot, this.trName, this.price, this.style, this.color, [this.accent = 0xFFFFFFFF, this.isNew = false]);
  final String id;
  final OutfitSlot slot;
  final String trName;

  /// Elmas fiyatı (0 = ücretsiz).
  final int price;

  /// Çizim biçimi (yuvaya göre): cap/beanie/bucket, chain/pearl/medal,
  /// gold/classic/diver/sport, wing/star/stripe/check/high.
  final String style;
  final int color;
  final int accent;

  /// Yeni gelen: mağazada ve dolapta öne alınır, alınana kadar YENİ etiketi taşır.
  final bool isNew;
}

const outfitItems = <OutfitItem>[
  // Şapkalar
  OutfitItem('cap_black', OutfitSlot.hat, 'Düz Siperlik (Siyah)', 0, 'cap', 0xFF1E1E26, 0xFFFFD447),
  OutfitItem('cap_navy', OutfitSlot.hat, 'Düz Siperlik (Lacivert)', 25, 'cap', 0xFF1F3366, 0xFFE8E8F0),
  OutfitItem('cap_red', OutfitSlot.hat, 'Düz Siperlik (Kırmızı)', 25, 'cap', 0xFFC8283A, 0xFFFFFFFF),
  OutfitItem('crown_gold', OutfitSlot.hat, 'Altın Taç', 90, 'crown', 0xFFF2C14E, 0xFFE8434F),
  OutfitItem('beanie', OutfitSlot.hat, 'Ponponlu Bere', 20, 'beanie', 0xFF3E8F6A, 0xFFF4F1E8),
  OutfitItem('bucket', OutfitSlot.hat, 'Balıkçı Şapka', 30, 'bucket', 0xFFD9C7A0, 0xFF8A7650),
  OutfitItem('cap_white', OutfitSlot.hat, 'Düz Siperlik (Beyaz)', 25, 'cap', 0xFFF4F4F6, 0xFF1F3366),
  OutfitItem('cap_green', OutfitSlot.hat, 'Düz Siperlik (Yeşil)', 25, 'cap', 0xFF1E6B45, 0xFFF2C14E),
  OutfitItem('beanie_red', OutfitSlot.hat, 'Kırmızı Bere', 20, 'beanie', 0xFFC8283A, 0xFFFFFFFF),
  OutfitItem('fedora', OutfitSlot.hat, 'Fötr Şapka', 45, 'fedora', 0xFF3A3A44, 0xFFB8862A),
  OutfitItem('crown_silver', OutfitSlot.hat, 'Gümüş Taç', 70, 'crown', 0xFFDDE3EA, 0xFF3FA9F5),
  // Gözlükler
  OutfitItem('glass_sun', OutfitSlot.glasses, 'Siyah Güneş Gözlüğü', 0, 'sun', 0xFF1E1E26, 0xFF3A3A44),
  OutfitItem('glass_gold', OutfitSlot.glasses, 'Altın Çerçeve Pilot', 50, 'aviator', 0xFFF2C14E, 0xFF5A4A30),
  OutfitItem('glass_round', OutfitSlot.glasses, 'Yuvarlak Çerçeve', 30, 'round', 0xFF2A2A30, 0x55FFFFFF),
  OutfitItem('glass_star', OutfitSlot.glasses, 'Yıldız Parti Gözlüğü', 35, 'star', 0xFFFF7FB0, 0xFFFFE27A),
  OutfitItem('glass_visor', OutfitSlot.glasses, 'Spor Vizör', 45, 'visor', 0xFF3FA9F5, 0xFF9B6CF0),
  // Kolyeler
  OutfitItem('chain_gold', OutfitSlot.neck, 'Altın Zincir', 0, 'chain', 0xFFF2C14E, 0xFFB8862A),
  OutfitItem('chain_silver', OutfitSlot.neck, 'Gümüş Zincir', 20, 'chain', 0xFFDDE3EA, 0xFF8C97A5),
  OutfitItem('pearl', OutfitSlot.neck, 'İnci Kolye', 35, 'pearl', 0xFFFFFBF2, 0xFFD9CDB8),
  OutfitItem('medal', OutfitSlot.neck, 'Madalyon', 45, 'medal', 0xFFF2C14E, 0xFFB8862A),
  OutfitItem('chain_rose', OutfitSlot.neck, 'Rose Altın Zincir', 35, 'chain', 0xFFE7B08A, 0xFFB07A55),
  OutfitItem('pearl_black', OutfitSlot.neck, 'Siyah İnci', 50, 'pearl', 0xFF2E2A3A, 0xFF8C86A0),
  OutfitItem('medal_silver', OutfitSlot.neck, 'Gümüş Madalyon', 40, 'medal', 0xFFDDE3EA, 0xFF8C97A5),
  OutfitItem('bowtie', OutfitSlot.neck, 'Papyon', 25, 'bowtie', 0xFFC8283A, 0xFF8A1A26),
  OutfitItem('bowtie_black', OutfitSlot.neck, 'Siyah Papyon', 25, 'bowtie', 0xFF1E1E26, 0xFF000000),
  // Saatler
  OutfitItem('watch_crown', OutfitSlot.watch, 'Altın Yeşil Kadran', 80, 'gold', 0xFFF2C14E, 0xFF1E7A4C),
  OutfitItem('watch_classic', OutfitSlot.watch, 'İnce Klasik', 70, 'classic', 0xFFE7B08A, 0xFFFFFBF2),
  OutfitItem('watch_diver', OutfitSlot.watch, 'Dalgıç Saati', 50, 'diver', 0xFFCFD6DE, 0xFF1A2236),
  OutfitItem('watch_sport', OutfitSlot.watch, 'Spor Saat', 0, 'sport', 0xFF2B2B33, 0xFF6CF0FF),
  OutfitItem('watch_gold_black', OutfitSlot.watch, 'Altın Siyah Kadran', 85, 'gold', 0xFFF2C14E, 0xFF1E1E26),
  OutfitItem('watch_ice', OutfitSlot.watch, 'Buz Mavisi Kadran', 90, 'gold', 0xFFE6EAF0, 0xFF8EC5FF),
  OutfitItem('watch_classic_gold', OutfitSlot.watch, 'Klasik Altın', 75, 'classic', 0xFFF2C14E, 0xFFFFFBF2),
  OutfitItem('watch_diver_green', OutfitSlot.watch, 'Yeşil Dalgıç', 60, 'diver', 0xFFCFD6DE, 0xFF1E6B45),
  OutfitItem('watch_sport_pink', OutfitSlot.watch, 'Pembe Spor Saat', 20, 'sport', 0xFFFF7FB0, 0xFFFFFFFF),
  // Ayakkabılar
  OutfitItem('shoe_wing', OutfitSlot.shoes, 'Kanat Çizgili Spor', 0, 'wing', 0xFFF7F7F7, 0xFF1E1E26),
  OutfitItem('shoe_star', OutfitSlot.shoes, 'Yıldızlı Eskitme', 60, 'star', 0xFFF4F1E8, 0xFFE6B53A),
  OutfitItem('shoe_stripe', OutfitSlot.shoes, 'Çift Şeritli', 40, 'stripe', 0xFFF7F7F7, 0xFF1F3366),
  OutfitItem('shoe_check', OutfitSlot.shoes, 'Damalı Kaykay', 35, 'check', 0xFF1E1E26, 0xFFF4F1E8),
  OutfitItem('shoe_high', OutfitSlot.shoes, 'Kırmızı Bilekli', 55, 'high', 0xFFC8283A, 0xFFF7F7F7),
  OutfitItem('shoe_wing_red', OutfitSlot.shoes, 'Kırmızı Kanatlı Spor', 35, 'wing', 0xFFF7F7F7, 0xFFC8283A),
  OutfitItem('shoe_wing_black', OutfitSlot.shoes, 'Siyah Spor', 40, 'wing', 0xFF1E1E26, 0xFFF7F7F7),
  OutfitItem('shoe_star_black', OutfitSlot.shoes, 'Siyah Yıldızlı', 60, 'star', 0xFF2A2A30, 0xFFF4F1E8),
  OutfitItem('shoe_check_red', OutfitSlot.shoes, 'Kırmızı Damalı', 35, 'check', 0xFFC8283A, 0xFFF4F1E8),
  OutfitItem('shoe_high_blue', OutfitSlot.shoes, 'Mavi Bilekli', 55, 'high', 0xFF1F3366, 0xFFF7F7F7),
  OutfitItem('shoe_boot', OutfitSlot.shoes, 'Kahve Bot', 50, 'boot', 0xFF7A4A28, 0xFF3A2414),
  // 2026-12 yeni gelenler
  OutfitItem('cowboy', OutfitSlot.hat, 'Kovboy Şapkası', 55, 'cowboy', 0xFF9A6236, 0xFFF2C14E, true),
  OutfitItem('tophat', OutfitSlot.hat, 'Silindir Şapka', 65, 'tophat', 0xFF22222A, 0xFFC8283A, true),
  OutfitItem('party', OutfitSlot.hat, 'Parti Külahı', 20, 'party', 0xFFFF5FA2, 0xFFFFE27A, true),
  OutfitItem('beret', OutfitSlot.hat, 'Ressam Beresi', 30, 'beret', 0xFFB3263A, 0xFF7A1626, true),
  OutfitItem('phones', OutfitSlot.hat, 'DJ Kulaklık', 60, 'phones', 0xFF2A2A34, 0xFF35E0D0, true),
  OutfitItem('santa', OutfitSlot.hat, 'Yılbaşı Şapkası', 35, 'santa', 0xFFD4232F, 0xFFFFFFFF, true),
  OutfitItem('grad', OutfitSlot.hat, 'Mezuniyet Kepi', 40, 'grad', 0xFF23243A, 0xFFF2C14E, true),
  OutfitItem('pirate', OutfitSlot.hat, 'Korsan Şapkası', 70, 'pirate', 0xFF1E1E26, 0xFFF4F1E8, true),
  OutfitItem('chef', OutfitSlot.hat, 'Aşçı Şapkası', 30, 'chef', 0xFFFFFFFF, 0xFFD5DCE6, true),
  OutfitItem('flowers', OutfitSlot.hat, 'Çiçek Tacı', 35, 'flowers', 0xFFFF8FB8, 0xFFFFE27A, true),
  OutfitItem('halo', OutfitSlot.hat, 'Melek Halesi', 80, 'halo', 0xFFFFE27A, 0xFFFFF7D0, true),
  OutfitItem('horns', OutfitSlot.hat, 'Şeytan Boynuzu', 50, 'horns', 0xFFD4232F, 0xFF5E0C14, true),
  OutfitItem('wizard', OutfitSlot.hat, 'Büyücü Şapkası', 85, 'wizard', 0xFF4B2FA8, 0xFFFFD84A, true),
  OutfitItem('viking', OutfitSlot.hat, 'Viking Miğferi', 75, 'viking', 0xFFA9B2BE, 0xFFF4EBD8, true),
  OutfitItem('cap_pink', OutfitSlot.hat, 'Düz Siperlik (Pembe)', 25, 'cap', 0xFFF27FB0, 0xFFFFFFFF, true),
  OutfitItem('glass_heart', OutfitSlot.glasses, 'Kalp Gözlük', 35, 'heart', 0xFFE8345E, 0xFFFF9DB8, true),
  OutfitItem('glass_pixel', OutfitSlot.glasses, 'Piksel Gözlük', 60, 'pixel', 0xFF15151B, 0xFFFFFFFF, true),
  OutfitItem('glass_3d', OutfitSlot.glasses, '3B Sinema Gözlüğü', 25, 'cinema', 0xFFF4F4F6, 0xFFE8343F, true),
  OutfitItem('glass_ski', OutfitSlot.glasses, 'Kayak Gözlüğü', 55, 'ski', 0xFFFF8A2E, 0xFF4A2FD0, true),
  OutfitItem('glass_cat', OutfitSlot.glasses, 'Kedi Gözü Çerçeve', 40, 'cat', 0xFF8A2BD0, 0xFFF0C8FF, true),
  OutfitItem('scarf_red', OutfitSlot.neck, 'Kırmızı Beyaz Atkı', 30, 'scarf', 0xFFD4232F, 0xFFFFFFFF, true),
  OutfitItem('scarf_blue', OutfitSlot.neck, 'Lacivert Sarı Çizgili Atkı', 30, 'scarf', 0xFF1F3366, 0xFFFFD84A, true),
  OutfitItem('tie', OutfitSlot.neck, 'Kravat', 25, 'tie', 0xFF1F4FD1, 0xFFBFD2FF, true),
  OutfitItem('pendant_heart', OutfitSlot.neck, 'Kalp Kolye', 45, 'heart', 0xFFE8345E, 0xFFDDE3EA, true),
  OutfitItem('pendant_gem', OutfitSlot.neck, 'Elmas Kolye', 95, 'gem', 0xFF6FE3FF, 0xFFDDE3EA, true),
  OutfitItem('lei', OutfitSlot.neck, 'Çiçek Kolye', 30, 'lei', 0xFFFF7A4A, 0xFFFFE27A, true),
  OutfitItem('bandana', OutfitSlot.neck, 'Bandana', 25, 'bandana', 0xFFC8283A, 0xFFFFFFFF, true),
  OutfitItem('watch_square', OutfitSlot.watch, 'Kare Altın', 80, 'square', 0xFFF2C14E, 0xFF15151B, true),
  OutfitItem('watch_digital', OutfitSlot.watch, 'Retro Dijital', 35, 'digital', 0xFF3A3F4A, 0xFFB9D8A0, true),
  OutfitItem('watch_chrono', OutfitSlot.watch, 'Yarış Kronografı', 85, 'chrono', 0xFF2A2A32, 0xFFD4232F, true),
  OutfitItem('watch_moon', OutfitSlot.watch, 'Ay Evreli', 95, 'moon', 0xFFDDE3EA, 0xFF16255E, true),
  OutfitItem('watch_skeleton', OutfitSlot.watch, 'İskelet Mekanizma', 110, 'skeleton', 0xFFE7B08A, 0xFF2A2230, true),
  OutfitItem('watch_rainbow', OutfitSlot.watch, 'Gökkuşağı Çerçeve', 120, 'rainbow', 0xFFF2C14E, 0xFF15151B, true),
  OutfitItem('watch_diver_orange', OutfitSlot.watch, 'Turuncu Dalgıç', 60, 'diver', 0xFFCFD6DE, 0xFFF07A1E, true),
  OutfitItem('shoe_light', OutfitSlot.shoes, 'Işıklı Spor', 75, 'light', 0xFF20222E, 0xFF35E0D0, true),
  OutfitItem('shoe_skate', OutfitSlot.shoes, 'Tekerlekli Paten', 70, 'skate', 0xFFF7F7F7, 0xFFFF5FA2, true),
  OutfitItem('shoe_cleat', OutfitSlot.shoes, 'Altın Krampon', 85, 'cleat', 0xFFF2C14E, 0xFF15151B, true),
  OutfitItem('shoe_bunny', OutfitSlot.shoes, 'Tavşan Terlik', 45, 'bunny', 0xFFFFD3E2, 0xFFFF8FB8, true),
  OutfitItem('shoe_rain', OutfitSlot.shoes, 'Yağmur Çizmesi', 35, 'rain', 0xFFFFD02E, 0xFFD99A00, true),
  OutfitItem('shoe_flame', OutfitSlot.shoes, 'Alevli Spor', 65, 'flame', 0xFF1E1E26, 0xFFFF6A1E, true),
];

/// Vitrin sırası: ücretsiz parça, yeni gelenler, sonra eskiler.
List<OutfitItem> outfitShelf(OutfitSlot s) => [
  for (final want in [0, 1, 2])
    for (final i in outfitItems)
      if (i.slot == s && (i.price == 0 ? 0 : (i.isNew ? 1 : 2)) == want) i,
];

/// Günün fırsatı: her gün herkese aynı parça, %40 indirimli.
abstract final class DailyDeal {
  static const percent = 40;

  static OutfitItem of(DateTime now) {
    final pool = [for (final i in outfitItems) if (i.price >= 40) i];
    // Ardışık günler farklı yuvalara düşsün diye havuz geniş adımla gezilir.
    final day = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(2026)).inDays;
    var step = 17;
    while (pool.length.gcd(step) != 1) {
      step++;
    }
    return pool[(day * step) % pool.length];
  }

  static OutfitItem get item => of(DateTime.now());
  static bool isDeal(OutfitItem i) => item.id == i.id;

  static Duration get left {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day + 1).difference(n);
  }
}

OutfitItem? outfitItemById(String? id) {
  if (id == null) return null;
  for (final i in outfitItems) {
    if (i.id == id) return i;
  }
  return null;
}

/// Giyilen parçalar (yuva başına en fazla bir).
class Outfit {
  const Outfit([this.items = const {}]);
  final Map<OutfitSlot, OutfitItem> items;

  OutfitItem? operator [](OutfitSlot s) => items[s];
  bool get isEmpty => items.isEmpty;

  Outfit wear(OutfitItem i) => Outfit({...items, i.slot: i});
  Outfit without(OutfitSlot s) => Outfit({...items}..remove(s));

  @override
  bool operator ==(Object o) =>
      o is Outfit && o.items.length == items.length && items.entries.every((e) => o.items[e.key]?.id == e.value.id);

  @override
  int get hashCode => Object.hashAll(OutfitSlot.values.map((s) => items[s]?.id));

  /// Oyuncunun kendi giydikleri.
  static Outfit get mine => Wardrobe.instance.outfit;
}

/// Sahip olunan ve giyilen parçalar (cihazda saklanır).
class Wardrobe {
  Wardrobe._();
  static final Wardrobe instance = Wardrobe._();

  SharedPreferences get _p => AppSettings.instance.prefs;

  Set<String> get owned {
    final raw = _p.getString('o_owned');
    final s = <String>{for (final i in outfitItems) if (i.price == 0) i.id};
    if (raw != null) s.addAll((jsonDecode(raw) as List).cast<String>());
    return s;
  }

  bool owns(OutfitItem i) => owned.contains(i.id);

  Outfit? _cache;
  Outfit get outfit => _cache ??= Outfit({
    for (final s in OutfitSlot.values)
      if (outfitItemById(_p.getString('o_${s.name}')) case final i?) s: i,
  });

  void wear(OutfitItem i) {
    if (!owns(i)) return;
    _p.setString('o_${i.slot.name}', i.id);
    _cache = null;
    Wallet.instance.touch();
  }

  void takeOff(OutfitSlot s) {
    _p.remove('o_${s.name}');
    _cache = null;
    Wallet.instance.touch();
  }

  /// Bugün ödenecek elmas (günün fırsatı indirimli).
  int priceOf(OutfitItem i) => DailyDeal.isDeal(i) ? (i.price * (100 - DailyDeal.percent) / 100).round() : i.price;

  /// Alınan (ücretsiz olmayan) parça sayısı.
  int get bought => outfitItems.where((i) => i.price > 0 && owns(i)).length;

  /// Kombini giyer: sahip olunmayan parçalar atlanır, boş yuvalar çıkarılır.
  void wearAll(Outfit o) {
    for (final s in OutfitSlot.values) {
      final i = o[s];
      i != null && owns(i) ? _p.setString('o_${s.name}', i.id) : _p.remove('o_${s.name}');
    }
    _cache = null;
    Wallet.instance.touch();
  }

  /// Sahip olunan parçalardan rastgele kombin; giyilenden farklı olur.
  Outfit randomOutfit([Random? rng]) {
    final r = rng ?? Random();
    Outfit pick() => Outfit({
      for (final s in OutfitSlot.values)
        if (r.nextDouble() < 0.85) s: (outfitItems.where((i) => i.slot == s && owns(i)).toList()..shuffle(r)).first,
    });
    var o = pick();
    for (var k = 0; k < 8 && (o.isEmpty || o == outfit); k++) {
      o = pick();
    }
    return o;
  }

  static const comboCount = 3;

  /// Kayıtlı kombin (boşsa null).
  Outfit? combo(int k) {
    final ids = _p.getStringList('o_combo_$k');
    if (ids == null) return null;
    return Outfit({for (final id in ids) if (outfitItemById(id) case final i?) i.slot: i});
  }

  void saveCombo(int k, Outfit o) {
    _p.setStringList('o_combo_$k', [for (final i in o.items.values) i.id]);
    Wallet.instance.touch();
  }

  /// Elmasla alır ve giydirir. Elmas yetmezse false.
  bool buy(OutfitItem i) {
    if (owns(i)) return true;
    if (!Wallet.instance.spendGems(priceOf(i))) return false;
    _p.setString('o_owned', jsonEncode([...owned, i.id]));
    wear(i);
    return true;
  }
}
