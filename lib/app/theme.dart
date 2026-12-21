import '../widgets/pixel_input_border.dart';
import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import 'fonts.dart';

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
/// Uygulama içi renk paleti: yerleşim aynı kalır, yalnızca renkler değişir.
/// Metin rengi her palette açık kalır (koyu ya da canlı zeminler).
class AppPalette {
  const AppPalette({
    required this.id,
    required String name,
    required this.bordo,
    required this.bordoLight,
    required this.bordoDark,
    required this.bordoSheen,
    required this.bordoShadow,
    required this.bandLight,
    required this.band,
    required this.bandDark,
    required this.bandSheen,
    required this.page,
    required this.panel,
    required this.line,
    required this.button,
    required this.grey,
    required this.homeTop,
    required this.homeBottom,
    required this.card,
    required this.tileA,
    required this.tileB,
    required this.play,
    this.bright = false,
  }) : _name = name;

  /// Ana ekran zemini (üst → alt), kategori kartı ve iki büyük düğme
  /// (ODA KUR / KODLA KATIL: üst, alt, kenar).
  final Color homeTop, homeBottom, card;
  final List<Color> tileA, tileB;

  /// HEMEN OYNA düğmesi: üst, alt, kenar, oynat dairesi, başlık, alt yazı.
  final List<Color> play;
  final String id;
  final String _name;

  /// Seçili dilde görünen ad.
  String get name => L(_name);
  final Color bordo, bordoLight, bordoDark, bordoSheen, bordoShadow;
  final Color bandLight, band, bandDark, bandSheen;
  final Color page, panel, line, button, grey;

  /// Aydınlık (canlı) palet mi?
  final bool bright;

  static const classic = AppPalette(
    id: 'bordo',
    name: 'Bordo',
    bordo: Color(0xFF6B1424),
    bordoLight: Color(0xFF8A2234),
    bordoDark: Color(0xFF3A0710),
    bordoSheen: Color(0xFFE3A0AA),
    bordoShadow: Color(0xFFD9A0A8),
    bandLight: Color(0xFFA3293F),
    band: Color(0xFF861C31),
    bandDark: Color(0xFF5E1022),
    bandSheen: Color(0xFFF2B3BD),
    page: Color(0xFF0E0D12),
    panel: Color(0xFF1C1B22),
    line: Color(0xFF2A2931),
    button: Color(0xFF34313F),
    grey: Color(0xFF9D9AA8),
    homeTop: Color(0xFF6B1424),
    homeBottom: Color(0xFF1A0408),
    card: Color(0x33000000),
    tileA: [Color(0xFFB8344B), Color(0xFF7A1628), Color(0xFF4A0B17)],
    tileB: [Color(0xFF3A3742), Color(0xFF26242D), Color(0xFF121116)],
    play: [
      Color(0xFFFFDA6B),
      Color(0xFFE6B53A),
      Color(0xFF8A6210),
      Color(0xFF6B1424),
      Color(0xFF3A0710),
      Color(0xFF5A300F),
    ],
  );

  /// Aydınlık mavi: canlı mavi zemin, mor paneller.
  static const brightBlue = AppPalette(
    id: 'mavi',
    name: 'Aydınlık Mavi',
    bright: true,
    bordo: Color(0xFF5A2FC0),
    bordoLight: Color(0xFF7A4BE6),
    bordoDark: Color(0xFF2F6FE8),
    bordoSheen: Color(0xFFCDBBFF),
    bordoShadow: Color(0xFF9FB8FF),
    bandLight: Color(0xFF9A63F2),
    band: Color(0xFF7440DC),
    bandDark: Color(0xFF4E26AE),
    bandSheen: Color(0xFFE2D4FF),
    page: Color(0xFF1A3C9E),
    panel: Color(0xFF3B2E9E),
    line: Color(0xFF4F5FC4),
    button: Color(0xFF4A3FB0),
    grey: Color(0xFFC3CEFF),
    homeTop: Color(0xFF3B7BF0),
    homeBottom: Color(0xFF1A3C9E),
    card: Color(0xE65A2FB4),
    tileA: [Color(0xFFC77DF5), Color(0xFF9B4FE0), Color(0xFF6A2BB0)],
    tileB: [Color(0xFF8FE6F7), Color(0xFF4FC3E8), Color(0xFF2287B8)],
    play: [Color(0xFF8BEA5C), Color(0xFF4CC22E), Color(0xFF2A8A1A), Color(0xFF2E8A22), Colors.white, Color(0xFF1C5A12)],
  );

  static const night = AppPalette(
    id: 'gece',
    name: 'Gece Moru',
    bordo: Color(0xFF4C3585),
    bordoLight: Color(0xFF6C51A8),
    bordoDark: Color(0xFF241A48),
    bordoSheen: Color(0xFFC6B4F2),
    bordoShadow: Color(0xFFB9A6F0),
    bandLight: Color(0xFF7A5CC4),
    band: Color(0xFF5B40A0),
    bandDark: Color(0xFF3A2770),
    bandSheen: Color(0xFFD6C8FA),
    page: Color(0xFF0D0B18),
    panel: Color(0xFF1B1730),
    line: Color(0xFF2B2545),
    button: Color(0xFF332C52),
    grey: Color(0xFFA7A0C4),
    homeTop: Color(0xFF3A2770),
    homeBottom: Color(0xFF0D0B18),
    card: Color(0x40000000),
    tileA: [Color(0xFF8A62E0), Color(0xFF5B40A0), Color(0xFF2E1F5C)],
    tileB: [Color(0xFF3A3560), Color(0xFF262242), Color(0xFF121022)],
    play: [
      Color(0xFFFFDA6B),
      Color(0xFFE6B53A),
      Color(0xFF8A6210),
      Color(0xFF4C3585),
      Color(0xFF241A48),
      Color(0xFF4A3A10),
    ],
  );

  static const emerald = AppPalette(
    id: 'zumrut',
    name: 'Zümrüt',
    bright: true,
    bordo: Color(0xFF0F7A55),
    bordoLight: Color(0xFF1FA06F),
    bordoDark: Color(0xFF0C5E43),
    bordoSheen: Color(0xFFB5F0D6),
    bordoShadow: Color(0xFF9FE3C6),
    bandLight: Color(0xFF2BB884),
    band: Color(0xFF16956A),
    bandDark: Color(0xFF0B6646),
    bandSheen: Color(0xFFCFF7E6),
    page: Color(0xFF063A2A),
    panel: Color(0xFF0E5440),
    line: Color(0xFF1C6E55),
    button: Color(0xFF1A634C),
    grey: Color(0xFFB4E3D0),
    homeTop: Color(0xFF1FA06F),
    homeBottom: Color(0xFF063A2A),
    card: Color(0xCC0B5E44),
    tileA: [Color(0xFFF2C14E), Color(0xFFD99A22), Color(0xFF8A5E0A)],
    tileB: [Color(0xFF7FE3C0), Color(0xFF34B88A), Color(0xFF16785A)],
    play: [
      Color(0xFFFFE07A),
      Color(0xFFF2B93A),
      Color(0xFF9A6A0A),
      Color(0xFF0F7A55),
      Color(0xFF063A2A),
      Color(0xFF5A3F0A),
    ],
  );

  static const ocean = AppPalette(
    id: 'okyanus',
    name: 'Okyanus',
    bright: true,
    bordo: Color(0xFF0E7C9C),
    bordoLight: Color(0xFF19A3C6),
    bordoDark: Color(0xFF13A0C8),
    bordoSheen: Color(0xFFB8F0FF),
    bordoShadow: Color(0xFF9FE0F2),
    bandLight: Color(0xFF2FC2E0),
    band: Color(0xFF1597BA),
    bandDark: Color(0xFF0A6E8C),
    bandSheen: Color(0xFFD2F6FF),
    page: Color(0xFF0A3F66),
    panel: Color(0xFF0F5A82),
    line: Color(0xFF2A78A0),
    button: Color(0xFF1C6A92),
    grey: Color(0xFFB8DFF0),
    homeTop: Color(0xFF19A3C6),
    homeBottom: Color(0xFF0A3F66),
    card: Color(0xCC0E5A82),
    tileA: [Color(0xFFFF9A7A), Color(0xFFF0684A), Color(0xFFA83A22)],
    tileB: [Color(0xFF9FF0FF), Color(0xFF4FCFEA), Color(0xFF1A8AAE)],
    play: [
      Color(0xFFFFE07A),
      Color(0xFFF2B93A),
      Color(0xFF9A6A0A),
      Color(0xFF0E7C9C),
      Color(0xFF0A3F66),
      Color(0xFF5A3F0A),
    ],
  );

  static const sunset = AppPalette(
    id: 'gunbatimi',
    name: 'Gün Batımı',
    bright: true,
    bordo: Color(0xFFC2416B),
    bordoLight: Color(0xFFE65C86),
    bordoDark: Color(0xFFF07A3A),
    bordoSheen: Color(0xFFFFD0DE),
    bordoShadow: Color(0xFFFFB9A0),
    bandLight: Color(0xFFF2709A),
    band: Color(0xFFD8507E),
    bandDark: Color(0xFFA8325C),
    bandSheen: Color(0xFFFFE0EA),
    page: Color(0xFF6E1F4E),
    panel: Color(0xFF8A2D5E),
    line: Color(0xFFA2476F),
    button: Color(0xFF9A3A68),
    grey: Color(0xFFFFD2E0),
    homeTop: Color(0xFFF07A3A),
    homeBottom: Color(0xFF6E1F4E),
    card: Color(0xCC8A2D5E),
    tileA: [Color(0xFFFFD36B), Color(0xFFF2A93A), Color(0xFFA86A12)],
    tileB: [Color(0xFFB98BFF), Color(0xFF8A5CE6), Color(0xFF5A33A8)],
    play: [
      Color(0xFF7FF0D8),
      Color(0xFF2FCFAE),
      Color(0xFF13806A),
      Color(0xFFC2416B),
      Color(0xFF0B3F34),
      Color(0xFF0E5446),
    ],
  );

  /// Siyah altın: uygulama simgesi ve açılış ekranıyla aynı renkler —
  /// simsiyah zemin, altın vurgular, bronz yüzeyler. Varsayılan palet.
  static const blackGold = AppPalette(
    id: 'siyahaltin',
    name: 'Siyah Altın',
    bordo: Color(0xFF5A4512),
    bordoLight: Color(0xFF7A5E1C),
    bordoDark: Color(0xFF17120A),
    bordoSheen: Color(0xFFF3DC95),
    bordoShadow: Color(0xFFE6C77A),
    bandLight: Color(0xFFA8842A),
    band: Color(0xFF8A6A1E),
    bandDark: Color(0xFF5E4712),
    bandSheen: Color(0xFFFFE9A8),
    page: Color(0xFF0B0A0D),
    panel: Color(0xFF1A1814),
    line: Color(0xFF2C2820),
    button: Color(0xFF36301F),
    grey: Color(0xFFB8AE94),
    homeTop: Color(0xFF2A2416),
    homeBottom: Color(0xFF0B0A0D),
    card: Color(0x40000000),
    tileA: [Color(0xFFF3CF5E), Color(0xFFD9A12A), Color(0xFF7A5410)],
    tileB: [Color(0xFF3A352A), Color(0xFF262219), Color(0xFF121008)],
    play: [
      Color(0xFFFFDA6B),
      Color(0xFFE6B53A),
      Color(0xFF8A6210),
      Color(0xFF17120A),
      Color(0xFF17120A),
      Color(0xFF5A3F0A),
    ],
  );

  /// Platin: koyu grafit zemin, gümüş ve buz mavisi vurgular.
  static const platinum = AppPalette(
    id: 'platin',
    name: 'Platin',
    bordo: Color(0xFF3E4652),
    bordoLight: Color(0xFF5A6575),
    bordoDark: Color(0xFF12151A),
    bordoSheen: Color(0xFFDCE6F2),
    bordoShadow: Color(0xFFB9C6D6),
    bandLight: Color(0xFF8C9BAE),
    band: Color(0xFF6C7A8C),
    bandDark: Color(0xFF465262),
    bandSheen: Color(0xFFEFF5FC),
    page: Color(0xFF0A0C10),
    panel: Color(0xFF171B21),
    line: Color(0xFF262C35),
    button: Color(0xFF2C333D),
    grey: Color(0xFFA9B4C2),
    homeTop: Color(0xFF242B35),
    homeBottom: Color(0xFF0A0C10),
    card: Color(0x40000000),
    tileA: [Color(0xFFE4ECF5), Color(0xFF9FB0C4), Color(0xFF55657A)],
    tileB: [Color(0xFF323A45), Color(0xFF21272F), Color(0xFF101318)],
    play: [
      Color(0xFF9BE7FF),
      Color(0xFF4FC3E8),
      Color(0xFF1E6A88),
      Color(0xFF12151A),
      Color(0xFF12151A),
      Color(0xFF16485C),
    ],
  );

  /// Yakut: koyu zemin, kor kırmızısı ve turuncu vurgular.
  static const ruby = AppPalette(
    id: 'yakut',
    name: 'Yakut',
    bordo: Color(0xFF7A1420),
    bordoLight: Color(0xFFA0202F),
    bordoDark: Color(0xFF1A0608),
    bordoSheen: Color(0xFFFFB3A0),
    bordoShadow: Color(0xFFF29A88),
    bandLight: Color(0xFFE0442E),
    band: Color(0xFFC0301F),
    bandDark: Color(0xFF7E1C12),
    bandSheen: Color(0xFFFFD2C2),
    page: Color(0xFF0D0808),
    panel: Color(0xFF1E1212),
    line: Color(0xFF33201E),
    button: Color(0xFF3D2420),
    grey: Color(0xFFC4A49C),
    homeTop: Color(0xFF3A1010),
    homeBottom: Color(0xFF0D0808),
    card: Color(0x40000000),
    tileA: [Color(0xFFFF7A4A), Color(0xFFD9381F), Color(0xFF7A140C)],
    tileB: [Color(0xFF3E2A28), Color(0xFF2A1C1A), Color(0xFF140C0B)],
    play: [
      Color(0xFFFFB45A),
      Color(0xFFF2782A),
      Color(0xFF8A3A0A),
      Color(0xFF1A0608),
      Color(0xFF1A0608),
      Color(0xFF5A240A),
    ],
  );

  static const lavender = AppPalette(
    id: 'lavanta',
    name: 'Lavanta',
    bright: true,
    bordo: Color(0xFF8E6CC9),
    bordoLight: Color(0xFFA98BE0),
    bordoDark: Color(0xFF4A3478),
    bordoSheen: Color(0xFFEFE4FF),
    bordoShadow: Color(0xFFD9C8F5),
    bandLight: Color(0xFFB79BEA),
    band: Color(0xFF9A7AD6),
    bandDark: Color(0xFF6A4FA8),
    bandSheen: Color(0xFFF3EBFF),
    page: Color(0xFF3A2A5E),
    panel: Color(0xFF4C3874),
    line: Color(0xFF634B8E),
    button: Color(0xFF58428A),
    grey: Color(0xFFE2D6F7),
    homeTop: Color(0xFF8E6CC9),
    homeBottom: Color(0xFF3A2A5E),
    card: Color(0xCC4C3874),
    tileA: [Color(0xFFFFC2E2), Color(0xFFF29AC8), Color(0xFFA8507E)],
    tileB: [Color(0xFFC8B8FF), Color(0xFF9F88F0), Color(0xFF5E48B0)],
    play: [Color(0xFFFFE38A), Color(0xFFF2C440), Color(0xFF8A6A10), Color(0xFF4A3478), Color(0xFF4A3410), Color(0xFF5E4412)],
  );

  static const forest = AppPalette(
    id: 'orman',
    name: 'Orman',
    bordo: Color(0xFF2E5A2A),
    bordoLight: Color(0xFF3E7638),
    bordoDark: Color(0xFF0C1A0B),
    bordoSheen: Color(0xFFD8F0C2),
    bordoShadow: Color(0xFFB9DCA0),
    bandLight: Color(0xFF6E9E3A),
    band: Color(0xFF557F2C),
    bandDark: Color(0xFF36551C),
    bandSheen: Color(0xFFE8F8D2),
    page: Color(0xFF0A120A),
    panel: Color(0xFF162216),
    line: Color(0xFF24331F),
    button: Color(0xFF2C3E26),
    grey: Color(0xFFA8BC9A),
    homeTop: Color(0xFF1E3A1C),
    homeBottom: Color(0xFF0A120A),
    card: Color(0x40000000),
    tileA: [Color(0xFFB8E06A), Color(0xFF86B83A), Color(0xFF4A6E18)],
    tileB: [Color(0xFF3C4A34), Color(0xFF2A3424), Color(0xFF141A10)],
    play: [Color(0xFFF2D27A), Color(0xFFD4A84A), Color(0xFF7A5A1A), Color(0xFF0C1A0B), Color(0xFF0C1A0B), Color(0xFF5A4214)],
  );

  static const coffee = AppPalette(
    id: 'kahve',
    name: 'Kahve',
    bordo: Color(0xFF5E3E28),
    bordoLight: Color(0xFF7A5438),
    bordoDark: Color(0xFF1A120C),
    bordoSheen: Color(0xFFF0D8BE),
    bordoShadow: Color(0xFFDCBE9E),
    bandLight: Color(0xFFA87A50),
    band: Color(0xFF8A603C),
    bandDark: Color(0xFF5E4028),
    bandSheen: Color(0xFFF8E6D0),
    page: Color(0xFF100C09),
    panel: Color(0xFF1E1712),
    line: Color(0xFF2E241C),
    button: Color(0xFF3A2D22),
    grey: Color(0xFFC2AE98),
    homeTop: Color(0xFF34261A),
    homeBottom: Color(0xFF100C09),
    card: Color(0x40000000),
    tileA: [Color(0xFFE8B98A), Color(0xFFC08A56), Color(0xFF6E4A26)],
    tileB: [Color(0xFF3E3228), Color(0xFF2A221B), Color(0xFF15110D)],
    play: [Color(0xFFFFD8A0), Color(0xFFE6A860), Color(0xFF8A5A20), Color(0xFF1A120C), Color(0xFF1A120C), Color(0xFF5E3A12)],
  );

  static const candy = AppPalette(
    id: 'seker',
    name: 'Şeker',
    bright: true,
    bordo: Color(0xFFD94F9A),
    bordoLight: Color(0xFFF06FB4),
    bordoDark: Color(0xFF7A4FD9),
    bordoSheen: Color(0xFFFFE0F0),
    bordoShadow: Color(0xFFFFC0DE),
    bandLight: Color(0xFFFF8FC4),
    band: Color(0xFFE66AA8),
    bandDark: Color(0xFFB0447E),
    bandSheen: Color(0xFFFFEAF4),
    page: Color(0xFF6A2A7A),
    panel: Color(0xFF82378F),
    line: Color(0xFF9A4EA6),
    button: Color(0xFF8E4498),
    grey: Color(0xFFFFD8EE),
    homeTop: Color(0xFFFF8FC4),
    homeBottom: Color(0xFF6A2A7A),
    card: Color(0xCC82378F),
    tileA: [Color(0xFF7FE7F2), Color(0xFF3CC8DC), Color(0xFF177A8A)],
    tileB: [Color(0xFFFFE27A), Color(0xFFF7C13A), Color(0xFFA8780E)],
    play: [Color(0xFFB8FF8A), Color(0xFF7EE04A), Color(0xFF2E7A14), Color(0xFFD94F9A), Color(0xFF16400A), Color(0xFF1E5410)],
  );

  static const neon = AppPalette(
    id: 'neon',
    name: 'Neon',
    bordo: Color(0xFF1E3A5A),
    bordoLight: Color(0xFF2A5480),
    bordoDark: Color(0xFF060A14),
    bordoSheen: Color(0xFFA0F0FF),
    bordoShadow: Color(0xFF7EE0F5),
    bandLight: Color(0xFF2EC8E0),
    band: Color(0xFF1AA0BC),
    bandDark: Color(0xFF0E6478),
    bandSheen: Color(0xFFC8FAFF),
    page: Color(0xFF05070E),
    panel: Color(0xFF0E1220),
    line: Color(0xFF1A2033),
    button: Color(0xFF20283E),
    grey: Color(0xFF9AB0D0),
    homeTop: Color(0xFF14183A),
    homeBottom: Color(0xFF05070E),
    card: Color(0x40000000),
    tileA: [Color(0xFF5CFFE0), Color(0xFF1FDDB8), Color(0xFF0A7A64)],
    tileB: [Color(0xFFFF5CC8), Color(0xFFDD2AA0), Color(0xFF7A0E58)],
    play: [Color(0xFFFFF05C), Color(0xFFF2D21F), Color(0xFF8A780A), Color(0xFF060A14), Color(0xFF060A14), Color(0xFF5A4E06)],
  );

  static const ice = AppPalette(
    id: 'buz',
    name: 'Buz',
    bright: true,
    bordo: Color(0xFF4A8AC2),
    bordoLight: Color(0xFF6CA8DC),
    bordoDark: Color(0xFF2A5A8A),
    bordoSheen: Color(0xFFE4F4FF),
    bordoShadow: Color(0xFFC8E6FA),
    bandLight: Color(0xFF8CC8F0),
    band: Color(0xFF6AAEE0),
    bandDark: Color(0xFF3E7AAE),
    bandSheen: Color(0xFFEEF8FF),
    page: Color(0xFF1E3E5E),
    panel: Color(0xFF2A5274),
    line: Color(0xFF3C6A8E),
    button: Color(0xFF34628A),
    grey: Color(0xFFDCEEFC),
    homeTop: Color(0xFF7EC0E8),
    homeBottom: Color(0xFF1E3E5E),
    card: Color(0xCC2A5274),
    tileA: [Color(0xFFFFFFFF), Color(0xFFD8ECFA), Color(0xFF7AA8CC)],
    tileB: [Color(0xFFA8E0FF), Color(0xFF6CC4F2), Color(0xFF2A7AAA)],
    play: [Color(0xFFFFB8D0), Color(0xFFF28AB0), Color(0xFF8A3A5A), Color(0xFF2A5A8A), Color(0xFF4A1428), Color(0xFF5E1A34)],
  );

  static const sakura = AppPalette(
    id: 'sakura',
    name: 'Kiraz Çiçeği',
    bright: true,
    bordo: Color(0xFF99294A),
    bordoLight: Color(0xFFC93662),
    bordoDark: Color(0xFF59182B),
    bordoSheen: Color(0xFFF5ADC3),
    bordoShadow: Color(0xFFE887A4),
    bandLight: Color(0xFFC1335E),
    band: Color(0xFF8D2545),
    bandDark: Color(0xFF511527),
    bandSheen: Color(0xFFF8C9D7),
    page: Color(0xFF381E29),
    panel: Color(0xFF4C2938),
    line: Color(0xFF6D3B50),
    button: Color(0xFF5D3244),
    grey: Color(0xFFE2CAD4),
    homeTop: Color(0xFFA92D52),
    homeBottom: Color(0xFF381E29),
    card: Color(0xCC4C2938),
    tileA: [Color(0xFFF1A7BD), Color(0xFFDE5E85), Color(0xFF79203B)],
    tileB: [Color(0xFFF68E9F), Color(0xFFEF3957), Color(0xFF840B1F)],
    play: [Color(0xFF77F8B8), Color(0xFF2EE58A), Color(0xFF137242), Color(0xFF611A2F), Color(0xFF08301C), Color(0xFF0B4126)],
  );

  static const turquoise = AppPalette(
    id: 'turkuaz',
    name: 'Turkuaz',
    bright: true,
    bordo: Color(0xFF18AAA5),
    bordoLight: Color(0xFF20DFD9),
    bordoDark: Color(0xFF0E625F),
    bordoSheen: Color(0xFFA5FDFA),
    bordoShadow: Color(0xFF7BF4F0),
    bandLight: Color(0xFF1FD6D0),
    band: Color(0xFF169C98),
    bandDark: Color(0xFF0D5957),
    bandSheen: Color(0xFFC3FDFC),
    page: Color(0xFF133135),
    panel: Color(0xFF1B474B),
    line: Color(0xFF286A71),
    button: Color(0xFF21585E),
    grey: Color(0xFFC8E2E4),
    homeTop: Color(0xFF1BBBB6),
    homeBottom: Color(0xFF133135),
    card: Color(0xCC1B474B),
    tileA: [Color(0xFF9EFAF7), Color(0xFF4EEFE9), Color(0xFF138682)],
    tileB: [Color(0xFF97EDE4), Color(0xFF49DFD0), Color(0xFF15796F)],
    play: [Color(0xFFF8A677), Color(0xFFE5712E), Color(0xFF723613), Color(0xFF0F6B68), Color(0xFF301708), Color(0xFF411F0B)],
  );

  static const sapphire = AppPalette(
    id: 'safir',
    name: 'Safir',
    bordo: Color(0xFF153EAC),
    bordoLight: Color(0xFF1C51E3),
    bordoDark: Color(0xFF0C2464),
    bordoSheen: Color(0xFFA5BDFD),
    bordoShadow: Color(0xFF799AF6),
    bandLight: Color(0xFF1B4EDA),
    band: Color(0xFF14399F),
    bandDark: Color(0xFF0B205B),
    bandSheen: Color(0xFFC3D3FD),
    page: Color(0xFF111832),
    panel: Color(0xFF182449),
    line: Color(0xFF25366F),
    button: Color(0xFF1F2D5C),
    grey: Color(0xFFC8CFE4),
    homeTop: Color(0xFF113188),
    homeBottom: Color(0xFF111832),
    card: Color(0xCC182449),
    tileA: [Color(0xFF9DB6FB), Color(0xFF4B77F1), Color(0xFF113188)],
    tileB: [Color(0xFF8EBEF6), Color(0xFF398EEF), Color(0xFF0B4384)],
    play: [Color(0xFFF8D677), Color(0xFFE5B42E), Color(0xFF725913), Color(0xFF0D276D), Color(0xFF302508), Color(0xFF41330B)],
  );

  static const amethyst = AppPalette(
    id: 'ametist',
    name: 'Ametist',
    bordo: Color(0xFF682C96),
    bordoLight: Color(0xFF8939C6),
    bordoDark: Color(0xFF3C1957),
    bordoSheen: Color(0xFFD6AFF4),
    bordoShadow: Color(0xFFBE89E6),
    bandLight: Color(0xFF8337BE),
    band: Color(0xFF60288A),
    bandDark: Color(0xFF37174F),
    bandSheen: Color(0xFFE3C9F7),
    page: Color(0xFF241731),
    panel: Color(0xFF332145),
    line: Color(0xFF4C3168),
    button: Color(0xFF402957),
    grey: Color(0xFFD6C8E4),
    homeTop: Color(0xFF522277),
    homeBottom: Color(0xFF241731),
    card: Color(0xCC332145),
    tileA: [Color(0xFFD1A8F0), Color(0xFFA661DB), Color(0xFF522277)],
    tileB: [Color(0xFFD79AEA), Color(0xFFB94EDA), Color(0xFF601976)],
    play: [Color(0xFFF8DE77), Color(0xFFE5C12E), Color(0xFF725F13), Color(0xFF421C5F), Color(0xFF302808), Color(0xFF41360B)],
  );

  static const copper = AppPalette(
    id: 'bakir',
    name: 'Bakır',
    bordo: Color(0xFF994E29),
    bordoLight: Color(0xFFC96736),
    bordoDark: Color(0xFF592D18),
    bordoSheen: Color(0xFFF5C5AD),
    bordoShadow: Color(0xFFE8A787),
    bandLight: Color(0xFFC16333),
    band: Color(0xFF8D4825),
    bandDark: Color(0xFF512915),
    bandSheen: Color(0xFFF8D8C9),
    page: Color(0xFF271B16),
    panel: Color(0xFF3B2921),
    line: Color(0xFF5B3F33),
    button: Color(0xFF4B342A),
    grey: Color(0xFFE2D2CB),
    homeTop: Color(0xFF793E20),
    homeBottom: Color(0xFF271B16),
    card: Color(0xCC3B2921),
    tileA: [Color(0xFFF1C0A7), Color(0xFFDE895E), Color(0xFF793E20)],
    tileB: [Color(0xFFEEBF96), Color(0xFFE18F47), Color(0xFF7B4414)],
    play: [Color(0xFF77F8EF), Color(0xFF2EE5D9), Color(0xFF13726C), Color(0xFF61311A), Color(0xFF08302D), Color(0xFF0B413D)],
  );

  static const mint = AppPalette(
    id: 'nane',
    name: 'Nane',
    bright: true,
    bordo: Color(0xFF358D6A),
    bordoLight: Color(0xFF46B98B),
    bordoDark: Color(0xFF1F513D),
    bordoSheen: Color(0xFFB3EFD7),
    bordoShadow: Color(0xFF90DFBF),
    bandLight: Color(0xFF43B185),
    band: Color(0xFF318161),
    bandDark: Color(0xFF1C4A38),
    bandSheen: Color(0xFFCDF4E4),
    page: Color(0xFF1E3831),
    panel: Color(0xFF294C42),
    line: Color(0xFF3B6D5E),
    button: Color(0xFF325D50),
    grey: Color(0xFFCAE2DB),
    homeTop: Color(0xFF3B9B75),
    homeBottom: Color(0xFF1E3831),
    card: Color(0xCC294C42),
    tileA: [Color(0xFFADEBD2), Color(0xFF6BD1A8), Color(0xFF2A6F53)],
    tileB: [Color(0xFFA0E3C2), Color(0xFF59CF94), Color(0xFF206F47)],
    play: [Color(0xFFF877A6), Color(0xFFE52E71), Color(0xFF721336), Color(0xFF225943), Color(0xFF300817), Color(0xFF410B1F)],
  );

  static const coral = AppPalette(
    id: 'mercan',
    name: 'Mercan',
    bright: true,
    bordo: Color(0xFFA7321B),
    bordoLight: Color(0xFFDB4224),
    bordoDark: Color(0xFF601D10),
    bordoSheen: Color(0xFFFBB5A7),
    bordoShadow: Color(0xFFF2917D),
    bandLight: Color(0xFFD34022),
    band: Color(0xFF9A2E19),
    bandDark: Color(0xFF581B0E),
    bandSheen: Color(0xFFFDCEC4),
    page: Color(0xFF192E38),
    panel: Color(0xFF233F4D),
    line: Color(0xFF335C71),
    button: Color(0xFF2B4E5F),
    grey: Color(0xFFC8DBE4),
    homeTop: Color(0xFFB8381E),
    homeBottom: Color(0xFF192E38),
    card: Color(0xCC233F4D),
    tileA: [Color(0xFFF8AEA0), Color(0xFFEC6A51), Color(0xFF842815)],
    tileB: [Color(0xFFF8A58C), Color(0xFFF26236), Color(0xFF862609)],
    play: [Color(0xFF77E2F8), Color(0xFF2EC7E5), Color(0xFF136272), Color(0xFF692011), Color(0xFF082930), Color(0xFF0B3841)],
  );

  static const olive = AppPalette(
    id: 'zeytin',
    name: 'Zeytin',
    bordo: Color(0xFF798A38),
    bordoLight: Color(0xFFA0B54A),
    bordoDark: Color(0xFF465021),
    bordoSheen: Color(0xFFE2EEB5),
    bordoShadow: Color(0xFFCEDD92),
    bandLight: Color(0xFF99AE47),
    band: Color(0xFF707F34),
    bandDark: Color(0xFF40481E),
    bandSheen: Color(0xFFECF3CD),
    page: Color(0xFF232617),
    panel: Color(0xFF343923),
    line: Color(0xFF515936),
    button: Color(0xFF42492D),
    grey: Color(0xFFDBE0CC),
    homeTop: Color(0xFF606D2C),
    homeBottom: Color(0xFF232617),
    card: Color(0xCC343923),
    tileA: [Color(0xFFDDE9AF), Color(0xFFBBCF6E), Color(0xFF606D2C)],
    tileB: [Color(0xFFE1E3A0), Color(0xFFCBCF59), Color(0xFF6C6F20)],
    play: [Color(0xFFF89A77), Color(0xFFE55F2E), Color(0xFF722C13), Color(0xFF4D5723), Color(0xFF301308), Color(0xFF411A0B)],
  );

  static const roseGold = AppPalette(
    id: 'gul',
    name: 'Gül Altın',
    bordo: Color(0xFF8A4838),
    bordoLight: Color(0xFFB55F4A),
    bordoDark: Color(0xFF502A21),
    bordoSheen: Color(0xFFEEC0B5),
    bordoShadow: Color(0xFFDDA192),
    bandLight: Color(0xFFAE5C47),
    band: Color(0xFF7F4334),
    bandDark: Color(0xFF48261E),
    bandSheen: Color(0xFFF3D5CD),
    page: Color(0xFF271B1D),
    panel: Color(0xFF39282B),
    line: Color(0xFF573D41),
    button: Color(0xFF483236),
    grey: Color(0xFFDECFD1),
    homeTop: Color(0xFF6D392C),
    homeBottom: Color(0xFF271B1D),
    card: Color(0xCC39282B),
    tileA: [Color(0xFFE9BBAF), Color(0xFFCF816E), Color(0xFF6D392C)],
    tileB: [Color(0xFFE7B69D), Color(0xFFD47E54), Color(0xFF72391D)],
    play: [Color(0xFFF877A2), Color(0xFFE52E6B), Color(0xFF721332), Color(0xFF572E23), Color(0xFF300816), Color(0xFF410B1D)],
  );

  static const aurora = AppPalette(
    id: 'aurora',
    name: 'Kuzey Işığı',
    bordo: Color(0xFF1BA781),
    bordoLight: Color(0xFF24DBAA),
    bordoDark: Color(0xFF10604B),
    bordoSheen: Color(0xFFA7FBE5),
    bordoShadow: Color(0xFF7DF2D3),
    bandLight: Color(0xFF22D3A4),
    band: Color(0xFF199A77),
    bandDark: Color(0xFF0E5844),
    bandSheen: Color(0xFFC4FDEE),
    page: Color(0xFF1A1533),
    panel: Color(0xFF251E48),
    line: Color(0xFF372C6D),
    button: Color(0xFF2E255B),
    grey: Color(0xFFCDC8E4),
    homeTop: Color(0xFF158466),
    homeBottom: Color(0xFF1A1533),
    card: Color(0xCC251E48),
    tileA: [Color(0xFFA0F8E1), Color(0xFF51ECC2), Color(0xFF158466)],
    tileB: [Color(0xFFCE9CE8), Color(0xFFAA51D6), Color(0xFF561B74)],
    play: [Color(0xFF77F8A2), Color(0xFF2EE56B), Color(0xFF137232), Color(0xFF116952), Color(0xFF083016), Color(0xFF0B411D)],
  );

  static const all = [
    blackGold, platinum, ruby, classic, brightBlue, night, emerald, ocean, sunset,
    lavender, forest, coffee, candy, neon, ice,
    sakura, turquoise, sapphire, amethyst, copper,
    mint, coral, olive, roseGold, aurora,
  ];

  /// Palet seçmemiş oyuncu Siyah Altın ile başlar.
  static AppPalette byId(String? id) => all.where((p) => p.id == id).firstOrNull ?? blackGold;
}

/// Seçili palet; değişince uygulama yeniden çizilir (bkz. app.dart).
final appPalette = ValueNotifier<AppPalette>(AppPalette.blackGold);

abstract final class EmuColors {
  static AppPalette get _p => appPalette.value;
  // Pal.red
  static Color get bordo => _p.bordo;
  static Color get bordoLight => _p.bordoLight;
  static Color get bordoDark => _p.bordoDark;

  /// Altın/sarı zemin üstündeki yazı: her temada koyu, okunaklı.
  static const onGold = Color(0xFF2A1E08);
  static Color get bordoSheen => _p.bordoSheen;
  static Color get bordoShadow => _p.bordoShadow;
  // Pal.redBand
  static Color get bandLight => _p.bandLight;
  static Color get band => _p.band;
  static Color get bandDark => _p.bandDark;
  static Color get bandSheen => _p.bandSheen;
  // Zeminler
  static Color get page => _p.page;
  static Color get panel => _p.panel;
  static Color get line => _p.line;
  static Color get button => _p.button;
  static Color get homeTop => _p.homeTop;
  static Color get homeBottom => _p.homeBottom;
  // Metin
  static const ink = Color(0xFFF2F0F7);
  static Color get grey => _p.grey;
  static const greyLight = Color(0xFF6E6B78);
  // Vurgu (Pal.goldBand)
  static const gold = Color(0xFFE6B53A);
  static const goldDeep = Color(0xFFD4A12E);
  static const goldSheen = Color(0xFFFFE9A8);

  static LinearGradient get bordoGradient =>
      LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [bordoLight, bordo, bordoDark]);
  static LinearGradient get bandGradient =>
      LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [bandLight, band, bandDark]);
  static LinearGradient get pageGradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [bordoDark, page],
    stops: [0, 0.55],
  );

  /// Oyuncu renkleri (varsayılan sıra: kırmızı, sarı, mavi, yeşil; oyuncu kurulumda başka boş renk seçebilir). Bölgeler, para
  /// halkaları, sıra göstergesi ve animasyonlar bu renkleri kullanır. Renk tek
  /// başına kimlik değildir; her yerde isimle birlikte gösterilir.
  static const players = [
    Color(0xFFA83240), // kırmızı
    Color(0xFFE5C345), // sarı
    Color(0xFF2F72D6), // mavi (siyah koyu zeminde kayboluyordu)
    Color(0xFF28764A), // yeşil
    Color(0xFF7C4DDB), // mor
    Color(0xFFE07A2E), // turuncu
    Color(0xFFD9569A), // pembe
    Color(0xFF1FA3A3), // turkuaz
  ];

  /// Oyuncu rengi adları (ör. "SIRA SARI OYUNCUDA").
  static const playerColorNames = ['KIRMIZI', 'SARI', 'MAVİ', 'YEŞİL', 'MOR', 'TURUNCU', 'PEMBE', 'TURKUAZ'];

  /// Renk üzerinde okunaklı metin rengi.
  static Color onColor(Color c) => c.computeLuminance() > 0.42 ? const Color(0xFF1A1405) : Colors.white;
}

/// Açık artırma masası (ana oyun ekranı) paleti.
abstract final class Board {
  static const background = Color(0xFF101310);
  static const gold = Color(0xFFD8B65C);
  static const goldLight = Color(0xFFF3DC95);
  static const panel = Color(0xFF1A1E1A);
  static const panelHi = Color(0xFF222822);
  static const line = Color(0x26FFFFFF);
  static const mute = Color(0xFF9AA39A);
  static const ink = Color(0xFFF4F2EA);

  /// Siyah oyuncu koyu zeminde kaybolmasın: çerçeve/ışık için açık ton.
  static Color accentOf(Color c) => c.computeLuminance() < 0.03 ? const Color(0xFFB8BCC2) : c;
}

/// Oyun ekranının zümrüt yeşili paleti (EmuAstro `Pal.green` tonlarından).
abstract final class Emerald {
  static const deep = Color(0xFF03140E);
  static const base = Color(0xFF063A28);
  static const mid = Color(0xFF0F6B4A);
  static const bright = Color(0xFF1F8A63);
  static const glow = Color(0xFF34D399);
  static const sheen = Color(0xFF9FE3C6);
  static const card = Color(0xFF0A2B1F);
  static const cardHi = Color(0xFF0E3627);
  static const line = Color(0x2E9FE3C6);
  static const mute = Color(0xFF8DB5A5);

  static const background = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF0B4A33), base, deep],
    stops: [0, 0.45, 1],
  );
}

/// EmuAstro `Pal` paletleri (lib/theme.dart'tan birebir): light, base, dark, sheen.
class Pal {
  const Pal(this.light, this.base, this.dark, this.sheen, {Color? shadow, this.sheenStrength = 0.4}) : _shadow = shadow;
  final Color light, base, dark, sheen;
  final Color? _shadow;

  /// Sedef yüzeyin zemine düşen renkli gölgesi (EmuAstro `Pal.shadow`).
  Color get shadow => _shadow ?? sheen;

  /// Sedef yansıma gücü (EmuAstro `Pal.sheenStrength`).
  final double sheenStrength;
  LinearGradient get gradient =>
      LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [light, base, dark]);

  static const red = Pal(Color(0xFF8A2234), Color(0xFF6B1424), Color(0xFF3A0710), Color(0xFFE3A0AA));
  static const redBand = Pal(Color(0xFFA3293F), Color(0xFF861C31), Color(0xFF5E1022), Color(0xFFF2B3BD));
  static const purple = Pal(Color(0xFF6C51A8), Color(0xFF554090), Color(0xFF34245E), Color(0xFFC6B4F2));
  static const purpleBand = Pal(Color(0xFF6A51A0), Color(0xFF4C3585), Color(0xFF3A2770), Color(0xFFB9A6F0));
  static const gold = Pal(Color(0xFFC79A45), Color(0xFFA47A3A), Color(0xFF452D0E), Color(0xFFF2DDB1));
  static const goldBand = Pal(Color(0xFFE6B53A), Color(0xFFD4A12E), Color(0xFFB0832A), Color(0xFFFFE9A8));
  static const greenBand = Pal(Color(0xFF23A275), Color(0xFF138A60), Color(0xFF0B6646), Color(0xFFB5F0D6));
  static const green = Pal(Color(0xFF1F8A63), Color(0xFF0F6B4A), Color(0xFF063A28), Color(0xFF9FE3C6));
  static const blue = Pal(Color(0xFF7487B5), Color(0xFF5D6F9F), Color(0xFF39466E), Color(0xFFB9C6E2));
  static const navy = Pal(Color(0xFF34497A), Color(0xFF26365A), Color(0xFF151F38), Color(0xFF7D90C0));
  static const lilac = Pal(Color(0xFF8E6BC9), Color(0xFF6C51B0), Color(0xFF4A378A), Color(0xFFCDBBF5));
  static const ochre = Pal(Color(0xFFC79A4E), Color(0xFFA9803E), Color(0xFF805C26), Color(0xFFEBD3A0));
  static const rose = Pal(Color(0xFFCB76A0), Color(0xFFAD517A), Color(0xFF6E2347), Color(0xFFEFB9D2));
  static const amber = Pal(Color(0xFFC79A55), Color(0xFFA8782E), Color(0xFF6A4410), Color(0xFFF0D8A5));
  static const plum = Pal(Color(0xFFB0587F), Color(0xFF8E3561), Color(0xFF5E1B3F), Color(0xFFEBB2CC));

  /// Oniks: siyah inci yüzey (EmuAstro `Pal.onyx`).
  static const onyx = Pal(
    Color(0xFF3A3640),
    Color(0xFF232027),
    Color(0xFF0E0C10),
    Color(0xFFB5ADC2),
    shadow: Color(0xFF8C8794),
    sheenStrength: 0.32,
  );
  static const teal = Pal(
    Color(0xFF2A8A96),
    Color(0xFF1C5C68),
    Color(0xFF0D2733),
    Color(0xFFA8E3E6),
    sheenStrength: 0.3,
  );
  static const olive = Pal(
    Color(0xFF4F7A6E),
    Color(0xFF2C4B47),
    Color(0xFF18261F),
    Color(0xFFCFDDB0),
    sheenStrength: 0.3,
  );
  static const forest = Pal(
    Color(0xFF6B7F45),
    Color(0xFF3F5130),
    Color(0xFF1E2816),
    Color(0xFFEBD3A0),
    sheenStrength: 0.3,
  );

  /// Kategori grubunun tema anahtarına (catalog `palette`) göre iki sedef palet.
  static List<Pal> forPalette(String key) => switch (key) {
    'pitch' => const [greenBand, green],
    'forest' => const [forest, ochre],
    'night' => const [purple, navy],
    'bordo' => const [redBand, red],
    'olive' => const [olive, teal],
    'graphite' => const [blue, navy],
    'copper' => const [amber, goldBand],
    'teal' => const [teal, blue],
    _ => const [rose, purpleBand],
  };

  /// Kartlarda sırayla kullanılan tüm paletler (yan yana iki kart aynı olmaz).
  static const all = [redBand, greenBand, purple, goldBand, blue, plum, ochre, navy, rose, green, lilac, amber];

  /// Her grubun bandı ve kartlarında dönüşümlü kullanılan iki palet.
  static List<Pal> forGroup(String group) => switch (group) {
    'Futbol ve Spor' => const [greenBand, green],
    'Hayvanlar ve Yaratıklar' => const [ochre, amber],
    'Kahramanlar ve Güçler' => const [redBand, red],
    'Karakterler' => const [purple, lilac],
    'Senaryo ve Ekip Kurma' => const [blue, navy],
    'Araçlar ve Yaşam' => const [plum, rose],
    'Yemekler' => const [goldBand, gold],
    _ => const [rose, purpleBand],
  };
}

/// Kategori grubunun yüzey teması: bölüm arka planı, oyun sahnesi ve vurgu.
/// Tonlar EmuAstro paletlerinin (Pal.*) koyu uçlarından türetilir; bordo
/// değerleri EmuAstro `Pal.red` ile birebirdir.
class GroupTheme {
  const GroupTheme(this.top, this.bottom, this.accent, this.surface);
  final Color top, bottom, accent;

  /// Bölüm içindeki kartlar/paneller için yarı saydam koyu yüzey.
  final Color surface;

  LinearGradient get gradient =>
      LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, bottom]);

  static const _byKey = {
    // Zümrüt / koyu saha yeşili (Pal.green)
    'pitch': GroupTheme(Color(0xFF0F6B4A), Color(0xFF063A28), Color(0xFF9FE3C6), Color(0xFF04291C)),
    // Orman ve sıcak doğal tonlar (Pal.ochre ile)
    'forest': GroupTheme(Color(0xFF3F5130), Color(0xFF1E2816), Color(0xFFEBD3A0), Color(0xFF161D10)),
    // Mor / gece mavisi (Pal.purple → Pal.navy)
    'night': GroupTheme(Color(0xFF4C3585), Color(0xFF151F38), Color(0xFFC6B4F2), Color(0xFF111A30)),
    // Bordo / koyu erik (Pal.red → Pal.plum)
    'bordo': GroupTheme(Color(0xFF6B1424), Color(0xFF3A0710), Color(0xFFE3A0AA), Color(0xFF2A050C)),
    // Petrol / koyu zeytin
    'olive': GroupTheme(Color(0xFF2C4B47), Color(0xFF18261F), Color(0xFFCFDDB0), Color(0xFF121D18)),
    // Grafit / lacivert (Pal.charcoal → Pal.navy)
    'graphite': GroupTheme(Color(0xFF34364A), Color(0xFF151F38), Color(0xFFB9C6E2), Color(0xFF10172A)),
    // Sıcak bordo / bakır (Pal.amber → Pal.red)
    'copper': GroupTheme(Color(0xFF7A3A1C), Color(0xFF3A0710), Color(0xFFF0D8A5), Color(0xFF2C0A0A)),
    // Koyu turkuaz / mavi
    'teal': GroupTheme(Color(0xFF1C5C68), Color(0xFF0D2733), Color(0xFFA8E3E6), Color(0xFF0A1F28)),
  };

  static GroupTheme of(String key) => _byKey[key] ?? _byKey['bordo']!;

  /// Grup adı → tema anahtarı; katalog yüklenince veri dosyasından doldurulur.
  static final Map<String, String> _groupPalette = {};
  static void registerGroup(String group, String palette) => _groupPalette[group] = palette;
  static GroupTheme forGroup(String group) => of(_groupPalette[group] ?? 'bordo');

  /// Grubun tema anahtarı (pitch, forest, night...).
  static String paletteKey(String group) => _groupPalette[group] ?? 'bordo';
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: AppFonts.family,
    fontFamilyFallback: AppFonts.fallback,
    colorScheme: ColorScheme.dark(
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
        foregroundColor: EmuColors.onGold,
        disabledBackgroundColor: EmuColors.button,
        disabledForegroundColor: EmuColors.greyLight,
        minimumSize: const Size(48, 52),
        textStyle: TextStyle(fontFamily: AppFonts.family, fontWeight: FontWeight.w800, fontSize: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: EmuColors.ink,
        minimumSize: const Size(48, 52),
        side: BorderSide(color: EmuColors.bordoSheen, width: 1.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: TextStyle(fontFamily: AppFonts.family, fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    // Yazı kutuları emote tarzı piksel çerçeveli: gri, odakta altın, hatada kırmızı.
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF15121C),
      border: const PixelInputBorder(),
      enabledBorder: const PixelInputBorder(),
      disabledBorder: const PixelInputBorder(color: Color(0xFF55555F)),
      focusedBorder: const PixelInputBorder(color: Color(0xFFEFC64A)),
      errorBorder: const PixelInputBorder(color: Color(0xFFEE5A45)),
      focusedErrorBorder: const PixelInputBorder(color: Color(0xFFEE5A45)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: TextStyle(color: EmuColors.grey, fontFamily: 'Baloo2', fontWeight: FontWeight.w600, letterSpacing: 0.6),
      errorStyle: const TextStyle(color: Color(0xFFFF8A75), fontFamily: 'Baloo2', fontWeight: FontWeight.w600),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: EmuColors.panel,
      selectedColor: EmuColors.band,
      labelStyle: const TextStyle(color: EmuColors.ink, fontWeight: FontWeight.w600),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: const Color(0xF2191422),
      contentTextStyle: const TextStyle(fontFamily: 'Baloo2', fontSize: 15, height: 1.25, color: Color(0xFFF4F0E6)),
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: BeveledRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: const BorderSide(color: Color(0xFFD8B65C), width: 2),
      ),
    ),
  );
}
