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

  /// Uygunsa kaydeder ve null döner; değilse kullanıcıya gösterilecek mesaj.
  String? setCustom(String name, String symbol) {
    final n = name.trim(), s = symbol.trim().toUpperCase();
    if (n.isEmpty) return 'Paranın adını yaz.';
    if (n.length > maxName) return 'Ad en fazla $maxName karakter olabilir.';
    if (s.isEmpty) return 'Kısa simgeyi yaz (1-$maxSymbol harf).';
    if (s.length > maxSymbol) return 'Simge en fazla $maxSymbol karakter olabilir.';
    if (nicknameProblem(n) != null || nicknameProblem(s) != null) return 'Bu ad uygun değil, başka bir ad seç.';
    _p.setString('cur_name', n);
    _p.setString('cur_symbol', s);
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
