import 'dart:math';

import 'package:flutter/material.dart';

import '../match/mac_cizim.dart';
import 'joy_settings.dart';

/// Futboldaki piksel joystick: sabit merkez, bölgenin herhangi bir yerinden
/// sürüklenir. [onChanged] -1..1 aralığında yön verir (bırakınca sıfır).
class GameJoystick extends StatefulWidget {
  const GameJoystick({super.key, required this.onChanged, this.size = 132, this.horizontalOnly = false, this.register = true});

  /// false: maçtaki sol alt bölgeye bağlanmaz (ör. ayarlardaki deneme).
  final bool register;
  final ValueChanged<Offset> onChanged;
  final double size;

  /// Yalnız sağ-sol (ör. basketbol, tenis): dikey eksen yok sayılır.
  final bool horizontalOnly;

  @override
  State<GameJoystick> createState() => _GameJoystickState();
}

class _GameJoystickState extends State<GameJoystick> {
  /// Ekrandaki etkin joystick: maçın sol alt bölgesinin herhangi bir yerine
  /// dokunmak onu çalıştırır (yalnız küçük kutusuna değil). [JoyZone] kullanır.
  static _GameJoystickState? active;

  @override
  void initState() {
    super.initState();
    if (widget.register) active = this;
  }

  @override
  void dispose() {
    if (active == this) active = null;
    super.dispose();
  }

  RenderBox? get _box => context.findRenderObject() as RenderBox?;

  /// Bölgeden gelen dokunuş (ekran koordinatı).
  void downGlobal(PointerDownEvent e) {
    final b = _box;
    // Yeni bir parmak joystick bölgesine değerse joystick ona geçer: önceki
    // parmağın kalkışı kaçırıldıysa joystick takılı kalmaz.
    if (b == null || !b.attached || _pointer == e.pointer) return;
    _pointer = e.pointer;
    final l = b.globalToLocal(e.position);
    _anchor = JoySettings.floating ? l : _center;
    _update(l);
  }

  void moveGlobal(PointerMoveEvent e) {
    final b = _box;
    if (b == null || !b.attached || e.pointer != _pointer) return;
    _update(b.globalToLocal(e.position));
  }

  void endGlobal(PointerEvent e) => _end(e);

  Offset _joy = Offset.zero;
  Offset? _anchor;
  int? _pointer;

  double get _size => widget.size * JoySettings.scale;
  Offset get _center => Offset(_size / 2, _size / 2);

  void _down(PointerDownEvent e) {
    if (_pointer == e.pointer) return; // bölge de aynı dokunuşu iletir
    _pointer = e.pointer;
    // Hareketli: merkez parmağın dokunduğu yer (kutunun içinde kalacak şekilde).
    _anchor = JoySettings.floating ? e.localPosition : _center;
    _update(e.localPosition);
  }

  void _update(Offset local) {
    if (_anchor != null) _anchor = JoySettings.follow(_anchor!, local, _size * 0.3);
    var v = JoySettings.vector(local - (_anchor ?? _center), _size * 0.3);
    if (widget.horizontalOnly) v = Offset(v.dx, 0);
    if (!mounted || (v == _joy && !JoySettings.floating)) return;
    setState(() => _joy = v);
    widget.onChanged(v);
  }

  void _end(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    if (!mounted) return; // parmak kalkmadan ekran değişti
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
        // Joystick her zaman kendi yerinde çizilir; parmak nereden sürüklerse
        // sürüklesin yalnız topuz yönü gösterir (sahanın ortasına kaymaz).
        child: CustomPaint(
          size: Size.square(_size),
          painter: JoystickPainter(_joy, horizontalOnly: widget.horizontalOnly),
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
    if (joystickCiz(canvas, o, 12 * u, o + joy * (u * 8))) return;
    disc(canvas, o, 12, u, const Color(0x44000000));
    disc(canvas, o, 12, u, const Color(0xCC0B0A0E), ring: true);
    disc(canvas, o, 11, u, const Color(0x55FFE9A8), ring: true);
    final tick = Paint()..color = const Color(0x99FFE9A8);
    for (final d in horizontalOnly
        ? const [Offset(1, 0), Offset(-1, 0)]
        : const [Offset(0, -1), Offset(1, 0), Offset(0, 1), Offset(-1, 0)]) {
      canvas.drawRect(Rect.fromCenter(center: o + d * 8.5 * u, width: u * 2, height: u * 2), tick);
    }
    // Topuz piksel ızgarasına oturtulmaz: parmağı pürüzsüz izler.
    final k = o + joy * (u * 8);
    disc(canvas, k + Offset(0, u), 6, u, const Color(0x88000000));
    disc(canvas, k, 6, u, const Color(0xFF0B0A0E));
    disc(canvas, k, 5, u, _gold[1]);
    disc(canvas, k - Offset(u * .5, u * .5), 4, u, _gold[3]);
    disc(canvas, k - Offset(u * 1.5, u * 1.5), 2, u, _gold[5]);
  }

  @override
  bool shouldRepaint(JoystickPainter o) => o.joy != joy;
}

/// Maç ekranını saran dokunma bölgesi: ekranın sol alt kısmında herhangi bir
/// yere değen parmak etkin joystick'i çalıştırır (joystick yerinde kalır).
/// Tuşlar sağda olduğundan çakışmaz; kendi kutusundaki dokunuşları joystick
/// zaten alır (aynı parmak iki kez sayılmaz).
class JoyZone extends StatelessWidget {
  const JoyZone({super.key, required this.child});
  final Widget child;

  static bool _inZone(BuildContext context, Offset p) {
    final s = MediaQuery.sizeOf(context);
    final land = s.width > s.height;
    return land ? p.dx < s.width * 0.3 && p.dy > s.height * 0.35 : p.dx < s.width * 0.5 && p.dy > s.height * 0.6;
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (e) {
      final j = _GameJoystickState.active;
      if (j != null && j.mounted && _inZone(context, e.position)) j.downGlobal(e);
    },
    onPointerMove: (e) => _GameJoystickState.active?.moveGlobal(e),
    onPointerUp: (e) => _GameJoystickState.active?.endGlobal(e),
    onPointerCancel: (e) => _GameJoystickState.active?.endGlobal(e),
    child: child,
  );
}
