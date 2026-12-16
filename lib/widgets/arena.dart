import '../l10n/lang.dart';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/models.dart';
import '../game/lineup.dart';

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

enum ArenaMotif {
  pitch,
  board,
  wild,
  ocean,
  sky,
  city,
  power,
  haunted,
  camp,
  space,
  kingdom,
  garage,
  house,
  table,
  map,
  stage,
}

// Halısaha: forvet, iki kanat, defans, kaleci.
const _cross = [Offset(.5, .17), Offset(.2, .42), Offset(.8, .42), Offset(.5, .62), Offset(.5, .86)];
const _row = [Offset(.14, .55), Offset(.32, .4), Offset(.5, .55), Offset(.68, .4), Offset(.86, .55)];
const _ring = [Offset(.5, .2), Offset(.82, .42), Offset(.7, .8), Offset(.3, .8), Offset(.18, .42)];
const _grid = [Offset(.22, .3), Offset(.5, .3), Offset(.78, .3), Offset(.35, .72), Offset(.65, .72)];
const _route = [Offset(.12, .7), Offset(.32, .35), Offset(.52, .65), Offset(.72, .3), Offset(.88, .62)];

ArenaSpec arenaFor(String type) => switch (type) {
  'pitch' => ArenaSpec(
    L('Futbol sahası'),
    [Color(0xFF2E8B4E), Color(0xFF17592F)],
    _cross,
    ['Yıldız', L('Sol kanat'), L('Sağ kanat'), L('Merkez'), L('Arka hat')],
    ArenaMotif.pitch,
  ),
  'tournament' => ArenaSpec(
    L('Turnuva panosu'),
    [Color(0xFF34497A), Color(0xFF151F38)],
    _grid,
    ['1. torba', L('2. torba'), L('3. torba'), L('4. torba'), L('5. torba')],
    ArenaMotif.board,
  ),
  'board' => ArenaSpec(
    L('Kurul panosu'),
    [Color(0xFF3A3640), Color(0xFF141318)],
    _grid,
    ['Koltuk 1', L('Koltuk 2'), L('Koltuk 3'), L('Koltuk 4'), L('Koltuk 5')],
    ArenaMotif.board,
  ),
  'team' => ArenaSpec(
    L('Ekip alanı'),
    [Color(0xFF6C51A8), Color(0xFF34245E)],
    _row,
    ['1', '2', '3', '4', '5'],
    ArenaMotif.stage,
  ),
  'wild' => ArenaSpec(
    L('Doğal yaşam'),
    [Color(0xFF7A8B3A), Color(0xFF3F4A1C)],
    _ring,
    ['Tepe', L('Göl kıyısı'), L('Orman'), L('Ova'), L('Kayalık')],
    ArenaMotif.wild,
  ),
  'ocean' => ArenaSpec(
    L('Okyanus'),
    [Color(0xFF1E6FA0), Color(0xFF0B2E4A)],
    _ring,
    [L('Yüzey'), L('Resif'), L('Derinlik'), L('Açık deniz'), L('Kıyı')],
    ArenaMotif.ocean,
  ),
  'sky' => ArenaSpec(
    L('Gökyüzü'),
    [Color(0xFF5C8FC4), Color(0xFF233E66)],
    _ring,
    ['Zirve', L('Bulutlar'), L('Rüzgâr'), L('Vadi'), L('Uçurum')],
    ArenaMotif.sky,
  ),
  'realm' => ArenaSpec(
    L('Efsane diyarı'),
    [Color(0xFF4A378A), Color(0xFF1C1238)],
    _ring,
    ['Kule', L('Mağara'), L('Orman'), L('Göl'), L('Dağ')],
    ArenaMotif.kingdom,
  ),
  'city' => ArenaSpec(
    L('Şehir'),
    [Color(0xFF34497A), Color(0xFF0E1428)],
    _row,
    ['Çatı', L('Kule'), L('Meydan'), L('Köprü'), L('Liman')],
    ArenaMotif.city,
  ),
  'power' => ArenaSpec(
    L('Güç yuvaları'),
    [Color(0xFF861C31), Color(0xFF3A0710)],
    _ring,
    [L('Ana güç'), L('Destek'), L('Koruma'), L('Hareket'), L('Gizli')],
    ArenaMotif.power,
  ),
  'haunted' => ArenaSpec(
    L('Korku evi'),
    [Color(0xFF26252B), Color(0xFF0E0C10)],
    _grid,
    ['Çatı katı', L('Koridor'), L('Bodrum'), L('Bahçe'), L('Ayna')],
    ArenaMotif.haunted,
  ),
  'camp' => ArenaSpec(
    L('Kamp alanı'),
    [Color(0xFFC79A4E), Color(0xFF805C26)],
    _ring,
    ['Çadır', L('Ateş'), L('Su'), L('Erzak'), L('Gözcü')],
    ArenaMotif.camp,
  ),
  'space' => ArenaSpec(
    L('Uzay üssü'),
    [Color(0xFF1B1F3B), Color(0xFF05060F)],
    _ring,
    ['Komuta', L('Laboratuvar'), L('Sera'), L('Hangar'), L('Anten')],
    ArenaMotif.space,
  ),
  'kingdom' => ArenaSpec(
    L('Krallık'),
    [Color(0xFF8A2234), Color(0xFF3A0710)],
    _grid,
    ['Taht', L('Sur'), L('Hazine'), L('Meydan'), L('Kule')],
    ArenaMotif.kingdom,
  ),
  'garage' => ArenaSpec(
    L('Garaj'),
    [Color(0xFF3A3940), Color(0xFF141318)],
    _row,
    ['Bölme 1', L('Bölme 2'), L('Bölme 3'), L('Bölme 4'), L('Bölme 5')],
    ArenaMotif.garage,
  ),
  'house' => ArenaSpec(
    L('Ev'),
    [Color(0xFFB0832A), Color(0xFF5E3F12)],
    _grid,
    ['Salon', L('Mutfak'), L('Bahçe'), L('Çatı'), L('Oda')],
    ArenaMotif.house,
  ),
  'gameroom' => ArenaSpec(
    L('Oyun odası'),
    [Color(0xFF4C3585), Color(0xFF1C1238)],
    _grid,
    ['Duvar', L('Köşe'), L('Orta'), L('Masa'), L('Koltuk')],
    ArenaMotif.house,
  ),
  'table' => ArenaSpec(
    L('Sofra'),
    [Color(0xFF8E3561), Color(0xFF3A0710)],
    _ring,
    ['Baş köşe', L('Sağ'), L('Ön sağ'), L('Ön sol'), L('Sol')],
    ArenaMotif.table,
  ),
  'dessert' => ArenaSpec(
    L('Servis tepsisi'),
    [Color(0xFFCB76A0), Color(0xFF6E2347)],
    _ring,
    ['Orta', L('Sağ'), L('Ön sağ'), L('Ön sol'), L('Sol')],
    ArenaMotif.table,
  ),
  'map' => ArenaSpec(
    L('Rota'),
    [Color(0xFF2E6E8E), Color(0xFF123247)],
    _route,
    ['1. durak', L('2. durak'), L('3. durak'), L('4. durak'), L('5. durak')],
    ArenaMotif.map,
  ),
  'stage' => ArenaSpec(
    L('Sahne'),
    [Color(0xFF5E1022), Color(0xFF0E0D12)],
    _row,
    ['Açılış', L('İkinci'), L('Ana sahne'), L('Dördüncü'), L('Kapanış')],
    ArenaMotif.stage,
  ),
  _ => ArenaSpec(L('Alan'), [EmuColors.band, EmuColors.bordoDark], _ring, ['1', '2', '3', '4', '5'], ArenaMotif.board),
};

class ArenaView extends StatelessWidget {
  const ArenaView({
    super.key,
    required this.category,
    required this.items,
    required this.color,
    this.highlightLast = false,
    this.lineup,
    this.onSwap,
    this.formation = Formation.diamond,
  });

  /// Futbol kadrosunda halısaha dizilişi.
  final Formation formation;

  final Category category;
  final List<Item> items;
  final Color color;
  final bool highlightLast;

  /// Yuva → seçim sırası (bkz. [resolveLineup]); verilmezse kendiliğinden.
  final List<int>? lineup;

  /// Verilirse seçimler tutulup başka yuvaya sürüklenebilir.
  final void Function(int from, int to)? onSwap;

  @override
  Widget build(BuildContext context) {
    final spec = arenaFor(category.arena);
    final labels = lineupLabels(category, formation) ?? spec.slotLabels;
    final order = lineup ?? resolveLineup(category, items, null, formation);
    final positional = isPositional(category);
    final slots = positional
        ? [for (final (x, y) in formation.positions) Offset(0.12 + 0.76 * x, 0.15 + 0.72 * y)]
        : spec.slots;
    final placed = slotItems(items, order);
    final fresh = highlightLast && items.isNotEmpty ? items.last : null;
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final h = c.maxHeight;
        // Satırlar arası boşluğa sığsın: yuvalar (disk + ad) üst üste binmesin.
        var gap = double.infinity;
        for (var a = 0; a < 5; a++) {
          for (var b = a + 1; b < 5; b++) {
            if ((slots[a].dx - slots[b].dx).abs() * w < (w / 3.4).clamp(76.0, 118.0)) {
              gap = min(gap, (slots[a].dy - slots[b].dy).abs() * h);
            }
          }
        }
        final token = min(h / 5.2, gap - 54).clamp(30.0, 56.0);
        final slotW = (w / 3.4).clamp(76.0, 118.0);
        final slotH = token + 48;
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 16, offset: Offset(0, 6))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: spec.colors,
                      ),
                    ),
                    child: RepaintBoundary(child: CustomPaint(painter: _MotifPainter(spec.motif))),
                  ),
                ),
                // Kontrollü ışık: üstten yumuşak aydınlık, kenarlarda gölge.
                const Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(0, -0.7),
                          radius: 1.15,
                          colors: [Color(0x1FFFFFFF), Color(0x00000000), Color(0x59000000)],
                          stops: [0, 0.55, 1],
                        ),
                      ),
                    ),
                  ),
                ),
                for (var i = 0; i < 5; i++)
                  Positioned(
                    left: (slots[i].dx * w - slotW / 2).clamp(4.0, w - slotW - 4),
                    top: (slots[i].dy * h - slotH / 2).clamp(6.0, h - slotH - 4),
                    width: slotW,
                    child: _dragSlot(
                      i,
                      _Slot(
                        label: labels[i],
                        item: placed[i],
                        color: color,
                        token: token,
                        fresh: fresh != null && placed[i] == fresh,
                        fit: placed[i] == null ? null : slotFit(category, placed[i]!, i, formation),
                      ),
                      placed[i] != null,
                      slotW,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

extension on ArenaView {
  /// Sürükle-bırak: dolu yuva tutulup başka yuvaya bırakılınca yer değişir.
  Widget _dragSlot(int i, Widget slot, bool filled, double width) {
    final swap = onSwap;
    if (swap == null) return slot;
    return DragTarget<int>(
      onWillAcceptWithDetails: (d) => d.data != i,
      onAcceptWithDetails: (d) => swap(d.data, i),
      builder: (context, cand, _) {
        final hover = cand.isNotEmpty;
        final body = AnimatedScale(duration: const Duration(milliseconds: 150), scale: hover ? 1.12 : 1, child: slot);
        if (!filled) return body;
        return LongPressDraggable<int>(
          data: i,
          delay: const Duration(milliseconds: 160),
          feedback: Material(
            type: MaterialType.transparency,
            child: SizedBox(
              width: width,
              child: Transform.scale(scale: 1.1, child: slot),
            ),
          ),
          childWhenDragging: Opacity(opacity: 0.3, child: slot),
          child: body,
        );
      },
    );
  }
}

/// Seçim yeri: yuvarlak işaret (boşken kesikli halka) + altında ad.
class _Slot extends StatelessWidget {
  const _Slot({
    required this.label,
    required this.item,
    required this.color,
    required this.token,
    required this.fresh,
    this.fit,
  });
  final String label;
  final Item? item;
  final Color color;
  final double token;
  final bool fresh;

  /// Mevki uyumu (0..1); düşükse yuvada uyarı görünür.
  final double? fit;

  static String _initials(String n) {
    final parts = n.replaceAll(RegExp(r'\(.*?\)'), '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p.characters.first.toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final filled = item != null;
    final img = item?.image;
    final disc = filled
        ? Container(
            width: token,
            height: token,
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color.lerp(color, Colors.white, 0.25)!, Color.lerp(color, Colors.black, 0.25)!],
              ),
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 8, offset: Offset(0, 3))],
            ),
            child: img != null
                ? Image.asset(img.asset, fit: BoxFit.cover, width: token, height: token)
                : Text(
                    _initials(item!.name),
                    style: TextStyle(color: EmuColors.onGold, fontWeight: FontWeight.w900, fontSize: token * 0.36),
                  ),
          )
        : CustomPaint(
            painter: _DashedRing(),
            child: SizedBox(
              width: token,
              height: token,
              child: Icon(Icons.add_rounded, size: token * 0.4, color: Colors.white.withValues(alpha: 0.45)),
            ),
          );
    final child = Column(
      key: ValueKey(item?.id ?? 'empty-$label'),
      mainAxisSize: MainAxisSize.min,
      children: [
        disc,
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: filled ? const Color(0xB3000000) : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            filled ? item!.name : label,
            maxLines: filled ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: filled ? Colors.white : Colors.white.withValues(alpha: 0.6),
              fontSize: filled ? 11.5 : 10.5,
              fontWeight: filled ? FontWeight.w700 : FontWeight.w500,
              height: 1.15,
            ),
          ),
        ),
      ],
    );
    final badFit = filled && fit != null && fit! < 0.6;
    final labelled = !filled
        ? child
        : Column(
            key: ValueKey('${item!.id}-$label'),
            mainAxisSize: MainAxisSize.min,
            children: [
              child,
              const SizedBox(height: 2),
              Text(
                badFit ? '$label · uyumsuz' : label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: badFit ? const Color(0xFFFF9B9B) : Colors.white.withValues(alpha: 0.55),
                ),
              ),
            ],
          );
    return Semantics(
      label: filled ? '$label: ${item!.name}' : Lf('{0}: boş', {'0': label}),
      child: AnimatedSwitcher(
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
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.75 * v),
                        blurRadius: 24 * v,
                      ),
                    ],
                  ),
                  child: ch,
                ),
                child: labelled,
              )
            : labelled,
      ),
    );
  }
}

class _DashedRing extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final r = Rect.fromLTWH(1, 1, size.width - 2, size.height - 2);
    canvas.drawCircle(r.center, r.width / 2, Paint()..color = const Color(0x2E000000));
    const n = 16;
    for (var i = 0; i < n; i++) {
      final a0 = i * 2 * 3.14159265 / n;
      canvas.drawArc(r, a0, 3.14159265 / n, false, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
        // Biçilmiş çim şeritleri
        const bands = 9;
        for (var i = 0; i < bands; i++) {
          if (i.isEven) {
            canvas.drawRect(
              Rect.fromLTWH(0, s.height * i / bands, s.width, s.height / bands),
              Paint()..color = Colors.white.withValues(alpha: 0.035),
            );
          }
        }
        final pl = Paint()
          ..color = Colors.white.withValues(alpha: 0.42)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
        final r = Rect.fromLTWH(12, 12, s.width - 24, s.height - 24);
        canvas.drawRect(r, pl);
        canvas.drawLine(Offset(r.left, r.center.dy), Offset(r.right, r.center.dy), pl);
        final cr = r.height * 0.13;
        canvas.drawCircle(r.center, cr, pl);
        canvas.drawCircle(r.center, 2.5, Paint()..color = Colors.white.withValues(alpha: 0.5));
        final boxW = r.width * 0.5, boxH = r.height * 0.16;
        final sixW = r.width * 0.24, sixH = r.height * 0.06;
        for (final top in [true, false]) {
          final y = top ? r.top : r.bottom;
          final dir = top ? 1.0 : -1.0;
          canvas.drawRect(
            Rect.fromLTRB(r.center.dx - boxW / 2, top ? y : y - boxH, r.center.dx + boxW / 2, top ? y + boxH : y),
            pl,
          );
          canvas.drawRect(
            Rect.fromLTRB(r.center.dx - sixW / 2, top ? y : y - sixH, r.center.dx + sixW / 2, top ? y + sixH : y),
            pl,
          );
          canvas.drawArc(
            Rect.fromCircle(center: Offset(r.center.dx, y + dir * boxH * 0.72), radius: cr * 0.8),
            top ? 0.65 : 3.14159265 + 0.65,
            3.14159265 - 1.3,
            false,
            pl,
          );
          canvas.drawCircle(
            Offset(r.center.dx, y + dir * boxH * 0.72),
            2,
            Paint()..color = Colors.white.withValues(alpha: 0.5),
          );
        }
      case ArenaMotif.board || ArenaMotif.kingdom || ArenaMotif.haunted:
        for (var i = 1; i < 4; i++) {
          canvas.drawLine(
            Offset(0, s.height * i / 4),
            Offset(s.width, s.height * i / 4),
            line..color = Colors.white.withValues(alpha: 0.07),
          );
        }
      case ArenaMotif.wild || ArenaMotif.camp:
        final p = Path()..moveTo(0, s.height * .55);
        for (var x = 0.0; x <= s.width; x += s.width / 6) {
          p.quadraticBezierTo(x + s.width / 12, s.height * .42, x + s.width / 6, s.height * .55);
        }
        p
          ..lineTo(s.width, s.height)
          ..lineTo(0, s.height)
          ..close();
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
          canvas.drawCircle(
            Offset((i * 73 % 100) / 100 * s.width, (i * 37 % 100) / 100 * s.height),
            (i % 3) * .5 + .4,
            star,
          );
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
        canvas.drawOval(
          Rect.fromCenter(center: Offset(s.width / 2, s.height / 2), width: s.width * .7, height: s.height * .55),
          fill,
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset(s.width / 2, s.height / 2), width: s.width * .7, height: s.height * .55),
          line,
        );
      case ArenaMotif.map:
        final p = Path()..moveTo(s.width * .12, s.height * .7);
        p.cubicTo(s.width * .25, s.height * .2, s.width * .45, s.height * .9, s.width * .52, s.height * .65);
        p.cubicTo(s.width * .6, s.height * .3, s.width * .8, s.height * .2, s.width * .88, s.height * .62);
        canvas.drawPath(
          p,
          line
            ..strokeWidth = 2
            ..color = Colors.white.withValues(alpha: 0.3),
        );
      case ArenaMotif.stage:
        canvas.drawRect(Rect.fromLTWH(0, s.height * .7, s.width, s.height * .3), fill);
        for (var i = 0; i < 5; i++) {
          final x = s.width * (i + .5) / 5;
          final beam = Path()
            ..moveTo(x, 0)
            ..lineTo(x - 20, s.height * .7)
            ..lineTo(x + 20, s.height * .7)
            ..close();
          canvas.drawPath(beam, Paint()..color = Colors.white.withValues(alpha: 0.04));
        }
    }
  }

  @override
  bool shouldRepaint(_MotifPainter old) => old.motif != motif;
}
