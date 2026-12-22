// Açılış melodisi pakette olmalı ve açılış animasyonunu geciktirmemeli.
import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/screens/intro_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('ses dosyası var ve küçük', () {
    final f = File('assets/sfx/acilis.m4a');
    expect(f.existsSync(), isTrue);
    expect(f.lengthSync(), inInclusiveRange(20000, 200000));
  });

  testWidgets('ses eklentisi yokken açılış zamanında biter', (t) async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    Sfx.disabled = true;
    var done = false;
    await t.pumpWidget(MaterialApp(home: IntroScreen(warmUp: () async {}, onFinished: () => done = true)));
    await t.pump();
    for (var i = 0; i < 31; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(done, isTrue);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
