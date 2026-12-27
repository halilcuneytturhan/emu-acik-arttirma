// App Store ekran görüntüleri (ham ekranlar, 1290x2796):
//   flutter test tool/shots/store_test.dart --update-goldens
// Sonra: python3 tool/make_store_shots.py  → docs/magaza/appstore_*.png
import 'dart:convert';
import 'dart:io';

import 'package:emu_acik_artirma/app/app.dart';
import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/bot.dart';
import 'package:emu_acik_artirma/game/local_session.dart';
import 'package:emu_acik_artirma/match/combat_match.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/modes/common_player.dart';
import 'package:emu_acik_artirma/modes/common_player_screen.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/screens/auction_screen.dart';
import 'package:emu_acik_artirma/screens/categories_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  final l = FontLoader('Inter');
  for (final w in [400, 500, 600, 700, 800, 900]) {
    final f = File('assets/fonts/Inter-$w.ttf');
    if (f.existsSync()) l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  }
  await l.load();
  // Oyunun yazı tipi (yüklenmezse yazılar kutu görünür).
  final game = FontLoader('Baloo2');
  for (final w in [400, 500, 600, 700, 800]) {
    final f = File('assets/fonts/Baloo2-$w.ttf');
    if (f.existsSync()) game.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  }
  await game.load();
  // Material simgeleri (testte varsayılan olarak yüklenmez).
  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())))).load();
  }
}

const _tours = {'tour_listMystery': true, 'tour_list': true, 'tour_mystery': true, 'tour_normal': true};

Future<Catalog> _setup(WidgetTester t, Map<String, Object> prefs) async {
  await t.runAsync(_fonts);
  SharedPreferences.setMockInitialValues({..._tours, ...prefs});
  await AppSettings.init();
  Sfx.disabled = true;
  t.view.physicalSize = const Size(430 * 3, 932 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  return Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
}

Future<void> _images(WidgetTester t) => t.runAsync(() async {
  for (final e in find.byType(Image).evaluate()) {
    await precacheImage((e.widget as Image).image, e);
  }
});

/// Oyunun kendi teması (yazı tipiyle birlikte).
ThemeData get _theme => buildTheme();

/// Botlara karşı maç; oyunculara hazır seçimler verilir.
Future<void> _match(WidgetTester t, String name, {required String cat, required bool mystery, required Map<String, Object> prefs, int picks = 2}) async {
  final catalog = await _setup(t, prefs);
  final s0 = LocalSession.start(
    catalog: catalog,
    category: catalog.category(cat)!,
    players: const [
      LocalPlayer(name: 'Sen'),
      LocalPlayer(name: 'Ayşe', bot: BotLevel.normal),
      LocalPlayer(name: 'Mert', bot: BotLevel.normal),
    ].sublist(0, prefs['two'] == true ? 2 : 3),
    mystery: mystery,
    list: prefs['list_style'] == true,
  );
  final p = AppSettings.instance.prefs;
  final key = p.getKeys().firstWhere((k) => k.startsWith('local_match'));
  final j = jsonDecode(p.getString(key)!) as Map<String, dynamic>;
  final st = j['state'] as Map<String, dynamic>;
  final lots = (st['lots'] as List).cast<String>();
  final reserve = (st['reserve'] as List).cast<String>();
  var k = 0;
  final prices = [5, 3, 4, 2, 6, 3];
  for (final pl in st['players'] as List) {
    final ids = [for (var n = 0; n < picks; n++) reserve[k++]];
    pl['picks'] = ids;
    pl['prices'] = [for (var n = 0; n < picks; n++) prices[(k + n) % prices.length]];
    pl['budget'] = 20 - (pl['prices'] as List).cast<int>().fold(0, (a, b) => a + b);
  }
  st['reserve'] = reserve.sublist(k);
  st['lots'] = lots;
  await p.setString(key, jsonEncode(j));
  final s = LocalSession.restore(catalog)!;
  await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: _theme, home: AuctionScreen(session: s, isLocal: true)));
  await _images(t);
  for (var i = 0; i < 25; i++) {
    await t.pump(const Duration(milliseconds: 300));
    if (s.needsHandoff) s.confirmHandoff();
  }
  await _images(t);
  await t.pump(const Duration(milliseconds: 100));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/store_raw_$name.png'));
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 10));
  s0.dispose();
}

void main() {
  testWidgets('home', (t) async {
    final catalog = await _setup(t, {});
    await t.pumpWidget(EmuApp(skipIntro: true, catalog: catalog));
    await t.pump(const Duration(seconds: 1));
    await _images(t);
    await t.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/store_raw_1_home.png'));
  });
  testWidgets('auction', (t) => _match(t, '2_auction', cat: 'fastest_animals', mystery: false, prefs: {}));
  testWidgets('mystery', (t) => _match(t, '3_mystery', cat: 'fastest_animals', mystery: true, prefs: {'list_style': true, 'two': true}));
  testWidgets('table', (t) => _match(t, '4_table', cat: 'fastest_animals', mystery: false, prefs: {'list_style': true, 'table_style': true, 'two': true}, picks: 3));
  testWidgets('categories', (t) async {
    final catalog = await _setup(t, {});
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: _theme, home: CategoriesScreen(catalog: catalog)));
    await t.pump(const Duration(milliseconds: 300));
    await _images(t);
    await t.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/store_raw_5_categories.png'));
  });
  testWidgets('modes', (t) async {
    final catalog = await _setup(t, {});
    await t.pumpWidget(EmuApp(skipIntro: true, catalog: catalog));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('DEĞİŞTİR').first);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/store_raw_6_modes.png'));
  });
  // Ortak Oyuncu: kulüp adı görünmesin diye branşlarla çekilir.
  testWidgets('common', (t) async {
    await _setup(t, {});
    final sport = CommonData.parse(File(CommonData.asset).readAsStringSync()).sports['athletics']!;
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: _theme, home: CommonPlayerScreen(sport: sport, seed: 3, intro: false)));
    await t.tap(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('team')).first);
    for (var i = 0; i < 160 && find.text('BAS!').evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('BAS!'), findsOneWidget);
    await _images(t);
    await t.pump(const Duration(milliseconds: 50));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/store_raw_9_common.png'));
    await t.pumpWidget(const SizedBox());
  });
  // Açık artırmadan sonra kurulan kadroların maçı.
  Future<void> play(WidgetTester t, String name, Widget Function(Catalog) screen, int frames, {String? until}) async {
    final catalog = await _setup(t, {});
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: _theme, home: screen(catalog)));
    await _images(t);
    // Maç rastgele akar: istenen an, ekrandaki yazısı çıkana kadar beklenir.
    if (until != null) {
      for (var i = 0; i < 3000 && find.text(until).evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 33));
      }
      expect(find.text(until), findsOneWidget);
    }
    for (var i = 0; i < frames; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    await _images(t);
    await t.pump(const Duration(milliseconds: 33));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/store_raw_$name.png'));
    // Maç bitsin (zamanlayıcı kalmasın).
    for (var i = 0; i < 3000; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
  }

  MatchTeam team(Catalog c, String cat, String name, Color color, int from) {
    final items = c.category(cat)!.items;
    return MatchTeam(name: name, color: color, formation: Formation.all.first, items: [for (var i = 0; i < 5; i++) items[from + i]], arena: cat != 'superlig_best');
  }

  // Gerçek futbolcu yerine hayali isimler (mağaza görselinde gerçek kişi olmasın).
  MatchTeam fake(String name, Color color, List<(String, String, int, int)> ps) => MatchTeam(
    name: name, color: color, formation: Formation.all.first, arena: false,
    items: [for (final (n, r, a, d) in ps) Item(id: 'x.$n', categoryId: 'x', name: n, description: '', hint: '', role: r, tags: [r], scores: {'quality': 8, 'attack': a, 'defense': d, 'form': 8})],
  );

  Widget pitch([PitchStyle style = PitchStyle.grass]) => FootballMatchScreen(
    pitch: style,
    me: fake('Sen', const Color(0xFFE6B53A), [('Kaan Demir', 'GK', 2, 9), ('Emre Aksoy', 'CB', 4, 9), ('Burak Tunç', 'CM', 8, 6), ('Mert Yalın', 'FW', 9, 3), ('Arda Kılıç', 'FW', 10, 3)]),
    rival: fake('Ayşe', const Color(0xFFD8434F), [('Deniz Ak', 'GK', 2, 9), ('Can Erol', 'CB', 4, 9), ('Ozan Sarı', 'CM', 8, 6), ('Efe Duman', 'FW', 9, 4), ('Umut Kaya', 'FW', 9, 3)]),
  );
  testWidgets('football', (t) => play(t, '7_football', (c) => pitch(), 400));
  testWidgets('water', (t) => play(t, '10_water', (c) => pitch(PitchStyle.water), 25, until: 'TEKRAR'));
  testWidgets('penalty', (t) async {
    FootballMatchScreen.debugStartPenalties = true;
    FootballMatchScreen.debugWeather = MatchWeather.clear;
    addTearDown(() {
      FootballMatchScreen.debugStartPenalties = false;
      FootballMatchScreen.debugWeather = null;
    });
    await play(t, '11_penalty', (c) => pitch(), 45, until: 'KALECİ SENSİN');
  });
  testWidgets('combat', (t) => play(t, '8_combat', (c) => CombatMatchScreen(
    me: team(c, 'strongest_animals', 'Sen', const Color(0xFFE6B53A), 0),
    rival: team(c, 'strongest_animals', 'Ayşe', const Color(0xFFD8434F), 5),
  ), 720));
}
