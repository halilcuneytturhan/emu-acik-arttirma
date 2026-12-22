// Penaltı ve maç sonu görüntüleri, duraklat tuşuyla birlikte:
//   flutter test tool/shots/penalti_test.dart  →  tool/shots/out/penalti_*.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/match/match_pause.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cakisma.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({'lang': 'tr'});
    await AppSettings.init();
    Sfx.disabled = true;
    for (final (fam, ws) in [('Inter', [400, 500, 600, 700, 800, 900]), ('Baloo2', [400, 500, 600, 700, 800])]) {
      final l = FontLoader(fam);
      for (final w in ws) {
        l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$fam-$w.ttf').readAsBytesSync())));
      }
      await l.load();
    }
  });
  final cat = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  MatchTeam team(String n, Color c, List<String> ids) => MatchTeam(name: n, color: c, formation: Formation.all.first, items: [for (final i in ids) cat.item(i)!]);
  final a = team('emu', const Color(0xFFE67E30), ['superlig_best.victor_osimhen', 'football_legends.ronaldinho', 'world_best.erling_haaland', 'world_best.virgil_van_dijk', 'superlig_legends.rustu_recber']);
  final b = team('Bot Ece', const Color(0xFF1F4FD8), ['world_best.mohamed_salah', 'superlig_best.lucas_torreira', 'world_best.kevin_de_bruyne', 'football_legends.zinedine_zidane', 'superlig_best.ederson']);

  for (final (label, w, h, notch) in [('dikey', 390.0, 844.0, true), ('kucukdikey', 320.0, 568.0, false), ('yatay', 844.0, 390.0, true), ('kucukyatay', 667.0, 375.0, false)]) {
    testWidgets(label, (t) async {
      t.view
        ..physicalSize = Size(w * 2, h * 2)
        ..devicePixelRatio = 2;
      if (notch) t.view.padding = w > h ? const FakeViewPadding(left: 118, right: 118, bottom: 42) : const FakeViewPadding(top: 118, bottom: 68);
      addTearDown(t.view.reset);
      FootballMatchScreen.debugStartPenalties = true;
      FootballMatchScreen.debugWeather = MatchWeather.clear;
      final key = GlobalKey();
      await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(fontFamily: 'Inter', brightness: Brightness.dark), home: RepaintBoundary(key: key, child: Material(child: PausableMatch(child: FootballMatchScreen(me: a, rival: b))))));
      final c = Cakisma();
      Future<void> shot(String n) => t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File('tool/shots/out/penalti_${label}_$n.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });
      var end = -1, aim = -1;
      for (var i = 0; i < 4000 && (end < 0 || i < end + 40); i++) {
        await t.pump(const Duration(milliseconds: 33));
        if (i % 6 == 0) c.look(t, i);
        if (aim < 0 && find.text('NORMAL').evaluate().isNotEmpty && find.text('PENALTI SENDE').evaluate().isNotEmpty) aim = i;
        if (aim >= 0 && i == aim + 50) await shot('atis');
        if (end < 0 && find.text('MAÇ SONU').evaluate().isNotEmpty) end = i;
      }
      await shot('son');
      c.report(label);
      // ignore: avoid_print
      print('BİTTİ $label atış=$aim son=$end');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
      expect(t.takeException(), isNull);
    });
  }
}
