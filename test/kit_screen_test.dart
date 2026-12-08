import 'dart:io';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/match/kit_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
  });

  testWidgets('Forma tasarım ekranı açılır', (t) async {
    final shot = Platform.environment['KIT_SHOT'];
    if (shot != null) {
      await t.runAsync(() async {
        final l = FontLoader('Roboto');
        for (final w in ['Bold', 'Black']) {
          l.addFont(
            Future.value(
              ByteData.sublistView(
                File('/tmp/claude-0/s/971260825987/scratchpad/flutter/bin/cache/artifacts/material_fonts/Roboto-$w.ttf')
                    .readAsBytesSync(),
              ),
            ),
          );
        }
        await l.load();
        final inter = FontLoader('Inter');
        for (final w in [700, 800, 900]) {
          inter.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Inter-$w.ttf').readAsBytesSync())));
        }
        await inter.load();
      });
    }
    await t.binding.setSurfaceSize(const Size(390, 844));
    final key = GlobalKey();
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Roboto', brightness: Brightness.dark),
        home: RepaintBoundary(key: key, child: const KitScreen()),
      ),
    );
    await t.pump();
    expect(find.text('FORMANI TASARLA'), findsOneWidget);
    await t.tap(find.text('Desen'));
    await t.pumpAndSettle();
    await t.tap(find.text('Yatay çizgi'));
    await t.pumpAndSettle();
    await t.pump();
    if (shot != null) {
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final b = await img.toByteData(format: ui.ImageByteFormat.png);
        File(shot).writeAsBytesSync(b!.buffer.asUint8List());
      });
    }
  });
}
