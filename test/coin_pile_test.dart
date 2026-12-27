import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/game/local_session.dart';
import 'package:emu_acik_artirma/screens/auction_screen.dart';
import 'package:emu_acik_artirma/widgets/auction_board.dart';
import 'package:emu_acik_artirma/widgets/auction_widgets.dart';
import 'package:emu_acik_artirma/widgets/coin_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Masadaki para yığınları: herkesinki kendi renkli diliminde, çemberin içinde,
/// ortadaki tutara binmeden.
void main() {
  final catalog = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  final out = Platform.environment['SHOT_DIR'];

  for (final (n, list, table) in [(2, true, true), (3, true, true), (4, true, true), (3, true, false), (2, false, false), (3, false, false), (4, false, false)]) {
    for (final size in const [Size(393, 852), Size(320, 568)]) {
      testWidgets('$n kişi liste=$list tablo=$table ${size.width.toInt()}', (t) async {
        SharedPreferences.setMockInitialValues({'tour_normal': true, 'tour_mystery': true, 'tour_list': true, 'tour_listMystery': true, 'list_style': list, 'table_style': table});
        await AppSettings.init();
        Sfx.disabled = true;
        if (out != null) {
          for (final f in ['Baloo2-800']) {
            await (FontLoader('Baloo2')..addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f.ttf').readAsBytesSync())))).load();
          }
        }
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = LocalSession.start(
          catalog: catalog,
          category: catalog.category('pets')!,
          players: [for (var i = 0; i < n; i++) LocalPlayer(name: ['emuci', 'Ali', 'esma', 'Can'][i])],
          mystery: false,
          list: list,
        );
        await t.pumpWidget(RepaintBoundary(child: MaterialApp(theme: buildTheme(), home: AuctionScreen(session: s, isLocal: true))));
        await t.pump(const Duration(milliseconds: 300));
        await t.pump(const Duration(milliseconds: 3600));
        await t.pump(const Duration(seconds: 3));
        for (var p = 0; p < n; p++) {
          await t.tap(find.textContaining('ekrana dokun'));
          await t.pump(const Duration(milliseconds: 300));
          for (var k = 0; k < (p == 0 ? 7 : 2); k++) {
            await t.tap(find.byType(PlusButton));
            await t.pump(const Duration(milliseconds: 120));
          }
          for (var k = 0; k < 9; k++) {
            await t.pump(const Duration(milliseconds: 300));
          }
          if (p < n - 1) await t.pump(const Duration(milliseconds: 900));
        }
        final fx = t.widget<CoinLayer>(find.byType(CoinLayer)).fx;
        final layer = t.getTopLeft(find.byType(CoinLayer));
        final poolW = t.widget<AuctionPool>(find.byType(AuctionPool));
        final pool = t.getRect(find.byType(AuctionPool));
        final angles = poolSectorAngles([for (final x in poolW.sectors) x.angle]);
        final amount = t.getRect(find.descendant(of: find.byType(AuctionPool), matching: find.byType(AnimatedValue)));
        final seen = <int>{};
        for (final c in fx.coins.where((c) => c.toPile)) {
          seen.add(c.seat);
          expect(c.color, poolW.sectors[c.seat].color, reason: 'para sahibinin renginde');
          final v = c.to + layer - pool.center;
          final off = atan2(sin(v.direction - angles[c.seat]), cos(v.direction - angles[c.seat])).abs();
          expect(off, lessThan(pi / n * .75), reason: 'para kendi renginin diliminde (koltuk ${c.seat})');
          expect(v.distance + fx.coinSize / 2, lessThan(pool.width / 2 - 2), reason: 'çemberin içinde');
          final coin = Rect.fromCenter(center: c.to + layer, width: fx.coinSize, height: fx.coinSize * 1.1);
          expect(coin.overlaps(amount), isFalse, reason: 'tutara binmez: $coin $amount');
        }
        expect(seen.length, n, reason: 'herkesin yığını masada');
        if (out != null) {
          final b = t.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
          await t.runAsync(() async {
            final img = await b.toImage(pixelRatio: 2);
            final d = await img.toByteData(format: ui.ImageByteFormat.png);
            File('$out/${n}_${list}_${table}_${size.width.toInt()}.png').writeAsBytesSync(d!.buffer.asUint8List());
          });
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 6));
      });
    }
  }
}
