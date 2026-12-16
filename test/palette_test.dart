import 'package:emu_acik_artirma/app/theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('palet renkleri görünür (alfa eksik yazılmamış)', () {
    for (final p in AppPalette.all) {
      final cs = [
        p.bordo, p.bordoLight, p.bordoDark, p.band, p.bandLight, p.bandDark,
        p.page, p.panel, p.line, p.button, p.grey, p.homeTop, p.homeBottom,
        ...p.tileA, ...p.tileB, ...p.play,
      ];
      for (final c in cs) {
        expect(c.a, greaterThan(0.5), reason: '${p.name} paletinde saydam renk var');
      }
    }
  });
}
