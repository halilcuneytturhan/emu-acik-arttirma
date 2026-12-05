import 'package:flutter/foundation.dart';

/// Uygulama yazı tipi: Apple'ın San Francisco (SF Pro) görünümü.
///
/// * iOS/macOS: sistemin kendi SF fontu kullanılır (null = platform yazı tipi).
///   SF Pro'nun lisansı uygulamaya gömülmesine izin vermez; gerek de yoktur.
/// * Android/web/diğer: SF'ye en yakın açık lisanslı font olan Inter
///   (SIL Open Font License 1.1, `assets/fonts/OFL-Inter.txt`).
abstract final class AppFonts {
  static String? get family => switch (defaultTargetPlatform) {
        TargetPlatform.iOS || TargetPlatform.macOS => null,
        _ => 'Inter',
      };
}
