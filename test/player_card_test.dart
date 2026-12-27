// Oyuncu kartı, karakter kilitleri, maçtan çıkış sorusu ve yataydan çıkış perdesi.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/app/theme.dart';
import 'package:emu_acik_artirma/core/creator_parts.dart';
import 'package:emu_acik_artirma/core/history.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:emu_acik_artirma/match/landscape.dart';
import 'package:emu_acik_artirma/match/match_pause.dart';
import 'package:emu_acik_artirma/online/player_card.dart';
import 'package:emu_acik_artirma/screens/character_creator_screen.dart';
import 'package:emu_acik_artirma/screens/shop_screen.dart';
import 'package:emu_acik_artirma/widgets/player_card_sheet.dart';
import 'package:emu_acik_artirma/widgets/shop_showcase.dart';
import 'package:emu_acik_artirma/widgets/turntable.dart';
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
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
  });
  await t.pump(const Duration(milliseconds: 100));
  await t.runAsync(() async {
    final img = await (_key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
    File('$dir/$name.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
  });
}

Future<void> _open(WidgetTester t, Widget home, {Size size = const Size(390, 844), List<NavigatorObserver> obs = const [], TransitionBuilder? builder}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(RepaintBoundary(key: _key, child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), navigatorObservers: obs, builder: builder, home: home)));
  await t.pump(const Duration(milliseconds: 300));
}

class _Land extends StatefulWidget {
  const _Land();
  @override
  State<_Land> createState() => _LandState();
}

class _LandState extends State<_Land> {
  @override
  void initState() {
    super.initState();
    allowLandscape(this);
  }

  @override
  void dispose() {
    portraitOnly(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(body: Center(child: Text('maç', style: Theme.of(context).textTheme.titleLarge)));
}

void main() {
  setUpAll(() async {
    for (final (name, files) in [('Inter', ['Inter-600', 'Inter-700', 'Inter-800', 'Inter-900']), ('Baloo2', ['Baloo2-700']), ('Baloo 2', ['Baloo2-700'])]) {
      final l = FontLoader(name);
      for (final f in files) {
        final file = File('assets/fonts/$f.ttf');
        if (file.existsSync()) l.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
      }
      await l.load();
    }
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({for (final k in ['tour_shop', 'tut_shop', 'shop_tour']) k: true});
    await AppSettings.init();
    Sfx.disabled = true;
  });

  for (final w in [320.0, 390.0]) {
    testWidgets('oyuncu kartı ${w.round()}px: karakter, seviye, sıra', (t) async {
      const u = 'aaaa';
      remoteCharacters[u] = 'kor';
      addTearDown(remoteCharacters.clear);
      await _open(t, Scaffold(
        body: Builder(
          builder: (c) => TextButton(
            onPressed: () => showPlayerCard(c, user: u, nickname: 'Uzun Adlı Bir Arkadaş', data: Future.value(PlayerCardData.parse({'known': true, 'rank': 18, 'pro': true, 'charXp': 320, 'week': {'r': 4, 'points': 41, 'wins': 12, 'matches': 17}}))),
            child: const Text('aç'),
          ),
        ),
      ), size: Size(w, w == 320 ? 568 : 844));
      await t.tap(find.text('aç'));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 120));
      }
      expect(find.text('18'), findsOneWidget);
      expect(find.text('4. sıra'), findsOneWidget);
      expect(find.text('ALTIN'), findsOneWidget);
      expect(find.text('Kor'), findsOneWidget);
      expect(find.textContaining('17 çevrimiçi maç, 12 galibiyet'), findsOneWidget);
      expect(t.takeException(), isNull);
      await _shot(t, 'kart_${w.round()}');
    });

    testWidgets('mağaza vitrini ${w.round()}px: kategori açmadan denenir', (t) async {
      Wallet.instance.addGems(500);
      await _open(t, const ShopScreen(), size: Size(w, 844));
      expect(find.byType(ShopShowcase), findsOneWidget);
      expect(find.byType(Turntable), findsOneWidget);
      await _shot(t, 'magaza_${w.round()}');
            await t.tap(find.bySemanticsLabel('Karakterler').first);
      await t.pump(const Duration(milliseconds: 400));
      await t.drag(find.byType(ListView).first, const Offset(0, -260));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('SATIN AL'), findsOneWidget);
      await _shot(t, 'magaza2_${w.round()}');
      final list = t.state<ScrollableState>(find.byType(Scrollable).first).position;
      final box = find.text('Kolyeler');
      for (var i = 0; i < 60 && box.evaluate().isEmpty; i++) {
        list.jumpTo((list.pixels + 300).clamp(0, list.maxScrollExtent));
        await t.pump(const Duration(milliseconds: 60));
      }
      await t.ensureVisible(box);
      await t.pump(const Duration(milliseconds: 300));
      await _shot(t, 'kutular_${w.round()}');
      await t.tap(box);
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 150));
      }
      // Kategori açılınca stand hemen dolu gelir.
      expect(find.byType(Turntable), findsWidgets);
      await _shot(t, 'kolye_${w.round()}');
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('KARAKTERLER sayfası setlere ayrılır', (t) async {
    await _open(t, const ShopScreen(), size: const Size(390, 844));
    final list = t.state<ScrollableState>(find.byType(Scrollable).first).position;
    final box = find.text('Haftanın karakteri');
    for (var i = 0; i < 60 && find.text('Şapkalar').evaluate().isEmpty; i++) {
      list.jumpTo((list.pixels + 200).clamp(0, list.maxScrollExtent));
      await t.pump(const Duration(milliseconds: 60));
    }
    expect(box, findsWidgets);
    await t.ensureVisible(find.text('Karakterler').last);
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(find.text('Karakterler').last);
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
    expect(find.text('BU HAFTANIN KARAKTERİ'), findsOneWidget);
    await _shot(t, 'karakterler');
    await t.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await t.pump(const Duration(milliseconds: 300));
    await _shot(t, 'karakterler2');
    expect(t.takeException(), isNull);
  });

  test('kilitli parçalar elmasla açılır, eski karakter korunur', () {
    final w = Wallet.instance;
    const id = 'ozel_7c6cf0_ffffff_alien_4_1';
    final cost = CreatorParts.cost(id);
    expect(cost, 15 + 60 + 20);
    expect(CreatorParts.cost('ozel_ef7b3d_ffe2c8_cat_0_1'), 0);
    w.spendGems(w.gems);
    expect(CreatorParts.unlock(id), isFalse);
    expect(CreatorParts.cost(id), cost);
    w.addGems(cost);
    expect(CreatorParts.unlock(id), isTrue);
    expect(w.gems, 0);
    expect(CreatorParts.cost(id), 0);
    // Kilitlerden önce yapılmış karakterin parçaları, başka karakter seçilince de kalır.
    const old = 'ozel_c0283d_d3f3fb_robot_3_6';
    AppSettings.instance.prefs.setString('w_char', old);
    w.selected = 'pamuk';
    expect(CreatorParts.cost(old), 0);
  });

  testWidgets('karakter yapma: kilitli parça denenir, düğmede fiyat yazar', (t) async {
    Wallet.instance.addGems(200);
    await _open(t, const CharacterCreatorScreen());
    expect(find.text('Kaydet ve seç'), findsOneWidget);
    await _shot(t, 'yap');
    await t.drag(find.byType(ListView).first, const Offset(0, -160));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Kurbağa'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Kilitleri aç ve seç'), findsOneWidget);
    await _shot(t, 'yap2');
    expect(t.takeException(), isNull);
  });

  testWidgets('maçtan çıkarken sorar, çıkınca rütbe puanı düşer', (t) async {
    for (var i = 0; i < 3; i++) {
      await MatchHistory.add(MatchRecord(at: DateTime.now(), categoryId: 'x', categoryTitle: 'X', kind: 'bots', players: 2, winners: const ['Ben'], myResult: 'win'));
    }
    expect(PlayerRank.points(), 9);
    var over = false;
    late StateSetter set;
    await _open(t, Scaffold(
      body: Builder(
        builder: (c) => TextButton(
          onPressed: () => Navigator.push(c, MaterialPageRoute<void>(builder: (_) => PausableMatch(child: StatefulBuilder(builder: (c, s) {
            set = s;
            return Scaffold(body: Column(children: [TextButton(onPressed: () => Navigator.maybePop(c), child: const Text('kapat')), if (over) const HidePause(child: Text('sonuç'))]));
          })))),
          child: const Text('oyna'),
        ),
      ),
    ));
    Future<void> tap(String s) async {
      await t.tap(find.text(s));
      await t.pumpAndSettle();
    }
    await tap('oyna');
    await tap('kapat');
    expect(find.text('EMİN MİSİN?'), findsOneWidget);
    expect(PausableMatch.paused.value, isTrue);
    await _shot(t, 'cikis');
    await tap('MAÇA DÖN');
    expect(find.text('kapat'), findsOneWidget);
    expect(PausableMatch.paused.value, isFalse);
    expect(PlayerRank.points(), 9);
    await tap('kapat');
    await tap('Yine de çık');
    expect(find.text('oyna'), findsOneWidget);
    expect(PlayerRank.points(), 6);
    // Sonuç ekranında sormadan çıkılır, puan düşmez.
    await tap('oyna');
    set(() => over = true);
    await t.pumpAndSettle();
    await tap('kapat');
    expect(find.text('oyna'), findsOneWidget);
    expect(PlayerRank.points(), 6);
  });

  testWidgets('yataydan çıkışta dikey menü yan ekrana hiç basılmaz', (t) async {
    final asked = <List<dynamic>>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'SystemChrome.setPreferredOrientations') asked.add(c.arguments as List);
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    Size? menu;
    await _open(t, Builder(builder: (c) {
      menu = MediaQuery.sizeOf(c);
      return Scaffold(body: TextButton(onPressed: () => Navigator.push(c, MaterialPageRoute<void>(builder: (_) => const _Land())), child: const Text('menü')));
    }), obs: [landRoutes], builder: (_, child) => PortraitExit(child: child!));
    await t.tap(find.text('menü'));
    await t.pumpAndSettle();
    expect(asked.last.length, 3);
    t.view.physicalSize = const Size(844, 390);
    await t.pumpAndSettle();
    Navigator.of(t.element(find.text('maç'))).pop();
    await t.pump();
    // Animasyon beklenmeden dikeye dönülür; menü dikey dizilir, üstünde perde.
    expect(asked.last, ['DeviceOrientation.portraitUp']);
    await t.pump(const Duration(milliseconds: 16));
    double veil() => t.widget<AnimatedOpacity>(find.descendant(of: find.byType(PortraitExit), matching: find.byType(AnimatedOpacity)).last).opacity;
    expect(veil(), 1);
    expect(menu, const Size(390, 844));
    t.view.physicalSize = const Size(390, 844);
    await t.pump();
    expect(veil(), 0);
    await t.pumpAndSettle();
    expect(find.text('menü'), findsOneWidget);
    expect(landExit.value, isFalse);
    expect(t.takeException(), isNull);
  });
}
