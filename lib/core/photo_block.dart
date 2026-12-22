import 'package:shared_preferences/shared_preferences.dart';

/// Uzaktan kapatılan fotoğraflar. İhlal bildirimi gelince sunucudaki
/// `emu_aa.photo_blocks` tablosuna satır eklenir; uygulama bir sonraki
/// açılışta o fotoğrafı göstermez, baş harfli yedek kart çıkar.
///
/// Anahtar üç biçimde olabilir: `lionel_messi` (bütün kategorilerde),
/// `football_legends.lionel_messi` (tek kategoride), `football_legends.*`
/// (kategorinin tamamı).
abstract final class PhotoBlock {
  static const prefsKey = 'photo_blocks';
  static Set<String> _keys = const {};

  /// Son bilinen liste telefonda durur: çevrimdışı açılışta da geçerlidir.
  static Future<void> load() async => _set((await SharedPreferences.getInstance()).getStringList(prefsKey) ?? const []);

  static Future<void> update(Iterable<String> keys) async {
    _set(keys);
    await (await SharedPreferences.getInstance()).setStringList(prefsKey, _keys.toList());
  }

  static void _set(Iterable<String> keys) => _keys = {
    for (final k in keys)
      if (k.trim().isNotEmpty) k.trim().toLowerCase(),
  };

  static bool blocks(String itemId) {
    if (_keys.isEmpty) return false;
    final dot = itemId.indexOf('.');
    return _keys.contains(itemId) || (dot > 0 && (_keys.contains(itemId.substring(dot + 1)) || _keys.contains('${itemId.substring(0, dot)}.*')));
  }
}
