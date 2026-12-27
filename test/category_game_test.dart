// Her kategori kendi güncel oyununu açar; hiçbiri eski kart düellosuna ya da
// yanlış oyuna düşmez.
import 'dart:io';

import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/athletics_match.dart';
import 'package:emu_acik_artirma/match/basketball_match.dart';
import 'package:emu_acik_artirma/match/beast_match.dart';
import 'package:emu_acik_artirma/match/club_rosters.dart';
import 'package:emu_acik_artirma/match/combat_match.dart';
import 'package:emu_acik_artirma/match/emu_match.dart';
import 'package:emu_acik_artirma/match/motor_match.dart';
import 'package:emu_acik_artirma/match/quiz_match.dart';
import 'package:emu_acik_artirma/match/swimming_match.dart';
import 'package:emu_acik_artirma/match/tennis_match.dart';
import 'package:emu_acik_artirma/screens/result_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final cat = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  test('her kategorinin oyunu var', () {
    for (final c in cat.categories) {
      final has = isPositional(c) || sportCategoryGame[c.id] != null || c.id == 'olympic_sports' || isClubCategory(c) || isBasketballCategory(c) || isTennisCategory(c) || isMotorCategory(c) || isCombatCategory(c) || isAthleticsCategory(c) || isSwimmingCategory(c) || isQuizCategory(c) || isEmuCategory(c) || isBeastCategory(c) || isHeroCategory(c);
      expect(has, isTrue, reason: c.id);
    }
  });
  test('güç, büyü, eşya ve masal kategorileri bilgi yarışına değil dövüşe gider', () {
    final l = cat.categories.where(isPowerCategory).toList();
    expect(l.length, 7);
    for (final c in l) {
      expect(isQuizCategory(c), isFalse, reason: c.id);
    }
  });
}
