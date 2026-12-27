import 'package:flutter/foundation.dart';

import '../core/char_level.dart';
import '../core/history.dart';
import '../core/leaderboard.dart';
import '../core/wallet.dart';
import 'backend.dart';

/// Bir oyuncunun herkese açık bilgileri: seviye, karakter kademesi, haftalık sıra.
class PlayerCardData {
  const PlayerCardData({this.level, this.pro = false, this.charTier, this.week, this.weekKnown = false});

  /// Seviye; oyuncu hiç bildirmediyse null.
  final int? level;
  final bool pro;
  final int? charTier;

  /// Bu haftaki sıra, puan, galibiyet ve maç; bu hafta oynamadıysa null.
  final ({int rank, int points, int wins, int matches})? week;

  /// Haftalık sıra sorulabildi mi (null [week] "oynamadı" mı demek).
  final bool weekKnown;

  static PlayerCardData parse(Map<String, dynamic> r) {
    final w = r['week'];
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    return PlayerCardData(
      level: r['known'] == false ? null : n(r['rank']),
      pro: r['pro'] == true,
      charTier: r['known'] == false ? null : CharLevel.tierOfXp(n(r['charXp'])),
      week: w is Map ? (rank: n(w['r']), points: n(w['points']), wins: n(w['wins']), matches: n(w['matches'])) : null,
      weekKnown: true,
    );
  }

  /// Sunucudan okur. Yeni işlev henüz kurulmadıysa odadaki kartla yetinir.
  static Future<PlayerCardData?> fetch(String user, {String? roomId}) async {
    final b = Backend.instance;
    try {
      final r = await b.rpc('player_card', {'p_user': user});
      if (r.isNotEmpty) {
        final ch = r['character'];
        if (ch is String) remoteCharacters[user] = ch;
        return parse(r);
      }
    } catch (e) {
      debugPrint('player_card: $e');
    }
    if (roomId == null) return null;
    try {
      final r = await b.rpc('room_cards', {'p_room': roomId});
      for (final c in (r['cards'] as List? ?? const [])) {
        if ((c as Map)['user'] == user) return PlayerCardData(level: (c['rank'] as num?)?.toInt(), pro: c['pro'] == true);
      }
    } catch (e) {
      debugPrint('room_cards: $e');
    }
    return null;
  }

  /// Kendi kartın: seviye ve kademe telefondan, haftalık sıra sunucudan.
  static PlayerCardData mine([({int rank, int points, int wins, int matches})? week, bool known = false]) => PlayerCardData(
    level: PlayerRank.level(),
    pro: Wallet.instance.pro,
    charTier: CharLevel.tierIndex(Wallet.instance.selected),
    week: week,
    weekKnown: known,
  );

  static Future<PlayerCardData> fetchMine() async {
    try {
      final (_, me) = await Leaderboard.top();
      return mine(me == null ? null : (rank: me.rank, points: me.points, wins: me.wins, matches: me.matches), true);
    } catch (e) {
      debugPrint('player_card: $e');
      return mine();
    }
  }
}
