import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Reklam biçimi (doğru Google test birimini seçmek için).
enum AdKind { banner, interstitial, rewarded, native }

/// Gerçek AdMob birimleri YALNIZ App Store / Play Store'dan kurulan sürümde
/// kullanılır. TestFlight ve elle kurulan APK da release derlemesidir; bu yüzden
/// `kReleaseMode` tek başına yetmez: test edenlerin gördüğü gerçek reklam
/// "geçersiz trafik" sayılıp AdMob hesabını askıya aldırabilir.
///
/// Her `adUnitId` buradan geçmelidir (test/ad_safety_test.dart denetler).
/// Kurulum kaynağı anlaşılamazsa test reklamı gösterilir.
///
/// Not: Play Store'un dahili/kapalı test kanalları da Play'den kurulur ve
/// buradan ayırt edilemez; o cihazlar AdMob panelinde test cihazı yapılmalıdır.
abstract final class AdSafety {
  static PackageInfo? _info;

  /// İstek anında kullanılacak birim: mağaza kurulumunda [real], diğer her
  /// yerde Google'ın test birimi. [real] boşsa boş kalır (reklam kapalı).
  static Future<String> unit(String real, AdKind kind) async =>
      pick(real, kind, store: await _storeInstall(), platform: defaultTargetPlatform);

  static Future<bool> _storeInstall() async {
    if (!kReleaseMode || kIsWeb) return false;
    try {
      final info = _info ??= await PackageInfo.fromPlatform();
      return isStoreInstall(release: kReleaseMode, platform: defaultTargetPlatform, installer: info.installerStore);
    } catch (e) {
      debugPrint('Kurulum kaynağı okunamadı, test reklamı kullanılacak: $e');
      return false;
    }
  }

  @visibleForTesting
  static bool isStoreInstall({required bool release, required TargetPlatform platform, required String? installer}) =>
      release &&
      switch (platform) {
        TargetPlatform.iOS => installer == 'com.apple',
        TargetPlatform.android => installer == 'com.android.vending',
        _ => false,
      };

  @visibleForTesting
  static String pick(String real, AdKind kind, {required bool store, required TargetPlatform platform}) {
    if (store || real.isEmpty) return real;
    final ios = platform == TargetPlatform.iOS;
    return 'ca-app-pub-3940256099942544/${switch (kind) {
      AdKind.banner => ios ? '2934735716' : '6300978111',
      AdKind.interstitial => ios ? '4411468910' : '1033173712',
      AdKind.rewarded => ios ? '1712485313' : '5224354917',
      AdKind.native => ios ? '3986624511' : '2247696110',
    }}';
  }
}
