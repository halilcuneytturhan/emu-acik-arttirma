import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/config.dart';
import '../core/photo_block.dart';
import '../l10n/lang.dart';
import '../widgets/pixel_dialog.dart';
import 'backend.dart';

/// Yeni sürüm uyarısı.
abstract final class AppUpdate {
  static const iosUrl = 'https://apps.apple.com/app/id6843750015';
  static bool _asked = false;
  static DateTime? _photosAt;

  /// Kapatılan fotoğrafları yeniler: açılışta ve uygulamaya dönünce, en çok
  /// 30 dakikada bir. Bağlantı yoksa son bilinen liste geçerli kalır.
  static Future<void> refreshPhotos() async {
    final now = DateTime.now(), last = _photosAt;
    if (!Backend.instance.available || (last != null && now.difference(last).inMinutes < 30)) return;
    _photosAt = now;
    try {
      await PhotoBlock.update(await Backend.instance.photoBlocks().timeout(const Duration(seconds: 8)));
    } catch (_) {
      _photosAt = null; // bir sonraki dönüşte yeniden denenir
    }
  }

  /// Açılışta bir kez: mağazada daha yeni sürüm varsa haber verir. Yalnız bunu
  /// sormak için online oturum açılmaz.
  static Future<void> check(BuildContext context) async {
    final b = Backend.instance;
    if (_asked || !b.available || b.userId == null) return;
    _asked = true;
    try {
      final r = await b.rpc('app_status', {});
      if (((r['latest'] as num?) ?? 0) <= AppConfig.level || !context.mounted) return;
      await show(context, L('Emu Açık Artırma\'nın yeni sürümü çıktı.'));
    } catch (_) {
      // Sunucu eski ya da bağlantı yok: uyarı gösterilmez.
    }
  }

  /// Bu sürümün tanımadığı kategoriyle maç açıldıysa.
  static Future<void> required(BuildContext context) =>
      show(context, L('Bu maçın kategorisi yeni sürümde. Oynamak için uygulamayı güncelle.'));

  static Future<void> show(BuildContext context, String text) => showDialog<void>(
    context: context,
    builder: (ctx) => PixelAlertDialog(
      title: Text(L('Güncelleme var')),
      content: Text(text),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(L('Sonra'))),
        // Google Play'de henüz yok; düğme yalnız iPhone'da.
        if (defaultTargetPlatform == TargetPlatform.iOS)
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              launchUrl(Uri.parse(iosUrl), mode: LaunchMode.externalApplication);
            },
            child: Text(L('Güncelle')),
          ),
      ],
    ),
  );
}
