import 'dart:async';

import 'package:flutter/material.dart';

import '../widgets/ad_offer.dart';
import '../app/config.dart';
import '../app/theme.dart';
import '../core/outfit.dart';
import '../core/wallet.dart';
import '../l10n/lang.dart';
import '../widgets/character_avatar.dart';
import '../widgets/character_stage.dart';
import '../widgets/common.dart';
import '../widgets/pixel_dialog.dart';
import '../widgets/toast.dart';

/// Dolap: karakterine şapka, kolye, saat ve ayakkabı giydir.
class WardrobeScreen extends StatefulWidget {
  const WardrobeScreen({super.key});

  @override
  State<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends State<WardrobeScreen> {
  OutfitSlot _slot = OutfitSlot.hat;

  /// Denenen (henüz alınmamış olabilir) kombin.
  late Outfit _try = Outfit.mine;

  /// Az önce alınan parçanın mesajı: AL düğmesinin yerinde durur, kartları kapatmaz.
  String? _bought;
  Timer? _hide;

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  static String _slotName(OutfitSlot s) => switch (s) {
    OutfitSlot.hat => L('Şapka'),
    OutfitSlot.glasses => L('Gözlük'),
    OutfitSlot.neck => L('Kolye'),
    OutfitSlot.watch => L('Saat'),
    OutfitSlot.shoes => L('Ayakkabı'),
  };

  void _tap(OutfitItem i) {
    AppSettings.instance.tap();
    setState(() => _try = _try[i.slot]?.id == i.id ? _try.without(i.slot) : _try.wear(i));
    if (Wardrobe.instance.owns(i)) {
      _try[i.slot] == null ? Wardrobe.instance.takeOff(i.slot) : Wardrobe.instance.wear(i);
    }
  }

  void _buy(OutfitItem i) {
    if (Wardrobe.instance.buy(i)) {
      _say(Lf('{0} giyildi', {'0': L(i.trName)}));
    } else {
      showGemShort(context, Wardrobe.instance.priceOf(i));
    }
  }

  void _say(String t) {
    setState(() => _bought = t);
    _hide?.cancel();
    _hide = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _bought = null);
    });
  }

  void _wearAll(Outfit o) {
    AppSettings.instance.tap();
    Wardrobe.instance.wearAll(o);
    setState(() => _try = Outfit.mine);
  }

  /// Boş kombin düğmesi giyileni kaydeder, dolu olan giydirir; uzun basınca üstüne yazar.
  void _combo(int k, {bool save = false}) {
    final w = Wardrobe.instance;
    final c = w.combo(k);
    if (c != null && !save) return _wearAll(c);
    AppSettings.instance.tap();
    if (Outfit.mine.isEmpty) return _say(L('Önce karakterine bir şey giydir.'));
    w.saveCombo(k, Outfit.mine);
    setState(() => _try = Outfit.mine);
    _say(Lf('Kombin {0} kaydedildi. Dokununca giyilir.', {'0': k + 1}));
  }

  Widget _round(Widget child, String tip, VoidCallback onTap, {VoidCallback? onHold, bool on = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Semantics(
      button: true,
      label: tip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onHold,
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0x66100C18),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: on ? EmuColors.gold : const Color(0x44FFFFFF), width: on ? 2 : 1.2),
          ),
          child: ExcludeSemantics(child: child),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final me = characterById(Wallet.instance.selected) ?? characters.first;
    final items = outfitShelf(_slot);
    final cur = _try[_slot];
    final w = Wardrobe.instance;
    return ListenableBuilder(
      listenable: Wallet.instance,
      builder: (context, _) => Scaffold(
        backgroundColor: const Color(0xFF100C18),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(L('Dolap')),
          actions: [
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text('💎 ${Wallet.instance.gems}', style: const TextStyle(fontSize: 18, color: EmuColors.gold)),
              ),
            ),
          ],
        ),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(center: Alignment(0, -0.75), radius: 1.1, colors: [Color(0xFF2E2350), Color(0xFF100C18)]),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                Stack(
                  children: [
                    CharacterStage(height: 230, bump: _try, child: CharacterAvatar(me, size: 185, fps: 60, outfit: _try)),
                    // Solda rastgele giydir ve hepsini çıkar, sağda üç kombin.
                    Positioned(
                      left: 14,
                      bottom: 34,
                      child: Column(
                        children: [
                          _round(const Icon(Icons.casino_rounded, color: EmuColors.gold, size: 24), L('Rastgele giydir'), () => _wearAll(w.randomOutfit())),
                          _round(const Icon(Icons.checkroom_rounded, color: Colors.white70, size: 24), L('Hepsini çıkar'), () => _wearAll(const Outfit())),
                        ],
                      ),
                    ),
                    Positioned(
                      right: 14,
                      bottom: 12,
                      child: Column(
                        children: [
                          for (var k = 0; k < Wardrobe.comboCount; k++)
                            _round(
                              w.combo(k) == null
                                  ? const Icon(Icons.add_rounded, color: Colors.white54, size: 22)
                                  : CharacterAvatar(me, size: 38, animate: false, aura: false, outfit: w.combo(k)),
                              Lf('Kombin {0}', {'0': k + 1}),
                              () => _combo(k),
                              onHold: () => _combo(k, save: true),
                              on: w.combo(k) != null && w.combo(k) == Outfit.mine,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: PillChoice<OutfitSlot>(
                    values: OutfitSlot.values,
                    labelOf: _slotName,
                    selected: _slot,
                    onChanged: (s) => setState(() => _slot = s),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 130,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.78,
                    ),
                    itemCount: items.length,
                    itemBuilder: (_, k) {
                      final i = items[k];
                      final on = cur?.id == i.id;
                      final own = w.owns(i);
                      return Semantics(
                        button: true,
                        selected: on,
                        label: L(i.trName),
                        child: GestureDetector(
                          onTap: () => _tap(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: on ? const [Color(0xFF4A3A16), Color(0xFF2A2010)] : const [Color(0xFF2C2440), Color(0xFF1C1729)],
                              ),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: on ? EmuColors.gold : const Color(0x33FFFFFF), width: on ? 2.5 : 1),
                              boxShadow: on ? const [BoxShadow(color: Color(0x66F2C14E), blurRadius: 12)] : null,
                            ),
                            padding: const EdgeInsets.all(6),
                            child: Column(
                              children: [
                                Expanded(
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: FittedBox(
                                          child: SizedBox.square(
                                            dimension: 90,
                                            // Uzun şapkaların tepesi kartın içinde kalsın.
                                            child: Align(alignment: Alignment.bottomCenter, child: CharacterAvatar(me, size: i.slot == OutfitSlot.hat ? 76 : 90, animate: false, aura: false, outfit: Outfit({i.slot: i}))),
                                          ),
                                        ),
                                      ),
                                      if (!own && (i.isNew || w.priceOf(i) < i.price))
                                        Positioned(
                                          top: 0,
                                          left: 0,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                            decoration: BoxDecoration(color: w.priceOf(i) < i.price ? const Color(0xFF1F9D57) : const Color(0xFFE8345E), borderRadius: BorderRadius.circular(5)),
                                            child: Text(w.priceOf(i) < i.price ? '-%${DailyDeal.percent}' : L('YENİ'), style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Colors.white)),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Text(
                                  L(i.trName),
                                  maxLines: 2,
                                  textAlign: TextAlign.center,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11, height: 1.1),
                                ),
                                const SizedBox(height: 2),
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      if (!own && w.priceOf(i) < i.price)
                                        TextSpan(text: '${i.price} ', style: const TextStyle(color: Colors.white54, decoration: TextDecoration.lineThrough)),
                                      TextSpan(
                                        text: on && own
                                            ? L('Giyili')
                                            : own
                                            ? L('Sende')
                                            : '💎 ${w.priceOf(i)}',
                                      ),
                                    ],
                                  ),
                                  style: TextStyle(fontSize: 12, color: own ? const Color(0xFF8BE08B) : EmuColors.gold),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (cur != null && !w.owns(cur))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Row(
                      children: [
                        // Denenen parçadan vazgeç: üstündeki kombine döner.
                        TextButton(
                          onPressed: () {
                            AppSettings.instance.tap();
                            final worn = Outfit.mine[cur.slot];
                            setState(() => _try = worn == null ? _try.without(cur.slot) : _try.wear(worn));
                          },
                          child: Text(L('Vazgeç'), style: const TextStyle(color: Colors.white70, fontSize: 16)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: PxFilledButton(
                            onPressed: Wallet.instance.gems >= w.priceOf(cur) ? () => _buy(cur) : null,
                            child: Text(Lf('{0} al · 💎 {1}', {'0': L(cur.trName), '1': '${w.priceOf(cur)}'})),
                          ),
                        ),
                      ],
                    ),
                  )
                else if (_bought case final msg?)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Semantics(liveRegion: true, child: emuSnackBody(msg, error: false)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
