import '../l10n/lang.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' show Random;

import 'package:flutter/foundation.dart';

import '../app/config.dart';
import '../online/backend.dart';
import 'cup.dart';
import 'history.dart';
import 'outfit.dart';
import 'season.dart';
import 'wallet.dart';

/// Günlük görev. Her oyuncuya her gün sunucuda kendine özel 3 görev atanır
/// (`emu_aa.my_missions`); sunucuya ulaşılamazsa cihazda kişiye özel yedek seçim yapılır.
class Mission {
  const Mission(this.id, this.text, this.goal, this.gems, this.event);
  final String id, text;
  final int goal, gems;

  /// Hangi olay ilerletir: 'match', 'win', 'sport', 'online', 'bots'.
  final String event;
}

final _pool = [
  Mission('m3', L('3 maç oyna'), 3, 20, 'match'),
  Mission('m5', L('5 maç oyna'), 5, 35, 'match'),
  Mission('w1', L('1 maç kazan'), 1, 15, 'win'),
  Mission('w2', L('2 maç kazan'), 2, 30, 'win'),
  Mission('w3', L('3 maç kazan'), 3, 45, 'win'),
  Mission('s1', L('Bir spor maçı oyna'), 1, 15, 'sport'),
  Mission('s3', L('3 spor maçı oyna'), 3, 30, 'sport'),
  Mission('o1', L('Arkadaşlarınla 1 maç oyna'), 1, 25, 'online'),
  Mission('b2', L('Botlara karşı 2 maç oyna'), 2, 20, 'bots'),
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

  static String _isoDay([DateTime? d]) {
    final t = d ?? DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)}';
  }

  /// Sunucudan gelen bugünün görevleri (gün değiştiyse null).
  List<Mission>? _serverToday() {
    final raw = AppSettings.instance.prefs.getString('mis_srv');
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      if (j['day'] != _isoDay()) return null;
      final list = [
        for (final m in (j['missions'] as List).cast<Map<String, dynamic>>())
          Mission(m['id'] as String, m['text'] as String, (m['goal'] as num).toInt(), (m['gems'] as num).toInt(), m['event'] as String),
      ];
      return list.length == 3 ? list : null;
    } catch (_) {
      return null;
    }
  }

  /// Bugünün 3 görevi: sunucunun kişiye özel seçimi; yoksa bu cihaza özel yedek seçim.
  List<Mission> today([DateTime? d]) {
    if (d != null) return _pick(d);
    final list = _serverToday() ?? _pick();
    final (from, to) = _swapped();
    final i = list.indexWhere((m) => m.id == from);
    if (i < 0 || to == null || list.any((m) => m.id == to.id)) return list;
    return [...list]..[i] = to;
  }

  /// Bugün değiştirilen görev: (eski kimlik, yeni görev). Yalnız bu cihazda
  /// tutulur; sunucunun verdiği listenin üstüne uygulanır.
  (String?, Mission?) _swapped() {
    final v = AppSettings.instance.prefs.getStringList('mis_swap');
    if (v == null || v.length != 3 || v[0] != _day()) return (null, null);
    return (v[1], _pool.where((m) => m.id == v[2]).firstOrNull);
  }

  /// Bugün için [m] yerine gelebilecek görevler (olayı listede olmayanlar).
  List<Mission> _swapOptions() {
    final events = today().map((m) => m.event).toSet();
    return [for (final m in _pool) if (!events.contains(m.event)) m];
  }

  /// Görev değiştirilebilir mi: ödülü hazır ya da alınmış değil, bugün hiç değişmemiş.
  bool canSwap(Mission m) => _swapped().$1 == null && !claimed(m) && !canClaim(m) && _swapOptions().isNotEmpty;

  /// [m] yerine rastgele başka bir görev koyar.
  void swap(Mission m, [Random? rng]) {
    if (!canSwap(m)) return;
    final opts = _swapOptions();
    final to = opts[(rng ?? Random()).nextInt(opts.length)];
    final p = AppSettings.instance.prefs;
    p.remove('mis_p_${to.id}');
    p.remove('mis_c_${to.id}');
    p.setStringList('mis_swap', [_day(), m.id, to.id]);
    notifyListeners();
  }

  List<Mission> _pick([DateTime? d]) {
    final t = d ?? DateTime.now();
    // Kişiye özel tohum: oyuncu kimliği (yoksa cihaz kimliği) + tarih.
    final who = Backend.instance.available ? (Backend.instance.userId ?? _deviceSeed()) : _deviceSeed();
    final seed = (t.year * 372 + t.month * 31 + t.day) ^ who.hashCode;
    final idx = <int>[];
    var x = seed & 0x7fffffff;
    while (idx.length < 3) {
      x = (x * 1103515245 + 12345) & 0x7fffffff;
      final k = x % _pool.length;
      // Aynı olaydan iki görev gelmesin.
      if (!idx.contains(k) && !idx.any((i) => _pool[i].event == _pool[k].event)) idx.add(k);
    }
    return [for (final i in idx) _pool[i]];
  }

  static String _deviceSeed() {
    final p = AppSettings.instance.prefs;
    var id = p.getString('mis_seed');
    if (id == null) {
      id = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
      p.setString('mis_seed', id);
    }
    return id;
  }

  bool _syncing = false;

  /// Sunucudaki kişisel görevleri çeker (ya da maç olayını bildirir) ve yerel
  /// ilerlemeyle birleştirir. İnternet yoksa sessizce yerel kalır.
  Future<void> sync({List<String>? events}) async {
    if (!Backend.instance.available || (_syncing && events == null)) return;
    _syncing = true;
    try {
      await Backend.instance.ensureSession();
      final res = events == null
          ? await Backend.instance.db.rpc('my_missions')
          : await Backend.instance.db.rpc('mission_event', params: {'p_events': events});
      if (res is! Map) return;
      final p = AppSettings.instance.prefs;
      final before = today().map((m) => m.id).join(',');
      p.setString('mis_srv', jsonEncode({'day': res['day'], 'missions': res['missions']}));
      _rollDay();
      // Görev listesi değiştiyse (ilk eşitleme) yerel ilerleme sunucununkiyle başlar.
      final fresh = today().map((m) => m.id).join(',') != before;
      for (final m in (res['missions'] as List).cast<Map<String, dynamic>>()) {
        final id = m['id'] as String;
        final srv = (m['progress'] as num).toInt();
        final local = p.getInt(Lf('mis_p_{0}', {'0': id})) ?? 0;
        p.setInt(Lf('mis_p_{0}', {'0': id}), fresh ? srv : (srv > local ? srv : local));
        if (m['claimed'] == true) p.setBool(Lf('mis_c_{0}', {'0': id}), true);
      }
      notifyListeners();
    } catch (_) {
      // Çevrimdışı ya da tablo henüz kurulmadı: yerel görevlerle devam.
    } finally {
      _syncing = false;
    }
  }

  void _rollDay() {
    final p = AppSettings.instance.prefs;
    final d = _day();
    if (p.getString('mis_day') == d) return;
    p.setString('mis_day', d);
    for (final m in _pool) {
      p.remove(Lf('mis_p_{0}', {'0': m.id}));
      p.remove(Lf('mis_c_{0}', {'0': m.id}));
    }
    // Yeni gün: kişisel görevler sunucudan.
    unawaited(sync());
  }

  int progress(Mission m) {
    _rollDay();
    return (AppSettings.instance.prefs.getInt(Lf('mis_p_{0}', {'0': m.id})) ?? 0).clamp(0, m.goal);
  }

  bool claimed(Mission m) {
    _rollDay();
    return AppSettings.instance.prefs.getBool(Lf('mis_c_{0}', {'0': m.id})) ?? false;
  }

  bool canClaim(Mission m) => !claimed(m) && progress(m) >= m.goal;

  int get readyCount =>
      today().where(canClaim).length + achievements.where(canClaimAch).length;

  /// Ödülü alır; [doubled] reklam izlendiyse 2 katını verir.
  void claim(Mission m, {bool doubled = false}) {
    if (!canClaim(m)) return;
    AppSettings.instance.prefs.setBool(Lf('mis_c_{0}', {'0': m.id}), true);
    Wallet.instance.addGems(doubled ? m.gems * 2 : m.gems);
    notifyListeners();
    // Sunucuda da alındı olarak işaretlenir; başka cihazda ikinci kez alınamaz.
    if (Backend.instance.available && _serverToday() != null) {
      unawaited(() async {
        try {
          await Backend.instance.db.rpc('claim_mission', params: {'p_id': m.id});
        } catch (_) {}
      }());
    }
  }

  /// Maç bitti: görevleri ve istatistikleri ilerletir.
  void onMatch({required bool won, required bool sport, required String kind}) {
    _rollDay();
    final p = AppSettings.instance.prefs;
    final events = {'match', if (won) 'win', if (sport) 'sport', if (kind == 'online') 'online', if (kind == 'bots') 'bots'};
    for (final m in today()) {
      if (events.contains(m.event)) p.setInt(Lf('mis_p_{0}', {'0': m.id}), (p.getInt(Lf('mis_p_{0}', {'0': m.id})) ?? 0) + 1);
    }
    p.setInt('stat_matches', _stat('matches') + 1);
    if (won) p.setInt('stat_wins', _stat('wins') + 1);
    if (sport) p.setInt('stat_sport', _stat('sport') + 1);
    if (kind == 'online') p.setInt('stat_online', _stat('online') + 1);
    notifyListeners();
    unawaited(sync(events: events.toList()));
  }

  // ------------------------------------------------------------- başarımlar

  static List<Achievement> get achievements => <Achievement>[
    Achievement('a_w1', L('İlk Zafer'), L('İlk maçını kazan'), 20, 'trophy', () => _stat('wins'), 1),
    Achievement('a_w10', L('Seri Galip'), L('10 maç kazan'), 50, 'medal', () => _stat('wins'), 10),
    Achievement('a_w50', L('Usta'), L('50 maç kazan'), 120, 'crown', () => _stat('wins'), 50),
    Achievement('a_w100', L('Efsane'), L('100 maç kazan'), 250, 'star', () => _stat('wins'), 100),
    Achievement('a_m25', L('Müdavim'), L('25 maç oyna'), 40, 'clock', () => _stat('matches'), 25),
    Achievement('a_s10', L('Çok Yönlü'), L('10 spor maçı oyna'), 40, 'ball', () => _stat('sport'), 10),
    Achievement('a_o5', L('Sosyal'), L('Arkadaşlarınla 5 maç oyna'), 50, 'people', () => _stat('online'), 5),
    Achievement('a_c10', L('Koleksiyoncu'), L('10 karakterin olsun'), 60, 'gallery',
        () => characters.where((c) => Wallet.instance.owns(c.id)).length, 10),
    Achievement('a_cup', L('Kupa Avcısı'), L('Haftalık kupayı kazan'), 80, 'trophy', () => WeeklyCup.wins, 1),
    Achievement('a_sea', L('Sezon Yıldızı'), L('Sezonda 10. seviyeye ulaş'), 80, 'flame', () => Season.level(), 10),
    Achievement('a_style', L('Tarz Sahibi'), L('Tepeden tırnağa giyin: 5 parça birden'), 25, 'smile', () => Outfit.mine.items.length, 5),
    Achievement('a_ward', L('Dolu Dolap'), L('Mağazadan 12 giysi al'), 70, 'c_shoe', () => Wardrobe.instance.bought, 12),
    Achievement('a_str5', L('Durdurulamaz'), L('Üst üste 5 maç kazan'), 60, 'flame', () => MatchHistory.bestStreak(MatchHistory.all()), 5),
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
