import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'slow_loop.dart';

import '../core/outfit.dart';
import '../core/wallet.dart';
import 'kukla.dart';
import 'outfit_paint.dart';
import 'salon.dart';

/// Tatlı, yuvarlak karakter. Hafifçe nefes alır (zıplar), ara ara göz kırpar.
/// Ücretli setlerdeki karakterlerin kendine özel aksesuarı ve setinin
/// renginde parıltısı vardır; Efsane setinde parıltılar döner.
class CharacterAvatar extends StatefulWidget {
  const CharacterAvatar(this.character, {super.key, this.size = 64, this.animate = true, this.aura = true, this.fly = false, this.fps = 30, this.outfit, this.arms = true});
  final EmuCharacter character;
  final double size;
  final bool animate;

  /// Ücretli setin arka parıltısı (küçük ikonlarda kapatılabilir).
  final bool aura;

  /// Uçuş pozu (oyuncu hazır): kollar iki yana açık, havada süzülür,
  /// hafifçe salınır; arkada rüzgâr çizgileri akar.
  final bool fly;

  /// Nefes animasyonunun saniyedeki kare sayısı. Menüde düşük tutulur: ekranda
  /// tek bir şey oynasa bile iPhone bütün ekranı yeniden çizer.
  final int fps;

  /// Giyilen parçalar (şapka, kolye, saat, ayakkabı). Boşsa çıplak karakter.
  final Outfit? outfit;

  /// Ayakta dururken iki yanda kollar.
  final bool arms;

  @override
  State<CharacterAvatar> createState() => _CharacterAvatarState();
}

class _CharacterAvatarState extends State<CharacterAvatar> with SingleTickerProviderStateMixin {
  // Her karakter biraz farklı hızda nefes alsın: yan yana dururken senkron olmasın.
  // Nefes/kanat süsü saniyede 30 kare yeterli (ısınmayı azaltır).
  late final Animation<double> _c = widget.animate
      ? SlowLoop(vsync: this, duration: Duration(milliseconds: 2600 + widget.character.id.hashCode.abs() % 900), fps: widget.fps)
      : const AlwaysStoppedAnimation(0.0);

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    final c = _c;
    if (c is SlowLoop) c.dispose();
    super.dispose();
  }

  void _yenile() {
    if (mounted) setState(() {});
  }

  /// Blender modelinden çizilmiş resim; hazır değilse düz çizim görünür.
  ui.Image? _resim(double piksel, {bool kirp = false}) =>
      KuklaResim.al(widget.character, widget.outfit, piksel, kirp: kirp, uc: widget.fly, kol: widget.arms, hazir: _yenile);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Salon.instance,
    builder: (context, _) {
      final piksel = widget.size * (MediaQuery.maybeDevicePixelRatioOf(context) ?? 2);
      final acik = _resim(piksel);
      // Göz kırpma küçük resimde seçilmez: ikinci resim yalnız büyüklerde.
      final kapali = acik != null && widget.animate && widget.size >= 54 ? _resim(piksel, kirp: true) : null;
      return RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) => CustomPaint(
            size: Size.square(widget.size),
            painter: _CharPainter(widget.character, _c.value, widget.aura, widget.fly, widget.outfit, widget.arms, null, acik, kapali),
          ),
        ),
      );
    },
  );
}

/// Dönen vitrin modeli için çizim katmanı: ön yüz, gözleri kapalı ön yüz, sırt.
/// Gölge, parıltı ve nefes bu katmanlarda çizilmez.
enum CharLayer { front, blink, back }

void paintCharacterLayer(Canvas canvas, Size size, EmuCharacter c, Outfit? outfit, CharLayer layer) =>
    _CharPainter(c, 0, false, false, outfit, true, layer).paint(canvas, size);

class _CharPainter extends CustomPainter {
  _CharPainter(this.c, this.t, this.aura, [this.fly = false, this.outfit, this.arms = true, this.layer, this.resim, this.kapali]);
  final CharLayer? layer;

  /// 3B modelden çizilmiş resim ve gözleri kapalı hâli.
  final ui.Image? resim, kapali;
  final Outfit? outfit;
  final bool arms;
  final EmuCharacter c;
  final double t;
  final bool aura;
  final bool fly;

  void _bas(Canvas canvas, double w, double blink) {
    final img = blink < .55 && kapali != null ? kapali! : resim!;
    const a = KuklaResim.alan;
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Rect.fromLTWH(a.left * w, a.top * w, a.width * w, a.height * w),
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  static Paint _fill(Color col) => Paint()..color = col;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final body = Color(c.body);
    final belly = Color(c.belly);
    final line = Color.lerp(body, const Color(0xFF1A1020), 0.62)!;
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.032
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = line;
    final paid = c.pack.price > 0 || c.pack.pro;
    final glow = Color(c.pack.color);

    // Nefes: hafif ezilip uzama.
    final breath = sin(t * 2 * pi);
    final sy = 1 + breath * 0.035, sx = 1 - breath * 0.025;
    // Göz kırpma: döngünün kısa bir anında.
    final blink = layer == CharLayer.blink ? 0.08 : (t > 0.62 && t < 0.68) ? (1 - sin((t - 0.62) / 0.06 * pi)).clamp(0.08, 1.0) : 1.0;

    final r = w * (arms ? 0.27 : 0.33);
    final ground = w * 0.9;
    final center = Offset(w / 2, ground - r * (arms ? 1.68 : 1.0) * sy);

    // Set parıltısı
    if (paid && aura) {
      final rect = Rect.fromCircle(center: Offset(w / 2, w * 0.52), radius: w * 0.5);
      canvas.drawCircle(
        rect.center,
        w * 0.5,
        Paint()
          ..shader = RadialGradient(colors: [glow.withValues(alpha: 0.55), glow.withValues(alpha: 0)])
              .createShader(rect),
      );
    }

    if (fly) {
      // Rüzgâr çizgileri: yukarı doğru akan ince beyaz çizgiler (düşüyormuş gibi).
      for (var k = 0; k < 5; k++) {
        final x = w * (0.12 + 0.19 * k);
        final ph = (t * 2 + k * 0.37) % 1;
        final y = w * (1.05 - ph * 1.3);
        canvas.drawLine(
          Offset(x, y),
          Offset(x, y + w * 0.22),
          Paint()
            ..strokeWidth = w * 0.018
            ..strokeCap = StrokeCap.round
            ..color = Colors.white.withValues(alpha: 0.35 * sin(ph * pi)),
        );
      }
      final bob = sin(t * 2 * pi) * w * 0.035;
      final sway = sin(t * 2 * pi + 1) * 0.12;
      canvas.save();
      canvas.translate(w / 2, w * 0.5 + bob);
      canvas.rotate(sway);
      canvas.translate(-w / 2, -w * 0.5);
      if (resim != null) {
        _bas(canvas, w, blink);
        canvas.restore();
        return;
      }
      final fc = Offset(w / 2, w * 0.52);
      final fr = w * 0.26;
      final dark = Color.lerp(body, Colors.black, 0.12)!;
      // Bacaklar: arkada, aşağı sarkık ve hafif açık.
      for (final k in [-1.0, 1.0]) {
        final leg = Rect.fromCenter(center: fc + Offset(k * fr * 0.42, fr * 0.98), width: fr * 0.42, height: fr * 0.6);
        canvas.save();
        canvas.translate(leg.center.dx, leg.center.dy);
        canvas.rotate(k * 0.35);
        final r2 = Rect.fromCenter(center: Offset.zero, width: leg.width, height: leg.height);
        canvas.drawOval(r2, _fill(dark));
        canvas.drawOval(r2, outline);
        canvas.restore();
      }
      // Kollar: iki yana açık, uçları hafif yukarı; kanat çırpar gibi oynar.
      final flap = sin(t * 4 * pi) * 0.12;
      for (final k in [-1.0, 1.0]) {
        canvas.save();
        canvas.translate(fc.dx + k * fr * 0.85, fc.dy + fr * 0.1);
        canvas.rotate(k * (-0.28 + flap));
        final arm = RRect.fromRectAndRadius(
          Rect.fromLTWH(k < 0 ? -fr * 0.72 : 0, -fr * 0.19, fr * 0.72, fr * 0.38),
          Radius.circular(fr * 0.17),
        );
        canvas.drawRRect(arm, _fill(body));
        canvas.drawRRect(arm, outline);
        // Avuç: açık renk yuvarlak.
        final hand = Offset(k * fr * 0.72, 0);
        canvas.drawCircle(hand, fr * 0.21, _fill(belly));
        canvas.drawCircle(hand, fr * 0.21, outline);
        canvas.restore();
      }
      _behind(canvas, w, fc, fr, body, belly, outline);
      _ears(canvas, w, fc, fr, body, belly, outline);
      final bp = Path()..addOval(Rect.fromCenter(center: fc, width: fr * 2.12, height: fr * 2.0));
      canvas.drawPath(
        bp,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.55),
            colors: [Color.lerp(body, Colors.white, 0.45)!, body, Color.lerp(body, Colors.black, 0.28)!],
            stops: const [0, 0.55, 1],
          ).createShader(bp.getBounds()),
      );
      canvas.save();
      canvas.clipPath(bp);
      canvas.drawOval(Rect.fromCenter(center: fc + Offset(0, fr * 0.55), width: fr * 1.35, height: fr * 1.05), _fill(belly));
      canvas.drawOval(Rect.fromCenter(center: fc + Offset(-fr * 0.45, -fr * 0.55), width: fr * 0.55, height: fr * 0.32), _fill(Colors.white.withValues(alpha: 0.35)));
      canvas.restore();
      canvas.drawPath(bp, outline);
      _face(canvas, w, fc, fr, blink);
      _front(canvas, w, fc, fr, body, belly, outline);
      final op = OutfitPainter(canvas, fc, fr, line, t);
      if (outfit?[OutfitSlot.glasses] case final g?) op.glasses(g);
      if (outfit?[OutfitSlot.neck] case final n?) op.necklace(n);
      if (outfit?[OutfitSlot.hat] case final h?) op.hat(h);
      canvas.restore();
      return;
    }

    // Gölge
    if (layer == null) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(w / 2, ground + w * 0.02), width: r * 1.7 * sx, height: w * 0.07),
        _fill(const Color(0x47000000)),
      );
    }

    canvas.save();
    canvas.translate(w / 2, ground);
    canvas.scale(sx, sy);
    canvas.translate(-w / 2, -ground);
    if (resim != null) {
      _bas(canvas, w, blink);
      canvas.restore();
      _parilti(canvas, w, paid);
      return;
    }

    _behind(canvas, w, center, r, body, belly, outline);

    // Ayaklar
    for (final k in [-1.0, 1.0]) {
      final f = Rect.fromCenter(
        center: Offset(w / 2 + k * r * 0.5, ground - r * 0.08),
        width: r * 0.62,
        height: r * 0.34,
      );
      if (arms) {
        if (outfit?[OutfitSlot.shoes] == null) {
          OutfitPainter(canvas, center, r, line, t)
              .foot(Rect.fromCenter(center: Offset(w / 2 + k * r * 0.42, ground - r * 0.1), width: r * 0.74, height: r * 0.42), k, body);
        }
      } else {
        canvas.drawOval(f, _fill(Color.lerp(body, Colors.black, 0.12)!));
        canvas.drawOval(f, outline);
      }
    }

    _ears(canvas, w, center, r, body, belly, outline);

    // Gövde
    // Kollu duruşta yumurta gövde: baş aynı yerde, gövde aşağı doğru uzar.
    final bodyPath = arms
        ? _armedBody.transform((Matrix4.identity()
              ..translateByDouble(center.dx, center.dy, 0, 1)
              ..scaleByDouble(r / 100, r / 100, 1, 1))
            .storage)
        : (Path()..addOval(Rect.fromCenter(center: center, width: r * 2.12, height: r * 2.0)));
    final bodyRect = bodyPath.getBounds();
    canvas.drawPath(
      bodyPath,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.55),
          radius: 1.0,
          colors: [Color.lerp(body, Colors.white, 0.45)!, body, Color.lerp(body, Colors.black, 0.28)!],
          stops: const [0, 0.55, 1],
        ).createShader(bodyRect),
    );
    final back = layer == CharLayer.back;
    // Karın
    canvas.save();
    canvas.clipPath(bodyPath);
    if (!back) {
      canvas.drawOval(
        Rect.fromCenter(center: center + Offset(0, r * (arms ? 0.85 : 0.55)), width: r * (arms ? 1.45 : 1.35), height: r * (arms ? 1.25 : 1.05)),
        _fill(belly),
      );
    }
    // Kenar ışığı (sağ alt) ve parlama (sol üst)
    canvas.drawOval(
      Rect.fromCenter(center: center + Offset(-r * 0.45, -r * 0.55), width: r * 0.55, height: r * 0.32),
      _fill(Colors.white.withValues(alpha: 0.35)),
    );
    // Kenar ışığı: sağ altta ince açık hat; karın üstünde başın yumuşak gölgesi.
    // Yalnız gövdede: kolların içinde kesik kesik gri izler bırakıyordu.
    final rim = arms ? _egg(center, r) : bodyPath;
    canvas.clipPath(rim);
    canvas.drawPath(
      rim.shift(Offset(-r * 0.07, -r * 0.05)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.1
        ..color = Colors.white.withValues(alpha: 0.16),
    );
    if (arms) {
      canvas.drawOval(
        Rect.fromCenter(center: center + Offset(0, r * 0.3), width: r * 1.2, height: r * 0.22),
        _fill(Colors.black.withValues(alpha: 0.05)),
      );
    }
    canvas.restore();
    canvas.drawPath(bodyPath, outline);

    final op = OutfitPainter(canvas, center, r, line, t);
    // Ayakkabılar gövdenin önünde: daha büyük ve görünür.
    for (final k in [-1.0, 1.0]) {
      final fr = Rect.fromCenter(center: Offset(w / 2 + k * r * 0.46, ground - r * 0.12), width: r * 0.74, height: r * 0.42);
      if (outfit?[OutfitSlot.shoes] case final sh?) {
        op.shoe(sh, fr, k);
      }
    }
    if (arms) op.handDetail(body);
    if (!back) {
      _face(canvas, w, center, r, blink);
      _front(canvas, w, center, r, body, belly, outline);
      if (outfit?[OutfitSlot.glasses] case final g?) op.glasses(g);
      if (outfit?[OutfitSlot.neck] case final n?) op.necklace(n);
    }
    if (outfit?[OutfitSlot.hat] case final h?) op.hat(h);
    if (arms) {
      if (outfit?[OutfitSlot.watch] case final wt?) op.watch(wt);
    }

    canvas.restore();
    if (layer != null) return;
    _parilti(canvas, w, paid);
  }

  void _parilti(Canvas canvas, double w, bool paid) {
    // Efsane: dönen parıltılar
    if (c.pack.pro) {
      for (var k = 0; k < 4; k++) {
        final a = t * 2 * pi + k * pi / 2;
        final p = Offset(w / 2 + cos(a) * w * 0.42, w * 0.5 + sin(a) * w * 0.36);
        _sparkle(canvas, p, w * (0.05 + 0.02 * sin(t * 4 * pi + k)), const Color(0xFFFFF2B0));
      }
    } else if (paid && aura) {
      final a = (t * 2) % 1;
      _sparkle(canvas, Offset(w * 0.82, w * 0.22), w * 0.045 * sin(a * pi), Colors.white);
    }
  }

  /// Kollu gövde (yarıçap 100, merkez sıfır). Bir kez birleştirilir, sonra yalnız
  /// ölçeklenir: her karede birleştirince bazı karelerde kol kayboluyor, karakter titriyordu.
  static final Path _armedBody = [-1.0, 1.0].fold(
    _egg(Offset.zero, 100),
    (p, k) => Path.combine(PathOperation.union, p, OutfitPainter.armPath(Offset.zero, 100, k)),
  );

  static Path _egg(Offset c, double r) {
    final x = c.dx, top = c.dy - r, bot = c.dy + r * 1.4, mid = c.dy + r * 0.45;
    return Path()
      ..moveTo(x, top)
      ..cubicTo(x + r * 0.62, top, x + r * 1.08, c.dy - r * 0.4, x + r * 1.08, mid)
      ..cubicTo(x + r * 1.08, c.dy + r * 1.05, x + r * 0.66, bot, x, bot)
      ..cubicTo(x - r * 0.66, bot, x - r * 1.08, c.dy + r * 1.05, x - r * 1.08, mid)
      ..cubicTo(x - r * 1.08, c.dy - r * 0.4, x - r * 0.62, top, x, top)
      ..close();
  }

  static void _sparkle(Canvas canvas, Offset p, double size, Color col) {
    if (size <= 0) return;
    final path = Path()
      ..moveTo(p.dx, p.dy - size)
      ..quadraticBezierTo(p.dx, p.dy, p.dx + size, p.dy)
      ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy + size)
      ..quadraticBezierTo(p.dx, p.dy, p.dx - size, p.dy)
      ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy - size);
    canvas.drawPath(path, _fill(col));
  }

  // ---- Gövdenin arkasındakiler: kuyruk, pelerin, kanat ----
  void _behind(Canvas canvas, double w, Offset c0, double r, Color body, Color belly, Paint outline) {
    switch (c.id) {
      case 'kizil': // kabarık tilki kuyruğu, beyaz uç
        final tail = Path()
          ..moveTo(c0.dx + r * 0.7, c0.dy + r * 0.6)
          ..quadraticBezierTo(c0.dx + r * 1.9, c0.dy + r * 0.5, c0.dx + r * 1.45, c0.dy - r * 0.75)
          ..quadraticBezierTo(c0.dx + r * 1.2, c0.dy - r * 0.15, c0.dx + r * 0.75, c0.dy + r * 0.15)
          ..close();
        canvas.drawPath(tail, _fill(body));
        canvas.save();
        canvas.clipPath(tail);
        canvas.drawCircle(Offset(c0.dx + r * 1.45, c0.dy - r * 0.75), r * 0.42, _fill(belly));
        canvas.restore();
        canvas.drawPath(tail, outline);
      case 'kral': // kırmızı pelerin, altın kenar
        final cape = Path()
          ..moveTo(c0.dx - r * 0.8, c0.dy - r * 0.35)
          ..quadraticBezierTo(c0.dx - r * 1.35, c0.dy + r * 0.6, c0.dx - r * 1.05, c0.dy + r * 1.05)
          ..lineTo(c0.dx + r * 1.05, c0.dy + r * 1.05)
          ..quadraticBezierTo(c0.dx + r * 1.35, c0.dy + r * 0.6, c0.dx + r * 0.8, c0.dy - r * 0.35)
          ..close();
        canvas.drawPath(cape, _fill(const Color(0xFFC0283D)));
        canvas.drawPath(
          cape,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.1
            ..color = const Color(0xFFFFD447),
        );
      case 'vak': // minik kanatlar
        for (final k in [-1.0, 1.0]) {
          final wing = Path()
            ..moveTo(c0.dx + k * r * 0.95, c0.dy)
            ..quadraticBezierTo(c0.dx + k * r * 1.45, c0.dy - r * 0.1, c0.dx + k * r * 1.25, c0.dy + r * 0.45)
            ..close();
          canvas.drawPath(wing, _fill(Color.lerp(body, Colors.orange, 0.25)!));
          canvas.drawPath(wing, outline);
        }
      case 'roket': // jet alevi
        final flame = Path()
          ..moveTo(c0.dx - r * 0.35, c0.dy + r * 0.85)
          ..quadraticBezierTo(c0.dx, c0.dy + r * (1.7 + 0.15 * sin(t * 12 * pi)), c0.dx + r * 0.35, c0.dy + r * 0.85)
          ..close();
        canvas.drawPath(flame, _fill(const Color(0xFFFF9A3C)));
    }
  }

  // ---- Kulaklar / başın üstü ----
  void _ears(Canvas canvas, double w, Offset c0, double r, Color body, Color belly, Paint outline) {
    void shape(Path p, [Color? inner, Path? innerPath]) {
      canvas.drawPath(p, _fill(body));
      if (inner != null && innerPath != null && layer != CharLayer.back) canvas.drawPath(innerPath, _fill(inner));
      canvas.drawPath(p, outline);
    }

    const pink = Color(0xFFFFB3C7);
    switch (c.kind) {
      case 'cat':
        for (final k in [-1.0, 1.0]) {
          Path tri(double s) => Path()
            ..moveTo(c0.dx + k * r * 0.9, c0.dy - r * 0.35)
            ..lineTo(c0.dx + k * r * (0.95 - 0.1 * (1 - s)), c0.dy - r * (0.6 + 0.65 * s))
            ..lineTo(c0.dx + k * r * (0.15 + 0.25 * (1 - s)), c0.dy - r * 0.82)
            ..close();
          shape(tri(1), c.id == 'gece' ? const Color(0xFF6C66A8) : pink, tri(0.6));
        }
      case 'bear':
        for (final k in [-1.0, 1.0]) {
          final o = Offset(c0.dx + k * r * 0.7, c0.dy - r * 0.78);
          canvas.drawCircle(o, r * 0.33, _fill(body));
          if (layer != CharLayer.back) canvas.drawCircle(o, r * 0.18, _fill(belly));
          canvas.drawCircle(o, r * 0.33, outline);
        }
      case 'bunny':
        for (final k in [-1.0, 1.0]) {
          final tilt = k * 0.12 + sin(t * 2 * pi) * 0.04;
          canvas.save();
          canvas.translate(c0.dx + k * r * 0.38, c0.dy - r * 0.75);
          canvas.rotate(tilt);
          final ear = Rect.fromCenter(center: Offset(0, -r * 0.5), width: r * 0.44, height: r * 1.15);
          canvas.drawOval(ear, _fill(body));
          if (layer != CharLayer.back) canvas.drawOval(ear.deflate(r * 0.1), _fill(pink));
          canvas.drawOval(ear, outline);
          canvas.restore();
        }
      case 'frog':
        for (final k in [-1.0, 1.0]) {
          final o = Offset(c0.dx + k * r * 0.48, c0.dy - r * 0.8);
          canvas.drawCircle(o, r * 0.36, _fill(body));
          canvas.drawCircle(o, r * 0.36, outline);
        }
      case 'chick':
        final tuft = Path()
          ..moveTo(c0.dx - r * 0.05, c0.dy - r * 0.95)
          ..quadraticBezierTo(c0.dx - r * 0.35, c0.dy - r * 1.45, c0.dx - r * 0.05, c0.dy - r * 1.4)
          ..quadraticBezierTo(c0.dx + r * 0.1, c0.dy - r * 1.65, c0.dx + r * 0.25, c0.dy - r * 0.95);
        shape(tuft);
      case 'alien':
        for (final k in [-1.0, 1.0]) {
          final sway = sin(t * 2 * pi + k) * r * 0.08;
          final top = Offset(c0.dx + k * r * 0.6 + sway, c0.dy - r * 1.45);
          canvas.drawLine(Offset(c0.dx + k * r * 0.3, c0.dy - r * 0.85), top, outline);
          canvas.drawCircle(top, r * 0.15, _fill(const Color(0xFFFF7AB6)));
          canvas.drawCircle(top, r * 0.15, outline..strokeWidth = w * 0.02);
          outline.strokeWidth = w * 0.032;
        }
      case 'robot':
        final top = Offset(c0.dx, c0.dy - r * 1.42);
        canvas.drawLine(Offset(c0.dx, c0.dy - r * 0.95), top, outline);
        final on = sin(t * 4 * pi) > 0;
        if (on) canvas.drawCircle(top, r * 0.28, _fill(const Color(0x55FF5A5A)));
        canvas.drawCircle(top, r * 0.15, _fill(on ? const Color(0xFFFF5A5A) : const Color(0xFF8A2A2A)));
        for (final k in [-1.0, 1.0]) {
          final bolt = Rect.fromCenter(center: Offset(c0.dx + k * r * 1.08, c0.dy), width: r * 0.22, height: r * 0.4);
          canvas.drawRRect(RRect.fromRectAndRadius(bolt, Radius.circular(r * 0.06)), _fill(const Color(0xFF8A96AA)));
          canvas.drawRRect(RRect.fromRectAndRadius(bolt, Radius.circular(r * 0.06)), outline);
        }
    }
  }

  // ---- Yüz ----
  void _face(Canvas canvas, double w, Offset c0, double r, double blink) {
    final eyeY = c0.dy - r * 0.12;
    final night = c.id == 'gece';
    for (final k in [-1.0, 1.0]) {
      final e = Offset(c0.dx + k * r * 0.42, eyeY);
      if (c.kind == 'robot') {
        // Ekran gözler
        final rect = Rect.fromCenter(center: e, width: r * 0.42, height: r * 0.36 * blink);
        canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(r * 0.08)), _fill(const Color(0xFF15202E)));
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect.deflate(r * 0.08), Radius.circular(r * 0.05)),
          _fill(const Color(0xFF6CF0FF)),
        );
        continue;
      }
      final big = c.eyes == 2;
      final eh = r * (big ? 0.5 : 0.42) * blink;
      final ew = r * (big ? 0.4 : 0.33);
      final eye = Rect.fromCenter(center: e, width: ew, height: eh);
      final ink = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.03
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF1E1A24);
      if (c.eyes == 1) {
        // Mutlu: ters U
        canvas.drawArc(Rect.fromCenter(center: e + Offset(0, r * 0.06), width: ew, height: r * 0.3), pi, pi, false, ink);
        continue;
      }
      if (c.eyes == 4) {
        // Yıldız gözler
        final st = Path();
        for (var q = 0; q < 10; q++) {
          final a = -pi / 2 + q * pi / 5;
          final rr = (q.isEven ? r * 0.21 : r * 0.09) * (0.4 + 0.6 * blink);
          final pt = e + Offset(cos(a), sin(a)) * rr;
          q == 0 ? st.moveTo(pt.dx, pt.dy) : st.lineTo(pt.dx, pt.dy);
        }
        canvas.drawPath(st..close(), _fill(Color(c.iris ?? 0xFFF2C14E)));
        canvas.drawPath(st, ink..strokeWidth = w * 0.015);
        continue;
      }
      if (blink < 0.3) {
        canvas.drawLine(
          e - Offset(ew / 2, 0),
          e + Offset(ew / 2, 0),
          Paint()
            ..strokeWidth = w * 0.03
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xFF1E1A24),
        );
        continue;
      }
      canvas.drawOval(eye, _fill(night ? const Color(0xFFFFE27A) : const Color(0xFF1E1A24)));
      if (c.iris != null || c.pack.price > 0 || c.pack.pro) {
        // Renkli iris (ücretli setler ve kendi yapılan karakter)
        canvas.drawOval(
          Rect.fromCenter(center: e + Offset(0, eh * 0.18), width: ew * 0.75, height: eh * 0.5),
          _fill((night ? const Color(0xFFFFB020) : Color(c.iris ?? c.pack.color)).withValues(alpha: 0.85)),
        );
      }
      if (night) {
        canvas.drawOval(Rect.fromCenter(center: e, width: ew * 0.25, height: eh * 0.8), _fill(const Color(0xFF1E1A24)));
      }
      canvas.drawCircle(e + Offset(-ew * 0.18, -eh * 0.2), r * (big ? 0.11 : 0.085), _fill(Colors.white));
      canvas.drawCircle(e + Offset(ew * 0.2, eh * 0.18), r * 0.04, _fill(Colors.white));
      if (c.eyes == 3) {
        // Uykulu: üst yarıyı kapatan göz kapağı
        canvas.save();
        canvas.clipRect(Rect.fromLTRB(eye.left - r * 0.05, eye.top - r * 0.05, eye.right + r * 0.05, eye.center.dy));
        canvas.drawOval(eye.inflate(r * 0.03), _fill(Color(c.body)));
        canvas.restore();
        canvas.drawLine(Offset(eye.left - r * 0.02, eye.center.dy), Offset(eye.right + r * 0.02, eye.center.dy), ink);
      }
    }
    if (c.id == 'zibo') {
      // Üçüncü göz
      final e = Offset(c0.dx, c0.dy - r * 0.62);
      canvas.drawOval(
        Rect.fromCenter(center: e, width: r * 0.26, height: r * 0.3 * blink),
        _fill(const Color(0xFF1E1A24)),
      );
      canvas.drawCircle(e + Offset(-r * 0.04, -r * 0.05), r * 0.05, _fill(Colors.white));
    }
    // Yanaklar
    for (final k in [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(c0.dx + k * r * 0.74, eyeY + r * 0.34), width: r * 0.34, height: r * 0.18),
        _fill(c.kind == 'robot' ? const Color(0x66FF8A3C) : const Color(0x77FF6F91)),
      );
    }
    // Ağız
    final my = eyeY + r * 0.36;
    final mouthPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.026
      ..color = night ? const Color(0xFFFFE27A) : const Color(0xFF1E1A24);
    if (c.kind == 'chick') {
      final beak = Path()
        ..moveTo(c0.dx - r * 0.16, my - r * 0.05)
        ..lineTo(c0.dx + r * 0.16, my - r * 0.05)
        ..lineTo(c0.dx, my + r * 0.16)
        ..close();
      canvas.drawPath(beak, _fill(const Color(0xFFFF9A3C)));
    } else if (c.kind == 'frog' || c.id == 'kral') {
      // Kocaman gülümseme
      final m = Path()
        ..moveTo(c0.dx - r * 0.3, my - r * 0.02)
        ..quadraticBezierTo(c0.dx, my + r * 0.32, c0.dx + r * 0.3, my - r * 0.02)
        ..close();
      canvas.drawPath(m, _fill(const Color(0xFF6B1424)));
      canvas.save();
      canvas.clipPath(m);
      canvas.drawCircle(Offset(c0.dx, my + r * 0.25), r * 0.13, _fill(const Color(0xFFFF7A93)));
      canvas.restore();
      canvas.drawPath(m, mouthPaint);
    } else {
      final m = Path()
        ..moveTo(c0.dx - r * 0.15, my)
        ..quadraticBezierTo(c0.dx - r * 0.075, my + r * 0.13, c0.dx, my)
        ..quadraticBezierTo(c0.dx + r * 0.075, my + r * 0.13, c0.dx + r * 0.15, my);
      canvas.drawPath(m, mouthPaint);
    }
    if (c.kind == 'cat' && c.id != 'gece') {
      // Bıyıklar
      final wp = Paint()
        ..strokeWidth = w * 0.012
        ..strokeCap = StrokeCap.round
        ..color = const Color(0x881E1A24);
      for (final k in [-1.0, 1.0]) {
        for (final dy in [-0.04, 0.06]) {
          canvas.drawLine(
            Offset(c0.dx + k * r * 0.62, my + r * dy),
            Offset(c0.dx + k * r * 1.05, my + r * (dy * 2.2)),
            wp,
          );
        }
      }
    }
  }

  // ---- Önde duran aksesuarlar ----
  void _front(Canvas canvas, double w, Offset c0, double r, Color body, Color belly, Paint outline) {
    // Şapka giyilince karakterin kendi başlığı (yaprak, çiçek, taç, kask)
    // çizilmez: şapka her karaktere aynı biçimde otursun.
    if (outfit?[OutfitSlot.hat] != null && const {'vak', 'vrak', 'kral', 'roket'}.contains(c.id)) return;
    switch (c.id) {
      case 'vak': // başında yaprak
        canvas.save();
        canvas.translate(c0.dx + r * 0.35, c0.dy - r * 0.95);
        canvas.rotate(0.5 + sin(t * 2 * pi) * 0.08);
        final leaf = Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(r * 0.3, -r * 0.25, 0, -r * 0.6)
          ..quadraticBezierTo(-r * 0.3, -r * 0.25, 0, 0);
        canvas.drawPath(leaf, _fill(const Color(0xFF4CC26A)));
        canvas.drawPath(leaf, outline..strokeWidth = w * 0.022);
        outline.strokeWidth = w * 0.032;
        canvas.restore();
      case 'vrak': // başında nilüfer çiçeği
        final o = Offset(c0.dx, c0.dy - r * 1.02);
        for (var k = 0; k < 5; k++) {
          final a = -pi / 2 + (k - 2) * 0.55;
          canvas.drawOval(
            Rect.fromCenter(center: o + Offset(cos(a), sin(a)) * r * 0.16, width: r * 0.2, height: r * 0.2),
            _fill(const Color(0xFFFF9EC4)),
          );
        }
        canvas.drawCircle(o, r * 0.09, _fill(const Color(0xFFFFE066)));
      case 'kizil': // beyaz ağız çevresi
        canvas.drawOval(
          Rect.fromCenter(center: c0 + Offset(0, r * 0.3), width: r * 0.62, height: r * 0.3),
          _fill(belly.withValues(alpha: 0.9)),
        );
        canvas.drawCircle(c0 + Offset(0, r * 0.18), r * 0.07, _fill(const Color(0xFF1E1A24)));
      case 'roket': // astronot kaskı
        final helmet = Rect.fromCircle(center: c0 + Offset(0, -r * 0.05), radius: r * 1.18);
        canvas.drawOval(helmet, _fill(const Color(0x2299DDFF)));
        canvas.drawOval(
          helmet,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.12
            ..color = const Color(0xFFE6EAF2),
        );
        canvas.drawArc(
          helmet.deflate(r * 0.18),
          pi * 1.1,
          pi * 0.35,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = r * 0.1
            ..color = Colors.white.withValues(alpha: 0.8),
        );
      case 'kral': // taç
        final top = c0.dy - r * 0.9;
        final crown = Path()..moveTo(c0.dx - r * 0.52, top);
        for (var k = 0; k <= 4; k++) {
          final x = c0.dx - r * 0.52 + k * r * 0.26;
          crown.lineTo(x, top - (k.isEven ? r * 0.5 : r * 0.24));
        }
        crown
          ..lineTo(c0.dx + r * 0.52, top)
          ..close();
        canvas.drawPath(
          crown,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFF0A0), Color(0xFFE6A92A)],
            ).createShader(crown.getBounds()),
        );
        canvas.drawPath(crown, outline);
        canvas.drawCircle(Offset(c0.dx, top - r * 0.15), r * 0.08, _fill(const Color(0xFFE5484D)));
        for (final k in [-1.0, 1.0]) {
          canvas.drawCircle(Offset(c0.dx + k * r * 0.3, top - r * 0.1), r * 0.05, _fill(const Color(0xFF5B8AF5)));
        }
      case 'gece': // alında hilal
        final m = Offset(c0.dx, c0.dy - r * 0.6);
        final moon = Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: m, radius: r * 0.16)),
          Path()..addOval(Rect.fromCircle(center: m + Offset(r * 0.08, -r * 0.04), radius: r * 0.14)),
        );
        canvas.drawPath(moon, _fill(const Color(0xFFFFE27A)));
      case 'zibo': // benekler
        for (final o in const [Offset(-0.55, 0.45), Offset(0.6, 0.35), Offset(0.15, 0.75)]) {
          canvas.drawCircle(c0 + Offset(o.dx * r, o.dy * r), r * 0.08, _fill(const Color(0x5539A89A)));
        }
      case 'bip': // göğüs paneli
        final panel = Rect.fromCenter(center: c0 + Offset(0, r * 0.62), width: r * 0.6, height: r * 0.3);
        canvas.drawRRect(RRect.fromRectAndRadius(panel, Radius.circular(r * 0.06)), _fill(const Color(0xFF55607A)));
        for (var k = 0; k < 3; k++) {
          final on = ((t * 3).floor() % 3) == k;
          canvas.drawCircle(
            Offset(panel.left + panel.width * (0.25 + 0.25 * k), panel.center.dy),
            r * 0.05,
            _fill(on ? const Color(0xFF6CF0FF) : const Color(0xFF2A3346)),
          );
        }
    }
  }

  @override
  bool shouldRepaint(_CharPainter o) => o.c != c || o.t != t || o.aura != aura || o.outfit != outfit || o.arms != arms || o.resim != resim || o.kapali != kapali;
}
