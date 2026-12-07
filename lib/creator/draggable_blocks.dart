import 'dart:math';

import 'package:flutter/material.dart';

import 'creator_layout.dart';

/// Çekim katmanında sürüklenebilir bir blok.
class StageBlock {
  const StageBlock(this.id, this.child, {required this.initial, required this.anchor});

  /// Yerin saklandığı anahtar.
  final String id;
  final Widget child;

  /// Varsayılan yer (alan içinde 0..1).
  final Offset initial;

  /// Bloğun hangi noktası o yere oturur.
  final Alignment anchor;
}

/// Blokları verilen alanda yerleştirir; parmakla sürüklenince yeri
/// saklanır, böylece yüzü kapatmayacak yerde kalır. Ekrandan taşmaz.
class DraggableBlocks extends StatelessWidget {
  const DraggableBlocks({super.key, required this.blocks, this.padding = EdgeInsets.zero});
  final List<StageBlock> blocks;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final m = CreatorMode.instance;
    return LayoutBuilder(
      builder: (context, box) {
        final area = Rect.fromLTRB(
          padding.left,
          padding.top,
          box.maxWidth - padding.right,
          box.maxHeight - padding.bottom,
        );
        return Stack(
          children: [
            for (final b in blocks)
              Builder(
                builder: (context) {
                  final pos = m.pos('stage_${b.id}', b.initial);
                  return Positioned.fill(
                    child: CustomSingleChildLayout(
                      delegate: _At(area, pos, b.anchor),
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onPanUpdate: (d) => m.setPos(
                          'stage_${b.id}',
                          Offset(
                            (pos.dx + d.delta.dx / area.width).clamp(0.0, 1.0),
                            (pos.dy + d.delta.dy / area.height).clamp(0.0, 1.0),
                          ),
                        ),
                        child: b.child,
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}

class _At extends SingleChildLayoutDelegate {
  _At(this.area, this.pos, this.anchor);
  final Rect area;
  final Offset pos;
  final Alignment anchor;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) =>
      BoxConstraints(maxWidth: area.width, maxHeight: area.height);

  @override
  Offset getPositionForChild(Size size, Size child) {
    final p = Offset(area.left + area.width * pos.dx, area.top + area.height * pos.dy);
    final a = anchor.alongSize(child);
    final x = (p.dx - a.dx).clamp(area.left, max(area.left, area.right - child.width));
    final y = (p.dy - a.dy).clamp(area.top, max(area.top, area.bottom - child.height));
    return Offset(x.toDouble(), y.toDouble());
  }

  @override
  bool shouldRelayout(_At o) => o.area != area || o.pos != pos || o.anchor != anchor;
}
