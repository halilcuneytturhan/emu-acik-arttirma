import 'dart:convert';
import 'dart:io';

import 'package:emu_acik_artirma/match/car_specs.dart';
import 'package:emu_acik_artirma/match/crafts3d.dart';
import 'package:emu_acik_artirma/match/creatures.dart';
import 'package:emu_acik_artirma/match/player_look.dart';
import 'package:emu_acik_artirma/screens/result_screen.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/match/vehicle_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Kataloğa yeni kart eklenince oyunda yanlış araç, hayvan ya da yüzle
/// çıkmasın: her kartın kendi görünümü olmalı.
void main() {
  final cats = {for (final c in jsonDecode(File('assets/data/catalog.json').readAsStringSync())['categories'] as List) c['id'] as String: c as Map<String, dynamic>};
  List<String> names(String id) => [for (final i in cats[id]!['items'] as List) i['name'] as String];

  test('her otomobil kartının kendi gövdesi var', () {
    for (final id in ['dream_garage', 'classic_cars']) {
      for (final n in names(id)) {
        final v = VehicleLook.forName(n, Colors.blue);
        expect(v.model, n.toLowerCase(), reason: '$n genel araçla çiziliyor');
      }
    }
    for (final e in carSpecs.entries) {
      final c = e.value;
      expect(c.l, inInclusiveRange(2.5, 6.2), reason: e.key);
      for (final p in [c.body, c.cab]) {
        for (var i = 1; i < p.length; i++) {
          expect(p[i].$1, greaterThan(p[i - 1].$1), reason: '${e.key} profil sırası');
        }
      }
    }
  });

  test('her arazi aracı kendi biçiminde', () {
    final seen = <String>{};
    for (final n in names('all_terrain')) {
      final v = VehicleLook.forName(n, Colors.blue);
      final key = v.model ?? v.feats.firstOrNull ?? '';
      expect(key, isNotEmpty, reason: '$n genel araçla çiziliyor');
      if (v.model == null) expect(craftKinds, contains(key));
      expect(seen.add(key), isTrue, reason: '$n başka bir kartla aynı çiziliyor');
    }
  });

  test('pilotların kendi rengi ve numarası var', () {
    for (final n in names('motorsport_stars')) {
      final a = VehicleLook.forName(n, const Color(0xFF123456)), b = VehicleLook.forName(n, const Color(0xFF654321));
      expect(a.body, b.body, reason: '$n takım renginde kalıyor');
      expect(a.number, isNotNull, reason: n);
    }
    expect(VehicleLook.forName('Casey Stoner', Colors.blue).type, VehicleKind.moto);
    expect(VehicleLook.forName('Colin McRae', Colors.blue).type, VehicleKind.rally);
  });

  test('hayvanlar tanınıyor', () {
    final fallback = CreatureLook.of('zzz bilinmeyen').accent;
    for (final id in ['fastest_animals', 'sky_rulers', 'sea_rulers']) {
      for (final n in names(id)) {
        final l = CreatureLook.of(n);
        expect(l.kind == CreatureKind.canine && l.accent == fallback, isFalse, reason: '$n köpek olarak çiziliyor');
        if (id == 'sky_rulers') expect(l.flies, isTrue, reason: n);
        if (id == 'sea_rulers') expect(l.aquatic || l.kind == CreatureKind.croc || l.kind == CreatureKind.turtle, isTrue, reason: n);
      }
    }
  });

  test('sporcuların yüzü elle tanımlı, kadınlarda sakal yok', () {
    for (final c in cats.values.where((c) => c['group'] == 'Futbol ve Spor' && !const {'football_clubs', 'national_teams', 'olympic_sports'}.contains(c['id']))) {
      for (final n in names(c['id'] as String)) {
        expect(PlayerLook.isKnown(n), isTrue, reason: '${c['id']}: $n yüzü rastgele');
      }
    }
    for (final n in ['Chris Evert', 'Coco Gauff', 'Zeynep Sönmez', 'Süreyya Ayhan', 'Merve Tuncel', 'Isabelle Haak', 'Serena Williams', 'Simone Biles']) {
      expect(PlayerLook.of(n).beard, Beard.none, reason: n);
    }
  });

  test('kano su sporu, snowboard kendi oyununda', () {
    Item c(String n) => Item(id: n, categoryId: 'olympic_sports', name: n, description: '', hint: '', scores: const {'thrill': 5});
    expect(olympicGame([c('Kano ve kayak')]), 'rowing');
    expect(olympicGame([c('Snowboard')]), 'snowboard');
    expect(olympicGame([c('Kayak (alp disiplini)')]), 'ski');
  });
}
