import '../l10n/lang.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../app/config.dart';
import '../online/backend.dart';
import 'gift.dart';
import 'season.dart';
import 'wallet.dart';

/// App Store / Google Play satın alımları.
///
/// Ürün kimlikleri iki mağazada da aynen bu adlarla tanımlanmalıdır:
///  * Abonelikler (aynı abonelik grubunda): [proWeekly], [proMonthly], [proYearly]
///  * Tek seferlik (non-consumable): [packForestId], [packSpaceId]
class Store extends ChangeNotifier {
  Store._();
  static final Store instance = Store._();

  static const proWeekly = 'emu_pro_weekly';
  static const proMonthly = 'emu_pro_monthly';
  static const proYearly = 'emu_pro_yearly';
  static const packForestId = 'emu_pack_forest';
  static const packSpaceId = 'emu_pack_space';

  /// Başlangıç paketi (tek seferlik) ve haftanın sınırlı karakteri.
  static const starterOfferId = 'emu_starter_offer';

  /// Aylık Sezon Kartı (her ay yeniden alınır: tüketilir).
  static const seasonPassId = 'emu_season_pass';
  static String limitedId(EmuCharacter c) => Lf('emu_limited_{0}', {'0': c.id});

  /// Elmas paketleri (tüketilebilir): ürün kimliği → elmas.
  static const gemBundles = {'emu_gems_50': 50, 'emu_gems_150': 150, 'emu_gems_400': 400};

  /// Elmas paketlerinin liste fiyatı (App Store / Play Console'da bu
  /// kademelere ayarlanır). Mağaza fiyatı yüklenince onun yerine yerel fiyat
  /// gösterilir. 1 maç (1 jeton) = 10 elmas ≈ ₺4–6; büyük paket daha avantajlı.
  static const listPrices = {proWeekly: '₺29,99', proMonthly: '₺79,99', proYearly: '₺399,99', 'emu_gems_50': '₺29,99', 'emu_gems_150': '₺79,99', 'emu_gems_400': '₺149,99', starterOfferId: '₺39,99', seasonPassId: '₺99,99', 'emu_gift_150': '₺79,99', 'emu_gift_400': '₺149,99'};

  /// Tek karakter (tüketilmeyen, düşük fiyatlı): emu_char_<id>.
  static String characterId(EmuCharacter c) => 'emu_char_${c.id}';
  static Set<String> get characterIds => {
    for (final c in characters)
      if (Wallet.characterPrice(c) > 0) characterId(c),
  };

  static const proIds = {proWeekly, proMonthly, proYearly};
  static Map<String, String> get _packIds => {packForestId: L('Orman'), packSpaceId: L('Uzay')};
  static Set<String> get allIds => {
    ...proIds,
    packForestId,
    packSpaceId,
    starterOfferId,
    seasonPassId,
    for (final c in characters)
      if (c.pack == packLimited) limitedId(c),
    ...gemBundles.keys,
    ...Gifts.bundles.keys,
    ...characterIds,
  };

  /// Set adı → mağaza ürün kimliği.
  static String? idForPack(CharacterPack p) {
    for (final e in _packIds.entries) {
      if (e.value == p.name) return e.key;
    }
    return null;
  }

  InAppPurchase? _iap;
  StreamSubscription<List<PurchaseDetails>>? _sub;
  final Map<String, ProductDetails> _products = {};

  /// Mağaza bu cihazda kullanılabilir mi (ürünler yüklendi mi).
  bool available = false;
  bool busy = false;

  /// Son satın alma olayının kullanıcıya gösterilecek mesajı.
  String? message;

  /// Mağazadaki yerel fiyat (ör. "₺24,99"); yüklenmediyse null.
  String? price(String id) => _products[id]?.price ?? _debugPrices[id]?.$1;

  /// Ekranda gösterilecek fiyat: mağaza fiyatı, yoksa liste fiyatı.
  String displayPrice(String id) => price(id) ?? listPrices[id] ?? '—';

  /// Sayısal fiyat ve para birimi simgesi (indirim hesapları için).
  double? rawPrice(String id) => _products[id]?.rawPrice ?? _debugPrices[id]?.$2 ?? double.tryParse((listPrices[id] ?? '').replaceAll('₺', '').replaceAll('.', '').replaceAll(',', '.'));
  String currency(String id) => _products[id]?.currencySymbol ?? '₺';

  /// Yalnız testler / mağaza ekran görüntüleri için örnek fiyat.
  final Map<String, (String, double)> _debugPrices = {};
  @visibleForTesting
  void debugSetPrices(Map<String, (String, double)> prices) => _debugPrices
    ..clear()
    ..addAll(prices);

  Future<void> init() async {
    // Mağaza yalnızca telefonda var; test ve masaüstünde sessizce kapalı kalır.
    if (kIsWeb || !(defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS)) {
      return;
    }
    try {
      final iap = InAppPurchase.instance;
      _iap = iap;
      _sub = iap.purchaseStream.listen(_onPurchases, onError: (_) {});
      if (!await iap.isAvailable()) return;
      final r = await iap.queryProductDetails(allIds);
      for (final p in r.productDetails) {
        _products[p.id] = p;
      }
      available = _products.isNotEmpty;
      notifyListeners();
      unawaited(recheck());
    } catch (_) {
      available = false;
    }
  }

  /// Satın almayı başlatır. Sonuç [_onPurchases] ile gelir.
  Future<bool> buy(String id) async {
    final iap = _iap;
    final p = _products[id];
    if (iap == null || p == null) {
      message = L('Mağaza şu an kullanılamıyor. İnternet bağlantını kontrol edip tekrar dene.');
      notifyListeners();
      return false;
    }
    busy = true;
    notifyListeners();
    try {
      // Elmas paketleri tüketilir; abonelik, set ve karakter tüketilmez.
      if (gemBundles.containsKey(id) || Gifts.bundles.containsKey(id) || id == seasonPassId) {
        return await iap.buyConsumable(purchaseParam: PurchaseParam(productDetails: p));
      }
      return await iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: p));
    } catch (_) {
      busy = false;
      message = L('Satın alma başlatılamadı.');
      notifyListeners();
      return false;
    }
  }

  /// Önceki satın alımları geri yükler (yeni telefon / yeniden kurulum).
  Future<void> restore() async {
    final iap = _iap;
    if (iap == null) {
      message = L('Mağaza şu an kullanılamıyor.');
      notifyListeners();
      return;
    }
    busy = true;
    message = null;
    _restoredAny = false;
    _restoredPro = false;
    notifyListeners();
    try {
      await iap.restorePurchases();
      // Geri yüklenen alımlar akıştan biraz sonra gelir; hiç gelmezse söyle.
      await Future<void>.delayed(const Duration(seconds: 4));
      // (Ekranlar mesajı gösterip sıfırladığı için message'a değil bayrağa bakılır.)
      if (!_restoredAny) {
        message = Wallet.instance.pro
            ? L('Pro üyeliğin zaten aktif.')
            : L('Bu mağaza hesabında geri yüklenecek bir satın alım bulunamadı.');
      } else if (_restoredPro && !Wallet.instance.pro) {
        message = L('Etkin bir abonelik bulunamadı; süresi dolmuş olabilir.');
      }
    } catch (_) {
      message = L('Geri yükleme başarısız oldu.');
    }
    busy = false;
    notifyListeners();
  }

  bool _restoredAny = false;
  bool _restoredPro = false;

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      switch (p.status) {
        case PurchaseStatus.pending:
          busy = true;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          if (p.status == PurchaseStatus.restored) {
            _restoredAny = true;
            if (proIds.contains(p.productID)) _restoredPro = true;
          }
          final ok = await _deliver(p);
          busy = false;
          message = !ok
              ? (p.status == PurchaseStatus.restored
                    ? null
                    : L('Aboneliğin doğrulanamadı. Biraz sonra "Geri yükle"yi dene.'))
              : p.status == PurchaseStatus.restored
              ? L('Satın alımların geri yüklendi.')
              : L('Satın alma tamamlandı. Teşekkürler!');
        case PurchaseStatus.error:
          busy = false;
          message = L('Satın alma tamamlanamadı.');
        case PurchaseStatus.canceled:
          busy = false;
      }
      if (p.pendingCompletePurchase) {
        try {
          await _iap?.completePurchase(p);
        } catch (e) {
          debugPrint('store: $e');
        }
      }
    }
    notifyListeners();
  }

  Future<bool> _deliver(PurchaseDetails p) async {
    final w = Wallet.instance;
    final id = p.productID;
    if (proIds.contains(id)) {
      final receipt = {
        'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
        if (defaultTargetPlatform == TargetPlatform.iOS)
          'transactionId': p.purchaseID ?? ''
        else
          'purchaseToken': p.verificationData.serverVerificationData,
      };
      final r = await _verify(receipt, fresh: true);
      if (r == _Verdict.pro || r == _Verdict.unknown) {
        AppSettings.instance.prefs.setString(_receiptKey, jsonEncode(receipt));
      }
      // Geri yüklemede eski (bitmiş) bir makbuz hâlihazırda açık Pro'yu kapatmasın.
      return r != _Verdict.notPro || w.pro;
    }
    final gems = gemBundles[id];
    if (gems != null) {
      // Geri yüklemede tüketilmiş paket yeniden verilmez.
      if (p.status != PurchaseStatus.purchased) return true;
      final v = await _verifyGems(p);
      // Sunucu bu işlemi daha önce vermişse ya da mağazada geçersizse elmas yok.
      // Sunucuya ulaşılamazsa (para çekildi) kullanıcı mağdur olmasın: verilir.
      if (v != false) w.addGems(gems);
      return v != false;
    }
    if (Gifts.bundles.containsKey(id)) return Gifts.instance.deliver(p);
    if (id == seasonPassId) {
      if (p.status == PurchaseStatus.purchased) Season.grantPass();
      w.notifyListeners();
      return true;
    }
    if (id == starterOfferId) {
      // Geri yüklemede elmas/jeton yeniden verilmez; yalnız karakter geri gelir.
      if (p.status == PurchaseStatus.purchased) {
        w.grantStarterOffer();
      } else {
        w.restoreStarterOffer();
      }
      return true;
    }
    if (id.startsWith('emu_limited_')) {
      w.unlockCharacter(id.substring('emu_limited_'.length));
      return true;
    }
    if (id.startsWith('emu_char_')) {
      w.unlockCharacter(id.substring('emu_char_'.length));
      return true;
    }
    final name = _packIds[id];
    if (name == null) return false;
    for (final pack in packs) {
      if (pack.name == name) w.unlockPack(pack);
    }
    return true;
  }

  /// Elmas işlemini sunucuda doğrular. true: ilk kez verildi, false: zaten
  /// verilmiş ya da geçersiz, null: sunucuya ulaşılamadı.
  Future<bool?> _verifyGems(PurchaseDetails p) async {
    try {
      final b = Backend.instance;
      if (!b.available) return null;
      await b.ensureSession();
      final ios = defaultTargetPlatform == TargetPlatform.iOS;
      final res = await b.client.functions.invoke(
        'verify-purchase',
        body: {
          'kind': 'gems',
          'platform': ios ? 'ios' : 'android',
          if (ios) 'transactionId': p.purchaseID ?? '' else ...{
            'productId': p.productID,
            'purchaseToken': p.verificationData.serverVerificationData,
          },
        },
      );
      final data = res.data;
      if (res.status != 200 || data is! Map) return null;
      return data['granted'] == true;
    } catch (_) {
      return null;
    }
  }

  static const _receiptKey = 'w_pro_receipt';
  static const _checkedKey = 'w_pro_checked';

  /// Sunucuya ulaşılamazsa satın alan kişi mağdur olmasın diye verilen geçici süre.
  static const _grace = Duration(hours: 24);

  /// Kayıtlı makbuzu günde en çok bir kez (ya da Pro bittiyse hemen) yeniden
  /// doğrular: iptal edilen abonelik kapanır, yenilenen uzar.
  Future<void> recheck() async {
    final prefs = AppSettings.instance.prefs;
    final raw = prefs.getString(_receiptKey);
    if (raw == null) return;
    final last = DateTime.fromMillisecondsSinceEpoch(prefs.getInt(_checkedKey) ?? 0);
    final w = Wallet.instance;
    if (w.pro && DateTime.now().difference(last) < const Duration(days: 1)) return;
    final r = await _verify(Map<String, dynamic>.from(jsonDecode(raw) as Map));
    if (r == _Verdict.notPro) prefs.remove(_receiptKey);
  }

  /// [fresh]: yeni satın alım/geri yükleme. Sunucuya ulaşılamazsa yalnız o
  /// zaman geçici süre verilir; günlük kontrol hatası süreyi uzatmaz.
  Future<_Verdict> _verify(Map<String, dynamic> receipt, {bool fresh = false}) async {
    final w = Wallet.instance;
    final prefs = AppSettings.instance.prefs;
    try {
      final b = Backend.instance;
      if (!b.available) throw const BackendUnavailable();
      await b.ensureSession();
      final res = await b.client.functions.invoke('verify-purchase', body: receipt);
      final data = res.data;
      if (res.status != 200 || data is! Map) throw Exception(Lf('verify {0}', {'0': res.status}));
      prefs.setInt(_checkedKey, DateTime.now().millisecondsSinceEpoch);
      final exp = data['expiresAt'] == null ? null : DateTime.tryParse('${data['expiresAt']}');
      if (data['pro'] == true && exp != null) {
        w.proUntil = exp;
        return _Verdict.pro;
      }
      // Pro'yu yalnız onu açan makbuz (ya da kayıtlı makbuz yoksa) kapatır;
      // geri yüklemede gelen eski makbuzlar açık aboneliği bozmaz.
      final stored = prefs.getString(_receiptKey);
      if (stored == null || stored == jsonEncode(receipt)) w.proUntil = null;
      return _Verdict.notPro;
    } catch (_) {
      if (fresh) {
        final until = DateTime.now().add(_grace);
        if (!w.pro || w.proUntil!.isBefore(until)) w.proUntil = until;
      }
      return _Verdict.unknown;
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

enum _Verdict { pro, notPro, unknown }
