import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'emu_coin.dart';

/// Ekrandaki tek bir para: uçuşta, masada ya da geri dönüşte.
class FxCoin {
  FxCoin({required this.seat, required this.color});
  final int seat;
  final Color color;

  Offset from = Offset.zero;
  Offset to = Offset.zero;
  double t0 = 0;
  double dur = 0.5;

  /// Masaya mı gidiyor / masada mı? false ise hedefe varınca kaybolur.
  bool toPile = true;
  double arc = 120;
  double spins = 1.5;
  double landedAt = -1;
  double restAngle = 0;
  bool arrived = false;
  VoidCallback? onArrive;

  double _ease(double t) => Curves.easeOutCubic.transform(t);

  /// Uçuş ilerlemesi (0..1); başlamadıysa negatif.
  double progress(double now) => dur <= 0 ? 1 : ((now - t0) / dur).clamp(-1.0, 1.0);

  Offset position(double now) {
    final p = progress(now);
    if (p <= 0) return from;
    if (p >= 1) return to;
    final e = _ease(p);
    final ctrl = Offset((from.dx + to.dx) / 2, min(from.dy, to.dy) - arc);
    final a = Offset.lerp(from, ctrl, e)!;
    final b = Offset.lerp(ctrl, to, e)!;
    return Offset.lerp(a, b, e)!;
  }
}

/// Paraların fırlatılması, masada birikmesi, sekmesi ve dağıtılması.
/// Koordinatlar [CoinLayer]'ın yerel koordinatlarıdır.
class CoinFx extends ChangeNotifier {
  CoinFx({this.coinSize = 34});
  final double coinSize;
  final List<FxCoin> coins = [];
  double now = 0;

  /// Para masaya düşünce (ses için).
  VoidCallback? onLand;

  final _rng = Random(7);

  bool get active => coins.any((c) => !c.arrived || (c.landedAt >= 0 && now - c.landedAt < 0.45));

  /// Masadaki (veya masaya uçan) para sayısı.
  int pileCount(int seat) => coins.where((c) => c.toPile && c.seat == seat).length;

  void launch({
    required int seat,
    required Color color,
    required Offset from,
    required Offset to,
    double delay = 0,
    double duration = 0.52,
  }) {
    final c = FxCoin(seat: seat, color: color)
      ..from = from
      ..to = to
      ..t0 = now + delay
      ..dur = duration
      ..arc = 70 + (from - to).distance * 0.35
      ..spins = 1.2 + _rng.nextDouble() * 1.2
      ..restAngle = (_rng.nextDouble() - 0.5) * 0.12;
    coins.add(c);
    notifyListeners();
  }

  void _retarget(FxCoin c, Offset to, {double delay = 0, double duration = 0.5, VoidCallback? onArrive}) {
    c
      ..from = c.position(now)
      ..to = to
      ..t0 = now + delay
      ..dur = duration
      ..arc = 40 + (c.from - to).distance * 0.25
      ..toPile = false
      ..arrived = false
      ..landedAt = -1
      ..onArrive = onArrive;
  }

  /// [seat] koltuğunun son [n] parasını [to] noktasına geri gönderir.
  void recall(int seat, int n, Offset to) {
    final mine = coins.where((c) => c.toPile && c.seat == seat).toList().reversed.take(n).toList();
    for (var i = 0; i < mine.length; i++) {
      _retarget(mine[i], to, delay: i * 0.035);
    }
    if (mine.isNotEmpty) notifyListeners();
  }

  /// Görünüm değişince masadaki paraları yeni yerlerine kaydırır (masada kalırlar).
  void movePile(Offset Function(int seat, int k) slot) {
    final count = <int, int>{};
    for (final c in coins.where((c) => c.toPile).toList()) {
      final k = count[c.seat] = (count[c.seat] ?? -1) + 1;
      _retarget(c, slot(c.seat, k), duration: 0.35);
      c.toPile = true;
    }
    notifyListeners();
  }

  /// Masadaki tüm paraları dağıtır (kazanan → kasa, diğerleri → sahipleri).
  void sweep(Offset Function(FxCoin c) target, {double delay = 0}) {
    final pile = coins.where((c) => c.toPile).toList();
    for (var i = 0; i < pile.length; i++) {
      _retarget(pile[i], target(pile[i]), delay: delay + i * 0.025, duration: 0.6);
    }
    if (pile.isNotEmpty) notifyListeners();
  }

  void tick(double t) {
    now = t;
    var removed = false;
    for (final c in coins) {
      if (!c.arrived && c.progress(now) >= 1) {
        c.arrived = true;
        if (c.toPile) {
          c.landedAt = now;
          onLand?.call();
        }
        c.onArrive?.call();
      }
    }
    final before = coins.length;
    coins.removeWhere((c) => c.arrived && !c.toPile);
    removed = coins.length != before;
    if (removed || active) notifyListeners();
  }
}

class CoinLayer extends StatefulWidget {
  const CoinLayer({super.key, required this.fx});
  final CoinFx fx;

  @override
  State<CoinLayer> createState() => _CoinLayerState();
}

class _CoinLayerState extends State<CoinLayer> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  CoinSprites? _sprites;
  double _offset = 0;

  @override
  void initState() {
    super.initState();
    widget.fx.addListener(_wake);
  }

  void _wake() {
    if (!_ticker.isActive && widget.fx.active) {
      _offset = widget.fx.now;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    widget.fx.tick(_offset + elapsed.inMicroseconds / 1e6);
    if (!widget.fx.active) _ticker.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pr = MediaQuery.devicePixelRatioOf(context);
    if (_sprites?.pixelRatio != pr) {
      _sprites?.dispose();
      _sprites = CoinSprites(size: widget.fx.coinSize, pixelRatio: pr);
    }
  }

  @override
  void dispose() {
    widget.fx.removeListener(_wake);
    _ticker.dispose();
    _sprites?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(painter: _CoinPainter(widget.fx, _sprites!), size: Size.infinite),
    ),
  );
}

class _CoinPainter extends CustomPainter {
  _CoinPainter(this.fx, this.sprites) : super(repaint: fx);
  final CoinFx fx;
  final CoinSprites sprites;

  @override
  void paint(Canvas canvas, Size size) {
    final now = fx.now;
    final logical = sprites.logicalSize;
    final paint = Paint()..filterQuality = FilterQuality.medium;
    // Önce masadakiler, sonra uçanlar (üstte).
    final resting = fx.coins.where((c) => c.arrived || c.progress(now) <= 0).toList();
    final flying = fx.coins.where((c) => !c.arrived && c.progress(now) > 0).toList();
    for (final c in resting) {
      if (c.progress(now) <= 0 && !c.arrived) continue; // henüz fırlatılmadı
      var p = c.to;
      if (c.landedAt >= 0) {
        final u = ((now - c.landedAt) / 0.42).clamp(0.0, 1.0);
        // İki küçük sekme, sönümlü.
        p = p.translate(0, -(sin(u * pi * 2).abs()) * 9 * (1 - u));
      }
      final sh = sprites.shadow;
      canvas.drawImageRect(
        sh,
        Rect.fromLTWH(0, 0, sh.width.toDouble(), sh.height.toDouble()),
        Rect.fromCenter(
          center: c.to.translate(0, logical.width * 0.5),
          width: sprites.shadowSize.width + 2 * CoinSprites.shadowPad,
          height: sprites.shadowSize.height + 2 * CoinSprites.shadowPad,
        ),
        paint,
      );
      _drawCoin(canvas, sprites.of(c.color), p, logical, angle: c.restAngle, flip: 1, scale: 1, paint: paint);
    }
    for (final c in flying) {
      final t = c.progress(now);
      final p = c.position(now);
      final lift = sin(t * pi);
      final flip = cos(t * pi * 2 * c.spins).abs().clamp(0.18, 1.0);
      _drawCoin(
        canvas,
        sprites.of(c.color),
        p,
        logical,
        angle: t * pi * 2 * c.spins * 0.35 + c.restAngle * t,
        flip: flip,
        scale: 1 + 0.28 * lift,
        paint: paint,
      );
    }
  }

  void _drawCoin(
    Canvas canvas,
    ui.Image img,
    Offset center,
    Size logical, {
    required double angle,
    required double flip,
    required double scale,
    required Paint paint,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.scale(scale * flip, scale);
    final dst = Rect.fromCenter(center: Offset.zero, width: logical.width, height: logical.height);
    canvas.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), dst, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CoinPainter old) => old.sprites != sprites || old.fx != fx;
}
