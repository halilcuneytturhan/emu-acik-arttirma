import 'pixel_text.dart';
import 'dart:math';

import 'package:flutter/material.dart';
import 'slow_loop.dart';

import '../core/wallet.dart';
import '../l10n/lang.dart';
import 'character_avatar.dart';

/// Maç başlarken tam ekran sahne: gökyüzünde herkesin karakteri kollarını
/// açıp süzülür, ortada "MAÇ BAŞLIYOR" yazar. [wait] bitince (en az
/// [minShow] kadar gösterildikten sonra) kendiliğinden kapanır.
Future<void> showMatchStart(
  BuildContext context,
  List<({EmuCharacter character, String name, Color color})> players, {
  Future<void>? wait,
  Duration minShow = const Duration(milliseconds: 2600),
}) async {
  final nav = Navigator.of(context);
  var open = true;
  nav
      .push(
        PageRouteBuilder<void>(
          opaque: true,
          transitionDuration: const Duration(milliseconds: 350),
          reverseTransitionDuration: const Duration(milliseconds: 250),
          pageBuilder: (_, _, _) => MatchStartScene(players: players),
          transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
        ),
      )
      .then((_) => open = false);
  await Future.wait([Future<void>.delayed(minShow), if (wait != null) wait.catchError((_) {})]);
  if (open && nav.mounted) nav.pop();
}

class MatchStartScene extends StatefulWidget {
  const MatchStartScene({
    super.key,
    required this.players,
    this.title,
    this.subtitle,
    this.footer,
    this.slots = 0,
    this.lockBack = true,
    this.onTapPlayer,
  });

  /// Oyuncuya dokununca (ör. oyuncu kartı).
  final void Function(int index)? onTapPlayer;
  final List<({EmuCharacter character, String name, Color color})> players;

  /// Üst başlık (varsayılan "MAÇ BAŞLIYOR") ve alt yazı.
  final String? title, subtitle;

  /// En altta ek içerik (geri sayım, Vazgeç düğmesi...).
  final Widget? footer;

  /// Toplam koltuk: boş olanlar gökyüzünde silik bir yer tutucu olarak görünür.
  final int slots;

  /// Geri tuşu kapalı mı (maç başlarken evet; beklerken hayır).
  final bool lockBack;

  @override
  State<MatchStartScene> createState() => _MatchStartSceneState();
}

class _MatchStartSceneState extends State<MatchStartScene> with SingleTickerProviderStateMixin {
  late final _c = SlowLoop(vsync: this, duration: const Duration(seconds: 4));

  /// Her oyuncunun sahneye girdiği an: sonradan gelenler de süzülerek girer.
  final _joined = <String, DateTime>{};

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ps = widget.players;
    final now = DateTime.now();
    for (final p in ps) {
      _joined.putIfAbsent('${p.name}|${p.character.id}', () => now);
    }
    final total = max(widget.slots, ps.length);
    return PopScope(
      canPop: !widget.lockBack,
      child: Scaffold(
        body: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth, h = box.maxHeight;
            final size = (w / (total <= 2 ? 2.2 : 2.6)).clamp(110.0, 220.0);
            // Yerleşim: zikzak, kimse üst üste binmez (örnekteki gibi dağınık).
            final spots = <Offset>[
              Offset(w * 0.3, h * 0.3), // başlıkla (kulaklar dahil) arada boşluk kalsın
              Offset(w * 0.7, h * 0.4),
              Offset(w * 0.32, h * 0.56),
              Offset(w * 0.7, h * 0.7),
              Offset(w * 0.5, h * 0.12),
              Offset(w * 0.5, h * 0.82),
            ];
            return AnimatedBuilder(
              animation: _c,
              builder: (_, _) {
                final t = _c.value;
                // Girişte karakterler aşağıdan yukarı süzülerek gelir.
                double enterOf(int i) => Curves.easeOutBack.transform(
                  (DateTime.now().difference(_joined['${ps[i].name}|${ps[i].character.id}']!).inMilliseconds / 900)
                      .clamp(0.0, 1.0),
                );
                return Stack(
                  children: [
                    Positioned.fill(child: CustomPaint(painter: _SkyPainter(t))),
                    // Boş koltuklar: gelecek oyuncunun yeri, nabız atan silik daire.
                    for (var i = ps.length; i < total && i < spots.length; i++)
                      Positioned(
                        left: spots[i].dx - size * 0.32,
                        top: spots[i].dy - size * 0.32,
                        child: Opacity(
                          opacity: 0.35 + 0.25 * sin(t * 4 * pi + i),
                          child: Container(
                            width: size * 0.64,
                            height: size * 0.64,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0x22FFFFFF),
                              border: Border.all(color: Colors.white, width: 3),
                            ),
                            child: Center(
                              child: Text(
                                '?',
                                style: TextStyle(
                                  fontSize: size * 0.3,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    for (var i = 0; i < ps.length && i < spots.length; i++)
                      Positioned(
                        left: spots[i].dx - size / 2 + sin(t * 2 * pi + i * 1.7) * 8,
                        top: spots[i].dy - size / 2 + (1 - enterOf(i)) * h * 0.6 + cos(t * 2 * pi + i) * 6,
                        child: GestureDetector(
                          onTap: widget.onTapPlayer == null ? null : () => widget.onTapPlayer!(i),
                          child: Column(
                            children: [
                              CharacterAvatar(ps[i].character, size: size, aura: false, fly: true),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(
                                  color: ps[i].color,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Colors.white, width: 2),
                                  boxShadow: const [
                                    BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 3)),
                                  ],
                                ),
                                child: Text(
                                  ps[i].name,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    Positioned(
                      // Sol üstteki kapat düğmesiyle çakışmasın: iki yandan boşluk, tek satıra sığdır.
                      left: 64,
                      right: 64,
                      // Kapat düğmesiyle aynı hizada, ekranın tam ortasında.
                      top: (MediaQuery.paddingOf(context).top - 10).clamp(8.0, double.infinity) - 3,
                      height: 40,
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: _Title(widget.title ?? L('MAÇ BAŞLIYOR'), size: 30, pixel: true),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: MediaQuery.paddingOf(context).bottom + 20,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _Title(widget.subtitle ?? Lf('{0} OYUNCU HAZIR', {'0': ps.length}), size: 18),
                          if (widget.footer != null) ...[const SizedBox(height: 12), widget.footer!],
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// Beyaz, kalın, koyu gölgeli başlık.
class _Title extends StatelessWidget {
  const _Title(this.text, {required this.size, this.pixel = false});
  final String text;
  final double size;

  /// Emote paketiyle aynı piksel yazı tipi.
  final bool pixel;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: TextStyle(
      fontFamily: pixel ? pixelFont : null,
      fontSize: size,
      fontWeight: pixel ? FontWeight.w600 : FontWeight.w900,
      letterSpacing: 2,
      color: Colors.white,
      shadows: const [Shadow(color: Color(0x553A6AB0), offset: Offset(0, 4), blurRadius: 0)],
    ),
  );
}

/// Açık mavi gökyüzü: dikey açık şeritler ve yukarı akan rüzgâr çizgileri.
class _SkyPainter extends CustomPainter {
  _SkyPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size s) {
    final r = Offset.zero & s;
    canvas.drawRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5DB8F0), Color(0xFF8ED0F7)],
        ).createShader(r),
    );
    // Yumuşak dikey şeritler.
    for (var k = 0; k < 6; k++) {
      final x = s.width * (k / 6);
      canvas.drawRect(Rect.fromLTWH(x, 0, s.width / 12, s.height), Paint()..color = const Color(0x10FFFFFF));
    }
    // Rüzgâr çizgileri: aşağıdan yukarı hızla akar (düşüş hissi).
    final rnd = Random(4);
    for (var k = 0; k < 18; k++) {
      final x = rnd.nextDouble() * s.width;
      final speed = 0.6 + rnd.nextDouble() * 0.8;
      final len = s.height * (0.08 + rnd.nextDouble() * 0.12);
      final ph = (t * speed * 2 + rnd.nextDouble()) % 1;
      final y = s.height * (1.1 - ph * 1.3);
      canvas.drawLine(
        Offset(x, y),
        Offset(x, y + len),
        Paint()
          ..strokeWidth = 2 + rnd.nextDouble() * 2
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.25 + 0.35 * sin(ph * pi)),
      );
    }
    // Uzakta küçük bulutlar.
    for (final (cx, cy, sc) in [(0.15, 0.9, 1.0), (0.85, 0.15, 0.8), (0.9, 0.95, 1.2)]) {
      final c = Offset(s.width * cx, s.height * ((cy - t * 0.25) % 1.1));
      final u = s.width * 0.06 * sc;
      final p = Paint()..color = const Color(0x88FFFFFF);
      canvas.drawOval(Rect.fromCenter(center: c, width: u * 4, height: u * 1.3), p);
      canvas.drawCircle(c.translate(-u * 0.6, -u * 0.4), u * 0.8, p);
      canvas.drawCircle(c.translate(u * 0.5, -u * 0.5), u, p);
    }
  }

  @override
  bool shouldRepaint(_SkyPainter o) => true;
}
