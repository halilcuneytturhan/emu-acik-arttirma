import 'package:flutter/material.dart';

import '../app/config.dart';
import '../core/catalog.dart';
import '../core/history.dart';
import '../core/models.dart';
import '../core/wallet.dart';
import '../widgets/character_avatar.dart';
import '../widgets/game_tutorial.dart' show PixelPanelPainter, PixelButton;
import '../widgets/pixel_text.dart';
import '../widgets/sprites.dart';

/// İlk açılış öğreticisi: oyunu adım adım anlatır, bir kategori seçtirir ve
/// ilk maçı botla başlatır. Maç sırasında da birkaç ipucu gösterilir.
/// Yalnızca ilk oyunda çıkar; daha önce maç oynamış oyuncuya gösterilmez.
abstract final class Onboarding {
  static const _doneKey = 'onboarding_done';
  static const _guideKey = 'onboarding_guide';

  /// Öğretici gösterilmeli mi? (Hiç maç oynanmamış ve daha önce bitmemiş.)
  static bool get needed {
    final p = AppSettings.instance.prefs;
    if (p.getBool(_doneKey) == true) return false;
    if (MatchHistory.all().isNotEmpty) {
      p.setBool(_doneKey, true);
      return false;
    }
    return true;
  }

  static void finish() => AppSettings.instance.prefs.setBool(_doneKey, true);

  /// İlk maçta açık artırma ekranında ipuçları gösterilsin mi?
  static bool get guiding => AppSettings.instance.prefs.getBool(_guideKey) ?? false;
  static set guiding(bool v) => AppSettings.instance.prefs.setBool(_guideKey, v);

  /// İlk maç için önerilen, herkesin bildiği kategoriler.
  static const starterIds = ['pets', 'football_legends', 'superheroes', 'street_food', 'fastest_animals', 'turkish_cuisine'];
}

const _bg = Color(0xFF0B0A0F);
const _panel = Color(0xFF17151F);
const _mute = Color(0xB3FFFFFF);

class _Step {
  const _Step(this.sprite, this.title, this.lines);
  final String sprite;
  final String title;
  final List<(String, String)> lines;
}

const _steps = [
  _Step('trophy', 'HOŞ GELDİN!', [
    ('Emu Açık Artırma nedir?', 'Bir kategori seçersin, içindeki seçenekleri açık artırmayla toplarsın ve en iyi kadroyu kurmaya çalışırsın.'),
    ('Kısa sürer', 'Bir maç birkaç dakika. Botlara, arkadaşlarına ya da çevrimiçi rakiplere karşı oynayabilirsin.'),
  ]),
  _Step('coin', 'AÇIK ARTIRMA', [
    ('20 EMU ile başlarsın', 'Herkesin bütçesi aynı. Her oyuncu 5 seçenek toplar.'),
    ('Artıya dokun', 'Her dokunuş teklifini 1 EMU artırır. Kimse artırmazsa seçenek senin olur.'),
    ('Yalnızca kazanan öder', 'Kaybedenlerin parası geri döner. Her boş yerin için en az 1 EMU sakla.'),
  ]),
  _Step('star', 'KADRONU KUR', [
    ('Seçenekler yerine oturur', 'Aldıkların kadronda yerine yerleşir. Maç sonunda kadroyu düzenleyebilirsin.'),
    ('Kazanan belli olur', 'Kadrolar puanlanır; birçok kategoride kadronla bir maç da oynarsın: futbol, basketbol, dövüş, yarış…'),
  ]),
  _Step('dice', 'OYUN MODLARI', [
    ('Normal', 'Seçeneği görürsün, ona göre teklif verirsin.'),
    ('Gizemli', 'Yalnızca ipucu görünür. Ne aldığını satıştan sonra öğrenirsin.'),
    ('Liste', 'Açık artırmayı liste görünümünde oynarsın.'),
    ('Rakipler', 'Botlara karşı, aynı telefonda ya da çevrimiçi. Hepsini ana ekrandan değiştirebilirsin.'),
  ]),
];

/// Öğretici ekranı. [onPick] bir kategori seçilince, [onSkip] atlanınca çağrılır.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.catalog, required this.onPick, required this.onSkip});
  final Catalog catalog;
  final ValueChanged<Category> onPick;
  final VoidCallback onSkip;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _page = PageController();
  int _i = 0;

  int get _count => _steps.length + 1;

  void _next() {
    if (_i < _count - 1) {
      _page.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    }
  }

  List<Category> get _starters {
    final out = <Category>[];
    for (final id in Onboarding.starterIds) {
      final c = widget.catalog.category(id);
      if (c != null) out.add(c);
    }
    if (out.length < 4) {
      out.addAll(widget.catalog.categories.where((c) => !out.contains(c)).take(4 - out.length));
    }
    return out.take(6).toList();
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final char = characterById(Wallet.instance.selected) ?? characters.first;
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
              child: Row(
                children: [
                  // İlerleme: piksel kareler.
                  for (var k = 0; k < _count; k++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.only(right: 5),
                      width: k == _i ? 22 : 10,
                      height: 10,
                      color: k <= _i ? const Color(0xFFE9C46A) : const Color(0x33FFFFFF),
                    ),
                  const Spacer(),
                  TextButton(
                    onPressed: widget.onSkip,
                    child: const Text('Atla', style: TextStyle(color: _mute, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _page,
                onPageChanged: (v) => setState(() => _i = v),
                children: [
                  for (var k = 0; k < _steps.length; k++) _stepPage(_steps[k], k == 0 ? char : null),
                  _pickPage(),
                ],
              ),
            ),
            if (_i < _count - 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
                child: PixelButton(label: _i == 0 ? 'HADİ BAŞLAYALIM' : 'DEVAM', onTap: _next),
              ),
          ],
        ),
      ),
    );
  }

  Widget _stepPage(_Step s, EmuCharacter? char) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
    child: Column(
      children: [
        if (char != null)
          CharacterAvatar(char, size: 120)
        else
          Sprite(s.sprite, size: 96),
        const SizedBox(height: 16),
        Text(s.title, textAlign: TextAlign.center, style: TextStyle(fontFamily: pixelFont, fontSize: 28, fontWeight: FontWeight.w700, color: const Color(0xFFE9C46A))),
        const SizedBox(height: 18),
        CustomPaint(
          painter: PixelPanelPainter(3, _panel, rampGold),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
            child: Column(
              children: [
                for (var k = 0; k < s.lines.length; k++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          alignment: Alignment.center,
                          color: const Color(0xFFE9C46A),
                          child: Text('${k + 1}', textAlign: TextAlign.center, style: TextStyle(fontFamily: pixelFont, fontSize: 15, fontWeight: FontWeight.w700, color: const Color(0xFF241703))),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.lines[k].$1, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                              const SizedBox(height: 3),
                              Text(s.lines[k].$2, style: const TextStyle(color: _mute, fontSize: 14, height: 1.4)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _pickPage() {
    final list = _starters;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      child: Column(
        children: [
          const Sprite('gamepad', size: 80),
          const SizedBox(height: 14),
          Text('İLK MAÇINI SEÇ', textAlign: TextAlign.center, style: TextStyle(fontFamily: pixelFont, fontSize: 26, fontWeight: FontWeight.w700, color: Color(0xFFE9C46A))),
          const SizedBox(height: 8),
          const Text(
            'Bir kategori seç; kolay bir bota karşı oynayacaksın.\nMaç sırasında ne yapacağını adım adım göstereceğim.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _mute, fontSize: 14, height: 1.45),
          ),
          const SizedBox(height: 18),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.05,
            children: [
              for (final c in list)
                GestureDetector(
                  onTap: () => widget.onPick(c),
                  child: CustomPaint(
                    painter: PixelPanelPainter(3, _panel, rampGold, thin: true),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Sprite(spriteForCategory(c.id, c.arena), size: 54),
                          const SizedBox(height: 10),
                          Text(
                            c.title,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, height: 1.2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
