import 'dart:convert';

import 'package:flutter/services.dart';

import '../app/theme.dart';
import 'models.dart';

/// Kategori kataloğu: tek JSON dosyasından yüklenir.
class Catalog {
  Catalog(this.categories, [List<CategoryGroup>? groupInfo])
    : groupInfo = groupInfo ?? _derive(categories),
      _byId = {for (final c in categories) c.id: c},
      _items = {
        for (final c in categories)
          for (final i in [...c.items, ...c.retired]) i.id: i,
      };

  final List<Category> categories;

  void _registerThemes() {
    for (final g in groupInfo) {
      GroupTheme.registerGroup(g.name, g.palette);
    }
  }

  /// Veri dosyasındaki grup sırası ve öne çıkanlar.
  final List<CategoryGroup> groupInfo;

  static List<CategoryGroup> _derive(List<Category> cats) {
    final out = <CategoryGroup>[];
    for (final c in cats) {
      if (out.any((g) => g.name == c.group)) continue;
      final ids = cats.where((x) => x.group == c.group).take(4).map((x) => x.id).toList();
      out.add(CategoryGroup(name: c.group, desc: '', palette: 'bordo', featured: ids));
    }
    return out;
  }

  CategoryGroup? groupOf(String name) {
    for (final g in groupInfo) {
      if (g.name == name) return g;
    }
    return null;
  }

  List<Category> inGroup(String name) => categories.where((c) => c.group == name).toList();

  List<Category> featured(CategoryGroup g) => [
    for (final id in g.featured)
      if (_byId[id] != null) _byId[id]!,
  ];
  final Map<String, Category> _byId;
  final Map<String, Item> _items;

  Category? category(String id) => _byId[id];
  Item? item(String id) => _items[id];

  List<String> get groups => [for (final g in groupInfo) g.name];

  static Catalog fromJsonString(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final cat = Catalog(
      (j['categories'] as List).map((e) => Category.fromJson(e as Map<String, dynamic>)).toList(),
      (j['groups'] as List?)?.map((e) => CategoryGroup.fromJson(e as Map<String, dynamic>)).toList(),
    );
    cat._registerThemes();
    return cat;
  }

  static Future<Catalog> load() async {
    try {
      final en = jsonDecode(await rootBundle.loadString('assets/data/catalog_en.json')) as Map<String, dynamic>;
      itemEn = en.map((k, v) => MapEntry(k, (v as List).cast<String>()));
    } catch (_) {}
    return fromJsonString(await rootBundle.loadString('assets/data/catalog.json'));
  }
}
