import '../l10n/lang.dart';
import 'package:flutter/material.dart';
import '../widgets/slow_loop.dart';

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
      // Oyunu zaten bilen oyuncuya normal modu yeniden tanıtma.
      p.setBool('tour_normal', true);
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
  const _Step(this.sprite, this.title, this.lines, this.ramp);
  final String sprite;
  final String title;
  final List<(String, String)> lines;
  final List<Color> ramp;
}

final _steps = [
  _Step('trophy', L('HOŞ GELDİN!'), [
    (L('Emu Açık Artırma nedir?'), L('Bir kategori seçersin, içindeki seçenekleri açık artırmayla toplarsın ve en iyi kadroyu kurmaya çalışırsın.')),
    (L('Kısa sürer'), L('Bir maç birkaç dakika. Botlara, arkadaşlarına ya da çevrimiçi rakiplere karşı oynayabilirsin.')),
  ], rampGold),
  _Step('coin', L('AÇIK ARTIRMA'), [
    (L('20 EMU ile başlarsın'), L('Herkesin bütçesi aynı. Her oyuncu 5 seçenek toplar.')),
    (L('Artıya dokun'), L('Her dokunuş teklifini 1 EMU artırır. Kimse artırmazsa seçenek senin olur.')),
    (L('Yalnızca kazanan öder'), L('Kaybedenlerin parası geri döner. Her boş yerin için en az 1 EMU sakla.')),
  ], rampOrange),
  _Step('star', L('KADRONU KUR'), [
    (L('Seçenekler yerine oturur'), L('Aldıkların kadronda yerine yerleşir. Maç sonunda kadroyu düzenleyebilirsin.')),
    (L('Kazanan belli olur'), L('Kadrolar puanlanır; birçok kategoride kadronla bir maç da oynarsın: futbol, basketbol, dövüş, yarış…')),
  ], rampBlue),
  _Step('dice', L('OYUN MODLARI'), [
    (L('Normal'), L('Seçeneği görürsün, ona göre teklif verirsin.')),
    (L('Gizemli'), L('Yalnızca ipucu görünür. Ne aldığını satıştan sonra öğrenirsin.')),
    (L('Liste'), L('Açık artırmayı liste görünümünde oynarsın.')),
    (L('Rakipler'), L('Botlara karşı, aynı telefonda ya da çevrimiçi. Hepsini ana ekrandan değiştirebilirsin.')),
  ], rampViolet),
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
      body: CustomPaint(
        painter: _Backdrop(),
        child: SafeArea(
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
                    child: Text(L('Atla'), style: TextStyle(color: _mute, fontWeight: FontWeight.w800)),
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
                child: PixelButton(label: _i == 0 ? L('HADİ BAŞLAYALIM') : L('DEVAM'), onTap: _next),
              ),
          ],
        ),
        ),
      ),
    );
  }

  Widget _stepPage(_Step s, EmuCharacter? char) {
    final accent = s.ramp[3];
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight - 26),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _Hero(
                accent: accent,
                child: char != null ? CharacterAvatar(char, size: 112) : Sprite(s.sprite, size: 88),
              ),
              const SizedBox(height: 14),
              Text(
                s.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: pixelFont,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: accent,
                  shadows: const [Shadow(color: Colors.black, offset: Offset(2, 2))],
                ),
              ),
              const SizedBox(height: 18),
              for (var k = 0; k < s.lines.length; k++)
                _Rise(
                  key: ValueKey('${s.title}$k'),
                  delay: 120 + k * 110,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: CustomPaint(
                      painter: PixelPanelPainter(3, _panel, s.ramp, thin: true),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CustomPaint(
                              painter: PixelPanelPainter(2, accent, s.ramp, thin: true),
                              child: SizedBox(
                                width: 30,
                                height: 30,
                                child: Center(
                                  child: Text(
                                    '${k + 1}',
                                    style: TextStyle(fontFamily: pixelFont, fontSize: 16, fontWeight: FontWeight.w700, color: const Color(0xFF14101C)),
                                  ),
                                ),
                              ),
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
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pickPage() {
    final list = _starters;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      child: Column(
        children: [
          const _Hero(accent: Color(0xFF9B7BFF), child: Sprite('gamepad', size: 76)),
          const SizedBox(height: 12),
          Text(L('İLK MAÇINI SEÇ'), textAlign: TextAlign.center, style: TextStyle(fontFamily: pixelFont, fontSize: 26, fontWeight: FontWeight.w700, color: Color(0xFFE9C46A))),
          const SizedBox(height: 8),
          Text(
            L('Bir kategori seç; kolay bir bota karşı oynayacaksın.\nMaç sırasında ne yapacağını adım adım göstereceğim.'),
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
              for (var k = 0; k < list.length; k++)
                GestureDetector(
                  onTap: () => widget.onPick(list[k]),
                  child: CustomPaint(
                    painter: PixelPanelPainter(3, _panel, _cardRamps[k % _cardRamps.length], thin: true),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Sprite(spriteForCategory(list[k].id, list[k].arena), size: 54),
                          const SizedBox(height: 10),
                          Text(
                            list[k].title,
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

const _cardRamps = [rampOrange, rampGold, rampRed, rampPink, rampBlue, rampGreen];

/// Arkada hafif bir piksel ızgara ve üstten yayılan ışık.
class _Backdrop extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.55),
          radius: 0.9,
          colors: [Color(0xFF231B38), _bg],
        ).createShader(Offset.zero & size),
    );
    final dot = Paint()..color = const Color(0x0FFFFFFF);
    for (double y = 6; y < size.height; y += 18) {
      for (double x = 6; x < size.width; x += 18) {
        canvas.drawRect(Rect.fromLTWH(x, y, 2, 2), dot);
      }
    }
  }

  @override
  bool shouldRepaint(_Backdrop old) => false;
}

/// Görselin arkasında parlayan halka; görsel hafifçe süzülür.
class _Hero extends StatefulWidget {
  const _Hero({required this.accent, required this.child});
  final Color accent;
  final Widget child;

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> with SingleTickerProviderStateMixin {
  late final _c = SlowLoop(vsync: this, duration: const Duration(milliseconds: 2200), reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 170,
    height: 150,
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final t = Curves.easeInOut.transform(_c.value);
        return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [widget.accent.withValues(alpha: 0.30 + 0.10 * t), widget.accent.withValues(alpha: 0)]),
              ),
            ),
            Positioned(
              bottom: 14,
              child: Container(width: 70 - 10 * t, height: 8, decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(8))),
            ),
            Transform.translate(offset: Offset(0, -6 * t), child: child),
          ],
        );
      },
      child: widget.child,
    ),
  );
}

/// Kartlar sırayla aşağıdan yükselerek gelir.
class _Rise extends StatelessWidget {
  const _Rise({super.key, required this.delay, required this.child});
  final int delay;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Duration(milliseconds: 380 + delay),
    curve: Interval(delay / (380 + delay), 1, curve: Curves.easeOutCubic),
    builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 22 * (1 - v)), child: c)),
    child: child,
  );
}
