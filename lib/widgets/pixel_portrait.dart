import 'package:flutter/material.dart';

import '../app/fonts.dart';
import '../core/models.dart';
import '../match/tournament_screen.dart' show PixelFramePainter;

/// Kart görselinin iri pikselli, çerçeveli küçük portresi.
class PixelPortrait extends StatelessWidget {
  const PixelPortrait({
    super.key,
    required this.item,
    required this.size,
    required this.edge,
    this.u = 4,
  });
  final Item item;
  final double size, u;
  final Color edge;

  @override
  Widget build(BuildContext context) {
    final asset = item.image?.asset;
    final inner = asset == null
        ? Container(
            color: edge.withValues(alpha: 0.35),
            alignment: Alignment.center,
            child: Text(
              item.name.characters.first.toUpperCase(),
              style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: size * 0.4, fontWeight: FontWeight.w900),
            ),
          )
        : Image.asset(
            asset,
            fit: BoxFit.cover,
            cacheWidth: 28,
            filterQuality: FilterQuality.none,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => Container(color: edge.withValues(alpha: 0.35)),
          );
    return CustomPaint(
      painter: PixelFramePainter(edge: edge, u: u),
      child: SizedBox(
        width: size,
        height: size,
        child: Padding(
          padding: EdgeInsets.all(u * 1.5),
          child: ClipRect(child: inner),
        ),
      ),
    );
  }
}
