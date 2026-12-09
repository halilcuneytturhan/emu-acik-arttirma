import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import 'hero_sprites.dart';

/// Arena için piksel dövüşçüler: her kart, türüne uygun bir piksel gövde
/// şablonuyla (kedi, ayı, kuş, balık, dinozor, ejderha, insan…) ve kendi
/// fotoğrafından çıkarılmış renklerle çizilir. Sağa bakar; rakip aynalanır.
enum Body {
  quad,
  cat,
  bear,
  elephant,
  big,
  ape,
  human,
  bird,
  fish,
  shark,
  serpent,
  lizard,
  bug,
  octo,
  rex,
  sauropod,
  stego,
  dragon,
  horse,
  car,
  dish,
  dessert,
  tower,
  gadget,
  planet,
  orb,
}

/// Şablon karakterleri: # ana renk, d ikinci renk/koyu, l açık (karın),
/// a vurgu (kostüm), w beyaz (diş, boynuz), e göz, s ten.
const _shapes = <Body, List<String>>{
  Body.quad: [
    '....................',
    '...............##...',
    '..............####..',
    '..............##e#w.',
    '.d...........######.',
    '..d#########.####...',
    '...##########dd.....',
    '...###########d.....',
    '...lllllllllll#.....',
    '...##.##....##.##...',
    '...##.##....##.##...',
    '...dd.dd....dd.dd...',
  ],
  Body.cat: [
    '....................',
    '..d.............##..',
    '..d.............#.#.',
    '..d............####.',
    '...d...........#e##.',
    '...d#########..#####',
    '....##########.###..',
    '....###########d....',
    '....lllllllllll.....',
    '....##..##..##..##..',
    '....##..##..##..##..',
    '....dd..dd..dd..dd..',
  ],
  Body.bear: [
    '....................',
    '..............#..#..',
    '....#########.####..',
    '...###########e###..',
    '..#############d###w',
    '..##############ddd.',
    '..###############...',
    '..lllllllllllll#....',
    '..###.###...###.###.',
    '..###.###...###.###.',
    '..ddd.ddd...ddd.ddd.',
    '....................',
  ],
  Body.elephant: [
    '....................',
    '.....#########......',
    '....###########.....',
    '...####d######e##...',
    '...####d#########...',
    '...####dd#########..',
    '..d############w.##.',
    '...############..##.',
    '...lllllllllll...##.',
    '...###.###.###..#d..',
    '...###.###.###......',
    '...ddd.ddd.ddd......',
  ],
  Body.big: [
    '....................',
    '....................',
    '......#########..w..',
    '.....###########ww..',
    '....############e##.',
    '...################.',
    '..d################.',
    '...##############d..',
    '...lllllllllllll....',
    '...###.###...###.###',
    '...###.###...###.###',
    '...ddd.ddd...ddd.ddd',
  ],
  Body.ape: [
    '........####........',
    '.......######.......',
    '.......##e#e#.......',
    '.......#llll#.......',
    '........####........',
    '.....##########.....',
    '....############....',
    '...###.######.###...',
    '...##..llllll..##...',
    '...dd..######..dd...',
    '.......##..##.......',
    '......ddd..ddd......',
  ],
  Body.human: [
    '.......dddddd.......',
    '.......dsssss.......',
    '.......ssesse.......',
    '.......ssssss.......',
    '........ssss........',
    '.....aaaaaaaaaa.....',
    '....ssaaaaaaaass....',
    '....ssaaaaaaaass....',
    '....ss.######.ss....',
    '.......##..##.......',
    '.......##..##.......',
    '......ddd..ddd......',
  ],
  Body.bird: [
    '....................',
    '..dd................',
    '..ddd.......###.....',
    '...ddd.....##e#ww...',
    '....ddd...######....',
    '.....ddd#######.....',
    '......########......',
    '.....d#lllll##......',
    '....dd.lllll#.......',
    '..........ww........',
    '..........w.w.......',
    '....................',
  ],
  Body.fish: [
    '....................',
    '..........d.........',
    '.........ddd........',
    '..d.....######......',
    '..dd..##########....',
    '..ddd###########e#..',
    '..dddd##########ww..',
    '..ddd#lllllllllll...',
    '..dd...lllllll......',
    '..d......d..........',
    '....................',
    '....................',
  ],
  Body.shark: [
    '..........d.........',
    '.........dd.........',
    '........ddd.........',
    '..d....#######......',
    '..dd.###########....',
    '..ddd############e..',
    '..dddd#########www..',
    '..ddd#lllllllllll...',
    '..dd...lllllld......',
    '..d.................',
    '....................',
    '....................',
  ],
  Body.serpent: [
    '....................',
    '..............###...',
    '.............##e##w.',
    '.............#####..',
    '............###.....',
    '...........###......',
    '..####....###.......',
    '.######..###........',
    '##....####..........',
    '#d....dll#..........',
    '.#d..dll#...........',
    '..ddlll.............',
  ],
  Body.lizard: [
    '....................',
    '....................',
    '....................',
    '....................',
    '...........#######..',
    'd.d.d.d.d.#####e###w',
    '############wwwwwww.',
    '##########llllll###.',
    '.dd##llllllll.......',
    '...##.##....##.##...',
    '...dd.dd....dd.dd...',
    '....................',
  ],
  Body.bug: [
    '....................',
    '....................',
    '....................',
    '......dddd..........',
    '....dd####dd...##...',
    '...d########d.#ee#..',
    '..d##########d####..',
    '..############d##...',
    '.d.d.d.d.d.d.d......',
    'd.d.d.d.d.d.d.d.....',
    '....................',
    '....................',
  ],
  Body.octo: [
    '........######......',
    '......##########....',
    '.....###e####e###...',
    '.....############...',
    '.....############...',
    '......##########....',
    '......#.#.#.#.#.....',
    '.....#.#.#.#.#.#....',
    '.....d.#.d.#.d.#....',
    '....d.d.d.d.d.d.....',
    '....d...d...d.......',
    '....................',
  ],
  Body.rex: [
    '...........######...',
    '..........##e#####..',
    '..........########..',
    '..........##wwww....',
    '........######......',
    'd......#######......',
    'dd....#########.....',
    '.dd########.##d.....',
    '..d########.........',
    '....lllllll.........',
    '.....##..##.........',
    '.....dd..ddd........',
  ],
  Body.sauropod: [
    '..............###...',
    '.............##e#...',
    '.............###....',
    '............###.....',
    '...........###......',
    '....########d#......',
    '..############......',
    '.d#############.....',
    'd..lllllllllll......',
    '...###.##..##.###...',
    '...###.##..##.###...',
    '...ddd.dd..dd.ddd...',
  ],
  Body.stego: [
    '....................',
    '.....d.d.d.d........',
    '....dddddddddd...w..',
    '...############.##w.',
    '..##############e##w',
    '.d###############d..',
    'd.##############....',
    '...lllllllllllll....',
    '...###.###..###.###.',
    '...###.###..###.###.',
    '...ddd.ddd..ddd.ddd.',
    '....................',
  ],
  Body.dragon: [
    '....dd..............',
    '....ddd.........###.',
    '.....ddd.......##e##',
    '..dd..ddd.....####ww',
    '...ddddddd...###....',
    '....dddd#######.....',
    'd....##########.....',
    'dd..###########.....',
    '.dd########lll#.....',
    '..d.###lllll###.....',
    '....##.##..##.##....',
    '....dd.dd..dd.dd....',
  ],
  Body.horse: [
    '....................',
    '..............##....',
    '..............###d..',
    '.............##e##..',
    '..dd........######..',
    '.dd#########.d###...',
    '..###########d......',
    '..############......',
    '..lllllllllll.......',
    '..#.#......#.#......',
    '..#.#......#.#......',
    '..d.d......d.d......',
  ],
  Body.car: [
    '....................',
    '....................',
    '....................',
    '......#########.....',
    '.....##ll##ll###....',
    '....###ll##ll####...',
    '.d################w.',
    '.##################.',
    '.##ddd########ddd##.',
    '...dwd........dwd...',
    '....d..........d....',
    '....................',
  ],
  Body.dish: [
    '....................',
    '.........w..........',
    '......dddddddd......',
    '....dddddddddddd....',
    '...dddddddddddddd...',
    '..llllllllllllllll..',
    '..#####e####e#####..',
    '...##############...',
    '....############....',
    '.....##########.....',
    '.......######.......',
    '....................',
  ],
  Body.dessert: [
    '....................',
    '.........d..........',
    '........ddd.........',
    '......wwwwwww.......',
    '.....wwwwwwwww......',
    '....###########.....',
    '....##e#####e##.....',
    '....###########.....',
    '....lllllllllll.....',
    '....###########.....',
    '.....ddddddddd......',
    '....................',
  ],
  Body.tower: [
    '.........d..........',
    '........ddd.........',
    '.......#####........',
    '.......#####........',
    '......#######.......',
    '......##e#e##.......',
    '......#######.......',
    '.....#########......',
    '.....##l###l##......',
    '....###########.....',
    '....###.....###.....',
    '...ddd.......ddd....',
  ],
  Body.gadget: [
    '.........d..........',
    '.........d..........',
    '.....#########......',
    '.....#lllllll#......',
    '.....#le###el#......',
    '.....#lllllll#......',
    '.....#########......',
    '...dd#ddddddd#dd....',
    '.....#########......',
    '.....#########......',
    '......##...##.......',
    '.....ddd...ddd......',
  ],
  Body.planet: [
    '.......######.......',
    '.....##########.....',
    '....###l########....',
    '.dddddddddddddddddd.',
    '...###e#####e####...',
    '...##############...',
    '.dddddddddddddddddd.',
    '....############....',
    '.....##########.....',
    '.......######.......',
    '....................',
    '....................',
  ],
  Body.orb: [
    '.........w..........',
    '.......d.w.d........',
    '......########......',
    '.....##llll####.....',
    '....##ll########....',
    '....###e####e###....',
    '....############....',
    '.....##########.....',
    '......########......',
    '.......d.d.d........',
    '......d..d..d.......',
    '....................',
  ],
};

/// Hayvan dışı kategoriler: alan türünden ve kategoriden gövde.
Body? _objectBody(Category c) {
  switch (c.id) {
    case 'solar_system':
      return Body.planet;
    case 'city_building':
    case 'iconic_places':
    case 'world_tour':
    case 'turkey_tour':
    case 'holiday_plan':
      return Body.tower;
    case 'inventions':
    case 'dream_five':
    case 'island_bag':
    case 'home_appliances':
    case 'tech_basket':
    case 'game_room':
    case 'dream_house':
    case 'legendary_items':
      return Body.gadget;
    case 'superpowers':
    case 'element_powers':
    case 'daily_powers':
    case 'flawed_powers':
    case 'spells':
      return Body.orb;
  }
  return switch (c.arena) {
    'garage' => Body.car,
    'table' => Body.dish,
    'dessert' => Body.dessert,
    'map' => Body.tower,
    'house' || 'gameroom' => Body.gadget,
    'power' => Body.orb,
    _ => null,
  };
}

/// Kart adından/rolünden gövde türü.
Body bodyFor(Item item, Category c) {
  if (!c.group.startsWith('Hayvan')) {
    final o = _objectBody(c);
    if (o != null) return o;
    if (c.id != 'mythic_creatures') return Body.human;
  }
  final id = item.id.split('.').last;
  bool has(List<String> ks) => ks.any(id.contains);
  if (has(['fil'])) return Body.elephant;
  if (has(['ejder', 'ejderha', 'hidra', 'basilisk', 'leviathan', 'drag'])) {
    return has(['komodo', 'sakalli']) ? Body.lizard : Body.dragon;
  }
  if (has(['kraken', 'ahtapot', 'murekkep', 'denizanasi', 'sepya'])) return Body.octo;
  if (has(['kopek_baligi', 'orka', 'barakuda', 'mako'])) return Body.shark;
  if (has(['balina', 'balik', 'marlin', 'orkinos', 'yunus', 'vatoz', 'manta', 'fok', 'mors', 'samur', 'aksolotl'])) {
    return Body.fish;
  }
  if (has(['yilan', 'kobra', 'mamba', 'taipan', 'anakonda', 'sahmeran'])) return Body.serpent;
  if (has(['timsah', 'komodo', 'geko', 'kaplumbaga', 'kurbaga', 'sakalli_ejder'])) return Body.lizard;
  if (has(['orumcek', 'akrep', 'karinca', 'ari', 'bocek', 'sinek', 'yusufcuk'])) {
    return has(['ari_kusu', 'sinek_kusu']) ? Body.bird : Body.bug;
  }
  if (has([
    'rex',
    'raptor',
    'allosaurus',
    'giganoto',
    'spino',
    'carno',
    'dilopho',
    'baryonyx',
    'gallimimus',
    'therizino',
  ])) {
    return Body.rex;
  }
  if (has(['brachio', 'argentino', 'diplodocus'])) return Body.sauropod;
  if (has(['tricera', 'ankylo', 'stego', 'styraco', 'pachy', 'parasaur', 'iguanodon', 'edmonto'])) return Body.stego;
  if (has(['at', 'pegasus', 'tek_boynuz', 'tulpar', 'kentaur', 'alpaka', 'deve', 'antilop', 'springbok'])) {
    if (id == 'at' ||
        has(['_at', 'pegasus', 'boynuz', 'tulpar', 'kentaur', 'alpaka', 'deve', 'antilop', 'springbok'])) {
      return Body.horse;
    }
  }
  if (has(['ayi', 'panda', 'koala', 'tembel'])) return Body.bear;
  if (has(['goril', 'minotor', 'tepegoz', 'golem', 'medusa', 'harpi_', 'sfenks'])) {
    return has(['goril']) ? Body.ape : Body.human;
  }
  if (has([
    'aslan',
    'kaplan',
    'jaguar',
    'cita',
    'leopar',
    'kedi',
    'fenek',
    'kitsune',
    'kerberos',
    'kurt',
    'tazi',
    'retriever',
    'labrador',
    'kangal',
    'pug',
    'pomeranian',
  ])) {
    return has(['kedi', 'aslan', 'kaplan', 'jaguar', 'cita', 'leopar']) ? Body.cat : Body.quad;
  }
  if (has(['gergedan', 'aygir', 'bizon', 'okuz', 'gaur', 'manda', 'domuz'])) return Body.big;
  if (has([
    'kartal',
    'dogan',
    'baykus',
    'puhu',
    'kondor',
    'albatros',
    'akbaba',
    'kusu',
    'yarasa',
    'leylek',
    'pelikan',
    'karga',
    'marti',
    'ebabil',
    'sumru',
    'flamingo',
    'penguen',
    'papagan',
    'kanarya',
    'ordek',
    'anka',
    'grifon',
    'atmaca',
    'sahin',
    'devekusu',
  ])) {
    return Body.bird;
  }
  final role = item.role ?? '';
  if (['Hava', 'Kuş', 'Uçan', 'Süzülme', 'Gece', 'Çeviklik'].contains(role)) return Body.bird;
  if (['Su', 'Deniz'].contains(role)) return Body.fish;
  if (role == 'Sürüngen') return Body.lizard;
  if (c.group.startsWith('Hayvan')) {
    return switch (c.arena) {
      'sky' => Body.bird,
      'ocean' => Body.fish,
      _ => Body.quad,
    };
  }
  return Body.human;
}

/// Fotoğraflardan çıkarılmış baskın renkler (tool/make_item_colors.py).
class ItemColors {
  static Map<String, List<Color>>? _map;

  static Future<void> load() async {
    if (_map != null) return;
    try {
      final raw = jsonDecode(await rootBundle.loadString('assets/data/item_colors.json')) as Map<String, dynamic>;
      _map = raw.map(
        (k, v) => MapEntry(k, [
          for (final s in (v as List).cast<String>()) Color(int.parse('FF${s.substring(1)}', radix: 16)),
        ]),
      );
    } catch (_) {
      _map = {};
    }
  }

  static List<Color>? of(Item item) => _map?[item.image?.asset];
}

/// Okunaklı olsun diye çok koyu/soluk renkleri biraz canlandırır.
Color _vivid(Color c) {
  final h = HSLColor.fromColor(c);
  return h.withLightness(h.lightness.clamp(0.28, 0.72)).withSaturation(min(1.0, h.saturation * 1.25 + 0.08)).toColor();
}

class PixelFighterPainter extends CustomPainter {
  PixelFighterPainter({
    required this.body,
    required this.primary,
    required this.secondary,
    required this.facingLeft,
    this.flash = 0,
    this.frame = 0,
    this.ko = 0,
    this.shield = false,
    this.custom,
    this.airborne = false,
  });

  /// Havadayken kendi gölgesini çizmez (gölge yerde ayrıca çizilir).
  final bool airborne;

  /// Kendine özel çizimi olan kart (süper kahramanlar): ızgara + renkler.
  final (List<String>, Map<String, Color>)? custom;

  final Body body;
  final Color primary, secondary;
  final bool facingLeft, shield;
  final double flash, ko; // ko 0..1 düşüş
  final int frame;

  static PixelFighterPainter forItem(
    Item item,
    Category c, {
    required Color fallback,
    required bool facingLeft,
    double flash = 0,
    int frame = 0,
    double ko = 0,
    bool shield = false,
    bool airborne = false,
  }) {
    final cols = ItemColors.of(item);
    final p = _vivid(cols?.first ?? fallback);
    var s = cols != null && cols.length > 1 ? cols[1] : Color.lerp(fallback, Colors.black, 0.4)!;
    // İki renk çok yakınsa ikinciyi koyulaştır.
    if ((p.computeLuminance() - s.computeLuminance()).abs() < 0.06) s = Color.lerp(p, Colors.black, 0.45)!;
    return PixelFighterPainter(
      body: bodyFor(item, c),
      primary: p,
      secondary: s,
      facingLeft: facingLeft,
      flash: flash,
      frame: frame,
      ko: ko,
      shield: shield,
      airborne: airborne,
      custom: c.id == 'superheroes' ? _heroCache.putIfAbsent(item.name, () => HeroLook.of(item.name)?.build()) : null,
    );
  }

  static final _heroCache = <String, (List<String>, Map<String, Color>)?>{};

  @override
  void paint(Canvas canvas, Size size) {
    final shape = custom?.$1 ?? _shapes[body]!;
    final pal = custom?.$2;
    const cols = 20, rows = 12;
    final u = min(size.width / (cols + 2), size.height / (rows + 2)).floorToDouble();
    if (u <= 0) return;
    final ox = ((size.width - cols * u) / 2).roundToDouble();
    final oy = (size.height - (rows + 1) * u).roundToDouble();
    canvas.save();
    // Gölge
    if (!airborne) canvas.drawOval(
      Rect.fromCenter(center: Offset(size.width / 2, oy + rows * u + u * 0.4), width: cols * u * 0.75, height: u * 1.6),
      Paint()..color = const Color(0x55000000),
    );
    if (facingLeft) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    if (ko > 0) {
      final pivot = Offset(size.width / 2, oy + rows * u);
      canvas.translate(pivot.dx, pivot.dy);
      canvas.rotate(-ko * pi / 2);
      canvas.translate(-pivot.dx, -pivot.dy);
    }
    String at(int x, int y) {
      if (y < 0 || y >= rows || x < 0 || x >= cols) return '.';
      final row = shape[y];
      return x < row.length ? row[x] : '.';
    }

    // Yürüme: alt iki satır (bacaklar) çift karede bir hücre kayar.
    double legShift(int y) => (frame.isOdd && y >= rows - 3) ? u * 0.5 : 0;
    Rect cell(int x, int y) => Rect.fromLTWH(ox + x * u + legShift(y), oy + y * u, u + 0.4, u + 0.4);

    final outline = Paint()..color = const Color(0xFF0B0A0E);
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        if (at(x, y) == '.') continue;
        canvas.drawRect(cell(x, y).inflate(u * 0.9), outline);
      }
    }
    final light = Color.lerp(primary, Colors.white, 0.35)!;
    final dark = Color.lerp(primary, Colors.black, 0.28)!;
    const skin = Color(0xFFE8B48A);
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        final ch = at(x, y);
        if (ch == '.') continue;
        var c = pal != null ? (pal[ch] ?? primary) : switch (ch) {
          '#' => primary,
          'd' => secondary,
          'l' => light,
          'a' => primary,
          'w' => const Color(0xFFF4F1E6),
          'e' => const Color(0xFF0B0A0E),
          's' => skin,
          _ => primary,
        };
        // Basit ışık: üst kenar açık, alt kenar koyu.
        if (ch == '#' && at(x, y - 1) == '.') c = light;
        if (ch == '#' && at(x, y + 1) == '.') c = dark;
        canvas.drawRect(cell(x, y), Paint()..color = c);
        if (ch == 'e') {
          canvas.drawRect(
            Rect.fromLTWH(cell(x, y).left, cell(x, y).top, u * 0.45, u * 0.45),
            Paint()..color = Colors.white,
          );
        }
      }
    }
    if (flash > 0) {
      final p = Paint()..color = Colors.white.withValues(alpha: (flash * 5).clamp(0.0, 0.85));
      for (var y = 0; y < rows; y++) {
        for (var x = 0; x < cols; x++) {
          if (at(x, y) != '.') canvas.drawRect(cell(x, y), p);
        }
      }
    }
    canvas.restore();
    if (shield) {
      final r = Rect.fromLTWH(ox - u, oy - u, cols * u + 2 * u, rows * u + 2 * u);
      final sx = facingLeft ? r.left : r.right - u * 2;
      for (var y = r.top; y < r.bottom; y += u) {
        canvas.drawRect(Rect.fromLTWH(sx, y, u * 2, u), Paint()..color = const Color(0xAA3FA9F5));
      }
      canvas.drawRect(
        Rect.fromLTWH(sx + (facingLeft ? 0 : u), r.top, u, r.height),
        Paint()..color = const Color(0xFFBFE6FF),
      );
    }
  }

  @override
  bool shouldRepaint(PixelFighterPainter o) =>
      o.flash != flash ||
      o.frame != frame ||
      o.ko != ko ||
      o.shield != shield ||
      o.body != body ||
      o.primary != primary ||
      o.custom != custom;
}
