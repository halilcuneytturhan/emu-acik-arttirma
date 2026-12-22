import 'dart:math';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/action_match.dart';
import 'package:emu_acik_artirma/match/archery_match.dart';
import 'package:emu_acik_artirma/match/athletics_match.dart';
import 'package:emu_acik_artirma/match/basketball_match.dart';
import 'package:emu_acik_artirma/match/combat_match.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/match/motor_match.dart';
import 'package:emu_acik_artirma/match/swimming_match.dart';
import 'package:emu_acik_artirma/match/tennis_match.dart';
import 'package:emu_acik_artirma/match/view3d.dart';
import 'package:emu_acik_artirma/widgets/game_joystick.dart';
import 'package:emu_acik_artirma/widgets/joy_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

MatchTeam _team(String n, Color c) => MatchTeam(
  name: n,
  color: c,
  formation: Formation.all.first,
  items: [
    for (var i = 0; i < 5; i++) Item(id: '$n$i', categoryId: 'x', name: '$n $i', description: '', hint: '', scores: const {'a': 7, 'b': 7, 'c': 7, 'd': 7}),
  ],
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    Sfx.disabled = true;
  });
  tearDown(() => JoySettings.view3d = true);

  final cams = [
    for (final size in const [Size(390, 844), Size(844, 390)]) CamRig().broadcast(size, target: const Offset(12, 20), span: 32, landSpan: 66),
    CamRig().chase(const Size(390, 844), target: const Offset(20, 30), heading: 0.7, dist: 11, focal: 430, bounds: field3d),
  ];

  test('Ekrandan yere geri dönüş aynı noktayı verir', () {
    for (final cam in cams) {
      for (final p in const [Offset(20, 30), Offset(25, 33), Offset(22, 36)]) {
        expect((cam.toGround(cam.at(p)) - p).distance, lessThan(0.01));
      }
    }
  });

  test('Zemin matrisi ile nokta izdüşümü aynı yere düşer', () {
    for (final cam in cams) {
      for (final (x, y, z) in [(22.0, 33.0, 0.0), (24.0, 36.0, 1.5)]) {
        final m = Matrix4.fromFloat64List(cam.plane((0, 0, z), (1, 0, 0), (0, 1, 0)));
        final got = MatrixUtils.transformPoint(m, Offset(x, y));
        expect((got - cam.at(Offset(x, y), z)).distance, lessThan(0.01));
      }
    }
  });

  test('Uzaktaki küçük, yakındaki büyük; yüksek olan ekranda yukarıda', () {
    final cam = cams.first;
    expect(cam.scaleAt(const Offset(20, 5)), lessThan(cam.scaleAt(const Offset(20, 50))));
    expect(cam.at(const Offset(20, 30), 3).dy, lessThan(cam.at(const Offset(20, 30)).dy));
  });

  test('Yatayda joystick yönü ekrandaki yönle örtüşür: sağ = hücum (y azalır)', () {
    final cam = cams[1];
    expect(cam.dirAt(const Offset(20, 30), const Offset(0, -1)).dx, greaterThan(0.9));
    expect(cam.dirAt(const Offset(20, 30), const Offset(1, 0)).dy, greaterThan(0.9));
  });

  test('Motor takip kamerası: ileri itiş düz, yan itiş o tarafa, aşağı çekiş fren', () {
    final f = chaseSteer(const Offset(0, -1), 0.5);
    expect(atan2(f.dy, f.dx), closeTo(0.5, 0.001));
    final r = chaseSteer(const Offset(0.7, -0.7), 0.5);
    expect(atan2(r.dy, r.dx), greaterThan(0.6));
    expect(chaseBrake(const Offset(0, 0.9)), isTrue);
    expect(chaseSteer(const Offset(0, 0.9), 0), Offset.zero);
  });

  test('Takip kamerasıyla süren oyuncu pistte kalır', () {
    for (var seed = 0; seed < 6; seed++) {
      for (final shaky in [0.0, 0.35]) {
        final (pts, off, swings) = debugMotorChase(_team('A', Colors.red), _team('B', Colors.blue), seed: seed, shaky: shaky);
        if (const bool.fromEnvironment('LOG')) debugPrint('sürüş $seed $shaky: $pts pist dışı $off savrulma $swings');
        expect(pts.$1 + pts.$2, 101);
        expect(off, lessThan(0.1));
        expect(swings, lessThan(0.6), reason: 'araç sağa sola savrulmasın');
      }
    }
  });

  test('Motor: kısa itip bırakınca araç ters yöne savrulmaz', () {
    final (turned, back) = debugMotorFlick(_team('A', Colors.red), _team('B', Colors.blue));
    if (const bool.fromEnvironment('LOG')) debugPrint('itiş $turned geri $back');
    expect(turned, inInclusiveRange(0.05, 0.6));
    expect(back, lessThan(0.05));
  });

  test('Joystick ince ayarı: ortada ölü, uçta tam, arada yumuşak', () {
    expect(JoySettings.fine(0.05), 0);
    expect(JoySettings.fine(-1), -1);
    expect(JoySettings.fine(0.4), lessThan(0.25));
    expect(JoySettings.fine2(const Offset(0, 1)), const Offset(0, 1));
  });

  final a = _team('Sen', const Color(0xFFE6B53A)), b = _team('Bot', const Color(0xFFD7262E));
  final screens = <String, Widget Function()>{
    'futbol': () => FootballMatchScreen(me: a, rival: b),
    'basketbol': () => BasketballMatchScreen(me: a, rival: b),
    'tenis': () => TennisMatchScreen(me: a, rival: b),
    'voleybol': () => TennisMatchScreen(me: a, rival: b, volley: true),
    'masa tenisi': () => TennisMatchScreen(me: a, rival: b, table: true),
    'dövüş': () => CombatMatchScreen(me: a, rival: b),
    'motor': () => MotorMatchScreen(me: a, rival: b),
    'off-road': () => MotorMatchScreen(me: a, rival: b, dirt: true),
    'yüzme': () => SwimmingMatchScreen(me: a, rival: b),
    'deniz': () => SwimmingMatchScreen(me: a, rival: b, sea: true),
    'kürek': () => SwimmingMatchScreen(me: a, rival: b, rowing: true),
    for (final t in RaceTheme.values) 'yarış ${t.name}': () => AthleticsMatchScreen(me: a, rival: b, theme: t),
    for (final s in ActSport.values) 'dal ${s.name}': () => ActionMatchScreen(sport: s, me: a, rival: b, seed: 1),
    for (final s in AimSport.values) 'atış ${s.name}': () => ArcheryMatchScreen(me: a, rival: b, sport: s),
  };
  for (final MapEntry(key: name, value: make) in screens.entries) {
    testWidgets('$name: 3B ve 2B, dikey ve yatay çizilir', (t) async {
      addTearDown(t.view.reset);
      t.view.devicePixelRatio = 1;
      for (final three in [true, false]) {
        JoySettings.view3d = three;
        for (final size in const [Size(390, 844), Size(844, 390)]) {
          t.view.physicalSize = size;
          await t.pumpWidget(MaterialApp(home: Material(child: make())));
          for (var i = 0; i < 50; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          expect(t.takeException(), isNull, reason: '$three $size');
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 3));
        }
      }
    });
  }

  testWidgets('Yazı çıkıp kaybolurken basılı joystick kopmaz', (t) async {
    for (final make in [screens['motor']!, screens['dövüş']!, screens['basketbol']!, screens['tenis']!, screens['atış archery']!]) {
      await t.pumpWidget(MaterialApp(home: Material(child: make())));
      await t.pump(const Duration(milliseconds: 100));
      final first = t.state(find.byType(GameJoystick));
      for (var i = 0; i < 100; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(identical(t.state(find.byType(GameJoystick)), first), isTrue);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    }
  });

  test('Mesh3D kameranın arkasını kırpar', () {
    final m = Mesh3D(cams.last)..ground(const Rect.fromLTWH(-100, -100, 300, 300), Colors.green);
    final rec = ui.PictureRecorder();
    m.flush(Canvas(rec));
    rec.endRecording().dispose();
  });
}
