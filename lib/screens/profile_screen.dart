import '../widgets/ad_offer.dart';
import '../widgets/game_tutorial.dart';
import '../widgets/pixel_dialog.dart';
import '../l10n/lang.dart';
import '../core/char_level.dart';
import 'package:flutter/material.dart';
import '../widgets/reward_burst.dart';

import '../core/profile_style.dart';
import '../widgets/joy_settings.dart' show showJoySettings;
import '../widgets/progress_cards.dart';
import '../widgets/sprites.dart';

import '../app/theme.dart';
import '../core/ads.dart';
import '../core/catalog.dart';
import '../core/wallet.dart';
import '../legal/legal_screens.dart';
import '../core/emu_moves.dart';
import '../widgets/character_avatar.dart';
import '../widgets/cheer_avatar.dart';
import '../widgets/emu_coin.dart';
import '../widgets/name_sheet.dart';
import '../core/currency.dart';
import '../core/history.dart';
import '../core/store.dart';
import 'pro_screen.dart';
import 'wardrobe_screen.dart';
import 'character_creator_screen.dart';
import '../core/outfit.dart';
import 'stats_screen.dart';
import '../widgets/toast.dart';

void _snack(BuildContext context, String t) => ScaffoldMessenger.of(context).showSnackBar(emuSnack(t));

/// Jeton bittiğinde ya da üstteki jetona basınca açılan pencere.
/// Jeton penceresi. [empty]: maça girerken jeton bitti; jeton alınınca pencere
/// kendiliğinden kapanır ve maç başlar.
Future<void> showTokenSheet(BuildContext context, {bool empty = false}) async {
  // Maç, kutlama kapandıktan sonra açılır; ikisi üst üste binmez.
  Future<void>? burst;
  await showPixelSheet<void>(
  context: context,
  backgroundColor: EmuColors.panel,
  showDragHandle: true,
  builder: (ctx) => ListenableBuilder(
    listenable: Wallet.instance,
    builder: (_, _) {
      final w = Wallet.instance;
      void got() {
        if (empty) {
          Navigator.pop(ctx);
          burst = showRewardBurst(context, sprite: 'bolt', text: L('+1 jeton'));
        } else {
          showRewardBurst(ctx, sprite: 'bolt', text: L('+1 jeton'));
        }
      }

      Future<void> watch() async {
        final ok = await Ads.instance.watchForToken();
        if (!ctx.mounted) return;
        if (ok) {
          got();
        } else {
          _snack(ctx, L('Şu an reklam yok, biraz sonra tekrar dene.'));
        }
      }

      final adOk = !w.pro && Ads.instance.rewardedLeft > 0;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (empty) ...[
                Text(
                  L('JETONUN BİTTİ'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: EmuColors.gold, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 1.2),
                ),
                const SizedBox(height: 4),
                Text(
                  adOk
                      ? L('Kısa bir reklam izle, hemen oynamaya devam et.')
                      : Lf('Her gün {0} jetona kadar ücretsiz dolar.', {'0': Wallet.dailyTokens}),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: EmuColors.grey),
                ),
                const SizedBox(height: 14),
                if (adOk) ...[
                  PxFilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(60),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      textStyle: Theme.of(ctx).textTheme.labelLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.w900),
                    ),
                    onPressed: watch,
                    icon: const Icon(Icons.play_circle_fill, size: 26),
                    label: FittedBox(child: Text(L('REKLAM İZLE, HEMEN OYNA'))),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    Lf('+1 jeton · bugün {0} hak', {'0': Ads.instance.rewardedLeft}),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: EmuColors.grey, fontSize: 12),
                  ),
                  const SizedBox(height: 14),
                ],
              ] else
              Row(
                children: [
                  const Sprite('bolt', size: 30, cells: 16),
                  const SizedBox(width: 6),
                  Text(
                    w.pro ? L('Sınırsız jeton') : Lf('{0} jeton', {'0': w.tokens}),
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
              if (!empty) ...[
                const SizedBox(height: 4),
                Text(
                  Lf('Her maç 1 jeton. Her gün {0} jetona kadar ücretsiz dolar.', {'0': Wallet.dailyTokens}),
                  style: TextStyle(color: EmuColors.grey),
                ),
                const SizedBox(height: 16),
              ],
              _SheetRow(
                icon: Icons.diamond_rounded,
                iconColor: const Color(0xFF7FD8FF),
                sprite: 'gem',
                title: Lf('{0} elmas → 1 jeton', {'0': Wallet.gemsPerToken}),
                subtitle: Lf('Elmasın: {0}', {'0': w.gems}),
                action: L('Al'),
                onTap: w.gems >= Wallet.gemsPerToken
                    ? () {
                        w.buyTokenWithGems();
                        got();
                      }
                    : null,
              ),
              if (adOk && !empty)
                _SheetRow(
                  icon: Icons.ondemand_video_rounded,
                  iconColor: Colors.white,
                  title: L('Reklam izle → 1 jeton'),
                  subtitle: Lf('Kısa bir reklam · bugün {0} hak', {'0': Ads.instance.rewardedLeft}),
                  action: L('İzle'),
                  onTap: watch,
                ),
              _SheetRow(
                icon: Icons.workspace_premium_rounded,
                iconColor: EmuColors.gold,
                title: L('EMU Pro'),
                subtitle: L('Sınırsız jeton, reklamsız, günde 2 çark, Efsane paketi'),
                action: L('Pro ol'),
                onTap: () => showPro(ctx),
              ),
            ],
          ),
        ),
      );
    },
  ),
);
  await burst;
}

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
      child: Row(
        children: [
          sprite != null ? Sprite(sprite!, size: 30, cells: 16) : PixelIcon(icon, color: iconColor, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                Text(subtitle, style: TextStyle(color: EmuColors.grey, fontSize: 12.5)),
              ],
            ),
          ),
          PxFilledButton(onPressed: onTap, child: Text(action)),
        ],
      ),
    ),
  );
}

/// Profil: karakter sahnesi, cüzdan, Pro ve karakter mağazası.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.catalog});
  final Catalog catalog;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Future<void> _openWardrobe() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WardrobeScreen()));
    if (mounted) setState(() {});
  }

  Catalog get catalog => widget.catalog;

  Future<void> _editName() async {
    await showNameSheet(context);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final w = Wallet.instance;
    return Scaffold(
      backgroundColor: const Color(0xFF0F0A0D),
      body: ListenableBuilder(
        listenable: w,
        builder: (context, _) {
          final me = characterById(w.selected) ?? characters.first;
          final nick = playerDisplayName();
          final col = Color(me.pack.color);
          final ownedCount = characters.where((c) => w.owns(c.id)).length;
          return CustomScrollView(
            slivers: [
              // Sahne: seçili karakter spot ışığı altında.
              SliverToBoxAdapter(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.1),
                      radius: 0.95,
                      colors: [
                        Color.lerp(col, EmuColors.bordo, 0.55)!,
                        const Color(0xFF3A0F1C),
                        const Color(0xFF0F0A0D),
                      ],
                      stops: const [0, 0.55, 1],
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            IconButton(
                              onPressed: () => Navigator.maybePop(context),
                              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: L('İstatistikler'),
                              onPressed: () =>
                                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StatsScreen())),
                              icon: const PixelIcon(Icons.bar_chart_rounded, size: 26),
                            ),
                            IconButton(
                              tooltip: L('Kontrol ayarları'),
                              onPressed: () => showJoySettings(context),
                              icon: const PixelIcon(Icons.sports_esports_rounded, size: 26),
                            ),
                            IconButton(
                              tooltip: L('Hakkında'),
                              onPressed: () =>
                                  Navigator.of(context)
                                      .push(MaterialPageRoute(builder: (_) => AboutScreen(catalog: catalog))),
                              icon: const PixelIcon(Icons.info_outline_rounded, size: 26),
                            ),
                          ],
                        ),
                        GestureDetector(
                          onTap: _openWardrobe,
                          child: TierGlow(tier: CharLevel.tierIndex(me.id), size: 170, child: FramedAvatar(frame: ProfileStyle.frame, size: 170, child: CharacterAvatar(me, size: 140, outfit: Outfit.mine))),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            PxOutlinedButton.icon(
                              onPressed: () async {
                                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CharacterCreatorScreen()));
                                if (mounted) setState(() {});
                              },
                              icon: const Icon(Icons.brush_rounded, size: 18),
                              label: Text(L('Karakterini yap')),
                            ),
                            PxOutlinedButton.icon(
                              onPressed: _openWardrobe,
                              icon: const Icon(Icons.checkroom_rounded, size: 18),
                              label: Text(L('Dolap')),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Semantics(
                          button: true,
                          label: nick.isEmpty ? L('Adını yaz') : Lf('Adın: {0}, değiştir', {'0': nick}),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: _editName,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      nick.isEmpty ? L('Adını yaz') : nick,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 26,
                                        fontWeight: FontWeight.w900,
                                        color: nick.isEmpty ? EmuColors.gold : Colors.white,
                                      ),
                                    ),
                                  ),
                                  if (w.pro) ...[
                                    const SizedBox(width: 8),
                                    const Sprite('crown', size: 26, cells: 16, shadow: false),
                                  ],
                                  const SizedBox(width: 8),
                                  Icon(Icons.edit_rounded, size: 20, color: EmuColors.gold.withValues(alpha: 0.9)),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (ProfileStyle.title.id != 'none')
                          Container(
                            margin: const EdgeInsets.only(bottom: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              color: ProfileStyle.title.color.withValues(alpha: 0.16),
                              border: Border.all(color: ProfileStyle.title.color.withValues(alpha: 0.6)),
                            ),
                            child: Text(
                              ProfileStyle.title.name.toUpperCase(),
                              style: TextStyle(color: ProfileStyle.title.color, fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 12),
                            ),
                          ),
                        Text(
                          '${me.name} · ${Lf('{p} seti', {'p': me.pack.title})}',
                          style: TextStyle(color: Color.lerp(col, Colors.white, 0.55), fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        _TierCard(id: me.id, onChanged: () => setState(() {})),
                        const SizedBox(height: 14),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              _Stat(
                                sprite: 'bolt',
                                value: w.pro ? '∞' : '${w.tokens}',
                                label: L('Jeton'),
                                onTap: () => showTokenSheet(context),
                              ),
                              const SizedBox(width: 10),
                              _Stat(
                                sprite: 'gem',
                                value: '${w.gems}',
                                label: L('Elmas'),
                                onTap: () => showTokenSheet(context),
                              ),
                              const SizedBox(width: 10),
                              _Stat(sprite: 'person', value: '$ownedCount/${characters.length}', label: L('Karakter')),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + MediaQuery.paddingOf(context).bottom),
                sliver: SliverList.list(
                  children: [
                    if (!w.pro) ...[_ProBanner(onTap: () => showPro(context)), const SizedBox(height: 24)],
                    _SectionTitle(L('KARAKTERLERİM'), L('Dokunarak maçta görüneceğin karakteri seç.')),
                    const SizedBox(height: 10),
                    const _MyCharacters(),
                    const SizedBox(height: 24),
                    _SectionTitle(L('RÜTBEN'), L('Kazandıkça yüksel; maçta en yüksek rütbelinin parası kullanılır.')),
                    const SizedBox(height: 10),
                    const _RankCard(),
                    const SizedBox(height: 24),
                    const LeaderboardCard(),
                    const SizedBox(height: 24),
                    _SectionTitle(L('GÜNLÜK GÖREVLER'), L('Her gün yenilenir; tamamla, elmasını al.')),
                    const SizedBox(height: 10),
                    const MissionsCard(),
                    const SizedBox(height: 24),
                    _SectionTitle(L('BAŞARIMLAR'), L('Bir kez kazanılan kalıcı ödüller.')),
                    const SizedBox(height: 10),
                    const AchievementsCard(),
                    const SizedBox(height: 24),
                    _SectionTitle(L('HESABIM'), L('İlerlemeni yedekle, yeni telefona taşı.')),
                    const SizedBox(height: 10),
                    const CloudCard(),
                    const SizedBox(height: 24),
                    _SectionTitle(L('PARA BİRİMİN'), L('Maçta paranın nasıl görüneceğini seç.')),
                    const SizedBox(height: 10),
                    const CurrencyPicker(),
                  ],
                ),
              ),
            ],
          );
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
        child: Column(
          children: [
            Sprite(sprite, size: 26, cells: 16, shadow: false),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
            ),
            Text(
              label,
              style: const TextStyle(fontSize: 11.5, color: Color(0x99FFFFFF), fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, this.subtitle);
  final String title, subtitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: 2, color: EmuColors.gold),
      ),
      const SizedBox(height: 2),
      Text(subtitle, style: const TextStyle(fontSize: 12.5, color: Color(0x99FFFFFF))),
    ],
  );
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
      child: Row(
        children: [
          const Sprite('crown', size: 40, cells: 16),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  L('EMU PRO'),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                    color: EmuColors.onGold,
                  ),
                ),
                Text(
                  L('Sınırsız jeton ve efsane karakterler'),
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xB3420A16)),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: EmuColors.bordoDark, borderRadius: BorderRadius.circular(12)),
            child: Text(
              L('İncele'),
              style: TextStyle(fontWeight: FontWeight.w900, color: EmuColors.gold),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Para birimi: EMU / ₺ / $ / € ücretsiz, kendi para adı Pro'ya özel.
class CurrencyPicker extends StatelessWidget {
  const CurrencyPicker();

  static const _kinds = [CurrencyKind.emu, CurrencyKind.tl, CurrencyKind.usd, CurrencyKind.eur, CurrencyKind.custom];

  static CurrencyStyle _styleFor(CurrencyKind k) {
    final cur = Currency.instance;
    return switch (k) {
      CurrencyKind.custom => CurrencyStyle(
        k,
        name: cur.customName.isEmpty ? L('Senin') : cur.customName,
        symbol: cur.customSymbol.isEmpty ? '?' : cur.customSymbol,
        color: cur.customColor,
        note: cur.customNote,
      ),
      CurrencyKind.tl => CurrencyStyle(k, note: cur.tlNote),
      CurrencyKind.usd || CurrencyKind.eur => CurrencyStyle(k, note: true),
      CurrencyKind.emu => CurrencyStyle(CurrencyKind.emu, note: cur.emuNote),
    };
  }

  Future<void> _editCustom(BuildContext context) async {
    final cur = Currency.instance;
    final name = TextEditingController(text: cur.customName);
    final sym = TextEditingController(text: cur.customSymbol);
    String? err;
    var color = cur.customColor;
    var note = cur.customNote;
    // Kısa ad, elle değiştirilene kadar tam addan otomatik doldurulur.
    var symTouched = cur.customSymbol.isNotEmpty && cur.customSymbol != Currency.shortFrom(cur.customName);
    await showPixelSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF15100F),
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          final style = CurrencyStyle(
            CurrencyKind.custom,
            name: name.text,
            symbol: sym.text.trim().isEmpty ? '?' : Currency.shortFrom(sym.text),
            color: color,
            note: note,
          );
          return Padding(
            padding: EdgeInsets.fromLTRB(22, 0, 22, 22 + MediaQuery.viewInsetsOf(ctx).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  L('KENDİ PARAN'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 3, color: EmuColors.gold),
                ),
                const SizedBox(height: 18),
                Container(
                  height: 150,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: RadialGradient(
                      colors: [Color(color).withValues(alpha: 0.22), const Color(0x00000000)],
                      radius: 0.8,
                    ),
                  ),
                  child: Center(
                    child: SizedBox(width: 118, height: 130, child: CustomPaint(painter: _PreviewCoin(style))),
                  ),
                ),
                const SizedBox(height: 16),
                _Segment(
                  labels: [L('Madeni'), L('Kağıt')],
                  index: note ? 1 : 0,
                  onChanged: (i) => set(() => note = i == 1),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 34,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final c in Currency.palette)
                        GestureDetector(
                          onTap: () => set(() => color = c),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            margin: const EdgeInsets.only(right: 10),
                            width: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(c),
                              border: Border.all(color: color == c ? Colors.white : Colors.transparent, width: 2.5),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: name,
                  maxLength: Currency.maxName,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (v) => set(() {
                    if (!symTouched) sym.text = Currency.shortFrom(v);
                  }),
                  decoration: InputDecoration(
                    labelText: L('Paranın tam adı'),
                    hintText: L('Kemal Lirası'),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: sym,
                  maxLength: Currency.maxSymbol,
                  textCapitalization: TextCapitalization.characters,
                  onChanged: (_) => set(() => symTouched = true),
                  decoration: InputDecoration(
                    labelText: L('Görünen kısa ad (3 harf)'),
                    hintText: 'KEM',
                    helperText: L('Maçta EMU gibi bu görünür.'),
                    counterText: '',
                  ),
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    err!,
                    style: const TextStyle(color: Color(0xFFFF8A8A), fontWeight: FontWeight.w700),
                  ),
                ],
                const SizedBox(height: 18),
                PxFilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: EmuColors.gold,
                    foregroundColor: EmuColors.onGold,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: () {
                    final e = cur.setCustom(name.text, sym.text, color: color, note: note);
                    if (e != null) {
                      set(() => err = e);
                    } else {
                      Navigator.pop(ctx);
                    }
                  },
                  child: Text(L('KAYDET'), style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _tap(BuildContext context, CurrencyKind k) {
    final cur = Currency.instance;
    if (k != CurrencyKind.custom) {
      cur.kind = k;
    } else if (!Wallet.instance.pro) {
      showPro(context);
    } else if (cur.customName.isEmpty || cur.ownKind == CurrencyKind.custom) {
      _editCustom(context);
    } else {
      cur.kind = CurrencyKind.custom;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cur = Currency.instance;
    return ListenableBuilder(
      listenable: cur,
      builder: (context, _) {
        final k = cur.ownKind;
        final pro = Wallet.instance.pro;
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            color: const Color(0x0FFFFFFF),
            border: Border.all(color: const Color(0x1AFFFFFF)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  for (final e in _kinds)
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _tap(context, e),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            color: k == e ? const Color(0x22E6B53A) : Colors.transparent,
                            border: Border.all(color: k == e ? EmuColors.gold : Colors.transparent, width: 1.5),
                          ),
                          child: Column(
                            children: [
                              SizedBox(
                                width: 38,
                                height: 42,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Positioned.fill(child: CustomPaint(painter: _PreviewCoin(_styleFor(e)))),
                                    if (e == CurrencyKind.custom && !pro)
                                      const Positioned(
                                        right: -6,
                                        top: -6,
                                        child: Sprite('crown', size: 16, cells: 16, shadow: false),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                e == CurrencyKind.custom && cur.customName.isNotEmpty && pro
                                    ? cur.customSymbol
                                    : Currency.label(e),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: k == e ? EmuColors.gold : const Color(0xB3FFFFFF),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (k == CurrencyKind.emu || k == CurrencyKind.tl || k == CurrencyKind.custom) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _Segment(
                        labels: [L('Madeni'), L('Kağıt')],
                        index:
                            switch (k) {
                              CurrencyKind.emu => cur.emuNote,
                              CurrencyKind.tl => cur.tlNote,
                              _ => cur.customNote,
                            }
                            ? 1
                            : 0,
                        onChanged: (i) => switch (k) {
                          CurrencyKind.emu => cur.emuNote = i == 1,
                          CurrencyKind.tl => cur.tlNote = i == 1,
                          _ => cur.customNote = i == 1,
                        },
                      ),
                    ),
                    if (k == CurrencyKind.custom) ...[
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => _editCustom(context),
                        child: _Pill(text: L('Düzenle'), icon: 'gear'),
                      ),
                    ],
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Text(
                Lf('Örnek: {0} bütçe · Maçta en yüksek rütbelinin parası herkese görünür.', {'0': cur.amount(20)}),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Color(0x99FFFFFF), fontWeight: FontWeight.w600),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Sade iki/üç seçenekli bölmeli düğme.
class _Segment extends StatelessWidget {
  const _Segment({required this.labels, required this.index, required this.onChanged});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    height: 40,
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(13)),
    child: Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: index == i ? const Color(0x33FFFFFF) : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  labels[i],
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: index == i ? Colors.white : const Color(0x99FFFFFF),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Rütbe kartı: unvan ve bir sonraki rütbeye ilerleme.
class _RankCard extends StatelessWidget {
  const _RankCard();

  @override
  Widget build(BuildContext context) {
    final (p, left) = PlayerRank.progress();
    final title = PlayerRank.title();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(colors: [Color(0x26E6B53A), Color(0x0AE6B53A)]),
        border: Border.all(color: const Color(0x40E6B53A)),
      ),
      child: Row(
        children: [
          const Sprite('crown', size: 34, cells: 16),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      title.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.6,
                        color: EmuColors.gold,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      left == 0 ? L('En yüksek rütbe') : Lf('{0} puan kaldı', {'0': left}),
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0x99FFFFFF)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: p,
                    minHeight: 6,
                    backgroundColor: const Color(0x1FFFFFFF),
                    valueColor: const AlwaysStoppedAnimation(EmuColors.gold),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewCoin extends CustomPainter {
  _PreviewCoin(this.style);
  final CurrencyStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final cur = Currency.instance;
    cur.preview = style;
    EmuCoinPainter.paintCoin(canvas, Offset.zero, size.width, const Color(0xFFB8344B), label: false);
    cur.preview = null;
  }

  @override
  bool shouldRepaint(_PreviewCoin o) => o.style.toJson().toString() != style.toJson().toString();
}

/// Sahip olunan karakterler: yatay şerit, seçili olan altın halkalı.
class _MyCharacters extends StatelessWidget {
  const _MyCharacters();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // Seçim değişince halka hemen yeni karaktere geçsin.
    listenable: Wallet.instance,
    builder: (context, _) => _list(),
  );

  Widget _list() {
    final w = Wallet.instance;
    final mine = [
      for (final c in characters)
        if (w.owns(c.id)) c,
    ];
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
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: sel ? const Color(0x33E6B53A) : const Color(0x14FFFFFF),
                    border: Border.all(color: sel ? EmuColors.gold : const Color(0x22FFFFFF), width: sel ? 2.5 : 1),
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      CharacterAvatar(c, size: 58, aura: false),
                      if (CharLevel.tierIndex(c.id) > 0)
                        Positioned(bottom: -4, child: TierChip(CharLevel.tierIndex(c.id), small: true)),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  c.name,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: sel ? EmuColors.gold : const Color(0xCCFFFFFF),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Mağazadaki set kutucuğu: hepsi aynı boyda; dokununca ayrıntı açılır.
/// Karakter seti kartı (mağazadaki setler ızgarası).
class PackTile extends StatelessWidget {
  const PackTile({super.key, required this.pack});
  final CharacterPack pack;

  @override
  Widget build(BuildContext context) {
    final w = Wallet.instance;
    final chars = characters.where((c) => c.pack == pack).toList();
    final owned = w.ownsPack(pack);
    final col = Color(pack.color);
    final free = pack.price == 0 && !pack.pro;
    final Widget price = owned
        ? _Pill(text: L('Senin'), icon: 'ok')
        : pack.pro
        ? _Pill(text: L('Pro ile aç'), icon: 'c_legend', gold: true, button: true)
        : _Pill(text: Store.instance.price(Store.idForPack(pack) ?? '') ?? '${pack.price}', icon: Store.instance.price(Store.idForPack(pack) ?? '') == null ? 'gem' : null, gold: true, button: true);
    return GestureDetector(
      onTap: () => showPackSheet(context, pack),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(col, Colors.black, free ? 0.68 : 0.42)!, Color.lerp(col, Colors.black, 0.86)!],
          ),
          border: Border.all(color: pack.pro ? const Color(0xFFFFD86A) : col.withValues(alpha: free ? 0.3 : 0.7), width: pack.pro ? 2.4 : 1.4),
          boxShadow: pack.pro ? const [BoxShadow(color: Color(0x99FFC83D), blurRadius: 18)] : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (pack.pro) ...[const Sprite('c_legend', size: 22, cells: 16, shadow: false), const SizedBox(width: 6)],
                Expanded(
                  child: Text(
              pack.title.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5,
                color: Colors.white,
              ),
                  ),
                ),
              ],
            ),
            Text(
              free ? Lf('{0} karakter', {'0': chars.length}) : '${chars.where((c) => w.owns(c.id)).length}/${chars.length} ${owned || ProfileStyle.rewardOf(pack) == null ? L('karakter') : L('· ödül: çerçeve')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color.lerp(col, Colors.white, 0.55)),
            ),
            const Spacer(),
            // Karakterler üst üste binmiş küçük bir grup.
            SizedBox(
              height: 64,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  for (var i = 0; i < chars.length; i++)
                    Align(
                      alignment: Alignment(
                        chars.length == 1
                            ? 0
                            : (chars.length == 2 ? -0.4 + 0.8 * i : -0.85 + 1.7 * i / (chars.length - 1)),
                        0,
                      ),
                      child: CharacterAvatar(chars[i], size: 58, animate: false, aura: false),
                    ),
                ],
              ),
            ),
            const Spacer(),
            Align(alignment: Alignment.center, child: FittedBox(fit: BoxFit.scaleDown, child: price)),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, this.icon, this.gold = false, this.button = false});
  /// Basılabilir görünüm: gölge, çerçeve ve ok.
  final bool button;
  final String text;
  final String? icon;
  final bool gold;

  @override
  Widget build(BuildContext context) => Container(
    height: button ? 38 : 32,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(11),
      gradient: gold ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE38A), Color(0xFFD9A12A)]) : null,
      color: gold ? null : const Color(0x332FBF86),
      border: button ? Border.all(color: const Color(0xFFFFF4C8), width: 1.5) : null,
      boxShadow: button ? const [BoxShadow(color: Color(0xFF7A4E08), offset: Offset(0, 4))] : null,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Sprite(icon!, size: 16, cells: 16, shadow: false), const SizedBox(width: 5)],
        Text(
          text,
          style: TextStyle(
            fontSize: button ? 16 : 14,
            fontWeight: FontWeight.w900,
            color: gold ? EmuColors.onGold : const Color(0xFF5FE0A6),
          ),
        ),
        if (button) ...[const SizedBox(width: 4), Icon(Icons.chevron_right_rounded, size: 20, color: EmuColors.onGold)],
      ],
    ),
  );
}

/// Set ayrıntısı: karakterler, özellikler ve satın alma seçenekleri.
Future<void> showPackSheet(BuildContext context, CharacterPack pack) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'set',
  barrierColor: const Color(0xCC000000),
  transitionDuration: const Duration(milliseconds: 380),
  transitionBuilder: (_, a, _, child) => FadeTransition(
    opacity: a,
    child: ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: child),
  ),
  pageBuilder: (ctx, _, _) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: CustomPaint(
        painter: PixelPanelPainter(3, const Color(0xF2221A3A), rampGold),
        child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(9, 18, 9, 9),
          child: _packSheetBody(ctx, pack),
        ),
      ),
      ),
    ),
  ),
);

Widget _packSheetBody(BuildContext context, CharacterPack pack) => Builder(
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                pack.title.toUpperCase(),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                  color: Color.lerp(col, Colors.white, 0.3),
                ),
              ),
              Text(
                pack.tagline,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xB3FFFFFF)),
              ),
              const SizedBox(height: 14),
              // Altı karakterli setler ekrana sığmaz: yana kaydırılır.
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: MediaQuery.sizeOf(context).width - 40),
                  child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final (k, c) in chars.indexed)
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: Duration(milliseconds: 520 + 140 * k),
                      curve: Curves.elasticOut,
                      builder: (_, v, child) => Transform.translate(
                        offset: Offset(0, 60 * (1 - v.clamp(0, 1))),
                        child: Transform.scale(scale: v.clamp(0, 1.2), child: child),
                      ),
                      child: GestureDetector(
                      onTap: () {
                        if (w.owns(c.id)) w.selected = c.id;
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: w.selected == c.id ? EmuColors.gold : Colors.transparent,
                                width: 2.5,
                              ),
                            ),
                            child: CheerAvatar(c, size: 80),
                          ),
                          Text(
                            c.name,
                            style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                          SizedBox(width: 92, child: FittedBox(fit: BoxFit.scaleDown, child: Text(L(EmuCheer.of(c).name), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFFFFE07A))))),
                        ],
                      ),
                      ),
                    ),
                    ),
                ],
              ),
                ),
              ),
              if (ProfileStyle.rewardOf(pack) case final f?) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    FramedAvatar(frame: f, size: 58, child: CharacterAvatar(characterById(w.selected) ?? characters.first, size: 40, animate: false, aura: false)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        owned
                            ? Lf('Set tamam! {0} çerçevesi senin.', {'0': L(f.name)})
                            : Lf('{0}/{1} karakter sende. Hepsini topla, {2} çerçevesi bedava gelsin.', {'0': chars.where((c) => w.owns(c.id)).length, '1': chars.length, '2': L(f.name)}),
                        style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.25, fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (owned && ProfileStyle.frame.id != f.id) TextButton(onPressed: () => ProfileStyle.selectFrame(f.id), child: Text(L('TAK'), style: const TextStyle(color: Color(0xFFFFE07A), fontSize: 16, fontWeight: FontWeight.w900))),
                  ],
                ),
              ],
              if (pack.perks.isNotEmpty) ...[
                const SizedBox(height: 14),
                for (final p in pack.perks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        const Sprite('star', size: 16, cells: 12, shadow: false),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            p,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 14),
              if (owned)
                Center(
                  child: _Pill(text: L('Bu set senin'), icon: 'ok'),
                )
              else if (pack.pro)
                _BigBuy(label: L('Pro ile aç'), gold: true, onTap: () => showPro(ctx))
              else ...[
                // Para ile satış yalnızca ürün mağazada tanımlı ve yüklendiyse görünür.
                if (Store.instance.price(Store.idForPack(pack) ?? '') != null)
                  _BigBuy(
                    label: Lf('{0} ile satın al', {'0': Store.instance.price(Store.idForPack(pack) ?? '')}),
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
                  label: Lf('{0} elmas ile al  (elmasın: {1})', {'0': pack.price, '1': w.gems}),
                  sprite: 'gem',
                  onTap: () {
                    if (w.buyPack(pack)) {
                      _snack(ctx, Lf('{p} seti senin!', {'p': pack.title}));
                    } else {
                      showGemShort(ctx, pack.price);
                    }
                  },
                ),
              ],
            ],
          ),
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
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (sprite != null) ...[Sprite(sprite!, size: 20, cells: 16, shadow: false), const SizedBox(width: 8)],
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: gold ? EmuColors.onGold : Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}


/// Seçili karakterin kademesi, ilerleme çubuğu ve elmasla yükseltme.
class _TierCard extends StatelessWidget {
  const _TierCard({required this.id, required this.onChanged});
  final String id;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final ti = CharLevel.tierIndex(id);
    final t = charTiers[ti];
    final n = CharLevel.next(id);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(colors: [t.color.withValues(alpha: 0.22), const Color(0xFF15141A)]),
        border: Border.all(color: t.color.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: [
          const Sprite('medal', size: 34, cells: 16, shadow: false),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  TierChip(ti),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      n == null ? L('En üst kademe!') : Lf('{0} için {1} XP', {'0': n.name, '1': n.xp - CharLevel.xp(id)}),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Colors.white70),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: CharLevel.progress(id),
                    minHeight: 7,
                    backgroundColor: const Color(0x22FFFFFF),
                    valueColor: AlwaysStoppedAnimation(n?.color ?? t.color),
                  ),
                ),
                const SizedBox(height: 5),
                Text(L('Galibiyet +50 XP · her maç +20 XP'),
                    style: TextStyle(fontSize: 10.5, color: Colors.white38, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          if (n != null) ...[
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () {
                final ok = CharLevel.upgrade(id);
                ScaffoldMessenger.of(context).showSnackBar(
                  emuSnack(ok ? Lf('Karakterin {0} oldu!', {'0': n.name}) : Lf('Yeterli elmasın yok ({0} gerekli).', {'0': n.upgradePrice}), error: !ok),
                );
                onChanged();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(colors: [n.color, Color.lerp(n.color, Colors.black, 0.3)!]),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(L('YÜKSELT'), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 10, color: Color(0xFF15110A))),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      const Sprite('gem', size: 14, cells: 16, shadow: false),
                      const SizedBox(width: 3),
                      Text('${n.upgradePrice}', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF15110A))),
                    ]),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
