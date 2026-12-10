import 'dart:convert';
import 'dart:math';

import '../app/config.dart';
import 'ball_skin.dart';
import 'goal_fx.dart';
import 'history.dart';
import '../match/kit.dart';
import 'wallet.dart';

/// Sezon kartı ödülü.
class SeasonReward {
  const SeasonReward({this.gems = 0, this.tokens = 0, this.character, this.box});
  final int gems, tokens;
  final String? character;

  /// Sürpriz kutu: içinden mağazadaki bir karakter, forma, top ya da gol
  /// efekti çıkar (hepsine sahipsen kutunun değeri kadar elmas).
  final SeasonBox? box;

  String get label => box != null
      ? box!.name
      : character != null
      ? (characterById(character!)?.name ?? 'Karakter')
      : gems > 0
      ? '$gems elmas'
      : '$tokens jeton';
}

/// Sürpriz kutu kademesi: değeri (elmas karşılığı) kutuya göre belli.
class SeasonBox {
  const SeasonBox(this.id, this.name, this.min, this.max);
  final String id, name;

  /// İçinden çıkacak ürünün elmas değeri aralığı.
  final int min, max;

  static const bronze = SeasonBox('bronze', 'Bronz kutu', 0, 70);
  static const silver = SeasonBox('silver', 'Gümüş kutu', 50, 100);
  static const gold = SeasonBox('gold', 'Altın kutu', 80, 150);
  static const legend = SeasonBox('legend', 'Efsane kutu', 120, 9999);

  /// Elmas/jeton çıkma olasılığı ve miktarları (kutu açılışıyla aynı).
  (double, int, int, int) get currency => switch (id) {
    'bronze' => (0.35, 8, 15, 1),
    'silver' => (0.3, 15, 30, 2),
    'gold' => (0.25, 30, 60, 4),
    _ => (0.25, 150, 250, 12),
  };

  static const all = [bronze, silver, gold, legend];

  String get valueLabel => max >= 9999 ? '$min+ elmas değerinde' : '$min–$max elmas değerinde';
}

/// Aylık sezon kartı: oynadıkça XP, her 100 XP bir seviye.
/// Ücretsiz yolda küçük ödüller, Sezon Kartı alanlara büyük ödüller.
abstract final class Season {
  static const levels = 20;
  static const xpPerLevel = 100;
  static const winXp = 40, playXp = 15;

  /// Sezon Kartının elmas fiyatı (gerçek para ürünü: Store.seasonPassId).
  static const gemPrice = 450;

  static String key([DateTime? now]) {
    final d = now ?? DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}';
  }

  static String name([DateTime? now]) {
    const months = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
    return '${months[(now ?? DateTime.now()).month - 1]} Sezonu';
  }

  static Duration timeLeft([DateTime? now]) {
    final d = now ?? DateTime.now();
    return DateTime(d.year, d.month + 1).difference(d);
  }

  /// Bu ayki maçlardan XP (galibiyet 40, diğer maçlar 15).
  static int xp([List<MatchRecord>? list]) {
    final d = DateTime.now();
    var x = 0;
    for (final m in list ?? MatchHistory.all()) {
      final a = m.at.toLocal();
      if (a.year != d.year || a.month != d.month) continue;
      x += m.won ? winXp : playXp;
    }
    return x;
  }

  static int level([List<MatchRecord>? list]) => ((xp(list) + adLevels * xpPerLevel) ~/ xpPerLevel).clamp(0, levels);

  static SeasonReward free(int lv) => switch (lv) {
    10 || 20 => const SeasonReward(box: SeasonBox.bronze),
    _ when lv % 5 == 0 => const SeasonReward(gems: 15),
    _ => const SeasonReward(tokens: 1),
  };

  /// Kart yolu: 4 seviyede bir sürpriz kutu (gittikçe değerli).
  static SeasonReward premium(int lv) => switch (lv) {
    4 => const SeasonReward(box: SeasonBox.bronze),
    8 => const SeasonReward(box: SeasonBox.silver),
    12 => const SeasonReward(box: SeasonBox.silver),
    16 => const SeasonReward(box: SeasonBox.gold),
    20 => const SeasonReward(box: SeasonBox.legend),
    _ => lv.isEven ? const SeasonReward(gems: 40) : const SeasonReward(tokens: 3),
  };

  static bool isBox(int lv) => free(lv).box != null || premium(lv).box != null;

  /// Kutuyu açar: sahip olmadığın, değeri kutuya uyan rastgele bir ürün.
  /// Dönüş: çıkan ürünün adı (ör. "Karakter: Kor").
  static String openBox(SeasonBox b, [Random? rng]) {
    final r = rng ?? Random();
    final w = Wallet.instance;
    bool fits(int p) => p > 0 && p >= b.min && p <= b.max;
    final pool = <(String, int, void Function())>[
      for (final c in characters)
        if (!w.owns(c.id) && fits(Wallet.characterPrice(c))) ('Karakter: ${c.name}', Wallet.characterPrice(c), () => w.unlockCharacter(c.id)),
      // Sınırlı (haftalık) karakterler de kutudan çıkabilir.
      for (final c in characters)
        if (c.pack == packLimited && !w.owns(c.id) && fits(limitedGemPrice)) ('Karakter: ${c.name}', limitedGemPrice, () => w.unlockCharacter(c.id)),
      for (final k in kitSets)
        if (!KitSetStore.owned.contains(k.id) && fits(k.price)) ('Forma: ${k.name}', k.price, () { w.addGems(k.price); KitSetStore.buy(k); }),
      for (final x in ballSkins)
        if (!BallSkinStore.owns(x.id) && fits(x.price)) ('Top: ${x.name}', x.price, () { w.addGems(x.price); BallSkinStore.buy(x); }),
      for (final x in goalEffects)
        if (!GoalFxStore.owns(x.id) && fits(x.price)) ('Gol efekti: ${x.name}', x.price, () { w.addGems(x.price); GoalFxStore.buy(x); }),
    ];
    // Bazen ürün yerine elmas/jeton çıkar: miktar kutunun kademesine göre
    // (küçük kutularda az, Efsane kutuda bol).
    final (chance, gemLo, gemHi, tok) = b.currency;
    if (pool.isNotEmpty && r.nextDouble() < chance) {
      if (r.nextBool()) {
        final g = gemLo + r.nextInt(gemHi - gemLo + 1);
        w.addGems(g);
        return '$g elmas';
      }
      w.addTokens(tok);
      return '$tok jeton';
    }
    if (pool.isEmpty) {
      // Hepsi sende: kutunun değeri kadar elmas.
      final g = b.max >= 9999 ? b.min * 2 : (b.min + b.max) ~/ 2;
      w.addGems(max(g, 20));
      return '${max(g, 20)} elmas';
    }
    // Karakterler biraz daha sık çıkar.
    final weighted = [for (final e in pool) ...List.filled(e.$1.startsWith('Karakter') ? 2 : 1, e)];
    final e = weighted[r.nextInt(weighted.length)];
    e.$3();
    return e.$1;
  }

  // ---------------------------------------------------------- reklamla kademe
  /// 5 ödüllü reklam = 1 kademe (100 XP). Günde en çok 10 reklam.
  static const adsPerLevel = 5, adsPerDay = 10;
  static String get _adKey => 'season_ads_${key()}';
  static String get _adDayKey => 'season_ads_day';

  /// Bu sezon reklamla kazanılan kademe sayısı.
  static int get adLevels => (AppSettings.instance.prefs.getInt(_adKey) ?? 0) ~/ adsPerLevel;

  /// Sıradaki kademe için izlenen reklam (0..4).
  static int get adProgress => (AppSettings.instance.prefs.getInt(_adKey) ?? 0) % adsPerLevel;

  static String get _today {
    final d = DateTime.now();
    return '${d.year}-${d.month}-${d.day}';
  }

  static int get adsLeftToday {
    final p = AppSettings.instance.prefs;
    final raw = p.getString(_adDayKey) ?? '';
    final used = raw.startsWith('$_today|') ? int.tryParse(raw.split('|').last) ?? 0 : 0;
    return max(0, adsPerDay - used);
  }

  /// Bir reklam sayar; kademe tamamlandıysa true.
  static bool countAd() {
    final p = AppSettings.instance.prefs;
    final n = (p.getInt(_adKey) ?? 0) + 1;
    p.setInt(_adKey, n);
    p.setString(_adDayKey, '$_today|${adsPerDay - adsLeftToday + 1}');
    return n % adsPerLevel == 0;
  }

  static String get _passKey => 'season_pass_${key()}';
  static String get _claimKey => 'season_claim_${key()}';

  static bool get hasPass => AppSettings.instance.prefs.getBool(_passKey) ?? false;
  static void grantPass() => AppSettings.instance.prefs.setBool(_passKey, true);

  static Set<String> get _claimed {
    final raw = AppSettings.instance.prefs.getString(_claimKey);
    return raw == null ? {} : (jsonDecode(raw) as List).cast<String>().toSet();
  }

  static bool claimed(int lv, bool prem) => _claimed.contains('${prem ? 'p' : 'f'}$lv');

  static bool canClaim(int lv, bool prem) => lv <= level() && !claimed(lv, prem) && (!prem || hasPass);

  static int get unclaimed {
    var n = 0;
    for (var lv = 1; lv <= levels; lv++) {
      if (canClaim(lv, false)) n++;
      if (canClaim(lv, true)) n++;
    }
    return n;
  }

  /// Son açılan kutudan çıkan ürün (ekranda gösterilir).
  static String? lastBox;

  /// Ödülü verir.
  static bool claim(int lv, bool prem) {
    if (!canClaim(lv, prem)) return false;
    final r = prem ? premium(lv) : free(lv);
    final w = Wallet.instance;
    lastBox = r.box == null ? null : openBox(r.box!);
    if (r.gems > 0) w.addGems(r.gems);
    if (r.tokens > 0) w.addTokens(r.tokens);
    if (r.character != null) w.unlockCharacter(r.character!);
    AppSettings.instance.prefs.setString(_claimKey, jsonEncode([..._claimed, '${prem ? 'p' : 'f'}$lv']));
    return true;
  }

  /// Sezon Kartını elmasla alır.
  static bool buyWithGems() {
    final w = Wallet.instance;
    if (hasPass || w.gems < gemPrice) return false;
    w.addGems(-gemPrice);
    grantPass();
    return true;
  }
}
