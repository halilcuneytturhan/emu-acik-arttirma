import 'package:flutter/material.dart';

import '../app/config.dart';
import 'sprites.dart';

/// Bir oyunun nasıl oynandığı: başlık, simge ve 3-4 kısa satır.
class GameHelp {
  const GameHelp(this.title, this.sprite, this.lines);
  final String title, sprite;
  final List<String> lines;
}

const gameHelps = <String, GameHelp>{
  'football': GameHelp('Futbol', 'ball', [
    'Sol alttaki joystick ile oyuncunu yönet.',
    'ŞUT: kaleye vur. PAS: arkadaşına ver. KOŞ: basılı tutunca hızlanırsın.',
    'KAP: rakipten topu al. İki kez hızlı basarsan topa en yakın oyuncuna geçersin.',
    'Berabere biterse uzatma, o da biterse penaltılar.',
  ]),
  'basket': GameHelp('Basketbol', 'basket', [
    'Joystick ile oyuncunu yönet.',
    'ŞUT: potaya at; çizginin dışından 3 sayı.',
    'PAS ile oyunu kur; savunmada ÇAL ile topu al, BLOK ile şutu kes.',
  ]),
  'tennis': GameHelp('Tenis', 'tennis', [
    'Joystick ile topa doğru koş.',
    'Top yanına gelince VUR; LOB ile topu rakibin üstünden aşırırsın.',
    'Rakibin karşılayamayacağı köşelere oyna.',
  ]),
  'volley': GameHelp('Voleybol', 'ball', [
    'Joystick ile topun altına gir.',
    'SMAÇ: sert vuruş. MANŞET: güvenli karşılama.',
    'Topu yere düşürmeden karşıya geçir.',
  ]),
  'motor': GameHelp('Yarış', 'car', [
    'Joystick ile direksiyonu çevir.',
    'Araç kendiliğinden hızlanır; virajda FREN, düzlükte NİTRO kullan.',
    'Pist dışına çıkarsan yavaşlarsın.',
  ]),
  'combat': GameHelp('Dövüş', 'glove', [
    'Joystick ile hareket et, rakibe yaklaş.',
    'İki vuruş tuşu var (branşa göre YUMRUK/KROŞE, TEKME/DÖNER, KAVRA/FIRLAT, HAMLE/ATAK): ilki hızlı, ikincisi daha sert ama gücünü tüketir.',
    'BLOK\'u basılı tut: gelen darbe azalır.',
    'Nakavt olmazsa isabet puanı çok olan kazanır.',
  ]),
  'athletics': GameHelp('Yarış', 'flame', [
    'SOL ve SAĞ tuşlarına sırayla bas: ne kadar hızlı, o kadar hızlı koşarsın.',
    'Aynı tuşa iki kez basarsan ritim bozulur.',
    'ATAK tuşu kısa süre hız verir; dikkat, güç biter.',
  ]),
  'swimming': GameHelp('Yüzme', 'fish', [
    'SOL ve SAĞ tuşlarına sırayla basarak kulaç at.',
    'Oksijen biterse yavaşlarsın: NEFES ile doldur.',
    'Duvara gelince DÖNÜŞ\'e zamanında bas.',
  ]),
  'archery': GameHelp('Nişan', 'star', [
    'Joystick ile nişan al.',
    'Tuşu basılı tut, çubuk yeşildeyken bırak.',
    'Rüzgâra dikkat: hedefi biraz kaydırarak dengele.',
  ]),
  'arena': GameHelp('Arena Düellosu', 'sword', [
    'Her raundda bir kartını seç.',
    'SALDIR, SAVUN ya da karakterine özel hamle: zamanlama barında ibre yeşildeyken bas.',
    'Uçabilenler joystick ile yükselip alçalabilir.',
  ]),
  'quiz': GameHelp('Bil Bakalım', 'mystery', [
    'Fotoğrafa (ya da ipucuna) bak, dört seçenekten doğrusuna dokun.',
    'Ne kadar hızlı bilirsen o kadar çok puan: 10 saniyen var.',
    '8 soru sonunda en çok doğru bilen kazanır.',
  ]),
};

/// Oyunun ilk açılışında bir kez kontrolleri anlatır.
Future<void> showGameTutorialOnce(BuildContext context, String key) async {
  final help = gameHelps[key];
  if (help == null) return;
  final prefs = AppSettings.instance.prefs;
  if (prefs.getBool('tut_$key') ?? false) return;
  await prefs.setBool('tut_$key', true);
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: const Color(0xFF17131C),
      title: Row(
        children: [
          Sprite(help.sprite, size: 30, shadow: false),
          const SizedBox(width: 10),
          Expanded(child: Text('Nasıl oynanır: ${help.title}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17))),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final l in help.lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('•  ', style: TextStyle(color: Color(0xFFE6B53A), fontWeight: FontWeight.w900)),
                  Expanded(child: Text(l, style: const TextStyle(fontSize: 14, height: 1.3))),
                ],
              ),
            ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(c),
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE6B53A), foregroundColor: const Color(0xFF15110A)),
          child: const Text('Anladım, başla', style: TextStyle(fontWeight: FontWeight.w900)),
        ),
      ],
    ),
  );
}
