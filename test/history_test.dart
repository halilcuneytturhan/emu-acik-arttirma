import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/core/history.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

MatchRecord rec(String cat, String me) => MatchRecord(
      at: DateTime(2026, 12, 7),
      categoryId: cat,
      categoryTitle: cat.toUpperCase(),
      kind: 'bots',
      players: 3,
      winners: const ['Sen'],
      myResult: me,
      myScore: 7.5,
    );

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
  });

  test('kayıtlar en yeni başta saklanır ve geri okunur', () async {
    await MatchHistory.add(rec('a', 'loss'));
    await MatchHistory.add(rec('b', 'win'));
    final all = MatchHistory.all();
    expect(all.map((r) => r.categoryId), ['b', 'a']);
    expect(all.first.won, isTrue);
    expect(all.first.myScore, 7.5);
  });

  test('kategori özeti ve galibiyet serisi', () async {
    for (final r in [rec('a', 'loss'), rec('a', 'win'), rec('b', 'none'), rec('a', 'win')]) {
      await MatchHistory.add(r);
    }
    final list = MatchHistory.all();
    final cats = MatchHistory.byCategory(list);
    expect(cats.first.id, 'a');
    expect(cats.first.played, 3);
    expect(cats.first.wins, 2);
    // En yeni: a-win, b-none (sayılmaz), a-win, a-loss → seri 2.
    expect(MatchHistory.currentStreak(list), 2);
  });

  test('en fazla 200 kayıt tutulur', () async {
    for (var i = 0; i < 205; i++) {
      await MatchHistory.add(rec('c$i', 'win'));
    }
    expect(MatchHistory.all().length, MatchHistory.limit);
    expect(MatchHistory.all().first.categoryId, 'c204');
  });
}
