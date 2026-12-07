// Ekran görüntüsü aracı (normal test paketinde çalışmaz):
//   flutter test tool/shots/shot_test.dart --update-goldens --dart-define=CAT=fastest_animals
import 'dart:convert';
import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/local_session.dart';
import 'package:emu_acik_artirma/screens/auction_screen.dart';
import 'package:emu_acik_artirma/streamer/overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _cat = String.fromEnvironment('CAT', defaultValue: 'fastest_animals');
const _players = int.fromEnvironment('N', defaultValue: 4);
const _picks = int.fromEnvironment('PICKS', defaultValue: 3);

Future<void> _fonts() async {
  final l = FontLoader('Inter');
  for (final w in [400, 500, 600, 700, 800, 900]) {
    final f = File('assets/fonts/Inter-$w.ttf');
    if (f.existsSync()) l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  }
  await l.load();
}

const _streamer = bool.fromEnvironment('STREAMER');
final _nav = GlobalKey<NavigatorState>();

void main() {
  testWidgets('shot $_cat', (t) async {
    await t.runAsync(_fonts);
    SharedPreferences.setMockInitialValues({if (_streamer) 'streamer_on': true});
    await AppSettings.init();
    Sfx.disabled = true;
    final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
    final cat = catalog.category(_cat)!;
    final s0 = LocalSession.start(
      catalog: catalog,
      category: cat,
      players: [for (var i = 0; i < _players; i++) LocalPlayer(name: 'Oyuncu ${i + 1}')],
      mystery: false,
    );
    // Kayıttaki duruma hazır seçimler eklenir.
    final prefs = AppSettings.instance.prefs;
    final key = prefs.getKeys().firstWhere((k) => k.startsWith('local_match'));
    final j = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
    final st = j['state'] as Map<String, dynamic>;
    final lots = (st['lots'] as List).cast<String>();
    var k = 0;
    for (final p in st['players'] as List) {
      final picks = [for (var n = 0; n < _picks; n++) lots[(k++ * 3) % lots.length]];
      p['picks'] = picks;
      p['prices'] = [for (final _ in picks) 3];
      p['budget'] = 11;
    }
    await prefs.setString(key, jsonEncode(j));
    final s = LocalSession.restore(catalog)!;
    t.view.physicalSize = const Size(390 * 2, 844 * 2);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      navigatorKey: _nav,
      builder: _streamer ? (c, ch) => StreamerOverlay(navigatorKey: _nav, child: ch!) : null,
      theme: buildTheme().copyWith(textTheme: buildTheme().textTheme.apply(fontFamily: 'Inter')),
      home: AuctionScreen(session: s, isLocal: true),
    ));
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await t.pump(const Duration(milliseconds: 3600));
    await t.pump(const Duration(seconds: 3));
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    if (s.needsHandoff) s.confirmHandoff();
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile(_streamer ? 'out/${_cat}_yayinci.png' : 'out/$_cat.png'));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
    s0.dispose();
  });
}
