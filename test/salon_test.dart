import 'dart:io';
import 'dart:ui' show PictureRecorder;

import 'package:emu_acik_artirma/core/ball_skin.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/core/outfit.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:emu_acik_artirma/match/emu_match.dart';
import 'package:emu_acik_artirma/match/mac_cizim.dart';
import 'package:emu_acik_artirma/match/player_look.dart';
import 'package:emu_acik_artirma/match/view3d.dart';
import 'package:emu_acik_artirma/widgets/kukla.dart';
import 'package:emu_acik_artirma/widgets/salon.dart';
import 'package:emu_acik_artirma/widgets/salon_ikonlar.dart';
import 'package:emu_acik_artirma/widgets/sprites.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('salon görselleri açılır, her ikonun Blender çizimi vardır', (t) async {
    await t.runAsync(Salon.instance.load);
    final s = Salon.instance;
    for (final i in [s.ikon, s.perde, s.masa, s.kenar, s.takoz, s.cerceve, s.tokmak, s.harf, s.kafa, s.top, s.seyirci, s.tus, s.cim, s.parke]) {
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

  testWidgets('maç parçaları: her saç, sakal ve aksesuar her açıdan, bütün toplar çizilir', (t) async {
    await t.runAsync(Salon.instance.load);
    final s = Salon.instance;
    expect(s.kafa!.width, kafaAci * 128);
    expect(s.kafa!.height, kafaKatman.length * 128);
    expect(s.top!.height, Top.values.length * 96);
    for (final h in Hair.values.where((h) => h != Hair.bald)) {
      expect(kafaKatman, contains('sac_${h.name}'));
    }
    for (final b in Beard.values.where((b) => b != Beard.none)) {
      expect(kafaKatman, contains('sakal_${b.name}'));
    }
    await t.pumpWidget(CustomPaint(size: const Size(300, 300), painter: _Hepsi()));
    expect(t.takeException(), isNull);
  });

  testWidgets('vitrin: her karakterin ve her giysinin 3B modeli vardır, her açıdan çizilir', (t) async {
    await t.runAsync(Salon.instance.load);
    expect(Kukla.hazir, isTrue);
    expect(Salon.instance.kaide, isNotNull);
    expect(Salon.instance.kaideIsik, isNotNull);
    const on = {OutfitSlot.hat: 'sapka', OutfitSlot.glasses: 'gozluk', OutfitSlot.neck: 'kolye', OutfitSlot.watch: 'saat', OutfitSlot.shoes: 'ayak'};
    final adlar = Kukla.modelAdlari;
    for (final i in outfitItems) {
      expect(adlar, contains('${on[i.slot]}_${i.style}'));
    }
    for (final c in characters) {
      // Kulağı olmayanın başında kendi parçası vardır (roketin kaskı, kralın tacı).
      expect(adlar.contains('kulak_${c.id == 'gece' ? 'gece' : c.kind}') || adlar.contains('oz_${c.id}_bas'), isTrue, reason: c.id);
    }
    await t.runAsync(() async {
      final ks = [
        for (final c in characters) await Kukla.karakter(c, const Outfit()),
        for (final i in outfitItems) await Kukla.karakter(characters.first, Outfit({i.slot: i})),
        for (final e in ['kupa', 'hediye', 'jeton']) await Kukla.esya(e),
      ];
      final canvas = Canvas(PictureRecorder());
      for (final k in ks) {
        for (final a in [0.0, 1.6, 3.1]) {
          k!.ciz(canvas, const Offset(100, 180), 160, a);
        }
      }
    });
    expect(t.takeException(), isNull);
  });

  testWidgets('EMU dövüşü: her karakter her hareketinde 3B modeliyle çizilir', (t) async {
    await t.runAsync(Salon.instance.load);
    final cat = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync()).category('emu_characters')!;
    final cam = Cam3D(focus: Offset.zero, forward: const Offset(-1, .3), pitch: .3, dist: 12, focal: 600, center: const Offset(200, 400));
    final sure = Stopwatch();
    var n = 0;
    for (final i in cat.items) {
      final b = EmuFighter(i, cat, 0);
      await t.runAsync(() async {
        emuKukla(b);
        for (var k = 0; k < 100 && emuKukla(b) == null; k++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      expect(emuKukla(b), isNotNull, reason: i.id);
      for (final a in EmuAct.values) {
        for (final q in [0.0, .5, 1.0]) {
          b
            ..act = a
            ..len = 1
            ..t = q;
          final rec = PictureRecorder();
          sure.start();
          paintEmu(Canvas(rec), cam, b, n * .016, win: a == EmuAct.idle && q == 1);
          sure.stop();
          rec.endRecording().dispose();
          n++;
        }
      }
    }
    debugPrint('dövüşçü başına ${(sure.elapsedMicroseconds / n / 1000).toStringAsFixed(2)} ms');
    expect(t.takeException(), isNull);
  });
}

class _Hepsi extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    for (final h in Hair.values) {
      for (final b in Beard.values) {
        for (final a in Acc.values) {
          final f = PixelFace(PlayerLook(3, h, 'black', b, a));
          for (var i = 0; i < kafaAci; i++) {
            canvas.drawPicture(f.yon(i)!);
          }
        }
      }
    }
    // Her yöne bakış (sırt, yan, ön; sağ ve sol), bone ve kaskla
    for (final (away, right) in const [(-1.0, 0.0), (1.0, 0.0), (0.0, 1.0), (0.0, -1.0), (0.0, 0.0), (-.7, .7), (.7, -.7)]) {
      paintHead(canvas, const Offset(50, 50), 40, 'Lionel Messi', away: away, right: right);
      paintHead(canvas, const Offset(50, 50), 40, null, away: away, right: right, cap: Colors.red);
      paintHead(canvas, const Offset(50, 50), 40, null, away: away, right: right, helmet: Colors.blue);
    }
    for (final d in const [-20.0, 0.0, 6.28, 999.0]) {
      for (final x in Top.values) {
        expect(topCiz(canvas, Offset.zero, 9, x, d), isTrue);
      }
      for (final b in ballSkins) {
        paintBallSkin(canvas, Offset.zero, 9, d, b);
      }
    }
  }

  @override
  bool shouldRepaint(_Hepsi o) => false;
}
