import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../core/catalog.dart';
import '../core/models.dart';
import '../game/local_session.dart';
import '../widgets/common.dart';
import 'auction_screen.dart';
import 'credits_screen.dart';
import 'online_screens.dart';
import 'setup_sheet.dart';

/// Ana menü: sade üst alan, arama, küçük grup filtreleri, iki sütunlu büyük
/// kategori kapakları ve kolay "Odaya katıl" erişimi.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.catalog});
  final Catalog catalog;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _query = '';
  String? _group;

  List<Category> get _visible {
    final q = normalizeTr(_query.trim());
    return widget.catalog.categories.where((c) {
      if (_group != null && c.group != _group) return false;
      if (q.isEmpty) return true;
      return normalizeTr(c.title).contains(q) || normalizeTr(c.group).contains(q);
    }).toList();
  }

  void _open(Category c) async {
    AppSettings.instance.tap();
    await showSetupSheet(context, widget.catalog, c);
    if (mounted) setState(() {});
  }

  Future<void> _resume() async {
    final s = LocalSession.restore(widget.catalog);
    if (s == null) {
      setState(() {});
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AuctionScreen(session: s, isLocal: true)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cats = _visible;
    final saved = LocalSession.savedTitle(widget.catalog);
    final width = MediaQuery.sizeOf(context).width;
    final cols = width >= 900 ? 4 : width >= 600 ? 3 : 2;
    return Scaffold(
      body: WoodBackground(
        child: SafeArea(
          bottom: false,
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
                  child: Row(children: [
                    const EmuLogo(size: 44),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text('EMU Açık Artırma',
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: EmuColors.ink)),
                    ),
                    IconButton(
                      tooltip: 'Ayarlar',
                      icon: const Icon(Icons.tune_rounded),
                      onPressed: () => _settings(context),
                    ),
                  ]),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Row(children: [
                    Expanded(
                      child: TextField(
                        onChanged: (v) => setState(() => _query = v),
                        textInputAction: TextInputAction.search,
                        decoration: const InputDecoration(
                          hintText: 'Kategori ara',
                          prefixIcon: Icon(Icons.search_rounded),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 48), padding: const EdgeInsets.symmetric(horizontal: 14)),
                      onPressed: () => showJoinDialog(context, widget.catalog),
                      icon: const Icon(Icons.login_rounded, size: 20),
                      label: const Text('Odaya katıl'),
                    ),
                  ]),
                ),
              ),
              if (saved != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Material(
                      color: EmuColors.band,
                      borderRadius: BorderRadius.circular(16),
                      child: ListTile(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        leading: const Icon(Icons.play_circle_fill_rounded, color: EmuColors.gold, size: 32),
                        title: const Text('Yarım kalan maç', style: TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text(saved, maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: const Text('Devam et', style: TextStyle(color: EmuColors.gold, fontWeight: FontWeight.w800)),
                        onTap: _resume,
                      ),
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 52,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                    children: [
                      _chip('Tümü', _group == null, () => setState(() => _group = null)),
                      for (final g in widget.catalog.groups)
                        _chip(g, _group == g, () => setState(() => _group = _group == g ? null : g)),
                    ],
                  ),
                ),
              ),
              if (cats.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: Text('Bu aramayla eşleşen kategori yok.', style: TextStyle(color: EmuColors.grey))),
                )
              else
                for (final g in widget.catalog.groups)
                  if (cats.any((c) => c.group == g)) ...[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                      sliver: SliverToBoxAdapter(
                        child: GroupBand(
                            title: g,
                            pal: Pal.forGroup(g).first,
                            count: cats.where((c) => c.group == g).length),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 34),
                      sliver: SliverGrid.builder(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 26,
                          childAspectRatio: 0.7,
                        ),
                        itemCount: cats.where((c) => c.group == g).length,
                        itemBuilder: (_, i) {
                          final c = cats.where((c) => c.group == g).elementAt(i);
                          return CategoryCover(category: c, index: widget.catalog.categories.indexOf(c), onTap: () => _open(c));
                        },
                      ),
                    ),
                  ],
              SliverToBoxAdapter(child: SizedBox(height: 24 + MediaQuery.paddingOf(context).bottom)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(label: Text(label), selected: selected, onSelected: (_) => onTap(), showCheckmark: false),
      );

  void _settings(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: EmuColors.panel,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SwitchListTile(
              title: const Text('Titreşim'),
              subtitle: const Text('Teklif ve satışlarda hafif titreşim'),
              value: AppSettings.instance.haptics,
              onChanged: (v) => set(() => AppSettings.instance.haptics = v),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Görsel kaynakları ve lisanslar'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => CreditsScreen(catalog: widget.catalog)));
              },
            ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }
}
