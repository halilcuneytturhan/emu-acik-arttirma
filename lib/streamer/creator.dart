import '../app/config.dart';
import '../core/wallet.dart';
import '../online/backend.dart';

/// Yayıncı kodu: yayıncı kendine kod alır; izleyici kodu bir kez kullanır.
/// Ödüller cihaz cüzdanına verilir (sunucu yalnızca kullanımları sayar).
abstract final class CreatorCodes {
  static const viewerGems = 20, creatorGemsPerUse = 10;
  static const _kMine = 'creator_code', _kUsed = 'creator_used';

  static String? get myCode => AppSettings.instance.prefs.getString(_kMine);
  static String? get usedCode => AppSettings.instance.prefs.getString(_kUsed);

  static final _re = RegExp(r'^[A-Z0-9]{4,12}$');
  static String? validate(String c) {
    final v = c.trim().toUpperCase();
    return _re.hasMatch(v) ? null : 'Kod 4-12 harf ya da rakam olmalı.';
  }

  static Future<String> create(String code) async {
    await Backend.instance.ensureSession();
    final res = await Backend.instance.db.rpc('create_creator_code', params: {'p_code': code.trim().toUpperCase()});
    final c = res as String;
    await AppSettings.instance.prefs.setString(_kMine, c);
    return c;
  }

  /// Kodu kullanır, izleyiciye elmas verir.
  static Future<void> redeem(String code) async {
    await Backend.instance.ensureSession();
    await Backend.instance.db.rpc('redeem_creator_code', params: {'p_code': code.trim().toUpperCase()});
    await AppSettings.instance.prefs.setString(_kUsed, code.trim().toUpperCase());
    Wallet.instance.addGems(viewerGems);
  }

  /// Yayıncının toplam kullanımı; yeni kullanımlar için elmas verir.
  static Future<({int total, int fresh})?> claim() async {
    await Backend.instance.ensureSession();
    final res = await Backend.instance.db.rpc('claim_creator_rewards');
    if (res == null) return null;
    final m = Map<String, dynamic>.from(res as Map);
    final fresh = (m['new'] as num).toInt();
    if (fresh > 0) Wallet.instance.addGems(fresh * creatorGemsPerUse);
    await AppSettings.instance.prefs.setString(_kMine, m['code'] as String);
    return (total: (m['total'] as num).toInt(), fresh: fresh);
  }
}
