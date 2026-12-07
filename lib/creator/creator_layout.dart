import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';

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
  Offset _pos(String k, Offset d) => Offset(_p.getDouble('${k}_x') ?? d.dx, _p.getDouble('${k}_y') ?? d.dy);
  void _setPos(String k, Offset o) {
    _p.setDouble('${k}_x', o.dx);
    _p.setDouble('${k}_y', o.dy);
    notifyListeners();
  }

  Offset get itemPos => _pos('creator_item', const Offset(0.5, 0));
  set itemPos(Offset o) => _setPos('creator_item', o);
  Offset get listPos => _pos('creator_list', const Offset(0.5, 1));
  set listPos(Offset o) => _setPos('creator_list', o);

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
              const Positioned.fill(child: _CameraBackdrop()),
              Positioned.fill(child: child),
              Positioned(top: mq.padding.top + 10, left: 12, right: 12, child: const _Controls(hud: true)),
            ],
          ),
        );
      }
      return Material(
        color: Colors.black,
        child: Stack(
          children: [
            const Positioned.fill(child: _CameraBackdrop()),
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
            if (icon != null) ...[Icon(icon, size: 15, color: Colors.white), const SizedBox(width: 5)],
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
    return Row(
      children: [
        btn('ÇIK', () => m.on = false, icon: Icons.close_rounded),
        const Spacer(),
        if (!hud) ...[
          btn('YER', () => m.side = nextSide, icon: Icons.swap_horiz_rounded),
          const SizedBox(width: 8),
          btn('BOYUT', m.nextSize, icon: Icons.photo_size_select_large_rounded),
        ],
      ],
    );
  }
}

/// Tam ekran ön kamera; açılamazsa koyu bir zemin ve kısa açıklama.
class _CameraBackdrop extends StatefulWidget {
  const _CameraBackdrop();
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
      if (cams.isEmpty) throw 'Kamera bulunamadı';
      final front = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.front, orElse: () => cams.first);
      final c = CameraController(front, ResolutionPreset.high, enableAudio: false);
      await c.initialize();
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() => _cam = c);
    } catch (e) {
      if (mounted) setState(() => _error = 'Kamera açılamadı. İzin verdiğinden emin ol.');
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
      final ps = cam.value.previewSize!;
      return ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(width: ps.height, height: ps.width, child: CameraPreview(cam)),
        ),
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
              _error ?? 'KAMERA',
              style: const TextStyle(color: Color(0x88FFFFFF), fontWeight: FontWeight.w800, letterSpacing: 1),
            ),
          ],
        ),
      ),
    );
  }
}
