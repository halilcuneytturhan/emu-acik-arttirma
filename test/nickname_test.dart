import 'package:emu_acik_artirma/core/nickname.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Normal takma adlar kabul edilir', () {
    for (final n in ['Halil', 'Kral34', 'Çağrı', 'Ayşe Nur', 'Emu_Usta', 'Sıkıcı', 'Gotham']) {
      expect(nicknameProblem(n), isNull, reason: n);
    }
  });

  test('Boş ve uygunsuz takma adlar reddedilir', () {
    for (final n in [
      '',
      '   ',
      'amk',
      'Orospu',
      'F*ck you'.replaceAll('*', 'u'),
      'xFUCKx',
      'p0rn0',
      'Ş3REFSİZ',
      'aq kral',
    ]) {
      expect(nicknameProblem(n), isNotNull, reason: n);
    }
  });
}
