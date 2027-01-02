// İkon katmanlarını (SDF + renk) Blender betiğinin okuyacağı dosyalara yazar:
//   flutter test tool/blender/katman_aktar_test.dart
// Çıktı: tool/blender/out/katman/<ikon>.json + .f32 (her katman N×N float)
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:emu_acik_artirma/widgets/sprites.dart';
import 'package:flutter_test/flutter_test.dart';

const n = 128;
const span = 1.15; // ızgara -span..span

void main() {
  test('katmanlar', () {
    final dir = Directory('tool/blender/out/katman')..createSync(recursive: true);
    for (final k in File('tool/blender/ikonlar.txt').readAsLinesSync().where((l) => l.isNotEmpty)) {
      // ignore: invalid_use_of_visible_for_testing_member
      final layers = spriteLayers(k);
      final meta = [];
      final data = Float32List(layers.length * n * n);
      var i = 0;
      for (final l in layers) {
        meta.add({
          'ramp': [for (final c in l.ramp) [c.r, c.g, c.b]],
          'sphere': l.sphereC == null ? null : [l.sphereC!.dx, l.sphereC!.dy, l.sphereR],
          'pillow': l.pillow,
          'bias': l.bias,
        });
        for (var y = 0; y < n; y++) {
          for (var x = 0; x < n; x++) {
            data[i++] = l.sdf((x / (n - 1) * 2 - 1) * span, (y / (n - 1) * 2 - 1) * span);
          }
        }
      }
      File('${dir.path}/$k.json').writeAsStringSync(jsonEncode({'n': n, 'span': span, 'layers': meta}));
      File('${dir.path}/$k.f32').writeAsBytesSync(data.buffer.asUint8List());
    }
  });
}
