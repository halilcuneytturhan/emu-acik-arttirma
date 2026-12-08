import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/store.dart';
import '../core/wallet.dart';
import '../widgets/character_avatar.dart';
import '../widgets/sprites.dart';
import 'pro_screen.dart';
import 'profile_screen.dart';

void _snack(BuildContext context, String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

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
  final _store = Store.instance;

  @override
  void initState() {
    super.initState();
    _store.addListener(_onStore);
  }

  @override
  void dispose() {
    _store.removeListener(_onStore);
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

  Future<void> _buy(String id) => _store.buy(id);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Wallet.instance,
    builder: (context, _) {
      final w = Wallet.instance;
      final sellable = characters.where((c) => Wallet.characterPrice(c) > 0).toList();
      return Scaffold(
        backgroundColor: EmuColors.page,
        appBar: AppBar(
          backgroundColor: EmuColors.page,
          title: const Text('MAĞAZA', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3)),
          centerTitle: true,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Row(
                children: [
                  const Sprite('gem', size: 22, cells: 16),
                  const SizedBox(width: 4),
                  Text('${w.gems}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            const _Title('ELMAS'),
            if (!_store.available)
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Text(
                  'Mağazaya şu an bağlanılamadı. Elmasları günlük çark ve galibiyetlerle de kazanabilirsin.',
                  style: TextStyle(color: Color(0x99FFFFFF), fontSize: 12.5),
                ),
              ),
            Row(
              children: [
                for (final e in Store.gemBundles.entries)
                  Expanded(
                    child: _GemCard(
                      gems: e.value,
                      price: _store.price(e.key),
                      onTap: _store.busy ? null : () => _buy(e.key),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            const _Title('JETON'),
            _Row(
              leading: const Sprite('bolt', size: 30, cells: 16),
              title: '1 jeton',
              subtitle: 'Her maç 1 jeton · Jetonun: ${w.pro ? '∞' : w.tokens}',
              action: '${Wallet.gemsPerToken} elmas',
              onTap: () {
                if (!w.buyTokenWithGems()) _snack(context, 'Yeterli elmasın yok (${w.gems}/${Wallet.gemsPerToken}).');
              },
            ),
            const SizedBox(height: 22),
            const _Title('KARAKTERLER'),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.62,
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
            const SizedBox(height: 22),
            const _Title('SETLER'),
            for (final p in packs.where((p) => p.price > 0 || p.pro))
              _Row(
                leading: SizedBox(
                  width: 44,
                  child: CharacterAvatar(
                    characters.firstWhere((c) => c.pack == p),
                    size: 40,
                    animate: false,
                    aura: false,
                  ),
                ),
                title: '${p.name} seti',
                subtitle: p.tagline,
                action: w.ownsPack(p) ? 'Senin' : (p.pro ? 'Pro' : '${p.price} elmas'),
                onTap: () => showPackSheet(context, p),
              ),
            const SizedBox(height: 22),
            const _Title('EMU PRO'),
            _Row(
              leading: const PixelIcon(Icons.workspace_premium_rounded, color: EmuColors.gold, size: 30),
              title: 'EMU Pro',
              subtitle: 'Sınırsız jeton, günde 2 çark, Efsane seti, özel forma',
              action: w.pro ? 'Aktif' : 'İncele',
              onTap: () => showPro(context),
            ),
            Center(
              child: TextButton(
                onPressed: _store.busy ? null : _store.restore,
                child: const Text('Satın alımları geri yükle'),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 3, color: EmuColors.gold),
    ),
  );
}

class _GemCard extends StatelessWidget {
  const _GemCard({required this.gems, required this.price, required this.onTap});
  final int gems;
  final String? price;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: price == null ? null : onTap,
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1F3A55), Color(0xFF14202E)],
        ),
        border: Border.all(color: const Color(0x667FD8FF), width: 1.3),
      ),
      child: Column(
        children: [
          Sprite('gem', size: gems >= 400 ? 44 : (gems >= 150 ? 38 : 32), cells: 16),
          const SizedBox(height: 6),
          Text('$gems', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const Text(
            'elmas',
            style: TextStyle(fontSize: 11.5, color: Color(0xB3FFFFFF), fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: price == null ? const Color(0x22FFFFFF) : const Color(0xFF7FD8FF),
            ),
            child: Text(
              price ?? '—',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: price == null ? const Color(0x88FFFFFF) : const Color(0xFF0E1A26),
              ),
            ),
          ),
        ],
      ),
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
      height: 28,
      margin: const EdgeInsets.only(top: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        gradient: gold ? const LinearGradient(colors: [Color(0xFFF3CF5E), Color(0xFFD9A12A)]) : null,
        color: gold ? null : const Color(0x22FFFFFF),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (gem) ...[const Sprite('gem', size: 14, cells: 16, shadow: false), const SizedBox(width: 4)],
          Text(
            text,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: gold ? EmuColors.bordoDark : Colors.white,
            ),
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
        borderRadius: BorderRadius.circular(18),
        color: Color.lerp(col, Colors.black, 0.78),
        border: Border.all(color: selected ? EmuColors.gold : col.withValues(alpha: 0.5), width: selected ? 2 : 1.2),
      ),
      child: Column(
        children: [
          Expanded(child: Center(child: CharacterAvatar(character, size: 62, animate: false))),
          Text(character.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
          Text(
            character.pack.name,
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color.lerp(col, Colors.white, 0.5)),
          ),
          if (owned)
            _btn(selected ? 'Seçili' : 'Seç', selected ? null : onSelect, gold: !selected)
          else ...[
            _btn('$gemPrice', onGems, gem: true),
            // Para ile satış yalnızca ürün mağazada yüklendiyse görünür.
            if (moneyPrice != null) _btn(moneyPrice!, onMoney, gold: true),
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
  final String title, subtitle, action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          leading,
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
          FilledButton(onPressed: onTap, child: Text(action)),
        ],
      ),
    ),
  );
}
