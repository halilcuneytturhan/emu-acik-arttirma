import 'dart:convert';

import '../app/config.dart';
import 'history.dart';
import 'wallet.dart';

/// Sezon kartı ödülü.
class SeasonReward {
  const SeasonReward({this.gems = 0, this.tokens = 0, this.character});
  final int gems, tokens;
  final String? character;

  String get label => character != null
      ? (characterById(character!)?.name ?? 'Karakter')
      : gems > 0
      ? '$gems elmas'
      : '$tokens jeton';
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

  static int level([List<MatchRecord>? list]) => (xp(list) ~/ xpPerLevel).clamp(0, levels);

  static SeasonReward free(int lv) => switch (lv % 5) {
    0 => const SeasonReward(gems: 15),
    _ => const SeasonReward(tokens: 1),
  };

  static SeasonReward premium(int lv) => switch (lv) {
    5 => const SeasonReward(character: 'kor'),
    10 => const SeasonReward(character: 'sakura'),
    15 => const SeasonReward(character: 'altin_bip'),
    20 => const SeasonReward(character: 'zumrut'),
    _ => lv.isEven ? const SeasonReward(gems: 40) : const SeasonReward(tokens: 3),
  };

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

  /// Ödülü verir.
  static bool claim(int lv, bool prem) {
    if (!canClaim(lv, prem)) return false;
    final r = prem ? premium(lv) : free(lv);
    final w = Wallet.instance;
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
