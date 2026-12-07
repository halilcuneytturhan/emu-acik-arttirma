import 'dart:math';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../app/sfx.dart';
import '../app/theme.dart';
import '../core/models.dart';
import '../creator/creator_hud.dart';
import '../widgets/auction_widgets.dart';
import 'mode_scaffold.dart';

/// "1'den 10'a sırala": kategoriden rastgele 10 seçenek tek tek gelir,
/// oyuncu her birini görmeden sıradakileri bilmeden 1-10 arası bir yere
/// koyar. Yer seçildikten sonra değiştirilemez.
class RankScreen extends StatefulWidget {
  const RankScreen({super.key, required this.category, this.seed});
  final Category category;
  final int? seed;

  static const slots = 10;

  @override
  State<RankScreen> createState() => _RankScreenState();
}

class _RankScreenState extends State<RankScreen> {
  late List<Item> _queue;
  final _placed = List<Item?>.filled(RankScreen.slots, null);
  int _index = 0;
  int? _flash;

  @override
  void initState() {
    super.initState();
    _deal();
  }

  void _deal() {
    final items = [...widget.category.items]..shuffle(Random(widget.seed));
    _queue = items.take(RankScreen.slots).toList();
    _placed.fillRange(0, RankScreen.slots, null);
    _index = 0;
    _flash = null;
  }

  bool get _done => _index >= _queue.length;
  Item? get _current => _done ? null : _queue[_index];

  void _place(int slot) {
    final it = _current;
    if (it == null || _placed[slot] != null) return;
    Sfx.instance.toss();
    setState(() {
      _placed[slot] = it;
      _flash = slot;
      _index++;
    });
  }

  void _share() {
    final lines = [
      '${widget.category.title} — benim 1\'den 10\'a sıralamam:',
      for (var i = 0; i < RankScreen.slots; i++) '${i + 1}. ${_placed[i]?.name ?? '-'}',
      '',
      '#EmuAcikArtirma',
    ];
    SharePlus.instance.share(ShareParams(text: lines.join('\n')));
  }

  @override
  Widget build(BuildContext context) {
    final cur = _current;
    final w = MediaQuery.sizeOf(context).width;
    final art = (w * 0.34).clamp(96.0, 150.0);
    return ModeScaffold(
      title: '1\'DEN 10\'A',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
        child: Column(
          children: [
            OutlinedLabel(widget.category.title, size: 13, color: const Color(0xDDFFFFFF), align: TextAlign.center),
            const SizedBox(height: 10),
            // Sıradaki seçenek
            SizedBox(
              height: art + 34,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (c, a) => ScaleTransition(
                  scale: Tween(begin: 0.85, end: 1.0).animate(a),
                  child: FadeTransition(opacity: a, child: c),
                ),
                child: cur == null
                    ? Column(
                        key: const ValueKey('done'),
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const OutlinedLabel('SIRALAMA TAMAM', size: 24, align: TextAlign.center),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              ModePill(label: 'TEKRAR', onTap: () => setState(_deal)),
                              const SizedBox(width: 10),
                              ModePill(label: 'PAYLAŞ', onTap: _share, gold: true),
                            ],
                          ),
                        ],
                      )
                    : Column(
                        key: ValueKey(cur.id),
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: art,
                                height: art,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.white, width: 2),
                                    boxShadow: const [
                                      BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 4)),
                                    ],
                                  ),
                                  child: LotArt(item: cur, category: widget.category, mystery: false, radius: 6),
                                ),
                              ),
                              const SizedBox(width: 12),
                              OutlinedLabel('${_index + 1}/${_queue.length}', size: 22),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: w * 0.8),
                            child: OutlinedLabel(cur.name, size: 17, align: TextAlign.center),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 10),
            if (cur != null)
              const OutlinedLabel('Bir yer seç', size: 12, color: Color(0xBBFFFFFF), align: TextAlign.center),
            const SizedBox(height: 6),
            // 1..10 yerleri
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  final h = (c.maxHeight / RankScreen.slots).clamp(26.0, 46.0);
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      for (var i = 0; i < RankScreen.slots; i++)
                        _RankRow(
                          height: h,
                          rank: i + 1,
                          item: _placed[i],
                          open: cur != null && _placed[i] == null,
                          flash: _flash == i,
                          onTap: () => _place(i),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({
    required this.height,
    required this.rank,
    required this.item,
    required this.open,
    required this.flash,
    required this.onTap,
  });
  final double height;
  final int rank;
  final Item? item;
  final bool open, flash;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final size = (height * 0.5).clamp(13.0, 19.0);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: open ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        height: height,
        margin: const EdgeInsets.symmetric(vertical: 1),
        padding: const EdgeInsets.only(left: 10, right: 8),
        decoration: BoxDecoration(
          color: flash
              ? EmuColors.gold.withValues(alpha: 0.28)
              : (open ? const Color(0x14FFFFFF) : const Color(0x00000000)),
          borderRadius: BorderRadius.circular(10),
          border: Border(left: BorderSide(color: open ? EmuColors.gold : const Color(0x66FFFFFF), width: 2.5)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: size * 1.7,
              child: OutlinedLabel('$rank.', size: size, align: TextAlign.right),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: item != null
                  ? OutlinedLabel(item!.name, size: size)
                  : const Align(alignment: Alignment.centerLeft, child: _Dashes()),
            ),
          ],
        ),
      ),
    );
  }
}

class _Dashes extends StatelessWidget {
  const _Dashes();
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

/// Tekli mod ekranlarının düğmesi.
class ModePill extends StatelessWidget {
  const ModePill({super.key, required this.label, required this.onTap, this.gold = false});
  final String label;
  final VoidCallback onTap;
  final bool gold;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
      decoration: BoxDecoration(
        color: gold ? EmuColors.gold : const Color(0x99000000),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.8), width: 1.6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w900,
          letterSpacing: 1,
          color: gold ? const Color(0xFF1A1400) : Colors.white,
        ),
      ),
    ),
  );
}
