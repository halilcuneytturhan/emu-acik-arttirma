import 'package:flutter/foundation.dart';

/// Uygulama yazı tipi: Baloo 2 (OFL 1.1, `assets/fonts/OFL-Baloo2.txt`).
/// Yuvarlak ve kalın; karakterlerin sevimli tarzına uyar. Bütün ekranlar,
/// düğmeler ve oyun içi çizimler aynı yazıyı kullanır.
///
/// Yazıda olmayan birkaç simge [fallback] ile Inter'den gelir.
abstract final class AppFonts {
  static const String family = 'Baloo2';

  /// Yazıda bulunmayan karakterler için yedek.
  static const fallback = <String>['Inter'];

  /// Eski davranış (platform yazısı) gerektiğinde; şu an kullanılmıyor.
  static bool get isApple => defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS;
}
