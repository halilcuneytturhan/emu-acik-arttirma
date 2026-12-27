import 'package:flutter/material.dart';
import '../l10n/lang.dart';

import 'match_link.dart';

/// Çevrimiçi spor maçının kesin sonucu. Sonucu sunucuya bildirir ve
/// sunucudaki (ilk bildirilen) sonucu gösterir; böylece iki telefon da aynı
/// kazananı görür. [reason]: final (maç bitti), disconnect (bağlantı koptu,
/// o anki skor), noshow (rakip maça gelmedi, hükmen).
class OnlineVerdict extends StatefulWidget {
  const OnlineVerdict({super.key, required this.link, required this.mine, required this.theirs, required this.reason});

  final MatchLink link;
  final int mine, theirs;
  final String reason;

  @override
  State<OnlineVerdict> createState() => _OnlineVerdictState();
}

class _OnlineVerdictState extends State<OnlineVerdict> {
  (int, int, String)? _res;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _send();
  }

  Future<void> _send() async {
    setState(() => _failed = false);
    final r = await widget.link.settle(widget.mine, widget.theirs, widget.reason);
    if (!mounted) return;
    setState(() {
      _res = r;
      _failed = r == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = _res;
    final (a, b, why) = r ?? (widget.mine, widget.theirs, widget.reason);
    final title = a > b ? L('KAZANDIN!') : (a < b ? L('KAYBETTİN') : L('BERABERE'));
    final color = a > b ? const Color(0xFFFFE15A) : (a < b ? const Color(0xFFFF7A7A) : Colors.white);
    final note = switch (why) {
      'disconnect' => L('Bağlantı koptu ya da maçtan çıkıldı; maç erken bitti.'),
      'noshow' => L('Rakip maça gelmedi; hükmen sonuç.'),
      _ => L('Kesin sonuç iki telefonda da aynı.'),
    };
    return ColoredBox(
      color: const Color(0xF5000000),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (r == null && !_failed) ...[
                const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFFFFE15A))),
                const SizedBox(height: 14),
                Text(L('Sonuç kaydediliyor…'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
              ] else ...[
                Text(title, style: TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: color)),
                const SizedBox(height: 6),
                Text('$a – $b', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Colors.white)),
                const SizedBox(height: 10),
                Text(
                  _failed ? L('Sonuç sunucuya kaydedilemedi. Bu telefondaki skor gösteriliyor.') : note,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: Colors.white70),
                ),
                const SizedBox(height: 22),
                if (_failed) ...[
                  OutlinedButton(onPressed: _send, child: Text(L('Tekrar dene'))),
                  const SizedBox(height: 10),
                ],
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(200, 52)),
                  onPressed: () => Navigator.of(context).pop((a, b)),
                  child: Text(L('Tamam'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
