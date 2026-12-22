import 'dart:io';

import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final cat = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  MatchTeam team(List<String> ids, [Formation? f]) => MatchTeam(name: 'T', color: Colors.red, formation: f ?? Formation.all.first, items: [for (final i in ids) cat.item(i)!]);
  const best = ['world_best.kylian_mbappe', 'world_best.lamine_yamal', 'world_best.ousmane_dembele', 'world_best.william_saliba', 'world_best.thibaut_courtois'];
  const mid = ['superlig_best.oh_hyeon_gyu', 'superlig_best.dorgeles_nene', 'superlig_best.vaclav_cerny', 'superlig_best.tiago_djalo', 'superlig_best.alexander_nubel'];

  test('oyuncular topun başına yığılmaz, takım arkadaşları açık durur', () {
    for (final f in Formation.all) {
      final m = debugBotMatches(team(best, f), team(mid, f), n: 6);
      expect(m['crowd'], lessThan(0.08), reason: f.id);
      expect(m['mate'], greaterThan(8), reason: f.id);
    }
  });

  test('reyting sonucu etkiler ve maçta gol olur', () {
    final m = debugBotMatches(team(best), team(mid), n: 60);
    expect(m['a']!, greaterThan(m['b']!));
    expect(m['a']! + m['b']!, inInclusiveRange(0.7, 5));
    // Goller uzaktan değil, çoğunlukla ceza sahası çevresinden gelir.
    expect(m['goalDist']!, lessThan(16));
  });
}
