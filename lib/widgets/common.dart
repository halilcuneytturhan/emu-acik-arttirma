import 'package:flutter/material.dart';

import '../app/config.dart';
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

/// İnce dokulu yüzey: tema geçişi + üstten yumuşak ışık + çok hafif
/// çapraz doku (EmuAstro yüzeylerindeki sheen yaklaşımı). Metni kirletmez;
/// RepaintBoundary ile bir kez çizilir.
class TexturedSurface extends StatelessWidget {
  const TexturedSurface({super.key, required this.theme, required this.child, this.radius = 0});
  final GroupTheme theme;
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(gradient: theme.gradient, borderRadius: BorderRadius.circular(radius)),
        child: Stack(children: [
          Positioned.fill(
            child: RepaintBoundary(child: CustomPaint(painter: _SheenPainter(theme.accent))),
          ),
          child,
        ]),
      );
}

class _SheenPainter extends CustomPainter {
  _SheenPainter(this.accent);
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.6, -1.1),
            radius: 1.2,
            colors: [accent.withValues(alpha: 0.16), accent.withValues(alpha: 0)],
          ).createShader(r));
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.018)
      ..strokeWidth = 1;
    for (double x = -size.height; x < size.width; x += 7) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(covariant _SheenPainter o) => o.accent != accent;
}

/// Kategori kapağı: fotoğraf ana öğe; altta başlığı okutan kontrollü
/// koyulaştırma; arkada ince deste katmanları. Fotoğraf yoksa grubun
/// temasında sade yüzey (yükleme hatası gizlenmez, debug'da raporlanır).
class CategoryCover extends StatelessWidget {
  const CategoryCover({super.key, required this.category, required this.theme, this.onTap});
  final Category category;
  final GroupTheme theme;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cover = category.cover;
    const r = 14.0;
    Widget layer(double inset, double dy, double a) => Positioned(
          left: inset,
          right: inset,
          top: dy,
          bottom: -dy,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Color.lerp(theme.bottom, Colors.white, 0.1)!.withValues(alpha: a),
              borderRadius: BorderRadius.circular(r),
            ),
          ),
        );
    return Semantics(
      button: true,
      label: '${category.title}. ${category.goal}',
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Stack(clipBehavior: Clip.none, children: [
          layer(8, 6, 0.55),
          layer(4, 3, 0.85),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(r),
                boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 10, offset: Offset(0, 5))],
              ),
              child: Material(
                color: theme.surface,
                borderRadius: BorderRadius.circular(r),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  child: Stack(fit: StackFit.expand, children: [
                    if (cover != null)
                      Image.asset(cover.asset,
                          fit: BoxFit.cover,
                          cacheWidth: 480,
                          gaplessPlayback: true,
                          errorBuilder: (_, e, __) {
                            debugPrint('Kapak yüklenemedi: ${cover.asset} ($e)');
                            return _CoverFallback(theme: theme);
                          })
                    else
                      _CoverFallback(theme: theme),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x00000000), Color(0x00000000), Color(0xCC000000)],
                          stops: [0, 0.5, 1],
                        ),
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(r),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
                      ),
                    ),
                    Positioned(
                      left: 11,
                      right: 11,
                      bottom: 10,
                      child: Text(
                        category.coverTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'InterTight',
                          color: Colors.white,
                          fontSize: 16,
                          height: 1.12,
                          fontWeight: FontWeight.w800,
                          shadows: [Shadow(blurRadius: 6, color: Color(0x99000000))],
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback({required this.theme});
  final GroupTheme theme;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(theme.top, Colors.white, 0.12)!, theme.bottom],
          ),
        ),
      );
}

/// Kurulum ekranındaki seçim satırı: ikon, başlık, tek satır açıklama ve
/// seçiliyken küçük onay işareti. Standart segmented control yerine.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? EmuColors.ink : const Color(0xFFD9D5E0);
    return Semantics(
      selected: selected,
      button: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: selected ? const Color(0x33FFFFFF) : const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: selected ? EmuColors.bordoSheen.withValues(alpha: 0.9) : const Color(0x1FFFFFFF),
              width: selected ? 1.4 : 1),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              AppSettings.instance.tap();
              onTap();
            },
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: compact ? 12 : 14),
              child: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: selected ? EmuColors.bordoLight : const Color(0x1AFFFFFF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 22, color: selected ? EmuColors.goldSheen : fg),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: fg)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: fg.withValues(alpha: 0.72), fontSize: 12.5, height: 1.25)),
                  ]),
                ),
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 150),
                  opacity: selected ? 1 : 0,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: const BoxDecoration(color: EmuColors.gold, shape: BoxShape.circle),
                    child: const Icon(Icons.check_rounded, size: 15, color: EmuColors.bordoDark),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Küçük, eşit genişlikli seçenek düğmeleri (1/2/3, Kolay/Normal/Zor...).
class PillChoice<T> extends StatelessWidget {
  const PillChoice({super.key, required this.values, required this.labelOf, required this.selected, required this.onChanged});
  final List<T> values;
  final String Function(T) labelOf;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: const Color(0x26000000), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          for (final v in values)
            Expanded(
              child: Semantics(
                selected: v == selected,
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    AppSettings.instance.tap();
                    onChanged(v);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: v == selected ? const Color(0x38FFFFFF) : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(labelOf(v),
                        style: TextStyle(
                            fontWeight: v == selected ? FontWeight.w800 : FontWeight.w600,
                            color: v == selected ? EmuColors.ink : const Color(0xFFBDB8C6))),
                  ),
                ),
              ),
            ),
        ]),
      );
}

/// Bölüm etiketi: küçük, aralıklı büyük harf.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text.toUpperCase(),
            style: const TextStyle(
                color: EmuColors.bordoSheen, fontSize: 12, letterSpacing: 1.3, fontWeight: FontWeight.w800)),
      );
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
          style: TextStyle(color: EmuColors.onColor(color), fontWeight: FontWeight.w900, fontSize: size * 0.45)),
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
      Text('• Herkes 20 EMU ile başlar ve 5 seçim yapar ($n seçenek satışa çıkar).', style: st),
      const Text('• İlk açan oyuncu rastgele seçilir, sonra sırayla döner. Açan oyuncu 1 EMU ile açar ya da pas geçer.', style: st),
      const Text('• Sıran gelince artıya dokun: her dokunuş 1 EMU. 3 saniye dokunmazsan teklifin kesinleşir; en yüksek tekliften fazla olmalı.', style: st),
      const Text('• Pas yalnızca o seçenek için geçerlidir. Yalnızca kazanan öder; diğerlerinin parası geri döner. Kimse teklif vermezse seçenek satılmaz.', style: st),
      const Text('• Kalan boş yerlerin için para ayırman gerekir. Örnek: 20 paran ve 5 boş yerin varsa en fazla 16 verebilirsin.', style: st),
      const Text('• Herkes 5 seçimini tamamlayınca kadrolar değerlendirilir.', style: st),
    ]);
  }
}
