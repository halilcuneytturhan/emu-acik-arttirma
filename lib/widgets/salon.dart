import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'salon_ikonlar.dart';

/// Müzayede salonu: Blender'da modellenip çizilen parçalar (tool/blender).
///
/// İkonlar, kadife perde, ceviz masa, vurma takozu, yaldızlı çerçeve ve tokmak.
/// Açılışta bir kez belleğe alınır; yüklenemezse ekranlar eski çizimle çalışır.
class Salon extends ChangeNotifier {
  Salon._();
  static final instance = Salon._();

  ui.Image? ikon, perde, masa, kenar, takoz, cerceve, tokmak, harf;

  /// Maç modlarının parçaları (bkz. match/mac_cizim.dart).
  ui.Image? kafa, top, seyirci, tus, cim, parke;

  /// Karakter vitrini: malzeme küreleri, kaide, kaidenin ışık şeridi ve modeller (bkz. kukla.dart).
  ui.Image? kure, kaide, kaideIsik;
  ByteData? karakter;
  Future<void>? _job;

  Future<void> load() => _job ??= _load();

  Future<void> _load() async {
    Future<ui.Image?> al(String ad) async {
      try {
        final b = await rootBundle.load('assets/salon/$ad.webp');
        final codec = await ui.instantiateImageCodec(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes));
        final img = (await codec.getNextFrame()).image;
        codec.dispose();
        return img;
      } catch (e) {
        debugPrint('Salon görseli açılamadı ($ad): $e');
        return null;
      }
    }

    final r = await Future.wait([for (final a in ['ikon', 'perde', 'masa', 'kenar', 'takoz', 'cerceve', 'tokmak', 'harf', 'kafa', 'top', 'seyirci', 'tus', 'cim', 'parke', 'kure', 'kaide', 'kaide_isik']) al(a)]);
    try {
      karakter = await rootBundle.load('assets/salon/karakter.bin');
    } catch (e) {
      debugPrint('Karakter modelleri açılamadı: $e');
    }
    ikon = r[0];
    perde = r[1];
    masa = r[2];
    kenar = r[3];
    takoz = r[4];
    cerceve = r[5];
    tokmak = r[6];
    harf = r[7];
    kafa = r[8];
    top = r[9];
    seyirci = r[10];
    tus = r[11];
    cim = r[12];
    parke = r[13];
    kure = r[14];
    kaide = r[15];
    kaideIsik = r[16];
    notifyListeners();
  }

  static final _yer = {for (var i = 0; i < salonIkonlar.length; i++) salonIkonlar[i]: i};

  /// [kind] ikonunu [r] içine basar; görsel hazır değilse false döner.
  bool paintIkon(Canvas canvas, Rect r, String kind) {
    final img = ikon;
    final k = _yer[kind];
    if (img == null || k == null) return false;
    const c = 192.0;
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(k % 12 * c + 4, k ~/ 12 * c + 4, c - 8, c - 8),
      r,
      Paint()..filterQuality = FilterQuality.medium,
    );
    return true;
  }
}

void _nine(Canvas canvas, ui.Image img, Rect dst, {required double slice, required double edge}) {
  // Köşeler [edge] boyunda kalır, kenarlar uzar. Görüntü ölçeği ayrı verildiği
  // için drawImageNine yerine dokuz parça elle basılır.
  final w = img.width.toDouble(), h = img.height.toDouble();
  final sx = [0.0, slice, w - slice, w], sy = [0.0, slice, h - slice, h];
  final dx = [dst.left, dst.left + edge, dst.right - edge, dst.right];
  final dy = [dst.top, dst.top + edge, dst.bottom - edge, dst.bottom];
  final p = Paint()..filterQuality = FilterQuality.medium;
  for (var j = 0; j < 3; j++) {
    for (var i = 0; i < 3; i++) {
      final d = Rect.fromLTRB(dx[i], dy[j], dx[i + 1], dy[j + 1]);
      if (d.width <= 0 || d.height <= 0) continue;
      canvas.drawImageRect(img, Rect.fromLTRB(sx[i], sy[j], sx[i + 1], sy[j + 1]), d, p);
    }
  }
}

/// Kadife perde: altındaki rengi (seçili palet) kumaş kıvrımıyla dokur.
class PerdeOverlay extends StatelessWidget {
  const PerdeOverlay({super.key, this.opacity = 0.8, this.isik = const Color(0xFFF2C98A)});
  final double opacity;

  /// Salon ışığının rengi: koyu paletlerde kıvrımların tepesini aydınlatır.
  final Color isik;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(painter: _PerdePainter(opacity, isik), size: Size.infinite),
  );
}

class _PerdePainter extends CustomPainter {
  _PerdePainter(this.opacity, this.isik) : super(repaint: Salon.instance);
  final double opacity;
  final Color isik;

  @override
  void paint(Canvas canvas, Size size) {
    final img = Salon.instance.perde;
    if (img == null || size.isEmpty) return;
    final iw = img.width.toDouble(), ih = img.height.toDouble();
    final k = math.max(size.width / iw, size.height / ih);
    final sw = size.width / k, sh = size.height / k;
    final src = Rect.fromLTWH((iw - sw) / 2, 0, sw, sh), dst = Offset.zero & size;
    canvas.drawImageRect(
      img,
      src,
      dst,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..blendMode = BlendMode.overlay
        ..color = Color.fromRGBO(0, 0, 0, opacity),
    );
    canvas.drawImageRect(
      img,
      src,
      dst,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..colorFilter = ColorFilter.mode(isik, BlendMode.modulate)
        ..blendMode = BlendMode.screen
        ..color = const Color.fromRGBO(0, 0, 0, .17),
    );
  }

  @override
  bool shouldRepaint(_PerdePainter o) => o.opacity != opacity || o.isik != isik;
}

/// Müzayede masası. [cuha] true ise ortası yeşil çuha, değilse yalnız ceviz
/// kenar çizilir ve altındaki kategori sahnesi görünür.
class MasaZemin extends StatelessWidget {
  const MasaZemin({super.key, required this.cuha});
  final bool cuha;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(painter: _MasaPainter(cuha, MediaQuery.paddingOf(context)), size: Size.infinite),
    ),
  );
}

class _MasaPainter extends CustomPainter {
  _MasaPainter(this.cuha, this.pay) : super(repaint: Salon.instance);
  final bool cuha;
  final EdgeInsets pay;

  @override
  void paint(Canvas canvas, Size size) {
    final img = cuha ? Salon.instance.masa : Salon.instance.kenar;
    if (img == null || size.shortestSide < 120) return;
    // Çentiksiz telefonda üst/alt yazılar pirinç şeride binmesin: kenar dışarı kayar.
    final r = Rect.fromLTRB(-6, pay.top < 30 ? -20 : 0, size.width + 6, size.height + (pay.bottom < 20 ? 20 : 0));
    canvas.clipRect(Offset.zero & size);
    _nine(canvas, img, r, slice: 60, edge: 24);
  }

  @override
  bool shouldRepaint(_MasaPainter o) => o.cuha != cuha || o.pay != pay;
}

/// Yaldızlı tablo çerçevesi: [child]'ın üstüne, kenarlarına oturur.
class YaldizCerceve extends StatelessWidget {
  const YaldizCerceve({super.key, required this.child, this.kalinlik = 14});
  final Widget child;
  final double kalinlik;

  @override
  Widget build(BuildContext context) => CustomPaint(foregroundPainter: _CercevePainter(kalinlik), child: child);
}

class _CercevePainter extends CustomPainter {
  _CercevePainter(this.k) : super(repaint: Salon.instance);
  final double k;

  @override
  void paint(Canvas canvas, Size size) {
    final img = Salon.instance.cerceve;
    if (img == null) return;
    _nine(canvas, img, Offset.zero & size, slice: 97, edge: k);
  }

  @override
  bool shouldRepaint(_CercevePainter o) => o.k != k;
}

/// Havuzun gövdesi: tokmağın vurulduğu yuvarlak ceviz takoz.
class TakozPainter extends CustomPainter {
  TakozPainter() : super(repaint: Salon.instance);

  @override
  void paint(Canvas canvas, Size size) {
    final img = Salon.instance.takoz;
    if (img == null) return;
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(TakozPainter o) => false;
}

/// Satış anı: tokmak kalkar, takoza iner. [t] kazanma animasyonudur (0..1);
/// vuruş, SATILDI mührünün masaya değdiği ana denk gelir.
class TokmakVurusu extends StatelessWidget {
  const TokmakVurusu({super.key, required this.t, required this.size});
  final double t, size;

  /// Vuruş karesinin animasyondaki yeri ve hareketin bittiği an.
  static const vurus = 0.07, son = 0.42;

  @override
  Widget build(BuildContext context) =>
      IgnorePointer(child: CustomPaint(size: Size.square(size), painter: _TokmakPainter(t)));
}

class _TokmakPainter extends CustomPainter {
  _TokmakPainter(this.t) : super(repaint: Salon.instance);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final img = Salon.instance.tokmak;
    if (img == null || t <= 0 || t >= TokmakVurusu.son) return;
    // 0-6. kareler vuruşa kadar, 7-13. kareler sekme.
    final f = t < TokmakVurusu.vurus
        ? t / TokmakVurusu.vurus * 6
        : 6 + (t - TokmakVurusu.vurus) / (TokmakVurusu.son - TokmakVurusu.vurus) * 8;
    final k = f.floor().clamp(0, 13);
    final w = img.width / 7;
    final c = size.center(Offset.zero);
    if (t >= TokmakVurusu.vurus) {
      // Darbe halkası.
      final u = ((t - TokmakVurusu.vurus) / .12).clamp(0.0, 1.0);
      canvas.drawCircle(
        c,
        size.width * (.16 + .34 * Curves.easeOut.transform(u)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5 * (1 - u) + .5
          ..color = Color.fromRGBO(255, 224, 150, .8 * (1 - u)),
      );
    }
    final fade = ((TokmakVurusu.son - t) / .05).clamp(0.0, 1.0);
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(k % 7 * w, k ~/ 7 * w, w, w),
      Offset.zero & size,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(0, 0, 0, fade),
    );
  }

  @override
  bool shouldRepaint(_TokmakPainter o) => o.t != t;
}

/// Yaldızlı 3B yazı. Görsel ya da harf yoksa [yedek] çizilir.
class YaldizYazi extends StatelessWidget {
  const YaldizYazi(this.text, {super.key, required this.height, required this.yedek});
  final String text;
  final double height;
  final Widget yedek;

  /// Yazı harf takımıyla yazılabiliyor mu?
  static bool olur(String t) => t.characters.every((c) => c == ' ' || salonHarfler.containsKey(c));

  static double _en(String t) {
    var w = 0.0;
    for (final c in t.characters) {
      w += (salonHarfler[c] ?? 44) + 7;
    }
    return w + 14;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Salon.instance,
    builder: (_, _) => Salon.instance.harf == null || !olur(text)
        ? yedek
        : Semantics(
            label: text,
            child: RepaintBoundary(
              // Görüntüde harfin üstünde ve altında boşluk var: kutu harfe göre kırpılır.
              child: CustomPaint(size: Size(height * _en(text) / 140, height), painter: _YaziPainter(text)),
            ),
          ),
  );
}

class _YaziPainter extends CustomPainter {
  _YaziPainter(this.text);
  final String text;

  @override
  void paint(Canvas canvas, Size size) {
    final img = Salon.instance.harf;
    if (img == null) return;
    final k = size.height / 140;
    final keys = salonHarfler.keys.toList();
    var x = 7.0;
    final p = Paint()..filterQuality = FilterQuality.medium;
    for (final c in text.characters) {
      final w = (salonHarfler[c] ?? 44) + 7;
      final i = keys.indexOf(c);
      if (i >= 0) {
        canvas.drawImageRect(
          img,
          Rect.fromLTWH(i % 10 * 160, i ~/ 10 * 192, 160, 192),
          Rect.fromLTWH((x + w / 2 - 80) * k, -26 * k, 160 * k, 192 * k),
          p,
        );
      }
      x += w;
    }
  }

  @override
  bool shouldRepaint(_YaziPainter o) => o.text != text;
}

/// Plaka biçimi: köşeleri içe oyulmuş müzayede etiketi.
Path plakaYolu(Rect r, double k) {
  k = math.min(k, r.shortestSide / 3);
  final c = Radius.circular(k);
  return Path()
    ..moveTo(r.left + k, r.top)
    ..lineTo(r.right - k, r.top)
    ..arcToPoint(Offset(r.right, r.top + k), radius: c, clockwise: false)
    ..lineTo(r.right, r.bottom - k)
    ..arcToPoint(Offset(r.right - k, r.bottom), radius: c, clockwise: false)
    ..lineTo(r.left + k, r.bottom)
    ..arcToPoint(Offset(r.left, r.bottom - k), radius: c, clockwise: false)
    ..lineTo(r.left, r.top + k)
    ..arcToPoint(Offset(r.left + k, r.top), radius: c, clockwise: false)
    ..close();
}

/// Koyu mor/lacivert panel dolgularını cevize çevirir; canlı renkler aynen kalır.
Color cevizle(Color c) {
  final h = HSLColor.fromColor(c);
  if (h.lightness > .2 || (h.saturation > .5 && h.lightness > .12)) return c;
  return HSLColor.fromAHSL(c.a, 20, .42, (h.lightness * .95).clamp(.07, .15)).toColor();
}
