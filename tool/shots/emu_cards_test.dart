// ESKİ düz çizim. Kartlar ve kapak artık tool/blender/emu_foto.py ile yapılır.
// EMU Karakterleri kategorisinin kart resimlerini ve kapağını oyunun kendi çiziminden üretir:
//   EMU_OUT=/tmp/emu flutter test tool/shots/emu_cards_test.dart
//   python3 tool/make_emu_cards.py /tmp/emu
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/core/outfit.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:emu_acik_artirma/widgets/character_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final dir = Platform.environment['EMU_OUT'];
  test('kartlar', () async {
    Future<void> save(String name, Size s, void Function(Canvas) paint) async {
      final rec = ui.PictureRecorder();
      paint(Canvas(rec));
      final img = await rec.endRecording().toImage(s.width.round(), s.height.round());
      File('$dir/$name.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    }

    void rays(Canvas c, Size s, Offset o, Color col) {
      c.drawRect(Offset.zero & s, Paint()..shader = RadialGradient(center: Alignment(o.dx / s.width * 2 - 1, o.dy / s.height * 2 - 1), radius: .9, colors: [Color.lerp(col, Colors.white, .35)!, Color.lerp(col, const Color(0xFF1A1230), .6)!]).createShader(Offset.zero & s));
      final p = Paint()..color = const Color(0x16FFFFFF);
      for (var i = 0; i < 12; i++) {
        final a = i * pi / 6;
        c.drawPath(Path()..moveTo(o.dx, o.dy)..lineTo(o.dx + cos(a) * 1500, o.dy + sin(a) * 1500)..lineTo(o.dx + cos(a + .26) * 1500, o.dy + sin(a + .26) * 1500)..close(), p);
      }
    }

    void stand(Canvas c, EmuCharacter ch, Offset at, double w) {
      c.save();
      c.translate(at.dx, at.dy);
      c.drawOval(Rect.fromCenter(center: Offset(w / 2, w * .91), width: w * .56, height: w * .09), Paint()..color = const Color(0x55000000));
      paintCharacterLayer(c, Size.square(w), ch, const Outfit(), CharLayer.front);
      c.restore();
    }

    for (final c in characters) {
      await save(c.id, const Size.square(384), (k) {
        final b = HSLColor.fromColor(Color(c.pack.color)), body = HSLColor.fromColor(Color(c.body));
        // Zemin gövdeyle karışmasın: gövdenin karşı tonu.
        final far = ((b.hue - body.hue).abs() % 360), near = min(far, 360 - far) < 50 && body.saturation > .3;
        rays(k, const Size.square(384), const Offset(192, 190), near ? HSLColor.fromAHSL(1, (body.hue + 170) % 360, .55, .5).toColor() : b.withSaturation(max(.35, b.saturation * .8)).withLightness(.5).toColor());
        stand(k, c, const Offset(12, 18), 360);
      });
    }
    await save('cover', const Size(1000, 700), (k) {
      rays(k, const Size(1000, 700), const Offset(500, 330), const Color(0xFF4F8FEF));
      EmuCharacter ch(String id) => characterById(id)!;
      stand(k, ch('dalga'), const Offset(20, 150), 330);
      stand(k, ch('gece'), const Offset(650, 150), 330);
      stand(k, ch('roket'), const Offset(140, 240), 390);
      stand(k, ch('vrak'), const Offset(470, 240), 390);
      stand(k, ch('kor'), const Offset(265, 190), 480);
    });
  }, skip: dir == null);
}
