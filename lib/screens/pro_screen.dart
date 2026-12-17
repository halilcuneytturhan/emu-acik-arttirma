import '../l10n/lang.dart';
import 'package:flutter/material.dart';
import '../widgets/game_tutorial.dart' show PixelCloseButton;

import '../app/theme.dart';
import '../core/store.dart';
import '../core/wallet.dart';
import '../legal/legal_screens.dart';
import '../legal/legal_texts.dart';
import '../widgets/character_avatar.dart';
import '../widgets/sprites.dart';
import '../widgets/toast.dart';

/// EMU Pro abonelik ekranı: tam sayfa, planlar ve tek büyük "Abone ol".
Future<void> showPro(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const ProScreen()));

class _Plan {
  const _Plan(this.id, this.title, this.per);
  final String id, title, per;
}

// Fiyat, indirim ve notlar yalnızca mağazadan gelen fiyatlarla gösterilir
// (mağaza yüklenemezse fiyat yerine "—").
List<_Plan> get _plans => [
  _Plan(Store.proWeekly, L('Haftalık'), L('/ hafta')),
  _Plan(Store.proMonthly, L('Aylık'), L('/ ay')),
  _Plan(Store.proYearly, L('Yıllık'), L('/ yıl')),
];

class ProScreen extends StatefulWidget {
  const ProScreen({super.key});

  @override
  State<ProScreen> createState() => _ProScreenState();
}

Map<String, String> get _renew => {
  Store.proWeekly: L('Her hafta yenilenir'),
  Store.proMonthly: L('Her ay yenilenir'),
  Store.proYearly: L('Her yıl yenilenir'),
};

class _ProScreenState extends State<ProScreen> {
  String _sel = Store.proYearly;
  final _store = Store.instance;

  @override
  void initState() {
    super.initState();
    _store.message = null;
    _store.addListener(_onStore);
  }

  @override
  void dispose() {
    _store.removeListener(_onStore);
    super.dispose();
  }

  void _onStore() {
    if (!mounted) return;
    final m = _store.message;
    if (m != null) {
      _store.message = null;
      ScaffoldMessenger.of(context).showSnackBar(emuSnack(m));
    }
    setState(() {});
  }

  void _subscribe() => _store.buy(_sel);

  @override
  Widget build(BuildContext context) {
    final legend = [
      for (final c in characters)
        if (c.pack.pro) c,
    ];
    final pro = Wallet.instance.pro;
    return Scaffold(
      backgroundColor: const Color(0xFF14080C),
      body: Stack(
        children: [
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
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: PixelCloseButton(onTap: () => Navigator.pop(context)),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    children: [
                      // Kompakt başlık: efsane karakterler + logo, fiyatlar ilk ekranda görünsün.
                      FittedBox(fit: BoxFit.scaleDown, child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // EMU PRO yazısı iki efsane karakterin ortasında.
                          if (legend.isNotEmpty) CharacterAvatar(legend.first, size: 56),
                          const SizedBox(width: 12),
                          PixelText(L('EMU PRO'), height: 34),
                          const SizedBox(width: 12),
                          if (legend.length > 1) CharacterAvatar(legend[1], size: 56),
                        ],
                      )),
                      const SizedBox(height: 14),
                      Text(
                        pro ? L('Pro üyeliğin aktif') : L('Planını seç'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _headline(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: EmuColors.gold, fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 18),
                      if (pro)
                        const _ActiveBadge()
                      else
                        for (final p in _plans)
                          _PlanTile(plan: p, selected: _sel == p.id, onTap: () => setState(() => _sel = p.id)),
                      const SizedBox(height: 14),
                      Text(
                        L('Tüm planlarda'),
                        style: TextStyle(
                          color: Color(0xB3FFFFFF),
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _Perk('bolt', L('Sınırsız jeton'), L('Jeton beklemeden istediğin kadar maç')),
                      _Perk('block', L('Reklamsız'), L('Maç sonlarında reklam yok')),
                      _Perk('wheel', L('Günde 2 çark'), L('Her gün iki kez ücretsiz çevir')),
                      _Perk('crown', L('Efsane karakter seti'), L('Kral Emu ve Gece, altın parıltılarla')),
                      _Perk('coin', L('Kendi paranı yarat'), L('EMU yerine kendi para adın: "Kemal Lirası" gibi')),
                      _Perk('shield', L('Kendi formanı tasarla'), L('Renk, desen ve numarayla sana özel forma')),
                    ],
                  ),
                ),
                if (!pro)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 8, 22, 4),
                    child: SizedBox(
                      width: double.infinity,
                      height: 58,
                      child: FilledButton(
                        onPressed: _store.busy ? null : _subscribe,
                        style: FilledButton.styleFrom(
                          backgroundColor: EmuColors.gold,
                          foregroundColor: EmuColors.onGold,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        ),
                        child: _store.busy
                            ? SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(strokeWidth: 3, color: EmuColors.onGold),
                              )
                            : Text(
                                L('ABONE OL'),
                                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: 1.5),
                              ),
                      ),
                    ),
                  ),
                if (!pro)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 30),
                    child: Text(
                      L('Ödeme, satın alma onaylandığında Apple Kimliğinden / Google hesabından alınır. Abonelik, dönem bitiminden en az 24 saat önce iptal edilmezse aynı süre ve fiyatla otomatik yenilenir. Aboneliğini mağaza hesabının Abonelikler bölümünden yönetebilir ve iptal edebilirsin.'),
                      textAlign: TextAlign.center,
                      // Abonelik açıklaması yasal metin: okunaklı normal yazı.
                      style: TextStyle(color: Color(0x80FFFFFF), fontSize: 11.5).merge(legalTextStyle),
                    ),
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _Link(L('Geri yükle'), _store.restore),
                    const Text('·', style: TextStyle(color: Color(0x66FFFFFF))),
                    _Link(L('Koşullar'), () => LegalDocumentScreen.open(context, termsOfUse)),
                    const Text('·', style: TextStyle(color: Color(0x66FFFFFF))),
                    _Link(L('Gizlilik'), () => LegalDocumentScreen.open(context, privacyPolicy)),
                  ],
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Perk extends StatelessWidget {
  const _Perk(this.sprite, this.title, this.subtitle);
  final String sprite, title, subtitle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(12)),
          child: Center(child: Sprite(sprite, size: 32, cells: 16, shadow: false)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white),
              ),
              Text(subtitle, style: const TextStyle(fontSize: 13, color: Color(0x99FFFFFF))),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Üstteki avantaj cümlesi: mağaza fiyatı varsa yıllığın aylık karşılığı.
String _headline() {
  final st = Store.instance;
  final y = st.rawPrice(Store.proYearly), m = st.rawPrice(Store.proMonthly);
  if (y != null && m != null && y < m * 12) {
    final pct = (100 * (1 - y / (m * 12))).round();
    return Lf('En avantajlısı Yıllık: ayda {0}, aylığa göre %{1} tasarruf', {'0': _fmt(y / 12, st.currency(Store.proYearly)), '1': pct});
  }
  return L('İstediğin zaman iptal edebilirsin');
}

String _fmt(double v, String cur) => '$cur${v.toStringAsFixed(2).replaceAll('.', ',')}';

/// Notlar mağaza fiyatlarından hesaplanır; yüklenmediyse örnek metin.
String? _note(_Plan p) {
  final st = Store.instance;
  final w = st.rawPrice(Store.proWeekly), m = st.rawPrice(Store.proMonthly), y = st.rawPrice(Store.proYearly);
  if (w == null || m == null || y == null) return null;
  if (p.id == Store.proMonthly) {
    final pct = (100 * (1 - m / (w * 52 / 12))).round();
    return pct > 0 ? Lf('Haftalığa göre %{0} ucuz', {'0': pct}) : null;
  }
  if (p.id == Store.proYearly) return Lf('Ayda yalnızca {0}', {'0': _fmt(y / 12, st.currency(p.id))});
  return null;
}

String? _badge(_Plan p) {
  final st = Store.instance;
  final m = st.rawPrice(Store.proMonthly), y = st.rawPrice(Store.proYearly);
  if (p.id != Store.proYearly) return null;
  if (m == null || y == null) return null;
  final pct = (100 * (1 - y / (m * 12))).round();
  return pct > 0 ? Lf('%{0} İNDİRİM', {'0': pct}) : L('EN AVANTAJLI');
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
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              color: selected ? const Color(0x33E6B53A) : const Color(0x14FFFFFF),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? EmuColors.gold : const Color(0x26FFFFFF),
                width: selected ? 2.5 : 1.5,
              ),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? EmuColors.gold : Colors.transparent,
                    border: Border.all(color: selected ? EmuColors.gold : const Color(0x66FFFFFF), width: 2),
                  ),
                  child: selected ? Icon(Icons.check_rounded, size: 15, color: EmuColors.onGold) : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan.title,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                      Text(_renew[plan.id]!, style: const TextStyle(fontSize: 11.5, color: Color(0x80FFFFFF))),
                      if (_note(plan) != null)
                        Text(
                          _note(plan)!,
                          style: const TextStyle(fontSize: 12.5, color: EmuColors.gold, fontWeight: FontWeight.w700),
                        ),
                    ],
                  ),
                ),
                Text(
                  Store.instance.displayPrice(plan.id),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white),
                ),
                const SizedBox(width: 4),
                Text(plan.per, style: const TextStyle(fontSize: 12, color: Color(0x99FFFFFF))),
              ],
            ),
          ),
          if (_badge(plan) != null)
            Positioned(
              right: 14,
              top: -10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: EmuColors.gold, borderRadius: BorderRadius.circular(8)),
                child: Text(
                  _badge(plan)!,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                    color: EmuColors.onGold,
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _ActiveBadge extends StatelessWidget {
  const _ActiveBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: const Color(0x33E6B53A), borderRadius: BorderRadius.circular(16)),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Sprite('crown', size: 28, cells: 16, shadow: false),
        SizedBox(width: 10),
        Text(
          L('Pro üyeliğin aktif'),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: EmuColors.gold),
        ),
      ],
    ),
  );
}

class _Link extends StatelessWidget {
  const _Link(this.text, this.onTap);
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      foregroundColor: const Color(0x99FFFFFF),
      padding: const EdgeInsets.symmetric(horizontal: 8),
    ),
    child: Text(text, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
  );
}
