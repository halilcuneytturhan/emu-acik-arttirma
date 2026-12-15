import 'package:emu_acik_artirma/game/evaluator.dart';
import 'package:flutter_test/flutter_test.dart';

TeamScore t(int team, double total) => TeamScore(team: team, criteria: const {}, total: total, strength: '', weakness: '');

void main() {
  test('kazanma payları toplamı 100, yüksek puan büyük pay alır', () {
    for (final teams in [
      [t(0, 71.5), t(1, 67.2)],
      [t(0, 50), t(1, 50)],
      [t(0, 80), t(1, 60), t(2, 55)],
      [t(0, 33.3), t(1, 33.3), t(2, 33.3), t(3, 10)],
    ]) {
      final s = winShares(teams);
      expect(s.values.reduce((a, b) => a + b), 100);
    }
    final s = winShares([t(0, 71.5), t(1, 67.2)]);
    expect(s[0]! > s[1]!, isTrue);
    expect(winShares([t(0, 50), t(1, 50)]), {0: 50, 1: 50});
  });
}
