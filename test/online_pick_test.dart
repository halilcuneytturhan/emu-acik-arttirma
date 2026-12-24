// Çevrimiçi dövüşte iki telefon da kendi dövüşçüsünü seçer.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/combat_match.dart';
import 'package:emu_acik_artirma/match/combat_pick.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/online/match_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Link extends MatchLink {
  _Link(bool host) : super(matchId: 'x', host: host) {
    connected = true;
  }
  late _Link peer;

  /// Eski sürüm: seçimini göndermez.
  bool old = false;
  Map<String, dynamic>? last;

  @override
  Future<void> open() async => started = true;
  @override
  Future<void> close() async {}
  Map<String, dynamic> _out(Map<String, dynamic> m) => last = old ? ({...m}..remove('pk')) : m;
  @override
  void sendState(Map<String, dynamic> s) => peer.onState?.call(_out(s));
  @override
  void sendInput(Map<String, dynamic> i) => peer.input = _out(i);
}

MatchTeam _team(String n, Color c) => MatchTeam(
  name: n,
  color: c,
  formation: Formation.all.first,
  arena: true,
  items: [
    for (var i = 0; i < 4; i++)
      Item(id: '$n$i', categoryId: 'boxing_stars', name: '$n Boksör$i', description: '', hint: '', role: 'Boks', scores: {'guc': 9 - i, 'ceviklik': 7, 'dayaniklilik': 7}),
  ],
);

void main() {
  final a = _team('Ali', Colors.red), b = _team('Veli', Colors.blue);

  Future<(_Link, _Link)> open(WidgetTester t, {bool oldHost = false, bool oldGuest = false}) async {
    Sfx.disabled = true;
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1000, 900);
    addTearDown(t.view.reset);
    final h = _Link(true)..old = oldHost, g = _Link(false)..old = oldGuest;
    h.peer = g;
    g.peer = h;
    Widget phone(Key k, MatchTeam me, MatchTeam rival, MatchLink l) => Expanded(
      key: k,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(500, 900)),
        child: ClipRect(child: CombatMatchScreen(me: me, rival: rival, link: l)),
      ),
    );
    await t.pumpWidget(MaterialApp(theme: ThemeData(fontFamily: 'Inter', brightness: Brightness.dark), home: RepaintBoundary(key: const Key('shot'), child: Row(children: [phone(const Key('h'), a, b, h), phone(const Key('g'), b, a, g)]))));
    return (h, g);
  }

  Future<void> run(WidgetTester t, (_Link, _Link) l, int ms) async {
    for (var i = 0; i < ms; i += 50) {
      l.$1.lastPeer = l.$2.lastPeer = DateTime.now();
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> snap(WidgetTester t, String name) async {
    final dir = Platform.environment['SHOT_DIR'];
    if (dir == null) return;
    await t.runAsync(() async {
      final f = FontLoader('Inter');
      for (final w in [700, 800, 900]) {
        f.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Inter-$w.ttf').readAsBytesSync())));
      }
      await f.load();
    });
    await t.pump();
    await t.runAsync(() async {
      final img = await t.renderObject<RenderRepaintBoundary>(find.byKey(const Key('shot'))).toImage();
      File('$dir/$name.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }

  Finder on(String phone, Finder f) => find.descendant(of: find.byKey(Key(phone)), matching: f);

  testWidgets('iki telefon da kendi seçtiği dövüşçüyle ringe çıkar', (t) async {
    final l = await open(t);
    await run(t, l, 300);
    expect(find.byType(OnlineFighterPick), findsNWidgets(2));
    await t.tap(on('h', find.text('Ali Boksör2')));
    await run(t, l, 300);
    await snap(t, 'secim');
    // Kuran seçti, arkadaşını bekler; arkadaşı ne seçildiğini görmez.
    expect(on('h', find.text('Veli seçiyor…')), findsOneWidget);
    expect(on('g', find.text('Ali Boksör2')), findsNothing);
    await t.tap(on('g', find.text('Veli Boksör3')));
    await run(t, l, 400);
    expect(find.byType(OnlineFighterPick), findsNothing);
    for (final p in ['h', 'g']) {
      expect(on(p, find.text('BOKSÖR2')), findsWidgets, reason: p);
      expect(on(p, find.text('BOKSÖR3')), findsWidgets, reason: p);
    }
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('seçmeyen süre dolunca en güçlüsüyle çıkar', (t) async {
    final l = await open(t);
    await run(t, l, 300);
    await t.tap(on('h', find.text('Ali Boksör1')));
    await run(t, l, 27000);
    expect(find.byType(OnlineFighterPick), findsNothing);
    expect(on('h', find.text('BOKSÖR0')), findsWidgets);
    expect(on('g', find.text('BOKSÖR1')), findsWidgets);
    await t.pumpWidget(const SizedBox());
  });

  for (final oldHost in [true, false]) {
    testWidgets('eski sürüm ${oldHost ? 'kurduysa' : 'katıldıysa'} beklenmez, en güçlüler çıkar', (t) async {
      final l = await open(t, oldHost: oldHost, oldGuest: !oldHost);
      await run(t, l, 600);
      expect(on(oldHost ? 'g' : 'h', find.byType(OnlineFighterPick)), findsNothing);
      expect(on(oldHost ? 'g' : 'h', find.text('BOKSÖR0')), findsWidgets);
      await t.pumpWidget(const SizedBox());
    });
  }
}
