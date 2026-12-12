import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import '../app/game_setup.dart';
import '../app/theme.dart';
import '../core/catalog.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import '../widgets/sprites.dart';
import 'game_flow.dart';

/// Kategori seçimi: konu grupları, her grupta 2×2 dört kapak ve kendi
/// yüzey rengi. Arama, referans videodaki gibi sol altta yüzen "Ara"
/// düğmesiyle açılır; aşağı inince sağ üstte "Başa dön" belirir.
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key, required this.catalog, this.onPick, this.title, this.subtitle});
  final Catalog catalog;

  /// Verilirse kategori seçimi oyun başlatmak yerine buna gider (tekli modlar).
  final ValueChanged<Category>? onPick;
  final String? title, subtitle;

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  final _scroll = ScrollController();
  bool _showTop = false;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final v = _scroll.offset > 600;
      if (v != _showTop) setState(() => _showTop = v);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _open(Category c) => widget.onPick != null ? widget.onPick!(c) : startWithCategory(context, widget.catalog, c);

  @override
  Widget build(BuildContext context) {
    final cat = widget.catalog;
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: EmuColors.page,
      body: Stack(
        children: [
          // Üstteki kırmızı başlık sabit; yalnızca altındaki liste kayar.
          Column(
            children: [
              _Header(onEdit: () => Navigator.of(context).pop(), title: widget.title, subtitle: widget.subtitle),
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: CustomScrollView(
                    controller: _scroll,
                    slivers: [
                      for (final g in cat.groupInfo)
                        SliverToBoxAdapter(
                          child: _GroupSection(
                            group: g,
                            categories: cat.featured(g),
                            total: cat.inGroup(g.name).length,
                            onOpen: _open,
                            onAll: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => GroupScreen(catalog: cat, group: g, onOpen: _open),
                              ),
                            ),
                          ),
                        ),
                      SliverToBoxAdapter(child: SizedBox(height: 90 + pad.bottom)),
                    ],
                  ),
                ),
                    ),
          // Başa dön: sağ üstte, listenin başında
          Positioned(
            top: 10,
            right: 16,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 220),
              offset: _showTop ? Offset.zero : const Offset(0, -2),
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 220),
                opacity: _showTop ? 1 : 0,
                child: _FloatButton(
                  sprite: 'up',
                  label: L('Başa dön'),
                  onTap: () =>
                      _scroll.animateTo(0, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic),
                ),
              ),
            ),
          ),
                  ],
                ),
              ),
            ],
          ),
          // Ara (sol alt)
          Positioned(
            left: 16,
            bottom: 16 + pad.bottom,
            child: _FloatButton(sprite: 'search', label: L('Ara'), big: true, onTap: () => setState(() => _searching = true)),
          ),
          if (_searching)
            Positioned.fill(
              child: _SearchOverlay(
                catalog: cat,
                onClose: () => setState(() => _searching = false),
                onOpen: (c) {
                  setState(() => _searching = false);
                  _open(c);
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onEdit, this.title, this.subtitle});
  final VoidCallback onEdit;
  final String? title, subtitle;

  @override
  Widget build(BuildContext context) {
    final g = GameSetup.instance;
    return TexturedSurface(
      theme: const GroupTheme(Color(0xFF6B1424), Color(0xFF3A0710), Color(0xFFE3A0AA), Color(0xFF2A050C)),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Material(
                    color: const Color(0x33000000),
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: L('Geri'),
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const EmuLogo(size: 34),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title ?? L('Kategoriler'),
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: TextStyle(color: EmuColors.bordoSheen, fontSize: 13.5, fontWeight: FontWeight.w600),
                )
              else
                Semantics(
                  button: true,
                  label: Lf('Kurulumu düzenle: {0}', {'0': g.summary}),
                  child: Material(
                    color: const Color(0x2E000000),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: onEdit,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PixelIcon(Icons.tune_rounded, size: 17, color: EmuColors.bordoSheen),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                g.summary,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              L('Düzenle'),
                              style: TextStyle(
                                color: EmuColors.bordoSheen,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bir konu grubunun bölümü: kendi yüzeyi, başlık, kısa açıklama, 2×2 kapak.
class _GroupSection extends StatelessWidget {
  const _GroupSection({
    required this.group,
    required this.categories,
    required this.total,
    required this.onOpen,
    required this.onAll,
  });
  final CategoryGroup group;
  final List<Category> categories;
  final int total;
  final ValueChanged<Category> onOpen;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final theme = GroupTheme.of(group.palette);
    return TexturedSurface(
      theme: theme,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        L(group.name).toUpperCase(),
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: 0.6),
                      ),
                      if (group.desc.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            L(group.desc),
                            style: TextStyle(color: theme.accent.withValues(alpha: 0.85), fontSize: 13),
                          ),
                        ),
                    ],
                  ),
                ),
                if (total > categories.length)
                  TextButton(
                    onPressed: onAll,
                    style: TextButton.styleFrom(
                      foregroundColor: theme.accent,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(Lf('Tümünü gör ({0})', {'0': total}), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                        const Icon(Icons.chevron_right_rounded, size: 18),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            CoverGrid(categories: categories, theme: theme, onOpen: onOpen),
          ],
        ),
      ),
    );
  }
}

/// İki sütunlu kapak ızgarası (ana sayfa, "Tümünü gör" ve arama ortak).
class CoverGrid extends StatelessWidget {
  const CoverGrid({super.key, required this.categories, required this.onOpen, this.theme, this.catalog});
  final List<Category> categories;
  final ValueChanged<Category> onOpen;
  final GroupTheme? theme;
  final Catalog? catalog;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final cols = w >= 900
        ? 4
        : w >= 600
        ? 3
        : 2;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 0.8,
      ),
      itemCount: categories.length,
      itemBuilder: (_, i) {
        final c = categories[i];
        final t = theme ?? GroupTheme.of(catalog?.groupOf(c.group)?.palette ?? 'bordo');
        return CategoryCover(category: c, theme: t, onTap: () => onOpen(c));
      },
    );
  }
}

/// "Tümünü gör": grubun bütün kategorileri, aynı yüzeyde.
class GroupScreen extends StatelessWidget {
  const GroupScreen({super.key, required this.catalog, required this.group, required this.onOpen});
  final Catalog catalog;
  final CategoryGroup group;
  final ValueChanged<Category> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = GroupTheme.of(group.palette);
    return Scaffold(
      backgroundColor: theme.bottom,
      appBar: AppBar(
        backgroundColor: theme.top,
        title: Text(L(group.name), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19)),
      ),
      body: TexturedSurface(
        theme: theme,
        child: ListView(
          padding: EdgeInsets.fromLTRB(18, 16, 18, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            if (group.desc.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(L(group.desc), style: TextStyle(color: theme.accent)),
              ),
            CoverGrid(categories: catalog.inGroup(group.name), theme: theme, onOpen: onOpen),
          ],
        ),
      ),
    );
  }
}

class _FloatButton extends StatelessWidget {
  const _FloatButton({required this.sprite, required this.label, required this.onTap, this.big = false});
  final bool big;

  /// EmuAstro tarzı ikon (varsa [icon] yerine).
  final String sprite;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xF21C1B22),
    elevation: 6,
    shadowColor: Colors.black,
    shape: const StadiumBorder(side: BorderSide(color: Color(0x33FFFFFF))),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: big ? const EdgeInsets.fromLTRB(18, 14, 24, 14) : const EdgeInsets.fromLTRB(12, 9, 16, 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Sprite(sprite, size: big ? 32 : 24, cells: 16, shadow: false),
            SizedBox(width: big ? 8 : 6),
            Text(label, style: TextStyle(fontWeight: FontWeight.w800, fontSize: big ? 18 : 14)),
          ],
        ),
      ),
    ),
  );
}

/// Arama katmanı: ana liste altta korunur, kapatınca aynı konuma dönülür.
class _SearchOverlay extends StatefulWidget {
  const _SearchOverlay({required this.catalog, required this.onClose, required this.onOpen});
  final Catalog catalog;
  final VoidCallback onClose;
  final ValueChanged<Category> onOpen;

  @override
  State<_SearchOverlay> createState() => _SearchOverlayState();
}

class _SearchOverlayState extends State<_SearchOverlay> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = normalizeTr(_q.trim());
    final res = q.isEmpty
        ? const <Category>[]
        : widget.catalog.categories
              .where(
                (c) =>
                    normalizeTr(c.title).contains(q) ||
                    normalizeTr(c.coverTitle).contains(q) ||
                    normalizeTr(c.group).contains(q),
              )
              .toList();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onClose();
      },
      child: Material(
        color: EmuColors.page.withValues(alpha: 0.97),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        autofocus: true,
                        onChanged: (v) => setState(() => _q = v),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: L('Kategori ara'),
                          prefixIcon: PixelIcon(Icons.search_rounded, color: EmuColors.gold),
                          isDense: true,
                        ),
                      ),
                    ),
                    TextButton(onPressed: widget.onClose, child: Text(L('Kapat'))),
                  ],
                ),
              ),
              Expanded(
                child: q.isEmpty
                    ? Center(
                        child: Text(L('Kategori ya da konu adı yaz.'), style: TextStyle(color: EmuColors.grey)),
                      )
                    : res.isEmpty
                    ? Center(
                        child: Text(L('Bu aramayla eşleşen kategori yok.'), style: TextStyle(color: EmuColors.grey)),
                      )
                    : ListView(
                        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(Lf('{0} sonuç', {'0': res.length}), style: TextStyle(color: EmuColors.grey)),
                          ),
                          CoverGrid(categories: res, catalog: widget.catalog, onOpen: widget.onOpen),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
