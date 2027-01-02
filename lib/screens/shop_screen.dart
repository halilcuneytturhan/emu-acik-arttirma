import '../widgets/reward_burst.dart';
import '../widgets/ad_offer.dart';
import '../widgets/pixel_dialog.dart';
import '../l10n/lang.dart';
import 'dart:ui' show ImageFilter;
import 'dart:math';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import '../widgets/slow_loop.dart';
import 'package:flutter/services.dart';

import '../app/config.dart';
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
import '../core/store.dart';
import '../onboarding/coach.dart';
import '../core/wallet.dart';
import '../core/outfit.dart';
import 'character_creator_screen.dart';
import '../core/catalog.dart';
import '../core/emu_moves.dart';
import '../widgets/character_avatar.dart';
import '../widgets/cheer_avatar.dart';
import '../widgets/sprites.dart';
import '../widgets/shop_showcase.dart';
import '../widgets/turntable.dart';
import 'pro_screen.dart';
import 'profile_screen.dart';
import 'season_screen.dart';
import '../widgets/game_tutorial.dart' show PixelPanelPainter;
import '../widgets/pixel_text.dart';
import '../widgets/toast.dart';

void _snack(BuildContext context, String t) => ScaffoldMessenger.of(context).showSnackBar(emuSnack(t));

/// Karakter alınınca/seçilince profile geçilir: karakter orada seçili görünür.
Future<void> _openProfile(BuildContext context, String message) async {
  final nav = Navigator.of(context);
  final catalog = await Catalog.load();
  if (!nav.mounted) return;
  await nav.push(MaterialPageRoute<void>(builder: (_) => ProfileScreen(catalog: catalog)));
  if (context.mounted) _snack(context, message);
}

Future<void> showShop(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ShopScreen()));


/// Mağaza: elmas paketleri, jeton, karakterler (tek tek elmasla ya da düşük
/// ücretle), setler ve Pro.
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  final _ringKey = GlobalKey();
  final _carouselKey = GlobalKey();
  final _showcaseKey = GlobalKey();
  final _rowsKey = GlobalKey();
  final _store = Store.instance;
  // Pro üç kartın ortasında açılır.
  int _tab = 1;
  final _pages = PageController(viewportFraction: 0.72, initialPage: 1);


  /// Kartlar: ad, simge, içerdiği bölümler (aşağıdaki part() numaraları), iki renk.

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
      builder: (c) => PixelAlertDialog(
        backgroundColor: const Color(0xFF15131C),
        title: Text(L('HAFTALIK KUPA'), style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, color: EmuColors.gold)),
        content: Text(
          '4 takımlı eleme. Efsane futbolculardan kurulan takımınla yarı final ve final oyna.\n\n'
          'Şampiyon: ${WeeklyCup.championGems} elmas\nFinalist: ${WeeklyCup.finalistGems} elmas\n\n'
          'Giriş: ${free ? L('Pro ile bu hafta ücretsiz') : '${WeeklyCup.entryGems} elmas'}',
          style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, height: 1.4),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(L('Vazgeç'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: EmuColors.gold, foregroundColor: Colors.black),
            onPressed: () => Navigator.pop(c, true),
            child: Text(L('Katıl'), style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (!WeeklyCup.enter()) {
      await showGemShort(context, WeeklyCup.entryGems);
      return;
    }
    final name = playerDisplayName();
    final teams = await WeeklyCup.teams(name.isEmpty ? L('Takımın') : name);
    if (!mounted) return;
    await showTournament(
      context,
      teams: teams,
      human: 0,
      secondChance: true,
      onFinished: (place) {
        final g = WeeklyCup.reward(place);
        if (g > 0 && mounted) _snack(context, place == 0 ? Lf('Şampiyonsun! +{0} elmas', {'0': g}) : Lf('Finalist! +{0} elmas', {'0': g}));
      },
    );
  }

  void _buy(String id) {
    if (_store.price(id) == null) {
      _snack(context, L('Mağazaya şu an bağlanılamadı. Biraz sonra tekrar dene.'));
      return;
    }
    _store.buy(id);
  }


  // Videodaki kart renkleri: koyu üst, altta parlayan renk.
  static const _orange = [Color(0xFFE2541B), Color(0xFFFFE34D)];
  static const _violet = [Color(0xFF5B2EE8), Color(0xFFA58BFF)];
  static const _magenta = [Color(0xFFB0189E), Color(0xFFFF6EE7)];
  static const _blue = [Color(0xFF1F3BE0), Color(0xFF63C6FF)];
  static const _red = [Color(0xFFD9262B), Color(0xFFFF9A3D)];
  static const _green = [Color(0xFF0E8F5B), Color(0xFF7CF2B4)];
  static const _gold = [Color(0xFFB5781A), Color(0xFFFFD86A)];
  static const _cyan = [Color(0xFF0B7FA6), Color(0xFF7EEBFF)];

  /// Giyim parçasının satırı: dokununca kartta önizlenir, oradan alınır, giyilir ya da çıkarılır.
  _ShopRow _outfitRow(BuildContext context, Wallet w, OutfitItem it, Color accent) {
    final slot = it.slot;
    return _ShopRow(
      L(it.trName),
      subtitle: Wardrobe.instance.owns(it) ? null : (DailyDeal.isDeal(it) ? Lf('Günün fırsatı · %{0} indirim', {'0': DailyDeal.percent}) : (it.isNew ? L('YENİ') : null)),
      leading: CharacterAvatar(characterById(w.selected) ?? characters.first, size: 40, animate: false, aura: false, outfit: Outfit({slot: it})),
      right: Outfit.mine[slot]?.id == it.id
          ? L('Giyili')
          : (Wardrobe.instance.owns(it) ? L('Senin') : (it.price == 0 ? L('Ücretsiz') : Lf('{0} elmas', {'0': Wardrobe.instance.priceOf(it)}))),
      done: Wardrobe.instance.owns(it),
      preview: _Preview(
        price: Wardrobe.instance.priceOf(it),
        owned: Wardrobe.instance.owns(it),
        active: Outfit.mine[slot]?.id == it.id,
        useLabel: L('Giy'),
        offLabel: L('Çıkar'),
        // Parça, üstündeki kombinle birlikte karakterinde görünür.
        art: (_) => _OutfitPreview(characterById(w.selected) ?? characters.first, it, accent),
        onBuy: () {
          final ok = Wardrobe.instance.buy(it);
          if (ok) _snack(context, Lf('{0} artık senin!', {'0': L(it.trName)}));
          return ok;
        },
        onUse: () => Wardrobe.instance.wear(it),
        onOff: () => Wardrobe.instance.takeOff(slot),
      ),
    );
  }

  List<_ShopCard> _cards(BuildContext context, Wallet w) {
    final sellable = characters.where((c) => c.pack != packStarter).toList();
    final bundles = Store.gemBundles.entries.toList();
    final lim = limitedThisWeek();
    final left = limitedTimeLeft();
    String gem(int n) => Lf('{0} elmas', {'0': n});
    return [
      _ShopCard(
        icon: 'crown',
        label: L('EMU Pro'),
        big: w.pro ? L('Aktif') : L('Pro'),
        unit: '',
        sub: w.pro ? L('Üyeliğin açık') : Lf('Yıllık {0} · en avantajlı', {'0': _store.displayPrice(Store.proYearly)}),
        glow: _gold,
        rows: [
          if (!w.pro) ...[
            _ShopRow(L('Yıllık'), right: _store.displayPrice(Store.proYearly), rightSub: L('En avantajlı'), onTap: () => showPro(context)),
            _ShopRow(L('Aylık'), right: _store.displayPrice(Store.proMonthly), rightSub: L('her ay'), onTap: () => showPro(context)),
            _ShopRow(L('Haftalık'), right: _store.displayPrice(Store.proWeekly), rightSub: L('her hafta'), onTap: () => showPro(context)),
          ],
          _ShopRow(L('Sınırsız jeton'), right: L('Her maç')),
          _ShopRow(L('Günde 2 çark'), right: '2×'),
          _ShopRow(L('Efsane seti'), right: L('Dahil')),
          _ShopRow(L('Özel forma'), right: L('Dahil')),
          _ShopRow(L('Reklamsız'), right: L('Dahil')),
        ],
        action: w.pro ? null : L('İncele'),
        onAction: () => showPro(context),
      ),
      for (var i = 0; i < bundles.length; i++)
        _ShopCard(
          icon: 'gem',
          label: i == 1 ? L('En popüler') : (i == 2 ? L('En avantajlı') : L('Elmas')),
          big: '${bundles[i].value}',
          unit: '◆',
          sub: _store.displayPrice(bundles[i].key),
          glow: [_blue, _violet, _magenta][i],
          rows: [
            _ShopRow(Lf('{0} elmas', {'0': bundles[i].value}), right: _store.displayPrice(bundles[i].key)),
            if (i > 0 && _bonus(bundles, i) != null) _ShopRow(L('Bonus'), right: _bonus(bundles, i)!, rightSub: L('küçük pakete göre')),
            _ShopRow(L('Karakter'), right: '${(bundles[i].value / 30).floor()} adet', rightSub: L('30 elmastan başlar')),
            _ShopRow(L('Jeton'), right: Lf('{0} maç', {'0': bundles[i].value ~/ Wallet.gemsPerToken}), rightSub: Lf('{0} elmas = 1 jeton', {'0': Wallet.gemsPerToken})),
          ],
          action: Lf('Satın al · {0}', {'0': _store.displayPrice(bundles[i].key)}),
          onAction: _store.busy ? null : () => _buy(bundles[i].key),
        ),
      if (w.offerVisible)
        _ShopCard(
          icon: 'chest',
          label: L('Başlangıç paketi'),
          big: '200',
          unit: '◆',
          sub: _store.displayPrice(Store.starterOfferId),
          glow: _orange,
          rows: [
            _ShopRow(L('200 elmas'), right: L('Dahil')),
            _ShopRow(L('10 jeton'), right: L('Dahil')),
            _ShopRow(L('Şimşek karakteri'), right: L('Dahil')),
            _ShopRow(L('Kalan süre'), right: _fmtLeft(w.offerLeft), rightSub: L('tek seferlik')),
          ],
          action: Lf('Satın al · {0}', {'0': _store.displayPrice(Store.starterOfferId)}),
          onAction: _store.busy ? null : () => _buy(Store.starterOfferId),
        ),
      _ShopCard(
        icon: 'star',
        label: L('Haftanın karakteri'),
        big: lim.name,
        unit: '',
        sub: 'Son ${_fmtLeft(left)}',
        glow: _red,
        rows: [
          _ShopRow(lim.name, leading: CharacterAvatar(lim, size: 34, animate: false, aura: false), right: w.owns(lim.id) ? L('Senin') : gem(limitedGemPrice), done: w.owns(lim.id),
            preview: _Preview(
              price: limitedGemPrice,
              owned: w.owns(lim.id),
              active: w.selected == lim.id,
              art: (_) => Turntable(subject: TurnSubject.character(lim, const Outfit()), accent: _red[1]),
              onBuy: () {
                if (!w.buyLimited()) return false;
                w.selected = lim.id;
                _snack(context, Lf('{0} artık senin!', {'0': lim.name}));
                return true;
              },
              onUse: () => w.selected = lim.id,
            ),
          ),
          _ShopRow(L('Kalan süre'), right: _fmtLeft(left)),
        ],
        openFirst: true,
      ),
      _ShopCard(
        icon: 'smile',
        label: L('Karakterler'),
        big: '${sellable.where((c) => w.owns(c.id)).length}',
        unit: '/${sellable.length}',
        sub: L('karakter senin'),
        glow: _violet,
        rows: [
          for (final c in sellable)
            _ShopRow(
              c.name,
              subtitle: c.pack == packLimited
                  ? (c.id == lim.id ? L('Sınırlı · bu hafta indirimde') : L('Sınırlı · nadir'))
                  : c.pack == packOffer
                      ? L('Başlangıç paketi · nadir')
                      : Lf('{p} seti', {'p': c.pack.title}),
              leading: CharacterAvatar(c, size: 34, animate: false, aura: false),
              right: w.selected == c.id
                  ? L('Seçili')
                  : w.owns(c.id)
                      ? L('Senin')
                      : (c.pack.pro ? L('Pro') : gem(Wallet.shopGemPrice(c))),
              done: w.owns(c.id),
              onTap: () {
                if (w.owns(c.id)) {
                  w.selected = c.id;
                  _openProfile(context, Lf('{0} seçildi.', {'0': c.name}));
                } else if (c.pack.pro) {
                  showPackSheet(context, c.pack);
                } else if (w.buyWithGems(c)) {
                  w.selected = c.id;
                  _openProfile(context, Lf('{0} artık senin! Maçta onunla çıkacaksın.', {'0': c.name}));
                } else {
                  showGemShort(context, Wallet.shopGemPrice(c));
                }
              },
            ),
          for (final p in packs.where((p) => p.price > 0 || p.pro))
            _ShopRow(Lf('{p} seti', {'p': p.title}), subtitle: p.tagline, right: w.ownsPack(p) ? L('Senin') : (p.pro ? L('Pro') : gem(p.price)), done: w.ownsPack(p), onTap: () => showPackSheet(context, p)),
        ],
      ),
      _ShopCard(
        icon: 'bolt',
        label: L('Gol efektleri'),
        big: '${goalEffects.where((f) => GoalFxStore.owns(f.id)).length}',
        unit: '/${goalEffects.length}',
        sub: L('efekt senin'),
        glow: _magenta,
        rows: [
          for (final fx in goalEffects)
            _ShopRow(
              L(fx.name),
              right: GoalFxStore.selected.id == fx.id ? L('Seçili') : (GoalFxStore.owns(fx.id) ? L('Senin') : gem(fx.price)),
              done: GoalFxStore.owns(fx.id),
              preview: _Preview(
                price: fx.price,
                owned: GoalFxStore.owns(fx.id),
                active: GoalFxStore.selected.id == fx.id,
                moving: true,
                art: (t) => CustomPaint(size: Size.infinite, painter: GoalFxPainter(fx, t)),
                onBuy: () {
                  final ok = GoalFxStore.buy(fx);
                  if (ok) _snack(context, Lf('{0} efekti artık senin!', {'0': L(fx.name)}));
                  return ok;
                },
                onUse: () => GoalFxStore.select(fx.id),
              ),
            ),
        ],
      ),
      _ShopCard(
        icon: 'pencil',
        label: L('Karakterini yap'),
        big: '',
        unit: '',
        sub: L('Renk, kulak ve göz seç'),
        glow: _green,
        rows: const [],
      ),
      for (final (slot, icon, label, glow) in [
        (OutfitSlot.hat, 'crown', L('Şapkalar'), _cyan),
        (OutfitSlot.glasses, 'eye', L('Gözlükler'), _magenta),
        (OutfitSlot.neck, 'medal', L('Kolyeler'), _gold),
        (OutfitSlot.watch, 'clock', L('Saatler'), _violet),
        (OutfitSlot.shoes, 'c_shoe', L('Ayakkabılar'), _orange),
      ])
        _ShopCard(
          icon: icon,
          label: label,
          big: '${outfitItems.where((i) => i.slot == slot && Wardrobe.instance.owns(i)).length}',
          unit: '/${outfitItems.where((i) => i.slot == slot).length}',
          sub: L('parça senin'),
          glow: glow,
          rows: [
            for (final it in outfitShelf(slot))
              _outfitRow(context, w, it, glow[1]),
          ],
        ),
      _ShopCard(
        icon: 'ball',
        label: L('Toplar'),
        big: '${ballSkins.where((b) => BallSkinStore.owns(b.id)).length}',
        unit: '/${ballSkins.length}',
        sub: L('top senin'),
        glow: _green,
        rows: [
          for (final b in ballSkins)
            _ShopRow(
              L(b.name),
              leading: SizedBox.square(dimension: 34, child: CustomPaint(painter: _BallPreview(b, 0.6))),
              right: BallSkinStore.selected.id == b.id ? L('Seçili') : (BallSkinStore.owns(b.id) ? L('Senin') : gem(b.price)),
              done: BallSkinStore.owns(b.id),
              preview: _Preview(
                price: b.price,
                owned: BallSkinStore.owns(b.id),
                active: BallSkinStore.selected.id == b.id,
                art: (_) => Turntable(
                  accent: _green[1],
                  subject: TurnSubject(id: b, line: Color.lerp(b.dark, Colors.black, 0.5)!, paint: (canvas, _) => paintBallSkin(canvas, const Offset(200, 212), 140, 0, b)),
                ),
                onBuy: () {
                  final ok = BallSkinStore.buy(b);
                  if (ok) _snack(context, Lf('{0} topu artık senin!', {'0': L(b.name)}));
                  return ok;
                },
                onUse: () => BallSkinStore.select(b.id),
              ),
            ),
        ],
      ),
      _ShopCard(
        icon: 'person',
        label: L('Formalar'),
        big: '${KitSetStore.owned.length}',
        unit: '/${kitSets.length}',
        sub: L('forma senin'),
        glow: _red,
        rows: [
          for (final k in kitSets)
            _ShopRow(
              L(k.name),
              leading: SizedBox.square(dimension: 34, child: CustomPaint(painter: _ShirtPreview(k.kit))),
              right: KitSetStore.selected?.id == k.id ? L('Seçili') : (KitSetStore.owned.contains(k.id) ? L('Senin') : gem(k.price)),
              done: KitSetStore.owned.contains(k.id),
              preview: _Preview(
                price: k.price,
                owned: KitSetStore.owned.contains(k.id),
                active: KitSetStore.selected?.id == k.id,
                art: (_) => Turntable(
                  accent: _red[1],
                  subject: TurnSubject(
                    id: k,
                    depth: 0.5,
                    paint: (canvas, layer) {
                      // Sırtta da numara düz okunsun diye ayna çizim.
                      if (layer == CharLayer.back) {
                        canvas.translate(400, 0);
                        canvas.scale(-1, 1);
                      }
                      k.kit.paintShirt(canvas, const Rect.fromLTWH(50, 40, 300, 310), numberText: '10');
                    },
                  ),
                ),
                onBuy: () {
                  final ok = KitSetStore.buy(k);
                  if (ok) _snack(context, Lf('{0} forması artık senin! Maçta bununla çıkacaksın.', {'0': L(k.name)}));
                  return ok;
                },
                onUse: () => KitSetStore.select(k.id),
                onOff: () => KitSetStore.select(null),
              ),
            ),
        ],
      ),
      _ShopCard(
        icon: 'medal',
        label: L('Profil'),
        big: '${ProfileStyle.ownedFrames.length + ProfileStyle.ownedTitles.length}',
        unit: '',
        sub: L('çerçeve ve unvan'),
        glow: _cyan,
        rows: [
          for (final f in profileFrames.where((f) => f.pack != null))
            _ShopRow(
              Lf('{0} çerçeve', {'0': L(f.name)}),
              subtitle: Lf('{p} setini tamamlayana ödül', {'p': f.pack!.title}),
              right: ProfileStyle.frame.id == f.id
                  ? L('Seçili')
                  : (ProfileStyle.ownedFrames.contains(f.id) ? L('Seç') : '${characters.where((c) => c.pack == f.pack && w.owns(c.id)).length}/${characters.where((c) => c.pack == f.pack).length}'),
              done: ProfileStyle.ownedFrames.contains(f.id),
              onTap: () {
                if (ProfileStyle.ownedFrames.contains(f.id)) {
                  ProfileStyle.selectFrame(f.id);
                } else {
                  showPackSheet(context, f.pack!);
                }
              },
            ),
          for (final f in profileFrames.where((f) => f.pack == null))
            _ShopRow(
              Lf('{0} çerçeve', {'0': L(f.name)}),
              right: ProfileStyle.frame.id == f.id ? L('Seçili') : (ProfileStyle.ownedFrames.contains(f.id) ? L('Senin') : gem(f.price)),
              done: ProfileStyle.ownedFrames.contains(f.id),
              preview: _Preview(
                price: f.price,
                owned: ProfileStyle.ownedFrames.contains(f.id),
                active: ProfileStyle.frame.id == f.id,
                art: (_) => FramedAvatar(frame: f, size: 160, child: CharacterAvatar(characterById(w.selected) ?? characters.first, size: 130, outfit: Outfit.mine)),
                onBuy: () {
                  final ok = ProfileStyle.buyFrame(f);
                  if (ok) _snack(context, Lf('{0} çerçevesi artık senin!', {'0': L(f.name)}));
                  return ok;
                },
                onUse: () => ProfileStyle.selectFrame(f.id),
              ),
            ),
          for (final t in profileTitles.where((t) => t.id != 'none'))
            _ShopRow(
              Lf('"{0}" unvanı', {'0': t.name}),
              right: ProfileStyle.title.id == t.id ? L('Seçili') : (ProfileStyle.ownedTitles.contains(t.id) ? L('Senin') : gem(t.price)),
              done: ProfileStyle.ownedTitles.contains(t.id),
              preview: _Preview(
                price: t.price,
                owned: ProfileStyle.ownedTitles.contains(t.id),
                active: ProfileStyle.title.id == t.id,
                art: (_) => _TitlePreview(characterById(w.selected) ?? characters.first, t),
                onBuy: () {
                  final ok = ProfileStyle.buyTitle(t);
                  if (ok) _snack(context, Lf('"{0}" unvanı artık senin!', {'0': t.name}));
                  return ok;
                },
                onUse: () => ProfileStyle.selectTitle(t.id),
              ),
            ),
        ],
      ),
      _ShopCard(
        icon: 'trophy',
        label: L('Etkinlikler'),
        big: '2',
        unit: '',
        sub: L('sezon ve kupa'),
        glow: _orange,
        rows: [
          _ShopRow(L('Sezon kartı'), subtitle: L('Oyna, ilerle, ödül kazan'), right: L('Aç'), onTap: () async {
            await showSeason(context);
            if (mounted) setState(() {});
          }),
          _ShopRow(L('Haftalık kupa'), subtitle: L('4 takımlı eleme'), right: WeeklyCup.proFreeAvailable ? L('Ücretsiz') : gem(WeeklyCup.entryGems), rightSub: Lf('Şampiyon {0} elmas', {'0': WeeklyCup.championGems}), onTap: () => _startCup(w)),
        ],
      ),
      _ShopCard(
        icon: 'coin',
        label: L('Jeton'),
        big: w.pro ? '∞' : '${w.tokens}',
        unit: '',
        sub: L('her maç 1 jeton'),
        glow: _blue,
        rows: [
          _ShopRow(L('1 jeton'), right: gem(Wallet.gemsPerToken), preview: _Preview(
            price: Wallet.gemsPerToken,
            art: (_) => Turntable(accent: _blue[1], subject: const TurnSubject(id: 'coin', depth: 0.3, line: Color(0xFF6A4308), paint: paintTurnCoin, kukla: kuklaJeton)),
            onBuy: () {
              final ok = w.buyTokenWithGems();
              if (ok) _snack(context, L('+1 jeton!'));
              return ok;
            },
          )),
          if (!w.pro && Ads.instance.rewardedLeft > 0)
            _ShopRow(L('Reklam izle → 1 jeton'), right: L('İzle'), rightSub: Lf('bugün {0} hak', {'0': Ads.instance.rewardedLeft}), onTap: () async {
              final ok = await Ads.instance.watchForToken();
              if (!context.mounted) return;
              _snack(context, ok ? L('+1 jeton!') : L('Şu an reklam yok, biraz sonra tekrar dene.'));
            }),
        ],
      ),
      _ShopCard(
        icon: 'mail',
        label: L('Hediye et'),
        big: '◆',
        unit: '',
        sub: L('arkadaşına elmas kodu'),
        glow: _magenta,
        rows: const [],
        extra: _GiftPanel(store: _store, onBuy: _buy),
      ),
      // Yeni kartlar sona eklenir: öndeki kartların sırası (geçiş animasyonu) değişmez.
      _ShopCard(
        icon: 'flame',
        label: L('Günün fırsatı'),
        big: '-%${DailyDeal.percent}',
        unit: '',
        sub: Lf('{0} · {1} kaldı', {'0': L(DailyDeal.item.trName), '1': _fmtLeft(DailyDeal.left)}),
        glow: _red,
        openFirst: true,
        rows: [_outfitRow(context, w, DailyDeal.item, _red[1]), _ShopRow(L('Kalan süre'), right: _fmtLeft(DailyDeal.left), rightSub: L('her gün yeni parça'))],
      ),
      _ShopCard(
        icon: 'star',
        label: L('Yeni gelenler'),
        big: '${outfitItems.where((i) => i.isNew).length}',
        unit: '',
        sub: L('yeni parça'),
        glow: _green,
        rows: [
          for (final slot in OutfitSlot.values)
            for (final it in outfitItems.where((i) => i.isNew && i.slot == slot)) _outfitRow(context, w, it, _green[1]),
        ],
      ),
    ];
  }

  void _open(BuildContext context, _ShopCard card, int i) {
    if (card.label == L('Karakterini yap')) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CharacterCreatorScreen())).then((_) => setState(() {}));
      return;
    }
    if (card.label == L('Karakterler')) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const _CharacterShop()));
      return;
    }
    _openDetail(context, card, i);
  }

  void _openDetail(BuildContext context, _ShopCard card, int i) => Navigator.of(context).push(
    PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 420),
      reverseTransitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (_, a, _) => ListenableBuilder(
        listenable: Wallet.instance,
        builder: (ctx, _) {
          final c = _cards(ctx, Wallet.instance);
          return _ShopDetail(card: i < c.length ? c[i] : card, tag: 'shop$i', anim: a, onChanged: () => (ctx as Element).markNeedsBuild());
        },
      ),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Wallet.instance,
    builder: (context, _) {
      final w = Wallet.instance;
      final all = _cards(context, w);
      // Üstte yalnız en avantajlı 3 kart; kalanlar aşağıda kategorilere göre.
      final top = _topIndexes(all);
      final cards = [for (final i in top) all[i]];
      final tab = _tab.clamp(0, cards.length - 1);
      final card = cards[tab];
      return Scaffold(
        backgroundColor: const Color(0xFF1B1238),
        extendBodyBehindAppBar: false,
        appBar: AppBar(
          backgroundColor: const Color(0xFF1B1238),
          surfaceTintColor: Colors.transparent,
          leadingWidth: 120,
          leading: TextButton.icon(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.chevron_left_rounded, color: Color(0xCCFFFFFF), size: 26),
            label: Text(L('Geri'), style: TextStyle(color: Color(0xCCFFFFFF), fontSize: 17, fontWeight: FontWeight.w500)),
          ),
          title: FittedBox(fit: BoxFit.scaleDown, child: Row(
            key: _ringKey,
            mainAxisSize: MainAxisSize.min,
            children: [const Sprite('gem', size: 22, cells: 16, shadow: false), const SizedBox(width: 6), Text('${w.gems}', style: TextStyle(fontFamily: pixelFont, fontSize: 19, color: Colors.white))],
          )),
          centerTitle: true,
          actions: [
            TextButton(
              onPressed: _store.busy ? null : _store.restore,
              child: Text(L('Geri yükle'), style: TextStyle(color: Color(0x88FFFFFF), fontSize: 13)),
            ),
          ],
        ),
        body: Stack(
          children: [
            // Aşağı indikçe kararan siyah yerine mor-lacivert, ferah bir zemin.
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF1B1238), Color(0xFF2A1B5C), Color(0xFF173A6B), Color(0xFF145C6E)],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: ListView(
          padding: const EdgeInsets.only(bottom: 30),
          children: [
            const SizedBox(height: 4),
            // Dönen vitrin hep göz önünde: kategori açmadan denenir ve alınır.
            Padding(
              key: _showcaseKey,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: ShopShowcase(onPro: () => showPro(context)),
            ),
            const SizedBox(height: 10),
            _StoreRing(value: w.gems, index: tab, count: cards.length, color: card.glow[1]),
            if (!w.pro) const _ChestTile(),
            const SizedBox(height: 26),
            SizedBox(
              key: _carouselKey,
              height: 290,
              child: PageView.builder(
                controller: _pages,
                scrollBehavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse, PointerDeviceKind.trackpad, PointerDeviceKind.stylus},
                ),
                itemCount: cards.length,
                onPageChanged: (i) {
                  AppSettings.instance.tap();
                  setState(() => _tab = i);
                },
                itemBuilder: (context, i) => AnimatedBuilder(
                  animation: _pages,
                  builder: (context, child) {
                    final page = _pages.hasClients && _pages.position.haveDimensions ? (_pages.page ?? 0) : tab.toDouble();
                    final d = (page - i).abs().clamp(0.0, 1.0);
                    // Yandaki kartlar küçük, sönük ve yalnız çerçevesi görünür (videodaki gibi).
                    return Transform.scale(scale: 1 - d * 0.12, child: _GlowCard(card: cards[i], dim: d, tag: 'shop${top[i]}', hint: _hint(cards[i]), onTap: () => cards[i].label == L('EMU Pro') ? showPro(context) : _open(context, cards[i], top[i])));
                  },
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < cards.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    width: i == tab ? 14 : 4,
                    height: 4,
                    decoration: BoxDecoration(color: i == tab ? Colors.white : const Color(0x55FFFFFF), borderRadius: BorderRadius.circular(2)),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            // Kartın altında, karta göre değişen ilk satırlar (sonrakiler soluklaşır).
            AnimatedSwitcher(
              key: _rowsKey,
              duration: const Duration(milliseconds: 260),
              child: Padding(
                key: ValueKey(tab),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: card.rows.isEmpty
                    ? _RowTile(row: _ShopRow(card.label, right: L('Aç')), onTap: () => _open(context, card, top[tab]))
                    : Column(
                        children: [
                          for (var k = 0; k < min(3, card.rows.length); k++)
                            Opacity(
                              opacity: k == 0 ? 1 : (k == 1 ? 0.45 : 0.18),
                              child: _RowTile(row: card.rows[k], boxed: k == 0, onTap: card.rows[k].onTap ?? () => _open(context, card, top[tab])),
                            ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 18),
            // Sayfanın devamı olduğunu belli eden ok.
            const _MoreHint(),
            _offers(context, w, all, top),
          ],
              ),
            ),
            Positioned.fill(
              child: CoachTour(
                id: 'shop',
                title: L('MAĞAZA'),
                steps: [
                  CoachStep(_ringKey, L('Üstteki sayı elmas bakiyen. Elmasla karakter, forma, top ve gol efekti alırsın.')),
                  CoachStep(_showcaseKey, L('Vitrin: üstten bölüm seç, raftan bir ürüne dokun. Karakterinin üstünde görürsün, beğenirsen alırsın.')),
                  CoachStep(null, L('Aşağıda her şey kategorilere ayrılmış: elmas paketleri, karakterler, görünüm, jeton ve hediye. Satın aldıklarını sağ üstteki “Geri yükle” ile geri alabilirsin.')),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );

  // ------------------------------------------------------------ alt vitrin
  // Karuselin altında: Pro paketi, başlangıç paketi ve ürün ızgarası
  // (emote paketinin piksel tarzında).
  /// Üst kartların içindeki yönlendirme yazısı.
  String _hint(_ShopCard c) {
    if (c.label == L('EMU Pro')) return Wallet.instance.pro ? L('Pro sayfasına git ›') : L('Pro sayfasına git ›');
    if (c.icon == 'gem') return L('Elmas almak için dokun ›');
    return L('Paketi incele ›');
  }

  /// Mağaza fiyatı henüz yüklenmediyse "—" yerine "Paket" yazar.
  String _price(String id) => _store.price(id) ?? L('Paket');

  /// Üstte gösterilmeyen kartın sırası (yoksa -1).
  int _indexOf(List<_ShopCard> all, String label, List<int> top) {
    final i = all.indexWhere((c) => c.label == label);
    return top.contains(i) ? -1 : i;
  }

  /// En avantajlı 3 kart: Pro, en büyük elmas paketi, başlangıç paketi
  /// (yoksa haftanın karakteri).
  List<int> _topIndexes(List<_ShopCard> all) {
    int find(String label) => all.indexWhere((c) => c.label == label);
    final out = <int>[
      find(L('En avantajlı')),
      find(L('EMU Pro')),
      if (find(L('Başlangıç paketi')) >= 0) find(L('Başlangıç paketi')) else find(L('Haftanın karakteri')),
    ].where((i) => i >= 0).toList();
    return out.isEmpty ? [0] : out;
  }

  Widget _offers(BuildContext context, Wallet w, List<_ShopCard> all, List<int> top) {
    final bundles = Store.gemBundles.entries.toList();
    Widget tile(String icon, int stack, String amount, String sub, VoidCallback onTap, {String? tag, List<Color>? tagRamp}) => GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          CustomPaint(
            painter: PixelPanelPainter(3, const Color(0xFF2456B8), rampBlue),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
              child: Column(
                children: [
                  // İç açık panel: ürün görseli ve miktar.
                  CustomPaint(
                    painter: PixelPanelPainter(2.5, const Color(0xFFE8EEFF), rampWhite, thin: true),
                    child: SizedBox(
                      height: 92,
                      width: double.infinity,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            height: 46,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                for (var k = 0; k < stack; k++)
                                  Transform.translate(
                                    offset: Offset((k - (stack - 1) / 2) * 14, k.isEven ? 0 : -6),
                                    child: Sprite(icon, size: 34, cells: 16),
                                  ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(amount, maxLines: 1, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Color(0xFF1E2A5A), height: 1)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(child: Text(sub, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Color(0xFF0E1E4A), offset: Offset(1.5, 1.5))]))),
                ],
              ),
            ),
          ),
          if (tag != null)
            Transform.translate(
              offset: const Offset(0, -3),
              child: CustomPaint(
                painter: PixelPanelPainter(2.5, tagRamp![3], tagRamp, thin: true),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  alignment: Alignment.center,
                  child: FittedBox(child: Text(tag, style: TextStyle(fontFamily: pixelFont, fontSize: 12, color: Colors.white))),
                ),
              ),
            ),
        ],
      ),
    );
    Widget header(String t) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          const Expanded(child: Divider(color: Color(0x44FFFFFF), thickness: 2)),
          Flexible(
            flex: 4,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(t, maxLines: 1, style: TextStyle(fontFamily: pixelFont, fontSize: 24, color: Colors.white, shadows: [Shadow(color: Color(0xFF2A1A04), offset: Offset(3, 3))])),
              ),
            ),
          ),
          const Expanded(child: Divider(color: Color(0x44FFFFFF), thickness: 2)),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        children: [
          header(L('ELMAS PAKETLERİ')),
          GridView(
            // Dar ekranda kutu en az içeriği kadar uzun kalır (taşmaz).
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 12,
              crossAxisSpacing: 10,
              mainAxisExtent: max(168, (MediaQuery.sizeOf(context).width - 48) / 3 / 0.66),
            ),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i < bundles.length; i++)
                tile('gem', i + 1, Lf('{0} elmas', {'0': bundles[i].value}), _store.displayPrice(bundles[i].key),
                    _store.busy ? () {} : () => _buy(bundles[i].key),
                    tag: i == 1 ? L('POPÜLER') : (i == 2 ? L('EN AVANTAJLI') : null),
                    tagRamp: i == 1 ? rampOrange : rampPink),
              tile('crown', 1, L('Sezon'), _store.displayPrice(Store.seasonPassId), () => showSeason(context)),
              tile('palm', 2, L('Orman'), _price(Store.packForestId), _store.busy ? () {} : () => _buy(Store.packForestId)),
              tile('rocket', 2, L('Uzay'), _price(Store.packSpaceId), _store.busy ? () {} : () => _buy(Store.packSpaceId)),
            ],
          ),
          // Para birimi: EMU, ₺, $, € ücretsiz; kendi paranı tasarlamak Pro ile.
          header(L('PARA BİRİMİ')),
          const CurrencyPicker(),
          // Karakter setleri: dokununca set penceresi açılır (karakterler yana kaydırılır).
          header(L('KARAKTER SETLERİ')),
          GridView(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              mainAxisExtent: max(176, (MediaQuery.sizeOf(context).width - 40) / 2 / 0.86),
            ),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [for (final p in packs) PackTile(pack: p)],
          ),
          for (final (title, labels) in [
            (L('KARAKTERLER'), [L('Haftanın karakteri'), L('Karakterler')]),
            (L('GİYİM'), [L('Günün fırsatı'), L('Yeni gelenler'), L('Karakterini yap'), L('Şapkalar'), L('Gözlükler'), L('Kolyeler'), L('Saatler'), L('Ayakkabılar')]),
            (L('GÖRÜNÜM'), [L('Gol efektleri'), L('Toplar'), L('Formalar'), L('Profil')]),
            (L('JETON VE ETKİNLİKLER'), [L('Jeton'), L('Etkinlikler')]),
            (L('HEDİYE'), [L('Hediye et')]),
          ]) ...[
            if (labels.any((l) => _indexOf(all, l, top) >= 0)) header(title),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: .86,
              children: [
                for (final l in labels)
                  if (_indexOf(all, l, top) >= 0)
                    _CategoryBox(card: all[_indexOf(all, l, top)], onTap: () => _open(context, all[_indexOf(all, l, top)], _indexOf(all, l, top))),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Günlük sandık: reklam izle, sıradaki sandığı aç (günde 3, ödül giderek artar).
class _ChestTile extends StatefulWidget {
  const _ChestTile();
  @override
  State<_ChestTile> createState() => _ChestTileState();
}

class _ChestTileState extends State<_ChestTile> {
  bool _busy = false;

  Future<void> _open() async {
    setState(() => _busy = true);
    final gems = await Ads.instance.watchForChest();
    if (!mounted) return;
    setState(() => _busy = false);
    if (gems > 0) {
      showRewardBurst(context, sprite: 'gem', text: '+$gems', title: L('SANDIK AÇILDI!'));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(emuSnack(L('Reklam şu an hazır değil. Biraz sonra tekrar dene.')));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Wallet.instance, builder: (context, _) => _tile(context));

  Widget _tile(BuildContext context) {
    final w = Wallet.instance;
    final left = w.chestsLeft;
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 14, 14, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0x55000000),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: EmuColors.gold.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          const Sprite('chest', size: 44, cells: 16),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(L('Günlük sandık'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white)),
                Text(
                  left > 0
                      ? Lf('Reklam izle, {0} elmas kap · {1} hak', {'0': Wallet.chestGems[w.chestsOpened], '1': left})
                      : L('Bugünkü sandıklar bitti, yarın yine gel.'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xB3FFFFFF)),
                ),
              ],
            ),
          ),
          if (left > 0) ...[
            const SizedBox(width: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 46),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                backgroundColor: EmuColors.gold,
                foregroundColor: const Color(0xFF2A1C00),
              ),
              onPressed: _busy ? null : _open,
              icon: const Icon(Icons.play_circle_fill, size: 20),
              label: Text(L('AÇ'), style: const TextStyle(fontWeight: FontWeight.w900)),
            ),
          ],
        ],
      ),
    );
  }
}

class _ShopCard {
  const _ShopCard({
    required this.icon,
    required this.label,
    required this.big,
    required this.unit,
    required this.sub,
    required this.glow,
    required this.rows,
    this.action,
    this.onAction,
    this.extra,
    this.openFirst = false,
  });
  final String icon, label, big, unit, sub;
  final List<Color> glow;
  final List<_ShopRow> rows;
  final String? action;
  final VoidCallback? onAction;
  final Widget? extra;

  /// Sayfa açılınca ilk satır hemen önizlenir (tek ürünlü kartlar).
  final bool openFirst;
}

class _ShopRow {
  const _ShopRow(this.title, {this.subtitle, required this.right, this.rightSub, this.leading, this.onTap, this.done = false, this.preview});
  final String title, right;
  final String? subtitle, rightSub;
  final Widget? leading;
  final VoidCallback? onTap;
  final bool done;

  /// Sağ taraf elmas fiyatıysa kaç elmas: altın etikette gösterilir.
  int? get gems {
    final n = int.tryParse(RegExp(r'\d+').firstMatch(right)?.group(0) ?? '');
    return n != null && right == Lf('{0} elmas', {'0': n}) ? n : null;
  }

  /// Varsa satır doğrudan satın almaz: ürün üstteki kartta açılır.
  final _Preview? preview;
}

/// Satın almadan önce kartın içinde gösterilen ürün: görsel, fiyat ve işlemler.
class _Preview {
  const _Preview({required this.price, required this.art, required this.onBuy, this.moving = false, this.owned = false, this.active = false, this.useLabel, this.offLabel, this.onUse, this.onOff});
  final int price;

  /// Ürün görseli; değer 0..1 arası dönen animasyon zamanıdır.
  final Widget Function(double t) art;

  /// Görsel [art] zamanıyla mı oynar? Değilse boşuna yeniden çizilmez.
  final bool moving;

  /// Elmas yetmezse false döner.
  final bool Function() onBuy;
  final bool owned, active;
  final String? useLabel, offLabel;
  final VoidCallback? onUse, onOff;
}

/// Satırdaki fiyat: altın çerçeveli etikette büyük elmas ve sayı.
class _GemTag extends StatelessWidget {
  const _GemTag(this.gems);
  final int gems;

  @override
  Widget build(BuildContext context) => Semantics(
    label: Lf('{0} elmas', {'0': gems}),
    excludeSemantics: true,
    child: CustomPaint(
      painter: PixelPanelPainter(2, EmuColors.gold, rampGold, thin: true),
      child: Container(
        height: 42,
        constraints: const BoxConstraints(minWidth: 84),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Sprite('gem', size: 26, cells: 16, shadow: false),
            const SizedBox(width: 7),
            Text('$gems', style: TextStyle(fontFamily: pixelFont, fontSize: 21, color: const Color(0xFF2A1C00))),
          ],
        ),
      ),
    ),
  );
}

/// Videodaki liste satırı: solda ad, sağda değer ve altında gri küçük yazı.
class _RowTile extends StatelessWidget {
  const _RowTile({required this.row, this.boxed = false, this.picked = false, this.onTap});
  final _ShopRow row;
  final bool boxed;

  /// Şu an kartta önizlenen satır.
  final bool picked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: boxed ? BoxDecoration(color: const Color(0xFF151517), borderRadius: BorderRadius.circular(22)) : (picked ? BoxDecoration(color: const Color(0x22FFFFFF), borderRadius: BorderRadius.circular(22)) : null),
      child: Row(
        children: [
          if (row.leading != null) ...[row.leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
                if (row.subtitle != null)
                  Text(row.subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Color(0x88FFFFFF))),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (row.gems case final n?)
                _GemTag(n)
              else
                Text(
                  row.right,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: row.done ? const Color(0xFF7CF2B4) : Colors.white),
              ),
              if (row.rightSub != null) Text(row.rightSub!, style: const TextStyle(fontSize: 12, color: Color(0x88FFFFFF))),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Karta dokununca açılan sayfa: kart üstte sabit durur, altında tüm satırlar.
/// Satıra dokununca ürün kartın içinde önizlenir; almak ya da vazgeçmek oradan.
class _ShopDetail extends StatefulWidget {
  const _ShopDetail({required this.card, required this.tag, required this.anim, required this.onChanged});
  final _ShopCard card;
  final String tag;
  final Animation<double> anim;

  /// Alma, giyme ya da seçmeden sonra kartın içeriği tazelenir.
  final VoidCallback onChanged;

  @override
  State<_ShopDetail> createState() => _ShopDetailState();
}

class _ShopDetailState extends State<_ShopDetail> {
  // Ürünlü sayfalarda vitrin hemen dolu açılır (sende olmayan ilk ürünle).
  late int? _picked = _first();

  int? _first() {
    final rows = widget.card.rows;
    if (widget.card.openFirst) return 0;
    final k = rows.indexWhere((r) => r.preview != null && !r.preview!.owned);
    return k >= 0 ? k : (rows.indexWhere((r) => r.preview != null) >= 0 ? rows.indexWhere((r) => r.preview != null) : null);
  }

  _ShopCard get card => widget.card;
  String get tag => widget.tag;
  Animation<double> get anim => widget.anim;

  void _pick(int? k) {
    AppSettings.instance.tap();
    setState(() => _picked = k);
  }

  void _do(VoidCallback? action) {
    AppSettings.instance.tap();
    action?.call();
    widget.onChanged();
  }

  Widget _top(double height) {
    final row = _picked != null && _picked! < card.rows.length ? card.rows[_picked!] : null;
    final p = row?.preview;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      height: p == null ? min(230, height) : height,
      child: _GlowCard(
        card: card,
        dim: 0,
        tag: tag,
        wide: true,
        content: p == null
            ? null
            : _PreviewPane(
                key: ValueKey(row!.title),
                title: row.title,
                preview: p,
                onClose: () => _pick(null),
                onBuy: () => _do(() {
                  if (!p.onBuy()) showGemShort(context, p.price);
                }),
                onUse: () => _do(p.onUse),
                onOff: () => _do(p.onOff),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      leading: IconButton(
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.chevron_left_rounded, color: Color(0xCCFFFFFF), size: 28),
      ),
      title: Text.rich(
        TextSpan(children: [
          TextSpan(text: '${card.big}${card.unit == '◆' ? '' : card.unit} ', style: const TextStyle(fontWeight: FontWeight.w800)),
          if (card.unit == '◆') const WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: EdgeInsets.only(right: 4), child: Sprite('gem', size: 16, cells: 16, shadow: false))),
          TextSpan(text: card.label.toLowerCase(), style: const TextStyle(fontWeight: FontWeight.w400, color: Color(0xAAFFFFFF))),
        ]),
        style: const TextStyle(fontSize: 15, color: Colors.white),
      ),
    ),
    body: LayoutBuilder(builder: (context, box) {
      final pinned = card.rows.any((r) => r.preview != null);
      final top = _top((box.maxHeight * 0.54).clamp(200.0, 420.0));
      final list = ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 30),
      children: [
        if (!pinned) top,
        const SizedBox(height: 8),
        AnimatedBuilder(
          animation: anim,
          builder: (_, child) => Opacity(
            opacity: Curves.easeOut.transform(anim.value),
            child: Transform.translate(offset: Offset(0, 30 * (1 - anim.value)), child: child),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (k, r) in card.rows.indexed) _RowTile(row: r, picked: r.preview != null && k == _picked, onTap: r.preview != null ? () => _pick(k) : r.onTap),
              if (card.extra != null) ...[const SizedBox(height: 10), card.extra!],
              if (card.action != null) ...[
                const SizedBox(height: 18),
                GestureDetector(
                  onTap: card.onAction,
                  child: Container(
                    height: 58,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: LinearGradient(colors: card.glow),
                      boxShadow: [BoxShadow(color: card.glow[1].withValues(alpha: 0.35), blurRadius: 22, offset: const Offset(0, 8))],
                    ),
                    child: Text(card.action!, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
      );
      if (!pinned) return list;
      // Ürünler kaydırılırken kart görünür kalır.
      return Column(
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 10), child: top),
          Expanded(child: list),
        ],
      );
    }),
  );
}

/// Kartın içindeki önizleme: üstte ad ve bakiye, ortada ürün, altta al/vazgeç.
class _PreviewPane extends StatefulWidget {
  const _PreviewPane({super.key, required this.title, required this.preview, required this.onClose, required this.onBuy, required this.onUse, required this.onOff});
  final String title;
  final _Preview preview;
  final VoidCallback onClose, onBuy, onUse, onOff;
  @override
  State<_PreviewPane> createState() => _PreviewPaneState();
}

class _PreviewPaneState extends State<_PreviewPane> with SingleTickerProviderStateMixin {
  late final _c = SlowLoop(vsync: this, duration: const Duration(milliseconds: 2800));
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _button(List<Widget> children, VoidCallback onTap, {bool main = false}) => Expanded(
    child: Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: main ? Colors.white : const Color(0x73000000),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: main ? Colors.white : const Color(0x88FFFFFF), width: 1.4),
          ),
          child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: children)),
        ),
      ),
    ),
  );

  Text _label(String t, {bool main = false}) =>
      Text(t, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: main ? Colors.black : Colors.white));

  @override
  Widget build(BuildContext context) {
    final p = widget.preview;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white))),
              const SizedBox(width: 8),
              const Sprite('gem', size: 18, cells: 16, shadow: false),
              const SizedBox(width: 4),
              Text('${Wallet.instance.gems}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            // Vitrinin ışığı kartın tamamına yayılır; yalnız efektler kırpılır.
            child: p.moving ? ClipRect(child: AnimatedBuilder(animation: _c, builder: (_, _) => p.art(_c.value))) : Center(child: p.art(0)),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _button([_label(p.owned ? L('Kapat') : L('Vazgeç'))], widget.onClose),
              if (!p.owned) ...[
                const SizedBox(width: 10),
                _button([
                  _label(L('Al'), main: true),
                  if (p.price > 0) ...[
                    const SizedBox(width: 8),
                    const Sprite('gem', size: 24, cells: 16, shadow: false),
                    const SizedBox(width: 5),
                    _label('${p.price}', main: true),
                  ],
                ], widget.onBuy, main: true),
              ] else if (!p.active && p.onUse != null) ...[
                const SizedBox(width: 10),
                _button([_label(p.useLabel ?? L('Seç'), main: true)], widget.onUse, main: true),
              ] else if (p.active && p.onOff != null) ...[
                const SizedBox(width: 10),
                _button([_label(p.offLabel ?? L('Çıkar'), main: true)], widget.onOff, main: true),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Parça karakterin üstünde; saat küçük olduğu için yanında bileğin yakın planı.
class _OutfitPreview extends StatelessWidget {
  const _OutfitPreview(this.me, this.item, this.accent);
  final Color accent;
  final EmuCharacter me;
  final OutfitItem item;

  /// Bileği ortalayıp büyüten daire.
  Widget _wrist() => Container(
    width: 112,
    height: 112,
    decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x55000000), border: Border.all(color: Colors.white, width: 2.5)),
    child: ClipOval(
      child: OverflowBox(
        maxWidth: 180,
        maxHeight: 180,
        child: Transform.translate(
          offset: const Offset(-64, -28) * 3.2,
          child: Transform.scale(scale: 3.2, child: CharacterAvatar(me, size: 180, animate: false, aura: false, outfit: Outfit({item.slot: item}))),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Turntable(subject: TurnSubject.character(me, Outfit.mine.wear(item)), accent: accent),
      if (item.slot == OutfitSlot.watch) Align(alignment: const Alignment(1, -0.35), child: IgnorePointer(child: SizedBox.square(dimension: 84, child: FittedBox(child: _wrist())))),
    ],
  );
}

/// Unvan, karakterin altında profildeki rengiyle.
class _TitlePreview extends StatelessWidget {
  const _TitlePreview(this.me, this.title);
  final EmuCharacter me;
  final ProfileTitle title;

  @override
  Widget build(BuildContext context) => FittedBox(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CharacterAvatar(me, size: 120, aura: false, outfit: Outfit.mine),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(color: const Color(0xCC111017), borderRadius: BorderRadius.circular(14), border: Border.all(color: title.color, width: 1.6)),
          child: Text(title.name.toUpperCase(), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20, letterSpacing: 1.6, color: title.color)),
        ),
      ],
    ),
  );
}

/// Mağaza başındaki noktalı halka (videodaki gibi): dağınık beyaz noktalar,
/// ortada elmas sayısı; seçili kartın renginde parlayan küme halkada o kartın
/// yerine kayar.
class _StoreRing extends StatefulWidget {
  const _StoreRing({required this.value, required this.index, required this.count, required this.color});
  final int value, index, count;
  final Color color;
  @override
  State<_StoreRing> createState() => _StoreRingState();
}

class _StoreRingState extends State<_StoreRing> with SingleTickerProviderStateMixin {
  late final _c = SlowLoop(vsync: this, duration: const Duration(seconds: 4));
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 250,
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: widget.index / widget.count),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (_, pos, _) => TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: widget.color),
        duration: const Duration(milliseconds: 450),
        builder: (_, col, _) => Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: _c,
              builder: (_, _) => CustomPaint(size: const Size(250, 250), painter: _StoreRingPainter(pos, col ?? widget.color, _c.value)),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(end: widget.value.toDouble()),
                  duration: const Duration(milliseconds: 700),
                  builder: (_, v, _) => Text.rich(
                    TextSpan(children: [
                      TextSpan(text: '${v.round()}'),
                      const WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: EdgeInsets.only(left: 6), child: Sprite('gem', size: 38, cells: 16, shadow: false))),
                    ]),
                    style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w800, color: Colors.white, height: 1, letterSpacing: -1),
                  ),
                ),
                const SizedBox(height: 6),
                Text(L('Elmas bakiyen'), style: TextStyle(fontSize: 14, color: Color(0xCCFFFFFF), fontWeight: FontWeight.w400)),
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

  // Halkadaki noktalar bir kez üretilir: açı, yarıçap, boyut.
  static final List<(double, double, double)> _dots = () {
    final r = Random(11);
    final out = <(double, double, double)>[];
    for (var ring = 0; ring < 5; ring++) {
      final n = 66 - ring * 6;
      for (var i = 0; i < n; i++) {
        final a = (i + r.nextDouble() * 0.6) / n * 2 * pi;
        out.add((a, 1 - ring * 0.075 + (r.nextDouble() - 0.5) * 0.035, 0.7 + r.nextDouble() * 0.6));
      }
    }
    return out;
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final R = size.width / 2 - 8;
    final head = pos * 2 * pi;
    final glow = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    for (var k = 0; k < _dots.length; k++) {
      final (a, rr, s) = _dots[k];
      var d = (a - head).abs() % (2 * pi);
      if (d > pi) d = 2 * pi - d;
      final lit = d < 0.3 ? pow(1 - d / 0.3, 1.2).toDouble() : 0.0;
      final p = c + Offset(sin(a), -cos(a)) * (R * rr);
      final tw = 0.55 + 0.45 * sin(t * 2 * pi + k * 2.3);
      if (lit > 0) {
        canvas.drawCircle(p, 4.5 * lit + 2, glow..color = color.withValues(alpha: 0.55 * lit));
        canvas.drawCircle(p, 1.4 + 2.6 * lit, Paint()..color = Color.lerp(color, Colors.white, 0.45 * lit)!);
      } else {
        canvas.drawCircle(p, 1.15 * s, Paint()..color = Color.fromRGBO(255, 255, 255, (0.22 + 0.3 * tw) * (1.15 - rr * 0.4)));
      }
    }
  }

  @override
  bool shouldRepaint(_StoreRingPainter o) => true;
}

/// Videodaki kart: koyu üst, altta kartın renginde parlayan ışık; sol üstte
/// simge ve ad, altta büyük sayı ve altında fiyat.
class _GlowCard extends StatelessWidget {
  const _GlowCard({required this.card, required this.dim, required this.tag, this.onTap, this.wide = false, this.hint, this.content});
  final String? hint;

  /// Verilirse kartın yazıları yerine bu gösterilir (ürün önizlemesi).
  final Widget? content;
  final _ShopCard card;
  final double dim;
  final String tag;
  final VoidCallback? onTap;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final a = card.glow[0], b = card.glow[1];
    final lit = 1 - dim;
    return GestureDetector(
      onTap: onTap,
      child: Hero(
        tag: tag,
        child: Material(
          type: MaterialType.transparency,
          child: Container(
            margin: EdgeInsets.symmetric(horizontal: wide ? 0 : 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(38),
              color: const Color(0xFF0C0B10),
              border: Border.all(color: Color.lerp(const Color(0x33FFFFFF), b.withValues(alpha: 0.7), lit)!, width: 1.4),
              boxShadow: [BoxShadow(color: a.withValues(alpha: 0.45 * lit), blurRadius: 34, offset: const Offset(0, 12))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(37),
              child: Stack(
                children: [
                  // Alttan yükselen parlak renk (videodaki gibi).
                  Positioned.fill(
                    child: Opacity(
                      opacity: lit,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: const Alignment(0, 1.25),
                            radius: 1.25,
                            colors: [b, a, a.withValues(alpha: 0.35), const Color(0x000C0B10)],
                            stops: const [0, 0.32, 0.62, 1],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (content != null) Positioned.fill(child: content!) else Opacity(
                    opacity: 0.3 + 0.7 * lit,
                    child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Sprite(card.icon, size: 22, shadow: false),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(card.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.white)),
                            ),
                          ],
                        ),
                        const Spacer(),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text.rich(
                            TextSpan(children: [
                              TextSpan(text: card.big),
                              if (card.unit == '◆')
                                const WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: EdgeInsets.only(left: 6), child: Sprite('gem', size: 32, cells: 16, shadow: false)))
                              else if (card.unit.isNotEmpty)
                                TextSpan(text: ' ${card.unit}', style: const TextStyle(fontSize: 34)),
                            ]),
                            style: const TextStyle(fontSize: 58, fontWeight: FontWeight.w800, color: Colors.white, height: 1, letterSpacing: -1),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(card.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xEEFFFFFF))),
                        if (hint != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0x66FFFFFF))),
                            child: Text(hint!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Colors.white)),
                          ),
                        ],
                      ],
                    ),
                  ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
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
  // Süs dönüşü saniyede 30 kare yeterli; 60/120 Hz'de sürekli çizim ısınma ve takılma yapar.
  late final _c = SlowLoop(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gem = Sprite('gem', size: widget.size, cells: 16);
    return RepaintBoundary(child: AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final t = (_c.value + widget.delay) % 1;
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
    ));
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
  late final _c = SlowLoop(vsync: this, duration: const Duration(seconds: 4));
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
  if (d.isNegative) return L('0 sa');
  final days = d.inDays, h = d.inHours % 24, m = d.inMinutes % 60;
  if (days > 0) return Lf('{0} gün {1} sa', {'0': days, '1': h});
  return Lf('{0} sa {1} dk', {'0': h, '1': m});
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
  late final _c = SlowLoop(vsync: this, duration: const Duration(milliseconds: 2400));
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
                                  widget.selected ? L('Kullanılıyor') : (widget.owned ? L('Senin') : L('Gol efekti')),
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
                              child: Text(L('Seç'), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Colors.white)),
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
  late final _c = SlowLoop(vsync: this, duration: const Duration(seconds: 3));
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
              Text(L('Seç'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Colors.white70))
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
        child: Text(L('Seç'), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Colors.white)),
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
  late final _c = SlowLoop(vsync: this, duration: const Duration(milliseconds: 2800));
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
      builder: (c) => PixelAlertDialog(
        backgroundColor: const Color(0xFF15141A),
        title: Row(children: [
          Sprite('chest', size: 26, cells: 16, shadow: false),
          SizedBox(width: 10),
          Text(L('Hediye kodu'), style: TextStyle(fontWeight: FontWeight.w900)),
        ]),
        content: TextField(
          controller: ctl,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3, fontSize: 20),
          decoration: InputDecoration(hintText: L('ABCD-2345')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(L('Vazgeç'))),
          FilledButton(onPressed: () => Navigator.pop(c, ctl.text), child: Text(L('Kullan'))),
        ],
      ),
    );
    if (code == null || code.trim().isEmpty || !context.mounted) return;
    final err = await Gifts.instance.redeem(code);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(emuSnack(err ?? L('Hediye elmasların hesabına eklendi!')));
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
            Row(children: [
              Sprite('chest', size: 34, cells: 16, shadow: false),
              SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(L('HEDİYE ET'), style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, color: Color(0xFFFF8BF0))),
                  SizedBox(height: 2),
                  Text(L('Arkadaşına elmas kodu al, kodu ona gönder.'),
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
                child: Text(L('Hediye kodu kullan'), style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
              ),
            ),
            if (codes.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(L('ALDIĞIN KODLAR'), style: TextStyle(fontSize: 11, letterSpacing: 2, fontWeight: FontWeight.w900, color: Colors.white54)),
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
                        ScaffoldMessenger.of(context).showSnackBar(emuSnack(L('Kod kopyalandı, arkadaşına gönder.')));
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





/// Sayfanın devamı olduğunu gösteren, hafifçe zıplayan ok.
class _MoreHint extends StatefulWidget {
  const _MoreHint();
  @override
  State<_MoreHint> createState() => _MoreHintState();
}

class _MoreHintState extends State<_MoreHint> with SingleTickerProviderStateMixin {
  late final _c = SlowLoop(vsync: this, duration: const Duration(milliseconds: 900), reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) => Transform.translate(
      offset: Offset(0, 5 * Curves.easeInOut.transform(_c.value)),
      child: Column(
        children: [
          Text(L('Aşağıda daha fazlası'), style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 13, fontWeight: FontWeight.w800)),
          const Icon(Icons.keyboard_double_arrow_down_rounded, color: Colors.white, size: 26),
        ],
      ),
    ),
  );
}

/// Alt bölümlerdeki renkli kutu: büyük görsel, ad, kısa açıklama; hepsi bir bakışta.
class _CategoryBox extends StatelessWidget {
  const _CategoryBox({required this.card, required this.onTap});
  final _ShopCard card;
  final VoidCallback onTap;

  /// Kartın rengine en yakın piksel çerçeve.
  static List<Color> _ramp(Color c) {
    var best = rampBlue;
    var d = 1e9;
    for (final r in [rampGold, rampViolet, rampBlue, rampRed, rampOrange, rampPink, rampGreen]) {
      final k = r[3], e = (k.r - c.r) * (k.r - c.r) + (k.g - c.g) * (k.g - c.g) + (k.b - c.b) * (k.b - c.b);
      if (e < d) (best, d) = (r, e);
    }
    return best;
  }

  /// Kategorinin ürünü standda: parmakla kutunun içinde döndürülür. Sende
  /// olmayan ilk ürün gösterilir.
  Widget _art() {
    final w = Wallet.instance;
    Widget stand(EmuCharacter c) => Turntable(subject: TurnSubject.character(c, const Outfit()), accent: card.glow[1]);
    if (card.label == L('Karakterini yap')) return stand(characterById('ozel_ef7b3d_ffe2c8_cat_1_1')!);
    if (card.label == L('Haftanın karakteri')) return stand(limitedThisWeek());
    if (card.label == L('Karakterler')) {
      final week = limitedThisWeek().id;
      final list = characters.where((c) => c.pack != packStarter && c.id != week).toList();
      return stand(list.firstWhere((c) => !w.owns(c.id) && !c.pack.pro, orElse: () => list.first));
    }
    if (card.label == L('Gol efektleri')) {
      // Dönen topun üstünde sende olmayan ilk efekt patlar.
      final fx = goalEffects.firstWhere((f) => !GoalFxStore.owns(f.id), orElse: () => goalEffects.last), b = BallSkinStore.selected;
      return Stack(
        fit: StackFit.expand,
        children: [
          Turntable(accent: card.glow[1], subject: TurnSubject(id: b, line: Color.lerp(b.dark, Colors.black, 0.5)!, paint: (canvas, _) => paintBallSkin(canvas, const Offset(200, 212), 140, 0, b))),
          IgnorePointer(child: CustomPaint(painter: GoalFxPainter(fx, .45))),
        ],
      );
    }
    if (card.label == L('Profil')) {
      final f = profileFrames.firstWhere((f) => f.price > 0 && !ProfileStyle.ownedFrames.contains(f.id), orElse: () => ProfileStyle.frame);
      return Stack(
        fit: StackFit.expand,
        children: [
          Turntable(subject: TurnSubject.character(characterById(w.selected) ?? characters.first, Outfit.mine), accent: card.glow[1]),
          IgnorePointer(child: LayoutBuilder(builder: (_, b) => Center(child: FramedAvatar(frame: f, size: b.biggest.shortestSide * .98, child: const SizedBox.shrink())))),
        ],
      );
    }
    if (card.label == L('Etkinlikler')) return Turntable(accent: card.glow[1], subject: const TurnSubject(id: 'kupa', depth: .6, line: Color(0xFF6A4308), paint: paintTurnTrophy, kukla: kuklaKupa));
    if (card.label == L('Hediye et')) return Turntable(accent: card.glow[1], subject: const TurnSubject(id: 'hediye', depth: .8, line: Color(0xFF6B1240), paint: paintTurnGift, kukla: kuklaHediye));
    final rows = [for (final own in [false, true]) for (final r in card.rows) if (r.done == own) r];
    final p = rows.where((r) => r.preview != null).firstOrNull?.preview;
    if (p != null) return p.moving ? p.art(.45) : p.art(0);
    return FittedBox(child: rows.where((r) => r.leading != null).firstOrNull?.leading ?? Sprite(card.icon, size: 48, cells: 16));
  }

  @override
  Widget build(BuildContext context) {
    final b = card.glow[1];
    final unit = card.unit == '◆' || card.unit.isEmpty ? '' : (card.unit.startsWith('/') ? card.unit : ' ${card.unit}');
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: CustomPaint(
          painter: PixelPanelPainter(3, const Color(0xFF1A1428), _ramp(b)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(9, 9, 9, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(6, 8, 6, 4),
                    // Kategorinin renginde sahne ışığı, altta raf.
                    decoration: BoxDecoration(
                      gradient: RadialGradient(center: const Alignment(0, -0.1), radius: 0.95, colors: [b.withValues(alpha: 0.6), b.withValues(alpha: 0.12)]),
                      border: Border(bottom: BorderSide(color: Color.lerp(b, Colors.white, 0.25)!, width: 3)),
                    ),
                    child: ClipRect(child: SmallTurntables(child: _art())),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(card.label, maxLines: 1, style: const TextStyle(fontSize: 16.5, height: 1.15, fontWeight: FontWeight.w900, color: Colors.white)),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Colors.white70, size: 20),
                  ],
                ),
                Text('${card.big}$unit ${card.sub}'.trim(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xCCFFFFFF))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Karakter vitrini: setlere ayrılmış piksel kartlar. Dokununca karakter
/// ortada büyür, satın alınca kutlama gösterilir.
class _CharacterShop extends StatelessWidget {
  const _CharacterShop();

  static Widget _head(String title, int mine, int n, {String? sub}) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(title, style: TextStyle(fontFamily: pixelFont, fontSize: 19, color: EmuColors.gold, letterSpacing: 1)),
              ),
            ),
            const SizedBox(width: 10),
            Text('$mine/$n', style: TextStyle(fontFamily: pixelFont, fontSize: 15, color: mine == n ? const Color(0xFF8BE08B) : Colors.white70)),
          ],
        ),
        if (sub != null) Text(sub, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xB3FFFFFF))),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Wallet.instance,
    builder: (context, _) {
      final w = Wallet.instance;
      final week = limitedThisWeek();
      final list = characters.where((c) => c.pack != packStarter).toList();
      final mine = list.where((c) => w.owns(c.id)).length;
      final left = limitedTimeLeft();
      final sections = <(String, String?, List<EmuCharacter>)>[
        (L('BU HAFTANIN KARAKTERİ'), Lf('{0} gün sonra vitrinden kalkar', {'0': max(1, left.inDays)}), [week]),
        for (final p in packs)
          if (p != packStarter) (Lf('{p} seti', {'p': p.title}).toUpperCase(), p.tagline, [for (final c in list) if (c.pack == p) c]),
        (L('NADİR KARAKTERLER'), null, [for (final c in list) if (c.pack.special && c.id != week.id) c]),
      ];
      return Scaffold(
        backgroundColor: const Color(0xFF100C18),
        appBar: AppBar(
          backgroundColor: const Color(0xFF100C18),
          surfaceTintColor: Colors.transparent,
          foregroundColor: Colors.white,
          title: Text(L('KARAKTERLER'), style: TextStyle(fontFamily: pixelFont, fontSize: 20)),
          centerTitle: true,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Row(children: [const Sprite('gem', size: 20, cells: 16, shadow: false), const SizedBox(width: 4), Text('${w.gems}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white))]),
            ),
          ],
        ),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(center: Alignment(0, -0.75), radius: 1.1, colors: [Color(0xFF2E2350), Color(0xFF100C18)]),
          ),
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                  child: CustomPaint(
                    painter: PixelPanelPainter(3, const Color(0xFF1A1428), rampGold),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          const Sprite('c_legend', size: 34, cells: 16),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(Lf('Koleksiyonun: {0}/{1}', {'0': mine, '1': list.length}), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                                const SizedBox(height: 7),
                                // Köşeli ilerleme çubuğu.
                                Container(
                                  height: 14,
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(color: const Color(0xFF0B0A0E), border: Border.all(color: const Color(0x55FFFFFF), width: 2)),
                                  alignment: Alignment.centerLeft,
                                  child: FractionallySizedBox(widthFactor: mine / list.length, child: const ColoredBox(color: EmuColors.gold, child: SizedBox.expand())),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              for (final (title, sub, chars) in sections) ...[
                SliverToBoxAdapter(child: _head(title, chars.where((c) => w.owns(c.id)).length, chars.length, sub: sub)),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  sliver: chars.length == 1
                      ? SliverToBoxAdapter(child: SizedBox(height: 230, child: _CharCard(chars.first, size: 130)))
                      : SliverGrid(
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, mainAxisExtent: 214),
                          delegate: SliverChildListDelegate([for (final c in chars) _CharCard(c)]),
                        ),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 30)),
            ],
          ),
        ),
      );
    },
  );
}

class _CharCard extends StatelessWidget {
  const _CharCard(this.c, {this.size = 96});
  final EmuCharacter c;
  final double size;

  @override
  Widget build(BuildContext context) {
    final w = Wallet.instance;
    final col = Color(c.pack.color);
    final owned = w.owns(c.id), sel = w.selected == c.id;
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: () => _showChar(context, c),
        child: CustomPaint(
          painter: PixelPanelPainter(3, const Color(0xFF1A1428), sel ? rampGold : packRamp(c.pack)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
            child: Column(
              children: [
                // Set renginde sahne ışığı ve zemin.
                Expanded(
                  child: Container(
                    width: double.infinity,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: RadialGradient(center: const Alignment(0, -0.1), radius: 0.9, colors: [col.withValues(alpha: 0.55), col.withValues(alpha: 0.08)]),
                      border: Border(bottom: BorderSide(color: Color.lerp(col, Colors.white, 0.2)!, width: 3)),
                    ),
                    child: Hero(tag: 'char_${c.id}', child: CharacterAvatar(c, size: size)),
                  ),
                ),
                const SizedBox(height: 6),
                FittedBox(fit: BoxFit.scaleDown, child: Text(c.name, maxLines: 1, style: TextStyle(fontFamily: pixelFont, fontSize: 16, color: Colors.white))),
                const SizedBox(height: 6),
                _BuyChip(owned: owned, selected: sel, pro: c.pack.pro, price: Wallet.shopGemPrice(c)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BuyChip extends StatelessWidget {
  const _BuyChip({required this.owned, required this.selected, required this.pro, required this.price, this.big = false});
  final bool owned, selected, pro, big;
  final int price;

  @override
  Widget build(BuildContext context) => PriceBar(
    height: big ? 56 : 38,
    fontSize: big ? 19 : 15,
    ramp: owned ? rampGreen : rampGold,
    icon: pro && !owned ? 'c_legend' : null,
    gems: owned || pro ? null : price,
    label: owned ? (selected ? L('SEÇİLİ ✓') : L('SEÇ')) : (pro ? L('Pro ile aç') : (big ? L('SATIN AL') : '')),
  );
}

/// Karakter ortada büyür, parlar; altta büyük satın al düğmesi.
Future<void> _showChar(BuildContext context, EmuCharacter c) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'char',
  barrierColor: const Color(0xD9000000),
  transitionDuration: const Duration(milliseconds: 420),
  transitionBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: child)),
  pageBuilder: (ctx, _, _) => ListenableBuilder(
    listenable: Wallet.instance,
    builder: (ctx, _) {
      final w = Wallet.instance;
      final col = Color(c.pack.color);
      final owned = w.owns(c.id);
      final price = Wallet.shopGemPrice(c);
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Material(
            color: Colors.transparent,
            child: CustomPaint(
              painter: PixelPanelPainter(3, Color.lerp(col, const Color(0xFF15131C), .8)!, rampGold),
              child: Container(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(c.pack.pro ? L('EFSANE KARAKTER') : Lf('{p} seti', {'p': c.pack.title}).toUpperCase(), style: const TextStyle(color: Color(0xDDFFFFFF), fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 2)),
                  const SizedBox(height: 10),
                  Hero(tag: 'char_${c.id}', child: CheerAvatar(c, size: 170)),
                  const SizedBox(height: 10),
                  Text(c.name, style: TextStyle(fontFamily: pixelFont, color: Colors.white, fontSize: 26)),
                  Text('${L('Sevinci')}: ${L(EmuCheer.of(c).name)}', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFE07A), fontSize: 15, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 4),
                  Text(owned ? L('Bu karakter senin. Seç, maçta onunla çık.') : L('Maç başında, golde ve kazanınca rakibinin karşısına bu sevinçle çıkar.'), textAlign: TextAlign.center, style: const TextStyle(color: Color(0xEEFFFFFF), fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 18),
                  GestureDetector(
                    onTap: () {
                      if (owned) {
                        w.selected = c.id;
                        Navigator.pop(ctx);
                        _snack(context, Lf('{0} seçildi.', {'0': c.name}));
                      } else if (c.pack.pro) {
                        Navigator.pop(ctx);
                        showPro(context);
                      } else if (w.buyWithGems(c)) {
                        w.selected = c.id;
                        Navigator.pop(ctx);
                        _celebrate(context, c);
                      } else {
                        showGemShort(ctx, price);
                      }
                    },
                    child: _BuyChip(owned: owned, selected: w.selected == c.id, pro: c.pack.pro, price: price, big: true),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(owned ? L('Kapat') : L('Vazgeç'), style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                  ),
                  if (w.trialCharacter == c.id) ...[
                    const SizedBox(height: 12),
                    Text(L('Deniyorsun: sıradaki maçta bu karakterlesin.'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                  ] else if (w.canTry(c) && Ads.instance.canOffer(AdSlot.trial)) ...[
                    const SizedBox(height: 12),
                    AdButton(
                      label: w.pro ? L('1 MAÇ DENE') : L('REKLAM İZLE, 1 MAÇ DENE'),
                      onTap: () async {
                        final ok = await Ads.instance.watchFor(AdSlot.trial, () => w.startTrial(c));
                        if (!ctx.mounted) return;
                        if (!ok) return showNoAd(ctx);
                        Navigator.pop(ctx);
                        if (context.mounted) _snack(context, Lf('{0} sıradaki maçında seninle!', {'0': c.name}));
                      },
                    ),
                  ],
                  if (!owned && !c.pack.pro) ...[
                    const SizedBox(height: 8),
                    Text(Lf('Elmasın: {0}', {'0': w.gems}), style: const TextStyle(color: Color(0xCCFFFFFF), fontWeight: FontWeight.w700)),
                  ],
                ],
              ),
            )),
          ),
        ),
      );
    },
  ),
);

/// Satın alma kutlaması: karakter döne döne büyür, "ARTIK SENİN!" yazısı.
Future<void> _celebrate(BuildContext context, EmuCharacter c) {
  AppSettings.instance.tap();
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'yay',
    barrierColor: const Color(0xE6000000),
    transitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (ctx, _, _) => GestureDetector(
      onTap: () => Navigator.pop(ctx),
      child: Material(
        color: Colors.transparent,
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1100),
            curve: Curves.elasticOut,
            builder: (_, v, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.rotate(angle: (1 - v.clamp(0, 1)) * 6.28, child: Transform.scale(scale: v.clamp(0, 1.3), child: CheerAvatar(c, size: 200))),
                const SizedBox(height: 16),
                Opacity(
                  opacity: v.clamp(0, 1),
                  child: Text(L('ARTIK SENİN!'), style: const TextStyle(color: EmuColors.gold, fontSize: 36, fontWeight: FontWeight.w900, letterSpacing: 2, shadows: [Shadow(color: Color(0xFF7A4E08), offset: Offset(3, 3))])),
                ),
                const SizedBox(height: 6),
                Opacity(opacity: v.clamp(0, 1), child: Text(Lf('{0} seçildi, maçta onunla çıkacaksın.', {'0': c.name}), style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700))),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
