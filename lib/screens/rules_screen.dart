import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/currency.dart';
import '../modes/mode_scaffold.dart';
import '../widgets/common.dart';
import '../widgets/sprites.dart';

/// Nasıl oynanır: ana ekranla aynı zemin, kısa numaralı adımlar.
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key, required this.playerCount});
  final int playerCount;

  @override
  Widget build(BuildContext context) {
    final c = Currency.instance.amount;
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: homeTheme.bottom,
      body: TexturedSurface(
        theme: homeTheme,
        child: Column(
          children: [
            SizedBox(height: pad.top + 4),
            const ModeHeader(title: 'Nasıl oynanır?', subtitle: 'Açık artırmayla en güçlü 5\'liyi kur'),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 20 + pad.bottom),
                children: [
                  _Section(
                    icon: Icons.flag_rounded,
                    title: 'BAŞLANGIÇ',
                    steps: [
                      (
                        'Herkes ${c(20)} ile başlar',
                        'Her oyuncu 5 seçim yapar; ${playerCount * 5} seçenek sırayla satışa çıkar.',
                      ),
                      ('İlk açan rastgele', 'Sıra döner. Açan oyuncu ${c(1)} ile açar; süresinde teklif vermezse sıra geçer.'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _Section(
                    icon: Icons.gavel_rounded,
                    title: 'TEKLİF',
                    steps: [
                      ('Artıya dokun', 'Her dokunuş teklifi +${c(1)} artırır; 3 saniye sonra kesinleşir.'),
                      ('Süre dolarsa çekilirsin', 'Teklif vermeyen oyuncu yalnızca o seçenekten çekilir.'),
                      ('Yalnızca kazanan öder', 'Diğerlerinin parası geri döner.'),
                      ('Boş yerlere para ayır', 'Her boş yer için en az ${c(1)} kalmalı.'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const _Section(
                    icon: Icons.emoji_events_rounded,
                    title: 'SONUÇ',
                    steps: [
                      ('Kadronu diz', 'Seçimleri sürükleyip mevkilerine koy; doğru yer puan kazandırır.'),
                      ('En güçlü kadro kazanır', 'Kadrolar kategorinin ölçütlerine göre puanlanır.'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const _Section(
                    icon: Icons.person_rounded,
                    title: 'TEK KİŞİLİK MODLAR',
                    steps: [
                      ('1\'den 10\'a', '10 seçenek tek tek gelir; sıradakileri bilmeden her birini bir sıraya koy.'),
                      ('O mu bu mu', 'İkisinden birini seç; şampiyon kalana kadar devam et.'),
                    ],
                    hint: 'Ana ekranda "Mod" düğmesinden seçilir.',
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

class _Section extends StatelessWidget {
  const _Section({required this.icon, required this.title, required this.steps, this.hint});
  final IconData icon;
  final String title;
  final List<(String, String)> steps;
  final String? hint;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
    decoration: cardDecoration(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            PixelIcon(icon, color: EmuColors.gold, size: 20),
            const SizedBox(width: 8),
            Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
          ],
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < steps.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              border: i == steps.length - 1 ? null : const Border(bottom: BorderSide(color: Color(0x14FFFFFF))),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: EmuColors.gold),
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF1A1400)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(steps[i].$1, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(steps[i].$2, style: const TextStyle(fontSize: 13, height: 1.35, color: Color(0xCCFFFFFF))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              hint!,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: EmuColors.gold),
            ),
          ),
      ],
    ),
  );
}
