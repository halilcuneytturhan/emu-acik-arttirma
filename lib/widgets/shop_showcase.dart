import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../core/outfit.dart';
import '../core/wallet.dart';
import '../l10n/lang.dart';
import 'ad_offer.dart';
import '../core/emu_moves.dart';
import 'character_avatar.dart';
import 'cheer_avatar.dart';
import 'game_tutorial.dart' show PixelPanelPainter;
import 'pixel_text.dart';
import 'sprites.dart';
import 'toast.dart';
import 'turntable.dart';

/// Karakter setinin piksel çerçeve rengi.
List<Color> packRamp(CharacterPack p) => switch (p.title) {
  _ when p == packForest => rampGreen,
  _ when p == packSpace => rampViolet,
  _ when p == packTreats => rampPink,
  _ when p == packOcean => rampBlue,
  _ when p == packLegend => rampGold,
  _ when p == packLimited => rampRed,
  _ when p == packOffer => rampOrange,
  _ => rampSteel,
};

/// Piksel fiyat / işlem çubuğu: altın satın alma, yeşil seçme.
class PriceBar extends StatelessWidget {
  const PriceBar({super.key, required this.label, this.gems, this.icon, this.ramp = rampGold, this.height = 40, this.fontSize = 15});
  final String label;
  final int? gems;
  final String? icon;
  final List<Color> ramp;
  final double height, fontSize;

  @override
  Widget build(BuildContext context) {
    final fg = ramp == rampGold ? const Color(0xFF2A1C00) : Colors.white;
    return CustomPaint(
      painter: PixelPanelPainter(2.5, ramp == rampGold ? EmuColors.gold : ramp[2], ramp, thin: true),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                if (icon != null) ...[Sprite(icon!, size: fontSize + 5, cells: 16, shadow: false), const SizedBox(width: 6)],
                if (label.isNotEmpty) Text(label, style: TextStyle(fontFamily: pixelFont, fontSize: fontSize, color: fg)),
                if (gems != null) ...[
                  if (label.isNotEmpty) const SizedBox(width: 8),
                  Sprite('gem', size: fontSize + 4, cells: 16, shadow: false),
                  const SizedBox(width: 4),
                  Text('$gems', style: TextStyle(fontFamily: pixelFont, fontSize: fontSize + 1, color: fg)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Mağazanın girişindeki vitrin: karakterin standın üstünde döner, alttaki
/// raftan seçilen parça ya da karakter hemen üstünde görünür.
class ShopShowcase extends StatefulWidget {
  const ShopShowcase({super.key, required this.onPro});
  final VoidCallback onPro;

  @override
  State<ShopShowcase> createState() => _ShopShowcaseState();
}

class _ShopShowcaseState extends State<ShopShowcase> {
  /// -1 günün fırsatı, 0 karakterler, 1..5 giyim yuvaları.
  int _tab = -1;
  OutfitItem? _item = DailyDeal.item;
  EmuCharacter? _char;

  /// Karakter standda sevincini yapıyor.
  bool _cheer = false;

  static const _tabs = [(-1, 'flame'), (0, 'c_legend'), (1, 'crown'), (2, 'eye'), (3, 'medal'), (4, 'clock'), (5, 'c_shoe')];

  static String _name(int t) => switch (t) {
    -1 => L('Günün fırsatı'),
    0 => L('Karakterler'),
    1 => L('Şapkalar'),
    2 => L('Gözlükler'),
    3 => L('Kolyeler'),
    4 => L('Saatler'),
    _ => L('Ayakkabılar'),
  };

  List<OutfitItem> _items(int t) => t == -1
      ? [DailyDeal.item, for (final i in outfitItems) if (i.isNew && i.id != DailyDeal.item.id) i]
      : outfitShelf(OutfitSlot.values[t - 1]);

  /// Önce sende olmayanlar; haftanın karakteri en başta.
  static List<EmuCharacter> _chars() {
    final w = Wallet.instance, week = limitedThisWeek().id;
    int key(EmuCharacter c) => w.owns(c.id) ? 2 : (c.id == week ? 0 : 1);
    final list = characters.where((c) => c.pack != packStarter).toList();
    return [for (var k = 0; k < 3; k++) for (final c in list) if (key(c) == k) c];
  }

  void _go(int t) {
    AppSettings.instance.tap();
    setState(() {
      _cheer = false;
      _tab = t;
      if (t == 0) {
        _char = _chars().first;
        _item = null;
      } else {
        final l = _items(t);
        _char = null;
        _item = l.firstWhere((i) => !Wardrobe.instance.owns(i), orElse: () => l.first);
      }
    });
  }

  void _buy() {
    AppSettings.instance.tap();
    final w = Wallet.instance, d = Wardrobe.instance;
    if (_item case final i?) {
      if (d.owns(i)) {
        Outfit.mine[i.slot]?.id == i.id ? d.takeOff(i.slot) : d.wear(i);
      } else if (d.buy(i)) {
        showEmuSnack(context, Lf('{0} artık senin!', {'0': L(i.trName)}));
      } else {
        showGemShort(context, d.priceOf(i));
      }
    } else if (_char case final c?) {
      if (w.owns(c.id)) {
        w.selected = c.id;
      } else if (c.pack.pro) {
        widget.onPro();
      } else if (w.buyWithGems(c)) {
        w.selected = c.id;
        showEmuSnack(context, Lf('{0} artık senin!', {'0': c.name}));
      } else {
        showGemShort(context, Wallet.shopGemPrice(c));
      }
    }
  }

  Widget _thumb({required Widget art, required bool on, required bool own, required int price, required bool pro, required String label, required VoidCallback onTap}) => Semantics(
    button: true,
    selected: on,
    label: label,
    child: GestureDetector(
      onTap: () {
        AppSettings.instance.tap();
        setState(onTap);
      },
      child: CustomPaint(
        painter: PixelPanelPainter(2, on ? const Color(0xFF4A3A16) : const Color(0xFF241D36), on ? rampGold : rampSteel, thin: true),
        child: SizedBox(
          width: 72,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(5, 6, 5, 6),
            child: Column(
              children: [
                Expanded(child: FittedBox(child: art)),
                const SizedBox(height: 2),
                SizedBox(
                  height: 16,
                  child: FittedBox(
                    child: Row(
                      children: [
                        if (!own && !pro) ...[const Sprite('gem', size: 13, cells: 16, shadow: false), const SizedBox(width: 3)],
                        Text(
                          own ? L('Senin') : (pro ? 'PRO' : '$price'),
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: own ? const Color(0xFF8BE08B) : EmuColors.gold),
                        ),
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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Wallet.instance,
    builder: (context, _) {
      final w = Wallet.instance, d = Wardrobe.instance;
      final me = characterById(w.selected) ?? characters.first;
      final item = _item, char = _char;
      final own = item != null ? d.owns(item) : w.owns(char!.id);
      final active = item != null ? Outfit.mine[item.slot]?.id == item.id : w.selected == char!.id;
      final pro = char?.pack.pro ?? false;
      final price = item != null ? d.priceOf(item) : Wallet.shopGemPrice(char!);
      final full = item?.price ?? price;
      final accent = char == null ? EmuColors.gold : Color(char.pack.color);
      return CustomPaint(
        painter: PixelPanelPainter(3, const Color(0xFF1A1428), rampGold),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Sekmeler: hepsi aynı anda görünür, vitrin yerinde kalır.
              Row(
                children: [
                  for (final (t, icon) in _tabs)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: t == _tab,
                        label: _name(t),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _go(t),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: CustomPaint(
                              painter: PixelPanelPainter(2, t == _tab ? EmuColors.gold : const Color(0xFF2C2440), t == _tab ? rampGold : rampSteel, thin: true),
                              child: SizedBox(height: 42, child: Center(child: Sprite(icon, size: 24, cells: 16, shadow: false))),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (_tab == -1 && item?.id != DailyDeal.item.id ? L('Yeni gelenler') : _name(_tab)).toUpperCase(),
                          style: const TextStyle(fontSize: 11.5, letterSpacing: 1.5, fontWeight: FontWeight.w900, color: Color(0xAAFFFFFF)),
                        ),
                        Text(
                          item != null ? L(item.trName) : char!.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: pixelFont, fontSize: 20, height: 1.2, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  if (!own && price < full)
                    CustomPaint(
                      painter: PixelPanelPainter(2, rampRed[2], rampRed, thin: true),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        child: Text('-%${DailyDeal.percent}', style: TextStyle(fontFamily: pixelFont, fontSize: 15, color: Colors.white)),
                      ),
                    ),
                ],
              ),
              SizedBox(
                height: 230,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (_cheer && char != null)
                      Center(child: CheerAvatar(char, size: 170, outfit: Outfit.mine))
                    else
                      Turntable(
                        subject: char != null ? TurnSubject.character(char, Outfit.mine) : TurnSubject.character(me, Outfit.mine.wear(item!)),
                        accent: accent,
                      ),
                    if (char != null)
                      Align(
                        alignment: Alignment.topRight,
                        child: Semantics(
                          button: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              AppSettings.instance.tap();
                              setState(() => _cheer = !_cheer);
                            },
                            child: CustomPaint(
                              painter: PixelPanelPainter(2, rampViolet[2], rampViolet, thin: true),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                child: Text(_cheer ? L('DÖNDÜR') : L('SEVİNCİ'), style: TextStyle(fontFamily: pixelFont, fontSize: 14, color: Colors.white)),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (_cheer && char != null)
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Text(L(EmuCheer.of(char).name), style: const TextStyle(color: Color(0xFFFFE07A), fontSize: 15, fontWeight: FontWeight.w900)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 92,
                child: ListView.separated(
                  key: ValueKey(_tab),
                  scrollDirection: Axis.horizontal,
                  itemCount: _tab == 0 ? _chars().length : _items(_tab).length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, k) {
                    if (_tab == 0) {
                      final c = _chars()[k];
                      return _thumb(
                        art: CharacterAvatar(c, size: 60, animate: false, aura: false),
                        on: c.id == char?.id,
                        own: w.owns(c.id),
                        price: Wallet.shopGemPrice(c),
                        pro: c.pack.pro,
                        label: c.name,
                        onTap: () {
                          _char = c;
                          _cheer = true;
                        },
                      );
                    }
                    final i = _items(_tab)[k];
                    return _thumb(
                      art: SizedBox.square(
                        dimension: 60,
                        child: Align(alignment: Alignment.bottomCenter, child: CharacterAvatar(me, size: i.slot == OutfitSlot.hat ? 50 : 60, animate: false, aura: false, outfit: Outfit({i.slot: i}))),
                      ),
                      on: i.id == item?.id,
                      own: d.owns(i),
                      price: d.priceOf(i),
                      pro: false,
                      label: L(i.trName),
                      onTap: () => _item = i,
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Semantics(
                button: true,
                child: GestureDetector(
                  onTap: active && char != null ? null : _buy,
                  child: PriceBar(
                    height: 50,
                    fontSize: 18,
                    ramp: own ? rampGreen : rampGold,
                    icon: pro && !own ? 'c_legend' : null,
                    gems: own || pro ? null : price,
                    label: own
                        ? (char != null ? (active ? L('SEÇİLİ ✓') : L('SEÇ')) : (active ? L('ÇIKAR') : L('GİY')))
                        : (pro ? L('Pro ile aç') : L('SATIN AL')),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
