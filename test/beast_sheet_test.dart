import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/match/beast3d.dart';
import 'package:emu_acik_artirma/match/view3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Bütün hayvanlar her duruşta hatasız çizilir. BEAST_DIR verilirse sayfa çeker.
void main() {
  final cat = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  testWidgets('hayvan gövdeleri', (t) async {
    final dir = Platform.environment['BEAST_DIR'];
    for (final c in ['strongest_animals', 'dangerous_animals', 'dinosaurs', 'mythic_creatures', 'insect_army', 'cute_animals', 'pets']) {
      final items = cat.category(c)!.items;
      const w = 300.0, h = 230.0, cols = 6;
      final size = Size(w * cols, h * (items.length / cols).ceil());
      final rec = ui.PictureRecorder();
      final cv = Canvas(rec)..drawRect(Offset.zero & size, Paint()..color = const Color(0xFFBFA878));
      for (final (i, it) in items.indexed) {
        final look = BeastLook.of(it.id.split('.').last);
        final at = Offset((i % cols + .5) * w, (i ~/ cols + .72) * h);
        final cam = Cam3D(focus: Offset.zero, forward: const Offset(0, -1), pitch: .28, dist: 46, focal: 46 * 34, center: at);
        final m = i % 5;
        final o = BeastPose()
          ..t = i * .37
          ..gait = i * .8
          ..walk = m == 1 ? 1 : 0
          ..bite = m == 2 ? 1 : 0
          ..jaw = m == 2 || m == 3 ? 1 : 0
          ..rear = m == 3 ? 1 : 0
          ..roll = m == 4 && dir == null ? 1 : 0
          ..z = look.flies ? 1.0 : 0;
        paintBeast(cv, cam, Offset.zero, -pi / 2 + (i.isEven ? pi / 2 - .35 : -pi / 2 + .35), look, o);
        if (dir != null) {
          (TextPainter(text: TextSpan(text: it.id.split('.').last, style: const TextStyle(color: Colors.black, fontSize: 9)), textDirection: TextDirection.ltr)..layout()).paint(cv, at + const Offset(-140, 45));
        }
      }
      final pic = rec.endRecording();
      if (dir != null) {
        await t.runAsync(() async {
          final img = await pic.toImage(size.width.round(), size.height.round());
          File('$dir/$c.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
      }
    }
  });
}
