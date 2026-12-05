import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/models.dart';
import '../game/session.dart';

/// Onaylı EMU Açık Artırma logosu (PDF'ten çıkarılan orijinal görsel;
/// yeniden çizilmez, oranı korunur: kare).
class EmuLogo extends StatelessWidget {
  const EmuLogo({super.key, this.size = 44});
  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.22),
        child: Image.asset(
          'assets/branding/logo_512.png',
          width: size,
          height: size,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          semanticLabel: 'EMU Açık Artırma',
        ),
      );
}

/// Kategori kapağı: lisanslı gerçek fotoğraf varsa o, yoksa dürüst metin
/// kapağı (emoji/rastgele ikon yok). Yükleme sırasında yerleşim zıplamaz:
/// sabit 3:4 oran.
class CategoryCover extends StatelessWidget {
  const CategoryCover({super.key, required this.category, this.onTap});
  final Category category;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cover = category.cover;
    return Semantics(
      button: true,
      label: '${category.title}. ${category.goal}',
      child: AspectRatio(
        aspectRatio: 3 / 4,
        child: Material(
          color: EmuColors.panel,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Stack(fit: StackFit.expand, children: [
              if (cover != null)
                Image.asset(
                  cover.asset,
                  fit: BoxFit.cover,
                  cacheWidth: 600,
                  gaplessPlayback: true,
                  errorBuilder: (_, __, ___) => _Fallback(category),
                )
              else
                _Fallback(category),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Color(0xE63A0710)],
                    stops: [0.38, 1],
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: Text(
                  category.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    shadows: [Shadow(blurRadius: 8, color: Colors.black54)],
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback(this.c);
  final Category c;

  @override
  Widget build(BuildContext context) {
    // Gruba göre EmuAstro bordo paleti içinde ton farkı.
    final hue = c.group.hashCode % 3;
    final grad = switch (hue) {
      0 => EmuColors.bordoGradient,
      1 => EmuColors.bandGradient,
      _ => const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [EmuColors.bordoLight, EmuColors.bandDark, EmuColors.page]),
    };
    return DecoratedBox(
      decoration: BoxDecoration(gradient: grad),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Align(
          alignment: Alignment.topLeft,
          child: Text(
            c.group.toUpperCase(),
            style: const TextStyle(
                color: EmuColors.bordoSheen, fontSize: 10, letterSpacing: 1.1, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

/// Oyuncu rozeti: renk + baş harf + isim (renk tek başına kimlik değildir).
class PlayerBadge extends StatelessWidget {
  const PlayerBadge({super.key, required this.seat, this.size = 28});
  final Seat seat;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = EmuColors.players[seat.color % EmuColors.players.length];
    final initial = seat.name.isEmpty ? '?' : seat.name.characters.first.toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Text(initial,
          style: TextStyle(color: EmuColors.bordoDark, fontWeight: FontWeight.w900, fontSize: size * 0.45)),
    );
  }
}

Color seatColor(Seat s) => EmuColors.players[s.color % EmuColors.players.length];

/// Kısa kural açıklaması (teknik formül yok).
class RulesSummary extends StatelessWidget {
  const RulesSummary({super.key, required this.playerCount});
  final int playerCount;

  @override
  Widget build(BuildContext context) {
    const st = TextStyle(color: EmuColors.ink, height: 1.4, fontSize: 14);
    final n = playerCount * 5;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('• Herkes 20 oyun parasıyla başlar ve tam 5 seçim yapar ($n seçenek satışa çıkar).', style: st),
      const Text('• Açık artırmayı sırayla biri açar; açan kişi adına otomatik 1 paralık başlangıç teklifi verilir.', style: st),
      const Text('• Sıran gelince artır ya da pas geç. Pas yalnızca o seçenek için geçerlidir.', style: st),
      const Text('• Kalan boş yerlerin için para ayırman gerekir. Örnek: 20 paran ve 5 boş yerin varsa en fazla 16 verebilirsin.', style: st),
      const Text('• Herkes 5 seçimini tamamlayınca kadrolar değerlendirilir.', style: st),
    ]);
  }
}
