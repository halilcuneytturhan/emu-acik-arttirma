import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/fonts.dart';
import '../l10n/lang.dart';
import '../match/tv_score.dart';
import 'game_tutorial.dart' show PixelButton, PixelPanelPainter;
import 'sprites.dart';

/// Rakip hazır verince karşı tarafta çıkan kutu: "X hazır, sen de hazır ver".
/// "Sonra" denirse aynı çağrı bir daha çıkmaz; [call] değişince yenisi çıkar.
class ReadyCall extends StatefulWidget {
  const ReadyCall({super.key, required this.call, required this.names, required this.note, required this.label, required this.onReady});

  /// Çağrının kimliği; null: bekleyen yok, kutu yok.
  final String? call;
  final List<String> names;
  final String note, label;
  final VoidCallback onReady;

  @override
  State<ReadyCall> createState() => _ReadyCallState();
}

class _ReadyCallState extends State<ReadyCall> {
  String? _skipped;

  @override
  void didUpdateWidget(ReadyCall old) {
    super.didUpdateWidget(old);
    if (widget.call == null) {
      _skipped = null;
    } else if (widget.call != old.call) {
      HapticFeedback.mediumImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    final show = widget.call != null && widget.call != _skipped;
    if (!show) return const SizedBox.shrink();
    return Material(
      color: const Color(0x99000000),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: .8, end: 1),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutBack,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 330),
              child: CustomPaint(
                painter: PixelPanelPainter(3, const Color(0xFF1A1522), rampGold),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: Sprite('sword', size: 46, cells: 20, shadow: false)),
                      const SizedBox(height: 10),
                      Text(
                        Lf('{0} HAZIR!', {'0': widget.names.join(', ')}),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Tv.text(22, color: rampGold[4], weight: FontWeight.w900),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.note,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xCCFFFFFF)),
                      ),
                      const SizedBox(height: 16),
                      PixelButton(label: widget.label, onTap: widget.onReady),
                      const SizedBox(height: 10),
                      PixelButton(label: L('SONRA'), onTap: () => setState(() => _skipped = widget.call), ramp: rampViolet, height: 44, fontSize: 15),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
