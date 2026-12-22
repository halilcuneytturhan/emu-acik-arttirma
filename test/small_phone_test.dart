// Küçük telefonda (360x640) maç tuşları ekrana sığar, botlar tepki verir.
import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/bot.dart';
import 'package:emu_acik_artirma/game/local_session.dart';
import 'package:emu_acik_artirma/match/landscape.dart';
import 'package:emu_acik_artirma/widgets/snowfall.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final w in [320.0, 360.0, 375.0, 430.0]) {
    testWidgets('kontrol sırası $w genişlikte sığar', (t) async {
      t.view.physicalSize = Size(w, 700);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      const l = Key('sol'), r = Key('sag');
      await t.pumpWidget(MaterialApp(
        home: Builder(
          builder: (c) => Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              height: 212,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
              child: sideRow(c, const SizedBox(key: l, width: 150, height: 150), const SizedBox(key: r, width: 206, height: 186)),
            ),
          ),
        ),
      ));
      expect(t.takeException(), isNull);
      final a = t.getRect(find.byKey(l)), b = t.getRect(find.byKey(r));
      expect(a.left, greaterThanOrEqualTo(13.9));
      expect(b.right, lessThanOrEqualTo(w - 13.9));
      expect(a.right, lessThanOrEqualTo(b.left));
      expect(b.bottom, closeTo(692, 0.1));
    });
  }

  test('kar yalnız yılbaşı döneminde', () {
    expect(isSnowSeason(DateTime(2026, 12, 14)), isFalse);
    expect(isSnowSeason(DateTime(2026, 12, 15)), isTrue);
    expect(isSnowSeason(DateTime(2027, 1, 10)), isTrue);
    expect(isSnowSeason(DateTime(2027, 1, 11)), isFalse);
  });

  testWidgets('bot tepkileri yalnız bottan gelir', (t) async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    Sfx.disabled = true;
    final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
    var seen = 0;
    for (var m = 0; m < 4; m++) {
      final s = LocalSession.start(
        catalog: catalog,
        category: catalog.categories[m],
        players: const [LocalPlayer(name: 'Sen'), LocalPlayer(name: 'Bot', bot: BotLevel.normal)],
        mystery: false,
      );
      s.holdFor(Duration.zero);
      for (var i = 0; i < 400 && !s.finished; i++) {
        if (s.canAct) s.price < 3 && s.price + 1 <= s.maxBid(0) ? await s.bid(s.price + 1) : await s.pass();
        await t.pump(const Duration(seconds: 1));
      }
      expect(s.finished, isTrue);
      expect(s.reactions.every((r) => r.seat == 1), isTrue);
      expect({for (final r in s.reactions) r.id}.length, s.reactions.length);
      seen += s.reactions.length;
      s.dispose();
    }
    expect(seen, greaterThan(0));
  });
}
