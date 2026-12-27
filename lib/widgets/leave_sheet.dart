import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/history.dart';
import '../core/leaderboard.dart';
import '../l10n/lang.dart';
import 'game_tutorial.dart' show PixelButton, PixelPanelPainter;
import 'pixel_text.dart';
import 'sprites.dart';

/// "Maçtan çıkıyor musun?" penceresi. Çıkmayı seçerse true döner; [ranked]
/// ise sıralama puanı düşer ([online] maçta haftalık puan da).
Future<bool> askLeave(BuildContext context, {required bool ranked, bool online = false, String? note}) async {
  final ok = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: L('Kapat'),
    barrierColor: const Color(0xCC000000),
    transitionDuration: const Duration(milliseconds: 200),
    transitionBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    pageBuilder: (ctx, _, _) => Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Material(
          type: MaterialType.transparency,
          child: SizedBox(
            width: 320,
            child: CustomPaint(
              painter: PixelPanelPainter(3, const Color(0xFF1A1522), rampGold),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: Sprite('flag', size: 44, cells: 20, shadow: false)),
                    const SizedBox(height: 10),
                    Text(L('EMİN MİSİN?'), textAlign: TextAlign.center, style: TextStyle(fontFamily: pixelFont, fontSize: 22, color: Colors.white)),
                    const SizedBox(height: 8),
                    Text(
                      note ?? L('Maç bitmedi. Çıkarsan yarıda kalır.'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 14.5, height: 1.35, fontWeight: FontWeight.w600, color: Color(0xCCFFFFFF)),
                    ),
                    if (ranked) ...[
                      const SizedBox(height: 10),
                      Text(
                        Lf('Rütben düşer: -{0} puan', {'0': PlayerRank.leavePenalty}),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFFFF8A7A)),
                      ),
                    ],
                    const SizedBox(height: 18),
                    PixelButton(label: L('MAÇA DÖN'), height: 52, onTap: () => Navigator.pop(ctx, false)),
                    const SizedBox(height: 8),
                    TextButton(
                      style: TextButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(L('Yine de çık'), style: TextStyle(color: EmuColors.grey, fontSize: 15, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  if (ok != true) return false;
  if (ranked) {
    PlayerRank.leftMatch();
    if (online) Leaderboard.reportLeave();
  }
  return true;
}
