// Giriş ekranı: logo ve karakterler.
//   flutter test tool/shots/giris_test.dart --update-goldens
import 'dart:async';

import 'package:emu_acik_artirma/screens/intro_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'salon_test.dart' show hazirla, resimler;

void main() {
  testWidgets('giriş', (t) async {
    await hazirla(t);
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, home: Material(child: IntroScreen(warmUp: () => Completer<void>().future, onFinished: () {}))));
    await resimler(t);
    for (var i = 0; i < 30; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 100));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/giris.png'));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 7));
  });
}
