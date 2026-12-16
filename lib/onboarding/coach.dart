import 'dart:async';
import '../l10n/lang.dart';
import 'package:flutter/material.dart';
import '../widgets/slow_loop.dart';

import '../app/config.dart';
import '../widgets/game_tutorial.dart' show PixelPanelPainter, PixelButton;
import '../widgets/pixel_text.dart';
import '../widgets/sprites.dart';

/// Bir oyun moduna ilk girişte gösterilen tanıtımın kaydı.
abstract final class ModeTour {
  static bool seen(String id) => AppSettings.instance.prefs.getBool('tour_$id') ?? false;
  static void done(String id) => AppSettings.instance.prefs.setBool('tour_$id', true);
}

class CoachStep {
  CoachStep(this.target, this.text);
  final GlobalKey? target;
  final String text;
}

/// Mod tanıtımı: adımları sırayla, ilgili bölgeyi vurgulayarak gösterir.
/// Bir kez bitince ya da geçilince o mod için bir daha çıkmaz.
/// [ready] false iken (örneğin giriş animasyonu sürerken) bekler.
class CoachTour extends StatefulWidget {
  CoachTour({super.key, required this.id, required this.title, required this.steps, this.ready = true, this.onVisible, this.onDone});

  /// Tanıtım bitince ya da geçilince (bir kez) çağrılır.
  final VoidCallback? onDone;
  final String id;
  final String title;
  final List<CoachStep> steps;
  final bool ready;

  /// Tanıtım görünür hâle gelince true, kapanınca false ile çağrılır
  /// (oyunu tanıtım sırasında durdurmak için).
  final ValueChanged<bool>? onVisible;

  @override
  State<CoachTour> createState() => _CoachTourState();
}

class _CoachTourState extends State<CoachTour> {
  int _i = 0;
  late bool _done = ModeTour.seen(widget.id);
  bool? _shown;

  void _report(bool v) {
    if (_shown == v) return;
    _shown = v;
    final cb = widget.onVisible;
    if (cb != null) WidgetsBinding.instance.addPostFrameCallback((_) => cb(v));
  }

  @override
  void dispose() {
    final cb = widget.onVisible;
    if (_shown == true && cb != null) WidgetsBinding.instance.addPostFrameCallback((_) => cb(false));
    super.dispose();
  }

  void _finish() {
    ModeTour.done(widget.id);
    setState(() => _done = true);
    widget.onDone?.call();
  }

  @override
  Widget build(BuildContext context) {
    final visible = !_done && widget.ready && widget.steps.isNotEmpty;
    _report(visible);
    if (!visible) return SizedBox.shrink();
    final last = _i >= widget.steps.length - 1;
    final st = widget.steps[_i.clamp(0, widget.steps.length - 1)];
    return CoachOverlay(
      key: ValueKey('${widget.id}$_i'),
      target: st.target,
      text: st.text,
      step: _i,
      total: widget.steps.length,
      title: widget.title,
      okLabel: last ? L('BAŞLA') : L('ANLADIM'),
      onOk: last ? _finish : () => setState(() => _i++),
      onSkip: last ? null : _finish,
    );
  }
}

/// İlk maç ipucu: ekranı karartır, anlatılan bölgeyi parlayan bir çerçeveyle
/// açıkta bırakır ve yanına bir piksel balon koyar. Dokunuşlar alttaki oyuna geçer.
class CoachOverlay extends StatefulWidget {
  const CoachOverlay({super.key, required this.target, required this.text, required this.step, required this.onOk, this.total = 5, this.title = 'İPUCU', this.okLabel = 'ANLADIM', this.onSkip});
  final GlobalKey? target;
  final String text;
  final int step;
  final int total;
  final String title;
  final String okLabel;
  final VoidCallback onOk;
  final VoidCallback? onSkip;

  @override
  State<CoachOverlay> createState() => _CoachState();
}

class _CoachState extends State<CoachOverlay> with SingleTickerProviderStateMixin {
  late final _pulse = SlowLoop(vsync: this, duration: const Duration(milliseconds: 1100), reverse: true);
  Rect? _hole;

  /// Bilgi kutusu kendiliğinden geçme süresi (oyuncu basmazsa).
  static const autoNext = Duration(seconds: 6);
  Timer? _auto;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    _auto = Timer(autoNext, () {
      if (mounted) widget.onOk();
    });
  }

  void _measure() {
    if (!mounted) return;
    final me = context.findRenderObject() as RenderBox?;
    final t = widget.target?.currentContext?.findRenderObject() as RenderBox?;
    Rect? r;
    if (me != null && t != null && t.attached && t.hasSize) {
      final o = t.localToGlobal(Offset.zero, ancestor: me);
      r = (o & t.size).inflate(8);
    }
    if (r != _hole) setState(() => _hole = r);
  }

  @override
  void dispose() {
    _auto?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    return LayoutBuilder(
      builder: (context, box) {
        final hole = _hole;
        final h = box.maxHeight;
        // Balon: bölge ekranın alt yarısındaysa üstüne, değilse altına.
        final below = hole == null || hole.center.dy < h * 0.5;
        final bubble = _bubble();
        return Stack(
          children: [
            // Tanıtım sırasında oyun durur; alttaki ekrana dokunulmaz.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: AnimatedBuilder(
                animation: _pulse,
                builder: (_, _) => CustomPaint(size: box.biggest, painter: _CoachPainter(hole, _pulse.value)),
              ),
            ),
            if (hole == null)
              Positioned(left: 14, right: 14, bottom: MediaQuery.paddingOf(context).bottom + 150, child: bubble)
            else if (below)
              Positioned(left: 14, right: 14, top: (hole.bottom + 12).clamp(0, h - 150), child: bubble)
            else
              Positioned(left: 14, right: 14, bottom: (h - hole.top + 12).clamp(0, h - 150), child: bubble),
          ],
        );
      },
    );
  }

  Widget _bubble() => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 340),
    curve: Curves.easeOutBack,
    builder: (_, v, child) => Opacity(
      opacity: v.clamp(0, 1),
      child: Transform.scale(scale: 0.9 + 0.1 * v, child: child),
    ),
    child: CustomPaint(
      painter: PixelPanelPainter(3, const Color(0xF7141220), rampGold),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Sprite('info', size: 22),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                  '${widget.title} · ${widget.step + 1}/${widget.total}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: pixelFont, fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFFEFC64A)),
                ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(widget.text, style: const TextStyle(fontSize: 14, height: 1.38, fontWeight: FontWeight.w700, color: Colors.white)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: widget.onSkip == null
                      ? const SizedBox()
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: GestureDetector(
                            onTap: widget.onSkip,
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                              child: Text(
                                L('Tanıtımı geç'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0x99FFFFFF)),
                              ),
                            ),
                          ),
                        ),
                ),
                const SizedBox(width: 8),
                SizedBox(width: 124, child: PixelButton(label: widget.okLabel, onTap: widget.onOk, height: 38, fontSize: 14)),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _CoachPainter extends CustomPainter {
  _CoachPainter(this.hole, this.t);
  final Rect? hole;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Paint()..color = const Color(0xB3000000);
    final h = hole;
    if (h == null) {
      canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0x66000000));
      return;
    }
    final rr = RRect.fromRectAndRadius(h, const Radius.circular(14));
    canvas.drawPath(Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), Path()..addRRect(rr)), dim);
    // Parlayan altın çerçeve + dışa yayılan halka.
    canvas.drawRRect(rr.inflate(3 + 5 * t), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xFFEFC64A).withValues(alpha: 0.55 * (1 - t)));
    canvas.drawRRect(rr, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xFFFBE58E));
  }

  @override
  bool shouldRepaint(_CoachPainter old) => old.hole != hole || old.t != t;
}
