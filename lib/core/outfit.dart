import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../app/config.dart';
import 'wallet.dart';

/// Karakterin giyebildiği parçaların yuvası.
enum OutfitSlot { hat, neck, watch, shoes }

/// Dolaptaki tek parça. Marka adı ya da logosu kullanılmaz; parçalar yalnızca
/// genel bir tarzı andırır.
class OutfitItem {
  const OutfitItem(this.id, this.slot, this.trName, this.price, this.style, this.color, [this.accent = 0xFFFFFFFF]);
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
}

const outfitItems = <OutfitItem>[
  // Şapkalar
  OutfitItem('cap_black', OutfitSlot.hat, 'Düz Siperlik (Siyah)', 0, 'cap', 0xFF1E1E26, 0xFFFFD447),
  OutfitItem('cap_navy', OutfitSlot.hat, 'Düz Siperlik (Lacivert)', 25, 'cap', 0xFF1F3366, 0xFFE8E8F0),
  OutfitItem('cap_red', OutfitSlot.hat, 'Düz Siperlik (Kırmızı)', 25, 'cap', 0xFFC8283A, 0xFFFFFFFF),
  OutfitItem('crown_gold', OutfitSlot.hat, 'Altın Taç', 90, 'crown', 0xFFF2C14E, 0xFFE8434F),
  OutfitItem('beanie', OutfitSlot.hat, 'Ponponlu Bere', 20, 'beanie', 0xFF3E8F6A, 0xFFF4F1E8),
  OutfitItem('bucket', OutfitSlot.hat, 'Balıkçı Şapka', 30, 'bucket', 0xFFD9C7A0, 0xFF8A7650),
  // Kolyeler
  OutfitItem('chain_gold', OutfitSlot.neck, 'Altın Zincir', 0, 'chain', 0xFFF2C14E, 0xFFB8862A),
  OutfitItem('chain_silver', OutfitSlot.neck, 'Gümüş Zincir', 20, 'chain', 0xFFDDE3EA, 0xFF8C97A5),
  OutfitItem('pearl', OutfitSlot.neck, 'İnci Kolye', 35, 'pearl', 0xFFFFFBF2, 0xFFD9CDB8),
  OutfitItem('medal', OutfitSlot.neck, 'Madalyon', 45, 'medal', 0xFFF2C14E, 0xFFB8862A),
  // Saatler
  OutfitItem('watch_crown', OutfitSlot.watch, 'Altın Yeşil Kadran', 80, 'gold', 0xFFF2C14E, 0xFF1E7A4C),
  OutfitItem('watch_classic', OutfitSlot.watch, 'İnce Klasik', 70, 'classic', 0xFFE7B08A, 0xFFFFFBF2),
  OutfitItem('watch_diver', OutfitSlot.watch, 'Dalgıç Saati', 50, 'diver', 0xFFCFD6DE, 0xFF1A2236),
  OutfitItem('watch_sport', OutfitSlot.watch, 'Spor Saat', 0, 'sport', 0xFF2B2B33, 0xFF6CF0FF),
  // Ayakkabılar
  OutfitItem('shoe_wing', OutfitSlot.shoes, 'Kanat Çizgili Spor', 0, 'wing', 0xFFF7F7F7, 0xFF1E1E26),
  OutfitItem('shoe_star', OutfitSlot.shoes, 'Yıldızlı Eskitme', 60, 'star', 0xFFF4F1E8, 0xFFE6B53A),
  OutfitItem('shoe_stripe', OutfitSlot.shoes, 'Çift Şeritli', 40, 'stripe', 0xFFF7F7F7, 0xFF1F3366),
  OutfitItem('shoe_check', OutfitSlot.shoes, 'Damalı Kaykay', 35, 'check', 0xFF1E1E26, 0xFFF4F1E8),
  OutfitItem('shoe_high', OutfitSlot.shoes, 'Kırmızı Bilekli', 55, 'high', 0xFFC8283A, 0xFFF7F7F7),
];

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

  /// Elmasla alır ve giydirir. Elmas yetmezse false.
  bool buy(OutfitItem i) {
    if (owns(i)) return true;
    if (!Wallet.instance.spendGems(i.price)) return false;
    _p.setString('o_owned', jsonEncode([...owned, i.id]));
    wear(i);
    return true;
  }
}
