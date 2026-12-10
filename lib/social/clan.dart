import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app/config.dart';
import '../core/history.dart';
import '../core/wallet.dart';
import '../creator/app_qr.dart';

/// Klan rütbesi: klana katıldıktan sonra oynanan maç ve galibiyetlerle yükselir.
class ClanRank {
  const ClanRank(this.title, this.xp, this.sprite);
  final String title, sprite;
  final int xp;

  static const all = [
    ClanRank('Çaylak', 0, 'person'),
    ClanRank('Er', 40, 'shield'),
    ClanRank('Onbaşı', 120, 'shield'),
    ClanRank('Çavuş', 250, 'sword'),
    ClanRank('Teğmen', 450, 'sword'),
    ClanRank('Yüzbaşı', 700, 'medal'),
    ClanRank('Binbaşı', 1000, 'medal'),
    ClanRank('Komutan', 1500, 'crown'),
  ];
}

/// Klan emotu: elmasla açılır, klan kartında ve rozetinde görünür.
class ClanEmote {
  const ClanEmote(this.id, this.name, this.sprite, this.price, this.color);
  final String id, name, sprite;
  final int price;
  final Color color;

  static const all = [
    ClanEmote('roar', 'Kükreme', 'flame', 15, Color(0xFFFF7A2A)),
    ClanEmote('shield', 'Kalkan Duvarı', 'shield', 15, Color(0xFF4F8DF0)),
    ClanEmote('sword', 'Hücum!', 'sword', 18, Color(0xFFD7262E)),
    ClanEmote('crown', 'Klan Tacı', 'crown', 20, Color(0xFFFFC83A)),
    ClanEmote('skull', 'Korkusuz', 'skull', 18, Color(0xFFB8B8C8)),
    ClanEmote('trophy', 'Şampiyonluk', 'trophy', 20, Color(0xFFE6B53A)),
    ClanEmote('bolt', 'Yıldırım', 'bolt', 16, Color(0xFFFFE15A)),
    ClanEmote('heart', 'Kardeşlik', 'heart', 15, Color(0xFFFF5A8A)),
  ];
}

/// Oyuncunun klanı. Klan bu telefonda tutulur; klan kodu paylaşılarak
/// arkadaşlar aynı klana katılır.
class Clan extends ChangeNotifier {
  Clan._();
  static final instance = Clan._();

  /// Klan kurmanın bedeli (elmas).
  static const createPrice = 50;

  /// Klan özelliği bu kadar maç oynandıktan sonra açılır.
  static const unlockGames = 3;

  static const colors = [
    Color(0xFFD7262E), Color(0xFF2F6FB3), Color(0xFF2FA84F), Color(0xFFE6B53A),
    Color(0xFF8F4FD8), Color(0xFFFF7A2A), Color(0xFF1FB5B0), Color(0xFFE0E0E8),
  ];

  static const _key = 'clan.v1';

  Map<String, dynamic>? get _data {
    final raw = AppSettings.instance.prefs.getString(_key);
    if (raw == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  void _save(Map<String, dynamic>? d) {
    final p = AppSettings.instance.prefs;
    d == null ? p.remove(_key) : p.setString(_key, jsonEncode(d));
    notifyListeners();
  }

  int get gamesPlayed => MatchHistory.all().length;
  bool get unlocked => gamesPlayed >= unlockGames;

  bool get inClan => _data != null;
  String get name => '${_data?['name'] ?? ''}';
  String get tag => '${_data?['tag'] ?? ''}';
  String get code => '${_data?['code'] ?? ''}';
  bool get founder => _data?['founder'] == true;
  Color get color => colors[((_data?['color'] as num?) ?? 0).toInt().clamp(0, colors.length - 1)];
  String get badge => '${_data?['badge'] ?? 'shield'}';
  List<String> get emotes => [for (final e in (_data?['emotes'] as List? ?? const [])) '$e'];

  /// Klana katıldığı andaki maç sayısı: XP ondan sonrası için sayılır.
  int get _since => ((_data?['since'] as num?) ?? 0).toInt();

  int get xp {
    final list = MatchHistory.all();
    final after = list.length - _since;
    if (after <= 0) return founder ? 20 : 0;
    final recent = list.take(after);
    final wins = recent.where((r) => r.won).length;
    return after * 10 + wins * 15 + (founder ? 20 : 0);
  }

  ClanRank get rank => ClanRank.all.lastWhere((r) => xp >= r.xp);
  ClanRank? get nextRank {
    final i = ClanRank.all.indexOf(rank);
    return i + 1 < ClanRank.all.length ? ClanRank.all[i + 1] : null;
  }

  static String _makeCode(String name) {
    final r = Random();
    const abc = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final h = name.codeUnits.fold<int>(7, (a, b) => (a * 31 + b) & 0xFFFF);
    return '${abc[h % abc.length]}${List.generate(5, (_) => abc[r.nextInt(abc.length)]).join()}';
  }

  /// Klan kurar: elmas yetmezse ya da ad uygunsuzsa mesaj döner.
  String? create(String name, String tag, int color, String badge) {
    final n = name.trim(), t = tag.trim().toUpperCase();
    if (!unlocked) return 'Klan için önce $unlockGames maç oyna.';
    if (n.length < 3) return 'Klan adı en az 3 harf olmalı.';
    if (t.length < 2 || t.length > 4) return 'Kısaltma 2-4 harf olmalı.';
    if (Wallet.instance.gems < createPrice) return 'Klan kurmak için $createPrice elmas gerekir.';
    Wallet.instance.addGems(-createPrice);
    _save({'name': n, 'tag': t, 'code': _makeCode(n), 'founder': true, 'color': color, 'badge': badge, 'emotes': <String>[], 'since': gamesPlayed});
    return null;
  }

  /// Arkadaşının paylaştığı klan koduyla katılır.
  String? join(String code, String name) {
    final c = code.trim().toUpperCase();
    if (!unlocked) return 'Klan için önce $unlockGames maç oyna.';
    if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(c)) return 'Klan kodu 6 karakter olmalı.';
    final n = name.trim().isEmpty ? 'Klan $c' : name.trim();
    _save({'name': n, 'tag': c.substring(0, 3), 'code': c, 'founder': false, 'color': c.codeUnitAt(0) % colors.length, 'badge': 'shield', 'emotes': <String>[], 'since': gamesPlayed});
    return null;
  }

  void leave() => _save(null);

  bool owns(ClanEmote e) => emotes.contains(e.id);

  String? buyEmote(ClanEmote e) {
    if (owns(e)) return null;
    if (Wallet.instance.gems < e.price) return '${e.price} elmas gerekir.';
    Wallet.instance.addGems(-e.price);
    final d = _data!..['emotes'] = [...emotes, e.id];
    _save(d);
    return null;
  }

  void setBadge(String sprite) {
    final d = _data;
    if (d == null) return;
    _save(d..['badge'] = sprite);
  }

  String get inviteText => '$name [$tag] klanıma katıl! Emu Açık Artırma\'da Arkadaşlar > Klan > "Koda katıl" ile bu kodu yaz: $code\n$kAppSiteUrl';
}
