import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/basketball_match.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/match/motor_match.dart';
import 'package:emu_acik_artirma/widgets/joy_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'motor_match_test.dart' show team;

void main() {
  final a = team('A', 7, Colors.red), b = team('B', 7, Colors.blue);

  test('Koşu: titreyen parmak oyuncuyu titretmez, tam itiş hemen tepki verir', () {
    var v = Offset.zero, most = 0.0;
    for (var i = 0; i < 12; i++) {
      v = JoySettings.ease(v, const Offset(0, -1), 1 / 120);
    }
    expect(v.distance, greaterThan(0.8)); // 0,1 sn
    for (var i = 0; i < 120; i++) {
      v = JoySettings.ease(v, Offset(i % 6 < 3 ? 0.4 : -0.4, -0.9), 1 / 120);
      if (i > 60) most = v.dx.abs() > most ? v.dx.abs() : most;
    }
    expect(most, lessThan(0.15));
  });

  test('Futbol: tam geriye dönen oyuncunun yüzü de döner', () {
    final (face, back) = debugAboutFace(a, b);
    expect(face, greaterThan(0.95));
    expect(back, greaterThan(0.5));
  });

  test('Çevrimiçi basketbol: misafirin kontrolü oyuncudan oyuncuya zıplamaz', () {
    expect(debugGuestSwitches(a, b), lessThanOrEqualTo(4));
  });

  test('Çevrimiçi yarış: misafirin ekranında araçlar atlamaz', () {
    final now = debugGuestJump(a, b), before = debugGuestJump(a, b, glide: false);
    if (const bool.fromEnvironment('LOG')) debugPrint('sıçrama $now, eskiden $before');
    expect(now, lessThan(before / 2));
  });

  test('Futbol santrası: rakip yuvarlağın dışında, kimse iç içe değil', () {
    for (final f in Formation.all) {
      MatchTeam t(MatchTeam x) => MatchTeam(name: x.name, color: x.color, formation: f, items: x.items);
      for (final side in [0, 1]) {
        final (near, inside) = debugKickoff(t(a), t(b), side);
        expect(near, greaterThan(4), reason: '${f.name} $side');
        expect(inside, 0, reason: '${f.name} $side');
      }
    }
  });
}
