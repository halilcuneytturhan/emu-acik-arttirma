import 'dart:ui' show ImageFilter;
import 'dart:math';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';
import '../core/ads.dart';
import '../core/ball_skin.dart';
import '../core/cup.dart';
import '../core/gift.dart';
import '../core/goal_fx.dart';
import '../widgets/name_sheet.dart';
import '../match/kit.dart';
import '../match/tournament_screen.dart';
import '../core/profile_style.dart';
import '../core/season.dart';
import '../core/store.dart';
import '../core/wallet.dart';
import '../widgets/character_avatar.dart';
import '../widgets/sprites.dart';
import 'pro_screen.dart';
import 'profile_screen.dart';
import 'season_screen.dart';

void _snack(BuildContext context, String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

Future<void> showShop(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ShopScreen()));

const _card = Color(0xFF16151C);
const _cardEdge = Color(0x1FFFFFFF);
const _goldGrad = LinearGradient(colors: [Color(0xFFFFE08A), Color(0xFFE6B53A), Color(0xFFC98E1F)]);
const _ink = Color(0xFF1A1206);

/// Mağaza: elmas paketleri, jeton, karakterler (tek tek elmasla ya da düşük
/// ücretle), setler ve Pro.
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  final _store = Store.instance;
  int _tab = 0;
  final _pages = PageController(viewportFraction: 0.56);

  void _goTab(int i) {
    setState(() => _tab = i);
    _pages.animateToPage(i, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  }

  /// Kartlar: ad, simge, içerdiği bölümler (aşağıdaki part() numaraları), iki renk.
  static const _tabs = <(String, String, List<int>, Color, Color)>[
    ('Öne Çıkan', 'star', [0], Color(0xFFFFB534), Color(0xFFFF6A3D)),
    ('Elmas', 'gem', [1, 4], Color(0xFF5B7CFF), Color(0xFF22D3EE)),
    ('Karakterler', 'smile', [2, 3], Color(0xFFE040FB), Color(0xFF7C3AED)),
    ('Gol Efekti', 'bolt', [5], Color(0xFFFF4D8D), Color(0xFFFFB534)),
    ('Toplar', 'ball', [6], Color(0xFF34D399), Color(0xFF0EA5E9)),
    ('Formalar', 'person', [8], Color(0xFFF43F5E), Color(0xFF8B5CF6)),
    ('Profil', 'crown', [7], Color(0xFF22D3EE), Color(0xFF6366F1)),
  ];

  @override
  void initState() {
    super.initState();
    _store.addListener(_onStore);
  }

  @override
  void dispose() {
    _store.removeListener(_onStore);
    _pages.dispose();
    super.dispose();
  }

  void _onStore() {
    final m = _store.message;
    if (m != null && mounted) {
      _store.message = null;
      _snack(context, m);
    }
    if (mounted) setState(() {});
  }

  /// Küçük pakete göre lira başına kaç fazla elmas (mağaza fiyatı yoksa liste fiyatı).
  String? _bonus(List<MapEntry<String, int>> b, int i) {
    double? price(String id) =>
        _store.rawPrice(id) ??
        double.tryParse((Store.listPrices[id] ?? '').replaceAll(RegExp(r'[^0-9,]'), '').replaceAll(',', '.'));
    final p0 = price(b[0].key), pi = price(b[i].key);
    if (p0 == null || pi == null || p0 <= 0 || pi <= 0) return null;
    final pct = ((b[i].value / pi) / (b[0].value / p0) - 1) * 100;
    return pct < 1 ? null : '+%${pct.round()}';
  }

  Future<void> _startCup(Wallet w) async {
    final free = WeeklyCup.proFreeAvailable;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF15131C),
        title: const Text('HAFTALIK KUPA', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, color: EmuColors.gold)),
        content: Text(
          '4 takımlı eleme. Efsane futbolculardan kurulan takımınla yarı final ve final oyna.\n\n'
          'Şampiyon: ${WeeklyCup.championGems} elmas\nFinalist: ${WeeklyCup.finalistGems} elmas\n\n'
          'Giriş: ${free ? 'Pro ile bu hafta ücretsiz' : '${WeeklyCup.entryGems} elmas'}',
          style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, height: 1.4),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: EmuColors.gold, foregroundColor: Colors.black),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Katıl', style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (!WeeklyCup.enter()) {
      _snack(context, 'Yeterli elmasın yok (${w.gems}/${WeeklyCup.entryGems}).');
      return;
    }
    final name = playerDisplayName();
    final teams = await WeeklyCup.teams(name.isEmpty ? 'Takımın' : name);
    if (!mounted) return;
    await showTournament(
      context,
      teams: teams,
      human: 0,
      onFinished: (place) {
        final g = WeeklyCup.reward(place);
        if (g > 0 && mounted) _snack(context, place == 0 ? 'Şampiyonsun! +$g elmas' : 'Finalist! +$g elmas');
      },
    );
  }

  void _buy(String id) {
    if (_store.price(id) == null) {
      _snack(context, 'Mağazaya şu an bağlanılamadı. Biraz sonra tekrar dene.');
      return;
    }
    _store.buy(id);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Wallet.instance,
    builder: (context, _) {
      final w = Wallet.instance;
      final sellable = characters.where((c) => Wallet.characterPrice(c) > 0).toList();
      final bundles = Store.gemBundles.entries.toList();
      List<Widget> part(int p) => switch (p) {
                    0 => [
            // Pro: en üstte, premium afiş
            _ProBanner(active: w.pro, onTap: () => showPro(context)),
                    ],
                    1 => [
            const _Title('ELMAS', sub: 'Jeton, karakter ve setler için'),
            SizedBox(
              height: 214,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < bundles.length; i++)
                    Expanded(
                      child: _GemCard(
                        gems: bundles[i].value,
                        price: _store.displayPrice(bundles[i].key),
                        tag: i == 1 ? 'EN POPÜLER' : (i == 2 ? 'EN AVANTAJLI' : null),
                        bonus: i == 0 ? null : _bonus(bundles, i),
                        featured: i == 1,
                        onTap: _store.busy ? null : () => _buy(bundles[i].key),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _GiftPanel(store: _store, onBuy: _buy),
                    ],
                    2 => [
            const _Title('KARAKTERLER', sub: 'Oyunda seni temsil eder'),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.66,
              children: [
                for (final c in sellable)
                  _CharCard(
                    character: c,
                    owned: w.owns(c.id),
                    selected: w.selected == c.id,
                    gemPrice: Wallet.characterPrice(c),
                    moneyPrice: _store.price(Store.characterId(c)),
                    onSelect: () => w.selected = c.id,
                    onGems: () {
                      if (w.buyCharacter(c)) {
                        w.selected = c.id;
                        _snack(context, '${c.name} artık senin!');
                      } else {
                        _snack(context, 'Yeterli elmasın yok (${w.gems}/${Wallet.characterPrice(c)}).');
                      }
                    },
                    onMoney: _store.busy ? null : () => _buy(Store.characterId(c)),
                  ),
              ],
            ),
                    ],
                    3 => [
            const _Title('SETLER', sub: 'Bir setteki tüm karakterler'),
            for (final p in packs.where((p) => p.price > 0 || p.pro))
              _Row(
                leading: _IconTile(
                  color: Color(p.color),
                  child: CharacterAvatar(characters.firstWhere((c) => c.pack == p), size: 40, animate: false, aura: false),
                ),
                title: '${p.name} seti',
                subtitle: p.tagline,
                action: w.ownsPack(p)
                    ? const _Pill('Senin', owned: true)
                    : (p.pro ? const _Pill('Pro') : _GemPrice(p.price)),
                onTap: () => showPackSheet(context, p),
              ),
                    ],
                    5 => [
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.78,
                        children: [
                          for (final fx in goalEffects)
                            _FxRow(
                              fx: fx,
                              owned: GoalFxStore.owns(fx.id),
                              selected: GoalFxStore.selected.id == fx.id,
                              onTap: () {
                                if (GoalFxStore.owns(fx.id)) {
                                  GoalFxStore.select(fx.id);
                                } else if (GoalFxStore.buy(fx)) {
                                  _snack(context, '${fx.name} efekti artık senin!');
                                } else {
                                  _snack(context, 'Yeterli elmasın yok (${w.gems}/${fx.price}).');
                                }
                              },
                            ),
                        ],
                      ),
                    ],
                    6 => [
                      GridView.count(
                        crossAxisCount: 3,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 0.72,
                        children: [
                          for (final b in ballSkins)
                            _BallCard(
                              skin: b,
                              owned: BallSkinStore.owns(b.id),
                              selected: BallSkinStore.selected.id == b.id,
                              onTap: () {
                                if (BallSkinStore.owns(b.id)) {
                                  BallSkinStore.select(b.id);
                                } else if (BallSkinStore.buy(b)) {
                                  _snack(context, '${b.name} topu artık senin!');
                                } else {
                                  _snack(context, 'Yeterli elmasın yok (${w.gems}/${b.price}).');
                                }
                              },
                            ),
                        ],
                      ),
                    ],
                    8 => [
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.82,
                        children: [
                          for (final k in kitSets)
                            _StyleCard(
                              selected: KitSetStore.selected?.id == k.id,
                              owned: KitSetStore.owned.contains(k.id),
                              price: k.price,
                              name: k.name,
                              accent: k.kit.primary.computeLuminance() < 0.05 ? k.kit.secondary : k.kit.primary,
                              kind: 'Forma',
                              preview: SizedBox(width: 110, height: 110, child: CustomPaint(painter: _ShirtPreview(k.kit))),
                              onTap: () {
                                if (KitSetStore.owned.contains(k.id)) {
                                  KitSetStore.select(KitSetStore.selected?.id == k.id ? null : k.id);
                                } else if (KitSetStore.buy(k)) {
                                  _snack(context, '${k.name} forması artık senin! Maçta bununla çıkacaksın.');
                                } else {
                                  _snack(context, 'Yeterli elmasın yok (${w.gems}/${k.price}).');
                                }
                                setState(() {});
                              },
                            ),
                        ],
                      ),
                    ],
                    7 => [
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: Text('ÇERÇEVELER', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, color: EmuColors.gold, fontSize: 13)),
                      ),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.82,
                        children: [
                          for (final f in profileFrames)
                            _StyleCard(
                              selected: ProfileStyle.frame.id == f.id,
                              owned: ProfileStyle.ownedFrames.contains(f.id),
                              price: f.price,
                              name: f.name,
                              accent: f.colors.isEmpty ? Colors.white54 : f.colors[1],
                              preview: FramedAvatar(
                                frame: f,
                                size: 118,
                                child: CharacterAvatar(characterById(w.selected) ?? characters.first, size: 86, aura: false),
                              ),
                              onTap: () {
                                if (ProfileStyle.ownedFrames.contains(f.id)) {
                                  ProfileStyle.selectFrame(f.id);
                                } else if (ProfileStyle.buyFrame(f)) {
                                  _snack(context, '${f.name} çerçevesi artık senin!');
                                } else {
                                  _snack(context, 'Yeterli elmasın yok (${w.gems}/${f.price}).');
                                }
                              },
                            ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.only(top: 20, bottom: 10),
                        child: Text('UNVANLAR', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, color: EmuColors.gold, fontSize: 13)),
                      ),
                      Column(
                        children: [
                          for (final t in profileTitles.where((t) => t.id != 'none'))
                            _TitleChip(
                              title: t,
                              owned: ProfileStyle.ownedTitles.contains(t.id),
                              selected: ProfileStyle.title.id == t.id,
                              onTap: () {
                                if (ProfileStyle.ownedTitles.contains(t.id)) {
                                  ProfileStyle.selectTitle(t.id);
                                } else if (ProfileStyle.buyTitle(t)) {
                                  _snack(context, '"${t.name}" unvanı artık senin!');
                                } else {
                                  _snack(context, 'Yeterli elmasın yok (${w.gems}/${t.price}).');
                                }
                              },
                            ),
                        ],
                      ),
                    ],
                    _ => [
            const _Title('JETON', sub: 'Her maç 1 jeton'),
            _Row(
              leading: const _IconTile(child: Sprite('bolt', size: 28, cells: 16)),
              title: '1 jeton',
              subtitle: w.pro ? 'Pro ile sınırsız oynuyorsun' : 'Elindeki jeton: ${w.tokens}',
              action: _GemPrice(Wallet.gemsPerToken),
              onTap: () {
                if (!w.buyTokenWithGems()) _snack(context, 'Yeterli elmasın yok (${w.gems}/${Wallet.gemsPerToken}).');
              },
            ),
            if (!w.pro && Ads.instance.rewardedLeft > 0)
              _Row(
                leading: const _IconTile(child: Sprite('play', size: 20, cells: 16, shadow: false)),
                title: 'Reklam izle → 1 jeton',
                subtitle: 'Kısa bir reklam · bugün ${Ads.instance.rewardedLeft} hak',
                action: const _Pill('İzle'),
                onTap: () async {
                  final ok = await Ads.instance.watchForToken();
                  if (!context.mounted) return;
                  _snack(context, ok ? '+1 jeton!' : 'Şu an reklam yok, biraz sonra tekrar dene.');
                },
              ),
                    ],
      };
      // Karttaki büyük sayı ve alt yazı.
      (String, String) stat(int i) => switch (i) {
        0 => ('${limitedTimeLeft().inDays > 0 ? '${limitedTimeLeft().inDays}g' : '${limitedTimeLeft().inHours}sa'}', 'vitrin yenilenir'),
        1 => ('${w.gems}', 'elmasın'),
        2 => ('${sellable.where((c) => w.owns(c.id)).length}/${sellable.length}', 'karakter senin'),
        3 => ('${goalEffects.where((f) => GoalFxStore.owns(f.id)).length}/${goalEffects.length}', 'efekt senin'),
        4 => ('${ballSkins.where((b) => BallSkinStore.owns(b.id)).length}/${ballSkins.length}', 'top senin'),
        5 => ('${KitSetStore.owned.length}/${kitSets.length}', 'forma senin'),
        _ => ('${ProfileStyle.ownedFrames.length + ProfileStyle.ownedTitles.length}', 'çerçeve ve unvan'),
      };
      final tab = _tab;
      return Scaffold(
        backgroundColor: const Color(0xFF0B0A0F),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0B0A0F),
          surfaceTintColor: Colors.transparent,
          title: const Text('MAĞAZA', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 4, fontSize: 18)),
          centerTitle: true,
        ),
        body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 36),
            children: [
              // Videodaki gibi: noktalı halka, ortada elmas; seçili kartın rengi halkada parlar.
              _StoreRing(
                value: w.gems,
                index: tab,
                count: _tabs.length,
                color: _tabs[tab].$4,
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 196,
                child: OverflowBox(
                  maxWidth: MediaQuery.sizeOf(context).width,
                  child: PageView.builder(
                    controller: _pages,
                    scrollBehavior: ScrollConfiguration.of(context).copyWith(
                      dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse, PointerDeviceKind.trackpad, PointerDeviceKind.stylus},
                    ),
                    itemCount: _tabs.length,
                    onPageChanged: (i) => setState(() => _tab = i),
                    itemBuilder: (context, i) => AnimatedBuilder(
                      animation: _pages,
                      builder: (context, child) {
                        final page = _pages.hasClients && _pages.position.haveDimensions ? (_pages.page ?? 0) : _tab.toDouble();
                        final d = (page - i).abs().clamp(0.0, 1.0);
                        return Transform.scale(scale: 1 - d * 0.14, child: Opacity(opacity: 1 - d * 0.45, child: child));
                      },
                      child: _GlowCard(
                        icon: _tabs[i].$2,
                        label: _tabs[i].$1,
                        big: stat(i).$1,
                        small: stat(i).$2,
                        a: _tabs[i].$4,
                        b: _tabs[i].$5,
                        onTap: () => _goTab(i),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _tabs.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == tab ? 16 : 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: i == tab ? _tabs[tab].$4 : const Color(0x44FFFFFF),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              if (tab == 0) ...[
                const _ShowcaseHeader(),
                const SizedBox(height: 16),
                const _Title('FIRSATLAR', sub: 'Süreli teklifler'),
            if (w.offerVisible) ...[
              _StarterOffer(
                price: _store.displayPrice(Store.starterOfferId),
                left: w.offerLeft,
                onTap: _store.busy ? null : () => _buy(Store.starterOfferId),
              ),
              const SizedBox(height: 14),
            ],
            _LimitedCard(
              character: limitedThisWeek(),
              left: limitedTimeLeft(),
              owned: w.owns(limitedThisWeek().id),
              moneyPrice: _store.price(Store.limitedId(limitedThisWeek())),
              onGems: () {
                if (w.buyLimited()) {
                  w.selected = limitedThisWeek().id;
                  _snack(context, '${limitedThisWeek().name} artık senin!');
                } else {
                  _snack(context, 'Yeterli elmasın yok (${w.gems}/$limitedGemPrice).');
                }
              },
              onMoney: _store.busy ? null : () => _buy(Store.limitedId(limitedThisWeek())),
            ),
            const SizedBox(height: 22),
            const _Title('ETKİNLİKLER', sub: 'Oyna, ilerle, ödül kazan'),
            _SeasonEntry(onTap: () async {
              await showSeason(context);
              if (mounted) setState(() {});
            }),
            const SizedBox(height: 14),
            _CupEntry(onTap: () => _startCup(w)),
            const SizedBox(height: 22),
            _Title('ELMAS', sub: 'Tümü için kaydır ya da dokun'),
            _QuickGems(
              packs: [for (final b in bundles) (b.value, _store.displayPrice(b.key))],
              onTap: () => _goTab(1),
            ),
            const SizedBox(height: 22),
            const _Title('ÜYELİK'),
                                  ],
              for (final p in _tabs[tab].$3) ...[...part(p), const SizedBox(height: 18)],
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: _store.busy ? null : _store.restore,
                  child: const Text(
                    'Satın alımları geri yükle',
                    style: TextStyle(color: Color(0x99FFFFFF), fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
              ),
            ],
          ),
      );
    },
  );
}

/// Mağaza başındaki noktalı halka: ortada elmas sayısı, seçili kartın yerinde
/// o kartın renginde parlayan bir nokta kümesi (kart değişince oraya kayar).
class _StoreRing extends StatefulWidget {
  const _StoreRing({required this.value, required this.index, required this.count, required this.color});
  final int value, index, count;
  final Color color;
  @override
  State<_StoreRing> createState() => _StoreRingState();
}

class _StoreRingState extends State<_StoreRing> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 210,
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: widget.index / widget.count),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
      builder: (_, pos, _) => TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: widget.color),
        duration: const Duration(milliseconds: 420),
        builder: (_, col, _) => Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: _c,
              builder: (_, _) => CustomPaint(size: const Size(210, 210), painter: _StoreRingPainter(pos, col ?? widget.color, _c.value)),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(end: widget.value.toDouble()),
                      duration: const Duration(milliseconds: 700),
                      builder: (_, v, _) => Text(
                        '${v.round()}',
                        style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w900, color: Colors.white, height: 1),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Padding(padding: EdgeInsets.only(bottom: 4), child: SpinningGem(size: 18)),
                  ],
                ),
                const SizedBox(height: 4),
                const Text('Elmasın', style: TextStyle(fontSize: 11, color: Color(0x99FFFFFF), fontWeight: FontWeight.w700)),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _StoreRingPainter extends CustomPainter {
  _StoreRingPainter(this.pos, this.color, this.t);
  final double pos, t;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final head = pos * 2 * pi;
    for (var ring = 0; ring < 4; ring++) {
      final r = size.width / 2 - 10 - ring * 8;
      final n = 72 - ring * 9;
      for (var i = 0; i < n; i++) {
        final a = i / n * 2 * pi;
        var d = (a - head).abs() % (2 * pi);
        if (d > pi) d = 2 * pi - d;
        // Seçili kartın yerindeki küme parlak ve iri, hafifçe titreşir.
        final lit = d < 0.42 ? pow(1 - d / 0.42, 1.6).toDouble() : 0.0;
        final tw = 0.5 + 0.5 * sin(t * 2 * pi + i * 1.7 + ring);
        final p = c + Offset(cos(a - pi / 2), sin(a - pi / 2)) * r;
        final base = Color.fromRGBO(255, 255, 255, 0.18 + 0.12 * tw);
        final col = Color.lerp(base, color, lit)!;
        if (lit > 0) canvas.drawCircle(p, 2 + lit * 3, Paint()..color = color.withValues(alpha: 0.25 * lit)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
        canvas.drawCircle(p, 1.2 + lit * 2.0, Paint()..color = col);
      }
    }
  }

  @override
  bool shouldRepaint(_StoreRingPainter o) => o.pos != pos || o.color != color || o.t != t;
}

/// Kaydırılan parlak kart: üstte simge ve ad, altta büyük sayı; altı kartın renginde parlar.
class _GlowCard extends StatelessWidget {
  const _GlowCard({required this.icon, required this.label, required this.big, required this.small, required this.a, required this.b, required this.onTap});
  final String icon, label, big, small;
  final Color a, b;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 6),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: a.withValues(alpha: 0.55), width: 1.2),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0xFF15131C), Color.lerp(const Color(0xFF15131C), a, 0.55)!, a, b],
          stops: const [0, 0.42, 0.78, 1],
        ),
        boxShadow: [BoxShadow(color: a.withValues(alpha: 0.35), blurRadius: 22, offset: const Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Sprite(icon, size: 20, shadow: false),
              const SizedBox(width: 7),
              Expanded(
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
              ),
            ],
          ),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(big, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: Colors.white, height: 1)),
          ),
          const SizedBox(height: 4),
          Text(small, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xDDFFFFFF))),
        ],
      ),
    ),
  );
}

class _Title extends StatelessWidget {
  const _Title(this.text, {this.sub});
  final String text;
  final String? sub;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12, left: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          text,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 3, color: EmuColors.gold),
        ),
        if (sub != null) ...[
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              sub!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: Color(0x73FFFFFF), fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ],
    ),
  );
}

class _ProBanner extends StatelessWidget {
  const _ProBanner({required this.active, required this.onTap});
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3A2A0C), Color(0xFF1C1508), Color(0xFF2B1F0A)],
        ),
        border: Border.all(color: const Color(0x99E6B53A), width: 1.2),
        boxShadow: const [BoxShadow(color: Color(0x40E6B53A), blurRadius: 24, spreadRadius: -6)],
      ),
      child: Row(
        children: [
          const Sprite('crown', size: 44, cells: 16, shadow: false),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShaderMask(
                  shaderCallback: (r) => _goldGrad.createShader(r),
                  child: const Text(
                    'EMU PRO',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 2, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Sınırsız jeton · Günde 2 çark\nEfsane seti · Özel forma',
                  style: TextStyle(fontSize: 12.5, height: 1.35, color: Color(0xCCFFFFFF), fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          _Pill(active ? 'Aktif' : 'İncele', owned: active),
        ],
      ),
    ),
  );
}

class _GemCard extends StatelessWidget {
  const _GemCard({
    required this.gems,
    required this.price,
    required this.onTap,
    this.tag,
    this.bonus,
    this.featured = false,
  });
  final int gems;
  final String price;
  final String? tag, bonus;
  final bool featured;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      height: featured ? 214 : 196,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: featured
              ? const [Color(0xFF2A4C78), Color(0xFF142238)]
              : const [Color(0xFF1C2C42), Color(0xFF11161F)],
        ),
        border: Border.all(color: featured ? const Color(0xFF7FD8FF) : const Color(0x447FD8FF), width: featured ? 1.6 : 1),
        boxShadow: featured ? const [BoxShadow(color: Color(0x557FD8FF), blurRadius: 20, spreadRadius: -6)] : null,
      ),
      child: Column(
        children: [
          Container(
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(19)),
              gradient: tag == null ? null : (featured ? _goldGrad : const LinearGradient(colors: [Color(0xFF7FD8FF), Color(0xFF4FA8E0)])),
            ),
            child: tag == null
                ? null
                : Text(tag!, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, letterSpacing: 0.8, color: _ink)),
          ),
          const Spacer(),
          SpinningGem(size: gems >= 400 ? 50 : (gems >= 150 ? 44 : 36), delay: (gems % 7) / 7),
          const SizedBox(height: 8),
          Text('$gems', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, height: 1)),
          const SizedBox(height: 2),
          Text(
            bonus == null ? 'elmas' : 'elmas · $bonus',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: bonus == null ? const Color(0x99FFFFFF) : const Color(0xFF7CE38B),
            ),
          ),
          const Spacer(),
          Container(
            margin: const EdgeInsets.fromLTRB(8, 0, 8, 10),
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: featured ? _goldGrad : null,
              color: featured ? null : const Color(0xFF7FD8FF),
            ),
            child: FittedBox(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(price, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: _ink)),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.child, this.color = const Color(0xFFE6B53A)});
  final Widget child;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: 50,
    height: 50,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [color.withValues(alpha: 0.32), color.withValues(alpha: 0.08)],
      ),
      border: Border.all(color: color.withValues(alpha: 0.35)),
    ),
    child: child,
  );
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {this.owned = false});
  final String text;
  final bool owned;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      gradient: owned ? null : _goldGrad,
      color: owned ? const Color(0x22FFFFFF) : null,
      border: owned ? Border.all(color: const Color(0x55E6B53A)) : null,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (owned) ...[Sprite('check', size: 16, cells: 16, shadow: false), const SizedBox(width: 4)],
        Text(
          text,
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: owned ? EmuColors.gold : _ink),
        ),
      ],
    ),
  );
}

class _GemPrice extends StatelessWidget {
  const _GemPrice(this.gems);
  final int gems;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), gradient: _goldGrad),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Sprite('gem', size: 16, cells: 16, shadow: false),
        const SizedBox(width: 5),
        Text('$gems', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: _ink)),
      ],
    ),
  );
}

class _CharCard extends StatelessWidget {
  const _CharCard({
    required this.character,
    required this.owned,
    required this.selected,
    required this.gemPrice,
    required this.moneyPrice,
    required this.onSelect,
    required this.onGems,
    required this.onMoney,
  });
  final EmuCharacter character;
  final bool owned, selected;
  final int gemPrice;
  final String? moneyPrice;
  final VoidCallback onSelect, onGems;
  final VoidCallback? onMoney;

  Widget _btn(String text, VoidCallback? onTap, {bool gem = false, bool gold = false}) => GestureDetector(
    onTap: onTap,
    child: Container(
      height: 30,
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: gold ? _goldGrad : null,
        color: gold ? null : const Color(0x1AFFFFFF),
        border: gold ? null : Border.all(color: const Color(0x22FFFFFF)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (gem) ...[const Sprite('gem', size: 14, cells: 16, shadow: false), const SizedBox(width: 4)],
          Text(
            text,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: gold ? _ink : Colors.white),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final col = Color(character.pack.color);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(col, Colors.black, 0.62)!, Color.lerp(col, Colors.black, 0.86)!],
        ),
        border: Border.all(color: selected ? EmuColors.gold : col.withValues(alpha: 0.35), width: selected ? 2 : 1),
        boxShadow: selected ? const [BoxShadow(color: Color(0x55E6B53A), blurRadius: 16, spreadRadius: -4)] : null,
      ),
      child: Column(
        children: [
          Expanded(child: Center(child: CharacterAvatar(character, size: 64))),
          Text(character.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5)),
          Text(
            character.pack.name.toUpperCase(),
            style: TextStyle(
              fontSize: 9.5,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w800,
              color: Color.lerp(col, Colors.white, 0.45),
            ),
          ),
          if (owned)
            _btn(selected ? '✓ Seçili' : 'Seç', selected ? null : onSelect, gold: !selected)
          else ...[
            _btn('$gemPrice', onGems, gem: true, gold: true),
            // Para ile satış yalnızca ürün mağazada yüklendiyse görünür.
            if (moneyPrice != null) _btn(moneyPrice!, onMoney),
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.action,
    required this.onTap,
  });
  final Widget leading;
  final String title, subtitle;
  final Widget action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: _card,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: _cardEdge)),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5)),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0x8CFFFFFF), fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              action,
            ],
          ),
        ),
      ),
    ),
  );
}

/// Kendi ekseninde dönen, parıldayan elmas (premium his için).
class SpinningGem extends StatefulWidget {
  const SpinningGem({super.key, required this.size, this.delay = 0});
  final double size;
  final double delay; // kartlar aynı anda dönmesin
  @override
  State<SpinningGem> createState() => _SpinningGemState();
}

class _SpinningGemState extends State<SpinningGem> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))
    ..value = widget.delay
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gem = Sprite('gem', size: widget.size, cells: 16);
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final t = _c.value;
        final a = t * 2 * pi;
        final bob = sin(a) * widget.size * 0.06;
        // Yan döndüğünde parlama: elmasın üstünden ışık geçer.
        final glow = pow(max(0.0, cos(a)), 6).toDouble();
        return Transform.translate(
          offset: Offset(0, bob),
          child: SizedBox.square(
            dimension: widget.size,
            child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: -widget.size * 0.25,
                top: -widget.size * 0.25,
                width: widget.size * 1.5,
                height: widget.size * 1.5,
                child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [Color.fromRGBO(120, 170, 255, 0.28 + 0.25 * glow), const Color(0x00000000)],
                  ),
                ),
                ),
              ),
              Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.002)
                  ..rotateY(a),
                child: child,
              ),
              if (glow > 0.05)
                Positioned(
                  top: -widget.size * 0.1,
                  right: -widget.size * 0.05,
                  child: Opacity(
                    opacity: glow,
                    child: Sprite('star', size: widget.size * 0.4, cells: 16, shadow: false),
                  ),
                ),
            ],
          ),
          ),
        );
      },
      child: gem,
    );
  }
}


/// Üstte noktalardan halka: bir parıltı halkanın etrafında döner (premium his).
class _DotRing extends StatefulWidget {
  const _DotRing({required this.value, required this.label, required this.color});
  final int value;
  final String label;
  final Color color;
  @override
  State<_DotRing> createState() => _DotRingState();
}

class _DotRingState extends State<_DotRing> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 190,
    child: Stack(
      alignment: Alignment.center,
      children: [
        AnimatedBuilder(
          animation: _c,
          builder: (_, _) => CustomPaint(size: const Size(190, 190), painter: _DotRingPainter(_c.value, widget.color)),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(end: widget.value.toDouble()),
              duration: const Duration(milliseconds: 700),
              builder: (_, v, _) => Text(
                '${v.round()}',
                style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: Colors.white, height: 1),
              ),
            ),
            const SizedBox(height: 4),
            Text(widget.label, style: const TextStyle(fontSize: 12, color: Color(0x99FFFFFF), fontWeight: FontWeight.w700)),
          ],
        ),
      ],
    ),
  );
}

class _DotRingPainter extends CustomPainter {
  _DotRingPainter(this.t, this.color);
  final double t;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final head = t * 2 * pi;
    for (var ring = 0; ring < 3; ring++) {
      final r = size.width / 2 - 8 - ring * 9;
      final n = 64 - ring * 10;
      for (var i = 0; i < n; i++) {
        final a = i / n * 2 * pi;
        // Parıltının arkasında kalan noktalar daha parlak ve büyük.
        var d = (head - a) % (2 * pi);
        final lit = d < 1.6 ? pow(1 - d / 1.6, 2).toDouble() : 0.0;
        final p = c + Offset(cos(a - pi / 2), sin(a - pi / 2)) * r;
        final col = Color.lerp(const Color(0x33FFFFFF), color, lit)!;
        canvas.drawCircle(p, 1.3 + lit * 2.2, Paint()..color = col.withValues(alpha: 0.25 + 0.75 * max(lit, 0.15)));
      }
    }
  }

  @override
  bool shouldRepaint(_DotRingPainter o) => o.t != t || o.color != color;
}

String _fmtLeft(Duration d) {
  if (d.isNegative) return '0 sa';
  final days = d.inDays, h = d.inHours % 24, m = d.inMinutes % 60;
  if (days > 0) return '$days gün $h sa';
  return '$h sa $m dk';
}

/// Başlangıç paketi: ilk 48 saat, tek seferlik, geri sayımlı.
class _StarterOffer extends StatelessWidget {
  const _StarterOffer({required this.price, required this.left, this.onTap});
  final String price;
  final Duration left;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = characters.firstWhere((c) => c.id == 'simsek');
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(colors: [Color(0xFFFF8A00), Color(0xFFFF3D77)]),
          boxShadow: const [BoxShadow(color: Color(0x66FF5A3C), blurRadius: 24, offset: Offset(0, 8))],
        ),
        child: Row(
          children: [
            CharacterAvatar(c, size: 62),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('BAŞLANGIÇ PAKETİ', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 1.2, color: Colors.white)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                        child: const Text('TEK SEFER', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Color(0xFFFF3D77))),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${Wallet.offerGems} elmas · ${Wallet.offerTokens} jeton · ${c.name} karakteri',
                    maxLines: 2,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Sprite('hourglass', size: 13, cells: 16, shadow: false),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          'Bir kez · ${_fmtLeft(left)} kaldı',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
              child: Text(price, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: Color(0xFFFF3D77))),
            ),
          ],
        ),
      ),
    );
  }
}

/// Haftanın sınırlı karakteri: geri sayım, elmas ya da para ile alınır.
class _LimitedCard extends StatelessWidget {
  const _LimitedCard({required this.character, required this.left, required this.owned, this.moneyPrice, this.onGems, this.onMoney});
  final EmuCharacter character;
  final Duration left;
  final bool owned;
  final String? moneyPrice;
  final VoidCallback? onGems, onMoney;

  @override
  Widget build(BuildContext context) {
    final col = Color(character.body);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: col.withValues(alpha: 0.6)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [const Color(0xFF15131C), Color.lerp(const Color(0xFF15131C), col, 0.35)!],
        ),
        boxShadow: [BoxShadow(color: col.withValues(alpha: 0.25), blurRadius: 22, offset: const Offset(0, 8))],
      ),
      child: Row(
        children: [
          CharacterAvatar(character, size: 70),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('HAFTANIN KARAKTERİ', style: TextStyle(fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w900, color: col)),
                const SizedBox(height: 2),
                Text(character.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Sprite('flame', size: 13, cells: 16, shadow: false),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        owned ? 'Koleksiyonunda' : 'Son ${_fmtLeft(left)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (owned)
            const _Pill('Senin', owned: true)
          else
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(onTap: onGems, child: const _GemPrice(limitedGemPrice)),
                if (moneyPrice != null) ...[
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: onMoney,
                    child: Text(moneyPrice!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white70)),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}


/// Mağazada Sezon Kartı girişi: seviye, ilerleme, alınmamış ödül sayısı.
class _SeasonEntry extends StatelessWidget {
  const _SeasonEntry({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lv = Season.level();
    final xp = Season.xp();
    final n = Season.unclaimed;
    final inLv = lv >= Season.levels ? Season.xpPerLevel : xp % Season.xpPerLevel;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(colors: [Color(0xFF2A1B4F), Color(0xFF5B2A86), Color(0xFFB0486F)]),
          boxShadow: const [BoxShadow(color: Color(0x558B5CF6), blurRadius: 22, offset: Offset(0, 8))],
        ),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x33FFFFFF), border: Border.all(color: Colors.white54)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('SV', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1, color: Colors.white70)),
                  Text('$lv', style: const TextStyle(fontSize: 20, height: 1, fontWeight: FontWeight.w900, color: Colors.white)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    Season.hasPass ? 'SEZON KARTI · AKTİF' : 'SEZON KARTI',
                    style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.4, fontSize: 12, color: Color(0xFFFFD36B)),
                  ),
                  const SizedBox(height: 2),
                  Text(Season.name(), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.white)),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: inLv / Season.xpPerLevel,
                      minHeight: 6,
                      backgroundColor: const Color(0x33FFFFFF),
                      valueColor: const AlwaysStoppedAnimation(Color(0xFFFFD36B)),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    lv >= Season.levels ? 'En üst seviye!' : '$inLv / ${Season.xpPerLevel} XP · sonraki seviyeye',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white70),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (n > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(color: const Color(0xFFFF3D77), borderRadius: BorderRadius.circular(12)),
                child: Text('$n ödül', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Colors.white)),
              )
            else
              Sprite('play', size: 20, cells: 16, shadow: false),
          ],
        ),
      ),
    );
  }
}


/// Gol efekti satırı: canlı önizleme, fiyat ya da seçili işareti.
class _FxRow extends StatefulWidget {
  const _FxRow({required this.fx, required this.owned, required this.selected, required this.onTap});
  final GoalFx fx;
  final bool owned, selected;
  final VoidCallback onTap;
  @override
  State<_FxRow> createState() => _FxRowState();
}

class _FxRowState extends State<_FxRow> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fx = widget.fx;
    final accent = fx.colors.first;
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: widget.selected ? accent : const Color(0x22FFFFFF), width: widget.selected ? 2 : 1),
          boxShadow: [
            BoxShadow(color: accent.withValues(alpha: widget.selected ? 0.45 : 0.12), blurRadius: widget.selected ? 26 : 14, offset: const Offset(0, 8)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(23),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Arka plan: koyu stadyum gecesi, alttan efekt rengi
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [const Color(0xFF0E0D14), Color.lerp(const Color(0xFF0E0D14), accent, 0.28)!],
                  ),
                ),
              ),
              AnimatedBuilder(
                animation: _c,
                builder: (_, _) => CustomPaint(size: Size.infinite, painter: GoalFxPainter(fx, _c.value)),
              ),
              // Alt cam şerit: ad ve fiyat
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                      color: const Color(0x66000000),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(fx.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Colors.white)),
                                Text(
                                  widget.selected ? 'Kullanılıyor' : (widget.owned ? 'Senin' : 'Gol efekti'),
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: widget.selected ? accent : Colors.white60),
                                ),
                              ],
                            ),
                          ),
                          if (widget.selected)
                            Sprite('check', size: 22, cells: 16, shadow: false)
                          else if (widget.owned)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(20)),
                              child: const Text('Seç', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Colors.white)),
                            )
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Sprite('gem', size: 13, cells: 16, shadow: false),
                                  const SizedBox(width: 4),
                                  Text('${fx.price}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.black)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (!widget.owned)
                const Positioned(
                  top: 10,
                  right: 10,
                  child: Sprite('lock', size: 16, cells: 16, shadow: false),
                ),
            ],
          ),
        ),
      ),
    );
  }
}


/// Haftalık Kupa girişi.
class _CupEntry extends StatelessWidget {
  const _CupEntry({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final free = WeeklyCup.proFreeAvailable;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(colors: [Color(0xFF0F3D2E), Color(0xFF14724F), Color(0xFF1FA36A)]),
          boxShadow: const [BoxShadow(color: Color(0x5522C27A), blurRadius: 22, offset: Offset(0, 8))],
        ),
        child: Row(
          children: [
            const Sprite('trophy', size: 50, cells: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('HAFTALIK KUPA', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.4, fontSize: 12, color: Color(0xFFB9F5D8))),
                  const SizedBox(height: 2),
                  Text('Şampiyona ${WeeklyCup.championGems} elmas', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.white)),
                  const SizedBox(height: 2),
                  Text(
                    WeeklyCup.wins > 0 ? '${WeeklyCup.wins} kez şampiyon oldun' : '4 takım · yarı final ve final',
                    style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
              child: free
                  ? const Text('Ücretsiz', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Color(0xFF14724F)))
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Sprite('gem', size: 14, cells: 16, shadow: false),
                        const SizedBox(width: 4),
                        Text('${WeeklyCup.entryGems}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: Colors.black)),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}


/// Top görünümü kartı: dönen top önizlemesi.
class _BallCard extends StatefulWidget {
  const _BallCard({required this.skin, required this.owned, required this.selected, required this.onTap});
  final BallSkin skin;
  final bool owned, selected;
  final VoidCallback onTap;
  @override
  State<_BallCard> createState() => _BallCardState();
}

class _BallCardState extends State<_BallCard> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.skin;
    final accent = s.glow ?? s.dark;
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [const Color(0xFF15131C), Color.lerp(const Color(0xFF15131C), accent, 0.25)!],
          ),
          border: Border.all(color: widget.selected ? accent : const Color(0x22FFFFFF), width: widget.selected ? 2 : 1),
          boxShadow: widget.selected ? [BoxShadow(color: accent.withValues(alpha: 0.4), blurRadius: 18)] : null,
        ),
        child: Column(
          children: [
            Expanded(
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, _) => CustomPaint(
                  size: Size.infinite,
                  painter: _BallPreview(s, _c.value * 2 * pi),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.white)),
            const SizedBox(height: 4),
            if (widget.selected)
              Sprite('check', size: 20, cells: 16, shadow: false)
            else if (widget.owned)
              const Text('Seç', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Colors.white70))
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Sprite('gem', size: 12, cells: 16, shadow: false),
                  const SizedBox(width: 3),
                  Text('${s.price}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.white)),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _BallPreview extends CustomPainter {
  _BallPreview(this.skin, this.spin);
  final BallSkin skin;
  final double spin;
  @override
  void paint(Canvas canvas, Size size) {
    final r = min(size.width, size.height) * 0.3;
    final bounce = (sin(spin * 2).abs()) * size.height * 0.12;
    final c = Offset(size.width / 2, size.height * 0.62 - bounce);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(size.width / 2, size.height * 0.62 + r * 0.95), width: r * 1.6, height: r * 0.4),
      Paint()..color = const Color(0x55000000),
    );
    paintBallSkin(canvas, c, r, spin, skin);
  }

  @override
  bool shouldRepaint(_BallPreview o) => o.spin != spin;
}


/// Kozmetik kartı (çerçeve gibi): önizleme, ad, fiyat ya da seçili.
class _StyleCard extends StatelessWidget {
  const _StyleCard({required this.selected, required this.owned, required this.price, required this.name, required this.accent, required this.preview, required this.onTap, this.kind = 'Çerçeve'});
  final String kind;
  final bool selected, owned;
  final int price;
  final String name;
  final Color accent;
  final Widget preview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: selected ? accent : const Color(0x22FFFFFF), width: selected ? 2 : 1),
        boxShadow: [BoxShadow(color: accent.withValues(alpha: selected ? 0.45 : 0.12), blurRadius: selected ? 26 : 14, offset: const Offset(0, 8))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.25),
                  radius: 0.9,
                  colors: [Color.lerp(const Color(0xFF0E0D14), accent, 0.35)!, const Color(0xFF0E0D14)],
                ),
              ),
            ),
            Align(alignment: const Alignment(0, -0.35), child: preview),
            Positioned(left: 0, right: 0, bottom: 0, child: _GlassStrip(title: name, sub: selected ? 'Kullanılıyor' : (owned ? 'Senin' : kind), accent: accent, selected: selected, owned: owned, price: price)),
            if (!owned) const Positioned(top: 10, right: 10, child: Sprite('lock', size: 18, cells: 16, shadow: false)),
          ],
        ),
      ),
    ),
  );
}

/// Kartların altındaki buzlu cam şerit: ad, durum ve fiyat/seç/seçili.
class _GlassStrip extends StatelessWidget {
  const _GlassStrip({required this.title, required this.sub, required this.accent, required this.selected, required this.owned, required this.price});
  final String title, sub;
  final Color accent;
  final bool selected, owned;
  final int price;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        color: const Color(0x66000000),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Colors.white)),
                  Text(sub, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: selected ? accent : Colors.white60)),
                ],
              ),
            ),
            _PriceTag(selected: selected, owned: owned, price: price),
          ],
        ),
      ),
    ),
  );
}

/// Fiyat etiketi: seçiliyse onay, alınmışsa "Seç", değilse elmas fiyatı.
class _PriceTag extends StatelessWidget {
  const _PriceTag({required this.selected, required this.owned, required this.price});
  final bool selected, owned;
  final int price;

  @override
  Widget build(BuildContext context) {
    if (selected) return const Sprite('check', size: 22, cells: 16, shadow: false);
    if (owned) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(20)),
        child: const Text('Seç', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Colors.white)),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Sprite('gem', size: 13, cells: 16, shadow: false),
          const SizedBox(width: 4),
          Text('$price', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.black)),
        ],
      ),
    );
  }
}

/// Unvan: metalik degrade rozet, üstünden geçen parıltı.
class _TitleChip extends StatefulWidget {
  const _TitleChip({required this.title, required this.owned, required this.selected, required this.onTap});
  final ProfileTitle title;
  final bool owned, selected;
  final VoidCallback onTap;
  @override
  State<_TitleChip> createState() => _TitleChipState();
}

class _TitleChipState extends State<_TitleChip> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.title;
    final col = t.color;
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        margin: const EdgeInsets.only(bottom: 10),
        height: 62,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: widget.selected ? col : col.withValues(alpha: 0.35), width: widget.selected ? 2 : 1),
          boxShadow: [BoxShadow(color: col.withValues(alpha: widget.selected ? 0.4 : 0.1), blurRadius: widget.selected ? 22 : 10, offset: const Offset(0, 6))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: LinearGradient(colors: [const Color(0xFF111017), Color.lerp(const Color(0xFF111017), col, 0.28)!])),
                ),
              ),
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (_, _) => FractionallySizedBox(
                    alignment: Alignment(-1.6 + _c.value * 3.2, 0),
                    widthFactor: 0.25,
                    child: Transform(
                      transform: Matrix4.skewX(-0.4),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: 0.12), Colors.white.withValues(alpha: 0)]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      const Sprite('medal', size: 26, cells: 16, shadow: false),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(t.name.toUpperCase(), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 1.6, color: col)),
                      ),
                      _PriceTag(selected: widget.selected, owned: widget.owned, price: t.price),
                    ],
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


class _ShirtPreview extends CustomPainter {
  _ShirtPreview(this.kit);
  final Kit kit;
  @override
  void paint(Canvas canvas, Size size) => kit.paintShirt(canvas, Offset.zero & size, numberText: '10');
  @override
  bool shouldRepaint(_ShirtPreview o) => o.kit != kit;
}


/// Hediye et: arkadaşa elmas kodu satın al, ya da sana gelen kodu kullan.
class _GiftPanel extends StatelessWidget {
  const _GiftPanel({required this.store, required this.onBuy});
  final Store store;
  final void Function(String id) onBuy;

  Future<void> _redeem(BuildContext context) async {
    final ctl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF15141A),
        title: const Row(children: [
          Sprite('chest', size: 26, cells: 16, shadow: false),
          SizedBox(width: 10),
          Text('Hediye kodu', style: TextStyle(fontWeight: FontWeight.w900)),
        ]),
        content: TextField(
          controller: ctl,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3, fontSize: 20),
          decoration: const InputDecoration(hintText: 'ABCD-2345'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, ctl.text), child: const Text('Kullan')),
        ],
      ),
    );
    if (code == null || code.trim().isEmpty || !context.mounted) return;
    final err = await Gifts.instance.redeem(code);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? 'Hediye elmasların hesabına eklendi!')));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Gifts.instance,
    builder: (context, _) {
      final codes = Gifts.instance.myCodes;
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3A1450), Color(0xFF15141A)]),
          border: Border.all(color: const Color(0x55E040FB)),
          boxShadow: const [BoxShadow(color: Color(0x33E040FB), blurRadius: 24, offset: Offset(0, 10))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(children: [
              Sprite('chest', size: 34, cells: 16, shadow: false),
              SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('HEDİYE ET', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, color: Color(0xFFFF8BF0))),
                  SizedBox(height: 2),
                  Text('Arkadaşına elmas kodu al, kodu ona gönder.',
                      style: TextStyle(fontSize: 12, color: Colors.white60, fontWeight: FontWeight.w600)),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              for (final e in Gifts.bundles.entries) ...[
                Expanded(
                  child: GestureDetector(
                    onTap: store.busy ? null : () => onBuy(e.key),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        color: const Color(0x1AFFFFFF),
                        border: Border.all(color: const Color(0x33FFFFFF)),
                      ),
                      child: Column(children: [
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          const Sprite('gem', size: 20, cells: 16, shadow: false),
                          const SizedBox(width: 5),
                          Text('${e.value}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20)),
                        ]),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: const Color(0xFFFF8BF0)),
                          child: Text(store.displayPrice(e.key),
                              style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF15110A))),
                        ),
                      ]),
                    ),
                  ),
                ),
                if (e.key != Gifts.bundles.keys.last) const SizedBox(width: 10),
              ],
            ]),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0x66FF8BF0)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () => _redeem(context),
                child: const Text('Hediye kodu kullan', style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
              ),
            ),
            if (codes.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text('ALDIĞIN KODLAR', style: TextStyle(fontSize: 11, letterSpacing: 2, fontWeight: FontWeight.w900, color: Colors.white54)),
              for (final c in codes)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(children: [
                    Expanded(
                      child: SelectableText(Gifts.pretty(c.$1),
                          style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3, fontSize: 16)),
                    ),
                    const Sprite('gem', size: 14, cells: 16, shadow: false),
                    const SizedBox(width: 3),
                    Text('${c.$2}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    IconButton(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: Gifts.pretty(c.$1)));
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kod kopyalandı, arkadaşına gönder.')));
                      },
                      icon: const Sprite('gallery', size: 20, cells: 16, shadow: false),
                    ),
                  ]),
                ),
            ],
          ],
        ),
      );
    },
  );
}


/// Öne Çıkan sayfasının başlığı: vitrin adı ve günlük yenilenmeye kalan süre.
class _ShowcaseHeader extends StatelessWidget {
  const _ShowcaseHeader();

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final left = DateTime(now.year, now.month, now.day + 1).difference(now);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2B2210), Color(0xFF17140C)],
        ),
        border: Border.all(color: EmuColors.gold.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          const Sprite('star', size: 34, shadow: false),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GÜNÜN VİTRİNİ',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: 2, color: EmuColors.gold),
                ),
                SizedBox(height: 2),
                Text(
                  'Seçilmiş teklifler, etkinlikler ve paketler',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xAAFFFFFF)),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                const Text('YENİLENİR', style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w900, letterSpacing: 1, color: Color(0x99FFFFFF))),
                Text(
                  '${left.inHours} sa ${left.inMinutes % 60} dk',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Öne Çıkan'da elmas paketlerinin kısa önizlemesi; dokununca Elmas sekmesine geçer.
class _QuickGems extends StatelessWidget {
  const _QuickGems({required this.packs, required this.onTap});
  final List<(int, String)> packs;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < packs.length; i++) ...[
        if (i > 0) const SizedBox(width: 10),
        Expanded(
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF1D2B52), Color(0xFF121A33)],
                ),
                border: Border.all(color: const Color(0x557FD8FF)),
              ),
              child: Column(
                children: [
                  SpinningGem(size: 26 + i * 4.0),
                  const SizedBox(height: 6),
                  Text('${packs[i].$1}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white)),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      packs[i].$2,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF9FD8FF)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ],
  );
}
