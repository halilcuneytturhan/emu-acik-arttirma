// Bütün ana ekranların gezisi (gerçek yazı tipi ve simgelerle):
//   flutter test tool/shots/gezi_test.dart   → tool/shots/out/gezi_*.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/core/history.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:emu_acik_artirma/modes/solo_modes_screen.dart';
import 'package:emu_acik_artirma/screens/categories_screen.dart';
import 'package:emu_acik_artirma/screens/character_creator_screen.dart';
import 'package:emu_acik_artirma/screens/clan_screen.dart';
import 'package:emu_acik_artirma/screens/friends_screen.dart';
import 'package:emu_acik_artirma/screens/pro_screen.dart';
import 'package:emu_acik_artirma/screens/profile_screen.dart';
import 'package:emu_acik_artirma/screens/season_screen.dart';
import 'package:emu_acik_artirma/screens/setup_screen.dart';
import 'package:emu_acik_artirma/screens/shop_screen.dart';
import 'package:emu_acik_artirma/screens/stats_screen.dart';
import 'package:emu_acik_artirma/screens/wardrobe_screen.dart';
import 'package:emu_acik_artirma/screens/wheel_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  for (final (name, ws) in [('Inter', [400, 500, 600, 700, 800, 900]), ('Baloo2', [400, 500, 600, 700, 800])]) {
    final l = FontLoader(name);
    for (final w in ws) {
      final f = File('assets/fonts/$name-$w.ttf');
      if (f.existsSync()) l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();
  }
  final icons = File('${Platform.environment['FLUTTER_ROOT'] ?? ''}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())))).load();
}

void main() {
  final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  final screens = <String, (Widget Function(), int)>{
    'ana': (() => SetupScreen(catalog: catalog), 2),
    'altbar': (() => SetupScreen(catalog: catalog), 1),
    'magaza': (() => const ShopScreen(), 5),
    'dolap': (() => const WardrobeScreen(), 1),
    'profil': (() => ProfileScreen(catalog: catalog), 4),
    'istatistik': (() => const StatsScreen(), 2),
    'sezon': (() => const SeasonScreen(), 2),
    'cark': (() => Builder(builder: (c) => Center(child: TextButton(onPressed: () => showWheel(c), child: const Text('aç')))), 1),
    'kategoriler': (() => CategoriesScreen(catalog: catalog), 2),
    'arkadas': (() => const FriendsScreen(), 1),
    'klan': (() => const ClanScreen(), 1),
    'karakter': (() => const CharacterCreatorScreen(), 1),
    'pro': (() => const ProScreen(), 2),
    'modlar': (() => VersusSetupScreen(catalog: catalog), 1),
  };
  for (final MapEntry(key: name, value: (make, pages)) in screens.entries) {
    for (final small in [false, true]) {
      testWidgets('$name${small ? ' küçük' : ''}', (t) async {
        await t.runAsync(_fonts);
        SharedPreferences.setMockInitialValues({'lang': Platform.environment['DIL'] ?? 'tr', 'nickname': 'Kral', 'my_name': 'Kral', 'tour_shop': true, 'tour_magaza': true});
        await AppSettings.init();
        Sfx.disabled = true;
        Wallet.instance.addGems(300);
        for (var i = 0; i < 9; i++) {
          final cat = catalog.categories[i % 4];
          await MatchHistory.add(MatchRecord(at: DateTime.now().subtract(Duration(days: i)), categoryId: cat.id, categoryTitle: cat.title, kind: i.isEven ? 'bots' : 'online', players: 3, winners: const ['Ben'], myResult: i % 3 == 2 ? 'loss' : 'win'));
        }
        t.view.physicalSize = small ? const Size(640, 1136) : const Size(860, 1864);
        t.view.devicePixelRatio = 2;
        addTearDown(t.view.reset);
        final key = GlobalKey();
        await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Material(child: make()))));
        await t.pump(const Duration(seconds: 1));
        if (name == 'cark') {
          await t.tap(find.text('aç'));
          await t.pump();
        }
        if (name == 'altbar') {
          await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -200));
          await t.pump();
          await t.pump(const Duration(milliseconds: 500));
          await t.runAsync(() async {
            final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1);
            File('tool/shots/out/gezi_altbar_kucuk.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
          });
          await t.tap(find.byTooltip('Mağaza'));
          await t.pump();
          await t.pump(const Duration(milliseconds: 145));
          await t.runAsync(() async {
            final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1);
            File('tool/shots/out/gezi_altbar.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
          });
        }
        for (var p = 0; p < pages; p++) {
          for (var i = 0; i < 6; i++) {
            await t.pump(const Duration(milliseconds: 200));
          }
          await t.runAsync(() async {
            for (final e in find.byType(Image).evaluate()) {
              await precacheImage((e.widget as Image).image, e);
            }
          });
          await t.pump(const Duration(milliseconds: 200));
          await t.runAsync(() async {
            final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1);
            final b = await img.toByteData(format: ui.ImageByteFormat.png);
            File('tool/shots/out/gezi_$name${small ? '_kucuk' : ''}_$p.png').writeAsBytesSync(b!.buffer.asUint8List());
          });
          if (p < pages - 1) {
            final v = find.byWidgetPredicate((w) => w is Scrollable && axisDirectionToAxis(w.axisDirection) == Axis.vertical);
            if (v.evaluate().isEmpty) break;
            final pos = t.state<ScrollableState>(v.first).position;
            pos.jumpTo((pos.pixels + pos.viewportDimension * 0.85).clamp(0, pos.maxScrollExtent));
          }
        }
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 12));
      });
    }
  }
}
