import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/local_session.dart';
import 'package:emu_acik_artirma/screens/auction_screen.dart';
import 'package:emu_acik_artirma/widgets/auction_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kasma koruması: sayaç işlerken (kimse dokunmazken) oyuncu kartları
/// yeniden kurulmamalı. Kurulursa diziliş ve uyum her karede hesaplanır.
void main() {
  final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());

  for (final id in ['pets', catalog.categories.first.id]) {
    testWidgets('Sıra beklenirken oyuncu kartları yeniden kurulmaz ($id)', (t) async {
      SharedPreferences.setMockInitialValues({'tour_normal': true, 'tour_mystery': true, 'tour_list': true, 'tour_listMystery': true, 'list_style': false, 'table_style': false});
      await AppSettings.init();
      Sfx.disabled = true;
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = LocalSession.start(
        catalog: catalog,
        category: catalog.category(id)!,
        players: [for (var i = 0; i < 4; i++) LocalPlayer(name: 'Oyuncu ${i + 1}')],
        mystery: false,
      );
      await t.pumpWidget(MaterialApp(theme: buildTheme(), home: AuctionScreen(session: s, isLocal: true)));
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 3600));
      await t.pump(const Duration(seconds: 3));
      await t.tap(find.textContaining('ekrana dokun'));
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      var regions = 0, all = 0;
      debugOnRebuildDirtyWidget = (e, _) {
        all++;
        if (e.widget is PlayerRegion) regions++;
      };
      final w = Stopwatch()..start();
      for (var i = 0; i < 120; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      w.stop();
      debugOnRebuildDirtyWidget = null;
      debugPrint('$id: 120 kare, ${(w.elapsedMicroseconds / 120000).toStringAsFixed(2)} ms/kare, widget $all, kart $regions');
      expect(regions, 0);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 6));
    });
  }
}
