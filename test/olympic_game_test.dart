import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/match/action_match.dart';
import 'package:emu_acik_artirma/screens/result_screen.dart';
import 'package:flutter_test/flutter_test.dart';

Item _c(String n, int v) => Item(id: n, categoryId: 'olympic_sports', name: n, description: '', hint: '', scores: {'a': v});

void main() {
  test('Olimpik kartlar dalına göre oyuna gider, her dalın kendi oyunu var', () {
    expect(olympicGame([_c('Yüzme', 9), _c('Curling', 7)]), 'swimming');
    expect(olympicGame([_c('Okçuluk', 9)]), 'archery');
    expect(olympicGame([_c('Bisiklet', 9)]), 'cycling');
    expect(olympicGame([_c('Kürek', 9)]), 'rowing');
    expect(olympicGame([_c('Atletizm 100 metre', 8), _c('Boks', 9)]), 'combat');
    expect(olympicGame([_c('Masa tenisi', 5)]), 'pingpong');
    expect(olympicGame([_c('Tenis', 5)]), 'tennis');
    expect(olympicGame([_c('Kano ve kayak', 5)]), 'rowing');
    for (final (n, g) in [
      ('Sörf', 'surf'), ('Kaykay', 'skate'), ('Binicilik', 'horse'), ('Yelken', 'sail'), ('Modern pentatlon', 'pentathlon'), //
      ('Spor tırmanış', 'climb'), ('Triatlon', 'triathlon'), ('Snowboard', 'snowboard'), ('Kayak atlama', 'skijump'),
    ]) {
      expect(olympicGame([_c(n, 5)]), g);
      expect(ActSport.of(g), isNotNull);
    }
    expect(olympicGame([_c('Basketbol', 9), _c('Curling', 5)]), 'basket');
    expect(olympicGame([_c('Atletizm 100 metre', 9)]), 'athletics');
    expect(olympicGame([_c('Voleybol', 9)]), 'volley');
    expect(olympicGame([_c('Kayak (alp disiplini)', 9)]), 'ski');
    expect(olympicGame([_c('Buz pateni', 9)]), 'skating');
    expect(olympicGame([_c('Curling', 9)]), 'curling');
    expect(olympicGame([_c('Halter', 9)]), 'weights');
    expect(olympicGame([_c('Jimnastik', 9)]), 'gym');
    expect(olympicGame([_c('Buz hokeyi', 9)]), 'hockey');
    expect(olympicGame([_c('Hentbol', 9)]), 'handball');
    expect(olympicGame([_c('Su topu', 9)]), 'waterpolo');
    expect(olympicGame([_c('Futbol', 9)]), 'football');
    expect(olympicGame([_c('Eskrim', 8)]), 'combat');
    expect(olympicGame([_c('Bilinmeyen dal', 8)]), isNull);
  });
  test('Gol kralları, kaleciler ve teknik direktörler futbol maçında oynanır', () {
    for (final id in ['top_scorers', 'goalkeepers', 'coaches']) {
      expect(sportCategoryGame[id], 'football');
    }
  });
}
