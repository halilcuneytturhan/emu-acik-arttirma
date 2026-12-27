import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/match/match_audio.dart';
import 'package:emu_acik_artirma/match/motor_match.dart';
import 'package:emu_acik_artirma/match/vehicles3d.dart';
import 'package:emu_acik_artirma/match/vehicle_look.dart' show VehicleLook;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MatchTeam team(String n, int v, Color c) => MatchTeam(
  name: n,
  color: c,
  formation: Formation.all.first,
  arena: true,
  items: [
    for (var i = 0; i < 5; i++)
      Item(id: '$n$i', categoryId: 'motorsport_stars', name: '$n $i', description: '', hint: '', scores: {'hiz': v, 'zeka': v, 'sampiyonluk': v}),
  ],
);

MatchTeam _named(String n, Color c, List<String> names) => MatchTeam(
  name: n,
  color: c,
  formation: Formation.all.first,
  arena: true,
  items: [
    for (final (i, x) in names.indexed) Item(id: x, categoryId: 'motorsport_stars', name: x, description: '', hint: '', scores: {'hiz': 5 + i, 'zeka': 9 - i, 'sampiyonluk': 6}),
  ],
);

/// Farklı boydaki araçlardan kadrolar: F1, motosiklet, klasik, otomobil, arazi.
final grids = <String, (MatchTeam, MatchTeam)>{
  for (final (k, a, b) in [
    ('f1', ['Lewis Hamilton', 'Charles Leclerc', 'Lando Norris', 'Niki Lauda', 'Alain Prost'], ['Ayrton Senna', 'Max Verstappen', 'Oscar Piastri', 'Nico Rosberg', 'Damon Hill']),
    ('karışık', ['Lewis Hamilton', 'Valentino Rossi', 'Sébastien Loeb', 'Jim Clark', 'Lando Norris'], ['Ayrton Senna', 'Marc Márquez', 'Max Verstappen', 'Juan Manuel Fangio', 'Charles Leclerc']),
    ('garaj', ['Ford Mustang GT', 'Range Rover', 'Volkswagen Beetle', 'BMW M3', 'Mazda MX-5'], ['Rolls-Royce Phantom', 'Jeep Wrangler Rubicon', 'Tesla Model S Plaid', 'Cadillac Eldorado (1959)', 'Audi R8']),
    ('arazi', ['Monster truck', 'Kamp karavanı (4x4)', 'At', 'Helikopter', 'Pickup (çift kabin)'], ['Buzkıran gemi', 'Unimog', 'Katamaran', 'Deve kervanı', 'Paletli kar aracı']),
  ])
    k: (_named('A', Colors.red, a), _named('B', Colors.blue, b)),
};

void main() {
  for (final MapEntry(key: name, value: (a, b)) in grids.entries) {
    test('10 araç iç içe geçmez, takılmaz, yarış biter: $name', () {
      for (var layout = 0; layout < 4; layout++) {
        for (var seed = 1; seed <= 3; seed++) {
          final r = debugMotorContact(a, b, seed: seed, layout: layout);
          final why = '$name parkur $layout seed $seed: $r';
          if (const bool.fromEnvironment('LOG')) debugPrint(why);
          expect(r.overlap, lessThan(0.02), reason: why);
          expect(r.stuck, lessThan(3), reason: why);
          expect(r.outside, lessThan(0.01), reason: why);
          expect(r.finished, greaterThanOrEqualTo(1), reason: why);
          expect(r.time, lessThan(80), reason: why);
          expect(r.lap, greaterThan(2.7), reason: 'botlar geride kalmasın: $why');
          expect(r.passes, greaterThan(3), reason: why);
          expect(r.jump, lessThan(0.5), reason: why);
          expect(r.shake, lessThan(20), reason: why);
        }
      }
    });
  }

  testWidgets('Çarpışma ölçüsü çizilen araçla aynı', (t) async {
    final cats = jsonDecode(File('assets/data/catalog.json').readAsStringSync())['categories'] as List;
    // Pervane, kanat, balon ve kürek gövdeden geniştir; bunlar sayılmaz.
    const wide = {'heli', 'plane', 'gyro', 'paramotor', 'balloon', 'icebreaker', 'kano'};
    await t.runAsync(() async {
      for (final c in cats.where((c) => const {'motorsport_stars', 'dream_garage', 'classic_cars', 'all_terrain'}.contains(c['id']))) {
        for (final i in c['items'] as List) {
          final look = VehicleLook.forName(i['name'] as String, Colors.blue);
          if (wide.contains(look.feats.firstOrNull)) continue;
          final rec = ui.PictureRecorder();
          paintVehicleTop(Canvas(rec), 120, 120, 10, look);
          final img = await rec.endRecording().toImage(240, 240);
          final d = (await img.toByteData())!;
          var top = 240, bottom = 0, right = 0;
          for (var y = 0; y < 240; y++) {
            for (var x = 0; x < 240; x++) {
              if (d.getUint8((y * 240 + x) * 4 + 3) < 250) continue; // gölge ve su
              top = min(top, y);
              bottom = max(bottom, y + 1);
              right = max(right, x + 1);
            }
          }
          img.dispose();
          final f = vehicleFootprint(look);
          expect(f.front, closeTo((120 - top) / 10, 0.45), reason: '${i['name']} burun');
          expect(f.back, closeTo((bottom - 120) / 10, 0.45), reason: '${i['name']} kuyruk');
          expect(f.half, closeTo((right - 120) / 10, 0.45), reason: '${i['name']} en');
        }
      }
    });
  });

  test('Pistte duran araç kimseyi kilitlemez; misafirde de araçlar iç içe görünmez', () {
    for (var layout = 0; layout < 4; layout++) {
      final (a, b) = grids['karışık']!;
      final r = debugMotorContact(a, b, layout: layout, drive: false, guest: true);
      if (const bool.fromEnvironment('LOG')) debugPrint('duran $layout $r');
      expect(r.overlap, lessThan(0.02), reason: '$layout $r');
      expect(r.stuck, lessThan(5), reason: '$layout $r');
      expect(r.finished, greaterThanOrEqualTo(7), reason: '$layout $r');
    }
  });

  test('Yarış biter, 10 aracın puanı dağıtılır, oynayan eşit güçte kazanabilir', () {
    var myWins = 0, rivalScored = 0;
    for (var seed = 0; seed < 10; seed++) {
      final (a, b) = debugMotorRun(team('A', 7, Colors.red), team('B', 7, Colors.blue), seed: seed);
      expect(a + b, 101, reason: 'F1 puanlarının toplamı');
      if (a > b) myWins++;
      if (b > 30) rivalScored++;
    }
    expect(myWins, greaterThanOrEqualTo(2));
    expect(rivalScored, greaterThanOrEqualTo(5));
  });

  test('Güçlü kadro çoğunlukla kazanır', () {
    var strong = 0;
    for (var seed = 0; seed < 10; seed++) {
      final (a, b) = debugMotorRun(team('A', 9, Colors.red), team('B', 4, Colors.blue), seed: seed);
      if (a > b) strong++;
    }
    expect(strong, greaterThanOrEqualTo(7));
  });

  test('Çevrimiçi motor: misafir aracını hostta sürer, iki telefon aynı puanı görür', () {
    final (h, g, t) = debugMotorOnline(team('H', 7, Colors.red), team('G', 7, Colors.blue));
    expect(g, h);
    expect(t, isNotNull); // misafirin aracı yarışı bitirdi
    final (h2, g2, t2) = debugMotorOnline(team('H', 7, Colors.red), team('G', 7, Colors.blue), drive: false);
    expect(g2, h2);
    expect(t2, isNull); // sürülmeyen araç bitiremez: girdi gerçekten hosta gidiyor
  });

  test('Teke tek: pistte yalnız iki araç, skor 1-0; eski sürümle 10 araca uyar', () {
    for (final (a, b) in grids.values) {
      final r = debugMotorDuel(a, b);
      expect(r.cars, 2);
      expect(r.score.$1 + r.score.$2, 1);
      expect(r.crash, lessThanOrEqualTo(2), reason: 'çarpma sesi üst üste binmesin');
      expect(r.oldHost, 10);
      expect(r.newHost, 2);
    }
  });

  test('Motor sesi: devirler arasında pürüzsüz geçer, ses kaybolmaz', () {
    for (var v = 0.0; v <= 1; v += 0.05) {
      final m = MatchAudio.engineMix(v);
      expect(m.fold(0.0, (t, x) => t + x * x), closeTo(1, 0.001));
    }
    for (final n in ['engine_low', 'engine_mid', 'engine_high']) {
      expect(File('assets/sfx/$n.wav').existsSync(), isTrue);
    }
  });
}
