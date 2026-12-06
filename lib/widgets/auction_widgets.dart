import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/models.dart';
import 'emu_coin.dart';
import 'sprites.dart';

/// Oyuncu alanı: solda kalan kullanılabilir EMU, ortada isim ve renk, sağda bu
/// açık artırmadaki toplam teklif; altında bütçeyi temsil eden bloklar.
class PlayerPanel extends StatelessWidget {
  const PlayerPanel({
    super.key,
    required this.name,
    required this.color,
    required this.available,
    required this.offer,
    required this.blocks,
    required this.picks,
    required this.active,
    required this.leading,
    required this.passed,
    this.items = const [],
    this.showPicks = true,
    this.onTap,
  });

  final String name;
  final Color color;

  /// Teklif düşülmüş anlık bütçe.
  final int available;

  /// Bu açık artırmadaki toplam teklif.
  final int offer;

  /// Açık artırma başındaki bütçe (blok sayısı).
  final int blocks;
  final int picks;
  final bool active;
  final bool leading;
  final bool passed;

  /// Bu oyuncunun satın aldığı ürünler (koleksiyon şeridi).
  final List<Item> items;

  /// Çok küçük ekranlarda koleksiyon şeridi gizlenir (alana dokununca açılır).
  final bool showPicks;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final numStyle = const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, height: 1);
    return Semantics(
      button: onTap != null,
      label:
          '$name, kullanılabilir $available EMU, teklif $offer EMU, $picks seçim'
          '${active ? ', sıra bu oyuncuda' : ''}${passed ? ', pas geçti' : ''}',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 260),
          opacity: passed ? 0.42 : 1,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOut,
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
            decoration: BoxDecoration(
              color: active ? Color.alphaBlend(color.withValues(alpha: 0.12), Emerald.cardHi) : Emerald.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: active ? color : (leading ? color.withValues(alpha: 0.45) : Emerald.line),
                width: active ? 1.8 : 1,
              ),
              boxShadow: [
                if (active) BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 16, spreadRadius: -2),
              ],
            ),
            child: ExcludeSemantics(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      EmuCoin(color: color, size: 13, label: false),
                      const SizedBox(width: 4),
                      _AnimatedNumber(
                        value: available,
                        style: numStyle.copyWith(color: Colors.white),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text.rich(
                                TextSpan(
                                  text: name,
                                  children: [
                                    if (!passed)
                                      TextSpan(
                                        text: ' $picks/5',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w500,
                                          color: Emerald.mute,
                                        ),
                                      ),
                                  ],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                  color: EmuColors.ink,
                                ),
                              ),
                            ),
                            if (passed)
                              Container(
                                margin: const EdgeInsets.only(left: 5),
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: Emerald.mute),
                                ),
                                child: const Text(
                                  'PAS',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.8,
                                    color: Emerald.mute,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      _AnimatedNumber(
                        value: offer,
                        style: numStyle.copyWith(color: offer > 0 ? color : Emerald.mute),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  BudgetBlocks(total: blocks, filled: offer, color: color),
                  if (showPicks) ...[
                    const SizedBox(height: 7),
                    PicksStrip(items: items, color: color),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnimatedNumber extends StatefulWidget {
  const _AnimatedNumber({required this.value, required this.style});
  final int value;
  final TextStyle style;

  @override
  State<_AnimatedNumber> createState() => _AnimatedNumberState();
}

class _AnimatedNumberState extends State<_AnimatedNumber> {
  // Değer hızla eski bir değere dönse bile anahtarlar tekrar etmesin.
  int _serial = 0;

  @override
  void didUpdateWidget(_AnimatedNumber old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _serial++;
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        transitionBuilder: (w, a) =>
            ScaleTransition(scale: Tween(begin: 0.6, end: 1.0).animate(a), child: FadeTransition(opacity: a, child: w)),
        child: Text('${widget.value}', key: ValueKey(_serial), style: widget.style),
      );
}

/// Oyuncunun koleksiyonu: 5 yuva; satın alınan ürün yuvasına pop
/// animasyonuyla yerleşir (görsel varsa görsel, yoksa baş harfler).
class PicksStrip extends StatelessWidget {
  const PicksStrip({super.key, required this.items, required this.color, this.slots = 5});
  final List<Item> items;
  final Color color;
  final int slots;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        const gap = 4.0;
        final w = ((c.maxWidth - gap * (slots - 1)) / slots).clamp(14.0, 40.0);
        const h = 22.0;
        return SizedBox(
          height: h,
          child: Row(children: [
            for (var i = 0; i < slots; i++) ...[
              if (i > 0) const SizedBox(width: gap),
              i < items.length
                  ? TweenAnimationBuilder<double>(
                      key: ValueKey(items[i].id),
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 520),
                      curve: Curves.elasticOut,
                      builder: (_, v, child) => Transform.scale(scale: 0.4 + 0.6 * v, child: child),
                      child: _PickChip(item: items[i], color: color, width: w, height: h),
                    )
                  : Container(
                      width: w,
                      height: h,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        color: const Color(0x14FFFFFF),
                        border: Border.all(color: const Color(0x1FFFFFFF)),
                      ),
                    ),
            ],
          ]),
        );
      });
}

class _PickChip extends StatelessWidget {
  const _PickChip({required this.item, required this.color, required this.width, required this.height});
  final Item item;
  final Color color;
  final double width, height;

  @override
  Widget build(BuildContext context) {
    final img = item.image?.asset;
    return Tooltip(
      message: item.name,
      child: Container(
        width: width,
        height: height,
        clipBehavior: Clip.antiAlias,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(color, Colors.white, 0.25)!, Color.lerp(color, Colors.black, 0.3)!],
          ),
          boxShadow: [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 6)],
        ),
        child: img != null
            ? Image.asset(img, fit: BoxFit.cover, width: width, height: height)
            : Text(LotArt.initialsOf(item.name),
                style: TextStyle(
                    fontWeight: FontWeight.w900, fontSize: 9.5, color: EmuColors.onColor(color))),
      ),
    );
  }
}

/// Bütçe blokları: her blok 1 EMU; teklif verildikçe soldan oyuncunun
/// renginde dolar.
class BudgetBlocks extends StatelessWidget {
  const BudgetBlocks({super.key, required this.total, required this.filled, required this.color});
  final int total;
  final int filled;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (total <= 0) return const SizedBox(height: 7);
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 2.0;
        final w = ((c.maxWidth - gap * (total - 1)) / total).clamp(2.0, 14.0);
        return SizedBox(
          height: 8,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              for (var i = 0; i < total; i++) ...[
                if (i > 0) const SizedBox(width: gap),
                TweenAnimationBuilder<double>(
                  tween: Tween(end: i < filled ? 1 : 0),
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  builder: (_, v, _) => Container(
                    width: w,
                    height: 6 + 2 * v.clamp(0.0, 1.0),
                    decoration: BoxDecoration(
                      color: Color.lerp(const Color(0x22FFFFFF), color, v.clamp(0.0, 1.0)),
                      borderRadius: BorderRadius.circular(2),
                      boxShadow: v > 0.5 ? [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 4)] : null,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Büyük yuvarlak artı butonu. Basma anında (parmak kalkmadan) tepki verir;
/// hızlı ve çoklu dokunuşlarda hiçbir dokunuş kaybolmaz.
class PlusButton extends StatefulWidget {
  const PlusButton({super.key, required this.color, required this.enabled, required this.onPress, this.size = 86});
  final Color color;
  final bool enabled;
  final VoidCallback onPress;
  final double size;

  @override
  State<PlusButton> createState() => _PlusButtonState();
}

class _PlusButtonState extends State<PlusButton> with TickerProviderStateMixin {
  late final AnimationController _press = AnimationController(vsync: this, duration: const Duration(milliseconds: 170));
  late final AnimationController _ring = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void dispose() {
    _press.dispose();
    _ring.dispose();
    super.dispose();
  }

  void _down(PointerDownEvent _) {
    if (!widget.enabled) return;
    widget.onPress();
    _press.forward(from: 0);
    _ring.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final c = widget.enabled ? widget.color : const Color(0xFF2B4A3E);
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: '1 EMU ekle',
      onTap: widget.enabled ? widget.onPress : null,
      child: Listener(
        onPointerDown: _down,
        behavior: HitTestBehavior.opaque,
        child: SizedBox.square(
          dimension: s * 1.35,
          child: AnimatedBuilder(
            animation: Listenable.merge([_press, _ring]),
            builder: (_, _) {
              // Hafif küçülüp büyüme.
              final p = _press.value;
              final scale = 1 - 0.1 * (p < 0.4 ? p / 0.4 : (1 - p) / 0.6);
              final r = _ring.value;
              return Stack(
                alignment: Alignment.center,
                children: [
                  if (r > 0 && r < 1)
                    Container(
                      width: s * (1 + 0.32 * r),
                      height: s * (1 + 0.32 * r),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: c.withValues(alpha: 0.6 * (1 - r)), width: 3),
                      ),
                    ),
                  Transform.scale(
                    scale: scale,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      width: s,
                      height: s,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color.lerp(c, Colors.white, 0.28)!, c, Color.lerp(c, Colors.black, 0.35)!],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: (widget.enabled ? c : Colors.black).withValues(alpha: 0.45),
                            blurRadius: 22,
                            offset: const Offset(0, 8),
                          ),
                          const BoxShadow(
                            color: Color(0x33FFFFFF),
                            blurRadius: 0,
                            spreadRadius: -2,
                            offset: Offset(0, -2),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.add_rounded,
                        size: s * 0.52,
                        color: widget.enabled ? EmuColors.onColor(c) : const Color(0x66FFFFFF),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Açık artırmadaki ürünün büyük görseli. Ürün görseli yoksa kategori kapağı,
/// o da yoksa sade monogram kart gösterilir.
class LotHero extends StatelessWidget {
  const LotHero({
    super.key,
    required this.item,
    required this.category,
    required this.mystery,
    required this.hint,
    required this.lotKey,
    required this.height,
  });

  final Item? item;
  final Category category;
  final bool mystery;
  final String? hint;
  final Object lotKey;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 460),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (w, a) => FadeTransition(
          opacity: a,
          child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(a), child: w),
        ),
        child: KeyedSubtree(
          key: ValueKey(lotKey),
          child: LotArt(item: item, category: category, mystery: mystery, hint: hint),
        ),
      ),
    );
  }
}

class LotArt extends StatelessWidget {
  const LotArt({
    super.key,
    required this.item,
    required this.category,
    required this.mystery,
    this.hint,
    this.compact = false,
  });
  final Item? item;
  final Category category;
  final bool mystery;
  final String? hint;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final asset = mystery ? null : (item?.image?.asset ?? category.cover?.asset);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(compact ? 14 : 24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Emerald.bright, Emerald.mid, Emerald.base],
        ),
        border: Border.all(color: Emerald.line),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 10))],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (asset != null)
            Image.asset(
              asset,
              fit: BoxFit.cover,
              // Öğe fotoğrafları kare portre: yatay bantta baş kesilmesin diye üst kısma hizala.
              alignment: item?.image != null ? const Alignment(0, -0.75) : Alignment.center,
              errorBuilder: (_, _, _) => const SizedBox(),
            )
          else
            CustomPaint(painter: _MonogramBackdrop()),
          if (asset == null && !compact)
            Positioned(left: 14, top: 12, child: Sprite(spriteForCategory(category.id, category.arena), size: 34, cells: 18)),
          if (asset == null || mystery)
            Padding(
              padding: const EdgeInsets.all(12),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 300),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        mystery ? '?' : _initials(item?.name ?? '—'),
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: compact ? 26 : 64,
                          height: 1,
                          color: Emerald.sheen,
                          shadows: const [Shadow(color: Color(0x66000000), blurRadius: 12, offset: Offset(0, 4))],
                        ),
                      ),
                      if (mystery && hint != null && !compact) ...[
                        const SizedBox(height: 10),
                        Text(
                          hint!,
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            height: 1.3,
                            fontWeight: FontWeight.w600,
                            color: EmuColors.ink,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String initialsOf(String n) => _initials(n);

  static String _initials(String n) {
    final parts = n.replaceAll(RegExp(r'\(.*?\)'), '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p.characters.first.toUpperCase()).join();
  }
}

class _MonogramBackdrop extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x149FE3C6);
    final c = Offset(size.width * 0.5, size.height * 0.5);
    for (var r = 30.0; r < size.longestSide; r += 26) {
      canvas.drawCircle(c, r, p);
    }
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x339FE3C6), Color(0x00000000)],
          radius: 0.7,
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_MonogramBackdrop old) => false;
}
