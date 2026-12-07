import 'package:flutter/material.dart';
import '../widgets/sprites.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../core/catalog.dart';
import '../core/wallet.dart';
import '../legal/legal_screens.dart';
import '../widgets/character_avatar.dart';
import '../widgets/emu_coin.dart';
import '../core/currency.dart';
import '../core/store.dart';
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
                const _SectionTitle('KARAKTERLERİM', 'Dokunarak maçta görüneceğin karakteri seç.'),
                const SizedBox(height: 10),
                const _MyCharacters(),
                const SizedBox(height: 24),
                const _SectionTitle('PARA BİRİMİN', 'Maçta paranın nasıl görüneceğini seç.'),
                const SizedBox(height: 10),
                const _CurrencyPicker(),
                const SizedBox(height: 24),
                const _SectionTitle('KARAKTER MAĞAZASI', 'Setler tek seferlik alınır, sonsuza kadar senin.'),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.86,
                  children: [for (final p in packs) _PackTile(pack: p)],
                ),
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

/// Para birimi: EMU / ₺ / $ / € ücretsiz, kendi para adı Pro'ya özel.
class _CurrencyPicker extends StatelessWidget {
  const _CurrencyPicker();

  Future<void> _editCustom(BuildContext context) async {
    final cur = Currency.instance;
    final name = TextEditingController(text: cur.customName);
    final sym = TextEditingController(text: cur.customSymbol);
    String? err;
    var color = cur.customColor;
    var note = cur.customNote;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1A1216),
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Sprite('coin', size: 28, cells: 16, shadow: false),
              SizedBox(width: 8),
              Text('KENDİ PARAN', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 2, color: EmuColors.gold)),
            ]),
            const SizedBox(height: 4),
            const Text('Maçta yalnızca sen görürsün.', textAlign: TextAlign.center, style: TextStyle(color: Color(0x99FFFFFF))),
            const SizedBox(height: 14),
            Center(
              child: SizedBox(
                width: 120,
                height: 132,
                child: CustomPaint(painter: _PreviewCoin(sym.text.trim().toUpperCase(), color, note)),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              height: 44,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                for (final n in [false, true])
                  Expanded(
                    child: GestureDetector(
                      onTap: () => set(() => note = n),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: note == n ? EmuColors.gold : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(n ? 'Kağıt para' : 'Madeni para',
                            style: TextStyle(
                                fontWeight: FontWeight.w900, color: note == n ? EmuColors.bordoDark : Colors.white)),
                      ),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 10),
            Wrap(alignment: WrapAlignment.center, runSpacing: 8, children: [
              for (final c in Currency.palette)
                GestureDetector(
                  onTap: () => set(() => color = c),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(c),
                      border: Border.all(color: color == c ? Colors.white : const Color(0x33FFFFFF), width: color == c ? 3 : 1),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 14),
            TextField(
              controller: name,
              maxLength: Currency.maxName,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Paranın adı', hintText: 'ör. Kemal Lirası', counterText: ''),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: sym,
              maxLength: Currency.maxSymbol,
              textCapitalization: TextCapitalization.characters,
              onChanged: (_) => set(() {}),
              decoration: const InputDecoration(labelText: 'Paranın üstündeki simge (1-3 harf)', hintText: 'ör. KL', counterText: ''),
            ),
            if (err != null) ...[
              const SizedBox(height: 8),
              Text(err!, style: const TextStyle(color: Color(0xFFFF8A8A), fontWeight: FontWeight.w700)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: EmuColors.gold, foregroundColor: EmuColors.bordoDark, minimumSize: const Size.fromHeight(50)),
              onPressed: () {
                final e = cur.setCustom(name.text, sym.text, color: color, note: note);
                if (e != null) {
                  set(() => err = e);
                } else {
                  Navigator.pop(ctx);
                }
              },
              child: const Text('KAYDET', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5)),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cur = Currency.instance;
    final pro = Wallet.instance.pro;
    return ListenableBuilder(
      listenable: cur,
      builder: (context, _) {
        final k = cur.kind;
        Widget chip(String text, bool sel, VoidCallback onTap, {String? sprite}) => GestureDetector(
              onTap: onTap,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  color: sel ? const Color(0x33E6B53A) : const Color(0x14FFFFFF),
                  border: Border.all(color: sel ? EmuColors.gold : const Color(0x26FFFFFF), width: sel ? 2 : 1),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (sprite != null) ...[Sprite(sprite, size: 18, cells: 16, shadow: false), const SizedBox(width: 6)],
                  Text(text,
                      style: TextStyle(fontWeight: FontWeight.w900, color: sel ? EmuColors.gold : Colors.white)),
                ]),
              ),
            );
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in [CurrencyKind.emu, CurrencyKind.tl, CurrencyKind.usd, CurrencyKind.eur])
              chip(Currency.label(e), k == e, () => cur.kind = e),
            chip(
              k == CurrencyKind.custom ? cur.customName : 'Kendi paran',
              k == CurrencyKind.custom,
              () {
                if (!pro) {
                  showPro(context);
                } else if (cur.customName.isEmpty || k == CurrencyKind.custom) {
                  _editCustom(context);
                } else {
                  cur.kind = CurrencyKind.custom;
                }
              },
              sprite: 'crown',
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            const EmuCoin(color: Color(0xFFB8344B), size: 44, label: false),
            const SizedBox(width: 10),
            Expanded(
              child: Text('Örnek: ${cur.amount(20)} bütçe, +${cur.amount(1)} teklif',
                  style: const TextStyle(fontSize: 13, color: Color(0xB3FFFFFF), fontWeight: FontWeight.w600)),
            ),
          ]),
        ]);
      },
    );
  }
}

/// Kaydetmeden önceki önizleme: seçilen renk ve simgeyle para.
class _PreviewCoin extends CustomPainter {
  _PreviewCoin(this.symbol, this.color, this.note);
  final String symbol;
  final int color;
  final bool note;

  @override
  void paint(Canvas canvas, Size size) {
    final cur = Currency.instance;
    // Önizleme için geçici olarak kendi para tasarımını çiz.
    cur.preview = (symbol.isEmpty ? '?' : symbol, color, note);
    EmuCoinPainter.paintCoin(canvas, Offset.zero, size.width, const Color(0xFFB8344B), label: false);
    cur.preview = null;
  }

  @override
  bool shouldRepaint(_PreviewCoin o) => o.symbol != symbol || o.color != color || o.note != note;
}

/// Sahip olunan karakterler: yatay şerit, seçili olan altın halkalı.
class _MyCharacters extends StatelessWidget {
  const _MyCharacters();

  @override
  Widget build(BuildContext context) {
    final w = Wallet.instance;
    final mine = [for (final c in characters) if (w.owns(c.id)) c];
    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: mine.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final c = mine[i];
          final sel = w.selected == c.id;
          return GestureDetector(
            onTap: () => w.selected = c.id,
            child: Column(children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: sel ? const Color(0x33E6B53A) : const Color(0x14FFFFFF),
                  border: Border.all(color: sel ? EmuColors.gold : const Color(0x22FFFFFF), width: sel ? 2.5 : 1),
                ),
                child: Center(child: CharacterAvatar(c, size: 58, aura: false)),
              ),
              const SizedBox(height: 4),
              Text(c.name,
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w800, color: sel ? EmuColors.gold : const Color(0xCCFFFFFF))),
            ]),
          );
        },
      ),
    );
  }
}

/// Mağazadaki set kutucuğu: hepsi aynı boyda; dokununca ayrıntı açılır.
class _PackTile extends StatelessWidget {
  const _PackTile({required this.pack});
  final CharacterPack pack;

  @override
  Widget build(BuildContext context) {
    final w = Wallet.instance;
    final chars = characters.where((c) => c.pack == pack).toList();
    final owned = w.ownsPack(pack);
    final col = Color(pack.color);
    final free = pack.price == 0 && !pack.pro;
    final Widget price = owned
        ? const _Pill(text: 'Senin', icon: 'ok')
        : pack.pro
            ? const _Pill(text: 'Pro', icon: 'crown', gold: true)
            : _Pill(text: Store.instance.price(Store.idForPack(pack) ?? '') ?? pack.tl ?? '${pack.price}', gold: true);
    return GestureDetector(
      onTap: () => _showPack(context, pack),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(col, Colors.black, free ? 0.68 : 0.42)!, Color.lerp(col, Colors.black, 0.86)!],
          ),
          border: Border.all(color: col.withValues(alpha: free ? 0.3 : 0.7), width: 1.4),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(pack.name.toUpperCase(),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: 1.5, color: Colors.white)),
          Text('${chars.length} karakter',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color.lerp(col, Colors.white, 0.55))),
          const Spacer(),
          // Karakterler üst üste binmiş küçük bir grup.
          SizedBox(
            height: 64,
            child: Stack(alignment: Alignment.center, children: [
              for (var i = 0; i < chars.length; i++)
                Align(
                  alignment: Alignment(chars.length == 1 ? 0 : (chars.length == 2 ? -0.4 + 0.8 * i : -0.85 + 1.7 * i / (chars.length - 1)), 0),
                  child: CharacterAvatar(chars[i], size: 58, animate: false, aura: false),
                ),
            ]),
          ),
          const Spacer(),
          Align(alignment: Alignment.center, child: price),
        ]),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, this.icon, this.gold = false});
  final String text;
  final String? icon;
  final bool gold;

  @override
  Widget build(BuildContext context) => Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
          gradient: gold ? const LinearGradient(colors: [Color(0xFFF3CF5E), Color(0xFFD9A12A)]) : null,
          color: gold ? null : const Color(0x332FBF86),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Sprite(icon!, size: 16, cells: 16, shadow: false), const SizedBox(width: 5)],
          Text(text,
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w900, color: gold ? EmuColors.bordoDark : const Color(0xFF5FE0A6))),
        ]),
      );
}

/// Set ayrıntısı: karakterler, özellikler ve satın alma seçenekleri.
Future<void> _showPack(BuildContext context, CharacterPack pack) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1A1216),
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => ListenableBuilder(
        listenable: Wallet.instance,
        builder: (ctx, _) {
          final w = Wallet.instance;
          final chars = characters.where((c) => c.pack == pack).toList();
          final owned = w.ownsPack(pack);
          final col = Color(pack.color);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(pack.name.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 2, color: Color.lerp(col, Colors.white, 0.3))),
                Text(pack.tagline, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xB3FFFFFF))),
                const SizedBox(height: 14),
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  for (final c in chars)
                    GestureDetector(
                      onTap: () {
                        if (w.owns(c.id)) w.selected = c.id;
                      },
                      child: Column(children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: w.selected == c.id ? EmuColors.gold : Colors.transparent, width: 2.5),
                          ),
                          child: CharacterAvatar(c, size: 80),
                        ),
                        Text(c.name, style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
                      ]),
                    ),
                ]),
                if (pack.perks.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  for (final p in pack.perks)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(children: [
                        const Sprite('star', size: 16, cells: 12, shadow: false),
                        const SizedBox(width: 8),
                        Expanded(child: Text(p, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
                      ]),
                    ),
                ],
                const SizedBox(height: 14),
                if (owned)
                  const Center(child: _Pill(text: 'Bu set senin', icon: 'ok'))
                else if (pack.pro)
                  _BigBuy(label: 'Pro ile aç', gold: true, onTap: () => showPro(ctx))
                else ...[
                  if (pack.tl != null)
                    _BigBuy(
                      label: '${Store.instance.price(Store.idForPack(pack) ?? '') ?? pack.tl} ile satın al',
                      gold: true,
                      onTap: () async {
                        final id = Store.idForPack(pack);
                        if (id == null) return;
                        final st = Store.instance;
                        void done() {
                          final m = st.message;
                          if (m != null && ctx.mounted) {
                            st.message = null;
                            _snack(ctx, m);
                          }
                        }
                        st.addListener(done);
                        await st.buy(id);
                        done();
                        Future.delayed(const Duration(minutes: 2), () => st.removeListener(done));
                      },
                    ),
                  const SizedBox(height: 8),
                  _BigBuy(
                    label: '${pack.price} elmas ile al  (elmasın: ${w.gems})',
                    sprite: 'gem',
                    onTap: () {
                      if (w.buyPack(pack)) {
                        _snack(ctx, '${pack.name} seti senin!');
                      } else {
                        _snack(ctx, 'Yeterli elmasın yok (${w.gems}/${pack.price}).');
                      }
                    },
                  ),
                ],
              ]),
            ),
          );
        },
      ),
    );

class _BigBuy extends StatelessWidget {
  const _BigBuy({required this.label, required this.onTap, this.gold = false, this.sprite});
  final String label;
  final VoidCallback onTap;
  final bool gold;
  final String? sprite;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: gold ? const LinearGradient(colors: [Color(0xFFF3CF5E), Color(0xFFD9A12A)]) : null,
            color: gold ? null : const Color(0x22FFFFFF),
            border: gold ? null : Border.all(color: const Color(0x44FFFFFF)),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (sprite != null) ...[Sprite(sprite!, size: 20, cells: 16, shadow: false), const SizedBox(width: 8)],
            Text(label,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: gold ? EmuColors.bordoDark : Colors.white)),
          ]),
        ),
      );
}
