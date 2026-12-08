import 'package:flutter/material.dart';

import '../core/wallet.dart';
import '../screens/pro_screen.dart';
import '../widgets/sprites.dart';
import 'kit.dart';

Future<void> showKitDesigner(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const KitScreen()));

/// Forma tasarımı. Herkes deneyebilir; kaydedip maçta giymek Pro'ya özel.
class KitScreen extends StatefulWidget {
  const KitScreen({super.key});

  @override
  State<KitScreen> createState() => _KitScreenState();
}

class _KitScreenState extends State<KitScreen> {
  late Kit _kit = KitStore.instance.saved ??
      const Kit(
          primary: Color(0xFFE6B53A), secondary: Color(0xFF0C0C0F), pattern: KitPattern.stripes, number: Color(0xFF0C0C0F));

  void _save() {
    if (!Wallet.instance.pro) {
      showPro(context);
      return;
    }
    KitStore.instance.saved = _kit;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Forman kaydedildi. Maçta bununla çıkacaksın!')));
    Navigator.pop(context);
  }

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(t,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, letterSpacing: 2.5, color: Color(0xFFE6B53A))),
      );

  Widget _swatches(Color selected, ValueChanged<Color> onPick) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final c in kitColors)
          GestureDetector(
            onTap: () => setState(() => onPick(c)),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: c,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: c.toARGB32() == selected.toARGB32() ? Colors.white : const Color(0x33FFFFFF),
                    width: c.toARGB32() == selected.toARGB32() ? 3 : 1),
              ),
            ),
          ),
      ]);

  @override
  Widget build(BuildContext context) {
    final pro = Wallet.instance.pro;
    return Scaffold(
      backgroundColor: const Color(0xFF0B0A0E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B0A0E),
        title: const Text('FORMANI TASARLA', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(18, 4, 18, 18), children: [
              Container(
                height: 230,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const RadialGradient(colors: [Color(0xFF2B7A3B), Color(0xFF123A1E)], radius: 0.9),
                ),
                child: Center(
                  child: CustomPaint(size: const Size(180, 190), painter: _ShirtPainter(_kit)),
                ),
              ),
              _title('ANA RENK'),
              _swatches(_kit.primary, (c) => _kit = _kit.copyWith(primary: c)),
              _title('İKİNCİ RENK'),
              _swatches(_kit.secondary, (c) => _kit = _kit.copyWith(secondary: c)),
              _title('DESEN'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final p in KitPattern.values)
                  ChoiceChip(
                    label: Text(kitPatternNames[p]!, style: const TextStyle(fontWeight: FontWeight.w800)),
                    selected: _kit.pattern == p,
                    selectedColor: const Color(0x55E6B53A),
                    onSelected: (_) => setState(() => _kit = _kit.copyWith(pattern: p)),
                  ),
              ]),
              _title('NUMARA RENGİ'),
              _swatches(_kit.number, (c) => _kit = _kit.copyWith(number: c)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            child: Column(children: [
              if (!pro)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Sprite('crown', size: 20, cells: 16),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text('Formayı maçta giymek EMU Pro\'ya özel',
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xCCFFFFFF))),
                    ),
                  ]),
                ),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                onPressed: _save,
                child: Text(pro ? 'Formayı kaydet' : 'Pro ile aç',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              ),
              if (pro && KitStore.instance.saved != null)
                TextButton(
                  onPressed: () {
                    KitStore.instance.saved = null;
                    Navigator.pop(context);
                  },
                  child: const Text('Varsayılan formaya dön'),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _ShirtPainter extends CustomPainter {
  _ShirtPainter(this.kit);
  final Kit kit;
  @override
  void paint(Canvas canvas, Size size) => kit.paintShirt(canvas, Offset.zero & size, numberText: '10');
  @override
  bool shouldRepaint(_ShirtPainter o) => o.kit != kit;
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
