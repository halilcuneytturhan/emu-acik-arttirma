import '../l10n/lang.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../app/fonts.dart';

/// Bir mekanın 360° fotoğrafı ve kaynak bilgisi (assets/data/panos.json).
class Pano {
  const Pano({required this.asset, required this.title, required this.author, required this.license, required this.source});
  final String asset, title, author, license, source;

  static Map<String, Pano>? _all;

  /// Kart kimliğine göre 360° fotoğraf (yoksa null). Önce [load] çağrılmalı.
  static Pano? of(String itemId) => _all?[itemId];

  static Future<void> load() async {
    if (_all != null) return;
    try {
      final j = jsonDecode(await rootBundle.loadString('assets/data/panos.json')) as Map<String, dynamic>;
      _all = {
        for (final e in j.entries)
          e.key: Pano(
            asset: e.value['asset'] as String,
            title: e.value['title'] as String? ?? '',
            author: e.value['author'] as String? ?? '',
            license: e.value['license'] as String? ?? '',
            source: e.value['source'] as String? ?? '',
          ),
      };
    } catch (_) {
      _all = {};
    }
  }
}

Future<void> showPanorama(BuildContext context, String name, Pano pano) => Navigator.of(context).push(
  MaterialPageRoute(
    builder: (_) => PanoramaScreen(name: name, pano: pano),
  ),
);

/// Google Maps'teki gibi: parmakla sürükle ya da telefonu çevir, etrafa bak.
/// Fotoğraf eşdikdörtgen (2:1) panoramadır; yatayda 360° döner.
class PanoramaScreen extends StatefulWidget {
  const PanoramaScreen({super.key, required this.name, required this.pano});
  final String name;
  final Pano pano;

  @override
  State<PanoramaScreen> createState() => _PanoramaScreenState();
}

class _PanoramaScreenState extends State<PanoramaScreen> {
  ui.Image? _img;
  double _yaw = 0; // 0..1 (bir tam tur)
  double _pitch = 0; // -1..1
  double _zoom = 1, _zoomStart = 1;
  bool _gyro = true;
  StreamSubscription<GyroscopeEvent>? _sub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadImage());
    // Testlerde ve jiroskopsuz cihazlarda yalnızca sürükleme çalışır.
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      _sub = gyroscopeEventStream(samplingPeriod: SensorInterval.gameInterval).listen((e) {
        if (!_gyro || !mounted) return;
        // Telefon dikte: y ekseni etrafında dönüş → sağa-sola bakış, x → yukarı-aşağı.
        setState(() {
          _yaw = (_yaw - e.y * 0.016 / (2 * pi)) % 1;
          _pitch = (_pitch + e.x * 0.016 * 0.9).clamp(-1.0, 1.0);
        });
      }, onError: (_) {});
    } catch (e) {
      debugPrint('panorama_view: $e');
    }
  }

  Future<void> _loadImage() async {
    final data = await DefaultAssetBundle.of(context).load(widget.pano.asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final f = await codec.getNextFrame();
    if (mounted) setState(() => _img = f.image);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pano;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onScaleStart: (_) => _zoomStart = _zoom,
              onScaleUpdate: (d) {
                final size = MediaQuery.sizeOf(context);
                setState(() {
                  final viewW = size.height / _zoom * 2 * 1.2; // ekrandaki panorama genişliği (px)
                  _yaw = (_yaw - d.focalPointDelta.dx / (viewW * 1.0)) % 1;
                  _pitch = (_pitch - d.focalPointDelta.dy / (size.height * 0.5)).clamp(-1.0, 1.0);
                  if (d.pointerCount > 1) _zoom = (_zoomStart * d.scale).clamp(1.0, 2.5);
                });
              },
              child: CustomPaint(painter: _PanoPainter(_img, _yaw, _pitch, _zoom), size: Size.infinite),
            ),
          ),
          if (_img == null)
            const Positioned.fill(
              child: Center(child: CircularProgressIndicator(color: Colors.white)),
            ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                    ),
                    Expanded(
                      child: Text(
                        widget.name,
                        style: TextStyle(
                          fontFamily: AppFonts.family,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          shadows: const [Shadow(blurRadius: 6)],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: L('Telefonu çevirerek bak'),
                      onPressed: () => setState(() => _gyro = !_gyro),
                      icon: Icon(_gyro ? Icons.screen_rotation_rounded : Icons.pan_tool_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12 + MediaQuery.paddingOf(context).bottom,
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: const Color(0x99000000), borderRadius: BorderRadius.circular(20)),
                  child: Text(
                    _gyro ? L('360° · Telefonu çevir ya da sürükle') : L('360° · Sürükleyerek etrafa bak'),
                    style: TextStyle(fontFamily: AppFonts.family, fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  Lf('Fotoğraf: {0} · {1} · Wikimedia Commons', {'0': p.author, '1': p.license}),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: AppFonts.family, fontSize: 9.5, color: Colors.white60),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Panoramayı silindir gibi çizer: yatayda sonsuz döner, dikeyde bakış açısı kadar kayar.
class _PanoPainter extends CustomPainter {
  _PanoPainter(this.img, this.yaw, this.pitch, this.zoom);
  final ui.Image? img;
  final double yaw, pitch, zoom;

  @override
  void paint(Canvas canvas, Size size) {
    final im = img;
    if (im == null) return;
    // Dikeyde fotoğrafın ~%60'ı görünür (ufuk etrafı); yakınlaştırma bunu daraltır.
    final visH = im.height * 0.6 / zoom;
    final scale = size.height / visH;
    final srcW = size.width / scale;
    final top = (im.height - visH) / 2 + pitch * (im.height - visH) / 2;
    var x = yaw * im.width;
    final paint = Paint()..filterQuality = FilterQuality.medium;
    var dx = 0.0;
    while (dx < size.width) {
      final w = min(im.width - x, srcW - dx / scale);
      canvas.drawImageRect(im, Rect.fromLTWH(x, top, w, visH), Rect.fromLTWH(dx, 0, w * scale, size.height), paint);
      dx += w * scale;
      x = 0;
    }
  }

  @override
  bool shouldRepaint(_PanoPainter o) => o.img != img || o.yaw != yaw || o.pitch != pitch || o.zoom != zoom;
}
