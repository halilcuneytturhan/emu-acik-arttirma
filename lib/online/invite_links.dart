import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';

/// Davet bağlantıları.
/// - Uygulama bağlantısı: emuacikartirma://katil/KOD
/// - Paylaşılan web bağlantısı: .../emuacikartirma/katil.html?kod=KOD
///   (sayfa uygulamayı açar; uygulama yoksa kodu gösterir).
abstract final class InviteLinks {
  /// Açılmayı bekleyen oda kodu (ana ekran dinler).
  static final ValueNotifier<String?> pendingCode = ValueNotifier(null);

  /// Açılmayı bekleyen yayın izleme kodu (emuacikartirma://izle/KOD).
  static final ValueNotifier<String?> pendingWatch = ValueNotifier(null);

  static String? watchCodeFrom(Uri uri) {
    if (uri.scheme != 'emuacikartirma' || uri.host != 'izle') return null;
    final raw = (uri.pathSegments.isNotEmpty ? uri.pathSegments.first : uri.queryParameters['kod'] ?? '').trim().toUpperCase();
    return _codeRe.hasMatch(raw) ? raw : null;
  }
  static StreamSubscription<Uri>? _sub;

  static const _web = 'https://halilcuneytturhan.github.io/emuacikartirma/katil.html';

  static String webLinkFor(String code) => '$_web?kod=$code';

  static String shareText(String code) =>
      'Emu Açık Artırma\'da odama gel! Oda kodu: $code\n${webLinkFor(code)}';

  /// Oda kodları 5 karakter: büyük harf ve rakam (0, O, 1, I hariç).
  static final _codeRe = RegExp(r'^[A-HJ-NP-Z2-9]{5}$');

  /// Bağlantıdaki oda kodunu çıkarır; uygun değilse null.
  static String? codeFrom(Uri uri) {
    String raw;
    if (uri.scheme == 'emuacikartirma' && uri.host == 'katil') {
      raw = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : uri.queryParameters['kod'] ?? '';
    } else if (uri.scheme == 'https' && uri.path.endsWith('/katil.html')) {
      raw = uri.queryParameters['kod'] ?? '';
    } else {
      return null;
    }
    raw = raw.trim().toUpperCase();
    return _codeRe.hasMatch(raw) ? raw : null;
  }

  static Future<void> init() async {
    try {
      final links = AppLinks();
      final first = await links.getInitialLink();
      if (first != null) {
        pendingCode.value = codeFrom(first);
        pendingWatch.value = watchCodeFrom(first);
      }
      _sub ??= links.uriLinkStream.listen((u) {
        final c = codeFrom(u);
        if (c != null) pendingCode.value = c;
        final w = watchCodeFrom(u);
        if (w != null) pendingWatch.value = w;
      });
    } catch (_) {
      // Eklenti yok (test) ya da desteklenmeyen platform.
    }
  }
}
