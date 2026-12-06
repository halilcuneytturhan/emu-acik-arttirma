import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app/theme.dart';
import '../core/models.dart';
import '../game/bid_table.dart';
import 'auction_widgets.dart';
import 'bid_hourglass.dart';
import 'emu_coin.dart';

/// Oyun para birimi.
const kCoin = 'EMU';
String coins(int n) => '$n $kCoin';

/// Değer değişince yumuşak geçişle güncellenen sayı/metin.
class AnimatedValue extends StatefulWidget {
  const AnimatedValue(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;

  @override
  State<AnimatedValue> createState() => _AnimatedValueState();
}

class _AnimatedValueState extends State<AnimatedValue> {
  // Değer hızla eski bir değere dönse bile anahtarlar tekrar etmesin.
  int _serial = 0;

  @override
  void didUpdateWidget(AnimatedValue old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _serial++;
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 200),
    transitionBuilder: (w, a) => ScaleTransition(
      scale: Tween(begin: 0.7, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
      child: FadeTransition(opacity: a, child: w),
    ),
    child: Text(widget.text, key: ValueKey(_serial), style: widget.style, maxLines: 1),
  );
}

/// Üst bilgi kutusu (KALAN SÜRE / KALAN PARA).
class InfoBox extends StatelessWidget {
  const InfoBox({super.key, required this.label, required this.child, this.border});
  final String label;
  final Widget child;
  final Color? border;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 250),
    padding: const EdgeInsets.fromLTRB(8, 8, 8, 9),
    decoration: BoxDecoration(
      color: Board.panel,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: border ?? Board.line),
      boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 6))],
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          child: Text(
            label,
            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, letterSpacing: 1, color: Board.mute),
          ),
        ),
        const SizedBox(height: 4),
        child,
      ],
    ),
  );
}

/// Geri sayım: 3.0 → 0.0 (0,1 sn hassasiyet) ve dönen kum saati. Son saniyede
/// kırmızıya döner ve hafifçe nabız atar.
class CountdownBox extends StatefulWidget {
  const CountdownBox({super.key, required this.table, required this.color, this.onLastSecond});
  final BidTable table;
  final Color color;
  final VoidCallback? onLastSecond;

  @override
  State<CountdownBox> createState() => _CountdownBoxState();
}

class _CountdownBoxState extends State<CountdownBox> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) => setState(() {}));
  int _warnedEpoch = -1;

  @override
  void initState() {
    super.initState();
    widget.table.addListener(_sync);
    _sync();
  }

  void _sync() {
    if (widget.table.timing) {
      if (!_ticker.isActive) _ticker.start();
    } else if (_ticker.isActive) {
      _ticker.stop();
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.table.removeListener(_sync);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.table;
    final r = t.remaining;
    final secs = r == null ? null : (r.inMilliseconds / 1000);
    final warn = secs != null && secs < 1.0;
    if (warn && _warnedEpoch != t.epoch) {
      _warnedEpoch = t.epoch;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onLastSecond?.call());
    }
    final pulse = warn ? 1 + 0.06 * sin(DateTime.now().millisecondsSinceEpoch / 60) : 1.0;
    return InfoBox(
      label: 'KALAN SÜRE',
      border: warn ? const Color(0xFFE5484D) : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BidHourglass(epoch: t.epoch, running: t.timing, duration: t.span, color: widget.color, size: 28),
          const SizedBox(width: 4),
          Flexible(
            child: Transform.scale(
              scale: pulse,
              child: FittedBox(
                child: Text(
                  secs == null ? '—' : secs.clamp(0, 99).toStringAsFixed(1).padLeft(4, '0'),
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    height: 1,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: warn ? const Color(0xFFFF6B6B) : Board.ink,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ortadaki ürün kartı (fotoğraf + ad).
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.item,
    required this.category,
    required this.mystery,
    this.hint,
    this.artKey,
  });
  final Item? item;
  final Category category;
  final bool mystery;
  final String? hint;
  final Key? artKey;

  @override
  Widget build(BuildContext context) {
    final name = mystery ? 'GİZEMLİ ÜRÜN' : (item?.name ?? '').toUpperCase();
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      decoration: BoxDecoration(
        color: const Color(0xFF243024),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0x55D8B65C)),
        boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 20, offset: Offset(0, 8))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Expanded(
            child: AspectRatio(
              aspectRatio: 1,
              child: Container(
                key: artKey,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF3A3424)),
                clipBehavior: Clip.antiAlias,
                child: LotArt(item: item, category: category, mystery: mystery, radius: 999),
              ),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 18,
            child: FittedBox(
              child: Text(
                name,
                maxLines: 1,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: Board.ink),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 20 küçük para bloğu: harcanan (sönük), kalan (oyuncu rengi/altın) ve bu
/// açık artırmada teklife ayrılmış geçici kısım (parlayan altın çerçeve).
class MoneyBlocks extends StatelessWidget {
  const MoneyBlocks({super.key, required this.total, required this.budget, required this.offer, required this.color});
  final int total;
  final int budget;
  final int offer;
  final Color color;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      const perRow = 10;
      const gap = 2.0;
      final rows = (total / perRow).ceil();
      final w = ((c.maxWidth - gap * (perRow - 1)) / perRow).clamp(2.0, 9.0);
      const h = 5.0;
      final fill = Color.lerp(Board.accentOf(color), Board.gold, 0.35)!;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var r = 0; r < rows; r++) ...[
            if (r > 0) const SizedBox(height: gap),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var k = r * perRow; k < min(total, (r + 1) * perRow); k++) ...[
                    if (k > r * perRow) const SizedBox(width: gap),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      width: w,
                      height: h,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(1.5),
                        color: k >= budget
                            ? const Color(0x14FFFFFF) // harcandı
                            : k >= budget - offer
                            ? Board
                                  .gold // teklife ayrıldı (geçici)
                            : fill,
                        boxShadow: k < budget && k >= budget - offer
                            ? const [BoxShadow(color: Color(0xAAD8B65C), blurRadius: 4)]
                            : null,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

/// Oyuncu bölgesi: ad, kalan bütçe, para blokları, kazanılan ürünlerin
/// fotoğrafları ve fiyatları, boş yuvalar.
class PlayerRegion extends StatelessWidget {
  const PlayerRegion({
    super.key,
    required this.name,
    required this.color,
    required this.budget,
    required this.offer,
    required this.items,
    required this.prices,
    required this.category,
    required this.slots,
    required this.active,
    required this.passed,
    required this.flash,
    required this.slotKey,
    required this.contentAlign,
    required this.reserve,
    this.hiddenPick,
    this.onTap,
  });

  final String name;
  final Color color;
  final int budget;
  final int offer;
  final List<Item> items;
  final List<int> prices;
  final Category category;
  final int slots;
  final bool active;
  final bool passed;

  /// Kazanma parlaması (0..1).
  final double flash;
  final GlobalKey Function(int index) slotKey;

  /// İçeriğin yaslandığı dış köşe (havuzdan uzak taraf).
  final Alignment contentAlign;

  /// Havuzun örttüğü iç köşe payı (piksel).
  final EdgeInsets reserve;

  /// Uçuşu süren (henüz yerleşmemiş) seçim: gösterilmez.
  final int? hiddenPick;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Board.accentOf(color);
    final base = color.computeLuminance() < 0.03 ? const Color(0xFF26292C) : Color.lerp(color, Board.background, 0.52)!;
    final glow = active ? 1.0 : 0.0;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 260),
        opacity: passed ? 0.55 : 1,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.lerp(base, Colors.white, 0.06 + 0.12 * flash)!,
                Color.lerp(base, Colors.black, 0.18 - 0.1 * flash)!,
              ],
            ),
            border: Border.all(
              color: Color.lerp(accent.withValues(alpha: active ? 0.95 : 0.35), Colors.white, flash * 0.6)!,
              width: active ? 2.2 : 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: 0.45 * glow + 0.7 * flash),
                blurRadius: 18 + 18 * flash,
                spreadRadius: -2,
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10).add(reserve),
            child: LayoutBuilder(
              builder: (context, c) {
                final header = Row(
                  children: [
                    Expanded(
                      child: Text(
                        name.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: Color.lerp(accent, Colors.white, 0.45),
                        ),
                      ),
                    ),
                    if (passed)
                      Container(
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Board.mute),
                        ),
                        child: const Text(
                          'PAS',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                            color: Board.mute,
                          ),
                        ),
                      ),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: c.maxWidth * 0.6),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: AnimatedValue(
                          coins(max(0, budget - offer)),
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Board.ink),
                        ),
                      ),
                    ),
                  ],
                );
                final blocks = MoneyBlocks(total: 20, budget: budget, offer: offer, color: color);
                final top = contentAlign.y <= 0;
                final left = contentAlign.x <= 0;
                final grid = Expanded(
                  child: LayoutBuilder(
                    builder: (context, g) {
                      // Kalan alana sığan en büyük kare yuvalar.
                      const gap = 6.0;
                      const label = 13.0;
                      var best = 0.0, cols = 3;
                      for (var k = 1; k <= slots; k++) {
                        final rows = (slots / k).ceil();
                        final cell = min(
                          (g.maxWidth - gap * (k - 1)) / k,
                          (g.maxHeight - gap * (rows - 1)) / rows - label,
                        );
                        if (cell > best) {
                          best = cell;
                          cols = k;
                        }
                      }
                      final cell = best.clamp(0.0, 64.0);
                      if (cell < 12) return const SizedBox.shrink();
                      return Align(
                        alignment: contentAlign,
                        child: SizedBox(
                          width: cols * cell + (cols - 1) * gap,
                          child: Wrap(
                            spacing: gap,
                            runSpacing: gap,
                            children: [
                              for (var i = 0; i < slots; i++)
                                SizedBox(
                                  width: cell,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      CustomPaint(
                                        key: slotKey(i),
                                        // Boş yuva: kesik çizgili çerçeve; ürün kazanılınca dolar.
                                        foregroundPainter: i < items.length && i != hiddenPick
                                            ? null
                                            : DashedSlotPainter(
                                                color: Color.lerp(accent, Colors.white, 0.55)!.withValues(alpha: 0.6),
                                              ),
                                        child: SizedBox(
                                          width: cell,
                                          height: cell,
                                          child: i < items.length && i != hiddenPick
                                              ? TweenAnimationBuilder<double>(
                                                  key: ValueKey(items[i].id),
                                                  tween: Tween(begin: 0.6, end: 1),
                                                  duration: const Duration(milliseconds: 420),
                                                  curve: Curves.easeOutBack,
                                                  builder: (_, v, child) => Transform.scale(scale: v, child: child),
                                                  child: DecoratedBox(
                                                    position: DecorationPosition.foreground,
                                                    decoration: BoxDecoration(
                                                      borderRadius: BorderRadius.circular(10),
                                                      border: Border.all(
                                                        color: accent.withValues(alpha: 0.8),
                                                        width: 1.5,
                                                      ),
                                                    ),
                                                    child: LotArt(
                                                      item: items[i],
                                                      category: category,
                                                      mystery: false,
                                                      compact: true,
                                                      radius: 10,
                                                    ),
                                                  ),
                                                )
                                              : const DecoratedBox(
                                                  decoration: BoxDecoration(
                                                    color: Color(0x1F000000),
                                                    borderRadius: BorderRadius.all(Radius.circular(10)),
                                                  ),
                                                ),
                                        ),
                                      ),
                                      SizedBox(
                                        height: label,
                                        child: i < items.length && i != hiddenPick && i < prices.length
                                            ? FittedBox(
                                                child: Text(
                                                  coins(prices[i]),
                                                  style: const TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: Board.goldLight,
                                                  ),
                                                ),
                                              )
                                            : null,
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
                final info = <Widget>[header, const SizedBox(height: 6), blocks];
                return Column(
                  crossAxisAlignment: left ? CrossAxisAlignment.start : CrossAxisAlignment.end,
                  children: top
                      ? [...info, const SizedBox(height: 8), grid]
                      : [grid, const SizedBox(height: 8), ...info],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Boş ürün yuvasının kesik çizgili çerçevesi.
class DashedSlotPainter extends CustomPainter {
  DashedSlotPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(0.75), const Radius.circular(10)));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = color;
    const dash = 5.0, gap = 4.0;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += dash + gap) {
        canvas.drawPath(m.extractPath(d, min(d + dash, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(DashedSlotPainter o) => o.color != color;
}

/// Oyuncu bölgelerinin birleşim noktasındaki ortak açık artırma havuzu.
class AuctionPool extends StatelessWidget {
  const AuctionPool({
    super.key,
    required this.size,
    required this.amount,
    required this.leader,
    required this.leaderColor,
    required this.celebrate,
    required this.coinKey,
  });

  final double size;
  final int amount;
  final String? leader;
  final Color? leaderColor;

  /// Kazanma animasyonu (0..1).
  final double celebrate;
  final Key coinKey;

  @override
  Widget build(BuildContext context) {
    final ring = leaderColor == null ? Board.gold : Board.accentOf(leaderColor!);
    final s = size;
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: ring),
      duration: const Duration(milliseconds: 450),
      builder: (_, c, _) {
        final rc = c ?? Board.gold;
        return SizedBox.square(
          dimension: s,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Işık halkası (teklif sahibinin renginde).
              Container(
                width: s,
                height: s,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Board.background,
                  boxShadow: [
                    BoxShadow(
                      color: rc.withValues(alpha: 0.55 + 0.4 * celebrate),
                      blurRadius: 18 + 26 * celebrate,
                      spreadRadius: 1 + 6 * celebrate,
                    ),
                  ],
                ),
              ),
              Container(
                width: s - 10,
                height: s - 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(colors: [Color(0xFF283028), Color(0xFF161A16)]),
                  border: Border.all(color: Color.lerp(Board.gold, rc, 0.55)!, width: 3),
                ),
              ),
              Container(
                width: s - 26,
                height: s - 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0x40D8B65C), width: 1),
                ),
              ),
              // Paraların indiği alan: tüm havuz; paralar yazının üst/alt kenarındaki halkaya iner.
              SizedBox.square(key: coinKey, dimension: s),
              Transform.scale(
                scale: 1 + 0.12 * sin(celebrate * pi),
                child: Padding(
                  padding: EdgeInsets.all(s * 0.14),
                  child: FittedBox(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          celebrate > 0 ? 'SATILDI' : 'EN YÜKSEK TEKLİF',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.6,
                            color: Board.goldLight,
                          ),
                        ),
                        const SizedBox(height: 2),
                        AnimatedValue(
                          amount > 0 ? coins(amount) : '—',
                          style: const TextStyle(
                            fontSize: 40,
                            fontWeight: FontWeight.w900,
                            height: 1.05,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (leader != null) ...[
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(color: rc, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 5),
                            ],
                            Text(
                              leader?.toUpperCase() ?? 'TEKLİF BEKLENİYOR',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: leader != null ? Color.lerp(rc, Colors.white, 0.35) : Board.mute,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Oyuncu sayısına göre bölge yerleşimi (2: iki dikey, 3: üstte iki altta
/// geniş, 4: 2x2). Dönen dikdörtgenler [area] içindedir; havuz merkezdedir.
List<Rect> regionRects(Size area, int n, {double gap = 10}) {
  final w = area.width, h = area.height;
  final hw = (w - gap) / 2, hh = (h - gap) / 2;
  switch (n) {
    case 2:
      return [Rect.fromLTWH(0, 0, hw, h), Rect.fromLTWH(hw + gap, 0, hw, h)];
    case 3:
      return [Rect.fromLTWH(0, 0, hw, hh), Rect.fromLTWH(hw + gap, 0, hw, hh), Rect.fromLTWH(0, hh + gap, w, hh)];
    default:
      return [
        Rect.fromLTWH(0, 0, hw, hh),
        Rect.fromLTWH(hw + gap, 0, hw, hh),
        Rect.fromLTWH(0, hh + gap, hw, hh),
        Rect.fromLTWH(hw + gap, hh + gap, hw, hh),
      ];
  }
}

/// Bölge içeriğinin yaslanacağı dış köşe.
Alignment regionAlign(int n, int i) => switch ((n, i)) {
  (2, 0) => Alignment.topLeft,
  (2, _) => Alignment.topRight,
  (3, 2) => Alignment.bottomLeft,
  (_, 0) => Alignment.topLeft,
  (_, 1) => Alignment.topRight,
  (_, 2) => Alignment.bottomLeft,
  _ => Alignment.bottomRight,
};

/// Altın para ikonu (küçük).
class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, this.size = 16, this.color = Board.gold});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => EmuCoin(color: color, size: size, label: false);
}
