import 'package:flutter/foundation.dart';

/// Uygulama yazı tipi: emote paketinin piksel yazısı (Pixelify Sans, OFL 1.1,
/// `assets/fonts/OFL-PixelifySans.txt`). Bütün ekranlar, düğmeler ve oyun içi
/// çizimler aynı piksel yazıyı kullanır.
///
/// Piksel yazıda olmayan birkaç simge (₺, →, ✓ ...) [fallback] ile Inter'den gelir.
abstract final class AppFonts {
  static const String family = 'PixelifySans';

  /// Piksel yazıda bulunmayan karakterler için yedek.
  static const fallback = <String>['Inter'];

  /// Eski davranış (platform yazısı) gerektiğinde; şu an kullanılmıyor.
  static bool get isApple => defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS;
}
