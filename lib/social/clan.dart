import '../l10n/lang.dart';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app/config.dart';
import '../core/history.dart';
import '../core/wallet.dart';
import '../creator/app_qr.dart';
import '../core/nickname.dart';
import '../online/backend.dart';

/// Klan rütbesi: klana katıldıktan sonra oynanan maç ve galibiyetlerle yükselir.
class ClanRank {
  const ClanRank(this._title, this.xp, this.sprite);
  final String _title, sprite;

  /// Güncel dilde rütbe adı.
  String get title => L(_title);
  final int xp;

  static final all = [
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

  static List<ClanEmote> get all => [
    ClanEmote('roar', L('Kükreme'), 'flame', 15, Color(0xFFFF7A2A)),
    ClanEmote('shield', L('Kalkan Duvarı'), 'shield', 15, Color(0xFF4F8DF0)),
    ClanEmote('sword', L('Hücum!'), 'sword', 18, Color(0xFFD7262E)),
    ClanEmote('crown', L('Klan Tacı'), 'crown', 20, Color(0xFFFFC83A)),
    ClanEmote('skull', L('Korkusuz'), 'skull', 18, Color(0xFFB8B8C8)),
    ClanEmote('trophy', L('Şampiyonluk'), 'trophy', 20, Color(0xFFE6B53A)),
    ClanEmote('bolt', L('Yıldırım'), 'bolt', 16, Color(0xFFFFE15A)),
    ClanEmote('heart', L('Kardeşlik'), 'heart', 15, Color(0xFFFF5A8A)),
  ];
}

/// Klan üyesi (sunucudan).
class ClanMember {
  const ClanMember(this.user, this.nickname, this.xp, this.owner, this.me, this.emotes);
  final String user, nickname;
  final int xp;
  final bool owner, me;
  final List<String> emotes;

  ClanRank get rank => ClanRank.all.lastWhere((r) => xp >= r.xp);

  factory ClanMember.fromJson(Map<String, dynamic> j) => ClanMember(
    '${j['user']}',
    '${j['nickname']}',
    ((j['xp'] as num?) ?? 0).toInt(),
    j['owner'] == true,
    j['me'] == true,
    [for (final e in (j['emotes'] as List? ?? const [])) '$e'],
  );
}

/// Oyuncunun klanı: çevrimiçi. Klan, üyeler ve rütbeler sunucuda tutulur;
/// telefonda son hâli saklanır (bağlantı yokken de görünsün diye).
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

  /// Eski (yalnız telefonda tutulan) klan: ilk açılışta sunucuya taşınır.
  static const _legacyKey = 'clan.v1';
  static const _key = 'clan.v2';
  static const _sinceKey = 'clan.since';

  bool busy = false;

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
    if (d == null || d.isEmpty || d['code'] == null) {
      p.remove(_key);
      p.remove(_sinceKey);
    } else {
      p.setString(_key, jsonEncode(d));
    }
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

  List<ClanMember> get members => [
    for (final m in (_data?['members'] as List? ?? const [])) ClanMember.fromJson(Map<String, dynamic>.from(m as Map)),
  ];

  ClanMember? get _me => members.where((m) => m.me).firstOrNull;
  /// Satın alınan emotlar oyuncunundur: klandan ayrılınca da kaybolmaz.
  static const _emoteKey = 'clan.emotes';
  List<String> get emotes => {...(AppSettings.instance.prefs.getStringList(_emoteKey) ?? const []), ...?_me?.emotes}.toList();

  /// Klana katıldığı andaki maç sayısı: XP ondan sonrası için sayılır.
  int get _since => AppSettings.instance.prefs.getInt(_sinceKey) ?? gamesPlayed;

  /// Bu telefonda klana katıldıktan sonra oynanan maçlardan XP. Sunucudaki
  /// XP hiç düşmez (başka telefondan kazanılanı da korur).
  int get _localXp {
    final list = MatchHistory.all();
    final after = list.length - _since;
    final base = founder ? 20 : 0;
    if (after <= 0) return base;
    final wins = list.take(after).where((r) => r.won).length;
    return base + after * 10 + wins * 15;
  }

  int get xp => max(_localXp, _me?.xp ?? 0);

  ClanRank get rank => ClanRank.all.lastWhere((r) => xp >= r.xp);
  ClanRank? get nextRank {
    final i = ClanRank.all.indexOf(rank);
    return i + 1 < ClanRank.all.length ? ClanRank.all[i + 1] : null;
  }

  String get _nick {
    final n = AppSettings.instance.nickname.trim();
    return n.isEmpty ? L('Oyuncu') : n;
  }

  static String _err(Object e) {
    final m = '$e';
    if (e is BackendUnavailable) return L('Klan için çevrimiçi bağlantı gerekli.');
    if (m.contains('clan_not_found')) return L('Bu kodla bir klan bulunamadı.');
    if (m.contains('clan_full')) return L('Bu klan dolu (en çok 30 kişi).');
    if (m.contains('already_in_clan')) return L('Zaten bir klandasın.');
    if (m.contains('not_owner')) return L('Bunu yalnız klan kurucusu yapabilir.');
    return L('Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.');
  }

  Future<String?> _call(String fn, Map<String, dynamic> params) async {
    if (!Backend.instance.available) return _err(const BackendUnavailable());
    busy = true;
    notifyListeners();
    try {
      await Backend.instance.ensureSession();
      final res = await Backend.instance.db.rpc(fn, params: params);
      if (res is Map) {
        _save(Map<String, dynamic>.from(res));
      } else if (fn == 'clan_get' || fn == 'clan_leave') {
        _save(null);
      }
      return null;
    } catch (e) {
      return _err(e);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Sunucudan son hâli alır, kendi XP'ini gönderir; eski yerel klanı taşır.
  /// "Online verilerimi sil" sonrası: klan üyeliği sunucuda silindi.
  void forgetLocal() => _save(null);

  Future<void> refresh() async {
    if (!Backend.instance.available) return;
    final legacy = AppSettings.instance.prefs.getString(_legacyKey);
    if (legacy != null) {
      AppSettings.instance.prefs.remove(_legacyKey);
      try {
        final d = Map<String, dynamic>.from(jsonDecode(legacy) as Map);
        if (d['founder'] == true) {
          await _call('clan_create', {'p_name': d['name'], 'p_tag': d['tag'], 'p_color': d['color'] ?? 0, 'p_badge': d['badge'] ?? 'shield', 'p_nickname': _nick});
        } else if (d['code'] != null) {
          await _call('clan_join', {'p_code': d['code'], 'p_nickname': _nick});
        }
        AppSettings.instance.prefs.setInt(_sinceKey, ((d['since'] as num?) ?? gamesPlayed).toInt());
      } catch (_) {}
    }
    final err = await _call('clan_get', {});
    if (err == null && inClan) await _sync();
  }

  Future<String?> _sync({String? badgeChange}) =>
      _call('clan_update_me', {'p_xp': xp, 'p_emotes': emotes, 'p_nickname': _nick, 'p_badge': badgeChange});

  /// Klan kurar: elmas yetmezse ya da ad uygunsuzsa mesaj döner. Elmas,
  /// klan sunucuda kurulduktan sonra düşülür.
  Future<String?> create(String name, String tag, int color, String badge) async {
    final n = name.trim(), t = tag.trim().toUpperCase();
    if (!unlocked) return Lf('Klan için önce {0} maç oyna.', {'0': unlockGames});
    if (n.length < 3 || n.length > 18) return L('Klan adı 3-18 harf olmalı.');
    if (!RegExp(r'^[A-Z0-9ÇĞİÖŞÜ]{2,4}$').hasMatch(t)) return L('Kısaltma 2-4 harf/rakam olmalı.');
    final bad = nicknameProblem(n) ?? nicknameProblem(t);
    if (bad != null) return L('Bu klan adı uygun değil, başka bir ad seç.');
    if (Wallet.instance.gems < createPrice) return Lf('Klan kurmak için {0} elmas gerekir.', {'0': createPrice});
    final err = await _call('clan_create', {'p_name': n, 'p_tag': t, 'p_color': color, 'p_badge': badge, 'p_nickname': _nick});
    if (err != null) return err;
    Wallet.instance.addGems(-createPrice);
    AppSettings.instance.prefs.setInt(_sinceKey, gamesPlayed);
    notifyListeners();
    return null;
  }

  /// Arkadaşının paylaştığı klan koduyla katılır.
  Future<String?> join(String code) async {
    final c = code.trim().toUpperCase();
    if (!unlocked) return Lf('Klan için önce {0} maç oyna.', {'0': unlockGames});
    if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(c)) return L('Klan kodu 6 karakter olmalı.');
    final err = await _call('clan_join', {'p_code': c, 'p_nickname': _nick});
    if (err != null) return err;
    AppSettings.instance.prefs.setInt(_sinceKey, gamesPlayed);
    notifyListeners();
    return null;
  }

  Future<String?> leave() async {
    final err = await _call('clan_leave', {});
    if (err == null) _save(null);
    return err;
  }

  /// Bekleyen klan davetlerim (oyun içinden gelenler).
  List<({String clan, String code, String name, String tag, String from})> invites = const [];

  Future<void> loadInvites() async {
    if (!Backend.instance.available) return;
    try {
      await Backend.instance.ensureSession();
      final r = await Backend.instance.db.rpc('clan_invites_mine');
      invites = [
        for (final e in (r as List? ?? const []))
          (clan: '${e['clan']}', code: '${e['code']}', name: '${e['name']}', tag: '${e['tag']}', from: '${e['from']}'),
      ];
      notifyListeners();
    } catch (_) {}
  }

  /// Arkadaşı klana davet eder. Hata yoksa null.
  Future<String?> inviteFriend(String user) async {
    try {
      await Backend.instance.ensureSession();
      await Backend.instance.db.rpc('clan_invite', params: {'p_user': user});
      return null;
    } catch (e) {
      if ('$e'.contains('not_friend')) return L('Yalnız arkadaşlarını davet edebilirsin.');
      return _err(e);
    }
  }

  Future<void> dismissInvite(String clan) async {
    invites = [for (final i in invites) if (i.clan != clan) i];
    notifyListeners();
    try {
      await Backend.instance.db.rpc('clan_invite_dismiss', params: {'p_clan': clan});
    } catch (_) {}
  }

  Future<String?> kick(ClanMember m) => _call('clan_kick', {'p_user': m.user});

  bool owns(ClanEmote e) => emotes.contains(e.id);

  Future<String?> buyEmote(ClanEmote e) async {
    if (owns(e)) return null;
    if (Wallet.instance.gems < e.price) return Lf('{0} elmas gerekir.', {'0': e.price});
    final before = _data;
    // Önce sunucuya yazılır; olmazsa elmas düşülmez.
    final mine = [...emotes, e.id];
    final err = await _call('clan_update_me', {'p_xp': xp, 'p_emotes': mine, 'p_nickname': _nick, 'p_badge': null});
    if (err != null) {
      if (before != null) _save(before);
      return err;
    }
    Wallet.instance.addGems(-e.price);
    AppSettings.instance.prefs.setStringList(_emoteKey, mine);
    notifyListeners();
    return null;
  }

  Future<String?> setBadge(String sprite) async {
    if (!founder) return L('Klan rozetini yalnız kurucu değiştirebilir.');
    return _sync(badgeChange: sprite);
  }

  String get inviteText => Lf('{0} [{1}] klanıma katıl! Emu Açık Artırma\'da Arkadaşlar > Klan > "Koda katıl" ile bu kodu yaz: {2}\n{3}', {'0': name, '1': tag, '2': code, '3': kAppSiteUrl});
}
