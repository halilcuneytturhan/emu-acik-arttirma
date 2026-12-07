import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/catalog.dart';
import '../core/models.dart';
import '../widgets/sprites.dart';
import 'rank_screen.dart';
import 'versus_screen.dart';

/// Tekli modlar: "1'den 10'a sırala" ve "O mu bu mu".
class SoloModesScreen extends StatefulWidget {
  const SoloModesScreen({super.key, required this.catalog});
  final Catalog catalog;

  @override
  State<SoloModesScreen> createState() => _SoloModesScreenState();
}

class _SoloModesScreenState extends State<SoloModesScreen> {
  int _tab = 0;
  String? _group; // null = hepsi
  int _size = 32;

  Catalog get c => widget.catalog;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: EmuColors.page,
    appBar: AppBar(
      backgroundColor: EmuColors.page,
      title: const Text('TEKLİ MODLAR', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3, fontSize: 15)),
      centerTitle: true,
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Row(
            children: [
              Expanded(child: _tabBtn(0, Icons.format_list_numbered_rounded, '1\'den 10\'a', 'Gelenleri sırala')),
              const SizedBox(width: 10),
              Expanded(child: _tabBtn(1, Icons.compare_arrows_rounded, 'O mu bu mu', 'Turnuva')),
            ],
          ),
        ),
        Expanded(child: _tab == 0 ? _rankPicker() : _versusPicker()),
      ],
    ),
  );

  Widget _tabBtn(int i, IconData icon, String title, String sub) {
    final on = _tab == i;
    return GestureDetector(
      onTap: () => setState(() => _tab = i),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        decoration: BoxDecoration(
          color: on ? EmuColors.gold.withValues(alpha: 0.18) : EmuColors.panel,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: on ? EmuColors.gold : EmuColors.line, width: on ? 2 : 1),
        ),
        child: Row(
          children: [
            PixelIcon(icon, size: 22, color: on ? EmuColors.gold : Colors.white70),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                  Text(sub, maxLines: 1, style: const TextStyle(fontSize: 12, color: Colors.white60)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---- 1'den 10'a: kategori seç
  Widget _rankPicker() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
    children: [
      const Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: Text(
          'Kategoriden 10 seçenek tek tek gelir. Sıradakileri bilmeden her birini 1-10 arası bir yere koy; '
          'koyduğun yer değişmez.',
          style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.35),
        ),
      ),
      for (final g in c.groups) ...[
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 6),
          child: Text(
            g.toUpperCase(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 2, color: EmuColors.gold),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final cat in c.inGroup(g)) _chip(cat.coverTitle, () => _openRank(cat))],
        ),
      ],
    ],
  );

  void _openRank(Category cat) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RankScreen(category: cat)));

  // ---- O mu bu mu: havuz ve boyut seç
  Widget _versusPicker() {
    final pool = versusPool(c, _group);
    if (_size > pool.length) {
      final fit = kVersusSizes.where((s) => s <= pool.length);
      _size = fit.isEmpty ? kVersusSizes.first : fit.last;
    }
    final canStart = pool.length >= _size;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        const Text(
          'Her ekranda iki seçenek gelir, birini seç. Kazanan bir üst tura çıkar; sonunda tek şampiyon kalır.',
          style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.35),
        ),
        const SizedBox(height: 16),
        _label('HAVUZ'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _chip('Hepsi (${versusPool(c, null).length})', () => setState(() => _group = null), on: _group == null),
            for (final g in c.groups)
              _chip('$g (${versusPool(c, g).length})', () => setState(() => _group = g), on: _group == g),
          ],
        ),
        const SizedBox(height: 18),
        _label('TURNUVA BOYUTU'),
        Row(
          children: [
            for (final s in kVersusSizes) ...[
              Expanded(child: _sizeBtn(s, enabled: s <= pool.length)),
              if (s != kVersusSizes.last) const SizedBox(width: 8),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Text('${(_size - 1)} eşleşme', style: const TextStyle(color: Colors.white54, fontSize: 12)),
        const SizedBox(height: 22),
        SizedBox(
          height: 54,
          child: FilledButton(
            onPressed: canStart
                ? () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          VersusScreen(catalog: c, pool: pool, size: _size, title: _group ?? 'Tüm kategoriler'),
                    ),
                  )
                : null,
            style: FilledButton.styleFrom(
              backgroundColor: EmuColors.gold,
              foregroundColor: const Color(0xFF1A1400),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            child: Text(
              '$_size\'LİK TURNUVAYI BAŞLAT',
              style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2, fontSize: 15),
            ),
          ),
        ),
      ],
    );
  }

  Widget _label(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      t,
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 2, color: EmuColors.gold),
    ),
  );

  Widget _sizeBtn(int s, {required bool enabled}) {
    final on = _size == s;
    return GestureDetector(
      onTap: enabled ? () => setState(() => _size = s) : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.3,
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? EmuColors.gold : EmuColors.panel,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: on ? EmuColors.gold : EmuColors.line),
          ),
          child: Text(
            '$s',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: on ? const Color(0xFF1A1400) : Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(String label, VoidCallback onTap, {bool on = false}) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: on ? EmuColors.gold.withValues(alpha: 0.2) : EmuColors.panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: on ? EmuColors.gold : EmuColors.line),
      ),
      child: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
    ),
  );
}
