import '../l10n/lang.dart';
import 'dart:convert';
import 'dart:math';

import '../app/config.dart';
import '../game/evaluator.dart';
import '../game/session.dart';

/// Biten bir maçın özeti. Yalnızca bu telefonda saklanır.
class MatchRecord {
  const MatchRecord({
    required this.at,
    required this.categoryId,
    required this.categoryTitle,
    required this.kind,
    required this.players,
    required this.winners,
    required this.myResult,
    this.myScore,
  });

  final DateTime at;
  final String categoryId;
  final String categoryTitle;

  /// 'bots', 'local' (aynı telefon) veya 'online'.
  final String kind;
  final int players;
  final List<String> winners;

  /// 'win', 'loss' ya da aynı telefonda oynandıysa (kim olduğun belli değil) 'none'.
  final String myResult;
  final double? myScore;

  bool get won => myResult == 'win';
  bool get counted => myResult != 'none';

  Map<String, dynamic> toJson() => {
    'at': at.toUtc().toIso8601String(),
    'cat': categoryId,
    'title': categoryTitle,
    'kind': kind,
    'n': players,
    'winners': winners,
    'me': myResult,
    if (myScore != null) 'score': myScore,
  };

  factory MatchRecord.fromJson(Map<String, dynamic> j) => MatchRecord(
    at: DateTime.parse(j['at'] as String).toLocal(),
    categoryId: j['cat'] as String,
    categoryTitle: j['title'] as String,
    kind: j['kind'] as String,
    players: j['n'] as int,
    winners: (j['winners'] as List).cast<String>(),
    myResult: j['me'] as String,
    myScore: (j['score'] as num?)?.toDouble(),
  );

  /// Sonuç ekranındaki maçtan kayıt üretir.
  static MatchRecord from(AuctionSession s, Verdict v, {required String kind}) {
    final seats = s.seats;
    final me = seats.indexWhere((x) => x.isMe);
    final myTeam = me < 0 ? null : v.teams.where((t) => t.team == me).firstOrNull;
    return MatchRecord(
      at: DateTime.now(),
      categoryId: s.category.id,
      categoryTitle: s.category.title,
      kind: kind,
      players: seats.length,
      winners: [for (final w in v.winners) seats[w].name],
      myResult: me < 0 ? 'none' : (v.winners.contains(me) ? 'win' : 'loss'),
      myScore: myTeam?.total,
    );
  }
}

/// Kategori bazında özet.
class CategoryStat {
  CategoryStat(this.id, this.title);
  final String id;
  final String title;
  int played = 0;
  int wins = 0;
}

/// Maç geçmişi: en yeni başta, en fazla [limit] kayıt.
abstract final class MatchHistory {
  static const _key = 'history.v1';
  static const limit = 200;

  static List<MatchRecord> all() {
    final raw = AppSettings.instance.prefs.getString(_key);
    if (raw == null) return [];
    try {
      return [for (final e in jsonDecode(raw) as List) MatchRecord.fromJson(Map<String, dynamic>.from(e as Map))];
    } catch (_) {
      return [];
    }
  }

  static Future<void> add(MatchRecord r) async {
    final list = [r, ...all()];
    if (list.length > limit) list.removeRange(limit, list.length);
    await AppSettings.instance.prefs.setString(_key, jsonEncode([for (final m in list) m.toJson()]));
  }

  static Future<void> clear() async {
    await AppSettings.instance.prefs.remove(_key);
    await AppSettings.instance.prefs.remove(PlayerRank._lostKey);
  }

  /// Oynanan maç sayısına göre sıralı kategori özetleri.
  static List<CategoryStat> byCategory(List<MatchRecord> list) {
    final m = <String, CategoryStat>{};
    for (final r in list) {
      final c = m.putIfAbsent(r.categoryId, () => CategoryStat(r.categoryId, r.categoryTitle));
      c.played++;
      if (r.won) c.wins++;
    }
    return m.values.toList()..sort((a, b) => b.played.compareTo(a.played));
  }

  /// Bugüne kadarki en uzun galibiyet serisi.
  static int bestStreak(List<MatchRecord> list) {
    var n = 0, best = 0;
    for (final r in list.where((r) => r.counted)) {
      n = r.won ? n + 1 : 0;
      if (n > best) best = n;
    }
    return best;
  }

  /// Arka arkaya kazanılan son maç sayısı (aynı telefon maçları sayılmaz).
  static int currentStreak(List<MatchRecord> list) {
    var n = 0;
    for (final r in list.where((r) => r.counted)) {
      if (!r.won) break;
      n++;
    }
    return n;
  }
}

/// Rütbe: online ve tek başına oynanan maçlardan kazanılan puan.
/// Kazanılan maç 3, kaybedilen 1 puan. Maçta en yüksek rütbelinin parası görünür.
abstract final class PlayerRank {
  static const titles = ['Çaylak', 'Tüccar', 'Koleksiyoner', 'Müzayedeci', 'Usta', 'Efsane'];
  static const _need = [0, 10, 30, 60, 100, 160];

  static int points([List<MatchRecord>? list]) {
    final p = (list ?? MatchHistory.all()).where((r) => r.counted).fold(0, (a, r) => a + (r.won ? 3 : 1));
    return list == null ? max(0, p - _lost) : p;
  }

  /// Maçı yarıda bırakmanın bedeli (bir galibiyet kadar).
  static const leavePenalty = 3;
  static const _lostKey = 'rank_lost';
  static int get _lost => AppSettings.instance.prefs.getInt(_lostKey) ?? 0;

  /// Yarıda bırakılan maç: puan düşer, sıfırın altına inmez.
  static void leftMatch() => AppSettings.instance.prefs.setInt(_lostKey, _lost + min(leavePenalty, points()));

  /// 0..99 arası seviye (sunucuya gönderilen).
  static int level([List<MatchRecord>? list]) => (points(list) ~/ 4).clamp(0, 99);

  static int tierOfLevel(int level) {
    final p = level * 4;
    var t = 0;
    for (var i = 0; i < _need.length; i++) {
      if (p >= _need[i]) t = i;
    }
    return t;
  }

  static String title([List<MatchRecord>? list]) => L(titles[tierOfLevel(level(list))]);

  /// Seviyeden güncel dilde rütbe adı.
  static String titleOf(int level) => L(titles[tierOfLevel(level)]);

  /// Bir sonraki rütbeye ilerleme (0..1) ve kalan puan.
  static (double, int) progress([List<MatchRecord>? list]) {
    final p = points(list);
    final t = tierOfLevel(level(list));
    if (t == _need.length - 1) return (1, 0);
    final a = _need[t], b = _need[t + 1];
    return (((p - a) / (b - a)).clamp(0, 1).toDouble(), b - p);
  }
}
