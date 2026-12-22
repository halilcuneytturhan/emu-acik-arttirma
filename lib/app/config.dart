import '../l10n/lang.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme.dart';

/// Derleme zamanı yapılandırması (sır içermez):
///   flutter run --dart-define=SUPABASE_URL=https://xxx.supabase.co \
///               --dart-define=SUPABASE_ANON_KEY=sb_publishable_...
/// Anahtar yoksa online oyun ve AI hakemi devre dışı kalır; uygulama bunu
/// açıkça söyler, sahte online ekran göstermez.
abstract final class AppConfig {
  /// pubspec.yaml'daki sürümle aynı tutulur (test/release_test.dart denetler).
  static const version = '1.0.3';

  /// Sürüm seviyesi: mağazaya her yeni sürüm gönderilirken 1 artırılır. Sunucu,
  /// eski sürümün tanımadığı kategorileri (catalog_categories.min_level) ve
  /// güncelleme uyarısını (app_release.latest_level) buna göre belirler.
  /// 1.0 başlık göndermez ve 0 sayılır.
  static const level = 4;

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static bool get onlineConfigured => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Yapay zekâ hakemi (Supabase `judge` fonksiyonu) kurulu mu?
  /// Kapalıyken sonuç doğrudan cihazdaki kural değerlendirmesiyle hesaplanır ve
  /// arayüzde yapay zekâdan hiç söz edilmez. Açmak için: --dart-define=AI_JUDGE=true
  static const aiJudge = bool.fromEnvironment('AI_JUDGE');
}

/// Hafif kullanıcı ayarları.
class AppSettings {
  AppSettings._(this._prefs);
  final SharedPreferences _prefs;
  static late AppSettings instance;

  static Future<void> init() async {
    instance = AppSettings._(await SharedPreferences.getInstance());
    appPalette.value = AppPalette.byId(instance._prefs.getString('palette'));
    appLang.value = initialLang(instance._prefs.getString('lang'));
  }

  /// Uygulama dili ('tr' / 'en').
  void setLang(String code) {
    _prefs.setString('lang', code);
    appLang.value = code;
  }

  /// Uygulama renk paleti (yalnızca renkler; yerleşim aynı kalır).
  void setPalette(AppPalette p) {
    _prefs.setString('palette', p.id);
    appPalette.value = p;
  }

  SharedPreferences get prefs => _prefs;

  bool get haptics => _prefs.getBool('haptics') ?? true;
  set haptics(bool v) => _prefs.setBool('haptics', v);

  bool get sound => _prefs.getBool('sound') ?? true;
  set sound(bool v) => _prefs.setBool('sound', v);

  String get nickname => _prefs.getString('nickname') ?? '';
  set nickname(String v) => _prefs.setString('nickname', v);

  void tap() {
    if (haptics) HapticFeedback.selectionClick();
  }

  void success() {
    if (haptics) HapticFeedback.mediumImpact();
  }
}
