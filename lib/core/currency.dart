import 'package:flutter/painting.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/config.dart';
import 'nickname.dart';
import 'wallet.dart';

/// Oyun içi paranın görünümü. Yalnızca etiket ve tasarım değişir; sayılar aynıdır.
/// Online maçta herkes, maçtaki en yüksek rütbeli oyuncunun parasını görür.
enum CurrencyKind { emu, tl, usd, eur, custom }

/// Bir para tasarımı: tür, ad, simge, renk, kağıt mı.
class CurrencyStyle {
  const CurrencyStyle(this.kind, {this.name = '', this.symbol = '', this.color = 0xFFE2B03A, this.note = false});
  final CurrencyKind kind;
  final String name, symbol;
  final int color;
  final bool note;

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'note': note,
        if (kind == CurrencyKind.custom) ...{'name': name, 'symbol': symbol, 'color': color},
      };

  static CurrencyStyle? fromJson(Object? j) {
    if (j is! Map) return null;
    final k = CurrencyKind.values.where((e) => e.name == j['kind']).firstOrNull;
    if (k == null) return null;
    final note = j['note'] == true;
    if (k != CurrencyKind.custom) return CurrencyStyle(k, note: note);
    final n = '${j['name'] ?? ''}'.trim(), s = '${j['symbol'] ?? ''}'.trim().toUpperCase();
    // Başkasının yazdığı ad yine de süzülür; uygun değilse EMU gösterilir.
    if (n.isEmpty || s.isEmpty || n.length > Currency.maxName || s.length > Currency.maxSymbol) return null;
    if (nicknameProblem(n) != null || nicknameProblem(s) != null) return null;
    final c = j['color'];
    return CurrencyStyle(k, name: n, symbol: s, color: c is num ? c.toInt() : 0xFFE2B03A, note: note);
  }
}

class Currency extends ChangeNotifier {
  Currency._();
  static final Currency instance = Currency._();

  static const maxName = 24;
  static const maxSymbol = 3;

  SharedPreferences get _p => AppSettings.instance.prefs;

  /// Online maçta geçerli tasarım (en yüksek rütbeli oyuncunun) ve sahibinin adı.
  CurrencyStyle? _match;
  String? matchOwner;

  void setMatch(CurrencyStyle? s, String? owner) {
    if (s?.toJson().toString() == _match?.toJson().toString() && owner == matchOwner) return;
    _match = s;
    matchOwner = s == null ? null : owner;
    notifyListeners();
  }

  /// Kullanıcının kendi seçimi.
  CurrencyKind get ownKind {
    final k = CurrencyKind.values.where((e) => e.name == _p.getString('cur_kind')).firstOrNull ?? CurrencyKind.emu;
    // Kendi para Pro'ya özel; Pro bitince EMU'ya döner.
    if (k == CurrencyKind.custom && (!Wallet.instance.pro || customName.isEmpty)) return CurrencyKind.emu;
    return k;
  }

  set kind(CurrencyKind k) {
    _p.setString('cur_kind', k.name);
    notifyListeners();
  }

  CurrencyStyle get own => CurrencyStyle(ownKind,
      name: customName,
      symbol: customSymbol,
      color: customColor,
      note: switch (ownKind) {
        CurrencyKind.usd || CurrencyKind.eur => true,
        CurrencyKind.tl => tlNote,
        CurrencyKind.custom => customNote,
        CurrencyKind.emu => emuNote,
      });

  CurrencyStyle get _s => preview ?? _match ?? own;
  CurrencyKind get kind => _s.kind;

  String get customName => _p.getString('cur_name') ?? '';
  String get customSymbol => _p.getString('cur_symbol') ?? '';

  /// Kendi paranın rengi (Pro).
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
  bool get customNote => _p.getBool('cur_note') ?? false;
  set customNote(bool v) {
    _p.setBool('cur_note', v);
    notifyListeners();
  }

  /// EMU madeni mi kağıt mı.
  bool get emuNote => _p.getBool('cur_emu_note') ?? false;
  set emuNote(bool v) {
    _p.setBool('cur_emu_note', v);
    notifyListeners();
  }

  /// TL madeni mi kağıt mı.
  bool get tlNote => _p.getBool('cur_tl_note') ?? false;
  set tlNote(bool v) {
    _p.setBool('cur_tl_note', v);
    notifyListeners();
  }

  /// Önizleme tasarımı; yalnızca çizim sırasında geçici olarak atanır.
  CurrencyStyle? preview;

  // ---- Para tasarımı ----
  Color get coinFace => Color(switch (kind) {
        CurrencyKind.emu => _s.note ? 0xFFD8B860 : 0xFFE2B03A, // kağıt EMU: altın sarısı kâğıt
        CurrencyKind.tl => _s.note ? 0xFFC98B6B : 0xFFD2A750, // kağıt TL: kızıl-kahve
        CurrencyKind.usd => 0xFF86AE7E,
        CurrencyKind.eur => 0xFF6F9BD8,
        CurrencyKind.custom => _s.color,
      });

  /// İç disk çevresindeki halka (euro ve TL iki renkli).
  Color get coinRing => (kind == CurrencyKind.eur || kind == CurrencyKind.tl) ? const Color(0xFFC9CED6) : coinFace;

  /// Paranın üstündeki simge; null ise EMU'nun "Ǝ" kabartması.
  String? get coinGlyph => (kind == CurrencyKind.emu ? null : short);

  /// Önbellek anahtarı: tasarım değişince paralar yeniden çizilir.
  int get styleKey => Object.hash(kind, _s.symbol, _s.color, _s.note);

  bool get isNote => _s.note;

  /// Tam addan 3 harfli kısa ad: "Kemal Lirası" → "KEM" (EMU gibi).
  static String shortFrom(String name) {
    final up = name.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
    final letters = up.replaceAll(RegExp(r'[^A-ZÇĞİÖŞÜ0-9]'), '');
    return letters.length <= maxSymbol ? letters : letters.substring(0, maxSymbol);
  }

  /// Uygunsa kaydeder ve null döner; değilse kullanıcıya gösterilecek mesaj.
  String? setCustom(String name, String symbol, {int? color, bool? note}) {
    final n = name.trim();
    final s = shortFrom(symbol.trim().isEmpty ? n : symbol);
    if (n.isEmpty) return 'Paranın adını yaz.';
    if (n.length > maxName) return 'Ad en fazla $maxName karakter olabilir.';
    if (s.isEmpty) return 'Kısa simgeyi yaz (1-$maxSymbol harf).';
    if (s.length > maxSymbol) return 'Simge en fazla $maxSymbol karakter olabilir.';
    if (!RegExp(r'^[A-Za-zÇĞİÖŞÜçğıöşü0-9]+$').hasMatch(s)) return 'Simgede yalnızca harf ve rakam olabilir.';
    if (nicknameProblem(n) != null || nicknameProblem(s) != null) return 'Bu ad uygun değil, başka bir ad seç.';
    _p.setString('cur_name', n);
    _p.setString('cur_symbol', s);
    if (color != null) _p.setInt('cur_color', color);
    if (note != null) _p.setBool('cur_note', note);
    _p.setString('cur_kind', CurrencyKind.custom.name);
    notifyListeners();
    return null;
  }

  String get short => switch (kind) {
        CurrencyKind.emu => 'EMU',
        CurrencyKind.tl => '₺',
        CurrencyKind.usd => '\$',
        CurrencyKind.eur => '€',
        CurrencyKind.custom => _s.symbol,
      };

  String get name => switch (kind) {
        CurrencyKind.emu => 'EMU',
        CurrencyKind.tl => 'TL',
        CurrencyKind.usd => 'dolar',
        CurrencyKind.eur => 'euro',
        CurrencyKind.custom => _s.name,
      };

  /// "20 EMU", "20 ₺", "$20", "€20".
  String amount(int n) => switch (kind) {
        CurrencyKind.usd || CurrencyKind.eur => '$short$n',
        _ => '$n $short',
      };

  static String label(CurrencyKind k) => switch (k) {
        CurrencyKind.emu => 'EMU',
        CurrencyKind.tl => 'TL',
        CurrencyKind.usd => 'Dolar',
        CurrencyKind.eur => 'Euro',
        CurrencyKind.custom => 'Özel',
      };
}
