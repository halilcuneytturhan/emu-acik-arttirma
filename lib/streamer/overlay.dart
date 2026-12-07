import 'dart:async';
import 'dart:math';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../app/theme.dart';
import 'stream_hub.dart';
import 'streamer.dart';

/// İzleyicinin uygulamada yayını açtığı bağlantı.
String streamLink(String code) => 'emuacikartirma://izle/$code';

/// Uygulamanın en üstünde duran yayıncı katmanı (yalnızca yayıncı modunda):
/// sürüklenebilir kamera baloncuğu + logo/QR, kayıt düğmesi, canlı göstergesi,
/// izleyici emojileri ve kayıt sonu kapanış kartı. Hepsi uygulama içinde
/// çizildiği için ekran kaydına girer.
class StreamerOverlay extends StatelessWidget {
  const StreamerOverlay({super.key, required this.child, required this.navigatorKey});
  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([Streamer.instance, StreamHub.instance]),
    builder: (context, _) {
      final st = Streamer.instance;
      return Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            child,
            if (st.enabled) ...[
              const Positioned.fill(child: IgnorePointer(child: _ReactionLayer())),
              const _CameraCluster(),
              Positioned(
                right: 8,
                top: MediaQuery.paddingOf(context).top + 50,
                child: _TopPills(navigatorKey: navigatorKey),
              ),
            ],
            ValueListenableBuilder<bool>(
              valueListenable: st.outro,
              builder: (_, on, _) => on ? const Positioned.fill(child: OutroCard()) : const SizedBox.shrink(),
            ),
          ],
        ),
      );
    },
  );
}

/// Kayıt düğmesi ve canlı/izleyici göstergesi.
class _TopPills extends StatefulWidget {
  const _TopPills({required this.navigatorKey});
  final GlobalKey<NavigatorState> navigatorKey;
  @override
  State<_TopPills> createState() => _TopPillsState();
}

class _TopPillsState extends State<_TopPills> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (Streamer.instance.recording && mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _toggle() async {
    final st = Streamer.instance;
    final nav = widget.navigatorKey.currentState;
    if (!st.recording) {
      final err = await st.startRecording();
      if (err != null && nav != null && nav.mounted) {
        ScaffoldMessenger.maybeOf(nav.context)?.showSnackBar(SnackBar(content: Text(err)));
      }
      return;
    }
    final marks = [...st.highlights];
    final path = await st.stopRecording();
    if (nav == null || !nav.mounted) return;
    await showRecordingDone(nav.context, path, marks);
  }

  @override
  Widget build(BuildContext context) {
    final st = Streamer.instance, hub = StreamHub.instance;
    Widget pill(Widget child, {VoidCallback? onTap, Color? color}) => GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color ?? const Color(0xCC000000),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0x33FFFFFF)),
        ),
        child: DefaultTextStyle.merge(
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 0.6),
          child: child,
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        pill(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: st.recording ? BoxShape.rectangle : BoxShape.circle,
                  color: const Color(0xFFFF4D4D),
                ),
              ),
              const SizedBox(width: 6),
              Text(st.recording ? fmtDuration(st.recordElapsed) : 'KAYDET'),
            ],
          ),
          onTap: _toggle,
        ),
        if (hub.hosting) pill(Text('CANLI · ${hub.viewers} izleyici'), color: const Color(0xCCB3261E)),
        if (hub.hosting && hub.predictions.isNotEmpty && hub.state != null) _PredictionBar(hub: hub),
      ],
    );
  }
}

/// İzleyici tahminlerinin dağılımı (yayıncı ekranında).
class _PredictionBar extends StatelessWidget {
  const _PredictionBar({required this.hub});
  final StreamHub hub;

  @override
  Widget build(BuildContext context) {
    final s = hub.state!;
    final total = hub.predictions.values.fold(0, (a, b) => a + b);
    return Container(
      width: 150,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: const Color(0xCC000000), borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'İZLEYİCİ TAHMİNİ',
            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, letterSpacing: 1, color: Colors.white70),
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < s.seats.length; i++)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: total == 0 ? 0 : (hub.predictions[i] ?? 0) / total,
                        minHeight: 6,
                        backgroundColor: const Color(0x33FFFFFF),
                        color: EmuColors.players[s.seats[i].color % EmuColors.players.length],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${total == 0 ? 0 : ((hub.predictions[i] ?? 0) * 100 / total).round()}%',
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Sürüklenebilir kamera baloncuğu; altında logo ve (canlıysa) izleme QR'ı.
class _CameraCluster extends StatefulWidget {
  const _CameraCluster();
  @override
  State<_CameraCluster> createState() => _CameraClusterState();
}

class _CameraClusterState extends State<_CameraCluster> {
  CameraController? _cam;
  bool _starting = false;
  String? _camError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncCamera();
  }

  @override
  void didUpdateWidget(covariant _CameraCluster oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncCamera();
  }

  Future<void> _syncCamera() async {
    final want = Streamer.instance.camera;
    if (want && _cam == null && !_starting) {
      _starting = true;
      try {
        final cams = await availableCameras();
        final front = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.front, orElse: () => cams.first);
        final c = CameraController(front, ResolutionPreset.low, enableAudio: false);
        await c.initialize();
        if (!mounted) {
          await c.dispose();
          return;
        }
        setState(() => _cam = c);
      } catch (e) {
        if (mounted) setState(() => _camError = 'Kamera açılamadı');
      } finally {
        _starting = false;
      }
    } else if (!want && _cam != null) {
      final c = _cam;
      setState(() => _cam = null);
      await c?.dispose();
    }
  }

  @override
  void dispose() {
    _cam?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = Streamer.instance, hub = StreamHub.instance;
    final size = MediaQuery.sizeOf(context);
    const d = 96.0;
    final pos = st.cameraPos;
    final left = (size.width - d) * pos.dx, top = (size.height - d - 70) * pos.dy;
    final cam = _cam;
    return Positioned(
      left: left,
      top: top,
      child: GestureDetector(
        onPanUpdate: (u) => st.cameraPos = Offset(
          (left + u.delta.dx) / max(1, size.width - d),
          (top + u.delta.dy) / max(1, size.height - d - 70),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: d,
              height: d,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: EmuColors.gold, width: 3),
                color: const Color(0x55000000),
                boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 12)],
              ),
              child: ClipOval(
                child: cam != null && cam.value.isInitialized
                    ? FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: cam.value.previewSize?.height ?? d,
                          height: cam.value.previewSize?.width ?? d,
                          child: CameraPreview(cam),
                        ),
                      )
                    : Center(
                        child: Text(
                          st.camera ? (_camError ?? '…') : 'KAMERA',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2,
                            color: Color(0xAAFFFFFF),
                          ),
                        ),
                      ),
              ),
            ),
            if (st.showQr) ...[
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
                decoration: BoxDecoration(color: const Color(0xDD000000), borderRadius: BorderRadius.circular(10)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hub.hosting && hub.code != null) ...[
                      Container(
                        color: Colors.white,
                        padding: const EdgeInsets.all(2),
                        child: QrImageView(data: streamLink(hub.code!), size: 44, padding: EdgeInsets.zero),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'EMU AÇIK ARTIRMA',
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                            color: EmuColors.gold,
                          ),
                        ),
                        Text(
                          hub.hosting && hub.code != null ? 'İZLE: ${hub.code}' : 'Sen de oyna!',
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// İzleyici emojileri: alttan yukarı süzülür.
class _ReactionLayer extends StatefulWidget {
  const _ReactionLayer();
  @override
  State<_ReactionLayer> createState() => _ReactionLayerState();
}

class _ReactionLayerState extends State<_ReactionLayer> {
  final _live = <Reaction>[];
  StreamSubscription<Reaction>? _sub;
  final _rnd = Random();
  final _x = <int, double>{};

  @override
  void initState() {
    super.initState();
    _sub = StreamHub.instance.reactions.stream.listen((r) {
      if (!mounted || _live.length > 30) return;
      setState(() {
        _live.add(r);
        _x[r.id] = 0.6 + _rnd.nextDouble() * 0.35;
      });
      Future<void>.delayed(const Duration(milliseconds: 2600), () {
        if (mounted) setState(() => _live.remove(r));
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => Stack(
      children: [
        for (final r in _live)
          TweenAnimationBuilder<double>(
            key: ValueKey(r.id),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 2500),
            builder: (_, t, child) => Positioned(
              left: c.maxWidth * _x[r.id]! + sin(t * 6 + r.id) * 12,
              top: c.maxHeight * (0.85 - 0.6 * t),
              child: Opacity(opacity: (1 - t).clamp(0.0, 1.0), child: child),
            ),
            child: Text(r.emoji, style: const TextStyle(fontSize: 34)),
          ),
      ],
    ),
  );
}

/// Kaydın sonuna eklenen kapanış kartı ("Sen de oyna").
class OutroCard extends StatelessWidget {
  const OutroCard({super.key});
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(gradient: EmuColors.pageGradient),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'EMU AÇIK ARTIRMA',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 3, color: EmuColors.gold),
          ),
          const SizedBox(height: 10),
          const Text(
            'Bu oyunu sen de oyna!',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 6),
          Text('App Store ve Google Play\'de', style: TextStyle(fontSize: 14, color: EmuColors.grey)),
        ],
      ),
    ),
  );
}

/// Kayıt bitince: heyecanlı anlar ve paylaşım.
Future<void> showRecordingDone(BuildContext context, String? path, List<Highlight> marks) => showModalBottomSheet<void>(
  context: context,
  backgroundColor: EmuColors.panel,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (ctx) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            path == null ? 'KAYIT ALINAMADI' : 'KAYIT HAZIR',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 3, color: EmuColors.gold),
          ),
          const SizedBox(height: 10),
          if (marks.isNotEmpty) ...[
            Text('Heyecanlı anlar (kırpmak için):', style: TextStyle(color: EmuColors.grey, fontSize: 13)),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final m in marks)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0x33FFFFFF),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(fmtDuration(m.at), style: const TextStyle(fontWeight: FontWeight.w900)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(m.label)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (path != null)
            FilledButton(
              onPressed: () => SharePlus.instance.share(
                ShareParams(files: [XFile(path)], text: 'EMU Açık Artırma oynadık! Sen de oyna 🔨 #EmuAcikArtirma'),
              ),
              child: const Text('Paylaş (TikTok, Reels, Shorts)'),
            )
          else
            Text(
              'Ekran kaydı izni verilmemiş olabilir.',
              textAlign: TextAlign.center,
              style: TextStyle(color: EmuColors.grey),
            ),
        ],
      ),
    ),
  ),
);
