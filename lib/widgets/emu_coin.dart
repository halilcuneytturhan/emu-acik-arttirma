import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/currency.dart';

import '../app/fonts.dart';

/// Bir renkten türetilen para tonları.
class CoinTones {
  CoinTones(Color base)
    : face = base,
      rim = Color.lerp(base, Colors.white, 0.42)!,
      light = Color.lerp(base, Colors.white, 0.62)!,
      inner = Color.lerp(base, Colors.black, 0.08)!,
      shade = Color.lerp(base, Colors.black, 0.32)!,
      edge = Color.lerp(base, Colors.black, 0.45)!,
      edgeDeep = Color.lerp(base, Colors.black, 0.62)!;

  final Color face, rim, light, inner, shade, edge, edgeDeep;
}

/// EMU oyun parası: yuvarlak, hafif tırtıklı kenar, kabartmalı "Ǝ" simgesi,
/// alt kenarda kalınlık (üç boyut hissi). Tamamen vektörel çizilir; gerçek
/// para görseli veya emoji kullanılmaz.
///
/// Paranın kendisi (iç disk, simge, yazı) her zaman altındır; dış halka,
/// tırtıklar ve kalınlık oynayan oyuncunun renginde ([color]) çizilir.
///
/// [size] paranın yüz çapıdır; kalınlık için altta `size * 0.1` ek yer kaplar.
class EmuCoinPainter extends CustomPainter {
  EmuCoinPainter(this.color, {this.label = true, this.glyph = true});
  final Color color;
  final bool label;
  final bool glyph;

  static const thickness = 0.1;

  /// Paranın sabit altın yüzü.
  static const gold = Color(0xFFE2B03A);

  @override
  void paint(Canvas canvas, Size size) => paintCoin(canvas, Offset.zero, size.width, color, label: label, glyph: glyph);

  /// [topLeft] noktasından başlayarak [d] çaplı parayı çizer.
  static void paintCoin(Canvas canvas, Offset topLeft, double d, Color color, {bool label = true, bool glyph = true}) {
    final cur = Currency.instance;
    if (glyph && cur.isNote) return paintNote(canvas, topLeft, d, color);
    final t = CoinTones(color); // oyuncu rengi: halka, tırtık, kalınlık
    final g = CoinTones(cur.coinFace); // para birimine göre metal: iç disk, simge
    final ringTone = CoinTones(cur.coinRing);
    final symbol = cur.coinGlyph;
    final r = d / 2;
    final c = topLeft + Offset(r, r);
    final depth = d * thickness;

    // Kalınlık (yan yüz): koyu bant + tırtık çizgileri.
    final edgeRect = Rect.fromCircle(center: c + Offset(0, depth), radius: r);
    canvas.drawCircle(c + Offset(0, depth), r, Paint()..color = t.edgeDeep);
    canvas.drawRect(Rect.fromLTRB(c.dx - r, c.dy, c.dx + r, c.dy + depth), Paint()..color = t.edge);
    canvas.save();
    canvas.clipPath(
      Path()
        ..addRect(Rect.fromLTRB(c.dx - r, c.dy, c.dx + r, c.dy + depth))
        ..addOval(edgeRect),
    );
    final ridge = Paint()
      ..color = t.edgeDeep.withValues(alpha: 0.7)
      ..strokeWidth = max(0.6, d * 0.012);
    for (var k = 1; k < 18; k++) {
      final a = pi * k / 18;
      final x = c.dx - r * cos(a);
      canvas.drawLine(Offset(x, c.dy + depth * 0.2), Offset(x, c.dy + depth + r * sin(a) * 0.02 + depth * 0.4), ridge);
    }
    canvas.restore();

    // Yüz: hafif radyal gradyan (dokulu metal hissi).
    final faceRect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 1.05,
          colors: [t.rim, t.face, t.shade],
          stops: const [0, 0.55, 1],
        ).createShader(faceRect),
    );

    // Dış halka ve tırtıklar.
    final ringR = r * 0.84;
    final tick = Paint()
      ..color = t.light.withValues(alpha: 0.85)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = max(0.8, d * 0.028);
    const ticks = 28;
    for (var k = 0; k < ticks; k++) {
      final a = 2 * pi * k / ticks;
      final dir = Offset(cos(a), sin(a));
      canvas.drawLine(c + dir * (r * 0.89), c + dir * (r * 0.95), tick);
    }
    canvas.drawCircle(
      c,
      ringR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1, d * 0.035)
        ..color = ringTone.light,
    );

    // İç disk (biraz çökük): üstte gölge, altta ışık.
    final innerR = ringR * 0.94;
    final innerRect = Rect.fromCircle(center: c, radius: innerR);
    canvas.drawCircle(
      c,
      innerR,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [g.shade, g.inner, g.rim],
          stops: const [0, 0.4, 1],
        ).createShader(innerRect),
    );

    final u = d * 0.05;

    if (glyph && symbol != null) {
      // Para biriminin simgesi kabartma olarak (₺, $, € ya da kendi simgen).
      TextPainter tp(Color col) => TextPainter(
        text: TextSpan(
          text: symbol,
          style: TextStyle(
            color: col,
            fontSize: d * (symbol.length == 1 ? 0.44 : (symbol.length == 2 ? 0.3 : 0.22)),
            fontWeight: FontWeight.w900,
            fontFamily: AppFonts.family,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final sh = tp(g.edge.withValues(alpha: 0.9));
      final o = c - Offset(sh.width / 2, sh.height / 2);
      sh.paint(canvas, o + Offset(-u * 0.35, u * 0.45));
      tp(Color.lerp(g.light, Colors.white, 0.35)!).paint(canvas, o);
    } else if (glyph) {
      _paintEmuFace(canvas, c, innerR, d, g);
    }

    // Parlama.
    canvas.save();
    canvas.clipPath(Path()..addOval(faceRect));
    canvas.drawOval(
      Rect.fromLTWH(c.dx - r * 0.95, c.dy - r * 1.05, r * 1.3, r * 0.9),
      Paint()
        ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: 0.22), Colors.white.withValues(alpha: 0)])
            .createShader(Rect.fromLTWH(c.dx - r * 0.95, c.dy - r * 1.05, r * 1.3, r * 0.9)),
    );
    canvas.restore();
  }

  /// EMU'nun kendine has yüzü: güneş ışınları, inci halka, ortada
  /// kurdele üzerinde "EMU" yazısı, üstte ve altta küçük yıldızlar.
  static void _paintEmuFace(Canvas canvas, Offset c, double innerR, double d, CoinTones g) {
    // Güneş ışınları.
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: innerR)));
    final ray = Paint()..color = g.light.withValues(alpha: 0.22);
    const n = 16;
    for (var k = 0; k < n; k++) {
      final a0 = 2 * pi * k / n, a1 = a0 + pi / n * 0.55;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..lineTo(c.dx + cos(a0) * innerR, c.dy + sin(a0) * innerR)
          ..lineTo(c.dx + cos(a1) * innerR, c.dy + sin(a1) * innerR)
          ..close(),
        ray,
      );
    }
    canvas.restore();
    // İnci halka.
    if (d >= 22) {
      final dot = Paint()..color = Color.lerp(g.light, Colors.white, 0.4)!.withValues(alpha: 0.85);
      final br = innerR * 0.86;
      const m = 20;
      for (var k = 0; k < m; k++) {
        final a = 2 * pi * k / m;
        canvas.drawCircle(c + Offset(cos(a), sin(a)) * br, max(0.5, d * 0.011), dot);
      }
    }
    // Kurdele.
    final w = innerR * 1.78, h = d * 0.2;
    final band = RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: w, height: h), Radius.circular(h * 0.22));
    canvas.drawRRect(band.shift(Offset(0, d * 0.018)), Paint()..color = g.edge.withValues(alpha: 0.6));
    canvas.drawRRect(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(g.edge, Colors.black, 0.05)!, Color.lerp(g.edge, Colors.black, 0.35)!],
        ).createShader(band.outerRect),
    );
    canvas.drawRRect(
      band.deflate(max(0.6, d * 0.012)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(0.5, d * 0.01)
        ..color = g.light.withValues(alpha: 0.55),
    );
    final tp = TextPainter(
      text: TextSpan(
        text: 'EMU',
        style: TextStyle(
          color: Color.lerp(g.light, Colors.white, 0.5),
          fontSize: h * 0.78,
          fontWeight: FontWeight.w900,
          letterSpacing: h * 0.08,
          fontFamily: AppFonts.family,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2 - h * 0.04, tp.height / 2));
    // Yıldızlar.
    void star(Offset o, double s) {
      final p = Path();
      for (var k = 0; k < 8; k++) {
        final rr = k.isEven ? s : s * 0.42;
        final a = -pi / 2 + pi * k / 4;
        final pt = o + Offset(cos(a), sin(a)) * rr;
        k == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
      }
      canvas.drawPath(p..close(), Paint()..color = g.edge.withValues(alpha: 0.85));
      canvas.drawPath(p.shift(Offset(0, -d * 0.008)), Paint()..color = Color.lerp(g.light, Colors.white, 0.45)!);
    }

    star(c - Offset(0, innerR * 0.52), d * 0.075);
    star(c + Offset(0, innerR * 0.52), d * 0.075);
  }

  /// Kağıt para: oyuncu renginde çerçeve, para biriminin renginde kâğıt,
  /// guilloche çizgileri, ortada madalyon içinde simge, köşelerde küçük simge.
  static void paintNote(Canvas canvas, Offset topLeft, double d, Color color) {
    final cur = Currency.instance;
    final t = CoinTones(color);
    final p = CoinTones(cur.coinFace);
    final symbol = cur.coinGlyph ?? 'EMU';
    final w = d * 1.0, h = d * 0.6;
    final total = d * (1 + thickness);
    final o = topLeft + Offset(0, (total - h) / 2);
    final outer = RRect.fromRectAndRadius(o & Size(w, h), Radius.circular(d * 0.05));

    // Gölge ve hafif kalınlık (üst üste kâğıt).
    canvas.drawRRect(outer.shift(Offset(0, d * 0.05)), Paint()..color = t.edgeDeep.withValues(alpha: 0.85));
    canvas.drawRRect(outer, Paint()..color = t.face);
    final inner = outer.deflate(d * 0.045);
    canvas.drawRRect(
      inner,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.light, p.face, p.inner],
          stops: const [0, 0.5, 1],
        ).createShader(inner.outerRect),
    );

    // Guilloche: ince dalgalı çizgiler.
    canvas.save();
    canvas.clipRRect(inner);
    final wave = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(0.5, d * 0.006)
      ..color = p.edge.withValues(alpha: 0.28);
    final ir = inner.outerRect;
    for (var k = 0; k < 7; k++) {
      final path = Path();
      final y0 = ir.top + ir.height * (k + 0.5) / 7;
      for (var x = 0.0; x <= ir.width; x += ir.width / 40) {
        final y = y0 + sin(x / ir.width * pi * 4 + k) * ir.height * 0.05;
        if (x == 0) {
          path.moveTo(ir.left + x, y);
        } else {
          path.lineTo(ir.left + x, y);
        }
      }
      canvas.drawPath(path, wave);
    }
    canvas.restore();
    canvas.drawRRect(
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(0.6, d * 0.012)
        ..color = p.edge.withValues(alpha: 0.6),
    );

    // Ortada madalyon.
    final c = ir.center;
    final med = Rect.fromCenter(center: c, width: h * 0.78, height: h * 0.66);
    canvas.drawOval(med, Paint()..color = p.light.withValues(alpha: 0.9));
    canvas.drawOval(
      med,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(0.6, d * 0.014)
        ..color = p.edge.withValues(alpha: 0.7),
    );

    TextPainter text(String s, double size, Color col) => TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: col,
          fontSize: size,
          fontWeight: FontWeight.w900,
          fontFamily: AppFonts.family,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final big = text(symbol, h * (symbol.length == 1 ? 0.5 : (symbol.length == 2 ? 0.36 : 0.27)), p.edgeDeep);
    big.paint(canvas, c - Offset(big.width / 2, big.height / 2));
    if (d >= 28) {
      final small = text(symbol, h * 0.16, p.edge);
      final m = d * 0.07;
      small.paint(canvas, Offset(ir.left + m * 0.6, ir.top + m * 0.4));
      small.paint(canvas, Offset(ir.right - small.width - m * 0.6, ir.bottom - small.height - m * 0.4));
    }
  }

  @override
  bool shouldRepaint(EmuCoinPainter old) => old.color != color || old.label != label || old.glyph != glyph;
}

/// Tek bir para (statik). Çok sayıda hareketli para için [CoinSprites] kullanılır.
class EmuCoin extends StatelessWidget {
  const EmuCoin({super.key, required this.color, this.size = 32, this.label, this.glyph = true});
  final Color color;
  final double size;
  final bool? label;
  final bool glyph;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size(size, size * (1 + EmuCoinPainter.thickness)),
      painter: EmuCoinPainter(color, label: label ?? size >= 40, glyph: glyph),
    ),
  );
}

/// Renk başına bir kez rasterlenmiş para görüntüsü: onlarca paranın aynı
/// karede çizilmesi 60 FPS'i zorlamaz.
class CoinSprites {
  CoinSprites({required this.size, required this.pixelRatio});
  final double size;
  final double pixelRatio;
  final Map<int, ui.Image> _cache = {};

  Size get logicalSize => Size(size, size * (1 + EmuCoinPainter.thickness));

  ui.Image of(Color color) => _cache.putIfAbsent(Object.hash(color.toARGB32(), Currency.instance.styleKey), () {
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    canvas.scale(pixelRatio);
    EmuCoinPainter.paintCoin(canvas, Offset.zero, size, color, label: size >= 30);
    final pic = rec.endRecording();
    final img = pic.toImageSync((logicalSize.width * pixelRatio).ceil(), (logicalSize.height * pixelRatio).ceil());
    pic.dispose();
    return img;
  });

  ui.Image? _shadow;

  /// Masadaki paranın yumuşak gölgesi: bulanıklık her karede hesaplanmasın diye hazır.
  /// Görüntü, gölge ovalinden her yanda [shadowPad] kadar büyüktür.
  static const shadowPad = 9.0;
  Size get shadowSize => Size(size * 0.9, size * 0.3);
  ui.Image get shadow => _shadow ??= () {
    final rec = ui.PictureRecorder();
    Canvas(rec)
      ..scale(pixelRatio)
      ..drawOval(
        const Offset(shadowPad, shadowPad) & shadowSize,
        Paint()
          ..color = const Color(0x55000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    final pic = rec.endRecording();
    final img = pic.toImageSync(
      ((shadowSize.width + 2 * shadowPad) * pixelRatio).ceil(),
      ((shadowSize.height + 2 * shadowPad) * pixelRatio).ceil(),
    );
    pic.dispose();
    return img;
  }();

  void dispose() {
    _shadow?.dispose();
    _shadow = null;
    for (final i in _cache.values) {
      i.dispose();
    }
    _cache.clear();
  }
}
