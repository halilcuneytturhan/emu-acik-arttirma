import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/local_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    Sfx.disabled = true;
  });

  LocalSession start() => LocalSession.start(
    catalog: catalog,
    category: catalog.categories.firstWhere((c) => c.arena != 'pitch'),
    players: [
      LocalPlayer(name: 'A'),
      LocalPlayer(name: 'B'),
    ],
    mystery: false,
  );

  test('çıkan seçenekler sonraki oyunda tekrar gelmez, havuz bitince sıfırlanır', () {
    final cat = catalog.categories.firstWhere((c) => c.arena != 'pitch');
    final a = start();
    final first = a.lots.toSet();
    a.dispose();
    final b = start();
    expect(b.lots.toSet().intersection(first), isEmpty);
    b.dispose();
    // Havuz yetmeyince tüm kategori yeniden kullanılır (hata vermez).
    for (var i = 0; i < 4; i++) {
      final s = start();
      expect(s.lots.length, 10);
      s.dispose();
    }
    expect(cat.items.length, greaterThanOrEqualTo(20));
  });
}
