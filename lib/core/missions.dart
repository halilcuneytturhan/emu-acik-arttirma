import 'package:flutter/foundation.dart';

import '../app/config.dart';
import 'cup.dart';
import 'season.dart';
import 'wallet.dart';

/// Günlük görev: her gün tarihe göre havuzdan 3 görev seçilir.
class Mission {
  const Mission(this.id, this.text, this.goal, this.gems, this.event);
  final String id, text;
  final int goal, gems;

  /// Hangi olay ilerletir: 'match', 'win', 'sport', 'online', 'bots'.
  final String event;
}

const _pool = [
  Mission('m3', '3 maç oyna', 3, 20, 'match'),
  Mission('m5', '5 maç oyna', 5, 35, 'match'),
  Mission('w1', '1 maç kazan', 1, 15, 'win'),
  Mission('w2', '2 maç kazan', 2, 30, 'win'),
  Mission('w3', '3 maç kazan', 3, 45, 'win'),
  Mission('s1', 'Bir spor maçı oyna', 1, 15, 'sport'),
  Mission('s3', '3 spor maçı oyna', 3, 30, 'sport'),
  Mission('o1', 'Arkadaşlarınla 1 maç oyna', 1, 25, 'online'),
  Mission('b2', 'Botlara karşı 2 maç oyna', 2, 20, 'bots'),
];

/// Başarım: bir kez alınan kalıcı ödül.
class Achievement {
  const Achievement(this.id, this.title, this.text, this.gems, this.sprite, this.progress, this.goal);
  final String id, title, text, sprite;
  final int gems, goal;
  final int Function() progress;
}

class Missions extends ChangeNotifier {
  Missions._();
  static final instance = Missions._();

  static String _day([DateTime? d]) {
    final t = d ?? DateTime.now();
    return '${t.year}-${t.month}-${t.day}';
  }

  static int _stat(String k) => AppSettings.instance.prefs.getInt('stat_$k') ?? 0;

  /// Bugünün 3 görevi (tarihe göre sabit, herkes için aynı).
  List<Mission> today([DateTime? d]) {
    final t = d ?? DateTime.now();
    final seed = t.year * 372 + t.month * 31 + t.day;
    final idx = <int>[];
    var x = seed;
    while (idx.length < 3) {
      x = (x * 1103515245 + 12345) & 0x7fffffff;
      final k = x % _pool.length;
      // Aynı olaydan iki görev gelmesin.
      if (!idx.contains(k) && !idx.any((i) => _pool[i].event == _pool[k].event)) idx.add(k);
    }
    return [for (final i in idx) _pool[i]];
  }

  void _rollDay() {
    final p = AppSettings.instance.prefs;
    final d = _day();
    if (p.getString('mis_day') == d) return;
    p.setString('mis_day', d);
    for (final m in _pool) {
      p.remove('mis_p_${m.id}');
      p.remove('mis_c_${m.id}');
    }
  }

  int progress(Mission m) {
    _rollDay();
    return (AppSettings.instance.prefs.getInt('mis_p_${m.id}') ?? 0).clamp(0, m.goal);
  }

  bool claimed(Mission m) {
    _rollDay();
    return AppSettings.instance.prefs.getBool('mis_c_${m.id}') ?? false;
  }

  bool canClaim(Mission m) => !claimed(m) && progress(m) >= m.goal;

  int get readyCount =>
      today().where(canClaim).length + achievements.where(canClaimAch).length;

  void claim(Mission m) {
    if (!canClaim(m)) return;
    AppSettings.instance.prefs.setBool('mis_c_${m.id}', true);
    Wallet.instance.addGems(m.gems);
    notifyListeners();
  }

  /// Maç bitti: görevleri ve istatistikleri ilerletir.
  void onMatch({required bool won, required bool sport, required String kind}) {
    _rollDay();
    final p = AppSettings.instance.prefs;
    final events = {'match', if (won) 'win', if (sport) 'sport', if (kind == 'online') 'online', if (kind == 'bots') 'bots'};
    for (final m in today()) {
      if (events.contains(m.event)) p.setInt('mis_p_${m.id}', (p.getInt('mis_p_${m.id}') ?? 0) + 1);
    }
    p.setInt('stat_matches', _stat('matches') + 1);
    if (won) p.setInt('stat_wins', _stat('wins') + 1);
    if (sport) p.setInt('stat_sport', _stat('sport') + 1);
    if (kind == 'online') p.setInt('stat_online', _stat('online') + 1);
    notifyListeners();
  }

  // ------------------------------------------------------------- başarımlar

  static final achievements = <Achievement>[
    Achievement('a_w1', 'İlk Zafer', 'İlk maçını kazan', 20, 'trophy', () => _stat('wins'), 1),
    Achievement('a_w10', 'Seri Galip', '10 maç kazan', 50, 'medal', () => _stat('wins'), 10),
    Achievement('a_w50', 'Usta', '50 maç kazan', 120, 'crown', () => _stat('wins'), 50),
    Achievement('a_w100', 'Efsane', '100 maç kazan', 250, 'star', () => _stat('wins'), 100),
    Achievement('a_m25', 'Müdavim', '25 maç oyna', 40, 'clock', () => _stat('matches'), 25),
    Achievement('a_s10', 'Çok Yönlü', '10 spor maçı oyna', 40, 'ball', () => _stat('sport'), 10),
    Achievement('a_o5', 'Sosyal', 'Arkadaşlarınla 5 maç oyna', 50, 'people', () => _stat('online'), 5),
    Achievement('a_c10', 'Koleksiyoncu', '10 karakterin olsun', 60, 'gallery',
        () => characters.where((c) => Wallet.instance.owns(c.id)).length, 10),
    Achievement('a_cup', 'Kupa Avcısı', 'Haftalık kupayı kazan', 80, 'trophy', () => WeeklyCup.wins, 1),
    Achievement('a_sea', 'Sezon Yıldızı', 'Sezonda 10. seviyeye ulaş', 80, 'flame', () => Season.level(), 10),
  ];

  static bool achClaimed(Achievement a) => AppSettings.instance.prefs.getBool('ach_${a.id}') ?? false;
  static bool canClaimAch(Achievement a) => !achClaimed(a) && a.progress() >= a.goal;

  void claimAch(Achievement a) {
    if (!canClaimAch(a)) return;
    AppSettings.instance.prefs.setBool('ach_${a.id}', true);
    Wallet.instance.addGems(a.gems);
    notifyListeners();
  }
}
