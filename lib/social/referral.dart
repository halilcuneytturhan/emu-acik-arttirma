import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../core/wallet.dart';
import '../l10n/lang.dart';
import '../online/backend.dart';

/// Davet ödülü: yeni oyuncu arkadaşının kodunu girince ikisi de elmas alır.
/// Kurallar sunucudadır (`20270108000000_invite_rewards.sql`); sunucuya
/// ulaşılamazsa [code] null kalır ve ekranda davet ödülü görünmez.
class Referral extends ChangeNotifier {
  Referral._();
  static final instance = Referral._();

  /// Davet eden ve katılan için ayrı ayrı verilen elmas.
  static const gems = 25;

  String? code;
  int joined = 0;

  /// Bu oyuncu daha önce bir davet kodu kullandı mı.
  bool used = false;

  /// Kodu ve katılanları getirir, birikmiş ödülü alır. Dönüş: verilen elmas.
  Future<int> load() async {
    final b = Backend.instance;
    if (!b.available) return 0;
    try {
      final m = await b.rpc('my_invite', const {});
      final c = m['code'];
      if (c is! String) return 0;
      code = c;
      joined = (m['joined'] as num?)?.toInt() ?? 0;
      used = m['used'] == true;
      notifyListeners();
      if (joined == 0) return 0;
      final got = await b.db.rpc('claim_invites');
      final n = got is num ? got.toInt() : 0;
      if (n > 0) Wallet.instance.addGems(n);
      return n;
    } catch (e) {
      debugPrint('Referral.load: $e');
      return 0;
    }
  }

  /// Arkadaşın kodunu kullanır. Başarılıysa null, değilse gösterilecek mesaj.
  Future<String?> use(String raw) async {
    final c = raw.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    if (c.length != 7) return L('Davet kodu 7 haneli olmalı.');
    try {
      final b = Backend.instance;
      await b.ensureSession();
      final got = await b.db.rpc('use_invite', params: {'p_code': c});
      final n = got is num ? got.toInt() : 0;
      if (n <= 0) return L('Kod kullanılamadı.');
      Wallet.instance.addGems(n);
      used = true;
      notifyListeners();
      return null;
    } on PostgrestException catch (e) {
      return errorText(e.message);
    } catch (_) {
      return L('Sunucuya bağlanılamadı. İnterneti kontrol et.');
    }
  }

  @visibleForTesting
  static String errorText(String m) {
    if (m.contains('own_code')) return L('Kendi davet kodunu kullanamazsın.');
    if (m.contains('already_used')) return L('Daha önce bir davet kodu kullandın.');
    if (m.contains('not_new')) return L('Davet kodu yalnız oyuna yeni başlayanlar içindir.');
    if (m.contains('not_found')) return L('Böyle bir kod yok.');
    return L('Kod kullanılamadı.');
  }
}
