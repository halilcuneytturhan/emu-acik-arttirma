import 'dart:math';

import 'package:flutter/material.dart';

import '../app/fonts.dart';
import '../core/models.dart';
import '../game/bid_table.dart';
import '../game/session.dart';
import '../widgets/auction_board.dart';
import '../widgets/sprites.dart';
import 'creator_layout.dart';

/// Kalın beyaz yazı + siyah dış çizgi (video altyazısı gibi).
class OutlinedLabel extends StatelessWidget {
  const OutlinedLabel(this.text, {super.key, this.size = 28, this.color = Colors.white, this.align = TextAlign.left});
  final String text;
  final double size;
  final Color color;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    TextStyle st(Paint? p) => TextStyle(
      fontFamily: AppFonts.family,
      fontSize: size,
      height: 1.12,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.1,
      fontFeatures: const [FontFeature.tabularFigures()],
      foreground: p,
      color: p == null ? color : null,
      shadows: p == null ? null : const [Shadow(color: Color(0x99000000), blurRadius: 6, offset: Offset(0, 2))],
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size * 0.16).clamp(2.0, 5.0)
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xE6000000);
    return Stack(
      children: [
        Text(text, textAlign: align, maxLines: 1, overflow: TextOverflow.ellipsis, style: st(stroke)),
        Text(text, textAlign: align, maxLines: 1, overflow: TextOverflow.ellipsis, style: st(null)),
      ],
    );
  }
}

/// Çekim modunda oyun ekranı: arkada yayıncının kamerası, üstte saydam
/// katman — üstte ürün görseli ve fiyat, her oyuncunun altında bütçesi ve
/// numaralı seçim listesi, en altta küçük teklif düğmeleri.
class CreatorHud extends StatelessWidget {
  const CreatorHud({
    super.key,
    required this.session,
    required this.table,
    required this.item,
    required this.lot,
    required this.colorOf,
    required this.onPlus,
    required this.onPass,
  });

  final AuctionSession session;
  final BidTable table;
  final Item? item;
  final int lot;
  final Color Function(int seat) colorOf;
  final VoidCallback onPlus, onPass;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final mq = MediaQuery.of(context);
    final w = mq.size.width;
    final n = s.seats.length;
    final acting = table.actingSeat;
    final turn = s.turn;
    final photo = s.mystery ? null : item?.image?.asset;
    final imgSize = (w * 0.24).clamp(80.0, 130.0);
    final m = CreatorMode.instance;

    Widget column(int i) {
      final picks = s.picks(i);
      final active = turn == i;
      final c = colorOf(i);
      Widget line(String t, double size, {Color color = Colors.white}) => OutlinedLabel(t, size: size, color: color);
      final light = Color.lerp(c, Colors.white, 0.35)!;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.fromLTRB(10, 6, 8, 7),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              c.withValues(alpha: active ? 0.55 : 0.38),
              c.withValues(alpha: 0.06),
            ],
          ),
          borderRadius: const BorderRadius.horizontal(right: Radius.circular(12)),
          border: Border(
            left: BorderSide(color: light, width: active ? 5 : 4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            line(s.seats[i].name.toUpperCase(), 11, color: light),
            const SizedBox(height: 1),
            line('Bütçe: ${coins(table.available(i))}', 16, color: light),
            const SizedBox(height: 2),
            for (var k = 0; k < 5; k++)
              SizedBox(
                height: 19,
                child: Row(
                  children: [
                    SizedBox(width: 17, child: OutlinedLabel('${k + 1}.', size: 14, align: TextAlign.right)),
                    const SizedBox(width: 5),
                    Expanded(
                      child: k < picks.length
                          ? OutlinedLabel(picks[k].name, size: 14)
                          : const Align(alignment: Alignment.centerLeft, child: _EmptyDashes()),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    }

    // Ürün bloğu: görsel + fiyat + ad (sürüklenebilir).
    final itemBlock = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: imgSize,
              height: imgSize,
              decoration: BoxDecoration(
                color: const Color(0x66000000),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 4))],
              ),
              clipBehavior: Clip.antiAlias,
              child: photo != null
                  ? Image.asset(photo, fit: BoxFit.cover)
                  : const Center(child: OutlinedLabel('?', size: 40)),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedLabel(coins(table.poolHigh), size: 24),
                OutlinedLabel('$lot/${s.totalLots}', size: 12, color: const Color(0xDDFFFFFF)),
              ],
            ),
          ],
        ),
        const SizedBox(height: 5),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: w * 0.7),
          child: OutlinedLabel(s.mystery ? 'GİZEMLİ ÜRÜN' : (item?.name ?? ''), size: 14, align: TextAlign.center),
        ),
      ],
    );

    // Liste bloğu: 2 oyuncu yan yana, 3-4 oyuncu 2x2.
    final colW = (w - 36 - 14) / 2;
    final listBlock = SizedBox(
      width: w - 36,
      child: Wrap(
        spacing: 14,
        runSpacing: 10,
        children: [for (var i = 0; i < n; i++) SizedBox(width: colW, child: column(i))],
      ),
    );

    return LayoutBuilder(
      builder: (context, box) {
        final top = mq.padding.top + 56;
        final bottomBar = mq.padding.bottom + 90;
        final area = Rect.fromLTRB(0, top, box.maxWidth, box.maxHeight - bottomBar);
        Widget draggable({
          required Offset pos,
          required ValueChanged<Offset> onMove,
          required Widget child,
          required Alignment anchor,
        }) {
          // pos: alan içinde 0..1; anchor bloğun hangi noktası.
          return Positioned.fill(
            child: CustomSingleChildLayout(
              delegate: _At(area, pos, anchor),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (d) => onMove(
                  Offset(
                    (pos.dx + d.delta.dx / area.width).clamp(0.0, 1.0),
                    (pos.dy + d.delta.dy / area.height).clamp(0.0, 1.0),
                  ),
                ),
                child: child,
              ),
            ),
          );
        }

        return Stack(
          children: [
            draggable(pos: m.itemPos, onMove: (o) => m.itemPos = o, child: itemBlock, anchor: Alignment.topCenter),
            draggable(pos: m.listPos, onMove: (o) => m.listPos = o, child: listBlock, anchor: Alignment.bottomCenter),
            Positioned(
              left: 0,
              right: 0,
              bottom: mq.padding.bottom + 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _HudButton(label: 'PAS', onTap: acting != null ? onPass : null),
                  const SizedBox(width: 14),
                  _HudButton(
                    label: '+1',
                    icon: Icons.add_rounded,
                    color: turn != null ? colorOf(turn) : null,
                    onTap: acting != null && !table.atCap ? onPlus : null,
                    big: true,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Bloğu alan içinde verilen orana yerleştirir, ekrandan taşırmaz.
class _At extends SingleChildLayoutDelegate {
  _At(this.area, this.pos, this.anchor);
  final Rect area;
  final Offset pos;
  final Alignment anchor;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) => c.loosen();

  @override
  Offset getPositionForChild(Size size, Size child) {
    final p = Offset(area.left + area.width * pos.dx, area.top + area.height * pos.dy);
    final a = anchor.alongSize(child);
    final x = (p.dx - a.dx).clamp(8.0, max(8.0, size.width - child.width - 8));
    final y = (p.dy - a.dy).clamp(area.top, max(area.top, area.bottom - child.height));
    return Offset(x.toDouble(), y.toDouble());
  }

  @override
  bool shouldRelayout(_At o) => o.area != area || o.pos != pos || o.anchor != anchor;
}

/// Alınmamış yer: dört kısa çizgi.
class _EmptyDashes extends StatelessWidget {
  const _EmptyDashes();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < 4; i++)
        Container(
          width: 9,
          height: 3,
          margin: const EdgeInsets.only(right: 4),
          decoration: BoxDecoration(
            color: const Color(0xCCFFFFFF),
            borderRadius: BorderRadius.circular(2),
            boxShadow: const [BoxShadow(color: Color(0xAA000000), blurRadius: 2, spreadRadius: 0.6)],
          ),
        ),
    ],
  );
}

class _HudButton extends StatelessWidget {
  const _HudButton({required this.label, this.onTap, this.icon, this.color, this.big = false});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? color;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: on ? 1 : 0.45,
        child: Container(
          height: big ? 58 : 48,
          padding: EdgeInsets.symmetric(horizontal: big ? 30 : 22),
          decoration: BoxDecoration(
            color: (color ?? Colors.black).withValues(alpha: color == null ? 0.55 : 0.9),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 2),
            boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 12, offset: Offset(0, 4))],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[PixelIcon(icon!, size: 20, color: Colors.white), const SizedBox(width: 6)],
              Text(
                label.replaceFirst('+', icon != null ? '' : '+'),
                style: TextStyle(
                  fontFamily: AppFonts.family,
                  fontSize: big ? 22 : 17,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
