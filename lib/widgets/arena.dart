import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/models.dart';

/// Satın alınan seçeneklerin yerleştiği hafif, kategoriye uygun alanlar.
/// 3D motor yok: degrade zemin + sade çizim + beş yuva.
class ArenaSpec {
  const ArenaSpec(this.title, this.colors, this.slots, this.slotLabels, this.motif);
  final String title;
  final List<Color> colors;

  /// Beş yuvanın kesirli konumları (0..1).
  final List<Offset> slots;
  final List<String> slotLabels;
  final ArenaMotif motif;
}

enum ArenaMotif { pitch, board, wild, ocean, sky, city, power, haunted, camp, space, kingdom, garage, house, table, map, stage }

const _cross = [Offset(.5, .2), Offset(.2, .45), Offset(.8, .45), Offset(.3, .78), Offset(.7, .78)];
const _row = [Offset(.14, .55), Offset(.32, .4), Offset(.5, .55), Offset(.68, .4), Offset(.86, .55)];
const _ring = [Offset(.5, .2), Offset(.82, .42), Offset(.7, .8), Offset(.3, .8), Offset(.18, .42)];
const _grid = [Offset(.22, .3), Offset(.5, .3), Offset(.78, .3), Offset(.35, .72), Offset(.65, .72)];
const _route = [Offset(.12, .7), Offset(.32, .35), Offset(.52, .65), Offset(.72, .3), Offset(.88, .62)];

ArenaSpec arenaFor(String type) => switch (type) {
      'pitch' => const ArenaSpec('Futbol sahası', [Color(0xFF1F6B3F), Color(0xFF14512F)], _cross,
          ['Yıldız', 'Sol kanat', 'Sağ kanat', 'Merkez', 'Arka hat'], ArenaMotif.pitch),
      'tournament' => const ArenaSpec('Turnuva panosu', [Color(0xFF34497A), Color(0xFF151F38)], _grid,
          ['1. torba', '2. torba', '3. torba', '4. torba', '5. torba'], ArenaMotif.board),
      'board' => const ArenaSpec('Kurul panosu', [Color(0xFF3A3640), Color(0xFF141318)], _grid,
          ['Koltuk 1', 'Koltuk 2', 'Koltuk 3', 'Koltuk 4', 'Koltuk 5'], ArenaMotif.board),
      'team' => const ArenaSpec('Ekip alanı', [Color(0xFF6C51A8), Color(0xFF34245E)], _row,
          ['1', '2', '3', '4', '5'], ArenaMotif.stage),
      'wild' => const ArenaSpec('Doğal yaşam', [Color(0xFF7A8B3A), Color(0xFF3F4A1C)], _ring,
          ['Tepe', 'Göl kıyısı', 'Orman', 'Ova', 'Kayalık'], ArenaMotif.wild),
      'ocean' => const ArenaSpec('Okyanus', [Color(0xFF1E6FA0), Color(0xFF0B2E4A)], _ring,
          ['Yüzey', 'Resif', 'Derinlik', 'Açık deniz', 'Kıyı'], ArenaMotif.ocean),
      'sky' => const ArenaSpec('Gökyüzü', [Color(0xFF5C8FC4), Color(0xFF233E66)], _ring,
          ['Zirve', 'Bulutlar', 'Rüzgâr', 'Vadi', 'Uçurum'], ArenaMotif.sky),
      'realm' => const ArenaSpec('Efsane diyarı', [Color(0xFF4A378A), Color(0xFF1C1238)], _ring,
          ['Kule', 'Mağara', 'Orman', 'Göl', 'Dağ'], ArenaMotif.kingdom),
      'city' => const ArenaSpec('Şehir', [Color(0xFF34497A), Color(0xFF0E1428)], _row,
          ['Çatı', 'Kule', 'Meydan', 'Köprü', 'Liman'], ArenaMotif.city),
      'power' => const ArenaSpec('Güç yuvaları', [Color(0xFF861C31), Color(0xFF3A0710)], _ring,
          ['Ana güç', 'Destek', 'Koruma', 'Hareket', 'Gizli'], ArenaMotif.power),
      'haunted' => const ArenaSpec('Korku evi', [Color(0xFF26252B), Color(0xFF0E0C10)], _grid,
          ['Çatı katı', 'Koridor', 'Bodrum', 'Bahçe', 'Ayna'], ArenaMotif.haunted),
      'camp' => const ArenaSpec('Kamp alanı', [Color(0xFFC79A4E), Color(0xFF805C26)], _ring,
          ['Çadır', 'Ateş', 'Su', 'Erzak', 'Gözcü'], ArenaMotif.camp),
      'space' => const ArenaSpec('Uzay üssü', [Color(0xFF1B1F3B), Color(0xFF05060F)], _ring,
          ['Komuta', 'Laboratuvar', 'Sera', 'Hangar', 'Anten'], ArenaMotif.space),
      'kingdom' => const ArenaSpec('Krallık', [Color(0xFF8A2234), Color(0xFF3A0710)], _grid,
          ['Taht', 'Sur', 'Hazine', 'Meydan', 'Kule'], ArenaMotif.kingdom),
      'garage' => const ArenaSpec('Garaj', [Color(0xFF3A3940), Color(0xFF141318)], _row,
          ['Bölme 1', 'Bölme 2', 'Bölme 3', 'Bölme 4', 'Bölme 5'], ArenaMotif.garage),
      'house' => const ArenaSpec('Ev', [Color(0xFFB0832A), Color(0xFF5E3F12)], _grid,
          ['Salon', 'Mutfak', 'Bahçe', 'Çatı', 'Oda'], ArenaMotif.house),
      'gameroom' => const ArenaSpec('Oyun odası', [Color(0xFF4C3585), Color(0xFF1C1238)], _grid,
          ['Duvar', 'Köşe', 'Orta', 'Masa', 'Koltuk'], ArenaMotif.house),
      'table' => const ArenaSpec('Sofra', [Color(0xFF8E3561), Color(0xFF3A0710)], _ring,
          ['Baş köşe', 'Sağ', 'Ön sağ', 'Ön sol', 'Sol'], ArenaMotif.table),
      'dessert' => const ArenaSpec('Servis tepsisi', [Color(0xFFCB76A0), Color(0xFF6E2347)], _ring,
          ['Orta', 'Sağ', 'Ön sağ', 'Ön sol', 'Sol'], ArenaMotif.table),
      'map' => const ArenaSpec('Rota', [Color(0xFF2E6E8E), Color(0xFF123247)], _route,
          ['1. durak', '2. durak', '3. durak', '4. durak', '5. durak'], ArenaMotif.map),
      'stage' => const ArenaSpec('Sahne', [Color(0xFF5E1022), Color(0xFF0E0D12)], _row,
          ['Açılış', 'İkinci', 'Ana sahne', 'Dördüncü', 'Kapanış'], ArenaMotif.stage),
      _ => const ArenaSpec('Alan', [EmuColors.band, EmuColors.bordoDark], _ring,
          ['1', '2', '3', '4', '5'], ArenaMotif.board),
    };

class ArenaView extends StatelessWidget {
  const ArenaView({
    super.key,
    required this.category,
    required this.items,
    required this.color,
    this.highlightLast = false,
  });

  final Category category;
  final List<Item> items;
  final Color color;
  final bool highlightLast;

  @override
  Widget build(BuildContext context) {
    final spec = arenaFor(category.arena);
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final h = c.maxHeight;
      final slotW = (w / 3.6).clamp(64.0, 120.0);
      return ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: spec.colors),
              ),
              child: CustomPaint(painter: _MotifPainter(spec.motif)),
            ),
          ),
          for (var i = 0; i < 5; i++)
            Positioned(
              left: (spec.slots[i].dx * w - slotW / 2).clamp(4.0, w - slotW - 4),
              top: (spec.slots[i].dy * h - 26).clamp(4.0, h - 56),
              width: slotW,
              child: _Slot(
                label: spec.slotLabels[i],
                item: i < items.length ? items[i] : null,
                color: color,
                fresh: highlightLast && i == items.length - 1,
              ),
            ),
        ]),
      );
    });
  }
}

class _Slot extends StatelessWidget {
  const _Slot({required this.label, required this.item, required this.color, required this.fresh});
  final String label;
  final Item? item;
  final Color color;
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final filled = item != null;
    final child = Container(
      key: ValueKey(item?.id ?? 'empty-$label'),
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: filled ? Colors.black.withValues(alpha: 0.55) : Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: filled ? color : Colors.white.withValues(alpha: 0.35),
          width: filled ? 1.6 : 1,
        ),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(
          filled ? item!.name : label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: filled ? EmuColors.ink : Colors.white70,
            fontSize: filled ? 11.5 : 10.5,
            fontWeight: filled ? FontWeight.w700 : FontWeight.w500,
            height: 1.15,
          ),
        ),
        if (filled && item!.role != null)
          Text(roleLabel(item!.role!), maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color, fontSize: 9.5, fontWeight: FontWeight.w600)),
      ]),
    );
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      transitionBuilder: (w, a) => ScaleTransition(
        scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
        child: FadeTransition(opacity: a, child: w),
      ),
      child: fresh
          ? TweenAnimationBuilder<double>(
              key: ValueKey('fresh-${item?.id}'),
              tween: Tween(begin: 1, end: 0),
              duration: const Duration(milliseconds: 1400),
              builder: (_, v, ch) => DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [BoxShadow(color: color.withValues(alpha: 0.7 * v), blurRadius: 18 * v)],
                ),
                child: ch,
              ),
              child: child,
            )
          : child,
    );
  }
}

class _MotifPainter extends CustomPainter {
  _MotifPainter(this.motif);
  final ArenaMotif motif;

  @override
  void paint(Canvas canvas, Size s) {
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final fill = Paint()..color = Colors.white.withValues(alpha: 0.06);
    switch (motif) {
      case ArenaMotif.pitch:
        final r = Rect.fromLTWH(10, 10, s.width - 20, s.height - 20);
        canvas.drawRect(r, line);
        canvas.drawLine(Offset(r.left, r.center.dy), Offset(r.right, r.center.dy), line);
        canvas.drawCircle(r.center, s.height * 0.14, line);
        canvas.drawRect(Rect.fromCenter(center: Offset(r.center.dx, r.top + s.height * .08), width: s.width * .4, height: s.height * .16), line);
        canvas.drawRect(Rect.fromCenter(center: Offset(r.center.dx, r.bottom - s.height * .08), width: s.width * .4, height: s.height * .16), line);
      case ArenaMotif.board || ArenaMotif.kingdom || ArenaMotif.haunted:
        for (var i = 1; i < 4; i++) {
          canvas.drawLine(Offset(0, s.height * i / 4), Offset(s.width, s.height * i / 4), line..color = Colors.white.withValues(alpha: 0.07));
        }
      case ArenaMotif.wild || ArenaMotif.camp:
        final p = Path()..moveTo(0, s.height * .55);
        for (var x = 0.0; x <= s.width; x += s.width / 6) {
          p.quadraticBezierTo(x + s.width / 12, s.height * .42, x + s.width / 6, s.height * .55);
        }
        p..lineTo(s.width, s.height)..lineTo(0, s.height)..close();
        canvas.drawPath(p, fill);
      case ArenaMotif.ocean || ArenaMotif.sky:
        for (var k = 0; k < 4; k++) {
          final y = s.height * (0.2 + k * 0.22);
          final p = Path()..moveTo(0, y);
          for (var x = 0.0; x <= s.width; x += 40) {
            p.quadraticBezierTo(x + 10, y - 6, x + 20, y);
            p.quadraticBezierTo(x + 30, y + 6, x + 40, y);
          }
          canvas.drawPath(p, line..color = Colors.white.withValues(alpha: 0.1));
        }
      case ArenaMotif.city:
        var x = 0.0;
        var k = 0;
        while (x < s.width) {
          final bw = 22.0 + (k * 13) % 26;
          final bh = s.height * (0.2 + ((k * 37) % 30) / 100);
          canvas.drawRect(Rect.fromLTWH(x, s.height - bh, bw - 3, bh), fill);
          x += bw;
          k++;
        }
      case ArenaMotif.power:
        canvas.drawCircle(Offset(s.width / 2, s.height / 2), s.height * .32, line);
        canvas.drawCircle(Offset(s.width / 2, s.height / 2), s.height * .18, fill);
      case ArenaMotif.space:
        final star = Paint()..color = Colors.white.withValues(alpha: 0.5);
        for (var i = 0; i < 40; i++) {
          canvas.drawCircle(Offset((i * 73 % 100) / 100 * s.width, (i * 37 % 100) / 100 * s.height), (i % 3) * .5 + .4, star);
        }
      case ArenaMotif.garage:
        for (var i = 1; i < 5; i++) {
          final x = s.width * i / 5;
          canvas.drawLine(Offset(x, s.height * .25), Offset(x, s.height * .85), line);
        }
      case ArenaMotif.house:
        final roof = Path()
          ..moveTo(s.width * .1, s.height * .5)
          ..lineTo(s.width * .5, s.height * .08)
          ..lineTo(s.width * .9, s.height * .5);
        canvas.drawPath(roof, line);
      case ArenaMotif.table:
        canvas.drawOval(Rect.fromCenter(center: Offset(s.width / 2, s.height / 2), width: s.width * .7, height: s.height * .55), fill);
        canvas.drawOval(Rect.fromCenter(center: Offset(s.width / 2, s.height / 2), width: s.width * .7, height: s.height * .55), line);
      case ArenaMotif.map:
        final p = Path()..moveTo(s.width * .12, s.height * .7);
        p.cubicTo(s.width * .25, s.height * .2, s.width * .45, s.height * .9, s.width * .52, s.height * .65);
        p.cubicTo(s.width * .6, s.height * .3, s.width * .8, s.height * .2, s.width * .88, s.height * .62);
        canvas.drawPath(p, line..strokeWidth = 2..color = Colors.white.withValues(alpha: 0.3));
      case ArenaMotif.stage:
        canvas.drawRect(Rect.fromLTWH(0, s.height * .7, s.width, s.height * .3), fill);
        for (var i = 0; i < 5; i++) {
          final x = s.width * (i + .5) / 5;
          final beam = Path()..moveTo(x, 0)..lineTo(x - 20, s.height * .7)..lineTo(x + 20, s.height * .7)..close();
          canvas.drawPath(beam, Paint()..color = Colors.white.withValues(alpha: 0.04));
        }
    }
  }

  @override
  bool shouldRepaint(_MotifPainter old) => old.motif != motif;
}
