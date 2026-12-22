import 'pixel_dialog.dart';
import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';

/// Paletin önizlemesi: zemin, panel ve iki düğme renginden oluşan daire.
class PaletteDots extends StatelessWidget {
  const PaletteDots(this.p, {super.key, this.size = 30});
  final AppPalette p;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1.5),
      gradient: SweepGradient(
        colors: [
          p.homeTop,
          p.homeTop,
          p.tileA[1],
          p.tileA[1],
          p.tileB[1],
          p.tileB[1],
          p.homeBottom,
          p.homeBottom,
          p.homeTop,
        ],
        stops: const [0, .25, .25, .5, .5, .75, .75, 1, 1],
      ),
    ),
  );
}

/// Renk paleti seçimi: dokununca uygulama anında yeni renklere geçer.
Future<void> showPaletteSheet(BuildContext context) => showPixelSheet<void>(
  context: context,
  backgroundColor: EmuColors.panel,
  showDragHandle: true,
  // Palet çok: pencere ekranın büyük kısmına açılır ve aşağı kaydırılır.
  isScrollControlled: true,
  constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
  builder: (ctx) => ValueListenableBuilder<AppPalette>(
    valueListenable: appPalette,
    builder: (ctx, cur, _) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              L('RENK PALETİ'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 3, color: EmuColors.gold),
            ),
            const SizedBox(height: 4),
            Text(
              L('Yalnızca renkler değişir; her şey yerinde kalır.'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: EmuColors.grey),
            ),
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.95,
              children: [
                for (final p in AppPalette.all)
                  GestureDetector(
                    onTap: () {
                      AppSettings.instance.tap();
                      AppSettings.instance.setPalette(p);
                      Navigator.of(ctx).pop(); // seçilen palet görünsün diye pencere hemen kapanır
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [p.homeTop, p.homeBottom],
                        ),
                        border: Border.all(
                          color: p.id == cur.id ? EmuColors.gold : Colors.white.withValues(alpha: 0.15),
                          width: p.id == cur.id ? 2.5 : 1,
                        ),
                      ),
                      child: Column(
                        children: [
                          // Mini ana ekran: kategori kartı ve iki düğme.
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                          const SizedBox(height: 5),
                          SizedBox(
                            height: 16,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: p.tileA[1],
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: p.tileB[1],
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              p.name,
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  ),
);
