import '../l10n/lang.dart';
import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter_screen_recording/flutter_screen_recording.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/config.dart';
import '../app/theme.dart';
import 'app_qr.dart';

/// Oyun kartının ekrandaki yeri.
enum CreatorSide { left, center, right }

/// Çekim modu ayarları (TikTok/Reels videosu için): arkada ön kamera tam
/// ekran, oyun önde küçültülmüş kart olarak durur.
class CreatorMode extends ChangeNotifier {
  CreatorMode._();
  static final instance = CreatorMode._();

  static const sizes = [0.56, 0.66, 0.76];

  get _p => AppSettings.instance.prefs;

  bool _on = false;
  bool get on => _on;
  set on(bool v) {
    _on = v;
    notifyListeners();
  }

  CreatorSide get side => CreatorSide.values[(_p.getInt('creator_side') ?? 2).clamp(0, 2)];
  set side(CreatorSide s) {
    _p.setInt('creator_side', s.index);
    notifyListeners();
  }

  /// Çekim katmanındaki blokların yeri (0..1); yüzü kapatmasın diye sürüklenir.
  Offset pos(String k, Offset d) => Offset(_p.getDouble('${k}_x') ?? d.dx, _p.getDouble('${k}_y') ?? d.dy);
  void setPos(String k, Offset o) {
    _p.setDouble('${k}_x', o.dx);
    _p.setDouble('${k}_y', o.dy);
    notifyListeners();
  }

  Offset get itemPos => pos('creator_item', const Offset(0.5, 0));
  set itemPos(Offset o) => setPos('creator_item', o);
  Offset get listPos => pos('creator_list', const Offset(0.5, 1));
  set listPos(Offset o) => setPos('creator_list', o);

  int get sizeIndex => (_p.getInt('creator_size') ?? 1).clamp(0, sizes.length - 1);
  double get scale => sizes[sizeIndex];
  void nextSize() {
    _p.setInt('creator_size', (sizeIndex + 1) % sizes.length);
    notifyListeners();
  }

  /// Oyun ekranı açıkken (sayaç) oyun saydam katman olarak kameranın
  /// üstüne çizilir; diğer ekranlar küçük kart olarak durur.
  int _huds = 0;
  bool get hudActive => _huds > 0;
  void enterHud() {
    _huds++;
    WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
  }

  void leaveHud() {
    _huds = (_huds - 1).clamp(0, 99);
    WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
  }

  /// Ön/arka kamera.
  bool _front = true;
  bool get front => _front;
  void flipCamera() {
    _front = !_front;
    notifyListeners();
  }

  // ---- ekran kaydı ----
  DateTime? _recStart;
  Timer? _tick;
  bool get recording => _recStart != null;
  Duration get elapsed => _recStart == null ? Duration.zero : DateTime.now().difference(_recStart!);

  /// Son kaydın yolu (paylaş kartı için) ya da hata metni.
  String? lastVideo, recordError;

  Future<void> toggleRecording() async {
    recordError = null;
    if (!recording) {
      lastVideo = null;
      try {
        final ok = await FlutterScreenRecording.startRecordScreenAndAudio(
          'emu_${DateTime.now().millisecondsSinceEpoch}',
          titleNotification: L('EMU Açık Artırma'),
          messageNotification: L('Ekran kaydı sürüyor'),
        );
        if (!ok) {
          recordError = L('Kayıt başlatılamadı. İzinleri kontrol et.');
        } else {
          _recStart = DateTime.now();
          _tick = Timer.periodic(const Duration(seconds: 1), (_) => notifyListeners());
        }
      } catch (_) {
        recordError = L('Bu cihazda ekran kaydı desteklenmiyor.');
      }
      notifyListeners();
      return;
    }
    _tick?.cancel();
    String path = '';
    try {
      path = await FlutterScreenRecording.stopRecordScreen;
    } catch (e) {
      debugPrint('creator_layout: $e');
    }
    _recStart = null;
    if (path.isNotEmpty && File(path).existsSync()) {
      lastVideo = path;
    } else {
      recordError = L('Kayıt kaydedilemedi.');
    }
    notifyListeners();
  }

  void shareLast() {
    final p = lastVideo;
    if (p == null) return;
    SharePlus.instance.share(ShareParams(files: [XFile(p)], text: L('EMU Açık Artırma oynadık! #EmuAcikArtirma')));
  }

  void dismissRecordResult() {
    lastVideo = null;
    recordError = null;
    notifyListeners();
  }

  /// Testlerde kamera açılmaz, yerine koyu zemin çizilir.
  static bool useCamera = true;
}

/// Uygulamanın kökünü sarar; çekim modu açıkken arkada kamera, önde
/// küçültülmüş oyun kartı gösterilir. Oyun kartı dokunmaya açık kalır.
class CreatorLayout extends StatelessWidget {
  const CreatorLayout({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: CreatorMode.instance,
    builder: (context, _) {
      final m = CreatorMode.instance;
      if (!m.on) return child;
      final mq = MediaQuery.of(context);
      final size = mq.size;
      final s = m.scale;
      final align = switch (m.side) {
        CreatorSide.left => Alignment.bottomLeft,
        CreatorSide.center => Alignment.bottomCenter,
        CreatorSide.right => Alignment.bottomRight,
      };
      final radius = 34.0;
      if (m.hudActive) {
        return Material(
          color: Colors.black,
          child: Stack(
            children: [
              Positioned.fill(child: _CameraBackdrop(key: ValueKey(m.front))),
              const Positioned.fill(child: _Scrim()),
              Positioned.fill(child: child),
              const Positioned.fill(child: _QrBadge()),
              Positioned(top: mq.padding.top + 10, left: 12, right: 12, child: const _Controls(hud: true)),
            ],
          ),
        );
      }
      return Material(
        color: Colors.black,
        child: Stack(
          children: [
            Positioned.fill(child: _CameraBackdrop(key: ValueKey(m.front))),
            const Positioned.fill(child: _Scrim()),
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.fromLTRB(14, 0, 14, mq.padding.bottom + 18),
                child: Align(
                  alignment: align,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    width: size.width * s,
                    height: size.height * s,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(radius * s + 6),
                      border: Border.all(color: EmuColors.gold.withValues(alpha: 0.9), width: 2.5),
                      boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 28, offset: Offset(0, 12))],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(radius * s + 4),
                      child: FittedBox(
                        fit: BoxFit.fill,
                        child: SizedBox(
                          width: size.width,
                          height: size.height,
                          child: MediaQuery(
                            data: mq.copyWith(padding: EdgeInsets.zero, viewPadding: EdgeInsets.zero),
                            child: child,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const Positioned.fill(child: _QrBadge()),
            Positioned(top: mq.padding.top + 10, left: 12, right: 12, child: const _Controls()),
          ],
        ),
      );
    },
  );
}

class _Controls extends StatelessWidget {
  const _Controls({this.hud = false});
  final bool hud;

  @override
  Widget build(BuildContext context) {
    final m = CreatorMode.instance;
    Widget btn(String label, VoidCallback onTap, {IconData? icon}) => GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0x80000000),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0x40FFFFFF)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: Colors.white),
              if (label.isNotEmpty) const SizedBox(width: 5),
            ],
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
      ),
    );
    final nextSide = CreatorSide.values[(m.side.index + 1) % 3];
    final rec = m.recording;
    final secs = m.elapsed.inSeconds;
    final time = '${(secs ~/ 60).toString().padLeft(2, '0')}:${(secs % 60).toString().padLeft(2, '0')}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Üst sıra: çık · (boşluk) · kamera çevir + kayıt. Hiçbir düğme üst üste binmez.
        Row(
          children: [
            if (!rec) btn(L('ÇIK'), () => m.on = false, icon: Icons.close_rounded),
            const Spacer(),
            if (!rec) ...[btn('', m.flipCamera, icon: Icons.cameraswitch_rounded), const SizedBox(width: 8)],
            GestureDetector(
              onTap: m.toggleRecording,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: rec ? const Color(0xE6D32F2F) : const Color(0x80000000),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: rec ? Colors.white : const Color(0x40FFFFFF), width: rec ? 1.6 : 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: rec ? Colors.white : const Color(0xFFFF4D4D),
                        shape: rec ? BoxShape.rectangle : BoxShape.circle,
                        borderRadius: rec ? BorderRadius.circular(2) : null,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      rec ? time : L('KAYDET'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 0.6,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        // Alt sıra (kart modunda): yer ve boyut sağda.
        if (!hud && !rec) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              btn('YER', () => m.side = nextSide, icon: Icons.swap_horiz_rounded),
              const SizedBox(width: 8),
              btn(L('BOYUT'), m.nextSize, icon: Icons.photo_size_select_large_rounded),
            ],
          ),
        ],
        if (m.lastVideo != null || m.recordError != null) ...[
          const SizedBox(height: 10),
          Center(
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
              decoration: BoxDecoration(
                color: const Color(0xE6000000),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: EmuColors.gold.withValues(alpha: 0.7)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    m.recordError ?? L('Kayıt galeriye hazır'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                  if (m.lastVideo != null) ...[
                    const SizedBox(width: 10),
                    btn(L('PAYLAŞ'), m.shareLast, icon: Icons.ios_share_rounded),
                  ],
                  IconButton(
                    onPressed: m.dismissRecordResult,
                    icon: const Icon(Icons.close_rounded, size: 18, color: Colors.white70),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Kameranın bir köşesinde küçük uygulama karekodu; sürüklenebilir.
class _QrBadge extends StatelessWidget {
  const _QrBadge();

  @override
  Widget build(BuildContext context) {
    final m = CreatorMode.instance;
    final mq = MediaQuery.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        const size = 50.0; // QR + kenar
        final area = Rect.fromLTRB(10, mq.padding.top + 104, box.maxWidth - 10, box.maxHeight - mq.padding.bottom - 8);
        // Varsayılan: sol kenarda, ortanın biraz altında (başlıkların ve kartın dışında).
        final p = m.pos('creator_qr2', const Offset(0, 0.42));
        final left = area.left + (area.width - size) * p.dx;
        final top = area.top + (area.height - size - 16) * p.dy;
        return Stack(
          children: [
            Positioned(
              left: left,
              top: top,
              child: GestureDetector(
                onPanUpdate: (d) => m.setPos(
                  'creator_qr2',
                  Offset(
                    (p.dx + d.delta.dx / (area.width - size)).clamp(0.0, 1.0),
                    (p.dy + d.delta.dy / (area.height - size - 16)).clamp(0.0, 1.0),
                  ),
                ),
                child: const AppQr(size: 40, label: null),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Tam ekran ön kamera; açılamazsa koyu bir zemin ve kısa açıklama.
class _CameraBackdrop extends StatefulWidget {
  const _CameraBackdrop({super.key});
  @override
  State<_CameraBackdrop> createState() => _CameraBackdropState();
}

class _CameraBackdropState extends State<_CameraBackdrop> {
  CameraController? _cam;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (CreatorMode.useCamera) _open();
  }

  Future<void> _open() async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) throw L('Kamera bulunamadı');
      final front = cams.firstWhere(
        (c) => c.lensDirection == (CreatorMode.instance.front ? CameraLensDirection.front : CameraLensDirection.back),
        orElse: () => cams.first,
      );
      final c = CameraController(front, ResolutionPreset.veryHigh, enableAudio: false);
      await c.initialize();
      // Uygulama dikey: görüntü telefon yatık dursa da yan dönmesin.
      try {
        await c.lockCaptureOrientation(DeviceOrientation.portraitUp);
      } catch (e) {
        debugPrint('creator_layout: $e');
      }
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() => _cam = c);
    } catch (e) {
      if (mounted) setState(() => _error = L('Kamera açılamadı. İzin verdiğinden emin ol.'));
    }
  }

  @override
  void dispose() {
    _cam?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cam = _cam;
    if (cam != null && cam.value.isInitialized) {
      // CameraPreview dikeyde kendi oranını ve dönüşünü ayarlar; ekranı
      // gerdirmeden kaplaması için yalnızca büyütülür (kırpılır).
      return LayoutBuilder(
        builder: (context, box) {
          final screen = box.maxWidth / box.maxHeight;
          final preview = 1 / cam.value.aspectRatio; // dikey oran
          final scale = screen > preview ? screen / preview : preview / screen;
          return ClipRect(
            child: OverflowBox(
              maxWidth: double.infinity,
              maxHeight: double.infinity,
              child: Transform.scale(
                scale: scale,
                child: SizedBox(width: box.maxWidth, child: CameraPreview(cam)),
              ),
            ),
          );
        },
      );
    }
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2A2F3A), Color(0xFF0E1014)],
        ),
      ),
      child: Align(
        alignment: const Alignment(0, -0.55),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.person_rounded, size: 120, color: Color(0x33FFFFFF)),
            const SizedBox(height: 8),
            Text(
              _error ?? L('KAMERA'),
              style: const TextStyle(color: Color(0x88FFFFFF), fontWeight: FontWeight.w800, letterSpacing: 1),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kameranın üstünde ve altında hafif karartma: açık zeminde de yazılar,
/// düğmeler okunur.
class _Scrim extends StatelessWidget {
  const _Scrim();

  @override
  Widget build(BuildContext context) => const IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x99000000), Color(0x00000000), Color(0x00000000), Color(0x8C000000)],
          stops: [0, 0.3, 0.62, 1],
        ),
      ),
    ),
  );
}
