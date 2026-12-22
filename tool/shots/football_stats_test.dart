// Futbol dengesini ölçer: flutter test tool/shots/football_stats_test.dart
import 'dart:io';

import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('denge', () {
    final cat = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
    MatchTeam t(String n, List<String> ids) => MatchTeam(name: n, color: Colors.red, formation: Formation.all.first, items: [for (final i in ids) cat.item(i)!]);
    final strong = t('G', ['superlig_best.victor_osimhen', 'superlig_best.rafael_leao', 'superlig_best.mason_greenwood', 'superlig_best.milan_skriniar', 'superlig_best.ederson']);
    final equal = t('E', ['superlig_best.dusan_vlahovic', 'superlig_best.kerem_akturkoglu', 'superlig_best.leandro_trossard', 'superlig_best.davinson_sanchez', 'superlig_best.ugurcan_cakir']);
    final weak = t('Z', ['superlig_best.oh_hyeon_gyu', 'superlig_best.dorgeles_nene', 'superlig_best.vaclav_cerny', 'superlig_best.tiago_djalo', 'superlig_best.alexander_nubel']);
    String f(Map<String, double> m) => m.entries.map((e) => '${e.key} ${e.value.toStringAsFixed(2)}').join('  ');
    // ignore_for_file: avoid_print
    print('denk   ${f(debugBotMatches(strong, equal, n: 60))}');
    print('güçlü  ${f(debugBotMatches(strong, weak, n: 60))}');
    print('uzaktan ${debugHumanStyle(strong, equal, far: true, n: 40)}');
    print('kurarak ${debugHumanStyle(strong, equal, far: false, n: 40)}');
    print('şut: ${[6.0, 8.0, 12.0, 16.0, 20.0, 26.0, 32.0].map((d) => '$d=${debugShotGoalRate(strong, equal, d, n: 1500).toStringAsFixed(2)}').join('  ')}');
  });
}
