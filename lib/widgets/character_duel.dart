import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../core/ads.dart';
import '../core/emu_moves.dart';
import '../core/outfit.dart';
import '../core/wallet.dart';
import '../l10n/lang.dart';
import 'ad_offer.dart';
import 'character_avatar.dart';
import 'cheer_avatar.dart';
import 'game_tutorial.dart' show PixelButton, PixelPanelPainter;
import 'joy_settings.dart';
import 'pixel_text.dart';
import 'sprites.dart';

/// Maçın bir tarafı: oyuncunun adı, takım rengi ve karakteri.
class Duelist {
  const Duelist(this.name, this.character, this.color, {this.outfit = const Outfit()});
  final String name;
  final EmuCharacter character;
  final Color color;
  final Outfit outfit;
}

/// Oynanan maçın karakterleri: maç ekranları sayı olunca [score] çağırır,
/// [CheerLayer] o tarafın karakterini kendi sevinciyle kenardan çıkarır.
abstract final class MatchCheer {
  static Duelist? me, rival;

  /// Maçta parlayan ama oyuncuda olmayan karakter (EMU Karakterleri).
  static EmuCharacter? star;
  static final pop = ValueNotifier<({bool mine, int n})?>(null);
  static DateTime _last = DateTime(0);

  static void set(Duelist? a, Duelist? b) {
    me = a;
    rival = b;
    pop.value = null;
    star = null;
    _last = DateTime(0);
  }

  /// [often]: art arda sayı olan sporlarda seyrek çıkar.
  static void score(bool mine, {bool often = false}) {
    if (!JoySettings.effects || (mine ? me : rival) == null) return;
    final now = DateTime.now();
    if (now.difference(_last).inSeconds < (often ? 9 : 2)) return;
    _last = now;
    pop.value = (mine: mine, n: (pop.value?.n ?? 0) + 1);
  }
}

/// Maçın üstünde, dokunmayı engellemeyen sevinç: sen solda, rakip sağda.
class CheerLayer extends StatefulWidget {
  const CheerLayer({super.key});

  @override
  State<CheerLayer> createState() => _CheerLayerState();
}

class _CheerLayerState extends State<CheerLayer> {
  ({bool mine, int n})? _now;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    MatchCheer.pop.addListener(_on);
  }

  @override
  void dispose() {
    MatchCheer.pop.removeListener(_on);
    _t?.cancel();
    super.dispose();
  }

  void _on() {
    if (!mounted || MatchCheer.pop.value == null) return;
    // Çağrı maçın kare döngüsünden gelebilir; ekran kare bitince yenilenir.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _now = MatchCheer.pop.value);
      _t?.cancel();
      _t = Timer(const Duration(milliseconds: 2300), () {
        if (mounted) setState(() => _now = null);
      });
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  Widget build(BuildContext context) {
    final p = _now, d = p == null ? null : (p.mine ? MatchCheer.me : MatchCheer.rival);
    if (p == null || d == null) return const SizedBox.shrink();
    final q = MediaQuery.of(context), size = min(104.0, q.size.shortestSide * .26);
    return Positioned(
      top: q.padding.top + (q.size.width > q.size.height ? 96 : 176),
      left: p.mine ? q.padding.left + 14 : null,
      right: p.mine ? null : q.padding.right + 14,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          key: ValueKey(p.n),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 2250),
          builder: (_, t, child) {
            final v = Curves.easeOutBack.transform((t / .16).clamp(0, 1)) - Curves.easeIn.transform(((t - .88) / .12).clamp(0, 1));
            return Transform.translate(offset: Offset((p.mine ? -1 : 1) * (1 - v) * (size + 60), 0), child: child);
          },
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [d.color.withValues(alpha: .85), d.color.withValues(alpha: 0)])),
              ),
              CheerAvatar(d.character, size: size * .92, outfit: d.outfit),
            ],
          ),
        ),
      ),
    );
  }
}

Route<T> _route<T>(Widget page) => PageRouteBuilder<T>(
  transitionDuration: const Duration(milliseconds: 220),
  reverseTransitionDuration: const Duration(milliseconds: 180),
  pageBuilder: (_, _, _) => page,
  transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
);

/// Maçtan önce iki karakter karşı karşıya gelir. Kendiliğinden ya da
/// dokununca kapanır.
Future<void> showDuelIntro(BuildContext context, Duelist me, Duelist rival) => Navigator.of(context).push(_route<void>(DuelIntro(me: me, rival: rival)));

class DuelIntro extends StatefulWidget {
  const DuelIntro({super.key, required this.me, required this.rival});
  final Duelist me, rival;

  @override
  State<DuelIntro> createState() => _DuelIntroState();
}

class _DuelIntroState extends State<DuelIntro> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2700))..forward();

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) _close();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _close() {
    if (mounted && ModalRoute.of(context)?.isCurrent == true) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0B0813),
    body: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _close,
      child: LayoutBuilder(
        builder: (_, box) {
          final w = box.maxWidth, h = box.maxHeight, size = min(w * .56, h * (h < 640 ? .25 : .3));
          return AnimatedBuilder(
            animation: _c,
            builder: (_, _) {
              final t = _c.value, slide = 1 - Curves.easeOutCubic.transform((t / .2).clamp(0, 1));
              final hit = ((t - .2) / .12).clamp(0.0, 1.0), shake = t > .2 && t < .34 ? sin(t * 190) * 5 * (1 - (t - .2) / .14) : 0.0;
              return Transform.translate(
                offset: Offset(shake, 0),
                child: Stack(
                  children: [
                    Positioned.fill(child: CustomPaint(painter: _SplitPainter(Color(widget.me.character.pack.color), Color(widget.rival.character.pack.color), widget.me.color, widget.rival.color, slide, t))),
                    Positioned(left: w * .04 - slide * w, top: h * .13, child: _side(widget.me, size, true)),
                    Positioned(right: w * .04 - slide * w, bottom: h * .1, child: _side(widget.rival, size, false)),
                    Center(
                      child: Opacity(
                        opacity: hit,
                        child: Transform.scale(
                          scale: 2.6 - 1.6 * Curves.easeOutBack.transform(hit),
                          child: Text('VS', style: TextStyle(fontFamily: pixelFont, fontSize: 76, height: 1, color: const Color(0xFFFFE07A), shadows: const [Shadow(color: Color(0xFF6A2A08), offset: Offset(5, 5)), Shadow(color: Color(0xAAFF7A2A), blurRadius: 26)])),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    ),
  );

  Widget _side(Duelist d, double size, bool left) => Column(
    crossAxisAlignment: left ? CrossAxisAlignment.start : CrossAxisAlignment.end,
    children: [
      CharacterAvatar(d.character, size: size, outfit: d.outfit),
      const SizedBox(height: 6),
      _NameTag(d, left: left),
    ],
  );
}

/// Oyuncu adı ve altında karakterin adı ile seti.
class _NameTag extends StatelessWidget {
  const _NameTag(this.d, {required this.left});
  final Duelist d;
  final bool left;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: PixelPanelPainter(2.5, const Color(0xF01A1522), rampGold, thin: true),
    child: Container(
      constraints: const BoxConstraints(maxWidth: 230),
      padding: const EdgeInsets.fromLTRB(14, 7, 14, 9),
      child: Column(
        crossAxisAlignment: left ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: pixelFont, fontSize: 20, height: 1.2, color: Colors.white)),
          Text(
            d.character.custom ? L('Kendi karakteri') : '${d.character.name} · ${d.character.pack.title}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Color.lerp(Color(d.character.pack.color), Colors.white, .45)),
          ),
        ],
      ),
    ),
  );
}

/// Çaprazdan ikiye bölünmüş zemin: iki setin rengi ve akan hız çizgileri.
class _SplitPainter extends CustomPainter {
  _SplitPainter(this.a, this.b, this.ta, this.tb, this.slide, this.t);
  final Color a, b, ta, tb;
  final double slide, t;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height, y0 = h * .58, y1 = h * .42;
    void half(Path p, Color c, Color team, bool top) {
      canvas.save();
      canvas.translate((top ? -1 : 1) * slide * w, 0);
      canvas.clipPath(p);
      canvas.drawRect(
        Offset.zero & s,
        Paint()..shader = LinearGradient(begin: top ? Alignment.topLeft : Alignment.bottomRight, end: Alignment.center, colors: [Color.lerp(c, Colors.black, .12)!, Color.lerp(c, Colors.black, .68)!]).createShader(Offset.zero & s),
      );
      final line = Paint()..color = Color.lerp(team, Colors.white, .3)!.withValues(alpha: .2);
      final r = Random(top ? 3 : 8);
      for (var i = 0; i < 16; i++) {
        final y = r.nextDouble() * h, len = w * (.2 + r.nextDouble() * .5), q = (r.nextDouble() + t * (1.4 + r.nextDouble())) % 1.0;
        final x = top ? -len + q * (w + len) : w - q * (w + len);
        canvas.drawRect(Rect.fromLTWH(x, y, len, 3 + r.nextDouble() * 6), line);
      }
      canvas.restore();
    }

    half(Path()..addPolygon([Offset.zero, Offset(w, 0), Offset(w, y1), Offset(0, y0)], true), a, ta, true);
    half(Path()..addPolygon([Offset(0, y0), Offset(w, y1), Offset(w, h), Offset(0, h)], true), b, tb, false);
    if (slide < .02) {
      canvas.drawLine(Offset(0, y0), Offset(w, y1), Paint()..color = const Color(0x66FFC83D)..strokeWidth = 16);
      canvas.drawLine(Offset(0, y0), Offset(w, y1), Paint()..color = const Color(0xFFFFE9A0)..strokeWidth = 5);
    }
  }

  @override
  bool shouldRepaint(_SplitPainter o) => o.t != t;
}

/// Maçtan sonra: kazananın karakteri kendi sevincini yapar, kaybedeninki
/// yanında üzülür. Altında rakibin (sende yoksa) karakteri önerilir.
Future<void> showDuelOutro(BuildContext context, {required Duelist me, required Duelist rival, required (int, int) score, EmuCharacter? star, VoidCallback? onPro}) =>
    Navigator.of(context).push(_route<void>(DuelOutro(me: me, rival: rival, score: score, star: star, onPro: onPro)));

class DuelOutro extends StatelessWidget {
  const DuelOutro({super.key, required this.me, required this.rival, required this.score, this.star, this.onPro});
  final EmuCharacter? star;
  final Duelist me, rival;
  final (int, int) score;
  final VoidCallback? onPro;

  @override
  Widget build(BuildContext context) {
    final draw = score.$1 == score.$2, won = score.$1 >= score.$2;
    final top = won ? me : rival, low = won ? rival : me, cheer = EmuCheer.of(top.character);
    final col = Color(top.character.pack.color);
    return Scaffold(
      backgroundColor: const Color(0xFF0B0813),
      body: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _StagePainter(col))),
          SafeArea(
            child: LayoutBuilder(
              builder: (_, box) {
                final land = box.maxWidth > box.maxHeight, short = box.maxHeight < 620;
                final head = Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      child: Text(
                        draw ? L('BERABERE') : (won ? L('KAZANDIN!') : L('KAYBETTİN')),
                        style: TextStyle(fontFamily: pixelFont, fontSize: short ? 30 : 40, height: 1.1, color: draw ? Colors.white : (won ? const Color(0xFFFFE07A) : const Color(0xFFFF9A8A)), shadows: const [Shadow(color: Colors.black54, offset: Offset(3, 3))]),
                      ),
                    ),
                    Text('${score.$1} - ${score.$2}', style: TextStyle(fontFamily: pixelFont, fontSize: short ? 22 : 28, height: 1.2, color: Colors.white)),
                  ],
                );
                // Kalan yeri sahne doldurur: DEVAM her ekranda görünür kalır.
                final stage = LayoutBuilder(
                  builder: (_, b) {
                    final size = min(b.maxWidth * .6, b.maxHeight / 1.4).clamp(60.0, 260.0);
                    return Stack(
                      children: [
                        Align(alignment: const Alignment(0, .8), child: CheerAvatar(top.character, size: size, outfit: top.outfit)),
                        Align(
                          alignment: const Alignment(.96, 1),
                          child: draw
                              ? CharacterAvatar(low.character, size: size * .42, outfit: low.outfit, aura: false)
                              : CheerAvatar(low.character, size: size * .42, outfit: low.outfit, sad: true),
                        ),
                      ],
                    );
                  },
                );
                final foot = Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(top.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: pixelFont, fontSize: short ? 18 : 22, color: Colors.white)),
                    Text('${L('Sevinci')}: ${L(cheer.name)}', textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Color.lerp(col, Colors.white, .5))),
                    SizedBox(height: short ? 8 : 14),
                    CharacterOffer(rival: rival.character, star: star, onPro: onPro),
                    SizedBox(height: short ? 8 : 12),
                    PixelButton(label: L('DEVAM'), onTap: () => Navigator.of(context).pop(), height: short ? 46 : 54),
                  ],
                );
                return Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                  child: land
                      ? Row(
                          children: [
                            Expanded(child: stage),
                            const SizedBox(width: 16),
                            SizedBox(width: min(380, box.maxWidth * .5), child: SingleChildScrollView(child: Column(children: [head, const SizedBox(height: 8), foot]))),
                          ],
                        )
                      : Column(children: [head, Expanded(child: stage), const SizedBox(height: 6), foot]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Işık huzmeleri ve yuvarlak sahne.
class _StagePainter extends CustomPainter {
  _StagePainter(this.c);
  final Color c;

  @override
  void paint(Canvas canvas, Size s) {
    final all = Offset.zero & s, at = Offset(s.width / 2, s.height * .42);
    canvas.drawRect(all, Paint()..shader = RadialGradient(center: const Alignment(0, -.16), radius: .95, colors: [Color.lerp(c, Colors.black, .25)!, Color.lerp(c, const Color(0xFF0B0813), .86)!]).createShader(all));
    final ray = Paint()..color = Colors.white.withValues(alpha: .055);
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6, l = s.longestSide;
      canvas.drawPath(Path()..moveTo(at.dx, at.dy)..lineTo(at.dx + cos(a) * l, at.dy + sin(a) * l)..lineTo(at.dx + cos(a + .24) * l, at.dy + sin(a + .24) * l)..close(), ray);
    }
  }

  @override
  bool shouldRepaint(_StagePainter o) => o.c != c;
}

/// Az önce görülen karakteri sahiplenme önerisi: rakibinki sende yoksa o,
/// varsa bu haftanın sınırlı karakteri. Elmasla alınır ya da bir maç denenir.
class CharacterOffer extends StatefulWidget {
  const CharacterOffer({super.key, required this.rival, this.star, this.onPro});
  final EmuCharacter rival;
  final EmuCharacter? star;
  final VoidCallback? onPro;

  /// Önerilecek karakter; hepsi oyuncudaysa null.
  static EmuCharacter? pick(EmuCharacter rival, [EmuCharacter? star]) {
    final w = Wallet.instance;
    bool sale(EmuCharacter c) => !c.custom && !w.owns(c.id) && (c.pack.pro || Wallet.shopGemPrice(c) > 0);
    if (star != null && sale(star)) return star;
    if (sale(rival)) return rival;
    final week = limitedThisWeek();
    return sale(week) ? week : null;
  }

  @override
  State<CharacterOffer> createState() => _CharacterOfferState();
}

class _CharacterOfferState extends State<CharacterOffer> {
  late final EmuCharacter? _c = CharacterOffer.pick(widget.rival, widget.star);
  bool _busy = false;
  String? _done;

  void _buy(EmuCharacter c) {
    AppSettings.instance.tap();
    final w = Wallet.instance;
    if (c.pack.pro) return widget.onPro?.call();
    if (!w.buyWithGems(c)) {
      showGemShort(context, Wallet.shopGemPrice(c));
      return;
    }
    w.selected = c.id;
    setState(() => _done = Lf('{0} artık senin!', {'0': c.name}));
  }

  Future<void> _try(EmuCharacter c) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await Ads.instance.watchFor(AdSlot.trial, () => Wallet.instance.startTrial(c));
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) _done = Lf('{0} sıradaki maçında seninle!', {'0': c.name});
    });
    if (!ok) showNoAd(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return const SizedBox.shrink();
    final w = Wallet.instance, theirs = c.id == widget.rival.id, pro = c.pack.pro;
    final canTry = _done == null && w.canTry(c) && Ads.instance.canOffer(AdSlot.trial);
    return CustomPaint(
      painter: PixelPanelPainter(2.5, const Color(0xF01A1522), rampGold, thin: true),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 14, 12),
        child: Row(
          children: [
            CheerAvatar(c, size: 84),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _done ?? (c.id == widget.star?.id ? Lf('Takımının yıldızı: {0}', {'0': c.name}) : theirs ? Lf('Rakibinin karakteri: {0}', {'0': c.name}) : Lf('Bu haftanın karakteri: {0}', {'0': c.name})),
                    style: const TextStyle(fontSize: 14.5, height: 1.2, fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                  if (_done == null) ...[
                    Text(Lf('“{0}” sevinciyle gelir', {'0': L(EmuCheer.of(c).name)}), style: const TextStyle(fontSize: 12.5, height: 1.3, fontWeight: FontWeight.w700, color: Color(0xBBFFFFFF))),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _btn(
                            EmuColors.gold,
                            rampGold,
                            pro
                                ? [_txt(L('Pro ile aç'), dark: true)]
                                : [_txt(L('AL'), dark: true), const SizedBox(width: 6), const Sprite('gem', size: 20, cells: 16, shadow: false), const SizedBox(width: 3), _txt('${Wallet.shopGemPrice(c)}', dark: true)],
                            () => _buy(c),
                          ),
                        ),
                        if (canTry) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: _btn(
                              rampViolet[2],
                              rampViolet,
                              [if (!w.pro) ...[const Icon(Icons.play_circle_fill, size: 17, color: Colors.white), const SizedBox(width: 4)], _txt(L('1 MAÇ DENE'))],
                              () => _try(c),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _txt(String s, {bool dark = false}) => Text(s, style: TextStyle(fontFamily: pixelFont, fontSize: 16, color: dark ? const Color(0xFF2A1C00) : Colors.white));

  Widget _btn(Color face, List<Color> ramp, List<Widget> kids, VoidCallback onTap) => Semantics(
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: CustomPaint(
        painter: PixelPanelPainter(2, face, ramp, thin: true),
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: FittedBox(fit: BoxFit.scaleDown, child: Row(children: kids)),
          ),
        ),
      ),
    ),
  );
}
