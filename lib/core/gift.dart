import '../l10n/lang.dart';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../app/config.dart';
import '../online/backend.dart';
import 'wallet.dart';

/// Hediye elmas: mağazadan ödenir, sunucu tek kullanımlık kod üretir,
/// kod arkadaşa gönderilir, o da "Hediye kodu kullan" ile elmasını alır.
class Gifts extends ChangeNotifier {
  Gifts._();
  static final instance = Gifts._();

  /// Ürün kimliği → elmas.
  static const bundles = {'emu_gift_150': 150, 'emu_gift_400': 400};
  static const listPrices = {'emu_gift_150': '₺79,99', 'emu_gift_400': '₺149,99'};

  static const _key = 'gift_codes_v1';

  /// Satın alınmış kodlar (en yeni başta): (kod, elmas).
  List<(String, int)> get myCodes {
    try {
      final raw = jsonDecode(AppSettings.instance.prefs.getString(_key) ?? '[]') as List;
      return [for (final e in raw) ('${e['c']}', (e['g'] as num).toInt())];
    } catch (_) {
      return const [];
    }
  }

  void _save(String code, int gems) {
    final list = [(code, gems), ...myCodes.where((e) => e.$1 != code)];
    AppSettings.instance.prefs.setString(_key, jsonEncode([for (final e in list) {'c': e.$1, 'g': e.$2}]));
    notifyListeners();
  }

  /// Kodu okunaklı göster: ABCD-2345.
  static String pretty(String c) => c.length == 8 ? '${c.substring(0, 4)}-${c.substring(4)}' : c;

  /// Mağaza ödemesi tamamlanınca: sunucudan kodu al. Ulaşılamazsa false
  /// (satın alma tamamlanmaz, mağaza sonra tekrar dener).
  Future<bool> deliver(PurchaseDetails p) async {
    if (p.status != PurchaseStatus.purchased) return true;
    try {
      final b = Backend.instance;
      if (!b.available) return false;
      await b.ensureSession();
      final ios = defaultTargetPlatform == TargetPlatform.iOS;
      final res = await b.client.functions.invoke('verify-purchase', body: {
        'kind': 'gift',
        'platform': ios ? 'ios' : 'android',
        if (ios) 'transactionId': p.purchaseID ?? '' else ...{
          'productId': p.productID,
          'purchaseToken': p.verificationData.serverVerificationData,
        },
      });
      final data = res.data;
      if (res.status != 200 || data is! Map) return false;
      if (data['invalid'] == true) return true;
      final code = data['code'];
      if (code is! String) return false;
      _save(code, (data['gems'] as num).toInt());
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Kodu kullanır. Başarılıysa null, değilse kullanıcıya gösterilecek mesaj.
  Future<String?> redeem(String raw) async {
    final code = raw.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    if (code.length != 8) return L('Kod 8 haneli olmalı (ör. ABCD-2345).');
    try {
      final b = Backend.instance;
      if (!b.available) return L('Sunucuya bağlanılamadı. İnterneti kontrol et.');
      await b.ensureSession();
      final gems = await b.db.rpc('redeem_gift', params: {'p_code': code});
      final n = gems is num ? gems.toInt() : int.tryParse('$gems') ?? 0;
      if (n <= 0) return L('Kod kullanılamadı.');
      Wallet.instance.addGems(n);
      return null;
    } on PostgrestException catch (e) {
      final m = e.message;
      if (m.contains('own_code')) return L('Kendi aldığın kodu kullanamazsın, arkadaşına gönder.');
      if (m.contains('already_used')) return L('Bu kod daha önce kullanılmış.');
      if (m.contains('not_found')) return L('Böyle bir kod yok.');
      return L('Kod kullanılamadı.');
    } catch (_) {
      return L('Sunucuya bağlanılamadı. İnterneti kontrol et.');
    }
  }
}
