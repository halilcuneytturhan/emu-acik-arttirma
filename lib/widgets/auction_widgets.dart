import '../l10n/lang.dart';
import '../game/recipes.dart';
import 'recipe_view.dart';
import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/models.dart';
import 'auction_board.dart' show coins;
import 'baked.dart';
import 'panorama_view.dart';
import 'rating_badge.dart';
import 'sprites.dart';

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
      label: '${coins(1)} ekle',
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
                      child: Center(
                        child: Opacity(
                          opacity: widget.enabled ? 1 : 0.4,
                          child: Sprite('plusw', size: s * 0.62, cells: 16),
                        ),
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

/// Ürün görseli: ürün fotoğrafı, yoksa kategori kapağı, o da yoksa sade
/// monogram kart ve kategori ikonu.
class LotArt extends StatelessWidget {
  const LotArt({
    super.key,
    required this.item,
    required this.category,
    required this.mystery,
    this.hint,
    this.compact = false,
    this.radius,
    this.rating = true,
  });
  final Item? item;
  final Category category;
  final bool mystery;
  final String? hint;
  final bool compact;
  final double? radius;

  /// Spor kartlarında reyting fotoğrafın üstünde yazar (gizemli üründe hiç yazmaz).
  final bool rating;

  /// Fotoğrafın tamamı. Yuvarlak kartta köşeler daire dışında kalmasın diye
  /// fotoğraf biraz küçülür ve köşeleri yumuşar.
  static Widget _wholePhoto(String asset, {required bool round, bool framed = false}) {
    final photo = Image.asset(asset, fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox());
    if (!round) {
      if (!framed) return photo;
      // Büyük kart: ince çerçeve ve gölge, fotoğrafı bulanık zeminden ayırır.
      return Padding(
        padding: const EdgeInsets.all(6),
        child: FittedBox(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 16, offset: Offset(0, 5))],
            ),
            child: Container(
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0x66FFE3A0), width: 1.5),
              ),
              child: ClipRRect(borderRadius: BorderRadius.circular(14), child: photo),
            ),
          ),
        ),
      );
    }
    return Center(
      child: FractionallySizedBox(
        widthFactor: 0.84,
        heightFactor: 0.84,
        child: FittedBox(child: ClipRRect(borderRadius: BorderRadius.circular(100), child: photo)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Ürünün kendi fotoğrafı yoksa kategori kapağı GÖSTERİLMEZ (yanıltıcı olur):
    // kategori ikonu ve baş harfler kullanılır.
    final asset = mystery ? null : item?.image?.asset;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius ?? (compact ? 10 : 22)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2C332C), Color(0xFF181C18)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Fotoğraf hiç kesilmez, ortada tam görünür; boş kalan kenarları
          // aynı fotoğrafın bulanık, karartılmış hâli doldurur.
          if (asset != null && !compact) ...[
            BlurredPhoto(asset),
            const ColoredBox(color: Color(0x66000000)),
            _wholePhoto(asset, round: (radius ?? 22) >= 100, framed: true),
          ] else if (asset != null) ...[
            // Küçük kart: 12 piksele indirilmiş kopya, bulanıklık filtresi
            // maliyeti olmadan aynı zemini verir.
            Image.asset(asset, fit: BoxFit.cover, cacheWidth: 12, errorBuilder: (_, _, _) => const SizedBox()),
            const ColoredBox(color: Color(0x66000000)),
            _wholePhoto(asset, round: (radius ?? 10) >= 100),
          ]
          else if (!compact)
            CustomPaint(painter: _MonogramBackdrop()),
          if (asset == null || mystery)
            LayoutBuilder(
              builder: (context, c) {
                final side = c.biggest.shortestSide;
                if (mystery && hint != null && !compact) {
                  // Gizemli modda ipucu kartın üstünde yazılı durur (dokunmaya gerek yok).
                  final fs = (side * 0.085).clamp(13.0, 24.0);
                  return Padding(
                    padding: EdgeInsets.symmetric(horizontal: side * 0.08, vertical: side * 0.05),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '?',
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: side * 0.3, height: 1, color: Board.gold),
                        ),
                        SizedBox(height: side * 0.03),
                        Text(
                          L('İPUCU'),
                          style: TextStyle(fontSize: fs * 0.62, fontWeight: FontWeight.w900, letterSpacing: 2.5, color: Board.mute),
                        ),
                        SizedBox(height: side * 0.02),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: c.maxWidth - side * 0.16),
                              child: Text(
                                hint!,
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: fs, height: 1.3, fontWeight: FontWeight.w800, color: Board.goldLight),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }
                if (mystery) {
                  return Center(
                    child: Text(
                      '?',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: side * 0.55,
                        height: 1,
                        color: Board.gold,
                      ),
                    ),
                  );
                }
                final spec = item == null ? null : recipeOf(category);
                if (spec != null) {
                  return Center(child: IngredientIcon(item: item!, spec: spec, size: side * (compact ? 0.9 : 0.7)));
                }
                if (compact) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: FittedBox(
                        child: Text(
                          _initials(item?.name ?? '—'),
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: Board.goldLight),
                        ),
                      ),
                    ),
                  );
                }
                return Center(
                  child: Sprite(spriteForCategory(category.id, category.arena), size: side * 0.62, cells: 24),
                );
              },
            ),
          if (rating && !mystery)
            LayoutBuilder(
              builder: (_, c) {
                final side = c.biggest.shortestSide, round = (radius ?? 0) >= 100;
                return Align(
                  // Yuvarlak kartta köşe kesilir: altta ortada durur.
                  alignment: round ? const Alignment(0, 0.94) : Alignment.topLeft,
                  child: Padding(
                    padding: EdgeInsets.all(compact ? 1.5 : 6),
                    child: RatingBadge(item, size: compact ? (side * 0.26).clamp(7.0, 12.0) : (side * 0.12).clamp(11.0, 26.0)),
                  ),
                );
              },
            ),
          // 360° görünüm: meşhur mekanlarda etrafa bakılabilir.
          if (!mystery && !compact && item != null && Pano.of(item!.id) != null)
            Positioned(
              right: 8,
              top: 8,
              child: GestureDetector(
                onTap: () => showPanorama(context, item!.name, Pano.of(item!.id)!),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: const Color(0xCC0B0A0E), borderRadius: BorderRadius.circular(20), border: Border.all(color: Board.gold, width: 1.5)),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.threesixty_rounded, size: 18, color: Board.goldLight),
                      SizedBox(width: 4),
                      Text('360°', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Board.goldLight)),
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
      ..color = const Color(0x12D8B65C);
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
