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
      setState(() => _bought = Lf('{0} giyildi', {'0': L(i.trName)}));
      _hide?.cancel();
      _hide = Timer(const Duration(milliseconds: 2200), () {
        if (mounted) setState(() => _bought = null);
      });
    } else {
      showGemShort(context, i.price);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = characterById(Wallet.instance.selected) ?? characters.first;
    final items = outfitItems.where((i) => i.slot == _slot).toList();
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
                CharacterStage(height: 230, child: CharacterAvatar(me, size: 185, fps: 60, outfit: _try)),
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
                                  child: FittedBox(
                                    child: CharacterAvatar(me, size: 90, animate: false, aura: false, outfit: Outfit({i.slot: i})),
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
                                Text(
                                  on && own
                                      ? L('Giyili')
                                      : own
                                      ? L('Sende')
                                      : '💎 ${i.price}',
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
                    child: SizedBox(
                      width: double.infinity,
                      child: PxFilledButton(
                        onPressed: Wallet.instance.gems >= cur.price ? () => _buy(cur) : null,
                        child: Text(Lf('{0} al · 💎 {1}', {'0': L(cur.trName), '1': '${cur.price}'})),
                      ),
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
