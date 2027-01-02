import 'dart:math';

import 'package:flutter/material.dart';

import '../match/mac_cizim.dart';
import 'joy_settings.dart';

import 'sprites.dart';

/// Konsol tarzı yuvarlak oyun tuşu (basılı tutma, şarj halkası, tam bölge).
class GameOrb extends StatefulWidget {
  const GameOrb({
    super.key,
    required this.label,
    required this.sprite,
    required this.size,
    required this.ramp,
    required this.onDown,
    this.onUp,
    this.charge,
    this.sweet = false,
  });
  final String label, sprite;
  final double size;
  final List<Color> ramp;
  final VoidCallback onDown;
  final VoidCallback? onUp;
  final double? charge;
  final bool sweet;

  @override
  State<GameOrb> createState() => GameOrbState();
}

class GameOrbState extends State<GameOrb> {
  bool _down = false;
  void _set(bool v) {
    if (_down == v) return;
    setState(() => _down = v);
    v ? widget.onDown() : widget.onUp?.call();
  }

  @override
  Widget build(BuildContext context) {
    // Oyuncunun tuş boyutu ayarı.
    final s = widget.size * JoySettings.buttons;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: SizedBox(
        width: s,
        height: s + 4,
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _GameOrbPainter(widget.ramp, _down, widget.charge, widget.sweet))),
            Positioned(
              left: 0,
              right: 0,
              top: s * 0.2 + (_down ? 3 : 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Sprite(widget.sprite, size: s * 0.34, cells: 16),
                  // Yazı tuşun dışına taşmasın: sığmazsa küçülür.
                  SizedBox(
                    width: s * 0.72,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                    widget.label,
                    maxLines: 1,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: max(11.0, s * 0.14),
                      letterSpacing: 1.4,
                      color: widget.ramp[5],
                      shadows: [Shadow(color: widget.ramp[0], offset: const Offset(1.5, 1.5))],
                    ),
                  ),
                    ),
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

class _GameOrbPainter extends CustomPainter {
  _GameOrbPainter(this.ramp, this.down, this.charge, this.sweet);
  final List<Color> ramp;
  final bool down, sweet;
  final double? charge;

  @override
  void paint(Canvas canvas, Size size) {
    if (tusCiz(canvas, size, ramp, basili: down, dolum: charge, yesil: sweet)) return;
    final u = (size.width / 30).clamp(1.5, 4.0);
    final r = size.width / 2 - u * 2;
    final c = Offset(size.width / 2, size.width / 2 + (down ? u : 0));
    void disc(Offset o, double rr, Color col) {
      final p = Paint()..color = col;
      final n = (rr / u).round();
      for (var y = -n; y < n; y++) {
        final w = sqrt(max(0, n * n - (y + 0.5) * (y + 0.5))).round();
        canvas.drawRect(Rect.fromLTWH(o.dx - w * u, o.dy + y * u, w * 2 * u + 0.5, u + 0.5), p);
      }
    }

    if (!down) disc(c + Offset(0, u * 1.5), r, const Color(0x88000000));
    disc(c, r, const Color(0xFF0B0A0E));
    disc(c, r - u, ramp[1]);
    disc(c - Offset(0, u * 0.6), r - u * 2, down ? ramp[2] : ramp[3]);
    disc(c + Offset(0, r * 0.35), r * 0.55, down ? ramp[1] : ramp[2]);
    disc(c - Offset(r * 0.42, r * 0.5), r * 0.16, ramp[5]);
    if (charge != null) {
      const n = 20;
      final filled = (charge! * n).floor();
      for (var i = 0; i < n; i++) {
        final a = -pi / 2 + i / n * 2 * pi;
        final at = c + Offset(cos(a), sin(a)) * (r + u * 0.3);
        final k = i / n;
        final inSweet = sweet && (k - 0.75).abs() < 0.1;
        canvas.drawRect(Rect.fromCenter(center: at, width: u * 2.2, height: u * 2.2), Paint()..color = const Color(0xFF0B0A0E));
        canvas.drawRect(
          Rect.fromCenter(center: at, width: u * 1.4, height: u * 1.4),
          Paint()
            ..color = i < filled
                ? (inSweet ? const Color(0xFF3CF07A) : const Color(0xFFFFE9A8))
                : (inSweet ? const Color(0xFF1C5A30) : const Color(0xFF2A2931)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_GameOrbPainter o) => true;
}

