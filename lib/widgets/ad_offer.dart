import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/ads.dart';
import '../core/wallet.dart';
import '../l10n/lang.dart';
import 'pixel_dialog.dart';
import 'reward_burst.dart';
import 'sprites.dart';
import 'toast.dart';

/// Ödüllü reklam teklifi. [label] reklam düğmesinin yazısıdır; [skip] verilirse
/// reklamsız seçenek de çıkar. Dönüş: true reklam, false [skip], null vazgeçildi.
Future<bool?> offerAd(
  BuildContext context, {
  required String title,
  required String text,
  required String label,
  String? skip,
  bool dismissible = true,
}) => showDialog<bool>(
  context: context,
  barrierDismissible: dismissible,
  builder: (c) => PixelAlertDialog(
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(text, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.35)),
        const SizedBox(height: 16),
        AdButton(label: label, onTap: () => Navigator.pop(c, true)),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () => skip == null ? Navigator.pop(c) : Navigator.pop(c, false),
          child: FittedBox(child: Text(skip ?? L('Vazgeç'))),
        ),
      ],
    ),
  ),
);

/// Altın renkli, oynat işaretli "reklam izle" düğmesi. Pro'da işaret çıkmaz.
class AdButton extends StatelessWidget {
  const AdButton({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(50),
      backgroundColor: EmuColors.gold,
      foregroundColor: const Color(0xFF2A1C00),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    onPressed: onTap,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!Wallet.instance.pro) ...[const Icon(Icons.play_circle_fill, size: 22), const SizedBox(width: 7)],
          Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
        ],
      ),
    ),
  );
}

/// Reklam gelmediğinde gösterilen kısa mesaj.
void showNoAd(BuildContext context) =>
    showEmuSnack(context, L('Reklam şu an hazır değil. Biraz sonra tekrar dene.'), error: true);

/// Elmas yetmedi: eksik, bugünkü reklamlarla tamamlanabiliyorsa reklam
/// önerir; değilse yalnızca uyarı gösterir.
Future<void> showGemShort(BuildContext context, int need) async {
  final w = Wallet.instance;
  final missing = need - w.gems;
  final left = Ads.instance.left(AdSlot.gems);
  if (w.pro || missing <= 0 || missing > left * AdConfig.gemAdReward) {
    showEmuSnack(context, Lf('Yeterli elmasın yok ({0}/{1}).', {'0': w.gems, '1': need}), error: true);
    return;
  }
  final ok = await offerAd(
    context,
    title: Lf('{0} ELMAS EKSİK', {'0': missing}),
    text: Lf('Kısa bir reklam izle, {0} elmas kazan. Bugün {1} hakkın var.', {'0': AdConfig.gemAdReward, '1': left}),
    label: Lf('REKLAM İZLE, +{0} ELMAS KAP', {'0': AdConfig.gemAdReward}),
  );
  if (ok != true) return;
  final got = await Ads.instance.watchFor(AdSlot.gems, () => w.addGems(AdConfig.gemAdReward));
  if (!context.mounted) return;
  if (!got) return showNoAd(context);
  await showRewardBurst(context, sprite: 'gem', text: '+${AdConfig.gemAdReward}', title: L('REKLAM ÖDÜLÜ!'));
  if (!context.mounted) return;
  if (w.gems >= need) {
    showEmuSnack(context, L('Elmasın tamam, şimdi alabilirsin!'));
  } else {
    await showGemShort(context, need);
  }
}

/// Deneme karakteri maçtan sonra: beğendiyse elmasla (ya da Pro ile) alır.
class TrialBuyCard extends StatelessWidget {
  const TrialBuyCard({super.key, required this.onPro});
  final VoidCallback onPro;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Wallet.instance,
    builder: (context, _) {
      final w = Wallet.instance;
      final c = characterById(w.trialCharacter ?? '');
      if (c == null || w.owns(c.id)) return const SizedBox.shrink();
      final price = Wallet.shopGemPrice(c);
      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0x33000000),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: EmuColors.gold.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                Lf('{0} karakterini beğendin mi? Hep senin olsun!', {'0': c.name}),
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 10),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 44),
                backgroundColor: EmuColors.gold,
                foregroundColor: const Color(0xFF2A1C00),
              ),
              onPressed: () {
                if (c.pack.pro) return onPro();
                if (!w.buyWithGems(c)) {
                  showGemShort(context, price);
                  return;
                }
                w.selected = c.id;
                showRewardBurst(context, sprite: 'star', text: c.name, title: L('ARTIK SENİN!'));
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!c.pack.pro) ...[const Sprite('gem', size: 16, cells: 16, shadow: false), const SizedBox(width: 4)],
                  Text(c.pack.pro ? L('Pro ile aç') : '$price', style: const TextStyle(fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
