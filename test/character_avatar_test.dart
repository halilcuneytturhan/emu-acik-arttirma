import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:emu_acik_artirma/widgets/character_avatar.dart';

void main() {
  // Kolun gövdeyle birleşimi bazı boylarda bozuluyor, kol kayboluyordu.
  testWidgets('Kollar her boyda çizilir', (tester) async {
    final key = GlobalKey();
    final c = characterById('ozel_f6f1e7_ffffff_bear_0_1')!;
    for (var size = 100.0; size < 200; size += 3.7) {
      await tester.pumpWidget(Center(
        child: RepaintBoundary(key: key, child: CharacterAvatar(c, size: size, animate: false, aura: false)),
      ));
      final box = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final (ByteData data, int w, int h) = (await tester.runAsync(() async {
        final img = await box.toImage();
        return ((await img.toByteData(format: ui.ImageByteFormat.rawRgba))!, img.width, img.height);
      }))!;
      // El merkezleri: gövdeden 1.4 yarıçap yanda, 0.9 yarıçap aşağıda.
      final r = size * 0.27, y = (size * 0.9 - r * 1.68 + r * 0.9).round();
      for (final k in [-1, 1]) {
        final x = (size / 2 + k * r * 1.4).round();
        expect(y < h && x < w, isTrue);
        expect(data.getUint8((y * w + x) * 4 + 3), 255, reason: 'boy $size, kol $k');
      }
    }
  });

  // Büyük vitrin karakteri her karede çizilir, kesik kesik oynamaz.
  testWidgets('60 kare istenince animasyon durup beklemez', (tester) async {
    await tester.pumpWidget(CharacterAvatar(characterById('ozel_1e1e26_ffd2d6_frog_0_1')!, fps: 60));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.binding.hasScheduledFrame, isTrue);
    }
    await tester.pumpWidget(const SizedBox());
  });
}
