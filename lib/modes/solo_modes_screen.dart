import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/catalog.dart';
import '../core/models.dart';
import '../screens/categories_screen.dart';
import '../widgets/common.dart';
import '../widgets/sprites.dart';
import 'mode_scaffold.dart';
import 'rank_screen.dart';
import 'versus_screen.dart';

/// 1'den 10'a: kategori seçimi mevcut kategori ekranıyla yapılır.
void openRankMode(BuildContext context, Catalog catalog) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (ctx) => CategoriesScreen(
      catalog: catalog,
      title: '1\'den 10\'a',
      subtitle: 'Bir kategori seç: 10 seçenek tek tek gelecek, her birini sıralamaya yerleştir.',
      onPick: (c) => Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => RankScreen(category: c))),
    ),
  ),
);

/// O mu bu mu: havuz (grup ya da tümü) ve turnuva boyutu seçimi.
class VersusSetupScreen extends StatefulWidget {
  const VersusSetupScreen({super.key, required this.catalog, this.initialGroup});
  final Catalog catalog;

  /// Ana ekranda bir gruptan gelindiyse o grup seçili açılır.
  final String? initialGroup;

  @override
  State<VersusSetupScreen> createState() => _VersusSetupScreenState();
}

class _VersusSetupScreenState extends State<VersusSetupScreen> {
  late String? _group = widget.initialGroup; // null = tüm kategoriler
  int _size = 32;

  Catalog get c => widget.catalog;

  static String _short(String n) => switch (n) {
    'Hayvanlar ve Yaratıklar' => 'HAYVANLAR',
    'Kahramanlar ve Güçler' => 'KAHRAMANLAR',
    'Dizi, Film ve Oyun Karakterleri' => 'DİZİ & FİLM',
    'Hayatta Kalma ve Ekip Kurma' => 'HAYATTA KALMA',
    'Araçlar ve Yaşam' => 'ARAÇLAR',
    'Gezi ve Diğer' => 'GEZİ & DİĞER',
    _ => n.replaceAll(' ve ', ' & ').toUpperCase(),
  };

  String _sprite(CategoryGroup g) {
    final n = g.name.toLowerCase();
    if (n.contains('hayvan')) return 'paw';
    if (n.contains('dizi') || n.contains('film')) return 'film';
    final f = c.featured(g);
    final lead = f.isNotEmpty ? f.first : c.inGroup(g.name).first;
    return spriteForCategory(lead.id, lead.arena);
  }

  @override
  Widget build(BuildContext context) {
    final pool = versusPool(c, _group);
    if (_size > pool.length) {
      final fit = kVersusSizes.where((s) => s <= pool.length);
      _size = fit.isEmpty ? kVersusSizes.first : fit.last;
    }
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: homeTheme.bottom,
      body: TexturedSurface(
        theme: homeTheme,
        child: Column(
          children: [
            SizedBox(height: pad.top + 4),
            const ModeHeader(title: 'O mu bu mu', subtitle: 'İkisinden birini seç, şampiyon kalana kadar'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  _card(
                    icon: Icons.grid_view_rounded,
                    title: 'HAVUZ',
                    trailing: '${pool.length} seçenek',
                    child: Column(
                      children: [
                        _allTile(),
                        const SizedBox(height: 10),
                        for (var row = 0; row < (c.groupInfo.length / 4).ceil(); row++) ...[
                          if (row > 0) const SizedBox(height: 8),
                          Row(
                            children: [
                              for (var col = 0; col < 4; col++) ...[
                                if (col > 0) const SizedBox(width: 8),
                                Expanded(
                                  child: AspectRatio(
                                    aspectRatio: 0.86,
                                    child: row * 4 + col < c.groupInfo.length
                                        ? _groupTile(c.groupInfo[row * 4 + col])
                                        : const SizedBox(),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _card(
                    icon: Icons.emoji_events_rounded,
                    title: 'TURNUVA',
                    trailing: '${_size - 1} eşleşme',
                    child: Row(
                      children: [
                        for (final s in kVersusSizes) ...[
                          if (s != kVersusSizes.first) const SizedBox(width: 8),
                          Expanded(child: _sizeTile(s, enabled: s <= pool.length)),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 14 + pad.bottom),
              child: SizedBox(
                width: double.infinity,
                child: ModeButton(
                  primary: true,
                  icon: Icons.play_arrow_rounded,
                  label: 'BAŞLAT · $_size',
                  onTap: pool.length >= _size
                      ? () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                VersusScreen(catalog: c, pool: pool, size: _size, title: _group ?? 'Tüm kategoriler'),
                          ),
                        )
                      : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card({required IconData icon, required String title, required String trailing, required Widget child}) =>
      Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        decoration: cardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                PixelIcon(icon, color: EmuColors.gold, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: 1.2),
                  ),
                ),
                Text(
                  trailing,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: EmuColors.gold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      );

  Widget _selectable({required bool on, required VoidCallback onTap, required Widget child, required Color color}) =>
      Material(
        color: color,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        child: InkWell(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: on ? EmuColors.gold : const Color(0x00000000), width: 2.5),
            ),
            child: child,
          ),
        ),
      );

  Widget _allTile() {
    final on = _group == null;
    return _selectable(
      on: on,
      color: const Color(0x40000000),
      onTap: () => setState(() => _group = null),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            const PixelIcon(Icons.public_rounded, color: EmuColors.gold, size: 22),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'TÜM KATEGORİLER',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 0.6),
              ),
            ),
            Text(
              '${versusPool(c, null).length}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }

  Widget _groupTile(CategoryGroup g) {
    final theme = GroupTheme.of(g.palette);
    final n = versusPool(c, g.name).length;
    return _selectable(
      on: _group == g.name,
      color: theme.surface,
      onTap: () => setState(() => _group = g.name),
      child: Stack(
        fit: StackFit.expand,
        children: [
          LayoutBuilder(
            builder: (_, b) => Align(
              alignment: const Alignment(0, -0.5),
              child: Sprite(_sprite(g), size: b.maxWidth * 0.48, cells: 24),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00000000), Color(0xCC000000)],
                stops: [0.4, 1],
              ),
            ),
          ),
          Positioned(
            left: 6,
            right: 6,
            bottom: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _short(g.name),
                    maxLines: 1,
                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                ),
                Text(
                  '$n',
                  style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: theme.accent),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sizeTile(int s, {required bool enabled}) {
    final on = _size == s;
    return Opacity(
      opacity: enabled ? 1 : 0.3,
      child: _selectable(
        on: on,
        color: on ? EmuColors.gold.withValues(alpha: 0.22) : const Color(0x40000000),
        onTap: enabled ? () => setState(() => _size = s) : () {},
        child: SizedBox(
          height: 54,
          child: Center(
            child: Text(
              '$s',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}
