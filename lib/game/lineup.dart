import '../l10n/lang.dart';
import 'dart:math';

import '../core/models.dart';

/// Kadro dizilişi: beş yuvanın her birinde hangi seçimin durduğu.
///
/// Diziliş `List<int>` (uzunluk 5) olarak tutulur: `lineup[yuva]` = seçimin
/// `picks` listesindeki sırası, boş yuva için -1. Oyuncu seçimlerini tutup
/// sürükleyerek yer değiştirebilir. Futbol kadrolarında (mevkisi olan
/// oyuncular) yanlış mevkiye konan oyuncu puanı düşürür.
const kSlots = 5;

const _footballRoles = {'GK', 'CB', 'FB', 'DM', 'CM', 'AM', 'W', 'FW'};

// Yuva türlerine göre rol uyumu (0..1).
const _fwFit = {'FW': 1.0, 'W': .75, 'AM': .7, 'CM': .45, 'DM': .3, 'FB': .25, 'CB': .2, 'GK': 0.0};
const _wFit = {'W': 1.0, 'AM': .9, 'FB': .85, 'CM': .8, 'FW': .7, 'DM': .6, 'CB': .4, 'GK': 0.0};
const _cmFit = {'CM': 1.0, 'AM': .9, 'DM': .9, 'W': .7, 'FB': .6, 'FW': .55, 'CB': .5, 'GK': 0.0};
const _cbFit = {'CB': 1.0, 'FB': .9, 'DM': .9, 'CM': .6, 'AM': .35, 'W': .35, 'FW': .2, 'GK': .1};
const _gkFit = {'GK': 1.0, 'CB': .1, 'FB': .1, 'DM': .1, 'CM': .1, 'AM': .1, 'W': .1, 'FW': .1};

/// Halısaha dizilişi (kaleci dahil 5 kişi): yuva adları, kısaltmaları,
/// sahadaki yerleri (0..1), rol uyumu ve yan yana oynayanlar (kimya bağları).
class Formation {
  const Formation(this.id, this.name, this.labels, this.short, this.positions, this.fits, this.links);
  final String id;
  final String name;
  final List<String> labels;
  final List<String> short;
  final List<(double, double)> positions;
  final List<Map<String, double>> fits;
  final List<(int, int)> links;

  /// 1-2-1 elmas: forvet, iki kanat, defans, kaleci (varsayılan).
  static const diamond = Formation(
    '1-2-1',
    'Elmas',
    ['Forvet', 'Sol kanat', 'Sağ kanat', 'Defans', 'Kaleci'],
    ['FV', 'SL', 'SĞ', 'DF', 'KL'],
    [(.5, 0), (.16, .34), (.84, .34), (.5, .67), (.5, 1)],
    [_fwFit, _wFit, _wFit, _cbFit, _gkFit],
    [(0, 1), (0, 2), (1, 3), (2, 3), (3, 4), (1, 2)],
  );

  /// 2-1-1 sağlam: iki stoper, orta saha, forvet, kaleci.
  static const solid = Formation(
    '2-1-1',
    'Sağlam',
    ['Forvet', 'Orta saha', 'Sol stoper', 'Sağ stoper', 'Kaleci'],
    ['FV', 'OS', 'SLS', 'SĞS', 'KL'],
    [(.5, 0), (.5, .34), (.22, .67), (.78, .67), (.5, 1)],
    [_fwFit, _cmFit, _cbFit, _cbFit, _gkFit],
    [(0, 1), (1, 2), (1, 3), (2, 3), (2, 4), (3, 4)],
  );

  /// 1-1-2 hücum: iki forvet, orta saha, defans, kaleci.
  static const attack = Formation(
    '1-1-2',
    'Hücum',
    ['Sol forvet', 'Sağ forvet', 'Orta saha', 'Defans', 'Kaleci'],
    ['SLF', 'SĞF', 'OS', 'DF', 'KL'],
    [(.24, 0), (.76, 0), (.5, .34), (.5, .67), (.5, 1)],
    [_fwFit, _fwFit, _cmFit, _cbFit, _gkFit],
    [(0, 1), (0, 2), (1, 2), (2, 3), (3, 4)],
  );

  /// 2-2 kare: iki forvet, iki stoper, kaleci.
  static const square = Formation(
    '2-2',
    'Kare',
    ['Sol forvet', 'Sağ forvet', 'Sol stoper', 'Sağ stoper', 'Kaleci'],
    ['SLF', 'SĞF', 'SLS', 'SĞS', 'KL'],
    [(.24, 0), (.76, 0), (.24, .6), (.76, .6), (.5, 1)],
    [_fwFit, _fwFit, _cbFit, _cbFit, _gkFit],
    [(0, 1), (0, 2), (1, 3), (2, 3), (2, 4), (3, 4)],
  );

  /// 3-1 duvar: üç savunmacı, tek forvet, kaleci.
  static const wall = Formation(
    '3-1',
    'Duvar',
    ['Forvet', 'Sol stoper', 'Libero', 'Sağ stoper', 'Kaleci'],
    ['FV', 'SLS', 'LB', 'SĞS', 'KL'],
    [(.5, 0), (.12, .55), (.5, .62), (.88, .55), (.5, 1)],
    [_fwFit, _cbFit, _cbFit, _cbFit, _gkFit],
    [(0, 1), (0, 3), (0, 2), (1, 2), (2, 3), (2, 4)],
  );

  /// 1-3 kanat hücumu: iki kanat, orta saha, defans, kaleci.
  static const wings = Formation(
    '1-3',
    'Kanat',
    ['Sol kanat', 'Orta saha', 'Sağ kanat', 'Defans', 'Kaleci'],
    ['SL', 'OS', 'SĞ', 'DF', 'KL'],
    [(.12, .05), (.5, .2), (.88, .05), (.5, .65), (.5, 1)],
    [_wFit, _cmFit, _wFit, _cbFit, _gkFit],
    [(0, 1), (1, 2), (0, 3), (1, 3), (2, 3), (3, 4)],
  );

  static const all = [diamond, solid, attack, square, wall, wings];
  static Formation byId(String? id) => all.where((f) => f.id == id).firstOrNull ?? diamond;
}

/// Eski adlar (varsayılan dizilişin yuva adları ve bağları).
const pitchLabels = ['Forvet', 'Sol kanat', 'Sağ kanat', 'Defans', 'Kaleci'];
const kLinks = [(0, 1), (0, 2), (1, 3), (2, 3), (3, 4), (1, 2)];

/// Aynı milli takımdan iki oyuncu yan yana: bağ gücüne eklenen pay.
const kNationBonus = 0.15;

bool sameNation(Item a, Item b) => a.nation != null && a.nation == b.nation;

/// Kategoride mevki uyumu puanı etkiliyor mu? (Futbolcu kadroları.)
bool isPositional(Category c) =>
    c.arena == 'pitch' && c.items.isNotEmpty && c.items.every((i) => _footballRoles.contains(i.role));

/// Spor kategorilerinin kimlik parçaları (uyum yalnız bunlarda aranır).
const _sportKeys = ['basket', 'volley', 'tennis', 'boxing', 'mma', 'combat', 'wrestl', 'judo', 'taekwondo', 'athlet', 'olympic', 'motor', 'swim'];

/// Uyum (mevki ve kimya) aranır mı? Yalnız futbol ve diğer spor
/// kategorilerinde; karakter, hayvan, yemek vb. kategorilerde yuvalar eşittir.
bool hasChemistry(Category c) =>
    c.arena == 'pitch' || c.arena == 'tournament' || (c.arena == 'team' && _sportKeys.any(c.id.contains));

/// [item] seçimi [slot] yuvasında ne kadar uyumlu (0..1). Uyum aranmayan
/// kategorilerde her yer eşittir (1).
double slotFit(Category c, Item item, int slot, [Formation f = Formation.diamond]) {
  if (!hasChemistry(c)) return 1;
  if (!isPositional(c)) {
    final want = slotRoles(c)[slot];
    if (want == null) return kJokerFit;
    return item.role == want ? 1 : kOffRoleFit;
  }
  return f.fits[slot][item.role] ?? .5;
}

/// Joker yuvası her türü kabul eder ama tam uyum vermez.
const kJokerFit = 0.85;
const kOffRoleFit = 0.45;

final _slotRoleCache = <String, List<String?>>{};

/// Futbol dışı kategorilerde yuvaların türleri: katalogdaki en sık 4 tür
/// (az türlü kategoride en sık olan tekrar eder) ve sonda Joker (null).
/// Eşit sayıda tür ada göre sıralanır; sunucudaki hakem de aynısını yapar.
List<String?> slotRoles(Category c) => _slotRoleCache.putIfAbsent(c.id, () {
  final count = <String, int>{};
  for (final i in c.items) {
    final r = i.role;
    if (r != null) count[r] = (count[r] ?? 0) + 1;
  }
  final roles = count.keys.toList()
    ..sort((a, b) {
      final d = count[b]!.compareTo(count[a]!);
      return d != 0 ? d : a.compareTo(b);
    });
  if (roles.isEmpty) return List<String?>.filled(kSlots, null);
  final out = <String?>[...roles.take(kSlots - 1)];
  for (var k = 0; out.length < kSlots - 1; k++) {
    out.add(roles[k % roles.length]);
  }
  // Aynı türler yan yana dursun diye sıralanır (tekrarlar bitişik).
  return [...out, null];
});

/// Yuvanın kısa adı (boş kutuda görünür).
String slotRoleLabel(String? r) => r == null ? 'JOKER' : r.toUpperCase();

/// Yuva adları (futbol kadrosunda halısaha mevkileri).
List<String>? lineupLabels(Category c, [Formation f = Formation.diamond]) => isPositional(c) ? f.labels : null;

/// Geçerli diziliş: [manual] (varsa) korunur, yeni gelen seçimler en uygun
/// boş yuvaya yerleşir. Herkes aynı girdiyle aynı sonucu bulur.
List<int> resolveLineup(Category c, List<Item> picks, [List<int>? manual, Formation f = Formation.diamond]) {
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
      final v = slotFit(c, picks[p], s, f);
      if (v > bestFit + 1e-9) {
        best = s;
        bestFit = v;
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
List<Item?> slotItems(List<Item> picks, List<int> lineup) => [
  for (final p in lineup) p >= 0 && p < picks.length ? picks[p] : null,
];

/// Takımın ortalama mevki uyumu (0..1). Boş kadroda 1.
double lineupFit(Category c, List<Item> picks, List<int> lineup, [Formation f = Formation.diamond]) {
  if (picks.isEmpty) return 1;
  var sum = 0.0, n = 0;
  for (var s = 0; s < kSlots; s++) {
    final p = lineup[s];
    if (p < 0 || p >= picks.length) continue;
    sum += slotFit(c, picks[p], s, f);
    n++;
  }
  return n == 0 ? 1 : sum / n;
}

/// Her bağın gücü (0..1); iki ucundan biri boşsa null. İki oyuncu da
/// yerinde oynuyorsa bağ tam, biri mevkisi dışındaysa zayıflar.
List<double?> linkStrengths(Category c, List<Item> picks, List<int> lineup, [Formation f = Formation.diamond]) {
  final items = slotItems(picks, lineup);
  if (!hasChemistry(c)) return [for (final _ in fieldLayout(c, f).pairs) null];
  if (!isPositional(c)) {
    return [
      for (final (a, b) in fieldLayout(c, f).pairs)
        if (items[a] == null || items[b] == null)
          null
        else
          () {
            final fa = slotFit(c, items[a]!, a, f), fb = slotFit(c, items[b]!, b, f);
            final place = 0.65 * min(fa, fb) + 0.35 * (fa + fb) / 2;
            return (0.5 * place + 0.5 * packBond(c, items[a]!, items[b]!)).clamp(0.0, 1.0);
          }(),
    ];
  }
  return [
    for (final (a, b) in f.links)
      if (items[a] == null || items[b] == null)
        null
      else
        () {
          final fa = slotFit(c, items[a]!, a, f), fb = slotFit(c, items[b]!, b, f);
          // Zayıf halka belirleyici: kötü yerdeki oyuncu bağı koparır.
          // Aynı ülkeden yan yana oynayanlar bağı güçlendirir.
          return (0.65 * min(fa, fb) + 0.35 * (fa + fb) / 2 + (sameNation(items[a]!, items[b]!) ? kNationBonus : 0))
              .clamp(0.0, 1.0);
        }(),
  ];
}

/// Takım kimyası (0..10). Dolu bağların ortalaması; bağ yoksa 10.
double chemistry(Category c, List<Item> picks, List<int> lineup, [Formation f = Formation.diamond]) {
  final l = linkStrengths(c, picks, lineup, f).whereType<double>().toList();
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

/// Hayvan kategorileri (savan, okyanus, gökyüzü): mevki yerine özellikler
/// ve ekosistem dengesi öne çıkar.
bool isPack(Category c) => const {'wild', 'ocean', 'sky'}.contains(c.arena) && !isPositional(c);

String _packRole(Item i) => i.role ?? i.tags.firstOrNull ?? i.id;

/// Hayvanın en güçlü özelliği (elle puanlanan ölçütler arasından).
String? _bestStat(Category c, Item i) {
  String? best;
  var v = -1;
  for (final cr in c.criteria) {
    if (cr.computed) continue;
    final s = i.scores[cr.key] ?? 5;
    if (s > v) {
      v = s;
      best = cr.key;
    }
  }
  return best;
}

/// İki hayvan arasındaki ekosistem uyumu (0..1): farklı türler ve farklı
/// güçlü yanlar birbirini tamamlar; aynı tür, aynı güçlü yan çakışır.
double packBond(Category c, Item a, Item b) {
  final role = _packRole(a) != _packRole(b) ? 1.0 : 0.35;
  final stat = _bestStat(c, a) != _bestStat(c, b) ? 1.0 : 0.4;
  return 0.6 * role + 0.4 * stat;
}

/// Ekosistem / uyum puanı (0..10): yan yana duran seçimlerin bağ ortalaması.
double ecosystem(Category c, List<Item> picks, [List<int>? lineup]) =>
    chemistry(c, picks, lineup ?? resolveLineup(c, picks));

/// Hayvanın türü takımda tek mi? (Kartta rozet rengi.)
bool uniqueRole(List<Item> picks, Item i) => picks.where((p) => _packRole(p) == _packRole(i)).length == 1;

/// Takımın özellik ortalamaları (0..10), elle puanlanan ölçüt sırasıyla.
List<({String label, double value})> packStats(Category c, List<Item> picks) => [
  for (final cr in c.criteria)
    if (!cr.computed)
      (
        label: cr.label,
        value: picks.isEmpty
            ? 0.0
            : picks.map((i) => (i.scores[cr.key] ?? 5).toDouble()).reduce((a, b) => a + b) / picks.length,
      ),
];

/// Takım uyumu: futbolda kimya, hayvanlarda ekosistem, diğerlerinde 10.
double teamSynergy(Category c, List<Item> picks, List<int> lineup, [Formation f = Formation.diamond]) =>
    chemistry(c, picks, lineup, f);

/// Bağın adı: futbolda kimya, hayvanlarda ekosistem, diğerlerinde uyum.
String synergyName(Category c) => isPositional(c) ? L('KİMYA') : (isPack(c) ? 'EKO' : 'UYUM');

/// Kartın mini alanı: yuva yerleri (0..1), boş yuva kısaltmaları, bağlar.
class FieldLayout {
  const FieldLayout(this.positions, this.short, this.pairs);
  final List<(double, double)> positions;
  final List<String> short;
  final List<(int, int)> pairs;
}

const _nums = ['1', '2', '3', '4', '5'];

// Beşgen: sürü, masa, meclis gibi halka düzeni.
const _ring = FieldLayout(
  [(.5, 0), (.08, .36), (.92, .36), (.24, 1), (.76, 1)],
  _nums,
  [(0, 1), (0, 2), (1, 3), (2, 4), (3, 4)],
);
// Dalga: okyanusta inip çıkan bir sıra.
const _wave = FieldLayout(
  [(0, .2), (.25, .95), (.5, .2), (.75, .95), (1, .2)],
  _nums,
  [(0, 1), (1, 2), (2, 3), (3, 4)],
);
// V düzeni: gökyüzünde kuş sürüsü / filo.
const _vee = FieldLayout(
  [(.5, 1), (.27, .55), (.73, .55), (.04, .1), (.96, .1)],
  _nums,
  [(0, 1), (0, 2), (1, 3), (2, 4), (1, 2)],
);
// Yörünge: uzayda merkez ve çevresi.
const _orbit = FieldLayout(
  [(.5, .5), (.1, .05), (.9, .05), (.1, .95), (.9, .95)],
  _nums,
  [(0, 1), (0, 2), (0, 3), (0, 4)],
);
// Sahne: önde yıldız, arkada sıra.
const _stage = FieldLayout(
  [(.5, 1), (.12, .55), (.88, .55), (.3, .05), (.7, .05)],
  _nums,
  [(0, 1), (0, 2), (1, 3), (2, 4), (3, 4)],
);
// Izgara: garaj, şehir blokları, ev odaları (2 + 1 + 2).
const _grid = FieldLayout(
  [(.1, 0), (.9, 0), (.5, .5), (.1, 1), (.9, 1)],
  _nums,
  [(0, 2), (1, 2), (2, 3), (2, 4), (0, 1), (3, 4)],
);
// Rota: haritada duraklar sırayla.
const _route = FieldLayout(
  [(.05, .05), (.5, .15), (.95, .45), (.45, .7), (.05, 1)],
  _nums,
  [(0, 1), (1, 2), (2, 3), (3, 4)],
);
// Kale: kral ortada, iki kule, iki sur.
const _castle = FieldLayout(
  [(.5, .5), (.06, 0), (.94, 0), (.22, 1), (.78, 1)],
  _nums,
  [(0, 1), (0, 2), (0, 3), (0, 4), (3, 4)],
);

/// Kategorinin mini alan düzeni.
FieldLayout fieldLayout(Category c, [Formation f = Formation.diamond]) {
  if (isPositional(c)) return FieldLayout(f.positions, f.short, f.links);
  final base = switch (c.arena) {
    'ocean' => _wave,
    'sky' => _vee,
    'space' => _orbit,
    'stage' => _stage,
    'garage' || 'city' || 'house' || 'gameroom' => _grid,
    'map' => _route,
    'kingdom' || 'realm' || 'haunted' => _castle,
    _ => _ring,
  };
  return FieldLayout(base.positions, [for (final r in slotRoles(c)) slotRoleLabel(r)], base.pairs);
}
