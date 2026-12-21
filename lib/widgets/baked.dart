import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Durağan ama pahalı bir çizimi (zemin, tribün, renk filtresi, gölge) bir kez
/// görüntüye çevirir ve sonraki karelerde yalnız o görüntüyü basar.
///
/// RepaintBoundary tek başına yetmez: çizim komutlarını saklar ama GPU aynı
/// komutları (binlerce nokta, saveLayer, bulanıklık) HER karede yeniden işler.
/// Görüntü hazır olana kadar (ya da üretilemezse) çizim doğrudan yapılır.
class BakedPaint extends StatefulWidget {
  const BakedPaint({super.key, required this.painter, this.bleed = 0});
  final CustomPainter painter;

  /// Çizimin kutudan taşabileceği pay (gölge vb.).
  final double bleed;

  @override
  State<BakedPaint> createState() => _BakedPaintState();
}

class _BakedPaintState extends State<BakedPaint> {
  ui.Image? _image;
  CustomPainter? _painter; // görüntüsü alınan (ya da alınmakta olan) çizim
  Size? _size;
  double? _dpr;
  int _job = 0;

  void _ensure(Size size, double dpr) {
    final old = _painter;
    if (old != null &&
        _size == size &&
        _dpr == dpr &&
        old.runtimeType == widget.painter.runtimeType &&
        !widget.painter.shouldRepaint(old)) {
      return;
    }
    _image?.dispose();
    _image = null;
    _painter = widget.painter;
    _size = size;
    _dpr = dpr;
    final job = ++_job;
    if (size.isEmpty || !size.isFinite) return;
    unawaited(_bake(job, widget.painter, size, dpr));
  }

  Future<void> _bake(int job, CustomPainter painter, Size size, double dpr) async {
    // Boyut ya da içerik hemen ardından yine değişirse boşuna görüntü üretilmesin.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || job != _job) return;
    final b = widget.bleed;
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec)
      ..scale(dpr)
      ..translate(b, b);
    painter.paint(canvas, size);
    final pic = rec.endRecording();
    ui.Image img;
    try {
      img = await pic.toImage(((size.width + 2 * b) * dpr).ceil(), ((size.height + 2 * b) * dpr).ceil());
    } catch (_) {
      return; // doğrudan çizim sürer
    } finally {
      pic.dispose();
    }
    if (!mounted || job != _job) return img.dispose();
    setState(() => _image = img);
  }

  @override
  void dispose() {
    _job++;
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, c) {
          _ensure(c.biggest, dpr);
          final img = _image;
          return CustomPaint(
            size: Size.infinite,
            painter: img == null ? widget.painter : _BakedPainter(img, dpr, widget.bleed),
          );
        },
      ),
    );
  }
}

class _BakedPainter extends CustomPainter {
  _BakedPainter(this.image, this.dpr, this.bleed);
  final ui.Image image;
  final double dpr, bleed;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    Rect.fromLTWH(-bleed, -bleed, image.width / dpr, image.height / dpr),
    Paint()..filterQuality = FilterQuality.low,
  );

  @override
  bool shouldRepaint(_BakedPainter o) => o.image != image || o.dpr != dpr || o.bleed != bleed;
}

/// Fotoğrafın kenar boşluklarını dolduran bulanık hâli.
///
/// Canlı ImageFiltered bulanıklığı ekran her yenilendiğinde baştan hesaplanır;
/// burada küçük bir kopya bir kez bulanıklaştırılır, büyütülerek gösterilir.
class BlurredPhoto extends StatefulWidget {
  const BlurredPhoto(this.asset, {super.key});
  final String asset;

  @override
  State<BlurredPhoto> createState() => _BlurredPhotoState();
}

class _BlurredPhotoState extends State<BlurredPhoto> {
  static const _side = 64;
  static final _cache = <String, ui.Image>{};

  ImageStream? _stream;
  late final _listener = ImageStreamListener(_onImage, onError: (_, _) {});

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(BlurredPhoto old) {
    super.didUpdateWidget(old);
    if (old.asset != widget.asset) _load();
  }

  void _load() {
    _stream?.removeListener(_listener);
    _stream = null;
    if (_cache.containsKey(widget.asset)) return;
    _stream = ResizeImage(AssetImage(widget.asset), width: _side).resolve(createLocalImageConfiguration(context))
      ..addListener(_listener);
  }

  Future<void> _onImage(ImageInfo info, bool _) async {
    final asset = widget.asset;
    final src = info.image;
    final box = Rect.fromLTWH(0, 0, src.width.toDouble(), src.height.toDouble());
    final rec = ui.PictureRecorder();
    Canvas(rec).drawImageRect(
      src,
      box,
      box,
      Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: 3.2, sigmaY: 3.2, tileMode: TileMode.clamp),
    );
    final pic = rec.endRecording();
    try {
      final img = await pic.toImage(src.width, src.height);
      if (_cache.length >= 40) _cache.remove(_cache.keys.first);
      _cache[asset] = img; // çıkarılan küçük görüntüyü çöp toplayıcı bırakır
      if (mounted) setState(() {});
    } catch (_) {
      // Bulanık zemin süs: olmazsa kartın kendi zemini görünür.
    } finally {
      pic.dispose();
      info.dispose();
    }
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      RawImage(image: _cache[widget.asset], fit: BoxFit.cover, filterQuality: FilterQuality.medium);
}
