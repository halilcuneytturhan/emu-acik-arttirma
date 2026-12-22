// Araç kataloğu: her kartın 3 boyutlu modeli arkadan-yandan ve önden.
//   flutter test tool/shots/vehicles_test.dart   → tool/shots/out/arac_*.png
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/match/vehicles3d.dart';
import 'package:emu_acik_artirma/match/view3d.dart';
import 'package:emu_acik_artirma/sports/motor_game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('araç kataloğu', (t) async {
    final cats = (jsonDecode(File('assets/data/catalog.json').readAsStringSync())['categories'] as List);
    for (final id in ['dream_garage', 'classic_cars', 'all_terrain', 'motorsport_stars']) {
      final names = [for (final i in (cats.firstWhere((c) => c['id'] == id)['items'] as List)) i['name'] as String];
      const cw = 420.0, ch = 200.0, cols = 4;
      final w = cw * cols, h = ch * (names.length / cols).ceil();
      final rec = ui.PictureRecorder(), c = Canvas(rec);
      c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF6E7480));
      for (var i = 0; i < names.length; i++) {
        final o = Offset(i % cols * cw, i ~/ cols * ch);
        c.save();
        c.translate(o.dx, o.dy);
        c.clipRect(const Rect.fromLTWH(1, 1, cw - 2, ch - 2));
        final look = VehicleLook.forName(names[i], const Color(0xFF2A78D0));
        final tall = const {'sail', 'catamaran', 'balloon', 'paramotor', 'icebreaker'}.contains(look.feats.firstOrNull);
        for (final (x, hd, k) in [(0.27, -pi / 2 - .55, 1.0), (0.74, pi / 2 + .6, 1.0)]) {
          final cam = Cam3D(focus: Offset.zero, forward: const Offset(0, -1), pitch: .36, dist: 40, focal: (tall ? 260 : 460) * k, center: Offset(cw * x, ch * (tall ? .84 : .60)));
          final m = Mesh3D(cam);
          addVehicle3d(m, Offset.zero, hd, 1, look, time: 1.3);
          m.flush(c);
        }
        paintTopVehicle(c, 24, 160, 2, look);
        final tp = TextPainter(text: TextSpan(text: names[i], style: const TextStyle(fontSize: 13, color: Colors.white)), textDirection: TextDirection.ltr)..layout();
        tp.paint(c, const Offset(6, 4));
        c.restore();
      }
      await t.runAsync(() async {
        final img = await rec.endRecording().toImage(w.round(), h.round());
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        File('tool/shots/out/arac_$id.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(d!.buffer.asUint8List());
      });
    }
  });
}
