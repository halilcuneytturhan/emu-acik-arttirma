import 'package:emu_acik_artirma/core/ads.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('maç sonu reklamı en az 5 elmas verir, ödül yoksa vermez', () {
    expect(AdConfig.doubleBonus(0), 0);
    expect(AdConfig.doubleBonus(1), 5);
    expect(AdConfig.doubleBonus(3), 5);
    expect(AdConfig.doubleBonus(5), 5);
    expect(AdConfig.doubleBonus(8), 8);
  });
}
