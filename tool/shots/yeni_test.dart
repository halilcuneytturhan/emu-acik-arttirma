// Yeni özelliklerin önizlemesi:
//   flutter test tool/shots/yeni_test.dart --update-goldens  → tool/shots/out/yeni_*.png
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
import 'package:emu_acik_artirma/screens/result_screen.dart';
import 'package:emu_acik_artirma/screens/auction_screen.dart';
import 'package:emu_acik_artirma/widgets/auction_widgets.dart';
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
  // Material simgeleri (testte varsayılan olarak yüklenmez).
  final baloo = FontLoader('Baloo2');
  for (final w in [400, 500, 600, 700, 800]) {
    final f = File('assets/fonts/Baloo2-$w.ttf');
    if (f.existsSync()) baloo.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  }
  await baloo.load();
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
  t.view.physicalSize = Platform.environment["KUCUK"] == null ? const Size(860, 1864) : const Size(640, 1136);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  return Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
}

Future<void> _images(WidgetTester t) => t.runAsync(() async {
  for (final e in find.byType(Image).evaluate()) {
    await precacheImage((e.widget as Image).image, e);
  }
});

ThemeData get _theme => buildTheme().copyWith(textTheme: buildTheme().textTheme.apply(fontFamily: 'Baloo2'));


/// İki kişilik maç; [picks] seçim verilir. [act] ekran görüntüsünden önce çalışır.
Future<LocalSession> _session(WidgetTester t, Catalog catalog, String cat, {required bool list, int picks = 2, bool finish = false}) async {
  LocalSession.start(
    catalog: catalog,
    category: catalog.category(cat)!,
    players: const [LocalPlayer(name: 'Sen'), LocalPlayer(name: 'Bot Kerem', bot: BotLevel.normal)],
    mystery: false,
    list: list,
  );
  final p = AppSettings.instance.prefs;
  final key = p.getKeys().firstWhere((k) => k.startsWith('local_match'));
  final j = jsonDecode(p.getString(key)!) as Map<String, dynamic>;
  final st = j['state'] as Map<String, dynamic>;
  final reserve = [...(st['lots'] as List).cast<String>(), ...(st['reserve'] as List).cast<String>()];
  var k = 0;
  final prices = [5, 3, 4, 2, 6, 3];
  for (final pl in st['players'] as List) {
    final ids = [for (var n = 0; n < picks; n++) reserve[k++]];
    pl['picks'] = ids;
    pl['prices'] = [for (var n = 0; n < picks; n++) prices[(k + n) % prices.length]];
    pl['budget'] = 20 - (pl['prices'] as List).cast<int>().fold(0, (a, b) => a + b);
  }
  if (finish) {
    st['lotIndex'] = st['totalLots'] ?? (st['lots'] as List).length;
    st['turn'] = null;
    st['currentItemId'] = null;
  }
  await p.setString(key, jsonEncode(j));
  return LocalSession.restore(catalog)!;
}

Future<void> _auction(WidgetTester t, String name, Map<String, Object> prefs, {Future<void> Function()? act}) async {
  final catalog = await _setup(t, prefs);
  final s = await _session(t, catalog, 'superlig_best', list: prefs['list_style'] == true);
  await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: _theme, home: AuctionScreen(session: s, isLocal: true)));
  await _images(t);
  for (var i = 0; i < 25; i++) {
    await t.pump(const Duration(milliseconds: 300));
    if (s.needsHandoff) s.confirmHandoff();
  }
  if (act != null) await act();
  await _images(t);
  await t.pump(const Duration(milliseconds: 400));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/yeni_$name.png'));
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 10));
}

void main() {
  testWidgets('modlar', (t) async {
    final catalog = await _setup(t, {});
    await t.pumpWidget(EmuApp(skipIntro: true, catalog: catalog));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('DEĞİŞTİR').first);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/yeni_1_modlar.png'));
  });
  testWidgets('ana sayfa', (t) async {
    final catalog = await _setup(t, {});
    await t.pumpWidget(EmuApp(skipIntro: true, catalog: catalog));
    await t.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/yeni_0_ana_sayfa.png'));
  });
  for (final online in [false, true]) {
    testWidgets('hemen oyna $online', (t) async {
      final catalog = await _setup(t, {});
      await t.pumpWidget(EmuApp(skipIntro: true, catalog: catalog));
      await t.pump(const Duration(seconds: 1));
      await t.ensureVisible(find.text('HEMEN OYNA').first);
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.text('HEMEN OYNA').first);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      if (online) {
        await t.tap(find.text('ONLINE OYNA'));
        await t.pump(const Duration(milliseconds: 400));
      }
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/yeni_6_hemen_oyna${online ? '_online' : ''}.png'));
    });
  }
  const listPrefs = <String, Object>{'list_style': true, 'table_style': false};
  testWidgets('liste', (t) => _auction(t, '2_liste_isim', listPrefs));
  testWidgets('duraklat', (t) => _auction(t, '3_duraklatildi', listPrefs, act: () async {
    await t.tap(find.byTooltip('Duraklat'));
    await t.pump(const Duration(milliseconds: 300));
  }));
  testWidgets('tablo', (t) => _auction(t, '4_tabloya_gecis', listPrefs, act: () async {
    await t.tap(find.byTooltip('Tablo görünümü'));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
  }));
  testWidgets('onayla', (t) => _auction(t, '7_onayla', const {'list_style': true, 'table_style': true}, act: () async {
    await t.tap(find.byType(PlusButton));
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(find.byType(PlusButton));
    await t.pump(const Duration(milliseconds: 600));
  }));
  testWidgets('sonuc', (t) async {
    final catalog = await _setup(t, listPrefs);
    final s = await _session(t, catalog, 'superlig_best', list: true, picks: 5, finish: true);
    s.useLocalEvaluation();
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: _theme, home: ResultScreen(session: s, isLocal: true)));
    await _images(t);
    await t.pump(const Duration(milliseconds: 1300));
    await _images(t);
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/yeni_5_sonuc.png'));
    debugPrint('ÖZET: ${s.verdict?.summary}');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });
  testWidgets('kadro sonuc', (t) async {
    final catalog = await _setup(t, {'list_style': false, 'table_style': false, if (Platform.environment['FX'] case final f?) ...{'fx_sel': f, 'fx_owned': '["$f"]'}});
    final s = await _session(t, catalog, 'superlig_best', list: false, picks: 5, finish: true);
    s.useLocalEvaluation();
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: _theme, home: ResultScreen(session: s, isLocal: true)));
    await _images(t);
    await t.pump(const Duration(milliseconds: 1300));
    await _images(t);
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/yeni_8_kadro_sonuc.png'));
    debugPrint('ÖZET: ${s.verdict?.summary}');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });
}
