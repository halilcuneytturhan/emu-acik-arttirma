import 'dart:math';

import '../core/models.dart';

/// Kadro dizilişi: beş yuvanın her birinde hangi seçimin durduğu.
///
/// Diziliş `List<int>` (uzunluk 5) olarak tutulur: `lineup[yuva]` = seçimin
/// `picks` listesindeki sırası, boş yuva için -1. Oyuncu seçimlerini tutup
/// sürükleyerek yer değiştirebilir. Futbol kadrolarında (mevkisi olan
/// oyuncular) yanlış mevkiye konan oyuncu puanı düşürür.
const kSlots = 5;

/// Futbol halısahası: yuva sırası ve adları.
const pitchLabels = ['Forvet', 'Sol kanat', 'Sağ kanat', 'Defans', 'Kaleci'];

const _footballRoles = {'GK', 'CB', 'FB', 'DM', 'CM', 'AM', 'W', 'FW'};

/// Mevki uyumu tablosu: yuva → rol → 0..1.
const _fit = <Map<String, double>>[
  // Forvet
  {'FW': 1, 'W': .75, 'AM': .7, 'CM': .45, 'DM': .3, 'FB': .25, 'CB': .2, 'GK': 0},
  // Sol kanat
  {'W': 1, 'AM': .9, 'FB': .85, 'CM': .8, 'FW': .7, 'DM': .6, 'CB': .4, 'GK': 0},
  // Sağ kanat
  {'W': 1, 'AM': .9, 'FB': .85, 'CM': .8, 'FW': .7, 'DM': .6, 'CB': .4, 'GK': 0},
  // Defans
  {'CB': 1, 'FB': .9, 'DM': .9, 'CM': .6, 'AM': .35, 'W': .35, 'FW': .2, 'GK': .1},
  // Kaleci
  {'GK': 1, 'CB': .1, 'FB': .1, 'DM': .1, 'CM': .1, 'AM': .1, 'W': .1, 'FW': .1},
];

/// Kategoride mevki uyumu puanı etkiliyor mu? (Futbolcu kadroları.)
bool isPositional(Category c) =>
    c.arena == 'pitch' && c.items.isNotEmpty && c.items.every((i) => _footballRoles.contains(i.role));

/// [item] seçimi [slot] yuvasında ne kadar uyumlu (0..1). Mevkisiz
/// kategorilerde her yer eşittir (1).
double slotFit(Category c, Item item, int slot) {
  if (!isPositional(c)) return 1;
  return _fit[slot][item.role] ?? .5;
}

/// Yuva adları (futbol kadrosunda halısaha mevkileri).
List<String>? lineupLabels(Category c) => isPositional(c) ? pitchLabels : null;

/// Geçerli diziliş: [manual] (varsa) korunur, yeni gelen seçimler en uygun
/// boş yuvaya yerleşir. Herkes aynı girdiyle aynı sonucu bulur.
List<int> resolveLineup(Category c, List<Item> picks, [List<int>? manual]) {
  final out = List<int>.filled(kSlots, -1);
  final used = <int>{};
  if (manual != null && manual.length == kSlots) {
    for (var s = 0; s < kSlots; s++) {
      final p = manual[s];
      if (p >= 0 && p < picks.length && used.add(p)) out[s] = p;
    }
  }
  for (var p = 0; p < picks.length; p++) {
    if (used.contains(p)) continue;
    var best = -1;
    var bestFit = -1.0;
    for (var s = 0; s < kSlots; s++) {
      if (out[s] != -1) continue;
      final f = slotFit(c, picks[p], s);
      if (f > bestFit + 1e-9) {
        best = s;
        bestFit = f;
      }
    }
    if (best == -1) break;
    out[best] = p;
    used.add(p);
  }
  return out;
}

/// İki yuvanın içeriğini değiştirir (biri boş olabilir).
List<int> swapSlots(List<int> lineup, int a, int b) {
  final l = [...lineup];
  final t = l[a];
  l[a] = l[b];
  l[b] = t;
  return l;
}

/// Yuvalara göre sıralı seçimler (boş yuva null).
List<Item?> slotItems(List<Item> picks, List<int> lineup) =>
    [for (final p in lineup) p >= 0 && p < picks.length ? picks[p] : null];

/// Takımın ortalama mevki uyumu (0..1). Boş kadroda 1.
double lineupFit(Category c, List<Item> picks, List<int> lineup) {
  if (!isPositional(c) || picks.isEmpty) return 1;
  var sum = 0.0, n = 0;
  for (var s = 0; s < kSlots; s++) {
    final p = lineup[s];
    if (p < 0 || p >= picks.length) continue;
    sum += slotFit(c, picks[p], s);
    n++;
  }
  return n == 0 ? 1 : sum / n;
}

/// Halısahada yan yana oynayan yuvalar (kimya bağları):
/// forvet–kanatlar, kanatlar–defans, defans–kaleci, kanat–kanat.
const kLinks = [(0, 1), (0, 2), (1, 3), (2, 3), (3, 4), (1, 2)];

/// Her bağın gücü (0..1); iki ucundan biri boşsa null. İki oyuncu da
/// yerinde oynuyorsa bağ tam, biri mevkisi dışındaysa zayıflar.
List<double?> linkStrengths(Category c, List<Item> picks, List<int> lineup) {
  final items = slotItems(picks, lineup);
  return [
    for (final (a, b) in kLinks)
      if (items[a] == null || items[b] == null)
        null
      else
        () {
          final fa = slotFit(c, items[a]!, a), fb = slotFit(c, items[b]!, b);
          // Zayıf halka belirleyici: kötü yerdeki oyuncu bağı koparır.
          return (0.65 * min(fa, fb) + 0.35 * (fa + fb) / 2).clamp(0.0, 1.0);
        }(),
  ];
}

/// Takım kimyası (0..10). Dolu bağların ortalaması; bağ yoksa 10.
double chemistry(Category c, List<Item> picks, List<int> lineup) {
  if (!isPositional(c)) return 10;
  final l = linkStrengths(c, picks, lineup).whereType<double>().toList();
  if (l.isEmpty) return 10;
  return (l.reduce((a, b) => a + b) / l.length * 10).clamp(0.0, 10.0);
}

/// Takım gücü (0..100): seçimlerin elle puanlanan ölçütlerinin ortalaması.
int teamPower(Category c, List<Item> picks) {
  if (picks.isEmpty) return 0;
  var sum = 0.0, n = 0;
  for (final i in picks) {
    for (final cr in c.criteria) {
      if (cr.computed) continue;
      sum += (i.scores[cr.key] ?? 5).toDouble();
      n++;
    }
  }
  return n == 0 ? 0 : (sum / n * 10).round();
}
