// Ortak Oyuncu çevrimiçi: eşleşme, iki telefonun eşlenmesi, adil "ilk basan".
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/modes/common_player.dart';
import 'package:emu_acik_artirma/modes/common_player_online.dart';
import 'package:emu_acik_artirma/modes/common_player_screen.dart';
import 'package:emu_acik_artirma/modes/common_player_setup.dart';
import 'package:emu_acik_artirma/online/invite_links.dart';
import 'package:emu_acik_artirma/online/match_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Mesajları [delay] tık geciktiren, bir kısmını düşüren sahte hat.
class Wire {
  Wire({this.delay = 2, this.loss = 0});
  final int delay;
  final double loss;
  final rng = Random(9);
  int now = 0;
  final _q = <(int, void Function())>[];
  late final host = FakeLink(this, true), guest = FakeLink(this, false);

  void post(Map<String, dynamic> m, void Function(Map<String, dynamic>) to) {
    if (rng.nextDouble() < loss) return;
    final raw = jsonEncode(m); // ağdaki gibi: yalnız JSON geçer
    _q.add((now + delay, () => to(jsonDecode(raw) as Map<String, dynamic>)));
  }

  void step() {
    now++;
    for (final e in _q.where((e) => e.$1 <= now).toList()) {
      _q.remove(e);
      e.$2();
    }
  }
}

class FakeLink extends MatchLink {
  FakeLink(this.wire, bool host) : super(matchId: 'x', host: host) {
    connected = true;
    rtt = 200;
  }
  final Wire wire;

  @override
  Future<void> open() async => started = true;
  @override
  Future<void> close() async {}
  @override
  void sendState(Map<String, dynamic> s) => wire.post(s, (m) {
    wire.guest.lastPeer = DateTime.now();
    wire.guest.onState?.call(m);
  });
  @override
  void sendInput(Map<String, dynamic> i) => wire.post(i, (m) {
    wire.host.lastPeer = DateTime.now();
    wire.host.input = m;
  });
}

void main() {
  late CommonData data;
  setUp(() async {
    SharedPreferences.setMockInitialValues({'nickname': 'Deniz'});
    await AppSettings.init();
    Sfx.disabled = true;
    data = CommonData.parse(File(CommonData.asset).readAsStringSync());
  });

  (Wire, CommonDuel, CommonDuel) pair({int delay = 2, double loss = 0, bool typed = false}) {
    final w = Wire(delay: delay, loss: loss);
    w.host.started = w.guest.started = true;
    CommonDuel d(MatchLink l) => CommonDuel(
      link: l,
      sport: data.sports['football']!,
      typed: typed,
      target: 3,
      rival: DuelRival.from(const {}),
      card: const {'nm': 'Deniz'},
      rng: Random(2),
    );
    return (w, d(w.host), d(w.guest));
  }

  void run(Wire w, CommonDuel a, CommonDuel b, int ticks) {
    for (var i = 0; i < ticks; i++) {
      a.tick(0.05);
      b.tick(0.05);
      w.step();
    }
  }

  void until(Wire w, CommonDuel a, CommonDuel b, CommonPhase p) {
    for (var i = 0; i < 800 && !(a.m.phase == p && b.m.phase == p); i++) {
      run(w, a, b, 1);
    }
    expect((a.m.phase, b.m.phase), (p, p));
  }

  test('rastgele arama: iki kişi aynı kodda, biri host olarak buluşur', () {
    final got = <String, (String, bool)>{};
    final all = <DuelSeeker>[];
    DuelSeeker make(String id, {bool Function(String)? blocked}) {
      final s = DuelSeeker(
        id: id,
        user: 'u$id',
        blocked: blocked,
        send: (e, p) {
          for (final o in [...all]) {
            if (o.id != id) o.receive(e, p);
          }
        },
        onMatch: (c, h) => got[id] = (c, h),
      );
      all.add(s);
      return s;
    }

    for (final id in ['c', 'a', 'd', 'b']) {
      make(id);
    }
    for (var i = 0; i < 12; i++) {
      for (final s in all) {
        s.tick();
      }
    }
    expect(got.length, 4);
    final rooms = <String, List<bool>>{};
    for (final (c, h) in got.values) {
      rooms.putIfAbsent(c, () => []).add(h);
    }
    expect(rooms.length, 2);
    expect(rooms.values.every((r) => r.length == 2 && r.contains(true) && r.contains(false)), isTrue);

    all.clear();
    got.clear();
    make('a', blocked: (u) => u == 'ub');
    make('b');
    for (var i = 0; i < 6; i++) {
      for (final s in all) {
        s.tick();
      }
    }
    expect(got, isEmpty, reason: 'engellenen kişiyle eşleşmez');
  });

  for (final loss in [0.0, 0.3]) {
    test('tam maç iki telefonda aynı biter (kayıp %${(loss * 100).round()})', () {
      final (w, a, b) = pair(loss: loss, delay: 3);
      run(w, a, b, 20);
      var guard = 0;
      while (a.m.phase != CommonPhase.over && guard++ < 12) {
        until(w, a, b, CommonPhase.pickFirst);
        expect(a.m.picker, 1 - b.m.picker);
        (a.m.picker == 0 ? a : b).pick((a.m.picker == 0 ? a : b).m.offer.first);
        until(w, a, b, CommonPhase.pickSecond);
        (a.m.picker == 0 ? a : b).pick((a.m.picker == 0 ? a : b).m.offer.first);
        until(w, a, b, CommonPhase.buzz);
        expect((a.m.teamA, a.m.teamB), (b.m.teamA, b.m.teamB));
        expect(b.m.options, isEmpty, reason: 'şıklar basmadan misafire gitmez');
        b.buzz();
        until(w, a, b, CommonPhase.answer);
        expect((a.m.turn, b.m.turn), (1, 0));
        b.choose(b.m.options.firstWhere((o) => o.teams.containsAll([b.m.teamA, b.m.teamB])));
        until(w, a, b, CommonPhase.reveal);
        for (var i = 0; i < 400 && a.m.phase == CommonPhase.reveal; i++) {
          run(w, a, b, 1);
        }
        run(w, a, b, 30);
      }
      expect(a.m.score, [0, 3]);
      expect(b.m.score, [3, 0]);
      expect(b.m.phase, CommonPhase.over);
    });
  }

  test('gecikmeye rağmen kendi ekranında daha çabuk basan kazanır', () {
    for (final (guestFirst, ticks) in [(true, 4), (false, 4)]) {
      final (w, a, b) = pair(delay: 3);
      for (var i = 0; i < 2000 && a.m.phase != CommonPhase.buzz; i++) {
        run(w, a, b, 1); // seçim süreleri dolar, takımlar kendiliğinden seçilir
      }
      var hostT = 0, guestT = 0, done = 0;
      final hostAt = guestFirst ? 10 : 6, guestAt = guestFirst ? 10 - ticks : 6 + ticks;
      for (var i = 0; i < 60 && done < 2; i++) {
        if (a.m.phase == CommonPhase.buzz && ++hostT == hostAt) {
          a.buzz();
          done++;
        }
        if (b.m.phase == CommonPhase.buzz && ++guestT == guestAt) {
          b.buzz();
          done++;
        }
        run(w, a, b, 1);
      }
      until(w, a, b, CommonPhase.answer);
      expect(a.m.turn, guestFirst ? 1 : 0);
    }
  });

  test('davet: bağlantı koda döner, kod Ortak Oyuncu odası diye tanınır', () {
    for (var i = 0; i < 200; i++) {
      final c = newDuelCode(Random(i));
      expect(isDuelCode(c), isTrue);
      final link = duelInviteText(c).split('\n').last;
      expect(InviteLinks.codeFrom(Uri.parse(link)), c);
      expect(isDuelCode('${c.substring(0, 4)}${c[4] == 'A' ? 'B' : 'A'}'), isFalse);
    }
    expect(isDuelCode('ABC'), isFalse);
  });

  test('uydurma mesajlar maçı bozmaz', () {
    final (w, a, b) = pair();
    run(w, a, b, 5);
    final step = a.m.step;
    for (final v in [null, 'x', -1, 9999, 1.5, const []]) {
      for (final act in ['pick', 'choose', 'type', 'buzz', 'deal']) {
        a.link.input = {'q': 1 << 20, 'st': a.m.step, 'a': act, 'v': v};
        a.tick(0.05);
      }
    }
    expect(a.m.step, step);
    b.link.onState!({'ph': 99, 'st': 1});
    expect(b.m.phase, CommonPhase.pickFirst);
    expect(DuelRival.from({'nm': 'orospu', 'ch': 7}).name, 'Rakip');
  });

  testWidgets('oda kur + kodla gir: bekleme salonundan maça, rakip çıkınca kazanırsın', (t) async {
    t.view.physicalSize = const Size(800, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final w = Wire(delay: 1);
    Widget phone(Key k, bool host) => Expanded(
      child: MaterialApp(
        key: k,
        home: CommonLobbyScreen(
          data: data,
          // Misafir başka spor seçmiş olsa da odanınki geçerlidir.
          sport: data.sports[host ? 'basketball' : 'tennis']!,
          typed: false,
          target: 5,
          create: host,
          code: host ? null : 'ABCDE',
          makeLink: (c, {required host}) => host ? w.host : w.guest,
        ),
      ),
    );
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Row(children: [phone(const Key('a'), true), phone(const Key('b'), false)]),
    ));
    for (var i = 0; i < 100; i++) {
      w.step();
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(t.takeException(), isNull);
    final screens = t.widgetList<CommonPlayerScreen>(find.byType(CommonPlayerScreen)).toList();
    expect(screens.length, 2);
    expect(screens.every((s) => s.sport.id == 'basketball' && s.target == 5), isTrue);
    expect(find.text('Deniz'), findsWidgets);
    screens[1].duel!.close();
    for (var i = 0; i < 10; i++) {
      w.step();
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Rakip maçtan ayrıldı.'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
