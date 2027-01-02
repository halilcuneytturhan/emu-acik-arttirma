import '../l10n/lang.dart';
import 'package:flutter/material.dart';
import '../app/music.dart';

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

class _CategoriesScreenState extends State<CategoriesScreen> with MusicScreen<CategoriesScreen> {
  @override
  MusicTrack get musicTrack => MusicTrack.menu;

  final _scroll = ScrollController();
  bool _showTop = false;
  bool _searching = false;
  final Map<String, GlobalKey> _groupKeys = {};

  GlobalKey _keyOf(CategoryGroup g) => _groupKeys.putIfAbsent(g.name, GlobalKey.new);

  /// Üstteki grup çipine dokununca o bölüme kayar.
  /// Bölüm henüz kurulmadıysa (liste tembel kurulur) o yöne adım adım
  /// atlanır, bölüm kurulunca yumuşakça başa getirilir.
  Future<void> _jumpTo(CategoryGroup g) async {
    final order = widget.catalog.groupInfo;
    final target = order.indexOf(g);
    for (var i = 0; i < 40 && _keyOf(g).currentContext == null && _scroll.hasClients; i++) {
      final built = [for (var k = 0; k < order.length; k++) if (_keyOf(order[k]).currentContext != null) k];
      final up = built.isNotEmpty && target < built.first;
      final p = _scroll.position;
      final next = (p.pixels + (up ? -1 : 1) * p.viewportDimension).clamp(p.minScrollExtent, p.maxScrollExtent);
      if (next == p.pixels) break;
      _scroll.jumpTo(next);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    final ctx = _keyOf(g).currentContext;
    if (ctx != null && ctx.mounted) {
      await Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
    }
  }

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
              _Header(
                onEdit: () => Navigator.of(context).pop(),
                title: widget.title,
                subtitle: widget.subtitle,
                onSearch: () => setState(() => _searching = true),
                groups: [
                  for (final g in cat.groupInfo)
                    (group: g, sprite: groupSprite(cat, g), onTap: () => _jumpTo(g)),
                ],
              ),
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
                            key: _keyOf(g),
                            sprite: groupSprite(cat, g),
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
                      SliverToBoxAdapter(child: SizedBox(height: 24 + pad.bottom)),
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

typedef _GroupChip = ({CategoryGroup group, String sprite, VoidCallback onTap});

/// Grubun simgesi (ana sayfadaki grup kutularıyla aynı).
String groupSprite(Catalog catalog, CategoryGroup g) {
  final n = g.name.toLowerCase();
  if (n.contains('hayvan')) return 'paw';
  if (n.contains('dizi') || n.contains('film')) return 'film';
  final f = catalog.featured(g);
  final cats = catalog.inGroup(g.name);
  final lead = f.isNotEmpty ? f.first : (cats.isNotEmpty ? cats.first : null);
  return lead == null ? 'grid' : spriteForCategory(lead.id, lead.arena);
}

class _Header extends StatelessWidget {
  const _Header({
    required this.onEdit,
    required this.onSearch,
    required this.groups,
    this.title,
    this.subtitle,
  });
  final VoidCallback onEdit, onSearch;
  final List<_GroupChip> groups;
  final String? title, subtitle;

  @override
  Widget build(BuildContext context) {
    final g = GameSetup.instance;
    return TexturedSurface(
      perde: false,
      theme: const GroupTheme(Color(0xFF6B1424), Color(0xFF3A0710), Color(0xFFE3A0AA), Color(0xFF2A050C)),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(title ?? L('Kategoriler'), maxLines: 1, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, height: 1.1)),
                          ),
                          Text(
                            subtitle ?? g.summary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: EmuColors.bordoSheen, fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    if (subtitle == null) ...[
                      const SizedBox(width: 8),
                      Semantics(
                        button: true,
                        label: Lf('Kurulumu düzenle: {0}', {'0': g.summary}),
                        child: Material(
                          color: const Color(0x2E000000),
                          shape: StadiumBorder(side: BorderSide(color: EmuColors.bordoSheen.withValues(alpha: 0.5))),
                          child: InkWell(
                            customBorder: const StadiumBorder(),
                            onTap: onEdit,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  PixelIcon(Icons.tune_rounded, size: 16, color: EmuColors.bordoSheen),
                                  const SizedBox(width: 6),
                                  Text(L('Düzenle'), style: TextStyle(color: EmuColors.bordoSheen, fontSize: 12.5, fontWeight: FontWeight.w800)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // Arama çubuğu: dokununca arama katmanı açılır.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Semantics(
                  button: true,
                  label: L('Kategori ara'),
                  child: Material(
                    color: const Color(0x40000000),
                    shape: StadiumBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.16))),
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: onSearch,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
                        child: Row(
                          children: [
                            const Sprite('search', size: 24, cells: 16, shadow: false),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                L('Kategori ara…'),
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0x99FFFFFF)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Gruplar arası hızlı geçiş.
              SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: groups.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final c = groups[i];
                    final th = GroupTheme.of(c.group.palette);
                    return Material(
                      color: th.surface,
                      shape: StadiumBorder(side: BorderSide(color: th.accent.withValues(alpha: 0.5))),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: c.onTap,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 0, 14, 0),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Sprite(c.sprite, size: 24, cells: 16, shadow: false),
                              const SizedBox(width: 6),
                              Text(L(c.group.name), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bir konu grubunun bölümü: kendi yüzeyi, simgeli başlık, kısa açıklama, kapaklar.
class _GroupSection extends StatelessWidget {
  const _GroupSection({
    super.key,
    required this.group,
    required this.sprite,
    required this.categories,
    required this.total,
    required this.onOpen,
    required this.onAll,
  });
  final CategoryGroup group;
  final String sprite;
  final List<Category> categories;
  final int total;
  final ValueChanged<Category> onOpen;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final theme = GroupTheme.of(group.palette);
    return TexturedSurface(
      perde: false,
      theme: theme,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0x33000000),
                    border: Border.all(color: theme.accent.withValues(alpha: 0.55), width: 1.5),
                  ),
                  child: Center(child: Sprite(sprite, size: 34, cells: 16, shadow: false)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          L(group.name).toUpperCase(),
                          maxLines: 1,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: 0.6),
                        ),
                      ),
                      if (group.desc.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            L(group.desc),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: theme.accent.withValues(alpha: 0.9), fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            CoverGrid(categories: categories, theme: theme, onOpen: onOpen),
            if (total > categories.length) ...[
              const SizedBox(height: 10),
              // Grubun bütün kategorileri: tam genişlikte belirgin düğme.
              Material(
                color: const Color(0x33000000),
                shape: StadiumBorder(side: BorderSide(color: theme.accent.withValues(alpha: 0.6), width: 1.4)),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: onAll,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              Lf('Tümünü gör · {0} kategori', {'0': total}),
                              maxLines: 1,
                              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: theme.accent, letterSpacing: 0.3),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(Icons.chevron_right_rounded, size: 20, color: theme.accent),
                      ],
                    ),
                  ),
                ),
              ),
            ],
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
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.95,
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
