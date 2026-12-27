import '../app/config.dart';
import 'wallet.dart';

/// "Karakterini yap" parçaları: birkaçı ücretsiz, kalanı elmasla açılır.
/// Böylece hazır karakterlerin ve setlerin değeri kalır.
/// Parça kimliği: b_renk (gövde), y_renk (karın), k_tür, e_göz, i_iris.
abstract final class CreatorParts {
  static const bodies = [
    0xFFF6F1E7, 0xFFE0A15E, 0xFF9AA0AE, 0xFFEF7B3D, // ücretsiz
    0xFFFFD447, 0xFF6CCB6F, 0xFF8BE0D4, 0xFF7C6CF0, 0xFF2E2A4F, 0xFFFFB3CF, 0xFFE8434F, 0xFF8EC5FF,
    0xFF2BB3D9, 0xFF3E9C6E, 0xFF27407A, 0xFF5E6472, 0xFF1E1E26, 0xFFC0283D, 0xFFA8C97A, 0xFFF2C14E,
  ];
  static const bellies = [
    0xFFFFFFFF, 0xFFFFE2C8, 0xFFE4E6EC, // ücretsiz
    0xFFFFF0C2, 0xFFFFD2D6, 0xFFD9D3FF, 0xFFC9F2B5, 0xFFD3F3FB,
  ];

  static const _free = {
    'b_f6f1e7', 'b_e0a15e', 'b_9aa0ae', 'b_ef7b3d', //
    'y_ffffff', 'y_ffe2c8', 'y_e4e6ec',
    'k_bunny', 'k_bear', 'k_cat',
    'e_0', 'e_1',
    'i_0', 'i_1', 'i_2',
  };

  static String _hex(int c) => (c & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
  static String body(int c) => 'b_${_hex(c)}';
  static String belly(int c) => 'y_${_hex(c)}';
  static String kind(String k) => 'k_$k';
  static String eyes(int i) => 'e_$i';
  static String iris(int i) => 'i_$i';

  /// Parçanın elmas fiyatı (ücretsizse 0).
  static int price(String part) => _free.contains(part)
      ? 0
      : switch (part[0]) {
          'k' => part == 'k_alien' || part == 'k_robot' ? 60 : 40,
          'b' => 15,
          'e' => 20,
          _ => 10,
        };

  static const _key = 'w_parts';

  static Set<String> get bought => {...?AppSettings.instance.prefs.getStringList(_key)};

  /// Kendi karakterin kimliğindeki parçalar.
  static List<String> of(String id) {
    final p = id.startsWith(customPrefix) ? id.substring(customPrefix.length).split('_') : const <String>[];
    return p.length == 5 ? ['b_${p[0]}', 'y_${p[1]}', 'k_${p[2]}', 'e_${p[3]}', 'i_${p[4]}'] : const [];
  }

  /// Kilitler gelmeden önce yapılmış karakterin parçaları oyuncuda kalır.
  static void keep(String? id) {
    if (id == null) return;
    final extra = of(id).where((p) => !owns(p)).toList();
    if (extra.isNotEmpty) AppSettings.instance.prefs.setStringList(_key, [...bought, ...extra]);
  }

  static bool owns(String part) => price(part) == 0 || bought.contains(part);

  /// Bu karakterde açılmamış parçalar ve toplam fiyatları.
  static List<String> locked(String id) => [for (final p in of(id)) if (!owns(p)) p];
  static int cost(String id) => locked(id).fold(0, (a, p) => a + price(p));

  /// Karakterdeki bütün kilitli parçaları açar; elmas yetmezse false.
  static bool unlock(String id) {
    final parts = locked(id);
    if (parts.isEmpty) return true;
    if (!Wallet.instance.spendGems(cost(id))) return false;
    AppSettings.instance.prefs.setStringList(_key, [...bought, ...parts]);
    Wallet.instance.touch();
    return true;
  }
}
