import 'dart:math';

import 'package:flutter/material.dart';

import '../app/config.dart';
import '../game/lineup.dart';
import '../match/football_match.dart';
import 'catalog.dart';
import 'wallet.dart';

/// Haftalık Kupa: elmasla girilen 4 takımlı eleme turnuvası.
/// Şampiyon büyük elmas ödülü, finalist küçük ödül alır.
abstract final class WeeklyCup {
  static const entryGems = 40;
  static const championGems = 150;
  static const finalistGems = 50;

  /// Pro üyeler haftada bir kez ücretsiz girer.
  static String get _week {
    final d = DateTime.now().toUtc();
    return '${d.difference(DateTime.utc(2024, 1, 1)).inDays ~/ 7}';
  }

  static bool get proFreeAvailable => Wallet.instance.pro && AppSettings.instance.prefs.getString('cup_free_week') != _week;

  static int get wins => AppSettings.instance.prefs.getInt('cup_wins') ?? 0;

  /// Giriş ücretini öder (Pro: haftalık ücretsiz hak). Başarısızsa false.
  static bool enter() {
    if (proFreeAvailable) {
      AppSettings.instance.prefs.setString('cup_free_week', _week);
      return true;
    }
    final w = Wallet.instance;
    if (w.gems < entryGems) return false;
    w.addGems(-entryGems);
    return true;
  }

  /// Turnuva bitti: senin vardığın yer (0 şampiyon, 1 finalist, 2 elendin).
  static int reward(int place) {
    final g = place == 0 ? championGems : (place == 1 ? finalistGems : 0);
    if (g > 0) Wallet.instance.addGems(g);
    if (place == 0) AppSettings.instance.prefs.setInt('cup_wins', wins + 1);
    return g;
  }

  static const _names = ['Yıldızlar FK', 'Kartallar', 'Fırtına SK', 'Şimşekler', 'Aslanlar', 'Boğazspor', 'Kuzey Yıldızı', 'Dağ Kartalları'];
  static const _colors = [Color(0xFFE53935), Color(0xFF1E88E5), Color(0xFF43A047), Color(0xFFFDD835), Color(0xFF8E24AA), Color(0xFFFF7043)];

  /// 4 takım kurar: sen + 3 rakip, oyuncular efsane futbolculardan.
  static Future<List<MatchTeam>> teams(String myName) async {
    final cat = await Catalog.load();
    final pool = [
      for (final c in cat.categories)
        if (c.id == 'football_legends' || c.id == 'superlig_legends') ...c.items,
    ]..shuffle();
    final rng = Random();
    final names = [..._names]..shuffle(rng);
    final colors = [..._colors]..shuffle(rng);
    var k = 0;
    MatchTeam make(String name, Color color) => MatchTeam(
      name: name,
      color: color,
      formation: Formation.all[rng.nextInt(Formation.all.length)],
      items: [for (var i = 0; i < 5; i++) pool.isEmpty ? null : pool[k++ % pool.length]],
    );
    return [
      make(myName, const Color(0xFFE6B53A)),
      for (var i = 0; i < 3; i++) make(names[i], colors[i]),
    ];
  }
}
