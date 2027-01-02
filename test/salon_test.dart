import 'package:emu_acik_artirma/widgets/salon.dart';
import 'package:emu_acik_artirma/widgets/salon_ikonlar.dart';
import 'package:emu_acik_artirma/widgets/sprites.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('salon görselleri açılır, her ikonun Blender çizimi vardır', (t) async {
    await t.runAsync(Salon.instance.load);
    final s = Salon.instance;
    for (final i in [s.ikon, s.perde, s.masa, s.kenar, s.takoz, s.cerceve, s.tokmak, s.harf]) {
      expect(i, isNotNull);
    }
    for (final k in spriteKinds) {
      expect(salonIkonlar, contains(k));
    }
    expect(s.ikon!.height, greaterThanOrEqualTo((salonIkonlar.length / 12).ceil() * 192));
    expect(s.harf!.height, greaterThanOrEqualTo((salonHarfler.length / 10).ceil() * 192));
    expect(YaldizYazi.olur('BAŞLA!'), isTrue);
    await t.pumpWidget(const MaterialApp(home: Column(children: [Sprite('gavel'), PixelText('321', height: 40), TokmakVurusu(t: .1, size: 80)])));
    expect(t.takeException(), isNull);
  });
}
