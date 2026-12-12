import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:emu_acik_artirma/game/bot.dart';
import 'package:emu_acik_artirma/game/local_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  test('her kategori her oyuncu sayısı ve modda başlar', () async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    final bad = <String>[];
    for (final c in catalog.categories) {
      for (final n in [2, 3, 4]) {
        for (final m in [false, true]) {
          for (final l in [false, true]) {
            for (var r = 0; r < 15; r++) {
              try {
                LocalSession.start(
                  catalog: catalog,
                  category: c,
                  players: [for (var i = 0; i < n; i++) LocalPlayer(name: 'P$i', bot: i == 0 ? null : BotLevel.normal)],
                  mystery: m,
                  list: l,
                ).dispose();
              } catch (e) {
                bad.add('${c.id} n=$n mystery=$m list=$l: $e');
                break;
              }
            }
          }
        }
      }
    }
    expect(bad, isEmpty, reason: bad.take(40).join('\n'));
  });
}
