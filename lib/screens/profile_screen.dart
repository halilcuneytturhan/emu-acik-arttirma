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

/// Profil: karakter sahnesi, cüzdan, Pro ve karakter mağazası.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.catalog});
  final Catalog catalog;

  @override
  Widget build(BuildContext context) {
    final w = Wallet.instance;
    return Scaffold(
      backgroundColor: const Color(0xFF0F0A0D),
      body: ListenableBuilder(
        listenable: w,
        builder: (context, _) {
          final me = characterById(w.selected) ?? characters.first;
          final nick = AppSettings.instance.nickname;
          final col = Color(me.pack.color);
          final ownedCount = characters.where((c) => w.owns(c.id)).length;
          return CustomScrollView(slivers: [
            // Sahne: seçili karakter spot ışığı altında.
            SliverToBoxAdapter(
              child: Container(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.1),
                    radius: 0.95,
                    colors: [Color.lerp(col, EmuColors.bordo, 0.55)!, const Color(0xFF3A0F1C), const Color(0xFF0F0A0D)],
                    stops: const [0, 0.55, 1],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Column(children: [
                    Row(children: [
                      IconButton(
                        onPressed: () => Navigator.maybePop(context),
                        icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'İstatistikler',
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StatsScreen())),
                        icon: const PixelIcon(Icons.bar_chart_rounded, size: 26),
                      ),
                      IconButton(
                        tooltip: 'Hakkında',
                        onPressed: () =>
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => AboutScreen(catalog: catalog))),
                        icon: const PixelIcon(Icons.info_outline_rounded, size: 26),
                      ),
                    ]),
                    CharacterAvatar(me, size: 140),
                    const SizedBox(height: 8),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(nick.isEmpty ? 'Oyuncu' : nick,
                          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white)),
                      if (w.pro) ...[
                        const SizedBox(width: 8),
                        const Sprite('crown', size: 26, cells: 16, shadow: false),
                      ],
                    ]),
                    Text('${me.name} · ${me.pack.name} seti',
                        style: TextStyle(color: Color.lerp(col, Colors.white, 0.55), fontWeight: FontWeight.w700)),
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(children: [
                        _Stat(sprite: 'bolt', value: w.pro ? '∞' : '${w.tokens}', label: 'Jeton', onTap: () => showTokenSheet(context)),
                        const SizedBox(width: 10),
                        _Stat(sprite: 'gem', value: '${w.gems}', label: 'Elmas', onTap: () => showTokenSheet(context)),
                        const SizedBox(width: 10),
                        _Stat(sprite: 'person', value: '$ownedCount/${characters.length}', label: 'Karakter'),
                      ]),
                    ),
                    const SizedBox(height: 18),
                  ]),
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + MediaQuery.paddingOf(context).bottom),
              sliver: SliverList.list(children: [
                if (!w.pro) ...[_ProBanner(onTap: () => showPro(context)), const SizedBox(height: 24)],
                const _SectionTitle('KARAKTER MAĞAZASI', 'Setler tek seferlik alınır, sonsuza kadar senin.'),
                const SizedBox(height: 12),
                for (final p in packs) _ShopCard(pack: p),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.sprite, required this.value, required this.label, this.onTap});
  final String sprite, value, label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0x40000000),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0x22FFFFFF)),
            ),
            child: Column(children: [
              Sprite(sprite, size: 26, cells: 16, shadow: false),
              const SizedBox(height: 4),
              Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
              Text(label, style: const TextStyle(fontSize: 11.5, color: Color(0x99FFFFFF), fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, this.subtitle);
  final String title, subtitle;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: 2, color: EmuColors.gold)),
        const SizedBox(height: 2),
        Text(subtitle, style: const TextStyle(fontSize: 12.5, color: Color(0x99FFFFFF))),
      ]);
}

class _ProBanner extends StatelessWidget {
  const _ProBanner({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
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
                Text('EMU PRO',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 1.5, color: EmuColors.bordoDark)),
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
      );
}

/// Mağaza kartı: setin sahnesi, karakterleri (dokununca seçilir) ve fiyat.
class _ShopCard extends StatelessWidget {
  const _ShopCard({required this.pack});
  final CharacterPack pack;

  void _buyTl(BuildContext context) =>
      _snack(context, '${pack.tl} ile satın alma yakında: mağaza ödemeleri henüz bağlanmadı. Şimdilik elmasla alabilirsin.');

  void _buyGems(BuildContext context) {
    final w = Wallet.instance;
    if (w.buyPack(pack)) {
      _snack(context, '${pack.name} seti senin! Bir karaktere dokunup seç.');
    } else {
      _snack(context, 'Yeterli elmasın yok (${w.gems}/${pack.price}). Günlük çarktan elmas kazanabilirsin.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = Wallet.instance;
    final chars = characters.where((c) => c.pack == pack).toList();
    final owned = w.ownsPack(pack);
    final col = Color(pack.color);
    final free = pack.price == 0 && !pack.pro;

    Widget actions;
    if (owned) {
      actions = Row(mainAxisSize: MainAxisSize.min, children: [
        const PixelIcon(Icons.check_circle_rounded, size: 18),
        const SizedBox(width: 6),
        Text(free ? 'Ücretsiz · Senin' : 'Senin',
            style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF5FE0A6))),
      ]);
    } else if (pack.pro) {
      actions = _PriceButton(
        label: 'Pro ile aç',
        leading: const Sprite('crown', size: 18, cells: 16, shadow: false),
        gold: true,
        onTap: () => showPro(context),
      );
    } else {
      actions = Row(mainAxisSize: MainAxisSize.min, children: [
        _PriceButton(
          label: '${pack.price}',
          leading: const Sprite('gem', size: 16, cells: 16, shadow: false),
          onTap: () => _buyGems(context),
        ),
        if (pack.tl != null) ...[
          const SizedBox(width: 8),
          _PriceButton(label: pack.tl!, gold: true, onTap: () => _buyTl(context)),
        ],
      ]);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(col, Colors.black, free ? 0.72 : 0.5)!, Color.lerp(col, Colors.black, 0.88)!],
        ),
        border: Border.all(color: col.withValues(alpha: free ? 0.25 : 0.65), width: 1.4),
        boxShadow: free ? null : [BoxShadow(color: col.withValues(alpha: 0.22), blurRadius: 20, offset: const Offset(0, 6))],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Text(pack.name.toUpperCase(),
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: 2, color: Colors.white)),
            const SizedBox(width: 8),
            if (pack.pro)
              const _Tag('PRO', EmuColors.gold)
            else if (!free)
              _Tag('${chars.length} KARAKTER', Color.lerp(col, Colors.white, 0.4)!),
            const Spacer(),
          ]),
          Text(pack.tagline, style: const TextStyle(fontSize: 13, color: Color(0xCCFFFFFF), fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            for (final c in chars)
              GestureDetector(
                onTap: () {
                  if (w.owns(c.id)) {
                    w.selected = c.id;
                  } else {
                    _snack(context, '${c.name}, ${pack.name} setiyle açılır.');
                  }
                },
                child: Column(children: [
                  Stack(clipBehavior: Clip.none, children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: w.selected == c.id ? const Color(0x33E6B53A) : Colors.transparent,
                        border: Border.all(color: w.selected == c.id ? EmuColors.gold : Colors.transparent, width: 2.5),
                      ),
                      child: Opacity(opacity: w.owns(c.id) ? 1 : 0.85, child: CharacterAvatar(c, size: 76)),
                    ),
                    if (!w.owns(c.id))
                      const Positioned(right: 0, bottom: 2, child: PixelIcon(Icons.lock_rounded, size: 20)),
                  ]),
                  const SizedBox(height: 2),
                  Text(c.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white)),
                ]),
              ),
          ]),
          if (pack.perks.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final p in pack.perks)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: const Color(0x2EFFFFFF), borderRadius: BorderRadius.circular(10)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Sprite('star', size: 12, cells: 12, shadow: false),
                    const SizedBox(width: 4),
                    Text(p, style: const TextStyle(fontSize: 11.5, color: Colors.white, fontWeight: FontWeight.w600)),
                  ]),
                ),
            ]),
          ],
          const SizedBox(height: 12),
          Align(alignment: Alignment.centerRight, child: actions),
        ]),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: color.withValues(alpha: 0.8)),
        ),
        child: Text(text, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1, color: color)),
      );
}

class _PriceButton extends StatelessWidget {
  const _PriceButton({required this.label, required this.onTap, this.leading, this.gold = false});
  final String label;
  final Widget? leading;
  final bool gold;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            gradient: gold ? const LinearGradient(colors: [Color(0xFFF3CF5E), Color(0xFFD9A12A)]) : null,
            color: gold ? null : const Color(0x33FFFFFF),
            border: gold ? null : Border.all(color: const Color(0x55FFFFFF)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (leading != null) ...[leading!, const SizedBox(width: 6)],
            Text(label,
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w900, color: gold ? EmuColors.bordoDark : Colors.white)),
          ]),
        ),
      );
}
