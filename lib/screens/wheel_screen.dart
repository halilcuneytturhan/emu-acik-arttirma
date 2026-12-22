import '../widgets/pixel_dialog.dart';
import '../l10n/lang.dart';
import 'dart:math';

import 'package:flutter/material.dart';
import '../widgets/toast.dart';
import '../core/ads.dart';
import '../widgets/game_tutorial.dart' show PixelCloseButton;

import '../widgets/sprites.dart';

import '../app/fonts.dart';
import '../app/theme.dart';
import '../core/wallet.dart';
import '../widgets/character_avatar.dart';

/// Günlük ücretsiz çark: dilimler jeton, elmas veya karakter verir.
Future<void> showWheel(BuildContext context) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    opaque: false,
    barrierDismissible: true,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (_, _, _) => const _WheelScreen(),
    transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
  ),
);

class _WheelScreen extends StatefulWidget {
  const _WheelScreen();

  @override
  State<_WheelScreen> createState() => _WheelScreenState();
}

class _WheelScreenState extends State<_WheelScreen> with SingleTickerProviderStateMixin {
  final w = Wallet.instance;
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));
  double _from = 0, _to = 0;
  int? _won;

  static const _colors = [
    Color(0xFFB8344B),
    Color(0xFFE6B53A),
    Color(0xFF7A1628),
    Color(0xFF2FBF86),
    Color(0xFFB8344B),
    Color(0xFF7C6CF0),
    Color(0xFF7A1628),
    Color(0xFF5B8AF5),
  ];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _showOdds() => showDialog<void>(
    context: context,
    builder: (ctx) => PixelAlertDialog(
      title: Text(L('Ödül olasılıkları')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final e in Wallet.odds.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(child: Text(e.key, style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w700))),
                  Text('%${e.value.toStringAsFixed(e.value == e.value.roundToDouble() ? 0 : 1)}', style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
        ],
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(L('Tamam')))],
    ),
  );

  bool _watching = false;

  /// Ücretsiz hak bitti: reklam izlenirse çark hemen yeniden döner.
  Future<void> _adSpin() async {
    setState(() => _watching = true);
    final ok = await Ads.instance.watchForSpin();
    if (!mounted) return;
    setState(() => _watching = false);
    if (ok) {
      _spin();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(emuSnack(L('Reklam şu an hazır değil. Biraz sonra tekrar dene.')));
    }
  }

  void _spin() {
    if (!w.canSpin || _c.isAnimating) return;
    final i = w.spin();
    final n = Wallet.prizes.length;
    final seg = 2 * pi / n;
    // Kazanan dilimin ortası üstteki oka gelsin.
    final target = -(i * seg + seg / 2);
    final base = _to - (_to % (2 * pi));
    _from = _to;
    _to = base + 6 * 2 * pi + (target % (2 * pi));
    setState(() => _won = null);
    _c.forward(from: 0).then((_) {
      if (mounted) setState(() => _won = i);
    });
  }

  @override
  Widget build(BuildContext context) {
    final prize = _won == null ? null : Wallet.prizes[_won!];
    return Material(
      color: const Color(0xE60E0D12),
      child: SafeArea(
        child: Stack(
          children: [
            Positioned(
              right: 8,
              top: 8,
              child: PixelCloseButton(onTap: () => Navigator.pop(context)),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    L('GÜNLÜK ÇARK'),
                    style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                      color: EmuColors.gold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    w.pro ? L('Pro: günde 2 ücretsiz çevirme') : L('Günde 1 ücretsiz, 1 de reklamla çevirme'),
                    style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, color: Color(0xB3FFFFFF)),
                  ),
                  TextButton(
                    onPressed: _showOdds,
                    child: Text(
                      L('Olasılıklar'),
                      style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, color: EmuColors.gold, fontWeight: FontWeight.w800, decoration: TextDecoration.underline, decorationColor: EmuColors.gold),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Kısa ekranda çark küçülür, düğme ekrandan taşmaz.
                  SizedBox.square(
                    dimension: (MediaQuery.sizeOf(context).height - 330).clamp(180.0, 300.0),
                    child: FittedBox(child: SizedBox.square(dimension: 300, child: Stack(
                      alignment: Alignment.center,
                      children: [
                        AnimatedBuilder(
                          animation: _c,
                          builder: (_, _) {
                            final t = Curves.easeOutQuart.transform(_c.value);
                            return Transform.rotate(
                              angle: _from + (_to - _from) * t,
                              child: CustomPaint(size: const Size.square(290), painter: _WheelPainter(_colors)),
                            );
                          },
                        ),
                        // Orta göbek
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: EmuColors.onGold,
                            border: Border.all(color: EmuColors.gold, width: 4),
                          ),
                          child: const Center(
                            child: Text(
                              'EMU',
                              style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900, color: EmuColors.gold, fontSize: 15),
                            ),
                          ),
                        ),
                        // Ok (üstte)
                        Positioned(
                          top: 0,
                          child: CustomPaint(size: const Size(34, 34), painter: _PointerPainter()),
                        ),
                      ],
                    ))),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    height: 90,
                    child: prize == null
                        ? null
                        : Column(
                            children: [
                              if (prize.character != null)
                                CharacterAvatar(characterById(prize.character!)!, size: 52)
                              else
                                Sprite(prize.tokens > 0 ? 'bolt' : 'gem', size: 48, cells: 16),
                              const SizedBox(height: 6),
                              Text(
                                prize.character != null
                                    ? Lf('Yeni karakter: {0}!', {'0': characterById(prize.character!)!.name})
                                    : Lf('Kazandın: {0}', {'0': prize.label}),
                                style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 10),
                  ListenableBuilder(
                    listenable: w,
                    builder: (_, _) {
                      final ad = w.canAdSpin;
                      final spin = FilledButton(
                        onPressed: _c.isAnimating || _watching
                            ? null
                            : w.canSpin
                            ? _spin
                            : ad
                            ? _adSpin
                            : null,
                        style: FilledButton.styleFrom(minimumSize: Size(w.canSpin ? 220 : 0, 54)),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (ad) ...[const Icon(Icons.play_circle_fill, size: 22), const SizedBox(width: 6)],
                              Text(
                                w.canSpin ? L('ÇEVİR') : ad ? L('REKLAM İZLE, 1 KEZ DAHA ÇEVİR') : L('Yarın tekrar gel'),
                                style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 1.5),
                              ),
                            ],
                          ),
                        ),
                      );
                      if (w.canSpin || _c.isAnimating) return spin;
                      // Çevrildi: yanında çarkı kapatan "Tamam" (sağ üstteki X ile aynı).
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Row(
                          children: [
                            Expanded(flex: 3, child: spin),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: FilledButton(
                                onPressed: () => Navigator.pop(context),
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 54),
                                  backgroundColor: EmuColors.gold,
                                  foregroundColor: Colors.black,
                                ),
                                child: Text(L('Tamam'), style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 18, fontWeight: FontWeight.w900)),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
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

class _WheelPainter extends CustomPainter {
  _WheelPainter(this.colors);
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final n = Wallet.prizes.length;
    final seg = 2 * pi / n;
    canvas.drawCircle(c, r, Paint()..color = EmuColors.gold);
    for (var i = 0; i < n; i++) {
      // Dilim i, üstten (−π/2) başlayarak saat yönünde.
      final start = -pi / 2 + i * seg;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r - 8),
        start,
        seg,
        true,
        Paint()..color = colors[i % colors.length],
      );
      canvas.drawLine(
        c,
        c + Offset(cos(start), sin(start)) * (r - 8),
        Paint()
          ..color = const Color(0x55FFFFFF)
          ..strokeWidth = 2,
      );
      final mid = start + seg / 2;
      canvas.save();
      canvas.translate(c.dx + cos(mid) * r * 0.62, c.dy + sin(mid) * r * 0.62);
      canvas.rotate(mid + pi / 2);
      final tp = TextPainter(
        text: TextSpan(
          text: Wallet.prizes[i].label.replaceAll(' ', '\n'),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            height: 1.05,
            fontFamily: AppFonts.family,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
    // Kenardaki ışıklar
    for (var k = 0; k < n * 2; k++) {
      final a = k * pi / n;
      canvas.drawCircle(c + Offset(cos(a), sin(a)) * (r - 4), 3, Paint()..color = const Color(0xFFFFF4C8));
    }
  }

  @override
  bool shouldRepaint(_WheelPainter o) => false;
}

class _PointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(s.width, 0)
      ..lineTo(s.width / 2, s.height)
      ..close();
    canvas.drawShadow(p, Colors.black, 4, false);
    canvas.drawPath(p, Paint()..color = Colors.white);
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = EmuColors.bordoDark,
    );
  }

  @override
  bool shouldRepaint(_PointerPainter o) => false;
}
