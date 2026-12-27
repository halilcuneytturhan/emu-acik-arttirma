// Haftalık sıralama: ne olduğu yazar, sütunlar açık adlıdır, dar ekrana sığar.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/core/leaderboard.dart';
import 'package:emu_acik_artirma/widgets/pixel_dialog.dart';
import 'package:emu_acik_artirma/widgets/progress_cards.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    for (final (name, file) in [('Inter', 'Inter-700'), ('Baloo 2', 'Baloo2-700')]) {
      final bytes = File('assets/fonts/$file.ttf').readAsBytesSync();
      await (FontLoader(name)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });
  for (final (w, n) in [(320.0, 7), (390.0, 7), (390.0, 50)]) {
    testWidgets('sıralama penceresi ${w.round()}px, $n kişi', (t) async {
      t.view.physicalSize = Size(w, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final key = GlobalKey();
      final rows = [for (var i = 1; i <= n; i++) LeaderRow(i, i == 3 ? 'Uzun Adlı Bir Oyuncu' : 'oyuncu$i', 126 - 2 * i, 40 - i ~/ 2, i == 1)];
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: ThemeData(fontFamily: 'Baloo 2', brightness: Brightness.dark),
          home: Scaffold(
            body: Builder(
              builder: (c) => TextButton(
                onPressed: () => showPixelSheet<void>(context: c, isScrollControlled: true, showDragHandle: true, builder: (_) => LeaderSheet(load: () async => (rows, null))),
                child: const Text('aç'),
              ),
            ),
          ),
        ),
      ));
      await t.tap(find.text('aç'));
      await t.pumpAndSettle();
      for (final s in ['HAFTALIK SIRALAMA', 'Maç', 'Galibiyet', 'Puan', 'oyuncu1']) {
        expect(find.text(s), findsOneWidget);
      }
      expect(find.textContaining('Kazanan 3'), findsOneWidget);
      if (n == 7) expect(find.text('oyuncu7').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
      final dir = Platform.environment['SHOT_DIR'];
      if (dir != null) {
        await t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
          File('$dir/lider_${w.round()}_$n.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
      }
    });
  }
}
