// Jeton bitince elmasla jeton alıp maça girmek: kutlama penceresi açılan maçı kapatmaz.
import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:emu_acik_artirma/screens/profile_screen.dart';
import 'package:emu_acik_artirma/widgets/reward_burst.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    final l = FontLoader('Baloo2');
    for (final f in Directory('assets/fonts').listSync().whereType<File>().where((f) => f.path.contains('Baloo'))) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
  });

  Widget app(Future<void> Function(BuildContext) onTap) => MaterialApp(
    theme: buildTheme(),
    home: Scaffold(body: Builder(builder: (c) => GestureDetector(onTap: () => onTap(c), child: const Text('BAŞLA')))),
  );
  void openMatch(BuildContext c) =>
      Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('MAÇ'))));

  testWidgets('kutlama sürerken açılan ekran kapanmaz', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(app((c) async {
      showRewardBurst(c, sprite: 'bolt', text: '+1 jeton');
      openMatch(c);
    }));
    await t.tap(find.text('BAŞLA'));
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('MAÇ'), findsOneWidget);
    expect(find.text('+1 jeton', skipOffstage: false), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('elmasla jeton: önce kutlama biter, sonra maç açılır ve açık kalır', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final w = Wallet.instance..refresh();
    while (w.canPlay) {
      w.spendToken();
    }
    w.addGems(Wallet.gemsPerToken);
    final gems = w.gems;
    await t.pumpWidget(app((c) async {
      await showTokenSheet(c, empty: true);
      if (!c.mounted || !w.canPlay) return;
      w.spendToken();
      openMatch(c);
    }));
    await t.tap(find.text('BAŞLA'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('Al'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('+1 jeton'), findsOneWidget);
    expect(find.text('MAÇ'), findsNothing);
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('MAÇ'), findsOneWidget);
    expect(w.gems, gems - Wallet.gemsPerToken);
    expect(w.tokens, 0);
    await t.pumpWidget(const SizedBox());
  });
}
