import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/wallet.dart';
import '../legal/legal_screens.dart';
import '../legal/legal_texts.dart';
import '../widgets/character_avatar.dart';
import '../widgets/sprites.dart';

/// EMU Pro abonelik ekranı: tam sayfa, planlar ve tek büyük "Abone ol".
Future<void> showPro(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => const ProScreen(),
    ));

class _Plan {
  const _Plan(this.id, this.title, this.price, this.per, {this.note, this.badge});
  final String id, title, price, per;
  final String? note, badge;
}

// Fiyatlar mağaza ürünleri bağlanınca mağazadan gelecek; şimdilik örnek.
const _plans = [
  _Plan('weekly', 'Haftalık', '₺29,99', '/ hafta'),
  _Plan('monthly', 'Aylık', '₺79,99', '/ ay', note: 'Haftalığa göre %38 ucuz'),
  _Plan('yearly', 'Yıllık', '₺399,99', '/ yıl', note: 'Ayda yalnızca ₺33,33', badge: '%58 İNDİRİM'),
];

class ProScreen extends StatefulWidget {
  const ProScreen({super.key});

  @override
  State<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends State<ProScreen> {
  String _sel = 'yearly';

  void _subscribe() {
    // Gerçek ödeme (App Store / Google Play) bağlanınca burada satın alma başlar.
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Abonelik çok yakında: mağaza ödemeleri henüz bağlanmadı.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final legend = [for (final c in characters) if (c.pack.pro) c];
    final pro = Wallet.instance.pro;
    return Scaffold(
      backgroundColor: const Color(0xFF14080C),
      body: Stack(children: [
        // Üstten altın ışık süzülen koyu arka plan.
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.75),
                radius: 1.1,
                colors: [Color(0xFF6B1A2C), Color(0xFF2A0D15), Color(0xFF14080C)],
                stops: [0, 0.5, 1],
              ),
            ),
          ),
        ),
        SafeArea(
          child: Column(children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: Color(0x99FFFFFF), size: 26),
              ),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.symmetric(horizontal: 22), children: [
                // Efsane karakterler vitrini
                SizedBox(
                  height: 120,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var i = 0; i < legend.length; i++)
                      Padding(
                        padding: EdgeInsets.only(top: i.isOdd ? 0 : 14, left: 6, right: 6),
                        child: CharacterAvatar(legend[i], size: i == 0 ? 104 : 86),
                      ),
                  ]),
                ),
                const SizedBox(height: 14),
                const Center(child: PixelText('EMU PRO', height: 44)),
                const SizedBox(height: 10),
                const Text(
                  'Sınırsız oyna, efsane karakterlerle öne çık.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xCCFFFFFF), fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 22),
                const _Perk('bolt', 'Sınırsız jeton', 'Jeton beklemeden istediğin kadar maç'),
                const _Perk('wheel', 'Günde 2 çark', 'Her gün iki kez ücretsiz çevir'),
                const _Perk('crown', 'Efsane karakter seti', 'Kral Emu ve Gece, altın parıltılarla'),
                const _Perk('block', 'Reklamsız', 'Hiç kesinti olmadan oyna'),
                const SizedBox(height: 18),
                if (pro)
                  const _ActiveBadge()
                else
                  for (final p in _plans)
                    _PlanTile(plan: p, selected: _sel == p.id, onTap: () => setState(() => _sel = p.id)),
              ]),
            ),
            if (!pro)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 4),
                child: SizedBox(
                  width: double.infinity,
                  height: 58,
                  child: FilledButton(
                    onPressed: _subscribe,
                    style: FilledButton.styleFrom(
                      backgroundColor: EmuColors.gold,
                      foregroundColor: EmuColors.bordoDark,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    child: const Text('ABONE OL',
                        style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                  ),
                ),
              ),
            if (!pro)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 30),
                child: Text(
                  'İstediğin zaman iptal et. Abonelik, iptal edilmezse dönem sonunda otomatik yenilenir.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0x80FFFFFF), fontSize: 11.5),
                ),
              ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _Link('Geri yükle', () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Geri yüklenecek satın alma bulunamadı.')),
                );
              }),
              const Text('·', style: TextStyle(color: Color(0x66FFFFFF))),
              _Link('Koşullar', () => LegalDocumentScreen.open(context, termsOfUse)),
              const Text('·', style: TextStyle(color: Color(0x66FFFFFF))),
              _Link('Gizlilik', () => LegalDocumentScreen.open(context, privacyPolicy)),
            ]),
            const SizedBox(height: 4),
          ]),
        ),
      ]),
    );
  }
}

class _Perk extends StatelessWidget {
  const _Perk(this.sprite, this.title, this.subtitle);
  final String sprite, title, subtitle;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(12)),
            child: Center(child: Sprite(sprite, size: 32, cells: 16, shadow: false)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)),
              Text(subtitle, style: const TextStyle(fontSize: 13, color: Color(0x99FFFFFF))),
            ]),
          ),
        ]),
      );
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({required this.plan, required this.selected, required this.onTap});
  final _Plan plan;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GestureDetector(
          onTap: onTap,
          child: Stack(clipBehavior: Clip.none, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                color: selected ? const Color(0x33E6B53A) : const Color(0x14FFFFFF),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: selected ? EmuColors.gold : const Color(0x26FFFFFF), width: selected ? 2.5 : 1.5),
              ),
              child: Row(children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? EmuColors.gold : Colors.transparent,
                    border: Border.all(color: selected ? EmuColors.gold : const Color(0x66FFFFFF), width: 2),
                  ),
                  child: selected ? const Icon(Icons.check_rounded, size: 15, color: EmuColors.bordoDark) : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(plan.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)),
                    if (plan.note != null)
                      Text(plan.note!, style: const TextStyle(fontSize: 12.5, color: EmuColors.gold, fontWeight: FontWeight.w700)),
                  ]),
                ),
                Text(plan.price, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white)),
                const SizedBox(width: 4),
                Text(plan.per, style: const TextStyle(fontSize: 12, color: Color(0x99FFFFFF))),
              ]),
            ),
            if (plan.badge != null)
              Positioned(
                right: 14,
                top: -10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: EmuColors.gold, borderRadius: BorderRadius.circular(8)),
                  child: Text(plan.badge!,
                      style: const TextStyle(
                          fontSize: 10.5, fontWeight: FontWeight.w900, letterSpacing: 0.8, color: EmuColors.bordoDark)),
                ),
              ),
          ]),
        ),
      );
}

class _ActiveBadge extends StatelessWidget {
  const _ActiveBadge();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: const Color(0x33E6B53A), borderRadius: BorderRadius.circular(16)),
        child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Sprite('crown', size: 28, cells: 16, shadow: false),
          SizedBox(width: 10),
          Text('Pro üyeliğin aktif', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: EmuColors.gold)),
        ]),
      );
}

class _Link extends StatelessWidget {
  const _Link(this.text, this.onTap);
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(foregroundColor: const Color(0x99FFFFFF), padding: const EdgeInsets.symmetric(horizontal: 8)),
        child: Text(text, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
      );
}
