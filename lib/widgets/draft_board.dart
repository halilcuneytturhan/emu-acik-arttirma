import '../app/fonts.dart';
import 'dart:math';
import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import '../core/models.dart';
import 'auction_board.dart' show coins;
import 'auction_widgets.dart' show LotArt;
import 'salon.dart' show YaldizCerceve;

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
    TextStyle base(Paint? fg, Color? c) => TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
      fontSize: size,
      fontWeight: FontWeight.w900,
      height: 1.15,
      letterSpacing: 0.2,
      foreground: fg,
      color: c,
    );
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.black;
    final label = Stack(
      children: [
        Text(text, maxLines: 1, softWrap: false, overflow: TextOverflow.fade, textAlign: align, style: base(strokePaint, null)),
        Text(text, maxLines: 1, softWrap: false, overflow: TextOverflow.fade, textAlign: align, style: base(null, color)),
      ],
    );
    if (!underline) return label;
    // Altı çizgi yazıdan ayrı, ince ve araya boşluk bırakarak çizilir.
    return IntrinsicWidth(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          label,
          SizedBox(height: size * 0.14),
          Container(
            height: max(1.5, size * 0.07),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
          ),
        ],
      ),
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
                    ? OutlinedText(L('PAS'), size: 15 * s, color: const Color(0xFFFF8A8A), stroke: 3)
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
                                PriceTag(prices[k]!, size: 12 * s),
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
    this.showWho = false,
    this.framed = false,
  });

  /// Adın altında kim/ne olduğu (kısa açıklama; gizemli modda ipucu).
  final bool showWho;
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
            YaldizCerceve(
              kalinlik: framed ? 18 : 11,
              child: Container(
                key: artKey,
                width: width,
                height: artHeight ?? width * 0.62,
                decoration: const BoxDecoration(
                  color: Color(0xFF2A2A2A),
                  boxShadow: [BoxShadow(color: Color(0x99000000), blurRadius: 18, offset: Offset(0, 8))],
                ),
                padding: EdgeInsets.all(framed ? 11 : 6),
                child: LotArt(item: item, category: category, mystery: mystery, hint: hint, radius: 0),
              ),
            ),
            if (showName) ...[
              SizedBox(height: showWho ? 4 : 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: OutlinedText(name, size: showWho ? 22 : 26, align: TextAlign.center),
              ),
            ],
            if (showWho)
              Text(
                mystery ? (hint ?? '') : (item?.description ?? ''),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFFE9C46A)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Tablo modu: müzayede tabelası gibi ceviz kutular. Üstte oyuncu adı ve
/// büyük bütçe kutusu, altında beş satır kutusu; alınan seçenek kutuya yazılır.
class TableColumn extends StatelessWidget {
  const TableColumn({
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
    required this.width,
    required this.height,
    this.alignRight = false,
    this.onTap,
  });

  final String name;
  final Color color;
  final int budget;
  final int offer;
  final List<String?> slots;
  final List<int?> prices;
  final bool active, passed;
  final Key Function(int) slotKey;
  final double width, height;
  final bool alignRight;
  final VoidCallback? onTap;

  static const _line = Color(0xFFD8B65C);

  @override
  Widget build(BuildContext context) {
    final headH = (height * 0.15).clamp(22.0, 56.0);
    final infoH = (height * 0.075).clamp(10.0, 26.0);
    final gap = (height * 0.022).clamp(2.0, 9.0);
    // Kalabalık masada ayrılan yükseklikten taşmasın (ortadaki ürüne binmesin).
    final rowH = ((height - headH - infoH - gap * 6 - 5) / 5).clamp(14.0, 62.0);
    final fs = (rowH * 0.42).clamp(9.0, 24.0);
    BoxDecoration deco({Color? edge, double w = 1}) => BoxDecoration(
      // Ceviz tabela, ince pirinç kenar.
      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4A2A18), Color(0xFF2A160C)]),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: edge ?? _line.withValues(alpha: 0.55), width: w),
      boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 3))],
    );
    Widget txt(String s, double size, {Color c = Colors.white}) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        s,
        maxLines: 1,
        style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: size, fontWeight: FontWeight.w900, color: c, height: 1.1, letterSpacing: 0.2),
      ),
    );
    final nameBox = Expanded(
      child: Container(
        height: headH,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: deco(edge: active ? color : null, w: active ? 2.4 : 1),
        alignment: Alignment.center,
        child: txt(name, headH * 0.5),
      ),
    );
    final budgetBox = Container(
      width: headH * 0.95,
      height: headH,
      decoration: deco(),
      alignment: Alignment.center,
      child: txt('$budget', headH * 0.58),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 220),
        opacity: passed ? 0.55 : 1,
        child: SizedBox(
          width: width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: alignRight
                    ? [budgetBox, SizedBox(width: gap), nameBox]
                    : [nameBox, SizedBox(width: gap), budgetBox],
              ),
              // Oyuncu rengi şeridi: kimin sütunu olduğu tek bakışta belli.
              Container(height: 3, margin: const EdgeInsets.only(top: 2), color: color.withValues(alpha: active ? 1 : 0.6)),
              SizedBox(
                height: infoH,
                child: Align(
                  alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
                  child: passed
                      ? txt('PAS', infoH * 0.62, c: const Color(0xFFFF8A8A))
                      : offer > 0
                          ? txt(Lf('Teklif: {0}', {'0': coins(offer)}), infoH * 0.62, c: const Color(0xFFFFE066))
                          : const SizedBox.shrink(),
                ),
              ),
              for (var k = 0; k < slots.length; k++)
                Padding(
                  padding: EdgeInsets.only(top: k == 0 ? 0 : gap),
                  child: KeyedSubtree(
                    key: slotKey(k),
                    child: Container(
                      height: rowH,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: deco(),
                      alignment: Alignment.center,
                      child: slots[k] == null
                          ? const SizedBox.shrink()
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Uzun adlar satırlara iner ama kelime ortasından bölünmez.
                                Flexible(child: _SlotName(slots[k]!, fs: slots[k]!.length > 14 ? fs * 0.8 : fs, maxWidth: width - 40)),
                                if (prices[k] != null) ...[
                                  const SizedBox(width: 5),
                                  PriceTag(prices[k]!, size: fs * 0.55),
                                ],
                              ],
                            ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tablo satırındaki ad: kelimeler bölünmeden en fazla üç satıra iner; en uzun
/// kelime sığmıyorsa yazı bütün olarak küçülür.
class _SlotName extends StatelessWidget {
  const _SlotName(this.text, {required this.fs, required this.maxWidth});
  final String text;
  final double fs, maxWidth;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: fs, fontWeight: FontWeight.w900, color: Colors.white, height: 1.05);
    var longest = 0.0;
    for (final w in text.split(' ')) {
      final tp = TextPainter(text: TextSpan(text: w, style: style), textDirection: TextDirection.ltr, textScaler: MediaQuery.textScalerOf(context))..layout();
      if (tp.width > longest) longest = tp.width;
      tp.dispose();
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: (maxWidth > longest ? maxWidth : longest) + 1),
        child: Text(text, maxLines: 3, textAlign: TextAlign.center, style: style),
      ),
    );
  }
}

/// Alınan seçeneğin ödenen fiyatı: küçük altın etiket (ör. "€3", "3 EMU").
class PriceTag extends StatelessWidget {
  const PriceTag(this.price, {super.key, this.size = 12});
  final int price;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: size * 0.45, vertical: size * 0.12),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size),
      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD86B), Color(0xFFD99A1E)]),
      border: Border.all(color: const Color(0xFFFFF4C8), width: 0.8),
    ),
    child: Text(
      coins(price),
      maxLines: 1,
      style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: size, height: 1.1, fontWeight: FontWeight.w900, color: const Color(0xFF2A1E08), fontFeatures: const [FontFeature.tabularFigures()]),
    ),
  );
}
