// Uzaktan fotoğraf kapatma: kapatılan öğe fotoğrafsız, diğerleri aynen.
import 'dart:convert';
import 'dart:io';

import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/core/photo_block.dart';
import 'package:emu_acik_artirma/widgets/auction_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final cats = [for (final c in (jsonDecode(File('assets/data/catalog.json').readAsStringSync()) as Map)['categories'] as List) Category.fromJson(c as Map<String, dynamic>)];
  Item item(String id) => cats.expand((c) => c.items).firstWhere((i) => i.id == id);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => PhotoBlock.update(const []));

  test('kişi bütün kategorilerde, tek kategoride ya da kategori toptan kapanır', () async {
    expect(item('football_legends.lionel_messi').image, isNotNull);
    await PhotoBlock.update(['lionel_messi']);
    expect(item('football_legends.lionel_messi').image, isNull);
    expect(item('top_scorers.lionel_messi').image, isNull);
    expect(item('football_legends.pele').image, isNotNull);
    await PhotoBlock.update(['top_scorers.lionel_messi']);
    expect(item('football_legends.lionel_messi').image, isNotNull);
    expect(item('top_scorers.lionel_messi').image, isNull);
    await PhotoBlock.update(['football_legends.*']);
    expect(item('football_legends.pele').image, isNull);
    expect(item('top_scorers.pele').image, isNotNull);
  });

  test('liste telefonda kalır, geri açınca fotoğraf döner', () async {
    await PhotoBlock.update(['pele']);
    await PhotoBlock.load();
    expect(item('top_scorers.pele').image, isNull);
    await PhotoBlock.update(const []);
    await PhotoBlock.load();
    expect(item('top_scorers.pele').image, isNotNull);
  });

  testWidgets('kapatılan fotoğrafın yerine yedek kart çizilir', (t) async {
    final cat = cats.firstWhere((c) => c.id == 'football_legends'), it = item('football_legends.lionel_messi');
    Future<void> show() => t.pumpWidget(MaterialApp(home: Center(child: SizedBox(width: 200, height: 200, child: LotArt(key: UniqueKey(), item: it, category: cat, mystery: false)))));
    await PhotoBlock.update(['lionel_messi']);
    await show();
    expect(t.takeException(), isNull);
    expect(find.byWidgetPredicate((w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName.contains('messi')), findsNothing);
    await PhotoBlock.update(const []);
    await show();
    expect(find.byWidgetPredicate((w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName.contains('messi')), findsWidgets);
  });
}
