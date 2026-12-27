import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import '../app/config.dart';
import 'wallet.dart';

/// Karakter yükseltme: seçili karakter maç oynadıkça XP toplar ve
/// Bronz → Gümüş → Altın → Elmas olur. Bir sonraki kademe elmasla da açılır.
class CharTier {
  const CharTier(this._name, this.xp, this.color, this.upgradePrice);
  final String _name;

  /// Güncel dilde kademe adı ('Elmas' burada para birimi değil, kademe).
  String get name => isEnglish ? const {'Bronz': 'Bronze', 'Gümüş': 'Silver', 'Altın': 'Gold', 'Elmas': 'Diamond'}[_name] ?? _name : _name;
  final int xp;
  final Color color;

  /// Bu kademeye elmasla geçmenin fiyatı.
  final int upgradePrice;
}

const charTiers = <CharTier>[
  CharTier('Bronz', 0, Color(0xFFCD7F4A), 0),
  CharTier('Gümüş', 100, Color(0xFFC9D2DE), 60),
  CharTier('Altın', 300, Color(0xFFFFC83D), 120),
  CharTier('Elmas', 700, Color(0xFF5BD8FF), 250),
];

class CharLevel {
  static const winXp = 50, matchXp = 20;

  static String _k(String id) => 'clv_${id.startsWith("ozel_") ? "ozel" : id}';

  static int xp(String id) {
    try {
      return AppSettings.instance.prefs.getInt(_k(id)) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static int tierIndex(String id) => tierOfXp(xp(id));

  static int tierOfXp(int x) {
    var t = 0;
    for (var i = 0; i < charTiers.length; i++) {
      if (x >= charTiers[i].xp) t = i;
    }
    return t;
  }

  static CharTier tier(String id) => charTiers[tierIndex(id)];
  static CharTier? next(String id) {
    final i = tierIndex(id);
    return i + 1 < charTiers.length ? charTiers[i + 1] : null;
  }

  /// 0..1 arası, bir sonraki kademeye ilerleme.
  static double progress(String id) {
    final n = next(id);
    if (n == null) return 1;
    final cur = tier(id).xp;
    return ((xp(id) - cur) / (n.xp - cur)).clamp(0.0, 1.0);
  }

  /// Maç bitince seçili karaktere XP yaz.
  static void addMatch({required bool won}) {
    try {
      final id = Wallet.instance.selected;
      AppSettings.instance.prefs.setInt(_k(id), xp(id) + (won ? winXp : matchXp));
    } catch (e) {
      debugPrint('char_level: $e');
    }
  }

  /// Elmasla bir sonraki kademeye geç.
  static bool upgrade(String id) {
    final n = next(id);
    final w = Wallet.instance;
    if (n == null || w.gems < n.upgradePrice) return false;
    w.addGems(-n.upgradePrice);
    AppSettings.instance.prefs.setInt(_k(id), n.xp);
    return true;
  }
}

/// Kademe rengi halka ve parıltı: avatarın arkasına konur.
class TierGlow extends StatelessWidget {
  const TierGlow({super.key, required this.tier, required this.size, required this.child});
  final int tier;
  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (tier == 0) return child;
    final c = charTiers[tier].color;
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: size * 0.8,
          height: size * 0.8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: c.withValues(alpha: 0.25 + tier * 0.1), blurRadius: 24 + tier * 8, spreadRadius: tier * 2.0)],
          ),
        ),
        child,
      ],
    );
  }
}

/// Küçük kademe rozeti ("ALTIN").
class TierChip extends StatelessWidget {
  const TierChip(this.tier, {super.key, this.small = false});
  final int tier;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final t = charTiers[tier];
    return Container(
      padding: EdgeInsets.symmetric(horizontal: small ? 6 : 10, vertical: small ? 1 : 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(colors: [t.color, Color.lerp(t.color, Colors.black, 0.35)!]),
      ),
      child: Text(
        t.name.toUpperCase(),
        style: TextStyle(color: const Color(0xFF15110A), fontWeight: FontWeight.w900, fontSize: small ? 8.5 : 11, letterSpacing: 1.2),
      ),
    );
  }
}
