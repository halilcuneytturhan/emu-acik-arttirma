import 'package:flutter/material.dart';

/// Uygulamanın tek merkezi renk kaynağı.
///
/// Bordo değerleri EmuAstro deposundaki `lib/theme.dart` dosyasından birebir
/// alınmıştır (yalnızca renkler; EmuAstro'nun ekran yerleşimi kullanılmaz):
///   Pal.red     = light 0xFF8A2234, base 0xFF6B1424, dark 0xFF3A0710,
///                 sheen 0xFFE3A0AA, shadow 0xFFD9A0A8
///   Pal.redBand = light 0xFFA3293F, base 0xFF861C31, dark 0xFF5E1022,
///                 sheen 0xFFF2B3BD, shadow 0xFFE8A9B3
///   Karanlık tema zemin/metin: page 0xFF0E0D12, ink 0xFFF2F0F7,
///                 grey 0xFF9D9AA8, panel/surface 0xFF1C1B22, line 0xFF2A2931
///   Uyumlu vurgu: Pal.goldBand light 0xFFE6B53A, base 0xFFD4A12E
/// EmuAstro'da yüzey gradyanı [light, base, dark] sırasıyla çizilir.
abstract final class EmuColors {
  // Pal.red
  static const bordo = Color(0xFF6B1424);
  static const bordoLight = Color(0xFF8A2234);
  static const bordoDark = Color(0xFF3A0710);
  static const bordoSheen = Color(0xFFE3A0AA);
  static const bordoShadow = Color(0xFFD9A0A8);
  // Pal.redBand
  static const bandLight = Color(0xFFA3293F);
  static const band = Color(0xFF861C31);
  static const bandDark = Color(0xFF5E1022);
  static const bandSheen = Color(0xFFF2B3BD);
  // Karanlık tema zeminleri
  static const page = Color(0xFF0E0D12);
  static const panel = Color(0xFF1C1B22);
  static const line = Color(0xFF2A2931);
  static const button = Color(0xFF34313F);
  // Metin
  static const ink = Color(0xFFF2F0F7);
  static const grey = Color(0xFF9D9AA8);
  static const greyLight = Color(0xFF6E6B78);
  // Vurgu (Pal.goldBand)
  static const gold = Color(0xFFE6B53A);
  static const goldDeep = Color(0xFFD4A12E);
  static const goldSheen = Color(0xFFFFE9A8);

  static const bordoGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [bordoLight, bordo, bordoDark],
  );
  static const bandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [bandLight, band, bandDark],
  );
  static const pageGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [bordoDark, page],
    stops: [0, 0.55],
  );

  /// Oyuncu renkleri: bordo zeminde ayırt edilebilir. Renk tek başına kimlik
  /// değildir; her yerde isim ve harf rozetiyle birlikte gösterilir.
  static const players = [
    Color(0xFFE6B53A), // altın
    Color(0xFF9FE3C6), // zümrüt açığı (EmuAstro green sheen)
    Color(0xFFB9C6E2), // safir açığı (EmuAstro blue sheen)
    Color(0xFFF2B3BD), // gül (redBand sheen)
  ];
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary: EmuColors.gold,
      onPrimary: EmuColors.bordoDark,
      secondary: EmuColors.bordoSheen,
      surface: EmuColors.panel,
      onSurface: EmuColors.ink,
      error: Color(0xFFFF8A80),
    ),
    scaffoldBackgroundColor: EmuColors.page,
  );
  return base.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      foregroundColor: EmuColors.ink,
      centerTitle: false,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: EmuColors.gold,
        foregroundColor: EmuColors.bordoDark,
        disabledBackgroundColor: EmuColors.button,
        disabledForegroundColor: EmuColors.greyLight,
        minimumSize: const Size(48, 52),
        textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: EmuColors.ink,
        minimumSize: const Size(48, 52),
        side: const BorderSide(color: EmuColors.bordoSheen, width: 1.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: EmuColors.panel,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      hintStyle: const TextStyle(color: EmuColors.grey),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: EmuColors.panel,
      selectedColor: EmuColors.band,
      labelStyle: const TextStyle(color: EmuColors.ink, fontWeight: FontWeight.w600),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: EmuColors.panel,
      contentTextStyle: TextStyle(color: EmuColors.ink),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
