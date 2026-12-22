import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/l10n/en_strings.dart';
import 'package:emu_acik_artirma/widgets/palette_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  test('her paletin kimliği tek, İngilizce adı var ve açık yazı okunur', () {
    expect({for (final p in AppPalette.all) p.id}.length, AppPalette.all.length);
    double ratio(Color a, Color b) {
      final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
      return x > y ? x / y : y / x;
    }

    for (final p in AppPalette.all) {
      expect(enStrings, contains(p.name));
      for (final c in [p.page, p.panel, p.button]) {
        expect(ratio(const Color(0xFFF2F0F7), c), greaterThan(4.5), reason: '${p.name} zemininde yazı okunmuyor');
      }
    }
  });

  test('paletler birbirinden ayırt edilir', () {
    // Zemin, iki düğme ve HEMEN OYNA'nın renk farklarının ortalaması (0..1).
    double far(AppPalette a, AppPalette b) {
      double d(Color x, Color y) => ((x.r - y.r).abs() + (x.g - y.g).abs() + (x.b - y.b).abs()) / 3;
      return (d(a.homeTop, b.homeTop) + d(a.homeBottom, b.homeBottom) + d(a.tileA[1], b.tileA[1]) + d(a.tileB[1], b.tileB[1]) + d(a.play[1], b.play[1])) / 5;
    }

    final pairs = <(double, String)>[
      for (final (i, a) in AppPalette.all.indexed)
        for (final b in AppPalette.all.skip(i + 1)) (far(a, b), '${a.name} - ${b.name}'),
    ]..sort((x, y) => x.$1.compareTo(y.$1));
    if (const bool.fromEnvironment('LOG')) debugPrint(pairs.take(12).join('\n'));
    for (final p in AppPalette.all.skip(15)) {
      final near = pairs.firstWhere((x) => x.$2.contains(p.name));
      expect(near.$1, greaterThan(0.12), reason: near.$2);
    }
  });

  testWidgets('palet seçilince pencere hemen kapanır', (t) async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    final before = appPalette.value;
    addTearDown(() => appPalette.value = before);
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) => TextButton(onPressed: () => showPaletteSheet(c), child: const Text('aç')))));
    await t.tap(find.text('aç'));
    await t.pumpAndSettle();
    final p = AppPalette.all.firstWhere((x) => x.id != before.id);
    await t.tap(find.text(p.name));
    await t.pumpAndSettle();
    expect(find.byType(PaletteDots), findsNothing);
    expect(appPalette.value.id, p.id);
  });
}
