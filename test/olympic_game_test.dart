import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/screens/result_screen.dart';
import 'package:flutter_test/flutter_test.dart';

Item _c(String n, int v) => Item(id: n, categoryId: 'olympic_sports', name: n, description: '', hint: '', scores: {'a': v});

void main() {
  test('Olimpik kartlar dalına göre oyuna gider, oyunu olmayan düelloda kalır', () {
    expect(olympicGame([_c('Curling', 9), _c('Yüzme', 7)]), 'swimming');
    expect(olympicGame([_c('Okçuluk', 9)]), 'archery');
    expect(olympicGame([_c('Bisiklet', 9)]), 'cycling');
    expect(olympicGame([_c('Kürek', 9)]), 'rowing');
    expect(olympicGame([_c('Atletizm 100 metre', 8), _c('Boks', 9)]), 'combat');
    expect(olympicGame([_c('Masa tenisi', 5)]), 'tennis');
    expect(olympicGame([_c('Basketbol', 5), _c('Curling', 9)]), 'basket');
    expect(olympicGame([_c('Atletizm 100 metre', 9)]), 'athletics');
    expect(olympicGame([_c('Curling', 9), _c('Halter', 8)]), isNull);
    expect(olympicGame([_c('Voleybol', 9)]), 'volley');
    expect(olympicGame([_c('Kayak (alp disiplini)', 9)]), 'ski');
    expect(olympicGame([_c('Buz pateni', 9)]), 'skating');
    expect(olympicGame([_c('Curling', 9), _c('Eskrim', 8)]), 'combat');
  });
}
