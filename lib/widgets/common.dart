import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import 'salon.dart';

import '../core/currency.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../core/models.dart';
import '../game/session.dart';
import 'pearl.dart';
import 'sprites.dart';

/// Onaylı Emu Açık Artırma logosu (orijinal görselin piksel ikon
/// paketiyle çizilmiş hali; tasarım birebir aynı, oranı korunur: kare).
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
      semanticLabel: L('Emu Açık Artırma'),
    ),
  );
}

/// Yatay logo: rozet + logodaki birleşik "Açık Artırma" yazısı (başlıklar için).
/// Yazı, logonun kendi yazı katmanından kesilmiştir: harfler logodaki gibi bitişik.
class EmuWordmark extends StatelessWidget {
  const EmuWordmark({super.key, this.height = 22});
  final double height;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      EmuLogo(size: height * 1.35),
      SizedBox(width: height * 0.35),
      Image.asset(
        'assets/branding/logo_word.png',
        height: height * 0.95,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.none,
        semanticLabel: L('Açık Artırma'),
      ),
    ],
  );
}

/// İnce dokulu yüzey: tema geçişi + üstten yumuşak ışık + çok hafif
/// çapraz doku (EmuAstro yüzeylerindeki sheen yaklaşımı). Metni kirletmez;
/// RepaintBoundary ile bir kez çizilir.
class TexturedSurface extends StatelessWidget {
  const TexturedSurface({super.key, required this.theme, required this.child, this.radius = 0, this.perde = true});

  /// Zemine kadife perde dokusu konsun mu (yalnız köşesiz, tam sayfa zeminlerde).
  final bool perde;
  final GroupTheme theme;
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(gradient: theme.gradient, borderRadius: BorderRadius.circular(radius)),
    child: Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(child: CustomPaint(painter: _SheenPainter(theme.accent))),
        ),
        // Tam sayfalarda kadife perde, kartlarda ince gren.
        Positioned.fill(child: radius == 0 && perde ? RepaintBoundary(child: PerdeOverlay(isik: theme.accent)) : const GrainOverlay(opacity: 0.8)),
        child,
      ],
    ),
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
        ).createShader(r),
    );
    // Altta hafif koyulaşma: içerik zemine oturur.
    canvas.drawRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0x33000000)],
        ).createShader(r),
    );
  }

  @override
  bool shouldRepaint(covariant _SheenPainter o) => o.accent != accent;
}

/// Kategori kapağı: fotoğraf ana öğe; altta başlığı okutan kontrollü
/// koyulaştırma; arkada ince deste katmanları. Fotoğraf yoksa grubun
/// temasında sade yüzey (yükleme hatası gizlenmez, debug'da raporlanır).
class CategoryCover extends StatelessWidget {
  const CategoryCover({super.key, required this.category, required this.theme, this.onTap, this.titleSize = 16});
  final Category category;
  final GroupTheme theme;
  final VoidCallback? onTap;
  final double titleSize;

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
        child: Stack(
          clipBehavior: Clip.none,
          children: [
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
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (cover != null)
                          Image.asset(
                            cover.asset,
                            fit: BoxFit.cover,
                            cacheWidth: 480,
                            gaplessPlayback: true,
                            errorBuilder: (_, e, __) {
                              debugPrint('Kapak yüklenemedi: ${cover.asset} ($e)');
                              return _CoverFallback(category: category);
                            },
                          )
                        else
                          _CoverFallback(category: category),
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
                          left: titleSize < 16 ? 6 : 11,
                          right: titleSize < 16 ? 6 : 11,
                          bottom: titleSize < 16 ? 6 : 10,
                          child: Text(
                            category.coverTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: titleSize,
                              height: 1.12,
                              fontWeight: FontWeight.w800,
                              shadows: const [Shadow(blurRadius: 6, color: Color(0x99000000))],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kapak fotoğrafı yoksa: grubun renginde sedef yüzey ve kategorinin
/// arena türüne göre EmuAstro tarzı büyük ikon.
class _CoverFallback extends StatelessWidget {
  const _CoverFallback({required this.category});
  final Category category;

  @override
  Widget build(BuildContext context) {
    final pals = Pal.forPalette(GroupTheme.paletteKey(category.group));
    final pal = pals[category.id.hashCode.abs() % pals.length];
    return LayoutBuilder(
      builder: (context, c) {
        final icon = (c.maxWidth * 0.5).clamp(40.0, 96.0);
        return Stack(
          fit: StackFit.expand,
          children: [
            Pearl(pal: pal, radius: 0, shadowAlpha: 0, sheenAt: const Alignment(-0.2, -0.5)),
            Align(
              alignment: const Alignment(0, -0.35),
              child: Sprite(spriteForCategory(category.id, category.arena), size: icon, cells: 24),
            ),
          ],
        );
      },
    );
  }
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

  /// EmuAstro tarzı ikon türü (bkz. `sprites.dart`).
  final String icon;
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
            width: selected ? 1.4 : 1,
          ),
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
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 46,
                    child: Pearl(
                      pal: selected ? Pal.redBand : Pal.onyx,
                      radius: 14,
                      shadowAlpha: selected ? 0.45 : 0.2,
                      shadowBlur: 10,
                      shadowY: 4,
                      child: Center(child: Sprite(icon, size: 32, cells: 20, shadow: false)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: fg),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: fg.withValues(alpha: 0.72), fontSize: 12.5, height: 1.25),
                        ),
                      ],
                    ),
                  ),
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 150),
                    opacity: selected ? 1 : 0,
                    child: const Sprite('check', size: 24, cells: 16, shadow: false),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Küçük, eşit genişlikli seçenek düğmeleri (1/2/3, Kolay/Normal/Zor...).
class PillChoice<T> extends StatelessWidget {
  const PillChoice({
    super.key,
    required this.values,
    required this.labelOf,
    required this.selected,
    required this.onChanged,
  });
  final List<T> values;
  final String Function(T) labelOf;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: const Color(0x26000000), borderRadius: BorderRadius.circular(14)),
    child: Row(
      children: [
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
                  // Dar ekranda sözcük bölünmesin, küçülsün.
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        labelOf(v),
                        maxLines: 1,
                        style: TextStyle(
                          fontWeight: v == selected ? FontWeight.w800 : FontWeight.w600,
                          color: v == selected ? EmuColors.ink : const Color(0xFFBDB8C6),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Bölüm etiketi: küçük, aralıklı büyük harf.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(color: EmuColors.bordoSheen, fontSize: 12, letterSpacing: 1.3, fontWeight: FontWeight.w800),
    ),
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
      child: Text(
        initial,
        style: TextStyle(color: EmuColors.onColor(color), fontWeight: FontWeight.w900, fontSize: size * 0.45),
      ),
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
    final n = playerCount * 5;
    final c = Currency.instance.amount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RulesHeading(L('Başlangıç')),
        _RuleStep(
          1,
          Icons.account_balance_wallet_rounded,
          Lf('Herkes {0} ile başlar', {'0': c(20)}),
          Lf('Her oyuncu 5 seçim yapar; toplam {0} seçenek sırayla satışa çıkar.', {'0': n}),
        ),
        _RuleStep(
          2,
          Icons.casino_rounded,
          L('İlk açan rastgele seçilir'),
          Lf('Sonra sıra döner. Açan oyuncu pas geçemez, en az {0} vermek zorundadır.', {'0': c(1)}),
        ),
        SizedBox(height: 10),
        _RulesHeading(L('Teklif verme')),
        _RuleStep(
          3,
          Icons.add_circle_rounded,
          L('Sıran gelince artıya dokun'),
          Lf('Her dokunuş en yüksek teklifi +{0} artırır. 3 saniye dokunmazsan teklifin kesinleşir.', {'0': c(1)}),
        ),
        _RuleStep(
          4,
          Icons.timer_rounded,
          L('Süre dolarsa pas sayılırsın'),
          L('Pas yalnızca o seçenek için geçerlidir; sonraki seçenekte yine teklif verebilirsin.'),
        ),
        _RuleStep(
          5,
          Icons.payments_rounded,
          L('Yalnızca kazanan öder'),
          L('Diğerlerinin parası geri döner. Kimse teklif vermezse seçenek satılmaz.'),
        ),
        _RuleStep(
          6,
          Icons.savings_rounded,
          L('Boş yerlerin için para ayır'),
          Lf('Her boş yer için en az {0} kalmalı. Örnek: {1} ve 5 boş yerin varsa en fazla 16 verebilirsin.', {'0': c(1), '1': c(20)}),
        ),
        const SizedBox(height: 10),
        _RulesHeading(L('Sonuç')),
        _RuleStep(
          7,
          Icons.swap_horiz_rounded,
          L('Kadronu diz'),
          L('Kendi bölgene dokun, seçimi basılı tutup sürükle. Futbolda oyuncuyu kendi mevkisine koymak puan kazandırır.'),
        ),
        _RuleStep(
          8,
          Icons.emoji_events_rounded,
          L('En güçlü kadro kazanır'),
          L('Herkes 5 seçimini tamamlayınca kadrolar kategorinin ölçütlerine göre puanlanır.'),
        ),
      ],
    );
  }
}

class _RulesHeading extends StatelessWidget {
  const _RulesHeading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8, top: 2),
    child: Text(
      text.toUpperCase(),
      style: const TextStyle(color: EmuColors.gold, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.4),
    ),
  );
}

class _RuleStep extends StatelessWidget {
  const _RuleStep(this.no, this.icon, this.title, this.text);
  final int no;
  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
    decoration: BoxDecoration(
      color: const Color(0x14FFFFFF),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0x1AFFFFFF)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: EmuColors.gold.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(10),
          ),
          child: PixelIcon(icon, size: 20, color: EmuColors.gold),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$no. $title', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, height: 1.2)),
              const SizedBox(height: 3),
              Text(text, style: const TextStyle(color: Color(0xCCF2F0F7), fontSize: 13.5, height: 1.35)),
            ],
          ),
        ),
      ],
    ),
  );
}
