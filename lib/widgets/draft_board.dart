import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import '../core/models.dart';
import 'auction_board.dart' show coins;
import 'auction_widgets.dart' show LotArt;

/// Liste modu: video altyazısı gibi kalın, kenarı siyah yazılar. Her
/// oyuncunun adı (altı çizili), bütçesi ve beş çizgili satırı vardır; satılan
/// ürün sıradaki çizginin yerine yazılır.

/// Siyah kenarlı kalın yazı (altyazı tarzı).
class OutlinedText extends StatelessWidget {
  const OutlinedText(
    this.text, {
    super.key,
    required this.size,
    this.color = Colors.white,
    this.stroke = 4,
    this.underline = false,
    this.align = TextAlign.left,
  });
  final String text;
  final double size;
  final Color color;
  final double stroke;
  final bool underline;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    TextStyle base(Paint? fg, Color? c) => TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w900,
      height: 1.15,
      letterSpacing: 0.2,
      foreground: fg,
      color: c,
      decoration: underline ? TextDecoration.underline : null,
      decorationThickness: underline ? 2.6 : null,
      decorationColor: underline ? (fg == null ? color : Colors.black) : null,
    );
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.black;
    return Stack(
      children: [
        Text(text, maxLines: 1, softWrap: false, overflow: TextOverflow.fade, textAlign: align, style: base(strokePaint, null)),
        Text(text, maxLines: 1, softWrap: false, overflow: TextOverflow.fade, textAlign: align, style: base(null, color)),
      ],
    );
  }
}

/// Bir oyuncunun listesi: ad, bütçe, (varsa) teklif ve 5 satır.
class DraftColumn extends StatelessWidget {
  const DraftColumn({
    super.key,
    required this.name,
    required this.color,
    required this.budget,
    required this.offer,
    required this.slots,
    required this.prices,
    required this.active,
    required this.passed,
    required this.slotKey,
    this.alignRight = false,
    this.scale = 1,
    this.onTap,
  });

  final String name;
  final Color color;
  final int budget;
  final int offer;

  /// Satır başına ürün adı (boşsa çizgi).
  final List<String?> slots;
  final List<int?> prices;
  final bool active, passed;
  final Key Function(int) slotKey;
  final bool alignRight;
  final double scale;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cross = alignRight ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final s = scale;
    Widget fit(Widget w) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
      child: w,
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 220),
        opacity: passed ? 0.55 : 1,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: cross,
          children: [
            fit(
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (active && !alignRight) _turnMark(s),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 6 * s, vertical: 1),
                    decoration: BoxDecoration(
                      color: active ? Colors.white.withValues(alpha: 0.14) : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: OutlinedText(name, size: 26 * s, underline: true, color: Color.lerp(color, Colors.white, 0.12)!),
                  ),
                  if (active && alignRight) _turnMark(s),
                ],
              ),
            ),
            SizedBox(height: 6 * s),
            fit(OutlinedText(Lf('Bütçe: {0}', {'0': coins(budget)}), size: 21 * s, color: const Color(0xFF3CFF3C))),
            SizedBox(
              height: 22 * s,
              child: fit(
                passed
                    ? OutlinedText('PAS', size: 15 * s, color: const Color(0xFFFF8A8A), stroke: 3)
                    : offer > 0
                        ? OutlinedText(Lf('Teklif: {0}', {'0': coins(offer)}), size: 15 * s, color: const Color(0xFFFFE066), stroke: 3)
                        : const SizedBox.shrink(),
              ),
            ),
            for (var k = 0; k < slots.length; k++)
              KeyedSubtree(
                key: slotKey(k),
                child: SizedBox(
                  height: 30 * s,
                  child: fit(
                    slots[k] == null
                        ? OutlinedText('-------', size: 22 * s, stroke: 3.4)
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              OutlinedText(slots[k]!, size: 19 * s, stroke: 3.4),
                              if (prices[k] != null) ...[
                                SizedBox(width: 5 * s),
                                OutlinedText('${prices[k]}', size: 14 * s, color: const Color(0xFF3CFF3C), stroke: 3),
                              ],
                            ],
                          ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _turnMark(double s) => Padding(
    padding: EdgeInsets.symmetric(horizontal: 4 * s),
    child: OutlinedText(alignRight ? '◀' : '▶', size: 16 * s, color: color, stroke: 3),
  );
}

/// Ortadaki ürün: resim ve altında adı.
class DraftLot extends StatelessWidget {
  const DraftLot({
    super.key,
    required this.item,
    required this.category,
    required this.mystery,
    required this.width,
    this.artKey,
    this.hint,
    this.onTap,
    this.artHeight,
    this.showName = true,
    this.framed = false,
  });
  final double? artHeight;
  final bool showName;
  final bool framed;
  final Item? item;
  final Category category;
  final bool mystery;
  final double width;
  final Key? artKey;
  final String? hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final name = mystery ? L('Gizemli ürün') : (item?.name ?? '');
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              key: artKey,
              width: width,
              height: artHeight ?? width * 0.62,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(framed ? 16 : 10),
                color: const Color(0xFF2A2A2A),
                border: framed ? Border.all(color: const Color(0xFFE9C46A), width: 2) : null,
                boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 18, offset: Offset(0, 8))],
              ),
              clipBehavior: Clip.antiAlias,
              child: LotArt(item: item, category: category, mystery: mystery, hint: hint, radius: framed ? 14 : 10),
            ),
            if (showName) ...[
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: OutlinedText(name, size: 26, align: TextAlign.center),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
