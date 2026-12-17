import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../core/outfit.dart';
import '../core/wallet.dart';
import '../l10n/lang.dart';
import '../widgets/character_avatar.dart';
import '../widgets/common.dart';
import '../widgets/pixel_dialog.dart';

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
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Lf('{0} giyildi', {'0': L(i.trName)}))));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(L('Yeterli elmasın yok'))));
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
        appBar: AppBar(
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
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              const SizedBox(height: 8),
              CharacterAvatar(me, size: 200, outfit: _try),
              const SizedBox(height: 10),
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
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0x22FFFFFF),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: on ? EmuColors.gold : const Color(0x33FFFFFF), width: on ? 3 : 1.5),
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
                                on && own ? L('Giyili') : own ? L('Sende') : '💎 ${i.price}',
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
                ),
            ],
          ),
        ),
      ),
    );
  }
}
