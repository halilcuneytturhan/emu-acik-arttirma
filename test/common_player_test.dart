// Ortak Oyuncu: kurallar, isim eşleştirme ve ekranların sığması.
import 'dart:io';
import 'dart:math';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/modes/common_player.dart';
import 'package:emu_acik_artirma/modes/common_player_screen.dart';
import 'package:emu_acik_artirma/modes/common_player_setup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late CommonData data;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    Sfx.disabled = true;
    data = CommonData.parse(File(CommonData.asset).readAsStringSync());
  });

  CommonMatch match({bool typed = false, int target = 3, String sport = 'football'}) =>
      CommonMatch(sport: data.sports[sport]!, typed: typed, target: target, rng: Random(4));

  void toBuzz(CommonMatch m) {
    m.pick(m.offer.first);
    m.pick(m.offer.first);
    m.tick(CommonMatch.readySeconds);
    expect(m.phase, CommonPhase.buzz);
  }

  CommonPlayer right(CommonMatch m) => m.options.firstWhere((o) => o.teams.containsAll([m.teamA, m.teamB]));
  CommonPlayer wrong(CommonMatch m) =>
      m.options.firstWhere((o) => !o.teams.containsAll([m.teamA, m.teamB]) && !m.crossed.contains(o));

  test('her spor için her takım sorulabilir', () {
    expect(data.sports.keys.toSet(), commonSports.map((s) => s.id).toSet());
    expect(commonSports.length, 15);
    for (final s in data.sports.values) {
      // Takım yerine branş/turnuva seçilen sporlarda seçenek doğal olarak azdır.
      final least = CommonSportInfo.of(s.id).note == null ? 4 : 2;
      for (final t in s.teams) {
        expect(s.choices(t.index, {}).length, greaterThanOrEqualTo(least), reason: '${s.id} ${t.name}');
      }
    }
  });

  test('şıklarda her zaman tek doğru vardır', () {
    final rng = Random(1);
    for (final s in data.sports.values) {
      for (final a in s.teams) {
        for (final b in s.choices(a.index, {})) {
          final o = s.options(a.index, b.index, rng);
          expect(o.length, 4);
          expect(o.map((p) => p.key).toSet().length, 4);
          expect(o.where((p) => p.teams.containsAll([a.index, b.index])).length, 1, reason: '${a.name} ${b.name}');
        }
      }
    }
  });

  test('ilk basan cevaplar, yanılırsa hak rakibe geçer', () {
    final m = match();
    toBuzz(m);
    expect(m.buzz(1), isTrue);
    expect(m.buzz(0), isFalse);
    expect(m.turn, 1);
    m.choose(wrong(m));
    expect((m.phase, m.turn), (CommonPhase.answer, 0));
    m.choose(right(m));
    expect(m.score, [1, 0]);
    expect(m.phase, CommonPhase.reveal);
  });

  test('erken basış sayılmaz; iki taraf da bilemezse puan yok', () {
    final m = match();
    m.pick(m.offer.first);
    m.pick(m.offer.first);
    expect(m.buzz(0), isFalse);
    m.tick(3);
    m.buzz(0);
    m.tick(99);
    expect(m.turn, 1);
    m.tick(99);
    expect(m.phase, CommonPhase.reveal);
    expect(m.score, [0, 0]);
  });

  test('hedef puana gelince biter, eşleşme tekrarlanmaz', () {
    final m = match(target: 5);
    while (m.phase != CommonPhase.over) {
      final before = m.used.length;
      toBuzz(m);
      expect(m.used.length, before + 1);
      m.buzz(0);
      m.choose(right(m));
      m.next();
    }
    expect(m.score, [5, 0]);
    expect(m.round, 5);
  });

  test('yazılan isim: aksan, soyadı ve ufak hata kabul, ilgisiz isim ret', () {
    CommonPlayer p(String n) => CommonPlayer(n, {0}, 1);
    expect(nameMatches('ibrahimovic', p('Zlatan Ibrahimović')), isTrue);
    expect(nameMatches('ZLATAN İBRAHİMOVİÇ', p('Zlatan Ibrahimović')), isTrue);
    expect(nameMatches('snejder', p('Wesley Sneijder')), isTrue);
    expect(nameMatches('van persie', p('Robin van Persie')), isTrue);
    expect(nameMatches('vinicius', p('Vinícius Júnior')), isTrue);
    expect(nameMatches('robin', p('Robin van Persie')), isFalse);
    expect(nameMatches('messi', p('Wesley Sneijder')), isFalse);
    expect(nameMatches('', p('Pelé')), isFalse);
  });

  for (final (size, local, typed) in [
    (const Size(320, 568), false, false),
    (const Size(320, 568), true, false),
    (const Size(390, 844), false, true),
    (const Size(390, 844), true, true),
    (const Size(667, 375), false, false),
    (const Size(568, 320), false, true),
  ]) {
    testWidgets('$size ${local ? 'iki kişi' : 'bot'} ${typed ? 'yazarak' : 'şıklı'}: tur oynanır, taşma yok', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        home: CommonPlayerScreen(sport: data.sports['football']!, local: local, typed: typed, seed: 3, intro: false),
      ));
      await t.tap(find.text('HEPSİ'));
      await t.pump();
      await t.tap(find.text('GERİ'));
      await t.pump();
      Finder cards() => find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('team'));
      expect(cards(), findsNWidgets(4));
      await t.tap(cards().first);
      await t.pump();
      if (local) {
        await t.tap(cards().first);
      } else {
        await t.pump(const Duration(milliseconds: 2600));
      }
      // Geri sayım bitince buton açılır.
      for (var i = 0; i < 70 && find.text('BAS!').evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(find.byKey(const Key('buzz1')), local ? findsOneWidget : findsNothing);
      await t.tap(find.byKey(const Key('buzz0')));
      await t.pump();
      expect(find.textContaining('ÖNCE BASTI'), findsOneWidget);
      expect(t.takeException(), isNull);
      if (typed) {
        t.view.viewInsets = FakeViewPadding(bottom: size.height * 0.45);
        await t.enterText(find.byType(TextField), 'ron');
        await t.pump();
        expect(t.takeException(), isNull);
        await t.testTextInput.receiveAction(TextInputAction.done);
        t.view.viewInsets = FakeViewPadding.zero;
      } else {
        await t.tap(find.byKey(const Key('option0')));
      }
      await t.pump();
      for (var i = 0; i < 900 && find.text('SONRAKİ TUR').evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(find.text('SONRAKİ TUR'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  Finder teamCards() => find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('team'));

  testWidgets('ikinci seçen, rakibin seçimini geri sayıma kadar görmez', (t) async {
    final sport = data.sports['football']!;
    await t.pumpWidget(MaterialApp(home: CommonPlayerScreen(sport: sport, local: true, seed: 3, intro: false)));
    final key = (teamCards().evaluate().first.widget.key as ValueKey<String>).value;
    final picked = sport.teams[int.parse(key.substring(4))].name;
    await t.tap(teamCards().first);
    await t.pump();
    expect(find.text('Rakibin seçimi:'), findsOneWidget);
    expect(find.text('Gizli'), findsOneWidget);
    expect(find.text(picked), findsNothing);
    await t.tap(teamCards().first);
    await t.pump();
    expect(find.text(picked), findsOneWidget); // geri sayımda ikisi birlikte açılır
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('HEPSİ listesi rakibin takımını ele vermez; uymayan takım seçilmez', (t) async {
    t.view.physicalSize = const Size(390, 6000); // bütün liste ekranda dursun
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final sport = data.sports['football']!;
    await t.pumpWidget(MaterialApp(home: CommonPlayerScreen(sport: sport, local: true, seed: 3, intro: false)));
    Set<int> shown() => {for (final e in teamCards().evaluate()) int.parse((e.widget.key as ValueKey<String>).value.substring(4))};
    await t.tap(find.text('HEPSİ'));
    await t.pump();
    final first = shown();
    final rival = first.firstWhere((a) => first.any((b) => b != a && !sport.askable(a, b)));
    await t.tap(find.byKey(Key('team$rival')));
    await t.pump();
    await t.tap(find.text('HEPSİ'));
    await t.pump();
    expect(shown(), first); // ilk seçenle aynı liste
    final bad = first.firstWhere((b) => b != rival && !sport.askable(rival, b));
    for (final x in [rival, bad]) {
      await t.tap(find.byKey(Key('team$x')));
      await t.pump();
      expect(find.text('Bu eşleşme olmuyor, başkasını seç'), findsOneWidget);
      expect(shown(), first);
    }
    await t.tap(find.byKey(Key('team${first.firstWhere((b) => sport.askable(rival, b))}')));
    await t.pump();
    expect(teamCards(), findsNothing); // geri sayım başladı
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('rakip seçerken önündeki takımlar kapalıdır', (t) async {
    await t.pumpWidget(MaterialApp(home: CommonPlayerScreen(sport: data.sports['football']!, seed: 3, intro: false)));
    await t.tap(teamCards().first);
    await t.pump();
    expect(find.byType(HiddenCrest), findsNWidgets(4));
    expect(find.text('Senin seçimin:'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('kurulumdan maça geçilir', (t) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: CommonPlayerSetup(data: data)));
    await t.tap(find.byKey(const Key('sportRow')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('Tenis'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('BİP İLE KAPIŞ'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('VS'), findsOneWidget);
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('VS'), findsNothing);
    expect(find.text('SEN: TURNUVANI SEÇ'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  for (final w in [320.0, 390.0]) {
    testWidgets('kurulumun her seçeneği $w genişlikte sığar', (t) async {
      t.view.physicalSize = Size(w, 1500);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(home: CommonPlayerSetup(data: data)));
      for (final x in ['ONLINE', 'Oda kur', 'Kodla gir', 'AYNI TELEFON', 'BOT', 'Yazarak']) {
        await t.tap(find.text(x));
        await t.pump(const Duration(milliseconds: 300));
        expect(t.takeException(), isNull, reason: x);
      }
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('kurulum küçük telefonda da kaydırmadan tek ekrana sığar', (t) async {
    t.view.physicalSize = const Size(375, 667);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: CommonPlayerSetup(data: data)));
    for (final x in ['ONLINE', 'AYNI TELEFON', 'BOT']) {
      await t.tap(find.text(x));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      final s = t.state<ScrollableState>(find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
      expect(s.position.maxScrollExtent, 0, reason: x);
    }
    await t.pumpWidget(const SizedBox());
  });
}
