import 'dart:math';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/core/ads.dart';
import 'package:emu_acik_artirma/core/missions.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/match/tournament_screen.dart';
import 'package:emu_acik_artirma/widgets/ad_offer.dart';
import 'package:emu_acik_artirma/widgets/progress_cards.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

MatchTeam _team(String n) => MatchTeam(
  name: n,
  color: Colors.red,
  formation: Formation.all.first,
  items: [
    for (var i = 0; i < 5; i++)
      Item(id: '$n$i', categoryId: 'x', name: '$n$i', description: '', hint: '', scores: const {'quality': 5, 'attack': 5, 'defense': 5, 'form': 5}),
  ],
);

void main() {
  final ads = Ads.instance;
  final w = Wallet.instance;
  var adOk = true;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    adOk = true;
    Ads.fakeWatch = () async => adOk;
  });
  tearDown(() => Ads.fakeWatch = null);

  test('günlük sınır; yarıda kalan reklam hak düşürmez ve ödül vermez', () async {
    var n = 0;
    adOk = false;
    expect(await ads.watchFor(AdSlot.trial, () => n++), isFalse);
    expect(ads.left(AdSlot.trial), 2);
    adOk = true;
    for (var i = 0; i < 4; i++) {
      await ads.watchFor(AdSlot.trial, () => n++);
    }
    expect(n, 2);
  });

  test('Pro: reklamsız haklar verilir, elmas reklamları çıkmaz', () async {
    Ads.fakeWatch = () async => fail('Pro oyuncuya reklam gösterildi');
    w.proUntil = DateTime.now().add(const Duration(days: 1));
    var n = 0;
    expect(await ads.watchFor(AdSlot.swap, () => n++), isTrue);
    expect(n, 1);
    expect(ads.canOffer(AdSlot.gems), isFalse);
    expect(ads.canOffer(AdSlot.mission), isFalse);
  });

  test('karakter denemesi: seçili görünür ama sahip olunmaz, bitince eskisi gelir', () {
    final c = characters.firstWhere((x) => w.canTry(x));
    final old = w.selected;
    w.startTrial(c);
    expect(w.selected, c.id);
    expect(w.owns(c.id), isFalse);
    w.endTrial();
    expect(w.selected, old);
  });

  test('görev değişir, günde bir kez; 2 kat ödül', () {
    final m = Missions.instance;
    final before = m.today();
    m.swap(before[1], Random(1));
    final after = m.today();
    expect(after[1].id, isNot(before[1].id));
    expect([after[0].id, after[2].id], [before[0].id, before[2].id]);
    expect(after.map((x) => x.event).toSet().length, 3);
    expect(after.any(m.canSwap), isFalse);
    for (var i = 0; i < 5; i++) {
      m.onMatch(won: true, sport: true, kind: 'bots');
    }
    final x = m.today().firstWhere(m.canClaim);
    final g = w.gems;
    m.claim(x, doubled: true);
    m.claim(x, doubled: true);
    expect(w.gems, g + x.gems * 2);
  });

  testWidgets('görev kartı: ödülde reklam önerilir, izlenince 2 katı gelir', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (var i = 0; i < 5; i++) {
      Missions.instance.onMatch(won: true, sport: true, kind: 'bots');
    }
    final x = Missions.instance.today().firstWhere(Missions.instance.canClaim);
    final g = w.gems;
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: MissionsCard()))));
    await t.tap(find.text('AL ${x.gems}').first);
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('REKLAM İZLE, ${x.gems * 2} ELMAS AL'));
    await t.pump(const Duration(milliseconds: 400));
    expect(w.gems, g + x.gems * 2);
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 3));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('elmas yetmeyince reklam önerilir; eksik çoksa yalnız uyarı', (t) async {
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) { ctx = c; return const SizedBox(); }))));
    showGemShort(ctx, w.gems + 100);
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(AdButton), findsNothing);
    final need = w.gems + 5;
    showGemShort(ctx, need);
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byType(AdButton));
    await t.pump(const Duration(milliseconds: 400));
    expect(w.gems, need + 5);
    await t.pump(const Duration(seconds: 3));
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('kupada ikinci şans: kaybedilen maç bir kez tekrar oynanır', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    var played = 0;
    final places = <int>[];
    await t.pumpWidget(MaterialApp(
      home: TournamentScreen(
        teams: [_team('Sen'), _team('A'), _team('B')],
        human: 0,
        order: const [0, 1, 2],
        secondChance: true,
        play: (_, _, _, _, _) async {
          played++;
          return (0, 2);
        },
        onFinished: places.add,
      ),
    ));
    await t.pump(const Duration(seconds: 6));
    await t.pump();
    await t.tap(find.text('Turnuvaya başla'));
    await t.pump();
    Future<void> play() async {
      await t.tap(find.textContaining('Maçı oyna'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
    }

    await play();
    expect(places, isEmpty);
    await t.tap(find.text('REKLAM İZLE, TEKRAR OYNA'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(places, isEmpty);
    await play();
    expect(find.text('REKLAM İZLE, TEKRAR OYNA'), findsNothing);
    expect(played, 2);
    expect(places, [2]);
  });
}
