import 'package:flutter/material.dart';

import '../app/fonts.dart';
import '../core/models.dart';
import '../game/bid_table.dart';
import '../game/session.dart';
import '../widgets/auction_board.dart';
import '../widgets/sprites.dart';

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
      fontWeight: FontWeight.w900,
      letterSpacing: -0.3,
      foreground: p,
      color: p == null ? color : null,
      shadows: p == null ? null : const [Shadow(color: Color(0x99000000), blurRadius: 6, offset: Offset(0, 2))],
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size * 0.16
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.black;
    return Stack(
      children: [
        Text(text, textAlign: align, maxLines: 1, overflow: TextOverflow.clip, style: st(stroke)),
        Text(text, textAlign: align, maxLines: 1, overflow: TextOverflow.clip, style: st(null)),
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
    final price = table.poolHigh;
    final photo = s.mystery ? null : item?.image?.asset;
    final imgSize = (w * 0.36).clamp(110.0, 190.0);
    final colSize = n <= 2 ? 30.0 : (n == 3 ? 23.0 : 19.0);

    Widget column(int i) {
      final picks = s.picks(i);
      final active = turn == i;
      final c = colorOf(i);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: colSize * 0.42,
                height: colSize * 0.42,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.black, width: 2),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: OutlinedLabel(s.seats[i].name, size: colSize * 0.62, color: active ? c : Colors.white),
                ),
              ),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: OutlinedLabel(
              'Bütçe: ${coins(table.available(i))}',
              size: colSize,
              color: active ? c : Colors.white,
            ),
          ),
          for (var k = 0; k < 5; k++)
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: OutlinedLabel('${k + 1}.${k < picks.length ? picks[k].name : ''}', size: colSize),
            ),
        ],
      );
    }

    final cols = [for (var i = 0; i < n; i++) Expanded(child: column(i))];
    return Padding(
      padding: EdgeInsets.fromLTRB(18, mq.padding.top + 64, 18, mq.padding.bottom + 14),
      child: Column(
        children: [
          // Ürün ve fiyat
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(width: imgSize * 0.5),
              Container(
                width: imgSize,
                height: imgSize,
                decoration: BoxDecoration(
                  color: const Color(0x66000000),
                  boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 6))],
                ),
                child: photo != null
                    ? Image.asset(photo, fit: BoxFit.cover)
                    : const Center(child: OutlinedLabel('?', size: 64)),
              ),
              SizedBox(
                width: imgSize * 0.5,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: OutlinedLabel(coins(price), size: 40),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: w * 0.8,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: OutlinedLabel(
                s.mystery ? 'GİZEMLİ ÜRÜN · $lot/${s.totalLots}' : '${item?.name ?? ''} · $lot/${s.totalLots}',
                size: 20,
              ),
            ),
          ),
          const Spacer(),
          if (n <= 2)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < n; i++) ...[if (i > 0) const SizedBox(width: 14), cols[i]],
              ],
            )
          else
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [cols[0], const SizedBox(width: 14), cols[1]],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [cols[2], const SizedBox(width: 14), if (n > 3) cols[3] else const Spacer()],
                ),
              ],
            ),
          const SizedBox(height: 16),
          // Teklif düğmeleri
          Row(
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
        ],
      ),
    );
  }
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
