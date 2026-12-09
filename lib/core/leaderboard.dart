import 'package:flutter/foundation.dart';

import '../online/backend.dart';

class LeaderRow {
  const LeaderRow(this.rank, this.name, this.points, this.wins, this.me);
  final int rank, points, wins;
  final String name;
  final bool me;
}

/// Haftalık liderlik tablosu (sunucuda; galibiyet +3, maç +1 puan).
abstract final class Leaderboard {
  static Future<void> report({required String name, required bool won}) async {
    if (!Backend.instance.available) return;
    try {
      await Backend.instance.ensureSession();
      await Backend.instance.db.rpc('report_match', params: {'p_name': name, 'p_won': won});
    } catch (e) {
      debugPrint('Leaderboard.report: $e');
    }
  }

  /// İlk 50 ve benim satırım (listede yoksa ayrı). Hata olursa istisna.
  static Future<(List<LeaderRow>, LeaderRow?)> top() async {
    if (!Backend.instance.available) throw const BackendUnavailable();
    await Backend.instance.ensureSession();
    final res = Map<String, dynamic>.from(await Backend.instance.db.rpc('weekly_top') as Map);
    final rows = [
      for (final r in (res['top'] as List? ?? const []))
        LeaderRow((r['r'] as num).toInt(), '${r['name']}', (r['points'] as num).toInt(), (r['wins'] as num).toInt(), r['me'] == true),
    ];
    final m = res['me'];
    final me = m == null
        ? null
        : LeaderRow((m['r'] as num).toInt(), 'Sen', (m['points'] as num).toInt(), (m['wins'] as num).toInt(), true);
    return (rows, me);
  }
}
