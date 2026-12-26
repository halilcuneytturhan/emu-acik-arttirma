import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' show max, min;

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../app/config.dart';
import 'ad_safety.dart';
import 'season.dart';
import 'wallet.dart';

/// AdMob reklam birimleri.
///
/// Gerçek birimler yalnız yayın (release) derlemesinde ve doluysa kullanılır;
/// debug/profile derlemelerinde ve gerçek kimlik girilmemişse Google'ın resmî
/// TEST birimleri kullanılır (kendi reklamına tıklamak hesabı riske atar).
/// Uygulama kimlikleri (App ID) Info.plist ve AndroidManifest.xml içindedir.
///
/// Release derlemesi de tek başına yeterli değildir: TestFlight ve elle kurulan
/// APK'da `AdSafety` bu birimleri test birimine çevirir.
abstract final class AdConfig {
  // AdMob'da "Emu Açık Artırma" uygulamaları açılınca doldurulur.
  static const _iosInterstitial = 'ca-app-pub-6421157294075465/7971649775';
  static const _iosRewarded = 'ca-app-pub-6421157294075465/7073180276';
  static const _androidInterstitial = '';
  static const _androidRewarded = '';

  static const _testIosInterstitial = 'ca-app-pub-3940256099942544/4411468910';
  static const _testIosRewarded = 'ca-app-pub-3940256099942544/1712485313';
  static const _testAndroidInterstitial = 'ca-app-pub-3940256099942544/1033173712';
  static const _testAndroidRewarded = 'ca-app-pub-3940256099942544/5224354917';

  static bool get supported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  static bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  static String _pick(String real, String test) => kReleaseMode && real.isNotEmpty ? real : test;

  static String get interstitial =>
      _ios ? _pick(_iosInterstitial, _testIosInterstitial) : _pick(_androidInterstitial, _testAndroidInterstitial);
  static String get rewarded =>
      _ios ? _pick(_iosRewarded, _testIosRewarded) : _pick(_androidRewarded, _testAndroidRewarded);

  /// Geçiş reklamı kaç bitmiş maçta bir gösterilir.
  static const interstitialEvery = 2;

  /// İki geçiş reklamı arasında en az bu kadar süre olur.
  static const interstitialMinGap = Duration(minutes: 3);

  /// Günde en çok kaç kez "reklam izle → jeton" alınabilir.
  static const rewardedPerDay = 5;

  /// Günde en çok kaç kez "reklam izle → maç ödülü 2 katı" yapılabilir.
  static const doublePerDay = 5;

  /// Elmas yetmeyince izlenen reklamın verdiği elmas.
  static const gemAdReward = 10;

  /// Maç sonu reklamının en az ödülü: kaybeden (1 elmas) için de izlemeye değsin.
  static const doubleMinGems = 5;

  /// [gems] kazanılan maçtan sonra izlenen reklamın verdiği ek elmas.
  static int doubleBonus(int gems) => gems <= 0 ? 0 : max(gems, doubleMinGems);
}

/// Maç dışı/yan ödüllü reklam yerleri ve günlük sınırları.
enum AdSlot {
  /// Günlük görev ödülü 2 katı.
  mission(3),

  /// Kilitli karakteri bir maç deneme.
  trial(2, proFree: true),

  /// Elmas yetmeyince küçük elmas.
  gems(3),

  /// Haftalık kupada kaybedilen maçı tekrar oynama (kupada bir).
  cup(5, proFree: true),

  /// Günlük görevi değiştirme.
  swap(1, proFree: true);

  const AdSlot(this.perDay, {this.proFree = false});
  final int perDay;

  /// Pro'da reklam yok: bu haklar Pro oyuncuya reklamsız verilir.
  final bool proFree;
}

/// Reklamlar: maç sonunda geçiş reklamı ve isteğe bağlı ödüllü reklam.
/// EMU Pro'da hiç reklam gösterilmez. Reklamlar kişiselleştirilmeden istenir
/// (kullanıcı izleme / ATT yok).
class Ads extends ChangeNotifier {
  Ads._();
  static final Ads instance = Ads._();

  /// Testlerde reklam altyapısı hiç çalışmaz.
  static bool disabled = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  bool get _on => !disabled && AdConfig.supported && !Wallet.instance.pro;

  static const _request = AdRequest(nonPersonalizedAds: true);

  Future<bool>? _ready;
  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;
  bool _loadingI = false, _loadingR = false;
  DateTime? _lastInterstitial;
  Timer? _retryR;
  int _failsR = 0;

  /// Ödüllü reklam şu an izlenebilir mi.
  bool get rewardedReady => _rewarded != null;

  Future<bool> init() => _ready ??= _init();

  Future<bool> _init() async {
    if (disabled || !AdConfig.supported) return false;
    try {
      await _gatherConsent();
      if (!await ConsentInformation.instance.canRequestAds()) return false;
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(maxAdContentRating: MaxAdContentRating.pg),
      );
      await MobileAds.instance.initialize();
      _loadInterstitial();
      _loadRewarded();
      return true;
    } catch (e) {
      debugPrint('Reklamlar başlatılamadı: $e');
      _ready = null;
      return false;
    }
  }

  /// AB/İngiltere gibi yerlerde gerekiyorsa Google'ın izin formunu gösterir.
  Future<void> _gatherConsent() {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        await ConsentForm.loadAndShowConsentFormIfRequired((_) {
          if (!done.isCompleted) done.complete();
        });
      },
      (_) {
        if (!done.isCompleted) done.complete();
      },
    );
    return done.future;
  }

  Future<void> _loadInterstitial() async {
    if (!_on || _interstitial != null || _loadingI) return;
    _loadingI = true;
    InterstitialAd.load(
      adUnitId: await AdSafety.unit(AdConfig.interstitial, AdKind.interstitial),
      request: _request,
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingI = false;
          _interstitial = ad;
        },
        onAdFailedToLoad: (_) => _loadingI = false,
      ),
    );
  }

  Future<void> _loadRewarded() async {
    if (!_on || _rewarded != null || _loadingR) return;
    _loadingR = true;
    RewardedAd.load(
      adUnitId: await AdSafety.unit(AdConfig.rewarded, AdKind.rewarded),
      request: _request,
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingR = false;
          _failsR = 0;
          _rewarded = ad;
          notifyListeners();
        },
        onAdFailedToLoad: (_) {
          _loadingR = false;
          // Reklam gelmezse kendiliğinden yeniden dene: 30 sn, 1 dk, 2 dk … en çok 8 dk.
          _retryR?.cancel();
          _retryR = Timer(Duration(seconds: 30 << min(_failsR++, 4)), _loadRewarded);
        },
      ),
    );
  }

  /// Bir maç bitti: her [AdConfig.interstitialEvery] maçta bir (ve araya en az
  /// [AdConfig.interstitialMinGap] girerek) geçiş reklamı gösterir.
  Future<void> matchFinished() async {
    if (!_on) return;
    final prefs = AppSettings.instance.prefs;
    final n = (prefs.getInt('ads_matches') ?? 0) + 1;
    await prefs.setInt('ads_matches', n);
    if (n % AdConfig.interstitialEvery != 0) return;
    final last = _lastInterstitial;
    if (last != null && DateTime.now().difference(last) < AdConfig.interstitialMinGap) return;
    final ad = _interstitial;
    if (ad == null) {
      _loadInterstitial();
      return;
    }
    _interstitial = null;
    _lastInterstitial = DateTime.now();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        _loadInterstitial();
      },
    );
    await ad.show();
  }

  String get _today {
    final d = DateTime.now();
    return '${d.year}-${d.month}-${d.day}';
  }

  /// Bugün kalan ödüllü reklam hakkı.
  int get rewardedLeft {
    final prefs = AppSettings.instance.prefs;
    if (prefs.getString('ads_rw_day') != _today) return AdConfig.rewardedPerDay;
    return AdConfig.rewardedPerDay - (prefs.getInt('ads_rw_count') ?? 0);
  }

  /// Sezon kartı: ödüllü reklam izlenirse sayılır (5 reklam = 1 kademe).
  /// Jeton günlük hakkından ayrı; günde [Season.adsPerDay] reklam.
  Future<bool> watchForSeason() async {
    if (!_on || Season.adsLeftToday <= 0) return false;
    return _watch(() => Season.countAd());
  }

  /// Bugün kalan "maç ödülünü 2 katına çıkar" hakkı.
  int get doubleLeft {
    final prefs = AppSettings.instance.prefs;
    if (prefs.getString('ads_dbl_day') != _today) return AdConfig.doublePerDay;
    return AdConfig.doublePerDay - (prefs.getInt('ads_dbl_count') ?? 0);
  }

  /// Maç sonu ödülünü artırır: reklam sonuna kadar izlenirse
  /// [AdConfig.doubleBonus] kadar elmas daha verir (günlük maç sınırına sayılmaz).
  Future<bool> watchForDouble(int gems) async {
    if (!_on || doubleLeft <= 0 || gems <= 0) return false;
    return _watch(() {
      final prefs = AppSettings.instance.prefs;
      final used = prefs.getString('ads_dbl_day') == _today ? (prefs.getInt('ads_dbl_count') ?? 0) : 0;
      prefs.setString('ads_dbl_day', _today);
      prefs.setInt('ads_dbl_count', used + 1);
      Wallet.instance.addGems(AdConfig.doubleBonus(gems));
    });
  }

  /// [slot] için bugün kalan hak.
  int left(AdSlot slot) {
    final prefs = AppSettings.instance.prefs;
    if (prefs.getString('ads_${slot.name}_day') != _today) return slot.perDay;
    return max(0, slot.perDay - (prefs.getInt('ads_${slot.name}_count') ?? 0));
  }

  /// [slot] şu an önerilebilir mi (hak var; Pro'da yalnız reklamsız verilenler).
  bool canOffer(AdSlot slot) => left(slot) > 0 && (!Wallet.instance.pro || slot.proFree);

  /// Testlerde gerçek reklamın yerine geçer: true dönerse izlendi sayılır.
  @visibleForTesting
  static Future<bool> Function()? fakeWatch;

  /// Reklam sonuna kadar izlenirse [onEarned] çalışır ve günlük hak düşer.
  /// Pro'da [AdSlot.proFree] yerler reklamsız verilir. Dönüş: verildiyse true.
  Future<bool> watchFor(AdSlot slot, void Function() onEarned) async {
    if (!canOffer(slot)) return false;
    void grant() {
      final prefs = AppSettings.instance.prefs;
      final used = slot.perDay - left(slot);
      prefs.setString('ads_${slot.name}_day', _today);
      prefs.setInt('ads_${slot.name}_count', used + 1);
      onEarned();
    }

    if (Wallet.instance.pro) {
      grant();
      return true;
    }
    if (fakeWatch case final fake?) {
      if (!await fake()) return false;
      grant();
      return true;
    }
    if (!_on) return false;
    return _watch(grant);
  }

  /// Çark: reklam sonuna kadar izlenirse bugün bir çevirme daha açılır.
  Future<bool> watchForSpin() async {
    if (!_on || !Wallet.instance.canAdSpin) return false;
    return _watch(Wallet.instance.grantAdSpin);
  }

  /// Günlük sandık: reklam sonuna kadar izlenirse sıradaki sandık açılır.
  /// Dönüş: verilen elmas (reklam yoksa ya da yarıda kaldıysa 0).
  Future<int> watchForChest() async {
    if (!_on || Wallet.instance.chestsLeft <= 0) return 0;
    var gems = 0;
    await _watch(() => gems = Wallet.instance.openChest());
    return gems;
  }

  /// Ödüllü reklamı gösterir; sonuna kadar izlenirse 1 jeton verir.
  /// Dönüş: jeton verildiyse true.
  Future<bool> watchForToken() async {
    if (!_on || rewardedLeft <= 0) return false;
    return _watch(() {
      final prefs = AppSettings.instance.prefs;
      final used = prefs.getString('ads_rw_day') == _today ? (prefs.getInt('ads_rw_count') ?? 0) : 0;
      prefs.setString('ads_rw_day', _today);
      prefs.setInt('ads_rw_count', used + 1);
      Wallet.instance.addTokens(1);
    });
  }

  Future<bool> _watch(void Function() onEarned) async {
    await init();
    final ad = _rewarded;
    if (ad == null) {
      _loadRewarded();
      return false;
    }
    _rewarded = null;
    notifyListeners();
    final done = Completer<bool>();
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadRewarded();
        if (!done.isCompleted) done.complete(earned);
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        _loadRewarded();
        if (!done.isCompleted) done.complete(false);
      },
    );
    await ad.show(
      onUserEarnedReward: (_, _) {
        earned = true;
        onEarned();
      },
    );
    return done.future;
  }

  /// Pro alınınca önbellekteki reklamları bırakır.
  void release() {
    _retryR?.cancel();
    _interstitial?.dispose();
    _interstitial = null;
    _rewarded?.dispose();
    _rewarded = null;
    notifyListeners();
  }
}
