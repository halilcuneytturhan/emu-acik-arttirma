import 'dart:convert';

import 'package:flutter/services.dart';

import 'models.dart';

/// Kategori kataloğu: tek JSON dosyasından yüklenir.
class Catalog {
  Catalog(this.categories)
      : _byId = {for (final c in categories) c.id: c},
        _items = {
          for (final c in categories)
            for (final i in c.items) i.id: i,
        };

  final List<Category> categories;
  final Map<String, Category> _byId;
  final Map<String, Item> _items;

  Category? category(String id) => _byId[id];
  Item? item(String id) => _items[id];

  List<String> get groups {
    final seen = <String>[];
    for (final c in categories) {
      if (!seen.contains(c.group)) seen.add(c.group);
    }
    return seen;
  }

  static Catalog fromJsonString(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return Catalog((j['categories'] as List)
        .map((e) => Category.fromJson(e as Map<String, dynamic>))
        .toList());
  }

  static Future<Catalog> load() async =>
      fromJsonString(await rootBundle.loadString('assets/data/catalog.json'));
}
