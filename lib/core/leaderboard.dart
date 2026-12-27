import 'package:flutter/foundation.dart';

import '../online/backend.dart';

class LeaderRow {
  const LeaderRow(this.rank, this.name, this.points, this.wins, this.me, {this.user, int? matches}) : matches = matches ?? points - 2 * wins;
  final int rank, points, wins;
  final String name;
  final bool me;

  /// Oynanan maç: galibiyet 3, diğerleri 1 puan. Çıkma cezası olunca puandan
  /// bulunamaz, sunucu ayrıca gönderir.
  final int matches;

  /// Oyuncu kimliği (eski sunucuda yok): satıra dokununca kartı açılır.
  final String? user;
}

/// Haftalık liderlik tablosu (sunucuda; galibiyet +3, maç +1 puan).
/// Yalnızca çevrimiçi maçlar sayılır: sonucu sunucu kendi kaydından okur,
/// telefon sadece "bu maçı say" der; kazanıp kazanmadığını söyleyemez.
abstract final class Leaderboard {
  static Future<void> reportOnline({required String matchId, required String name}) async {
    if (!Backend.instance.available) return;
    try {
      await Backend.instance.ensureSession();
      await Backend.instance.db.rpc('report_online', params: {'p_match': matchId, 'p_name': name});
    } catch (e) {
      debugPrint('Leaderboard.report: $e');
    }
  }

  /// Çevrimiçi maçı yarıda bırakınca bu haftaki puan da düşer.
  static Future<void> reportLeave() async {
    try {
      await Backend.instance.rpc('report_leave', const {});
    } catch (e) {
      debugPrint('Leaderboard.leave: $e');
    }
  }

  /// İlk 50 ve benim satırım (listede yoksa ayrı). Hata olursa istisna.
  static Future<(List<LeaderRow>, LeaderRow?)> top() async {
    if (!Backend.instance.available) throw const BackendUnavailable();
    await Backend.instance.ensureSession();
    final res = Map<String, dynamic>.from(await Backend.instance.db.rpc('weekly_top') as Map);
    final rows = [
      for (final r in (res['top'] as List? ?? const []))
        LeaderRow((r['r'] as num).toInt(), '${r['name']}', (r['points'] as num).toInt(), (r['wins'] as num).toInt(), r['me'] == true, user: r['user'] as String?, matches: (r['matches'] as num?)?.toInt()),
    ];
    final m = res['me'];
    final me = m == null
        ? null
        : LeaderRow((m['r'] as num).toInt(), 'Sen', (m['points'] as num).toInt(), (m['wins'] as num).toInt(), true, user: m['user'] as String?, matches: (m['matches'] as num?)?.toInt());
    return (rows, me);
  }
}
