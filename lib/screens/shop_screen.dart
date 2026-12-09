import 'dart:math';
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
      return Scaffold(
        backgroundColor: const Color(0xFF0B0A0F),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0B0A0F),
          surfaceTintColor: Colors.transparent,
          title: const Text('MAĞAZA', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 4, fontSize: 18)),
          centerTitle: true,
          actions: [
            Container(
              margin: const EdgeInsets.only(right: 14),
              padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
              decoration: BoxDecoration(
                color: const Color(0xFF1B2A44),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0x557FD8FF)),
              ),
              child: Row(
                children: [
                  const SpinningGem(size: 18),
                  const SizedBox(width: 5),
                  Text('${w.gems}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
          children: [
            // Pro: en üstte, premium afiş
            _ProBanner(active: w.pro, onTap: () => showPro(context)),
            const SizedBox(height: 26),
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
            const SizedBox(height: 26),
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
            const SizedBox(height: 26),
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
            const SizedBox(height: 26),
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
          const PixelIcon(Icons.workspace_premium_rounded, color: EmuColors.gold, size: 40),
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
        if (owned) ...[const Icon(Icons.check_rounded, size: 16, color: EmuColors.gold), const SizedBox(width: 4)],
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
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Container(
                width: widget.size * 1.5,
                height: widget.size * 1.5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [Color.fromRGBO(120, 170, 255, 0.28 + 0.25 * glow), const Color(0x00000000)],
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
                    child: Icon(Icons.auto_awesome, size: widget.size * 0.4, color: Colors.white),
                  ),
                ),
            ],
          ),
        );
      },
      child: gem,
    );
  }
}
