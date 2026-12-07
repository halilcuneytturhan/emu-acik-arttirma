import 'package:flutter/material.dart';
import '../widgets/sprites.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../core/catalog.dart';
import '../core/wallet.dart';
import '../legal/legal_screens.dart';
import '../widgets/character_avatar.dart';
import 'pro_screen.dart';
import 'stats_screen.dart';

void _snack(BuildContext context, String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

/// Pro üyelik ve reklam gerçek mağaza/reklam altyapısı bağlanana kadar
/// açılmaz; kullanıcıya bunu açıkça söyleriz.
void _comingSoon(BuildContext context, String what) =>
    _snack(context, '$what yakında: mağaza ödemeleri henüz bağlanmadı.');

/// Jeton bittiğinde ya da üstteki jetona basınca açılan pencere.
Future<void> showTokenSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: EmuColors.panel,
      showDragHandle: true,
      builder: (ctx) => ListenableBuilder(
        listenable: Wallet.instance,
        builder: (_, _) {
          final w = Wallet.instance;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Sprite('bolt', size: 30, cells: 16),
                  const SizedBox(width: 6),
                  Text(w.pro ? 'Sınırsız jeton' : '${w.tokens} jeton',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                ]),
                const SizedBox(height: 4),
                const Text('Her maç 1 jeton. Her gün ${Wallet.dailyTokens} jetona kadar ücretsiz dolar.',
                    style: TextStyle(color: EmuColors.grey)),
                const SizedBox(height: 16),
                _SheetRow(
                  icon: Icons.diamond_rounded,
                  iconColor: const Color(0xFF7FD8FF),
                  sprite: 'gem',
                  title: '${Wallet.gemsPerToken} elmas → 1 jeton',
                  subtitle: 'Elmasın: ${w.gems}',
                  action: 'Al',
                  onTap: w.gems >= Wallet.gemsPerToken ? () => w.buyTokenWithGems() : null,
                ),
                _SheetRow(
                  icon: Icons.ondemand_video_rounded,
                  iconColor: Colors.white,
                  title: 'Reklam izle → 1 jeton',
                  subtitle: 'Kısa bir reklam',
                  action: 'İzle',
                  onTap: () => _comingSoon(ctx, 'Reklamlar'),
                ),
                _SheetRow(
                  icon: Icons.workspace_premium_rounded,
                  iconColor: EmuColors.gold,
                  title: 'EMU Pro',
                  subtitle: 'Sınırsız jeton, günde 2 çark, Efsane paketi',
                  action: 'Pro ol',
                  onTap: () => showPro(ctx),
                ),
              ]),
            ),
          );
        },
      ),
    );

class _SheetRow extends StatelessWidget {
  const _SheetRow({
    required this.icon,
    required this.iconColor,
    this.sprite,
    required this.title,
    required this.subtitle,
    required this.action,
    required this.onTap,
  });
  final IconData icon;
  final Color iconColor;
  final String? sprite;
  final String title, subtitle, action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            sprite != null ? Sprite(sprite!, size: 30, cells: 16) : PixelIcon(icon, color: iconColor, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                Text(subtitle, style: const TextStyle(color: EmuColors.grey, fontSize: 12.5)),
              ]),
            ),
            FilledButton(onPressed: onTap, child: Text(action)),
          ]),
        ),
      );
}

/// Profil: seçili karakter, cüzdan, Pro ve karakter paketleri.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.catalog});
  final Catalog catalog;

  @override
  Widget build(BuildContext context) {
    final w = Wallet.instance;
    return Scaffold(
      backgroundColor: EmuColors.page,
      appBar: AppBar(
        backgroundColor: EmuColors.bordoDark,
        title: const Text('Profil', style: TextStyle(fontWeight: FontWeight.w900)),
        actions: [
          IconButton(
            tooltip: 'İstatistikler',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StatsScreen())),
            icon: const PixelIcon(Icons.bar_chart_rounded, color: EmuColors.gold),
          ),
          IconButton(
            tooltip: 'Hakkında',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AboutScreen(catalog: catalog))),
            icon: const PixelIcon(Icons.info_outline_rounded, color: EmuColors.gold),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: w,
        builder: (context, _) {
          final me = characterById(w.selected) ?? characters.first;
          final nick = AppSettings.instance.nickname;
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + MediaQuery.paddingOf(context).bottom),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: EmuColors.bordoGradient,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(children: [
                  CharacterAvatar(me, size: 96),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(nick.isEmpty ? 'Oyuncu' : nick, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                      Text('${me.name} · ${me.pack.name} seti', style: const TextStyle(color: EmuColors.bordoSheen, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, runSpacing: 6, children: [
                        _Chip(sprite: 'bolt', text: w.pro ? '∞' : '${w.tokens}'),
                        _Chip(sprite: 'gem', text: '${w.gems}'),
                        if (w.pro) const _Chip(sprite: 'crown', text: 'PRO'),
                      ]),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              if (!w.pro)
                GestureDetector(
                  onTap: () => showPro(context),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: const LinearGradient(colors: [Color(0xFFF3CF5E), Color(0xFFD9A12A)]),
                      boxShadow: const [BoxShadow(color: Color(0x40E6B53A), blurRadius: 16, offset: Offset(0, 6))],
                    ),
                    child: Row(children: [
                      const Sprite('crown', size: 40, cells: 16),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('EMU PRO', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 1.5, color: EmuColors.bordoDark)),
                          Text('Sınırsız jeton ve efsane karakterler',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xB3420A16))),
                        ]),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(color: EmuColors.bordoDark, borderRadius: BorderRadius.circular(12)),
                        child: const Text('İncele', style: TextStyle(fontWeight: FontWeight.w900, color: EmuColors.gold)),
                      ),
                    ]),
                  ),
                ),
              const SizedBox(height: 20),
              const Text('KARAKTERLER',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 2, color: EmuColors.bordoSheen)),
              const SizedBox(height: 8),
              const _PackTabs(),
            ],
          );
        },
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.sprite, required this.text});
  final String sprite;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(6, 3, 10, 3),
        decoration: BoxDecoration(color: const Color(0x44000000), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Sprite(sprite, size: 18, cells: 16, shadow: false),
          const SizedBox(width: 3),
          Text(text, style: const TextStyle(fontWeight: FontWeight.w900)),
        ]),
      );
}

/// Setler alt alta uzamasın: üstte set seçici, altında seçili setin vitrini.
class _PackTabs extends StatefulWidget {
  const _PackTabs();

  @override
  State<_PackTabs> createState() => _PackTabsState();
}

class _PackTabsState extends State<_PackTabs> {
  late CharacterPack _pack = characterById(Wallet.instance.selected)?.pack ?? packs.first;

  @override
  Widget build(BuildContext context) {
    final w = Wallet.instance;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        for (final p in packs) ...[
          if (p != packs.first) const SizedBox(width: 6),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _pack = p),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _pack == p ? Color(p.color).withValues(alpha: 0.3) : EmuColors.panel,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _pack == p ? Color(p.color) : EmuColors.line, width: _pack == p ? 1.6 : 1),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (w.ownsPack(p))
                        const PixelIcon(Icons.check_circle_rounded, size: 14, color: Color(0xFF2FBF86))
                      else
                        PixelIcon(p.pro ? Icons.workspace_premium_rounded : Icons.lock_rounded, size: 14, color: Color(p.color)),
                      const SizedBox(width: 4),
                      Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ],
      ]),
      const SizedBox(height: 12),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: _PackSection(key: ValueKey(_pack.name), pack: _pack),
      ),
    ]);
  }
}

class _PackSection extends StatelessWidget {
  const _PackSection({super.key, required this.pack});
  final CharacterPack pack;

  @override
  Widget build(BuildContext context) {
    final w = Wallet.instance;
    final chars = characters.where((c) => c.pack == pack).toList();
    final ownsAll = w.ownsPack(pack);
    final col = Color(pack.color);
    final free = pack.price == 0 && !pack.pro;

    Widget action;
    if (ownsAll) {
      action = Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: const Color(0x332FBF86), borderRadius: BorderRadius.circular(12)),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          PixelIcon(Icons.check_circle_rounded, color: Color(0xFF2FBF86), size: 18),
          SizedBox(width: 4),
          Text('SENİN', style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF2FBF86))),
        ]),
      );
    } else if (pack.pro) {
      action = FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: EmuColors.gold),
        onPressed: () => showPro(context),
        icon: const PixelIcon(Icons.workspace_premium_rounded, size: 18),
        label: const Text('Pro ile aç'),
      );
    } else {
      action = FilledButton.icon(
        onPressed: () {
          if (w.buyPack(pack)) {
            _snack(context, '${pack.name} seti senin! Bir karaktere dokunup seç.');
          } else {
            _snack(context, 'Yeterli elmasın yok (${w.gems}/${pack.price}). Günlük çarktan elmas kazanabilirsin.');
          }
        },
        icon: const Sprite('gem', size: 18, cells: 16, shadow: false),
        label: Text('${pack.price} · Seti al'),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: EmuColors.panel,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: free ? EmuColors.line : col.withValues(alpha: 0.6), width: free ? 1 : 1.5),
        boxShadow: free ? null : [BoxShadow(color: col.withValues(alpha: 0.25), blurRadius: 18)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Vitrin: karakterler yan yana, setin renginde sahne.
        Container(
          height: 150,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color.lerp(col, Colors.black, free ? 0.75 : 0.45)!, Color.lerp(col, Colors.black, 0.85)!],
            ),
          ),
          child: Stack(children: [
            Positioned(
              left: 14,
              top: 10,
              child: Text(pack.name.toUpperCase(),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 2)),
            ),
            Positioned(
              right: 12,
              top: 10,
              child: Text(free ? 'ÜCRETSİZ' : (pack.pro ? 'PRO' : '${chars.length} KARAKTER'),
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5, color: Color.lerp(col, Colors.white, 0.5))),
            ),
            Align(
              alignment: const Alignment(0, 0.85),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                for (final c in chars)
                  GestureDetector(
                    onTap: () {
                      if (w.owns(c.id)) {
                        w.selected = c.id;
                      } else {
                        _snack(context, '${c.name}, ${pack.name} setiyle açılır.');
                      }
                    },
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Stack(clipBehavior: Clip.none, children: [
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: w.selected == c.id ? EmuColors.gold : Colors.transparent, width: 3),
                          ),
                          child: CharacterAvatar(c, size: 84),
                        ),
                        if (!w.owns(c.id))
                          const Positioned(
                            right: 2,
                            bottom: 4,
                            child: CircleAvatar(
                              radius: 11,
                              backgroundColor: Color(0xCC000000),
                              child: PixelIcon(Icons.lock_rounded, size: 14, color: Colors.white),
                            ),
                          ),
                      ]),
                      Text(c.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                    ]),
                  ),
              ]),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(pack.tagline, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (pack.perks.isNotEmpty) ...[
              const SizedBox(height: 6),
              for (final p in pack.perks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(children: [
                    PixelIcon(Icons.auto_awesome_rounded, size: 14, color: col),
                    const SizedBox(width: 6),
                    Expanded(child: Text(p, style: const TextStyle(fontSize: 12.5, color: Color(0xCCF2F0F7)))),
                  ]),
                ),
            ],
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerRight, child: action),
          ]),
        ),
      ]),
    );
  }
}
