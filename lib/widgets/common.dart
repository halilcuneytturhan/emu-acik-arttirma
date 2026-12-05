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

/// Ahşap masa zemini (videodaki masa görünümü). Tonlar EmuAstro amber
/// paletinin koyu ucundan türetilir; görsel dosya gerekmez.
class WoodBackground extends StatelessWidget {
  const WoodBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: const _WoodPainter(), child: child);
}

class _WoodPainter extends CustomPainter {
  const _WoodPainter();
  static const _planks = [Color(0xFF7A4322), Color(0xFF6E3B1D), Color(0xFF834A26), Color(0xFF733F1F)];

  @override
  void paint(Canvas canvas, Size size) {
    const plankW = 92.0;
    final grain = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    var i = 0;
    for (double x = 0; x < size.width; x += plankW, i++) {
      final r = Rect.fromLTWH(x, 0, plankW, size.height);
      canvas.drawRect(r, Paint()..color = _planks[i % _planks.length]);
      // Damarlar: hafif dalgalı dikey çizgiler (sabit tohum, titreme yok).
      for (var k = 0; k < 7; k++) {
        final gx = x + 8 + k * 12.0 + ((i * 7 + k * 3) % 5);
        grain.color = (k.isEven ? const Color(0xFF5A2E14) : const Color(0xFF94562E)).withValues(alpha: 0.35);
        final path = Path()..moveTo(gx, 0);
        for (double y = 0; y < size.height; y += 60) {
          final dx = ((i + k + y ~/ 60) % 3 - 1) * 2.5;
          path.quadraticBezierTo(gx + dx, y + 30, gx, y + 60);
        }
        canvas.drawPath(path, grain);
      }
      // Tahta aralığı.
      canvas.drawRect(Rect.fromLTWH(x, 0, 2, size.height), Paint()..color = const Color(0xFF3E200D));
    }
    // Kenarlarda yumuşak gölge.
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = const RadialGradient(
            radius: 1.1,
            colors: [Color(0x00000000), Color(0x66000000)],
          ).createShader(Offset.zero & size));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Grup başlık bandı: grubun EmuAstro paletiyle.
class GroupBand extends StatelessWidget {
  const GroupBand({super.key, required this.title, required this.pal, required this.count});
  final String title;
  final Pal pal;
  final int count;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          gradient: pal.gradient,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 4))],
        ),
        child: Row(children: [
          Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontFamily: 'InterTight', fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)),
          ),
          Text('$count deste', style: TextStyle(color: pal.sheen, fontWeight: FontWeight.w700)),
        ]),
      );
}

/// Kategori kapağı: deste görünümü (arkada iki kart katmanı). Lisanslı
/// fotoğraf varsa üstte gösterilir, yoksa grubun paletinde tipografik kapak.
class CategoryCover extends StatelessWidget {
  const CategoryCover({super.key, required this.category, this.onTap, this.index = 0});
  final Category category;
  final VoidCallback? onTap;
  final int index;

  @override
  Widget build(BuildContext context) {
    final pal = Pal.all[index % Pal.all.length];
    final cover = category.cover;
    const r = 14.0;
    Widget layer(double dy, Color c) => Positioned(
          left: 4,
          right: 4,
          top: dy,
          bottom: -dy,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(r),
              border: Border.all(color: const Color(0x33000000)),
            ),
          ),
        );
    return Semantics(
      button: true,
      label: '${category.title}. ${category.goal}',
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Stack(clipBehavior: Clip.none, children: [
          layer(8, const Color(0xFFD9D4CC)),
          layer(4, const Color(0xFFEDE9E3)),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(r),
                boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 12, offset: Offset(0, 6))],
              ),
              child: Material(
                color: pal.base,
                borderRadius: BorderRadius.circular(r),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  child: Stack(fit: StackFit.expand, children: [
                    DecoratedBox(decoration: BoxDecoration(gradient: pal.gradient)),
                    if (cover != null)
                      Image.asset(cover.asset,
                          fit: BoxFit.cover,
                          cacheWidth: 600,
                          gaplessPlayback: true,
                          errorBuilder: (_, __, ___) => const SizedBox()),
                    if (cover == null) _Pattern(pal: pal),
                    if (cover != null)
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xD9000000)],
                            stops: [0.45, 1],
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
                          fontFamily: 'InterTight',
                          color: Colors.white,
                          fontSize: 19,
                          height: 1.1,
                          fontWeight: FontWeight.w900,
                          shadows: [Shadow(blurRadius: 6, color: Colors.black45)],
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

/// Fotoğraf yokken kapağı boş bırakmayan sade desen (çapraz şeritler).
class _Pattern extends StatelessWidget {
  const _Pattern({required this.pal});
  final Pal pal;
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _StripePainter(pal.sheen.withValues(alpha: 0.12)));
}

class _StripePainter extends CustomPainter {
  _StripePainter(this.c);
  final Color c;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = c
      ..strokeWidth = 14;
    for (double x = -size.height; x < size.width; x += 40) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(covariant _StripePainter o) => o.c != c;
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
