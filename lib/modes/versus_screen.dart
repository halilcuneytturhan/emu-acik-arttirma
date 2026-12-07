import 'dart:math';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../app/sfx.dart';
import '../app/theme.dart';
import '../core/catalog.dart';
import '../core/models.dart';
import '../creator/creator_hud.dart';
import '../widgets/auction_widgets.dart';
import 'mode_scaffold.dart';
import 'rank_screen.dart';

/// Turnuva havuzu: bir grubun ya da tüm kataloğun seçenekleri, aynı isim
/// bir kez sayılır.
List<Item> versusPool(Catalog catalog, String? group) {
  final seen = <String>{};
  return [
    for (final c in catalog.categories)
      if (group == null || c.group == group)
        for (final it in c.items)
          if (seen.add(it.name.toLowerCase())) it,
  ];
}

const kVersusSizes = [32, 64, 128, 256];

String roundName(int n) => switch (n) {
  2 => 'FİNAL',
  4 => 'YARI FİNAL',
  8 => 'ÇEYREK FİNAL',
  _ => 'SON $n',
};

/// "O mu bu mu": eleme turnuvası. Her ekranda iki seçenek gelir, seçilen
/// bir üst tura çıkar; tek seçenek kalınca şampiyon olur.
class VersusScreen extends StatefulWidget {
  const VersusScreen({
    super.key,
    required this.catalog,
    required this.pool,
    required this.size,
    required this.title,
    this.seed,
  });
  final Catalog catalog;
  final List<Item> pool;
  final int size;
  final String title;
  final int? seed;

  @override
  State<VersusScreen> createState() => _VersusScreenState();
}

class _VersusScreenState extends State<VersusScreen> {
  late List<Item> _round;
  final _next = <Item>[];
  int _pair = 0;
  int? _picked;
  final _history = <List<Item>>[];

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    final p = [...widget.pool]..shuffle(Random(widget.seed));
    _round = p.take(widget.size).toList();
    _next.clear();
    _pair = 0;
    _picked = null;
    _history.clear();
  }

  Item? get _champion => _round.length == 1 ? _round.first : null;

  Future<void> _choose(int side) async {
    if (_picked != null || _champion != null) return;
    Sfx.instance.toss();
    setState(() => _picked = side);
    await Future<void>.delayed(const Duration(milliseconds: 280));
    if (!mounted) return;
    setState(() {
      _next.add(_round[_pair * 2 + side]);
      _picked = null;
      _pair++;
      if (_pair * 2 >= _round.length) {
        _history.add(_round);
        _round = [..._next];
        _next.clear();
        _pair = 0;
      }
    });
  }

  Category _cat(Item it) => widget.catalog.category(it.categoryId)!;

  void _share() {
    final c = _champion!;
    SharePlus.instance.share(
      ShareParams(
        text: '${widget.title} — ${widget.size}\'lik O mu bu mu turnuvamın şampiyonu: ${c.name} 🏆\n#EmuAcikArtirma',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final champ = _champion;
    return ModeScaffold(
      title: 'O MU BU MU',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        child: champ != null ? _championView(champ) : _duel(),
      ),
    );
  }

  Widget _duel() {
    final a = _round[_pair * 2], b = _round[_pair * 2 + 1];
    final total = _round.length ~/ 2;
    return Column(
      children: [
        OutlinedLabel('${roundName(_round.length)} · ${_pair + 1}/$total', size: 18, align: TextAlign.center),
        const SizedBox(height: 4),
        OutlinedLabel(widget.title, size: 12, color: const Color(0xBBFFFFFF), align: TextAlign.center),
        const SizedBox(height: 4),
        // İlerleme çubuğu
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: _pair / total,
            minHeight: 4,
            backgroundColor: const Color(0x33FFFFFF),
            color: EmuColors.gold,
          ),
        ),
        const Spacer(),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _option(a, 0)),
            const SizedBox(width: 12),
            Expanded(child: _option(b, 1)),
          ],
        ),
        const Spacer(),
      ],
    );
  }

  Widget _option(Item it, int side) {
    final chosen = _picked == side, lost = _picked != null && _picked != side;
    return GestureDetector(
      onTap: () => _choose(side),
      child: AnimatedScale(
        duration: const Duration(milliseconds: 220),
        scale: chosen ? 1.06 : (lost ? 0.92 : 1),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 220),
          opacity: lost ? 0.35 : 1,
          child: Column(
            children: [
              AspectRatio(
                aspectRatio: 0.82,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: chosen ? EmuColors.gold : Colors.white, width: chosen ? 3.5 : 2),
                    boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 12, offset: Offset(0, 5))],
                  ),
                  child: LotArt(item: it, category: _cat(it), mystery: false, radius: 12),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedLabel(it.name, size: 16, align: TextAlign.center),
              OutlinedLabel(_cat(it).coverTitle, size: 11, color: const Color(0xAAFFFFFF), align: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }

  Widget _championView(Item c) {
    final w = MediaQuery.sizeOf(context).width;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const OutlinedLabel('ŞAMPİYON', size: 28, color: Color(0xFFF2C94C), align: TextAlign.center),
        const SizedBox(height: 14),
        SizedBox(
          width: w * 0.55,
          child: AspectRatio(
            aspectRatio: 0.82,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: EmuColors.gold, width: 3.5),
                boxShadow: [BoxShadow(color: EmuColors.gold.withValues(alpha: 0.45), blurRadius: 30)],
              ),
              child: LotArt(item: c, category: _cat(c), mystery: false, radius: 13),
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedLabel(c.name, size: 24, align: TextAlign.center),
        if (_history.isNotEmpty) ...[
          const SizedBox(height: 4),
          OutlinedLabel(
            'Finalde: ${_history.last.firstWhere((x) => x != c).name}',
            size: 13,
            color: const Color(0xBBFFFFFF),
            align: TextAlign.center,
          ),
        ],
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ModePill(label: 'TEKRAR', onTap: () => setState(_start)),
            const SizedBox(width: 10),
            ModePill(label: 'PAYLAŞ', onTap: _share, gold: true),
          ],
        ),
      ],
    );
  }
}
