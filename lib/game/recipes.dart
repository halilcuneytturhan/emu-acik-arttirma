import 'dart:math';

import '../core/models.dart';
import '../l10n/lang.dart';

part 'recipe_data.dart';

/// Tarif kategorileri (Burger Ustası, Pizza Ustası…): her oyuncu her yuvadan
/// (ekmek, köfte, peynir, sos, ekstra…) bir malzeme toplar. Maç yoktur; şef
/// jürisi tarifin lezzetine ve malzemelerin birbirine uyumuna bakar.

/// Sonuç ekranında tarifin nasıl çizileceği.
enum RecipeStyle { stack, pizza, bowl, waffle }

/// Malzemenin çizim biçimi.
enum IngredientKind { bread, patty, cheese, sauce, leaf, bits, crust, disc, slices, noodle, grid, fruit, sprinkle, scoop }

class RecipeSlot {
  const RecipeSlot(this.role, this.kind);
  final String role;
  final IngredientKind kind;
}

class RecipeSpec {
  const RecipeSpec({required this.style, required this.slots, required this.colors, required this.pairs});
  final RecipeStyle style;
  final List<RecipeSlot> slots;

  /// Malzeme kimliği → renk (ARGB).
  final Map<String, int> colors;

  /// Uyumlu (+) ya da uyumsuz (−) malzeme çiftleri.
  final List<(String, String, int)> pairs;

  IngredientKind kindOf(Item it) {
    for (final s in slots) {
      if (s.role == it.role) return s.kind;
    }
    return IngredientKind.bits;
  }

  int colorOf(Item it) => colors[it.id] ?? 0xFFC8A060;
}

RecipeSpec? recipeOf(Category c) => recipeSpecs[c.id];

bool isRecipe(Category c) => recipeSpecs.containsKey(c.id);

/// Açık artırmaya çıkacak malzemeler: her oyuncu başına her yuvadan bir tane.
/// Önce [pool] sırasındakiler (hiç görülmemişler önde). Tarif değilse null.
List<String>? recipeLots(Category c, List<String> pool, int players, Random rng) {
  final spec = recipeOf(c);
  if (spec == null) return null;
  final rank = {for (var i = 0; i < pool.length; i++) pool[i]: i};
  int r(String id) => rank[id] ?? pool.length;
  final out = <String>[];
  for (final slot in spec.slots) {
    final cands = c.items.where((it) => it.role == slot.role).map((it) => it.id).toList()..shuffle(rng);
    cands.sort((a, b) => r(a).compareTo(r(b)));
    out.addAll(cands.take(players));
  }
  return out..shuffle(rng);
}

/// Tarifte bulunan uyum çiftleri (pozitif ve negatif).
List<(Item, Item, int)> recipePairs(Category c, List<Item> team) {
  final spec = recipeOf(c);
  if (spec == null) return const [];
  final byId = {for (final i in team) i.id: i};
  return [
    for (final (a, b, v) in spec.pairs)
      if (byId.containsKey(a) && byId.containsKey(b)) (byId[a]!, byId[b]!, v),
  ];
}

/// Tarif uyumu 0..10: dolu yuva sayısı, tekrar eden yuvalar ve malzeme uyumu.
double recipeHarmony(Category c, List<Item> team) {
  final spec = recipeOf(c);
  if (spec == null || team.isEmpty) return 0;
  final roles = spec.slots.map((s) => s.role).toSet();
  final filled = team.map((i) => i.role).where(roles.contains).toSet().length;
  final dup = team.length - team.map((i) => i.role).toSet().length;
  final bonus = recipePairs(c, team).fold(0, (s, p) => s + p.$3);
  final v = 2 + 6 * filled / roles.length - dup * 0.6 + bonus * 0.6;
  return v.clamp(0, 10).toDouble();
}

/// Şef jürisinin kısa notları: en iyi uyum ve en büyük eksik.
({String strength, String? weakness}) recipeNotes(Category c, List<Item> team) {
  final spec = recipeOf(c)!;
  final pairs = recipePairs(c, team)..sort((a, b) => b.$3.compareTo(a.$3));
  final good = pairs.where((p) => p.$3 > 0).toList();
  final bad = pairs.where((p) => p.$3 < 0).toList();
  final have = team.map((i) => i.role).toSet();
  final missing = [for (final s in spec.slots) if (!have.contains(s.role)) L(s.role)];
  final counts = <String, int>{};
  for (final i in team) {
    counts[i.role ?? ''] = (counts[i.role ?? ''] ?? 0) + 1;
  }
  final dups = [for (final e in counts.entries) if (e.value > 1 && e.key.isNotEmpty) L(e.key)];
  final strength = good.isNotEmpty
      ? Lf('{0} ile {1} birbirine çok yakışıyor.', {'0': good.first.$1.name, '1': good.first.$2.name})
      : missing.isEmpty
      ? L('Her yuva dolu: eksiksiz bir tarif.')
      : Lf('En lezzetli malzeme: {0}.', {'0': _tastiest(team)?.name ?? '—'});
  String? weakness;
  if (bad.isNotEmpty) {
    weakness = Lf('{0} ile {1} pek uyuşmuyor.', {'0': bad.first.$1.name, '1': bad.first.$2.name});
  } else if (missing.isNotEmpty) {
    weakness = Lf('Eksik yuva: {0}.', {'0': missing.join(', ')});
  } else if (dups.isNotEmpty) {
    weakness = Lf('Aynı yuvadan iki malzeme var: {0}.', {'0': dups.join(', ')});
  }
  return (strength: strength, weakness: weakness);
}

Item? _tastiest(List<Item> team) {
  Item? best;
  for (final i in team) {
    if (best == null || (i.scores['taste'] ?? 0) > (best.scores['taste'] ?? 0)) best = i;
  }
  return best;
}

/// Cihazda hesaplanan şef jürisi özeti.
String recipeSummary(Category c, List<List<Item>> teams, List<double> totals, List<int> winners) {
  if (teams.isEmpty) return L('Değerlendirilecek seçim yok.');
  final order = [for (var i = 0; i < teams.length; i++) i]..sort((a, b) => totals[b].compareTo(totals[a]));
  final out = <String>[];
  final best = order.first;
  if (winners.length > 1) {
    out.add(L('Şef jürisi kararsız kaldı: tarifler başa baş.'));
  } else {
    final gap = order.length > 1 ? totals[best] - totals[order[1]] : 0.0;
    out.add(Lf('Kazanan tarif {0} puan aldı{1}.', {
      '0': totals[best].toStringAsFixed(1),
      '1': order.length > 1 ? Lf(' ve rakibini {0} puan geride bıraktı', {'0': gap.toStringAsFixed(1)}) : '',
    }));
  }
  for (final t in order) {
    final pairs = recipePairs(c, teams[t])..sort((a, b) => b.$3.compareTo(a.$3));
    final good = pairs.where((p) => p.$3 > 0).toList();
    if (good.isNotEmpty) {
      out.add(Lf('{0}. oyuncunun tarifinde {1} ve {2} uyumu öne çıktı.', {'0': t + 1, '1': good.first.$1.name, '2': good.first.$2.name}));
    }
  }
  out.add(L('Şef jürisi değerlendirmesi cihazda hesaplandı.'));
  return out.join(' ');
}
