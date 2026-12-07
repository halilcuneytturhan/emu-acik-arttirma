import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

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

  static const proIds = {proWeekly, proMonthly, proYearly};
  static const _packIds = {packForestId: 'Orman', packSpaceId: 'Uzay'};
  static const allIds = {...proIds, packForestId, packSpaceId};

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
  String? price(String id) => _products[id]?.price;

  /// Sayısal fiyat ve para birimi simgesi (indirim hesapları için).
  double? rawPrice(String id) => _products[id]?.rawPrice;
  String currency(String id) => _products[id]?.currencySymbol ?? '₺';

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
    } catch (_) {
      available = false;
    }
  }

  /// Satın almayı başlatır. Sonuç [_onPurchases] ile gelir.
  Future<bool> buy(String id) async {
    final iap = _iap;
    final p = _products[id];
    if (iap == null || p == null) {
      message = 'Mağaza şu an kullanılamıyor. İnternet bağlantını kontrol edip tekrar dene.';
      notifyListeners();
      return false;
    }
    busy = true;
    notifyListeners();
    try {
      // Abonelik ve set ikisi de tüketilmeyen ürün olarak alınır.
      return await iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: p));
    } catch (_) {
      busy = false;
      message = 'Satın alma başlatılamadı.';
      notifyListeners();
      return false;
    }
  }

  /// Önceki satın alımları geri yükler (yeni telefon / yeniden kurulum).
  Future<void> restore() async {
    final iap = _iap;
    if (iap == null) {
      message = 'Mağaza şu an kullanılamıyor.';
      notifyListeners();
      return;
    }
    busy = true;
    message = null;
    notifyListeners();
    try {
      await iap.restorePurchases();
    } catch (_) {
      message = 'Geri yükleme başarısız oldu.';
    }
    busy = false;
    notifyListeners();
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      switch (p.status) {
        case PurchaseStatus.pending:
          busy = true;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          _deliver(p.productID);
          busy = false;
          message = p.status == PurchaseStatus.restored ? 'Satın alımların geri yüklendi.' : 'Satın alma tamamlandı. Teşekkürler!';
        case PurchaseStatus.error:
          busy = false;
          message = 'Satın alma tamamlanamadı.';
        case PurchaseStatus.canceled:
          busy = false;
      }
      if (p.pendingCompletePurchase) {
        try {
          await _iap?.completePurchase(p);
        } catch (_) {}
      }
    }
    notifyListeners();
  }

  void _deliver(String id) {
    final w = Wallet.instance;
    if (proIds.contains(id)) {
      w.pro = true;
      return;
    }
    final name = _packIds[id];
    if (name == null) return;
    for (final pack in packs) {
      if (pack.name == name) w.unlockPack(pack);
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
