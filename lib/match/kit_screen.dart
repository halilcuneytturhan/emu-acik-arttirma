import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import '../core/wallet.dart';
import '../screens/pro_screen.dart';
import '../widgets/sprites.dart';
import 'kit.dart';
import '../widgets/toast.dart';

Future<void> showKitDesigner(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const KitScreen()));

const _bg = Color(0xFF0B0A0E);
const _panel = Color(0xFF15141A);
const _line = Color(0x1FFFFFFF);
const _gold = Color(0xFFE6B53A);

/// Hazır kombinasyonlar: tek dokunuşla başlangıç noktası.
List<(String, Kit)> get _presets => <(String, Kit)>[
  (
    L('Altın Gece'),
    Kit(
      primary: Color(0xFF0C0C0F),
      secondary: Color(0xFFE6B53A),
      pattern: KitPattern.pinstripe,
      number: Color(0xFFE6B53A),
    ),
  ),
  (
    L('Ateş'),
    Kit(primary: Color(0xFFD7262E), secondary: Color(0xFFFFE15A), pattern: KitPattern.halves, number: Colors.white),
  ),
  (
    L('Okyanus'),
    Kit(primary: Color(0xFF1F4FD1), secondary: Color(0xFFF4F4F6), pattern: KitPattern.stripes, number: Colors.white),
  ),
  (
    L('Orman'),
    Kit(primary: Color(0xFF0B5E36), secondary: Color(0xFFF4F4F6), pattern: KitPattern.hoops, number: Colors.white),
  ),
  (
    L('Şimşek'),
    Kit(primary: Color(0xFFF4F4F6), secondary: Color(0xFF7B3FD0), pattern: KitPattern.sash, number: Color(0xFF7B3FD0)),
  ),
  (
    L('Gün Batımı'),
    Kit(primary: Color(0xFFF08A24), secondary: Color(0xFF8E1B2B), pattern: KitPattern.checker, number: Colors.white),
  ),
];

/// Forma tasarımı. Herkes deneyebilir; kaydedip maçta giymek Pro'ya özel.
class KitScreen extends StatefulWidget {
  const KitScreen({super.key});

  @override
  State<KitScreen> createState() => _KitScreenState();
}

class _KitScreenState extends State<KitScreen> {
  late Kit _kit = KitStore.instance.saved ?? _presets.first.$2;
  int _tab = 0;

  void _save() {
    if (!Wallet.instance.pro) {
      showPro(context);
      return;
    }
    KitStore.instance.saved = _kit;
    ScaffoldMessenger.of(context)
        .showSnackBar(emuSnack(L('Forman kaydedildi. Maçta bununla çıkacaksın!')));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final pro = Wallet.instance.pro;
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        title: Text(L('FORMANI TASARLA'), style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Önizleme
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
              child: Container(
                height: 210,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const RadialGradient(colors: [Color(0xFF2E7F40), Color(0xFF0F2E19)], radius: 0.95),
                  border: Border.all(color: _line),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: CustomPaint(
                        size: const Size(170, 176),
                        painter: _ShirtPainter(_kit, number: '10'),
                      ),
                    ),
                    Positioned(
                      left: 14,
                      bottom: 12,
                      child: Text(
                        L(kitPatternNames[_kit.pattern]!).toUpperCase(),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2,
                          color: Color(0xAAFFFFFF),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Hazır formalar
            SizedBox(
              height: 86,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
                itemCount: _presets.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final (name, k) = _presets[i];
                  final on = k.encode() == _kit.encode();
                  return GestureDetector(
                    onTap: () => setState(() => _kit = k),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 64,
                      decoration: BoxDecoration(
                        color: _panel,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: on ? _gold : _line, width: on ? 2 : 1),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CustomPaint(size: const Size(30, 30), painter: _ShirtPainter(k)),
                          const SizedBox(height: 4),
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xCCFFFFFF),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            // Sekmeler
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
              child: Container(
                height: 42,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: _panel,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _line),
                ),
                child: Row(
                  children: [
                    for (final (i, label) in [(0, L('Renkler')), (1, L('Desen')), (2, L('Numara'))])
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _tab = i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _tab == i ? _gold : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              label,
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 13.5,
                                color: _tab == i ? const Color(0xFF15110A) : const Color(0xB3FFFFFF),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: KeyedSubtree(
                  key: ValueKey(_tab),
                  child: switch (_tab) {
                    0 => ListView(
                      padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
                      children: [
                        _ColorRow(
                          label: L('Ana renk'),
                          value: _kit.primary,
                          onPick: (c) => setState(() {
                            // Ana renk ikinci renge/numaraya benzerse onları otomatik ayır.
                            var k = _kit.copyWith(primary: c);
                            if (kitColorsClash(c, k.secondary)) k = k.copyWith(secondary: contrastingKitColor([c]));
                            if (kitColorsClash(c, k.number))
                              k = k.copyWith(number: contrastingKitColor([c, k.secondary]));
                            _kit = k;
                          }),
                        ),
                        const SizedBox(height: 14),
                        _ColorRow(
                          label: L('İkinci renk'),
                          value: _kit.secondary,
                          blocked: (c) => kitColorsClash(c, _kit.primary),
                          onPick: (c) => setState(() => _kit = _kit.copyWith(secondary: c)),
                        ),
                      ],
                    ),
                    1 => GridView.count(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                      crossAxisCount: 4,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.82,
                      children: [
                        for (final p in KitPattern.values)
                          _PatternTile(
                            kit: _kit.copyWith(pattern: p),
                            label: L(kitPatternNames[p]!),
                            selected: _kit.pattern == p,
                            onTap: () => setState(() => _kit = _kit.copyWith(pattern: p)),
                          ),
                      ],
                    ),
                    _ => ListView(
                      padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
                      children: [
                        _ColorRow(
                          label: L('Numara rengi'),
                          value: _kit.number,
                          blocked: (c) => kitColorsClash(c, _kit.primary),
                          onPick: (c) => setState(() => _kit = _kit.copyWith(number: c)),
                        ),
                      ],
                    ),
                  },
                ),
              ),
            ),
            // Kaydet
            Container(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: _line)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!pro)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Sprite('crown', size: 18, cells: 16),
                          SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              "Formayı maçta giymek EMU Pro'ya özel",
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xB3FFFFFF)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: _gold,
                      foregroundColor: const Color(0xFF15110A),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: _save,
                    child: Text(
                      pro ? L('Formayı kaydet') : L('Pro ile aç'),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                    ),
                  ),
                  if (pro && KitStore.instance.saved != null)
                    TextButton(
                      onPressed: () {
                        KitStore.instance.saved = null;
                        Navigator.pop(context);
                      },
                      child: Text(L('Varsayılan formaya dön')),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Başlık + yatay kayan yuvarlak renk seçici.
class _ColorRow extends StatelessWidget {
  const _ColorRow({required this.label, required this.value, required this.onPick, this.blocked});
  final String label;
  final Color value;
  final ValueChanged<Color> onPick;

  /// Ana renge çok benzeyen renkler seçilemez (soluk ve çizili görünür).
  final bool Function(Color)? blocked;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Row(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white),
            ),
            const Spacer(),
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: value,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white54),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      SizedBox(
        height: 48,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          itemCount: kitColors.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (_, i) {
            final c = kitColors[i];
            final on = c.toARGB32() == value.toARGB32();
            final off = !on && (blocked?.call(c) ?? false);
            return GestureDetector(
              onTap: off ? null : () => onPick(c),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 44,
                height: 44,
                padding: EdgeInsets.all(on ? 3 : 0),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: on ? Colors.white : Colors.transparent, width: 2),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: off ? c.withValues(alpha: 0.18) : c,
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0x33FFFFFF)),
                  ),
                  child: off
                      ? const Icon(Icons.block_rounded, size: 18, color: Color(0x66FFFFFF))
                      : on
                      ? Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: c.computeLuminance() > 0.5 ? const Color(0xFF15110A) : Colors.white,
                        )
                      : null,
                ),
              ),
            );
          },
        ),
      ),
    ],
  );
}

class _PatternTile extends StatelessWidget {
  const _PatternTile({required this.kit, required this.label, required this.selected, required this.onTap});
  final Kit kit;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: selected ? _gold : _line, width: selected ? 2 : 1),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CustomPaint(size: const Size(40, 40), painter: _ShirtPainter(kit)),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : const Color(0xAAFFFFFF),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ShirtPainter extends CustomPainter {
  _ShirtPainter(this.kit, {this.number});
  final Kit kit;
  final String? number;
  @override
  void paint(Canvas canvas, Size size) => kit.paintShirt(canvas, Offset.zero & size, numberText: number);
  @override
  bool shouldRepaint(_ShirtPainter o) => o.kit.encode() != kit.encode() || o.number != number;
}

/// Küçük forma rozeti (sonuç ekranındaki düğmede).
class KitBadge extends StatelessWidget {
  const KitBadge({super.key, this.size = 26});
  final double size;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: KitStore.instance,
    builder: (_, _) => CustomPaint(
      size: Size(size, size),
      painter: _ShirtPainter(KitStore.instance.saved ?? Kit.plain(const Color(0xFFE6B53A))),
    ),
  );
}
