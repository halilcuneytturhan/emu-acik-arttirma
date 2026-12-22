import 'package:flutter/material.dart';

import '../app/fonts.dart';
import '../core/models.dart';
import '../match/ratings.dart';

/// Reytingin rengi: 90+ altın, 85+ yeşil, 78+ mavi, altı gri.
Color ratingColor(int v) => v >= 90
    ? const Color(0xFFE6B53A)
    : v >= 85
    ? const Color(0xFF3FBF6B)
    : v >= 78
    ? const Color(0xFF4FA3E0)
    : const Color(0xFFA7A9B2);

/// Sporcunun genel reytingi (sporcu değilse boş).
class RatingBadge extends StatelessWidget {
  const RatingBadge(this.item, {super.key, this.size = 12});
  final Item? item;
  final double size;

  @override
  Widget build(BuildContext context) {
    final r = Rating.of(item);
    if (r == null) return const SizedBox.shrink();
    return Container(
      padding: EdgeInsets.symmetric(horizontal: size * 0.4, vertical: size * 0.08),
      decoration: BoxDecoration(color: ratingColor(r.overall), borderRadius: BorderRadius.circular(size * 0.4)),
      child: Text(
        '${r.overall}',
        style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: size, fontWeight: FontWeight.w900, color: const Color(0xFF15110A)),
      ),
    );
  }
}

/// Tek satır: genel reyting, üç özellik ve dönem ('2026-27' ya da 'Zirve dönemi').
class RatingLine extends StatelessWidget {
  const RatingLine(this.item, {super.key, this.color = const Color(0xCCFFFFFF)});
  final Item? item;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final r = Rating.of(item);
    if (r == null) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        RatingBadge(item),
        const SizedBox(width: 6),
        Text(
          '${r.line}${r.season ? '  (${r.seasonLabel})' : ''}',
          style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 11, fontWeight: FontWeight.w800, color: color),
        ),
      ],
    );
  }
}
