// Karakter sahnesi: sevinçler, maç öncesi karşılaşma, maç sonu ve set ödülü.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/ads.dart';
import 'package:emu_acik_artirma/core/emu_moves.dart';
import 'package:emu_acik_artirma/core/profile_style.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:emu_acik_artirma/l10n/en_strings.dart';
import 'package:emu_acik_artirma/match/match_pause.dart';
import 'package:emu_acik_artirma/screens/profile_screen.dart';
import 'package:emu_acik_artirma/widgets/character_duel.dart';
import 'package:emu_acik_artirma/widgets/cheer_avatar.dart';
import 'package:emu_acik_artirma/widgets/shop_showcase.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _key = GlobalKey();

Future<void> _shot(WidgetTester t, String name) async {
  final dir = Platform.environment['SHOT_DIR'];
  if (dir == null) return;
  await t.runAsync(() async {
    final img = await (_key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
    File('$dir/$name.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
  });
}

Future<void> _open(WidgetTester t, Widget home, Size size) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(RepaintBoundary(key: _key, child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Scaffold(backgroundColor: const Color(0xFF241D36), body: home))));
  await t.pump(const Duration(milliseconds: 50));
}

Duelist _d(String name, String id, Color c) => Duelist(name, characterById(id)!, c);

void main() {
  setUpAll(() async {
    Sfx.disabled = true;
    for (final (f, x) in [('Inter', 'Inter-800'), ('Baloo2', 'Baloo2-800')]) {
      await (FontLoader(f)..addFont(Future.value(ByteData.sublistView(File('assets/fonts/$x.ttf').readAsBytesSync())))).load();
    }
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
  });
  tearDown(() => Ads.fakeWatch = null);

  test('her karakterin kendine ait sevinci var', () {
    final seen = <(EmuMove, EmuSpark)>{}, names = <String>{};
    for (final c in characters.where((c) => !c.pack.special && c.pack != packStarter || c.pack == packLimited || c.pack == packOffer)) {
      final e = EmuCheer.of(c);
      expect(seen.add((e.move, e.spark)), isTrue, reason: c.id);
      expect(names.add(e.name), isTrue, reason: c.id);
      expect(enStrings, contains(e.name));
    }
  });

  test('set tamamlanınca çerçevesi kendiliğinden açılır, elmasla alınmaz', () {
    final w = Wallet.instance, f = ProfileStyle.rewardOf(packForest)!;
    w.addGems(500);
    final gems = w.gems;
    expect(ProfileStyle.buyFrame(f), isFalse);
    expect(w.gems, gems);
    expect(ProfileStyle.ownedFrames, isNot(contains(f.id)));
    for (final c in characters.where((c) => c.pack == packForest)) {
      expect(ProfileStyle.ownedFrames, isNot(contains(f.id)));
      w.buyWithGems(c);
    }
    expect(ProfileStyle.ownedFrames, contains(f.id));
    ProfileStyle.selectFrame(f.id);
    expect(ProfileStyle.frame.id, f.id);
  });

  testWidgets('bütün sevinçler çizilir', (t) async {
    await _open(
      t,
      GridView.count(crossAxisCount: 6, children: [for (final c in characters) Center(child: CheerAvatar(c, size: 110))]),
      const Size(1100, 950),
    );
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 420));
      expect(t.takeException(), isNull);
      await _shot(t, 'sevinc_$i');
    }
    await t.pumpWidget(const SizedBox());
  });

  for (final size in const [Size(390, 844), Size(320, 568), Size(844, 390)]) {
    testWidgets('maç öncesi ve sonrası ${size.width.round()}', (t) async {
      final me = _d('Yusuf', 'kizil', const Color(0xFF2F6BFF)), rival = _d('Emrullah Çok Uzun İsimli', 'kor', const Color(0xFFE8434F));
      await _open(t, Builder(builder: (c) => TextButton(onPressed: () => showDuelIntro(c, me, rival), child: const Text('gir'))), size);
      await t.tap(find.text('gir'));
      await t.pump();
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('VS'), findsOneWidget);
      expect(t.takeException(), isNull);
      await _shot(t, 'vs_${size.width.round()}');
      await t.pump(const Duration(seconds: 3)); // kendiliğinden kapanır
      await t.pump(const Duration(seconds: 1));
      expect(find.text('VS'), findsNothing);
      for (final (n, s) in [(3, 1), (0, 2), (1, 1)].indexed) {
        await _open(t, DuelOutro(key: ValueKey(n), me: me, rival: rival, score: s), size);
        await t.pump(const Duration(milliseconds: 400));
        expect(find.text(['KAZANDIN!', 'KAYBETTİN', 'BERABERE'][n]), findsOneWidget);
        expect(t.getRect(find.text('DEVAM')).bottom, lessThan(size.height));
        expect(t.takeException(), isNull);
        await _shot(t, 'son_${size.width.round()}_$n');
      }
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('rakibin karakteri maç sonunda alınır; denenince sıradaki maçta seçili olur', (t) async {
    final me = _d('Ben', 'pamuk', Colors.blue), rival = _d('O', 'lokum', Colors.red), w = Wallet.instance;
    await _open(t, DuelOutro(me: me, rival: rival, score: (2, 1)), const Size(390, 844));
    Ads.fakeWatch = () async => true;
    await t.tap(find.text('1 MAÇ DENE'));
    await t.pump(const Duration(milliseconds: 200));
    expect(w.selected, 'lokum');
    expect(w.owns('lokum'), isFalse);
    w.endTrial();
    w.addGems(500);
    await _open(t, DuelOutro(key: UniqueKey(), me: me, rival: rival, score: (2, 1)), const Size(390, 844));
    await t.tap(find.text('AL'));
    await t.pump(const Duration(milliseconds: 200));
    expect(w.owns('lokum'), isTrue);
    expect(w.selected, 'lokum');
    expect(CharacterOffer.pick(rival.character)?.id, limitedThisWeek().id); // artık haftanınki önerilir
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('sayı olunca karakter maçın kenarında sevinir, tuşlara engel olmaz', (t) async {
    var taps = 0;
    await _open(t, PausableMatch(child: GestureDetector(onTap: () => taps++, child: const ColoredBox(color: Color(0xFF2E7D32), child: SizedBox.expand()))), const Size(390, 844));
    MatchCheer.score(true); // karakterler belli değilken çıkmaz
    await t.pump();
    expect(find.byType(CheerAvatar), findsNothing);
    MatchCheer.set(_d('Ben', 'kor', Colors.blue), _d('O', 'dalga', Colors.red));
    MatchCheer.score(true);
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 250));
    }
    expect(find.byType(CheerAvatar), findsOneWidget);
    await _shot(t, 'golde');
    await t.tapAt(t.getCenter(find.byType(CheerAvatar)));
    expect(taps, 1);
    await t.pump(const Duration(seconds: 3));
    expect(find.byType(CheerAvatar), findsNothing);
    MatchCheer.set(null, null);
    await t.pumpWidget(const SizedBox());
  });

  for (final w in const [390.0, 320.0]) {
    testWidgets('vitrinde sevinç ve set ödülü $w', (t) async {
      await _open(t, SingleChildScrollView(child: Column(children: [const SizedBox(height: 40), ShopShowcase(onPro: () {})])), Size(w, 844));
      await t.tap(find.bySemanticsLabel('Karakterler').first);
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.text('SEVİNCİ'));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(CheerAvatar), findsOneWidget);
      expect(t.takeException(), isNull);
      await _shot(t, 'vitrin_${w.round()}');
      await _open(t, Center(child: SizedBox(width: 175, height: 200, child: PackTile(key: UniqueKey(), pack: packForest))), Size(w, 844));
      await t.tap(find.byType(PackTile));
      await t.pump();
      await t.pump(const Duration(milliseconds: 1200));
      expect(find.textContaining('Orman Tacı'), findsOneWidget);
      expect(t.takeException(), isNull);
      await _shot(t, 'set_${w.round()}');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  }
}
