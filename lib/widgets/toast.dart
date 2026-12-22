import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import 'game_tutorial.dart' show PixelPanelPainter;
import 'pixel_text.dart';
import 'sprites.dart';

/// Bildirimin görünümü: zemini doludur, altındaki yazılar karışmaz.
Widget emuSnackBody(String text, {bool? error}) => emuSnack(text, error: error).content;

/// Uygulamanın alt bildirimi: emote paketindeki gibi kademeli köşeli piksel
/// panel, solda durum rozeti. Olumsuz mesajlar kırmızı, diğerleri altın.
SnackBar emuSnack(String text, {bool? error}) {
  final bad = error ?? _looksBad(text);
  final ramp = bad ? rampRed : rampGold;
  final accent = bad ? const Color(0xFFFF8A8A) : const Color(0xFFF3C94A);
  return SnackBar(
    backgroundColor: Colors.transparent,
    elevation: 0,
    padding: EdgeInsets.zero,
    behavior: SnackBarBehavior.floating,
    margin: const EdgeInsets.fromLTRB(14, 0, 14, 18),
    duration: Duration(milliseconds: 1600 + text.length * 28),
    content: CustomPaint(
      painter: PixelPanelPainter(3, const Color(0xFF191422), ramp, thin: true),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 34,
              child: CustomPaint(
                painter: PixelPanelPainter(2, accent.withValues(alpha: 0.16), ramp, thin: true),
                child: Center(
                  child: PixelIcon(
                    bad ? Icons.block_rounded : Icons.check_circle_rounded,
                    size: 20,
                    color: accent,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontFamily: pixelFont,
                  fontSize: 15,
                  height: 1.25,
                  color: Color(0xFFF4F0E6),
                  shadows: [Shadow(color: Color(0xAA000000), offset: Offset(1.5, 1.5))],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Hata / uyarı mesajı mı: renk ve rozet buna göre seçilir.
bool _looksBad(String t) {
  final s = t.toLowerCase();
  final words = [
    L('olmadı'), 'olmuyor', 'silinemedi', 'gerekli', 'yetersiz', 'yetmiyor', L('tekrar dene'), L('bulunamadı'),
    'dolu', 'hata', L('başarısız'), L('değil'), L('kullanılmış'), L('geçersiz'), L('yapılamadı'), L('alınamadı'),
    L('paylaşılamadı'), L('çıkardı'), L('en fazla'), L('en az'), L('bağlantını kontrol'),
  ];
  return words.any(s.contains);
}

/// Kısa yol: alttaki bildirimi göster.
void showEmuSnack(BuildContext context, String text, {bool? error}) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  m
    ..hideCurrentSnackBar()
    ..showSnackBar(emuSnack(text, error: error));
}
