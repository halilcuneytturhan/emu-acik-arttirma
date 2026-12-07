import 'package:flutter/painting.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/config.dart';
import 'nickname.dart';
import 'wallet.dart';

/// Oyun içi paranın görünen adı. Yalnızca etiket değişir; sayılar aynıdır.
/// Online maçta herkes kendi seçtiği birimi görür (başkasının yazdığı isim
/// kimsenin ekranına düşmez).
enum CurrencyKind { emu, tl, usd, eur, custom }

class Currency extends ChangeNotifier {
  Currency._();
  static final Currency instance = Currency._();

  static const maxName = 14;
  static const maxSymbol = 3;

  SharedPreferences get _p => AppSettings.instance.prefs;

  CurrencyKind get kind {
    final k = CurrencyKind.values.where((e) => e.name == _p.getString('cur_kind')).firstOrNull ?? CurrencyKind.emu;
    // Kendi para adı Pro'ya özel; Pro bitince EMU'ya döner.
    if (k == CurrencyKind.custom && (!Wallet.instance.pro || customName.isEmpty)) return CurrencyKind.emu;
    return k;
  }

  set kind(CurrencyKind k) {
    _p.setString('cur_kind', k.name);
    notifyListeners();
  }

  String get customName => _p.getString('cur_name') ?? '';
  String get customSymbol => _p.getString('cur_symbol') ?? '';

  /// Kendi paranın metal rengi (Pro).
  static const palette = <int>[
    0xFFE2B03A, // altın
    0xFFC0C6CE, // gümüş
    0xFFC07A45, // bronz
    0xFFE58CA8, // pembe
    0xFF3FBF7F, // zümrüt
    0xFF4F8DF0, // safir
    0xFF8E6CF0, // mor
    0xFF3A3842, // obsidyen
    0xFFD9534F, // yakut
    0xFF2EC4C4, // turkuaz
    0xFFF08A3C, // turuncu
    0xFFEDE6D6, // inci
  ];
  int get customColor => _p.getInt('cur_color') ?? palette.first;
  set customColor(int v) {
    _p.setInt('cur_color', v);
    notifyListeners();
  }

  /// Kaydetmeden önce önizleme (simge, renk); yalnızca çizim sırasında.
  (String, int, bool)? preview;

  // ---- Para tasarımı ----
  /// İç diskin metali.
  Color get coinFace => Color(preview?.$2 ?? switch (kind) {
        CurrencyKind.emu => 0xFFE2B03A,
        CurrencyKind.tl => 0xFFD2A750,
        CurrencyKind.usd => 0xFF86AE7E, // yeşil banknot
        CurrencyKind.eur => 0xFF6F9BD8, // mavi banknot
        CurrencyKind.custom => customColor,
      });

  /// İç disk çevresindeki halkanın metali (euro iki renkli).
  Color get coinRing => preview == null && (kind == CurrencyKind.eur || kind == CurrencyKind.tl) ? const Color(0xFFC9CED6) : coinFace;

  /// Paranın üstündeki simge; null ise EMU'nun "Ǝ" kabartması.
  String? get coinGlyph => preview?.$1 ?? (kind == CurrencyKind.emu ? null : short);

  /// Önbellek anahtarı: tasarım değişince paralar yeniden çizilir.
  int get styleKey => Object.hash(kind, customSymbol, customColor, customNote);

  /// Kağıt para mı (banknot)? Dolar ve euro banknot; kendi paranda seçilir.
  bool get isNote =>
      preview?.$3 ?? switch (kind) {
        CurrencyKind.usd || CurrencyKind.eur => true,
        CurrencyKind.custom => customNote,
        _ => false,
      };
  bool get customNote => _p.getBool('cur_note') ?? false;

  /// Uygunsa kaydeder ve null döner; değilse kullanıcıya gösterilecek mesaj.
  String? setCustom(String name, String symbol, {int? color, bool? note}) {
    final n = name.trim(), s = symbol.trim().toUpperCase();
    if (n.isEmpty) return 'Paranın adını yaz.';
    if (n.length > maxName) return 'Ad en fazla $maxName karakter olabilir.';
    if (s.isEmpty) return 'Kısa simgeyi yaz (1-$maxSymbol harf).';
    if (s.length > maxSymbol) return 'Simge en fazla $maxSymbol karakter olabilir.';
    if (nicknameProblem(n) != null || nicknameProblem(s) != null) return 'Bu ad uygun değil, başka bir ad seç.';
    _p.setString('cur_name', n);
    _p.setString('cur_symbol', s);
    if (color != null) _p.setInt('cur_color', color);
    if (note != null) _p.setBool('cur_note', note);
    _p.setString('cur_kind', CurrencyKind.custom.name);
    notifyListeners();
    return null;
  }

  /// Oyun ekranındaki kısa etiket.
  String get short => switch (kind) {
        CurrencyKind.emu => 'EMU',
        CurrencyKind.tl => '₺',
        CurrencyKind.usd => '\$',
        CurrencyKind.eur => '€',
        CurrencyKind.custom => customSymbol,
      };

  /// Cümle içindeki ad (kurallar vb.).
  String get name => switch (kind) {
        CurrencyKind.emu => 'EMU',
        CurrencyKind.tl => 'TL',
        CurrencyKind.usd => 'dolar',
        CurrencyKind.eur => 'euro',
        CurrencyKind.custom => customName,
      };

  /// "20 EMU", "20 ₺", "$20", "€20".
  String amount(int n) => switch (kind) {
        CurrencyKind.usd || CurrencyKind.eur => '$short$n',
        _ => '$n $short',
      };

  static String label(CurrencyKind k) => switch (k) {
        CurrencyKind.emu => 'EMU',
        CurrencyKind.tl => '₺ TL',
        CurrencyKind.usd => '\$ Dolar',
        CurrencyKind.eur => '€ Euro',
        CurrencyKind.custom => 'Kendi param',
      };
}
