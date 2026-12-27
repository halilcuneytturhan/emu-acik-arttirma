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

  test('baraj topu kesince oyun donmaz', () {
    // Donma ender görülür: kalabalık oranı birkaç maçta birden sınanır.
    for (var i = 0; i < 12; i++) {
      expect(debugBotMatches(team(best, Formation.all[2]), team(mid, Formation.all[2]), n: 6)['crowd'], lessThan(0.08));
    }
  });

  test('reyting sonucu etkiler ve maçta gol olur', () {
    final m = debugBotMatches(team(best), team(mid), n: 60);
    expect(m['a']!, greaterThan(m['b']!));
    expect(m['a']! + m['b']!, inInclusiveRange(0.7, 5));
    // Goller uzaktan değil, çoğunlukla ceza sahası çevresinden gelir.
    expect(m['goalDist']!, lessThan(16));
  });

  test('serbest vuruşta kimse topun dibine giremez, baraj kurulur', () {
    final (near, wall, between) = debugFreeKick(team(best), team(mid));
    expect(near, greaterThan(6.5));
    expect(wall, greaterThanOrEqualTo(2));
    expect(between, isTrue);
  });

  test('serbest vuruşta plase, sert ve aşırtma ayrı ayrı işe yarar', () {
    (double, double) go(FreeKind k, Offset aim, [double power = 0.55]) {
      final r = debugFreeShots(team(best), team(mid), k, aim, power: power);
      // ignore: avoid_print
      print('$k $aim $power gol ${r.$1.toStringAsFixed(2)} baraj ${r.$2.toStringAsFixed(2)}');
      return r;
    }

    const corner = Offset(0.75, 0.7), near = Offset(-0.75, 0.7), middle = Offset(0, 0.3);
    final curl = go(FreeKind.curl, corner), chip = go(FreeKind.chip, corner), power = go(FreeKind.power, corner);
    for (final a in [near, middle, const Offset(-0.75, 0.15)]) {
      for (final k in FreeKind.values) {
        go(k, a);
      }
    }
    final wild = go(FreeKind.curl, corner, 1);
    expect(go(FreeKind.power, middle).$1, lessThan(curl.$1));
    for (final r in [curl, chip, power]) {
      expect(r.$1, inInclusiveRange(0.1, 0.78));
    }
    expect(wild.$1, lessThan(curl.$1));
  });
}
