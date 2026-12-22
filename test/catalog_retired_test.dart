import 'dart:io';

import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/l10n/lang.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());

  test('kaldırılan çift kayıtlar dağıtılmaz ama eski odalar için bulunur', () {
    for (final id in ['strongest_animals.ayi_baligi_mors', 'volleyball_stars.sergio_dutra_serginho']) {
      expect(catalog.item(id), isNotNull);
      expect(catalog.category(id.split('.').first)!.items.any((i) => i.id == id), isFalse);
    }
  });

  test('kuş adları düzeltildi, kimlikleri aynı kaldı', () {
    const names = {
      'fastest_animals.alaca_dogan': 'Gezgin doğan',
      'sky_rulers.alaca_dogan': 'Gezgin doğan',
      'fastest_animals.kara_surmeli_ebabil': 'Ebabil',
      'sky_rulers.kara_surmeli': 'Ebabil',
      'sky_rulers.balaban_kizil_sahin': 'Balaban',
      'sky_rulers.bayagi_sahin_kerkenez': 'Kerkenez',
      'sky_rulers.dogu_baykusu_kar_baykusu': 'Kar baykuşu',
    };
    names.forEach((id, n) => expect(catalog.item(id)!.trName, n));
  });

  test('sayılı maç afişleri İngilizceye çevrilir', () {
    appLang.value = 'en';
    addTearDown(() => appLang.value = 'tr');
    expect(Lb('RAUNT 2'), 'ROUND 2');
    expect(Lb('TUR 2/3'), 'LAP 2/3');
    expect(Lb("Kendi kalesine 23'"), "Own goal 23'");
    expect(Lb("Victor Osimhen 23'"), "Victor Osimhen 23'");
  });
}
