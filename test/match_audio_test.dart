import 'dart:io';

import 'package:emu_acik_artirma/match/match_audio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Tribün tepkileri üst üste binmez, diğer sesler beklemez', () {
    final a = MatchAudio();
    final t = DateTime(2026);
    expect(a.takeCrowd('ooh', t), isTrue);
    expect(a.takeCrowd('ooh', t.add(const Duration(milliseconds: 400))), isFalse);
    expect(a.takeCrowd('kick', t.add(const Duration(milliseconds: 500))), isTrue);
    // Gol bekletilmez; gol çalarken diğer tepkiler susar.
    expect(a.takeCrowd('goal', t.add(const Duration(milliseconds: 600))), isTrue);
    expect(a.takeCrowd('applause', t.add(const Duration(milliseconds: 1000))), isFalse);
    expect(a.takeCrowd('ooh', t.add(const Duration(milliseconds: 4300))), isTrue);
  });

  test('Geri sayım ve tribün dosyaları yerinde', () {
    for (final n in ['count_3', 'count_2', 'count_1', 'go', 'intro', 'crowd_loop', 'crowd_goal', 'crowd_ooh', 'crowd_groan', 'applause']) {
      expect(File('assets/sfx/$n.wav').existsSync(), isTrue, reason: n);
    }
  });
}
