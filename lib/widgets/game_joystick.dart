import 'dart:math';

import 'package:flutter/material.dart';

import 'joy_settings.dart';

/// Futboldaki piksel joystick: sabit merkez, bölgenin herhangi bir yerinden
/// sürüklenir. [onChanged] -1..1 aralığında yön verir (bırakınca sıfır).
class GameJoystick extends StatefulWidget {
  const GameJoystick({super.key, required this.onChanged, this.size = 132, this.horizontalOnly = false});
  final ValueChanged<Offset> onChanged;
  final double size;

  /// Yalnız sağ-sol (ör. basketbol, tenis): dikey eksen yok sayılır.
  final bool horizontalOnly;

  @override
  State<GameJoystick> createState() => _GameJoystickState();
}

class _GameJoystickState extends State<GameJoystick> {
  Offset _joy = Offset.zero;
  Offset? _anchor;
  int? _pointer;

  double get _size => widget.size * JoySettings.scale;
  Offset get _center => Offset(_size / 2, _size / 2);

  void _down(PointerDownEvent e) {
    if (_pointer != null) return;
    _pointer = e.pointer;
    // Hareketli: merkez parmağın dokunduğu yer (kutunun içinde kalacak şekilde).
    _anchor = JoySettings.floating ? e.localPosition : _center;
    _update(e.localPosition);
  }

  void _update(Offset local) {
    var v = JoySettings.vector(local - (_anchor ?? _center), _size * 0.3);
    if (widget.horizontalOnly) v = Offset(v.dx, 0);
    if (v == _joy) return;
    setState(() => _joy = v);
    widget.onChanged(v);
  }

  void _end(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    setState(() {
      _joy = Offset.zero;
      _anchor = null;
    });
    widget.onChanged(Offset.zero);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: JoySettings.changed,
    builder: (context, _, _) => Listener(
      // Ham dokunuş: sürükleme eşiği beklenmez, ilk dokunuşta tepki verir.
      behavior: HitTestBehavior.opaque,
      onPointerDown: _down,
      onPointerMove: (e) {
        if (e.pointer == _pointer) _update(e.localPosition);
      },
      onPointerUp: _end,
      onPointerCancel: _end,
      child: SizedBox.square(
        dimension: _size,
        child: Transform.translate(
          offset: (_anchor ?? _center) - _center,
          child: CustomPaint(
            size: Size.square(_size),
            painter: JoystickPainter(_joy, horizontalOnly: widget.horizontalOnly),
          ),
        ),
      ),
    ),
  );
}

class JoystickPainter extends CustomPainter {
  JoystickPainter(this.joy, {this.horizontalOnly = false});
  final Offset joy;
  final bool horizontalOnly;

  static const _gold = [
    Color(0xFF5A3A0A),
    Color(0xFF8A5A12),
    Color(0xFFB8801E),
    Color(0xFFE6B53A),
    Color(0xFFF5D06A),
    Color(0xFFFFF0B8),
  ];

  static void disc(Canvas c, Offset o, int r, double u, Color col, {bool ring = false}) {
    final p = Paint()..color = col;
    for (var y = -r; y < r; y++) {
      final yy = y + 0.5;
      final w = sqrt(max(0, r * r - yy * yy));
      final x0 = (-w).round(), x1 = w.round();
      if (ring) {
        final inner = sqrt(max(0, (r - 1.4) * (r - 1.4) - yy * yy)).round();
        c.drawRect(Rect.fromLTWH(o.dx + x0 * u, o.dy + y * u, (-inner - x0) * u + .5, u + .5), p);
        c.drawRect(Rect.fromLTWH(o.dx + inner * u, o.dy + y * u, (x1 - inner) * u + .5, u + .5), p);
      } else {
        c.drawRect(Rect.fromLTWH(o.dx + x0 * u, o.dy + y * u, (x1 - x0) * u + .5, u + .5), p);
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final u = (size.width / 27).floorToDouble().clamp(2.0, 6.0);
    final o = Offset((size.width / 2 / u).roundToDouble() * u, (size.height / 2 / u).roundToDouble() * u);
    disc(canvas, o, 12, u, const Color(0x44000000));
    disc(canvas, o, 12, u, const Color(0xCC0B0A0E), ring: true);
    disc(canvas, o, 11, u, const Color(0x55FFE9A8), ring: true);
    final tick = Paint()..color = const Color(0x99FFE9A8);
    for (final d in horizontalOnly
        ? const [Offset(1, 0), Offset(-1, 0)]
        : const [Offset(0, -1), Offset(1, 0), Offset(0, 1), Offset(-1, 0)]) {
      canvas.drawRect(Rect.fromCenter(center: o + d * 8.5 * u, width: u * 2, height: u * 2), tick);
    }
    var k = o + joy * (u * 8);
    k = Offset((k.dx / u).roundToDouble() * u, (k.dy / u).roundToDouble() * u);
    disc(canvas, k + Offset(0, u), 6, u, const Color(0x88000000));
    disc(canvas, k, 6, u, const Color(0xFF0B0A0E));
    disc(canvas, k, 5, u, _gold[1]);
    disc(canvas, k - Offset(u * .5, u * .5), 4, u, _gold[3]);
    disc(canvas, k - Offset(u * 1.5, u * 1.5), 2, u, _gold[5]);
  }

  @override
  bool shouldRepaint(JoystickPainter o) => o.joy != joy;
}
