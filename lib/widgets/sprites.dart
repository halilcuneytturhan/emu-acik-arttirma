import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'salon.dart';

/// EmuAstro tarzı pikselli, hacimli, metalik özel ikonlar.
///
/// Motor EmuAstro `lib/widgets/sprites.dart` ile aynıdır: her ikon SDF
/// katmanlarından oluşur, ışık sol üstten gelir, ton geçişleri 4x4 Bayer
/// düzenli dither ile pikselleştirilir. İkon şekilleri bu oyuna özeldir.
/// Her (tür, hücre sayısı) bir kez rasterlenip önbelleğe alınır.
typedef Sdf = double Function(double x, double y);

class _Layer {
  const _Layer(this.sdf, this.ramp, {this.sphereC, this.sphereR = 1, this.pillow = 0.25, this.bias = 0});
  final Sdf sdf;
  final List<Color> ramp;
  final Offset? sphereC;
  final double sphereR;
  final double pillow;
  final double bias;
}

const _bayer = [
  [0, 8, 2, 10],
  [12, 4, 14, 6],
  [3, 11, 1, 9],
  [15, 7, 13, 5],
];

// Paletler (koyu -> aydınlık). İlk on tanesi EmuAstro'dan birebir.
const rampGold = [
  Color(0xFF5E3F06),
  Color(0xFF9A6C0E),
  Color(0xFFD09D1F),
  Color(0xFFEFC64A),
  Color(0xFFFBE58E),
  Color(0xFFFFFBE6),
];
const rampViolet = [
  Color(0xFF241466),
  Color(0xFF3E25A8),
  Color(0xFF6243D8),
  Color(0xFF8F74F0),
  Color(0xFFC6B6FB),
  Color(0xFFF5F0FF),
];
const rampBlue = [
  Color(0xFF0A1866),
  Color(0xFF16349F),
  Color(0xFF2856D8),
  Color(0xFF5B8AF5),
  Color(0xFFA9C4FF),
  Color(0xFFEFF5FF),
];
const rampSteel = [
  Color(0xFF2E2E36),
  Color(0xFF55555F),
  Color(0xFF85858F),
  Color(0xFFB8B8C2),
  Color(0xFFE2E2EA),
  Color(0xFFFFFFFF),
];
const rampRed = [
  Color(0xFF4E0A0A),
  Color(0xFF8E1616),
  Color(0xFFCB2B23),
  Color(0xFFEE5A45),
  Color(0xFFFFA58F),
  Color(0xFFFFEDE6),
];
const rampOrange = [
  Color(0xFF5A2604),
  Color(0xFF9A4A0A),
  Color(0xFFD27417),
  Color(0xFFF0A040),
  Color(0xFFFFD08E),
  Color(0xFFFFF4E4),
];
const rampPink = [
  Color(0xFF5C0A30),
  Color(0xFF9A1A55),
  Color(0xFFD23C80),
  Color(0xFFF07AAE),
  Color(0xFFFFC2DC),
  Color(0xFFFFF1F7),
];
const rampIndigo = [
  Color(0xFF0E0A2E),
  Color(0xFF221A5C),
  Color(0xFF3A3090),
  Color(0xFF6458BE),
  Color(0xFFA79DE6),
  Color(0xFFEDEAFF),
];
const rampLilac = [
  Color(0xFF3A2A7A),
  Color(0xFF6A55C0),
  Color(0xFF9C8BE8),
  Color(0xFFC7BCF8),
  Color(0xFFE9E3FF),
  Color(0xFFFFFFFF),
];
const rampGreen = [
  Color(0xFF06331F),
  Color(0xFF0B6646),
  Color(0xFF138A60),
  Color(0xFF2FBF86),
  Color(0xFF9EEBC8),
  Color(0xFFEFFFF7),
];
const rampLime = [
  Color(0xFF2A3306),
  Color(0xFF55660B),
  Color(0xFF8DA614),
  Color(0xFFC6E02E),
  Color(0xFFE6F58A),
  Color(0xFFFBFFE0),
];
const rampWhite = [
  Color(0xFF6E6B78),
  Color(0xFF9D9AA8),
  Color(0xFFC9C6D2),
  Color(0xFFE6E4EC),
  Color(0xFFF6F5FA),
  Color(0xFFFFFFFF),
];
const rampDark = [
  Color(0xFF09080C),
  Color(0xFF141318),
  Color(0xFF1E1D24),
  Color(0xFF2A2931),
  Color(0xFF3A3940),
  Color(0xFF55545C),
];
const rampBrown = [
  Color(0xFF2E1606),
  Color(0xFF5A300F),
  Color(0xFF8A4E1E),
  Color(0xFFB8763A),
  Color(0xFFE0AE72),
  Color(0xFFFFE6C4),
];
const rampCream = [
  Color(0xFF7A5A2E),
  Color(0xFFB08A52),
  Color(0xFFDDBE86),
  Color(0xFFF2DDB1),
  Color(0xFFFFF1D6),
  Color(0xFFFFFCF3),
];

// ---------------------------------------------------------------- SDF yardımcıları

double _circle(double x, double y, double cx, double cy, double r) =>
    math.sqrt((x - cx) * (x - cx) + (y - cy) * (y - cy)) - r;

double _box(double x, double y, double cx, double cy, double hw, double hh, double r) {
  final qx = (x - cx).abs() - hw + r, qy = (y - cy).abs() - hh + r;
  final ox = math.max(qx, 0.0), oy = math.max(qy, 0.0);
  return math.sqrt(ox * ox + oy * oy) + math.min(math.max(qx, qy), 0.0) - r;
}

double _ellipse(double x, double y, double cx, double cy, double rx, double ry) {
  final dx = (x - cx) / rx, dy = (y - cy) / ry;
  return (math.sqrt(dx * dx + dy * dy) - 1) * math.min(rx, ry);
}

/// Çokgen işaretli uzaklığı (Inigo Quilez).
double _poly(double x, double y, List<Offset> v) {
  var d = double.infinity;
  var s = 1.0;
  for (var i = 0, j = v.length - 1; i < v.length; j = i, i++) {
    final ex = v[j].dx - v[i].dx, ey = v[j].dy - v[i].dy;
    final wx = x - v[i].dx, wy = y - v[i].dy;
    final t = ((wx * ex + wy * ey) / (ex * ex + ey * ey)).clamp(0.0, 1.0);
    final bx = wx - ex * t, by = wy - ey * t;
    d = math.min(d, bx * bx + by * by);
    final c1 = y >= v[i].dy, c2 = y < v[j].dy, c3 = ex * wy > ey * wx;
    if ((c1 && c2 && c3) || (!c1 && !c2 && !c3)) s = -s;
  }
  return s * math.sqrt(d);
}

double _sub(double a, double b) => math.max(a, -b);
double _uni(double a, double b) => math.min(a, b);
double _int(double a, double b) => math.max(a, b);

_Layer _sph(List<Color> r, double rad, {double cx = 0, double cy = 0, double bias = 0}) =>
    _Layer((x, y) => _circle(x, y, cx, cy, rad), r, sphereC: Offset(cx, cy), sphereR: rad, bias: bias);

/// Kategoriye özel ikon; tanımlı değilse arena türünün ikonu.
String spriteForCategory(String id, String arena) => _byCategory[id] ?? spriteForArena(arena);

const _byCategory = {
  'superlig_best': 'ball',
  'superlig_legends': 'medal',
  'world_best': 'c_worldball',
  'football_legends': 'trophy',
  'future_stars': 'c_boot',
  'top_scorers': 'goal',
  'goalkeepers': 'glove',
  'football_clubs': 'shield',
  'national_teams': 'flag',
  'coaches': 'clipboard',
  'basketball_stars': 'basket',
  'tennis_stars': 'tennis',
  'motorsport_stars': 'c_helmet',
  'combat_stars': 'c_belt',
  'boxing_stars': 'c_bglove',
  'mma_stars': 'c_cage',
  'wrestling_stars': 'c_laurel',
  'judo_stars': 'c_judobelt',
  'volleyball_stars': 'volley',
  'fencing_stars': 'c_foil',
  'weightlifting_stars': 'c_barbell',
  'gymnastics_stars': 'c_ribbon',
  'hockey_stars': 'c_puck',
  'handball_stars': 'c_hand',
  'waterpolo_stars': 'c_wave',
  'ski_stars': 'c_skis',
  'skating_stars': 'c_skate',
  'archery_stars': 'c_target',
  'cycling_stars': 'c_bike',
  'rowing_stars': 'c_oar',
  'curling_stars': 'c_stone',
  'taekwondo_stars': 'c_paddle',
  'athletics_stars': 'c_shoe',
  'swimming_stars': 'c_goggles',
  'strongest_animals': 'paw',
  'dangerous_animals': 'tooth',
  'fastest_animals': 'c_speed',
  'sea_rulers': 'c_fin',
  'sky_rulers': 'c_bird',
  'cute_animals': 'heart',
  'dinosaurs': 'bone',
  'mythic_creatures': 'c_horn',
  'emu_characters': 'paw',
  'superheroes': 'mask',
  'supervillains': 'skull',
  'superpowers': 'bolt',
  'element_powers': 'flame',
  'daily_powers': 'clock',
  'flawed_powers': 'c_crack',
  'spells': 'potion',
  'legendary_items': 'sword',
  'tr_series': 'tv',
  'foreign_series': 'c_remote',
  'movie_characters': 'film',
  'anime_characters': 'c_onigiri',
  'cartoon_characters': 'pencil',
  'game_characters': 'gamepad',
  'video_games': 'tv',
  'console_games': 'gamepad',
  'mobile_games': 'phone',
  'turkish_rappers': 'mic',
  'foreign_rappers': 'mic',
  'horror_characters': 'ghost',
  'zombie_team': 'c_brain',
  'island_bag': 'palm',
  'space_mission': 'rocket',
  'medieval_army': 'castle',
  'own_kingdom': 'crown',
  'city_building': 'city',
  'dream_garage': 'car',
  'classic_cars': 'c_steering',
  'all_terrain': 'c_tire',
  'dream_house': 'house',
  'game_room': 'dice',
  'tech_basket': 'phone',
  'turkish_cuisine': 'bowl',
  'world_cuisine': 'c_sushi',
  'desserts': 'cupcake',
  'street_food': 'c_simit',
  'breakfast': 'egg',
  'restaurant': 'c_chef',
  'world_tour': 'globe',
  'turkey_tour': 'balloon',
  'holiday_plan': 'sun',
  'iconic_places': 'pin',
  'concert_lineup': 'mic',
  'profession_team': 'briefcase',
  'inventions': 'bulb',
  'dream_five': 'gem',
  'tale_heroes': 'book',
  'pirate_crew': 'c_anchor',
  'home_appliances': 'c_fridge',
  'fruits': 'c_apple',
  'recipe_burger': 'c_burger',
  'recipe_pizza': 'pizza',
  'recipe_durum': 'c_wrap',
  'recipe_pasta': 'c_pasta',
  'recipe_toast': 'c_toast',
  'recipe_waffle': 'c_waffle',
  'olympic_sports': 'c_rings',
  'solar_system': 'c_planet',
  'insect_army': 'c_bird',
  'drinks': 'c_chef',
  'turkey_cities': 'pin',
  'scientists': 'bulb',
  'pets': 'c_kennel',
};

/// Arena türü → kategori ikonu.
String spriteForArena(String arena) => switch (arena) {
  'pitch' => 'ball',
  'tournament' => 'trophy',
  'board' => 'clipboard',
  'team' => 'people',
  'wild' => 'paw',
  'ocean' => 'fish',
  'sky' => 'cloud',
  'realm' => 'castle',
  'city' => 'city',
  'power' => 'bolt',
  'haunted' => 'ghost',
  'camp' => 'tent',
  'space' => 'rocket',
  'kingdom' => 'crown',
  'garage' => 'car',
  'house' => 'house',
  'gameroom' => 'gamepad',
  'table' => 'bowl',
  'dessert' => 'cupcake',
  'map' => 'pin',
  'stage' => 'mic',
  _ => 'star',
};

List<_Layer> _layers(String kind) {
  switch (kind) {
    // ---- arayüz ----
    case 'robot':
      return [
        _Layer((x, y) => _box(x, y, 0, -.66, .06, .14, .02), rampSteel, pillow: .1),
        _sph(rampRed, .13, cx: 0, cy: -.82),
        _Layer((x, y) => _box(x, y, 0, .02, .66, .56, .2), rampSteel, pillow: .35),
        _Layer(
          (x, y) => _uni(_box(x, y, -.74, .02, .08, .2, .05), _box(x, y, .74, .02, .08, .2, .05)),
          rampSteel,
          pillow: .1,
        ),
        _Layer((x, y) => _box(x, y, 0, -.02, .5, .34, .12), rampIndigo, pillow: .12),
        _sph(rampBlue, .12, cx: -.22, cy: -.06, bias: .2),
        _sph(rampBlue, .12, cx: .22, cy: -.06, bias: .2),
        _Layer((x, y) => _box(x, y, 0, .2, .2, .035, .02), rampBlue, pillow: .05, bias: .2),
      ];
    case 'people':
      return [
        _Layer(
          (x, y) => _uni(_circle(x, y, .3, -.38, .2), _sub(_circle(x, y, .3, .35, .38), -(y - .32))),
          rampLilac,
          pillow: .2,
        ),
        _Layer(
          (x, y) => _uni(_circle(x, y, -.2, -.2, .24), _sub(_circle(x, y, -.2, .62, .48), -(y - .55))),
          rampViolet,
          pillow: .25,
        ),
      ];
    case 'globe':
      return [
        _sph(rampBlue, .74),
        _Layer(
          (x, y) {
            final land = _uni(
              _uni(_ellipse(x, y, -.22, -.25, .3, .22), _ellipse(x, y, -.05, .3, .18, .3)),
              _uni(_ellipse(x, y, .38, -.05, .2, .26), _ellipse(x, y, .3, .45, .14, .1)),
            );
            return _int(land, _circle(x, y, 0, 0, .72));
          },
          rampGreen,
          sphereC: Offset.zero,
          sphereR: .74,
          bias: .05,
        ),
      ];
    case 'eye':
      return [
        _Layer((x, y) => _int(_circle(x, y, 0, .62, .98), _circle(x, y, 0, -.62, .98)), rampWhite, pillow: .25),
        _sph(rampBlue, .3),
        _sph(rampDark, .13, bias: .1),
        _sph(rampWhite, .06, cx: -.1, cy: -.1, bias: .4),
      ];
    case 'mystery':
      return [
        _Layer(
          (x, y) {
            final ring = (_circle(x, y, 0, -.28, .36)).abs() - .13;
            final arc = (x < -.05 && y > -.2) ? 9.0 : ring;
            final stem = _box(x, y, .04, .2, .13, .2, .05);
            final dot = _circle(x, y, .04, .68, .15);
            return _uni(_uni(arc, stem), dot);
          },
          rampGold,
          pillow: .16,
        ),
      ];
    case 'gallery':
      return [
        _Layer((x, y) => _box(x, y, 0, 0, .78, .62, .14), rampSteel, pillow: .25),
        _Layer((x, y) => _box(x, y, 0, 0, .64, .48, .06), rampBlue, pillow: .1),
        _Layer(
          (x, y) => _int(
            _poly(x, y, const [
              Offset(-.64, .48),
              Offset(-.2, -.1),
              Offset(.1, .22),
              Offset(.3, .02),
              Offset(.64, .48),
            ]),
            _box(x, y, 0, 0, .64, .48, .06),
          ),
          rampGreen,
          pillow: .1,
        ),
        _sph(rampGold, .13, cx: .34, cy: -.22, bias: .1),
      ];
    case 'search':
      return [
        _Layer(
          (x, y) {
            final rx = (x + y) * .7071, ry = (y - x) * .7071;
            return _box(rx, ry, .62, 0, .26, .11, .08);
          },
          rampBrown,
          pillow: .12,
        ),
        _Layer((x, y) => (_circle(x, y, -.14, -.14, .42)).abs() - .11, rampGold, pillow: .12),
        _Layer(
          (x, y) => _circle(x, y, -.14, -.14, .31),
          rampBlue,
          sphereC: const Offset(-.14, -.14),
          sphereR: .31,
          bias: .1,
        ),
      ];
    case 'cloud':
      return [
        _Layer(
          (x, y) => _uni(
            _uni(_circle(x, y, -.32, .1, .3), _circle(x, y, .05, -.12, .4)),
            _uni(_circle(x, y, .4, .1, .3), _box(x, y, 0, .25, .62, .16, .15)),
          ),
          rampWhite,
          pillow: .35,
        ),
      ];
    case 'star':
      return [
        _Layer(
          (x, y) {
            final v = math.pow(x.abs(), .55) + math.pow((y * 1.05).abs(), .55);
            return (v - .92) * .6;
          },
          rampLilac,
          pillow: .35,
          bias: .05,
        ),
      ];
    case 'up':
      return [
        _Layer(
          (x, y) => _poly(x, y, const [
            Offset(0, -.8),
            Offset(.72, .02),
            Offset(.3, .02),
            Offset(.3, .76),
            Offset(-.3, .76),
            Offset(-.3, .02),
            Offset(-.72, .02),
          ]),
          rampGold,
          pillow: .2,
        ),
      ];
    case 'check':
      return [
        _Layer(
          (x, y) => _poly(x, y, const [
            Offset(-.78, -.02),
            Offset(-.5, -.3),
            Offset(-.18, .02),
            Offset(.5, -.66),
            Offset(.78, -.38),
            Offset(-.18, .58),
          ]),
          rampGreen,
          pillow: .2,
        ),
      ];

    // ---- kategori arenaları ----
    case 'ball':
      return [
        _sph(rampWhite, .76),
        _Layer(
          (x, y) {
            final c = _poly(x, y, [
              for (var k = 0; k < 5; k++)
                Offset(
                  .24 * math.cos(-math.pi / 2 + k * 2 * math.pi / 5),
                  .24 * math.sin(-math.pi / 2 + k * 2 * math.pi / 5),
                ),
            ]);
            var d = c;
            for (var k = 0; k < 5; k++) {
              final a = -math.pi / 2 + k * 2 * math.pi / 5 + math.pi / 5;
              d = _uni(d, _circle(x, y, .66 * math.cos(a), .66 * math.sin(a), .2));
            }
            return _int(d, _circle(x, y, 0, 0, .74));
          },
          rampDark,
          sphereC: Offset.zero,
          sphereR: .76,
          bias: .1,
        ),
      ];
    case 'trophy':
      return [
        _Layer((x, y) => _box(x, y, 0, .7, .42, .12, .04), rampBrown, pillow: .12),
        _Layer(
          (x, y) => _uni(_box(x, y, 0, .24, .08, .22, .02), _box(x, y, 0, .5, .26, .06, .02)),
          rampGold,
          pillow: .1,
        ),
        _Layer(
          (x, y) => _uni((_circle(x, y, -.54, -.28, .2)).abs() - .07, (_circle(x, y, .54, -.28, .2)).abs() - .07),
          rampGold,
          pillow: .08,
        ),
        _Layer((x, y) => _int(_circle(x, y, 0, -.5, .54), -.5 - y), rampGold, pillow: .3),
        _Layer((x, y) => _box(x, y, 0, -.54, .54, .08, .04), rampGold, pillow: .1, bias: .1),
      ];
    case 'clipboard':
      return [
        _Layer((x, y) => _box(x, y, 0, .08, .6, .8, .12), rampBrown, pillow: .3),
        _Layer((x, y) => _box(x, y, 0, .14, .46, .62, .04), rampWhite, pillow: .08),
        _Layer(
          (x, y) {
            var d = 9.0;
            for (final yy in [-.12, .12, .36]) {
              d = _uni(d, _box(x, y, 0, yy, .3, .035, .02));
            }
            return d;
          },
          rampSteel,
          pillow: .04,
        ),
        _Layer((x, y) => _box(x, y, 0, -.66, .24, .12, .06), rampSteel, pillow: .15),
      ];
    case 'paw':
      return [
        _Layer((x, y) => _uni(_ellipse(x, y, 0, .32, .38, .3), _ellipse(x, y, 0, .5, .3, .2)), rampOrange, pillow: .3),
        _Layer(
          (x, y) => _uni(
            _uni(_ellipse(x, y, -.55, -.08, .15, .19), _ellipse(x, y, -.22, -.42, .15, .2)),
            _uni(_ellipse(x, y, .22, -.42, .15, .2), _ellipse(x, y, .55, -.08, .15, .19)),
          ),
          rampOrange,
          pillow: .2,
        ),
      ];
    case 'fish':
      return [
        _Layer(
          (x, y) => _poly(x, y, const [Offset(.38, 0), Offset(.86, -.38), Offset(.78, 0), Offset(.86, .38)]),
          rampBlue,
          pillow: .12,
        ),
        _Layer((x, y) => _ellipse(x, y, -.12, 0, .62, .4), rampBlue, pillow: .35),
        _Layer(
          (x, y) => _poly(x, y, const [Offset(-.25, -.36), Offset(.1, -.62), Offset(.2, -.34)]),
          rampBlue,
          pillow: .08,
        ),
        _sph(rampWhite, .1, cx: -.44, cy: -.08, bias: .2),
        _sph(rampDark, .05, cx: -.44, cy: -.08),
      ];
    case 'castle':
      return [
        _Layer(
          (x, y) {
            final body = _box(x, y, 0, .35, .7, .45, .02);
            var crenels = 9.0;
            for (var k = -2; k <= 2; k++) {
              crenels = _uni(crenels, _box(x, y, k * .3, -.16, .1, .1, .01));
            }
            final tower = _uni(_box(x, y, -.55, -.05, .16, .55, .02), _box(x, y, .55, -.05, .16, .55, .02));
            return _sub(
              _uni(_uni(body, crenels), tower),
              _sub(_box(x, y, 0, .62, .17, .2, .0), -(_circle(x, y, 0, .44, .17))),
            );
          },
          rampSteel,
          pillow: .25,
        ),
        _Layer(
          (x, y) => _uni(
            _poly(x, y, const [Offset(-.75, -.58), Offset(-.55, -.95), Offset(-.35, -.58)]),
            _poly(x, y, const [Offset(.35, -.58), Offset(.55, -.95), Offset(.75, -.58)]),
          ),
          rampRed,
          pillow: .1,
        ),
      ];
    case 'city':
      return [
        _Layer(
          (x, y) {
            final b = _uni(
              _uni(_box(x, y, -.48, .25, .24, .55, .03), _box(x, y, 0, -.02, .24, .82, .03)),
              _box(x, y, .5, .36, .22, .44, .03),
            );
            var w = 9.0;
            for (final cx in [-.54, -.42, -.06, .06, .44, .56]) {
              for (var r = 0; r < 5; r++) {
                w = _uni(w, _box(x, y, cx, -.6 + r * .3, .035, .06, .0));
              }
            }
            return _sub(b, w);
          },
          rampBlue,
          pillow: .2,
        ),
      ];
    case 'bolt':
      return [
        _Layer(
          (x, y) => _poly(x, y, const [
            Offset(.3, -.95),
            Offset(-.66, .16),
            Offset(-.08, .16),
            Offset(-.3, .95),
            Offset(.68, -.22),
            Offset(.1, -.22),
          ]),
          rampGold,
          pillow: .2,
        ),
      ];
    case 'play':
      return [
        _Layer((x, y) => _circle(x, y, 0, 0, .9), rampRed, pillow: .3),
        _Layer(
          (x, y) => _poly(x, y, const [Offset(-.3, -.52), Offset(.56, 0), Offset(-.3, .52)]),
          rampWhite,
          pillow: .1,
        ),
      ];
    case 'tri':
      return [
        _Layer(
          (x, y) => _poly(x, y, const [Offset(-.62, -.86), Offset(.82, 0), Offset(-.62, .86)]),
          rampWhite,
          pillow: .3,
        ),
      ];
    case 'plusw':
      return [
        _Layer((x, y) => _uni(_box(x, y, 0, 0, .8, .26, .08), _box(x, y, 0, 0, .26, .8, .08)), rampWhite, pillow: .3),
      ];
    case 'plus':
      return [
        _Layer((x, y) => _uni(_box(x, y, 0, 0, .8, .26, .08), _box(x, y, 0, 0, .26, .8, .08)), rampGreen, pillow: .3),
      ];
    case 'hash':
      return [
        _Layer(
          (x, y) {
            var d = _uni(_box(x, y, 0, -.3, .8, .13, .03), _box(x, y, 0, .3, .8, .13, .03));
            d = _uni(d, _box(x - y * .18, y, -.3, 0, .13, .82, .03));
            return _uni(d, _box(x - y * .18, y, .3, 0, .13, .82, .03));
          },
          rampGold,
          pillow: .25,
        ),
      ];
    case 'share':
      return [
        _Layer(
          (x, y) => _uni(
            _sub(_box(x, y, 0, .32, .7, .52, .1), _box(x, y, 0, .16, .44, .52, .04)),
            _uni(
              _box(x, y, 0, -.12, .18, .56, .03),
              _poly(x, y, const [Offset(0, -.96), Offset(.52, -.42), Offset(-.52, -.42)]),
            ),
          ),
          rampGold,
          pillow: .25,
        ),
      ];
    case 'copy':
      return [
        _Layer((x, y) => _box(x, y, -.16, -.16, .5, .6, .1), rampSteel, pillow: .25),
        _Layer((x, y) => _box(x, y, .18, .2, .5, .6, .1), rampWhite, pillow: .25),
      ];
    case 'ok':
      return [
        _Layer((x, y) => _circle(x, y, 0, 0, .9), rampGreen, pillow: .3),
        _Layer(
          (x, y) => _poly(x, y, const [
            Offset(-.58, -.02),
            Offset(-.36, -.24),
            Offset(-.14, -.02),
            Offset(.36, -.5),
            Offset(.58, -.28),
            Offset(-.14, .44),
          ]),
          rampWhite,
          pillow: .1,
        ),
      ];
    case 'hourglass':
      return [
        _Layer(
          (x, y) => _uni(_box(x, y, 0, -.82, .62, .1, .04), _box(x, y, 0, .82, .62, .1, .04)),
          rampBrown,
          pillow: .25,
        ),
        _Layer(
          (x, y) => _poly(x, y, const [
            Offset(-.48, -.72),
            Offset(.48, -.72),
            Offset(.08, 0),
            Offset(.48, .72),
            Offset(-.48, .72),
            Offset(-.08, 0),
          ]),
          rampWhite,
          pillow: .3,
        ),
        _Layer(
          (x, y) => _uni(
            _poly(x, y, const [Offset(-.3, -.42), Offset(.3, -.42), Offset(0, -.08)]),
            _poly(x, y, const [Offset(0, .3), Offset(.38, .66), Offset(-.38, .66)]),
          ),
          rampGold,
          pillow: .1,
        ),
      ];
    case 'info':
      return [
        _Layer((x, y) => _circle(x, y, 0, 0, .9), rampBlue, pillow: .3),
        _Layer((x, y) => _uni(_circle(x, y, 0, -.44, .14), _box(x, y, 0, .2, .13, .4, .04)), rampWhite, pillow: .1),
      ];
    case 'question':
      return [
        _Layer((x, y) => _circle(x, y, 0, 0, .9), rampGold, pillow: .3),
        _Layer(
          (x, y) {
            final ring = (y < -.22 || x > 0) && y < .05
                ? _sub(_circle(x, y, 0, -.22, .36), _circle(x, y, 0, -.22, .16))
                : 1.0;
            return _uni(_uni(ring, _box(x, y, 0, .16, .1, .14, .02)), _circle(x, y, 0, .5, .12));
          },
          rampDark,
          pillow: .05,
        ),
      ];
    case 'smile':
      return [
        _Layer((x, y) => _circle(x, y, 0, 0, .88), rampGold, pillow: .35),
        _Layer(
          (x, y) => _uni(
            _uni(_ellipse(x, y, -.3, -.2, .1, .15), _ellipse(x, y, .3, -.2, .1, .15)),
            (y > .12 ? _sub(_circle(x, y, 0, .06, .5), _circle(x, y, 0, .06, .36)) : 1.0),
          ),
          rampDark,
          pillow: .05,
        ),
      ];
    case 'lock':
      return [
        _Layer(
          (x, y) => _uni(
            y < -.3 ? _sub(_circle(x, y, 0, -.3, .44), _circle(x, y, 0, -.3, .26)) : 1.0,
            _uni(_box(x, y, -.35, -.15, .09, .17, 0), _box(x, y, .35, -.15, .09, .17, 0)),
          ),
          rampSteel,
          pillow: .25,
        ),
        _Layer((x, y) => _box(x, y, 0, .36, .62, .48, .1), rampGold, pillow: .3),
        _Layer((x, y) => _uni(_circle(x, y, 0, .28, .11), _box(x, y, 0, .46, .05, .14, 0)), rampDark, pillow: .05),
      ];
    case 'replay':
      return [
        _Layer(
          (x, y) => _uni(
            !(x < 0 && y < 0) ? _sub(_circle(x, y, 0, .06, .76), _circle(x, y, 0, .06, .46)) : 1.0,
            _poly(x, y, const [Offset(-.98, -.12), Offset(-.24, -.12), Offset(-.61, .34)]),
          ),
          rampGreen,
          pillow: .25,
        ),
      ];
    case 'dice':
      return [
        _Layer((x, y) => _box(x, y, 0, 0, .78, .78, .2), rampWhite, pillow: .35),
        _Layer(
          (x, y) => _uni(_uni(_circle(x, y, -.4, -.4, .2), _circle(x, y, 0, 0, .2)), _circle(x, y, .4, .4, .2)),
          rampRed,
          pillow: .05,
        ),
      ];
    case 'coin':
      return [
        _sph(rampGold, .86),
        _Layer((x, y) => _sub(_circle(x, y, 0, 0, .6), _circle(x, y, 0, 0, .46)), rampOrange, pillow: .05),
      ];
    case 'swap':
      return [
        _Layer(
          (x, y) => _uni(
            _box(x, y, -.12, -.36, .54, .17, .03),
            _poly(x, y, const [Offset(.34, -.76), Offset(.92, -.36), Offset(.34, .04)]),
          ),
          rampGold,
          pillow: .25,
        ),
        _Layer(
          (x, y) => _uni(
            _box(x, y, .12, .36, .54, .17, .03),
            _poly(x, y, const [Offset(-.34, -.04), Offset(-.92, .36), Offset(-.34, .76)]),
          ),
          rampBlue,
          pillow: .25,
        ),
      ];
    case 'mail':
      return [
        _Layer((x, y) => _box(x, y, 0, 0, .84, .58, .08), rampWhite, pillow: .3),
        _Layer(
          (x, y) => _sub(
            _poly(x, y, const [Offset(-.84, -.58), Offset(.84, -.58), Offset(0, .12)]),
            _poly(x, y, const [Offset(-.6, -.58), Offset(.6, -.58), Offset(0, -.06)]),
          ),
          rampRed,
          pillow: .05,
        ),
      ];
    case 'trash':
      return [
        _Layer(
          (x, y) => _uni(_box(x, y, 0, -.62, .7, .1, .03), _box(x, y, 0, -.78, .22, .1, .03)),
          rampSteel,
          pillow: .2,
        ),
        _Layer(
          (x, y) => _poly(x, y, const [Offset(-.56, -.46), Offset(.56, -.46), Offset(.44, .88), Offset(-.44, .88)]),
          rampRed,
          pillow: .3,
        ),
      ];
    case 'block':
      return [
        _Layer(
          (x, y) => _uni(
            _sub(_circle(x, y, 0, 0, .86), _circle(x, y, 0, 0, .6)),
            _int(_box((x + y) * .7071, (y - x) * .7071, 0, 0, .7, .13, 0), _circle(x, y, 0, 0, .7)),
          ),
          rampRed,
          pillow: .25,
        ),
      ];
    case 'chest':
      return [
        _Layer((x, y) => _box(x, y, 0, .18, .84, .56, .1), rampBrown, pillow: .3),
        _Layer((x, y) => _box(x, y, 0, -.5, .84, .22, .14), rampOrange, pillow: .3),
        _Layer((x, y) => _box(x, y, 0, -.08, .14, .2, .04), rampGold, pillow: .1),
      ];
    case 'chart':
      return [
        _Layer((x, y) => _box(x, y, -.56, .3, .25, .58, .06), rampRed, pillow: .25),
        _Layer((x, y) => _box(x, y, 0, .02, .25, .88, .06), rampGold, pillow: .25),
        _Layer((x, y) => _box(x, y, .56, .4, .25, .48, .06), rampGreen, pillow: .25),
      ];
    case 'book':
      return [
        _Layer(
          (x, y) => _uni(_box(x, y, -.42, 0, .4, .62, .06), _box(x, y, .42, 0, .4, .62, .06)),
          rampRed,
          pillow: .25,
        ),
        _Layer(
          (x, y) => _uni(_box(x, y, -.4, -.04, .32, .52, .03), _box(x, y, .4, -.04, .32, .52, .03)),
          rampCream,
          pillow: .2,
        ),
        _Layer(
          (x, y) {
            var d = 1.0;
            for (var k = 0; k < 3; k++) {
              d = _uni(d, _box(x, y, -.4, -.3 + k * .24, .2, .035, 0));
              d = _uni(d, _box(x, y, .4, -.3 + k * .24, .2, .035, 0));
            }
            return d;
          },
          rampBrown,
          pillow: 0,
        ),
      ];
    case 'grid':
      return [
        _Layer((x, y) => _box(x, y, -.47, -.47, .42, .42, .12), rampRed, pillow: .3),
        _Layer((x, y) => _box(x, y, .47, -.47, .42, .42, .12), rampGold, pillow: .3),
        _Layer((x, y) => _box(x, y, -.47, .47, .42, .42, .12), rampGreen, pillow: .3),
        _Layer((x, y) => _box(x, y, .47, .47, .42, .42, .12), rampBlue, pillow: .3),
      ];
    case 'person':
      return [
        _Layer(
          (x, y) => _uni(_circle(x, y, 0, -.42, .42), _int(_ellipse(x, y, 0, .7, .86, .62), y - .92)),
          rampWhite,
          pillow: .35,
        ),
      ];
    case 'wheel':
      double wedge(double x, double y, int k) {
        final a = (math.atan2(y, x) + math.pi * 2.25) % (math.pi * 2);
        final seg = (a / (math.pi / 4)).floor() % 4;
        return seg == k ? _circle(x, y, 0, 0, .74) : 1;
      }
      return [
        _Layer((x, y) => _circle(x, y, 0, 0, .94), rampGold, pillow: .3),
        _Layer((x, y) => wedge(x, y, 0), rampRed, pillow: .15),
        _Layer((x, y) => wedge(x, y, 1), rampGold, pillow: .15),
        _Layer((x, y) => wedge(x, y, 2), rampGreen, pillow: .15),
        _Layer((x, y) => wedge(x, y, 3), rampBlue, pillow: .15),
        _Layer((x, y) => _circle(x, y, 0, 0, .2), rampWhite, pillow: .3),
      ];
    case 'gear':
      return [
        _Layer(
          (x, y) {
            var d = _circle(x, y, 0, 0, .6);
            for (var k = 0; k < 8; k++) {
              final a = k * math.pi / 4;
              final c = math.cos(a), sn = math.sin(a);
              final rx = x * c + y * sn, ry = -x * sn + y * c;
              d = _uni(d, _box(rx, ry, .7, 0, .2, .16, .04));
            }
            return _sub(d, _circle(x, y, 0, 0, .26));
          },
          rampGold,
          pillow: .3,
        ),
      ];
    case 'gem':
      return [
        _Layer(
          (x, y) => _poly(x, y, const [
            Offset(-.42, -.62),
            Offset(.42, -.62),
            Offset(.86, -.16),
            Offset(0, .86),
            Offset(-.86, -.16),
          ]),
          rampBlue,
          pillow: .3,
        ),
        _Layer(
          (x, y) => _poly(x, y, const [Offset(-.3, -.5), Offset(.3, -.5), Offset(.5, -.2), Offset(-.5, -.2)]),
          rampWhite,
          pillow: .1,
        ),
      ];
    case 'ghost':
      return [
        _Layer(
          (x, y) {
            var body = _uni(_circle(x, y, 0, -.18, .56), _box(x, y, 0, .25, .56, .45, .02));
            for (var k = 0; k < 4; k++) {
              body = _sub(body, _circle(x, y, -.42 + k * .28, .78, .14));
            }
            return body;
          },
          rampWhite,
          pillow: .35,
        ),
        _Layer(
          (x, y) => _uni(_ellipse(x, y, -.2, -.2, .09, .13), _ellipse(x, y, .2, -.2, .09, .13)),
          rampDark,
          pillow: .05,
        ),
        _Layer((x, y) => _ellipse(x, y, 0, .12, .1, .08), rampDark, pillow: .05),
      ];
    case 'tent':
      return [
        _Layer(
          (x, y) => _poly(x, y, const [Offset(0, -.8), Offset(.82, .66), Offset(-.82, .66)]),
          rampOrange,
          pillow: .3,
        ),
        _Layer(
          (x, y) => _poly(x, y, const [Offset(0, -.1), Offset(.28, .66), Offset(-.28, .66)]),
          rampBrown,
          pillow: .08,
        ),
        _Layer((x, y) => _box(x, y, 0, .72, .9, .05, .02), rampBrown, pillow: .05),
      ];
    case 'rocket':
      return [
        _Layer(
          (x, y) => _uni(
            _poly(x, y, const [Offset(-.22, .2), Offset(-.5, .66), Offset(-.22, .5)]),
            _poly(x, y, const [Offset(.22, .2), Offset(.5, .66), Offset(.22, .5)]),
          ),
          rampRed,
          pillow: .1,
        ),
        _Layer((x, y) => _ellipse(x, y, 0, 0, .26, .7), rampSteel, pillow: .35),
        _Layer((x, y) => _int(_ellipse(x, y, 0, 0, .26, .7), y + .42), rampRed, pillow: .2),
        _sph(rampBlue, .12, cx: 0, cy: -.08, bias: .15),
        _Layer(
          (x, y) => _poly(x, y, const [Offset(-.12, .66), Offset(.12, .66), Offset(0, .95)]),
          rampOrange,
          pillow: .1,
          bias: .2,
        ),
      ];
    case 'crown':
      return [
        _Layer(
          (x, y) => _uni(
            _poly(x, y, const [
              Offset(-.75, .45),
              Offset(-.8, -.4),
              Offset(-.4, .02),
              Offset(0, -.6),
              Offset(.4, .02),
              Offset(.8, -.4),
              Offset(.75, .45),
            ]),
            _box(x, y, 0, .55, .76, .13, .04),
          ),
          rampGold,
          pillow: .25,
        ),
        _sph(rampRed, .1, cx: 0, cy: .55, bias: .1),
        _sph(rampBlue, .08, cx: -.45, cy: .55, bias: .1),
        _sph(rampBlue, .08, cx: .45, cy: .55, bias: .1),
        _sph(rampGold, .09, cx: 0, cy: -.66, bias: .1),
      ];
    case 'car':
      return [
        _Layer(
          (x, y) => _uni(_box(x, y, 0, .15, .85, .24, .14), _box(x, y, -.05, -.18, .45, .22, .16)),
          rampRed,
          pillow: .3,
        ),
        _Layer(
          (x, y) => _uni(_box(x, y, -.26, -.18, .17, .14, .04), _box(x, y, .16, -.18, .17, .14, .04)),
          rampBlue,
          pillow: .06,
          bias: .1,
        ),
        _sph(rampDark, .2, cx: -.48, cy: .42),
        _sph(rampDark, .2, cx: .48, cy: .42),
        _sph(rampSteel, .08, cx: -.48, cy: .42),
        _sph(rampSteel, .08, cx: .48, cy: .42),
      ];
    case 'house':
      return [
        _Layer((x, y) => _box(x, y, 0, .32, .58, .45, .03), rampCream, pillow: .25),
        _Layer(
          (x, y) => _poly(x, y, const [Offset(0, -.82), Offset(.85, -.05), Offset(-.85, -.05)]),
          rampRed,
          pillow: .2,
        ),
        _Layer((x, y) => _box(x, y, 0, .52, .16, .25, .04), rampBrown, pillow: .08),
        _Layer((x, y) => _box(x, y, .36, .2, .11, .11, .02), rampBlue, pillow: .05, bias: .1),
      ];
    case 'gamepad':
      return [
        _Layer(
          (x, y) => _uni(_box(x, y, 0, 0, .78, .36, .3), _uni(_circle(x, y, -.5, .2, .32), _circle(x, y, .5, .2, .32))),
          rampIndigo,
          pillow: .35,
        ),
        _Layer(
          (x, y) => _uni(_box(x, y, -.42, 0, .2, .06, .02), _box(x, y, -.42, 0, .06, .2, .02)),
          rampSteel,
          pillow: .05,
        ),
        _sph(rampRed, .08, cx: .52, cy: -.08),
        _sph(rampGold, .08, cx: .36, cy: .08),
        _sph(rampGreen, .08, cx: .68, cy: .08),
      ];
    case 'bowl':
      return [
        _Layer(
          (x, y) {
            final s = _int(_circle(x, y, 0, -.05, .78), -(y + .02));
            return _uni(s, _box(x, y, 0, .8, .3, .06, .03));
          },
          rampRed,
          pillow: .3,
        ),
        _Layer((x, y) => _ellipse(x, y, 0, -.04, .74, .14), rampCream, pillow: .1, bias: .05),
        _Layer(
          (x, y) => _uni(_box(x, y, -.25, -.48, .05, .22, .05), _box(x, y, .2, -.55, .05, .25, .05)),
          rampWhite,
          pillow: .05,
        ),
      ];
    case 'cupcake':
      return [
        _Layer(
          (x, y) => _poly(x, y, const [Offset(-.55, .12), Offset(.55, .12), Offset(.38, .82), Offset(-.38, .82)]),
          rampPink,
          pillow: .2,
        ),
        _Layer((x, y) => _uni(_ellipse(x, y, 0, .02, .66, .26), _circle(x, y, 0, -.2, .42)), rampCream, pillow: .35),
        _sph(rampRed, .16, cx: 0, cy: -.68),
      ];
    case 'pin':
      return [
        _Layer(
          (x, y) => _sub(
            _uni(_circle(x, y, 0, -.22, .5), _poly(x, y, const [Offset(-.42, 0), Offset(.42, 0), Offset(0, .9)])),
            _circle(x, y, 0, -.22, .18),
          ),
          rampRed,
          pillow: .3,
        ),
      ];
    case 'mic':
      return [
        _Layer(
          (x, y) => _uni(_box(x, y, 0, .48, .1, .34, .04), _box(x, y, 0, .86, .28, .06, .03)),
          rampDark,
          pillow: .12,
        ),
        _Layer((x, y) => _box(x, y, 0, .08, .24, .14, .05), rampGold, pillow: .15),
        _sph(rampSteel, .38, cx: 0, cy: -.36),
      ];

    // ---- kategoriye özel ----
    case 'medal':
      return [
        _Layer(
          (x, y) => _uni(
            _poly(x, y, const [Offset(-.42, -.9), Offset(-.12, -.9), Offset(.08, -.2), Offset(-.2, -.2)]),
            _poly(x, y, const [Offset(.42, -.9), Offset(.12, -.9), Offset(-.08, -.2), Offset(.2, -.2)]),
          ),
          rampRed,
          pillow: .1,
        ),
        _sph(rampGold, .46, cy: .3),
        _Layer(
          (x, y) => _poly(x, y, [
            for (var k = 0; k < 10; k++)
              Offset(
                (k.isEven ? .24 : .1) * math.cos(-math.pi / 2 + k * math.pi / 5),
                .3 + (k.isEven ? .24 : .1) * math.sin(-math.pi / 2 + k * math.pi / 5),
              ),
          ]),
          rampCream,
          pillow: .08,
          bias: .1,
        ),
      ];
    case 'goal':
      return [
        _Layer(
          (x, y) {
            final frame = _sub(_box(x, y, 0, .05, .86, .55, .03), _box(x, y, 0, .12, .74, .52, .0));
            var net = 9.0;
            for (var k = -3; k <= 3; k++) {
              net = _uni(net, _box(x, y, k * .2, .12, .018, .5, 0));
            }
            for (var k = 0; k < 4; k++) {
              net = _uni(net, _box(x, y, 0, -.3 + k * .2, .74, .018, 0));
            }
            return _uni(frame, _int(net, _box(x, y, 0, .12, .74, .52, 0)));
          },
          rampWhite,
          pillow: .08,
        ),
        _sph(rampWhite, .2, cx: .3, cy: .5),
      ];
    case 'glove':
      return [
        _Layer(
          (x, y) {
            var d = _box(x, y, 0, .32, .46, .42, .2);
            for (var k = 0; k < 4; k++) {
              d = _uni(d, _box(x, y, -.33 + k * .22, -.32, .09, .34, .09));
            }
            final thumb = _box((x + y) * .7071 + .5, (y - x) * .7071 + .1, 0, 0, .1, .24, .09);
            return _uni(d, thumb);
          },
          rampOrange,
          pillow: .3,
        ),
        _Layer((x, y) => _box(x, y, 0, .7, .46, .1, .04), rampGreen, pillow: .08),
      ];
    case 'shield':
      return [
        _Layer(
          (x, y) => _uni(
            _box(x, y, 0, -.35, .66, .45, .14),
            _int(_circle(x, y, 0, -.35, 1.15), _box(x, y, 0, .25, .66, .62, 0)),
          ),
          rampBlue,
          pillow: .35,
        ),
        _Layer(
          (x, y) => _int(
            _uni(_box(x, y, 0, -.05, .1, .8, 0), _box(x, y, 0, -.25, .66, .1, 0)),
            _box(x, y, 0, -.05, .55, .65, .1),
          ),
          rampGold,
          pillow: .06,
          bias: .05,
        ),
      ];
    case 'flag':
      return [
        _Layer((x, y) => _box(x, y, -.62, 0, .06, .9, .03), rampSteel, pillow: .1),
        _Layer(
          (x, y) => _poly(x, y, const [
            Offset(-.56, -.8),
            Offset(.8, -.6),
            Offset(.7, -.12),
            Offset(.84, .3),
            Offset(-.56, .14),
          ]),
          rampRed,
          pillow: .25,
        ),
        _Layer(
          (x, y) => _sub(_circle(x, y, .02, -.32, .22), _circle(x, y, .1, -.32, .18)),
          rampWhite,
          pillow: .05,
          bias: .2,
        ),
      ];
    case 'basket':
      return [
        _sph(rampOrange, .76),
        _Layer(
          (x, y) {
            final r = math.sqrt(x * x + y * y);
            final v = _box(x, y, 0, 0, .055, .76, 0), h = _box(x, y, 0, 0, .76, .055, 0);
            final arcs = _uni((_circle(x, y, -1.0, 0, .62)).abs() - .055, (_circle(x, y, 1.0, 0, .62)).abs() - .055);
            return r < .74 ? _uni(_uni(v, h), arcs) : 9;
          },
          rampDark,
          pillow: .05,
        ),
      ];
    case 'volley':
      return [
        _sph(rampWhite, .76),
        _Layer(
          (x, y) => math.sqrt(x * x + y * y) < .72 ? _circle(x, y, -.5, .55, .6) + .03 : 9,
          rampBlue,
          pillow: .1,
        ),
        _Layer(
          (x, y) => math.sqrt(x * x + y * y) < .72 ? _circle(x, y, .55, -.5, .55) + .03 : 9,
          rampGold,
          pillow: .1,
        ),
      ];
    case 'tennis':
      return [
        _sph(rampLime, .76),
        _Layer(
          (x, y) {
            final r = math.sqrt(x * x + y * y);
            final arcs = _uni((_circle(x, y, -1.05, 0, .66)).abs() - .06, (_circle(x, y, 1.05, 0, .66)).abs() - .06);
            return r < .74 ? arcs : 9;
          },
          rampWhite,
          pillow: .05,
        ),
      ];
    case 'tooth':
      return [
        _Layer(
          (x, y) => _uni(
            _poly(x, y, const [Offset(-.5, -.4), Offset(.5, -.4), Offset(.08, .9)]),
            _ellipse(x, y, 0, -.45, .52, .3),
          ),
          rampWhite,
          pillow: .3,
        ),
      ];
    case 'heart':
      return [
        _Layer(
          (x, y) => _uni(
            _uni(_circle(x, y, -.32, -.22, .38), _circle(x, y, .32, -.22, .38)),
            _poly(x, y, const [Offset(-.68, -.08), Offset(.68, -.08), Offset(0, .78)]),
          ),
          rampPink,
          pillow: .35,
        ),
      ];
    case 'bone':
      return [
        _Layer(
          (x, y) {
            final rx = (x - y) * .7071, ry = (x + y) * .7071;
            return _uni(
              _box(rx, ry, 0, 0, .52, .12, .06),
              _uni(
                _uni(_circle(rx, ry, -.58, -.14, .16), _circle(rx, ry, -.58, .14, .16)),
                _uni(_circle(rx, ry, .58, -.14, .16), _circle(rx, ry, .58, .14, .16)),
              ),
            );
          },
          rampCream,
          pillow: .25,
        ),
      ];
    case 'mask':
      return [
        _Layer(
          (x, y) => _sub(
            _uni(_ellipse(x, y, -.36, 0, .42, .3), _ellipse(x, y, .36, 0, .42, .3)),
            _uni(_ellipse(x, y, -.34, 0, .17, .11), _ellipse(x, y, .34, 0, .17, .11)),
          ),
          rampRed,
          pillow: .25,
        ),
        _Layer(
          (x, y) => _uni(_box(x, y, -.86, .06, .1, .05, .02), _box(x, y, .86, .06, .1, .05, .02)),
          rampRed,
          pillow: .05,
        ),
      ];
    case 'skull':
      return [
        _Layer(
          (x, y) => _sub(
            _uni(_circle(x, y, 0, -.18, .6), _box(x, y, 0, .48, .32, .26, .08)),
            _uni(
              _uni(_circle(x, y, -.24, -.12, .16), _circle(x, y, .24, -.12, .16)),
              _poly(x, y, const [Offset(0, .1), Offset(-.08, .26), Offset(.08, .26)]),
            ),
          ),
          rampWhite,
          pillow: .3,
        ),
      ];
    case 'flame':
      return [
        _Layer(
          (x, y) => _uni(
            _circle(x, y, 0, .3, .5),
            _poly(x, y, const [Offset(-.48, .2), Offset(-.1, -.92), Offset(.2, -.4), Offset(.3, -.62), Offset(.5, .2)]),
          ),
          rampOrange,
          pillow: .3,
        ),
        _Layer(
          (x, y) => _uni(
            _circle(x, y, 0, .44, .26),
            _poly(x, y, const [Offset(-.24, .38), Offset(0, -.2), Offset(.24, .38)]),
          ),
          rampGold,
          pillow: .2,
          bias: .1,
        ),
      ];
    case 'clock':
      return [
        _sph(rampSteel, .76),
        _Layer((x, y) => _circle(x, y, 0, 0, .6), rampWhite, pillow: .1),
        _Layer(
          (x, y) => _uni(_box(x, y, 0, -.2, .08, .28, .03), _box(x, y, .18, 0, .26, .08, .03)),
          rampDark,
          pillow: .03,
        ),
      ];
    case 'potion':
      return [
        _Layer((x, y) => _box(x, y, 0, -.68, .2, .12, .04), rampBrown, pillow: .1),
        _Layer((x, y) => _uni(_circle(x, y, 0, .3, .52), _box(x, y, 0, -.35, .16, .25, .02)), rampWhite, pillow: .3),
        _Layer(
          (x, y) => _int(_circle(x, y, 0, .3, .44), -(y - .12)),
          rampViolet,
          sphereC: const Offset(0, .3),
          sphereR: .44,
          bias: .05,
        ),
      ];
    case 'sword':
      return [
        _Layer(
          (x, y) {
            final rx = (x + y) * .7071, ry = (y - x) * .7071;
            return _poly(rx, ry, const [
              Offset(-.12, -.95),
              Offset(0, -1.1),
              Offset(.12, -.95),
              Offset(.12, .3),
              Offset(-.12, .3),
            ]);
          },
          rampSteel,
          pillow: .12,
        ),
        _Layer(
          (x, y) {
            final rx = (x + y) * .7071, ry = (y - x) * .7071;
            return _uni(_box(rx, ry, 0, .38, .38, .07, .03), _box(rx, ry, 0, .68, .08, .24, .03));
          },
          rampGold,
          pillow: .1,
        ),
      ];
    case 'tv':
      return [
        _Layer(
          (x, y) => _uni(
            _box((x - y) * .7071 + .25, (x + y) * .7071 + .45, 0, 0, .03, .22, .01),
            _box((x + y) * .7071 - .25, (y - x) * .7071 + .45, 0, 0, .03, .22, .01),
          ),
          rampSteel,
          pillow: .05,
        ),
        _Layer((x, y) => _box(x, y, 0, .15, .8, .58, .14), rampDark, pillow: .3),
        _Layer((x, y) => _box(x, y, -.1, .15, .58, .44, .08), rampBlue, pillow: .12, bias: .1),
        _sph(rampSteel, .07, cx: .64, cy: .0),
        _sph(rampSteel, .07, cx: .64, cy: .25),
      ];
    case 'film':
      return [
        _Layer(
          (x, y) {
            var d = _box(x, y, 0, 0, .82, .55, .06);
            for (var k = -3; k <= 3; k++) {
              d = _sub(d, _box(x, y, k * .22, -.45, .06, .05, .01));
              d = _sub(d, _box(x, y, k * .22, .45, .06, .05, .01));
            }
            return d;
          },
          rampDark,
          pillow: .15,
        ),
        _Layer(
          (x, y) => _uni(_box(x, y, -.38, 0, .3, .28, .03), _box(x, y, .38, 0, .3, .28, .03)),
          rampGold,
          pillow: .1,
          bias: .05,
        ),
      ];
    case 'pencil':
      return [
        _Layer(
          (x, y) {
            final rx = (x + y) * .7071, ry = (y - x) * .7071;
            return _box(rx, ry, -.05, 0, .58, .16, .04);
          },
          rampGold,
          pillow: .14,
        ),
        _Layer(
          (x, y) {
            final rx = (x + y) * .7071, ry = (y - x) * .7071;
            return _box(rx, ry, .62, 0, .1, .16 - (rx - .52) * 1.3 * .5, .01).clamp(-1.0, 1.0);
          },
          rampOrange,
          pillow: .08,
        ),
        _Layer(
          (x, y) {
            final rx = (x + y) * .7071, ry = (y - x) * .7071;
            return _box(rx, ry, -.7, 0, .09, .16, .03);
          },
          rampPink,
          pillow: .08,
        ),
      ];
    case 'palm':
      return [
        _Layer((x, y) => _ellipse(x, y, 0, .82, .7, .14), rampCream, pillow: .1),
        _Layer(
          (x, y) => _poly(x, y, const [Offset(-.02, -.3), Offset(.1, -.3), Offset(.16, .78), Offset(-.08, .78)]),
          rampBrown,
          pillow: .12,
        ),
        _Layer(
          (x, y) => _uni(
            _uni(_ellipse(x, y, -.38, -.42, .42, .13), _ellipse(x, y, .44, -.42, .42, .13)),
            _uni(_ellipse(x, y, -.18, -.62, .3, .12), _ellipse(x, y, .26, -.64, .3, .12)),
          ),
          rampGreen,
          pillow: .15,
        ),
        _sph(rampBrown, .1, cx: .02, cy: -.3),
      ];
    case 'phone':
      return [
        _Layer((x, y) => _box(x, y, 0, 0, .42, .85, .2), rampBlue, pillow: .3),
        _Layer((x, y) => _box(x, y, 0, -.02, .3, .68, .08), rampIndigo, pillow: .1, bias: .15),
      ];
    // ---- kategori simgeleri (her kategoriye özgün) ----
    case 'c_worldball':
      return [
        _sph(rampBlue, .78),
        _Layer((x, y) => _uni(_ellipse(x, y, -.25, -.2, .3, .22), _ellipse(x, y, .3, .3, .28, .2)), rampGreen, pillow: .1),
        _Layer((x, y) => _sub(_circle(x, y, 0, 0, .8), _circle(x, y, 0, 0, .72)), rampWhite, pillow: .05),
      ];
    case 'c_boot':
      return [
        _Layer((x, y) => _uni(_box(x, y, -.25, -.2, .28, .45, .1), _box(x, y, .15, .22, .62, .22, .14)), rampRed, pillow: .25),
        _Layer((x, y) => _box(x, y, .15, .5, .62, .06, .03), rampDark, pillow: .05),
        for (final cx in [-.25, .05, .35, .65]) _Layer((x, y) => _box(x, y, cx, .62, .05, .07, .02), rampWhite, pillow: .05),
      ];
    case 'c_speed':
      return [
        _Layer((x, y) => _poly(x, y, const [Offset(-.2, -.7), Offset(.5, -.1), Offset(.1, -.05), Offset(.35, .7), Offset(-.4, .05), Offset(0, 0)]), rampGold, pillow: .2),
        for (final cy in [-.35, 0.0, .35]) _Layer((x, y) => _box(x, y, -.72, cy, .16, .04, .02), rampWhite, pillow: .05),
      ];
    case 'c_fin':
      return [
        _Layer((x, y) => _box(x, y, 0, .55, .85, .18, .1), rampBlue, pillow: .2),
        _Layer((x, y) => _poly(x, y, const [Offset(-.45, .4), Offset(.15, -.75), Offset(.45, .4)]), rampSteel, pillow: .3),
      ];
    case 'c_bird':
      return [
        _Layer((x, y) => _poly(x, y, const [Offset(-.9, -.3), Offset(0, .1), Offset(.9, -.3), Offset(.3, .2), Offset(0, .5), Offset(-.3, .2)]), rampBrown, pillow: .25),
        _sph(rampWhite, .16, cx: 0, cy: -.05),
        _Layer((x, y) => _poly(x, y, const [Offset(-.06, .02), Offset(.06, .02), Offset(0, .18)]), rampGold, pillow: .1),
      ];
    case 'c_kennel':
      return [
        _Layer((x, y) => _uni(_box(x, y, 0, .3, .62, .45, .04), _poly(x, y, const [Offset(-.8, -.1), Offset(0, -.78), Offset(.8, -.1)])), rampRed, pillow: .2),
        _Layer((x, y) => _uni(_box(x, y, 0, .5, .25, .25, .02), _circle(x, y, 0, .25, .25)), rampDark, pillow: .05),
      ];
    case 'c_crack':
      return [
        _Layer((x, y) => _sub(_poly(x, y, const [Offset(.15, -.85), Offset(-.5, .1), Offset(-.05, .1), Offset(-.2, .85), Offset(.5, -.1), Offset(.05, -.1)]), _box(x, y, 0, 0, .9, .05, 0)), rampLilac, pillow: .2),
      ];
    case 'c_onigiri':
      return [
        _Layer((x, y) => _poly(x, y, const [Offset(0, -.75), Offset(.78, .6), Offset(-.78, .6)]), rampWhite, pillow: .35),
        _Layer((x, y) => _box(x, y, 0, .4, .3, .22, .04), rampDark, pillow: .1),
      ];
    case 'c_remote':
      return [
        _Layer((x, y) => _box(x, y, 0, 0, .3, .82, .12), rampDark, pillow: .25),
        _sph(rampRed, .1, cx: 0, cy: -.55),
        for (final cy in [-.2, .1, .4]) ...[_sph(rampWhite, .07, cx: -.12, cy: cy), _sph(rampWhite, .07, cx: .12, cy: cy)],
      ];
    case 'c_brain':
      return [
        _Layer((x, y) => _uni(_ellipse(x, y, -.25, 0, .5, .58), _ellipse(x, y, .25, 0, .5, .58)), rampPink, pillow: .35),
        _Layer((x, y) => _box(x, y, 0, 0, .025, .5, 0), rampRed, pillow: .02),
        _Layer((x, y) => _uni(_box(x, y, -.3, -.2, .15, .02, 0), _box(x, y, .3, .2, .15, .02, 0)), rampRed, pillow: .02),
      ];
    case 'c_horn':
      return [
        _Layer((x, y) => _poly(x, y, const [Offset(-.35, .8), Offset(.35, .8), Offset(.05, -.85)]), rampLilac, pillow: .3),
        for (final cy in [.45, .1, -.25]) _Layer((x, y) => _box(x, y, 0, cy, .4, .025, 0), rampWhite, pillow: .02),
      ];
    case 'c_anchor':
      return [
        _Layer((x, y) => _uni(_uni(_box(x, y, 0, .05, .08, .7, .03), _box(x, y, 0, -.45, .35, .07, .03)), _sub(_circle(x, y, 0, .25, .6), _uni(_circle(x, y, 0, .25, .48), _box(x, y, 0, -.2, .8, .45, 0)))), rampSteel, pillow: .2),
        _Layer((x, y) => _sub(_circle(x, y, 0, -.72, .15), _circle(x, y, 0, -.72, .07)), rampSteel, pillow: .1),
      ];
    case 'c_steering':
      return [
        _Layer((x, y) => _uni(_sub(_circle(x, y, 0, 0, .8), _circle(x, y, 0, 0, .62)), _uni(_box(x, y, 0, .1, .7, .08, .02), _box(x, y, 0, .4, .08, .35, .02))), rampDark, pillow: .2),
        _sph(rampSteel, .2),
      ];
    case 'c_tire':
      return [
        _Layer((x, y) => _sub(_circle(x, y, 0, 0, .85), _circle(x, y, 0, 0, .4)), rampDark, pillow: .3),
        _Layer((x, y) => _sub(_circle(x, y, 0, 0, .4), _circle(x, y, 0, 0, .15)), rampSteel, pillow: .2),
      ];
    case 'c_fridge':
      return [
        _Layer((x, y) => _box(x, y, 0, 0, .5, .85, .1), rampWhite, pillow: .25),
        _Layer((x, y) => _box(x, y, 0, -.25, .5, .02, 0), rampSteel, pillow: .02),
        _Layer((x, y) => _uni(_box(x, y, .35, -.52, .04, .14, .02), _box(x, y, .35, .15, .04, .2, .02)), rampSteel, pillow: .05),
      ];
    case 'c_sushi':
      return [
        _Layer((x, y) => _ellipse(x, y, 0, .15, .75, .5), rampDark, pillow: .3),
        _Layer((x, y) => _ellipse(x, y, 0, .05, .55, .32), rampWhite, pillow: .2),
        _Layer((x, y) => _ellipse(x, y, 0, -.05, .45, .2), rampOrange, pillow: .2),
      ];
    case 'c_simit':
      return [
        _Layer((x, y) => _sub(_circle(x, y, 0, 0, .82), _circle(x, y, 0, 0, .34)), rampBrown, pillow: .35),
        for (var i = 0; i < 8; i++) _sph(rampCream, .06, cx: .58 * math.cos(i * math.pi / 4), cy: .58 * math.sin(i * math.pi / 4)),
      ];
    case 'c_chef':
      return [
        _Layer((x, y) => _uni(_uni(_circle(x, y, -.35, -.2, .38), _circle(x, y, .35, -.2, .38)), _uni(_circle(x, y, 0, -.42, .42), _box(x, y, 0, .25, .5, .4, .06))), rampWhite, pillow: .3),
        _Layer((x, y) => _box(x, y, 0, .5, .5, .04, 0), rampSteel, pillow: .02),
      ];
    case 'c_apple':
      return [
        _Layer((x, y) => _uni(_circle(x, y, -.28, .15, .55), _circle(x, y, .28, .15, .55)), rampRed, pillow: .35),
        _Layer((x, y) => _box(x, y, 0, -.48, .05, .2, .02), rampBrown, pillow: .05),
        _Layer((x, y) => _ellipse(x, y, .25, -.55, .22, .1), rampGreen, pillow: .1),
      ];
    case 'c_burger':
      return [
        _Layer((x, y) => _uni(_ellipse(x, y, 0, -.25, .82, .45), _box(x, y, 0, -.05, .82, .1, 0)), rampGold, pillow: .3),
        _Layer((x, y) => _box(x, y, 0, .12, .88, .08, .06), rampGreen, pillow: .1),
        _Layer((x, y) => _box(x, y, 0, .3, .8, .12, .08), rampBrown, pillow: .15),
        _Layer((x, y) => _box(x, y, 0, .55, .8, .14, .1), rampGold, pillow: .2),
      ];
    case 'c_wrap':
      return [
        _Layer((x, y) => _poly(x, y, const [Offset(-.35, -.8), Offset(.55, -.45), Offset(.2, .85), Offset(-.6, .5)]), rampCream, pillow: .3),
        _Layer((x, y) => _poly(x, y, const [Offset(-.35, -.8), Offset(.55, -.45), Offset(.4, -.2), Offset(-.45, -.5)]), rampRed, pillow: .15),
        _Layer((x, y) => _poly(x, y, const [Offset(-.45, -.5), Offset(.4, -.2), Offset(.32, 0), Offset(-.52, -.25)]), rampGreen, pillow: .1),
      ];
    case 'c_pasta':
      return [
        _Layer((x, y) => _int(_ellipse(x, y, 0, .1, .85, .65), _box(x, y, 0, .4, 1, .4, 0)), rampWhite, pillow: .3),
        _Layer((x, y) => _ellipse(x, y, 0, .05, .6, .35), rampGold, pillow: .25),
        _sph(rampRed, .14, cx: -.2, cy: -.05),
        _sph(rampRed, .12, cx: .22, cy: .05),
      ];
    case 'c_toast':
      return [
        _Layer((x, y) => _uni(_box(x, y, 0, .2, .65, .6, .08), _uni(_circle(x, y, -.35, -.38, .32), _circle(x, y, .35, -.38, .32))), rampBrown, pillow: .25),
        _Layer((x, y) => _uni(_box(x, y, 0, .22, .5, .48, .05), _uni(_circle(x, y, -.32, -.34, .2), _circle(x, y, .32, -.34, .2))), rampCream, pillow: .2),
        _Layer((x, y) => _box(x, y, 0, .25, .5, .06, 0), rampGold, pillow: .05),
      ];
    case 'c_waffle':
      return [
        _Layer((x, y) => _box(x, y, 0, 0, .78, .78, .14), rampGold, pillow: .3),
        _Layer((x, y) {
          final gx = ((x + 1) * 2.6) % 1, gy = ((y + 1) * 2.6) % 1;
          return (gx < .25 || gy < .25) && x.abs() < .7 && y.abs() < .7 ? -1 : 1;
        }, rampBrown, pillow: .02),
      ];
    case 'c_rings':
      return [
        for (final (cx, cy, r) in [(-.55, -.15, rampBlue), (0.0, -.15, rampDark), (.55, -.15, rampRed), (-.28, .2, rampGold), (.28, .2, rampGreen)])
          _Layer((x, y) => _sub(_circle(x, y, cx, cy, .3), _circle(x, y, cx, cy, .22)), r, pillow: .05),
      ];
    case 'c_planet':
      return [
        _sph(rampOrange, .5),
        _Layer((x, y) => _sub(_sub(_ellipse(x, y, 0, 0, .92, .28), _ellipse(x, y, 0, 0, .72, .16)), _int(_circle(x, y, 0, 0, .5), _box(x, y, 0, -.5, 1, .5, 0))), rampCream, pillow: .05),
      ];
    case 'c_helmet':
      return [
        _Layer((x, y) => _int(_circle(x, y, 0, .1, .8), _box(x, y, 0, 0, 1, .7, 0)), rampRed, pillow: .35),
        _Layer((x, y) => _box(x, y, .25, .05, .5, .18, .08), rampDark, pillow: .1),
      ];
    case 'c_belt':
      return [
        _Layer((x, y) => _box(x, y, 0, 0, .92, .22, .06), rampDark, pillow: .15),
        _Layer((x, y) => _ellipse(x, y, 0, 0, .42, .48), rampGold, pillow: .35),
        _sph(rampRed, .15),
      ];
    case 'c_bglove':
      return [
        _Layer((x, y) => _uni(_ellipse(x, y, .05, -.15, .62, .6), _circle(x, y, -.5, .05, .25)), rampRed, pillow: .35),
        _Layer((x, y) => _box(x, y, .05, .6, .42, .22, .06), rampWhite, pillow: .15),
      ];
    case 'c_cage':
      return [
        _Layer((x, y) {
          final o = _poly(x, y, [for (var i = 0; i < 8; i++) Offset(.85 * math.cos(i * math.pi / 4 + math.pi / 8), .85 * math.sin(i * math.pi / 4 + math.pi / 8))]);
          return _sub(o, o + .14);
        }, rampDark, pillow: .1),
        _Layer((x, y) => _poly(x, y, [for (var i = 0; i < 8; i++) Offset(.7 * math.cos(i * math.pi / 4 + math.pi / 8), .7 * math.sin(i * math.pi / 4 + math.pi / 8))]), rampWhite, pillow: .1),
        _Layer((x, y) => _box(x, y, 0, 0, .3, .12, .04), rampRed, pillow: .05),
      ];
    case 'c_laurel':
      return [
        for (var i = 0; i < 7; i++) ...[
          _Layer((x, y) => _ellipse(x, y, -.62 * math.cos(i * .38 - .3), .62 * math.sin(i * .38 - .3), .14, .09), rampGreen, pillow: .15),
          _Layer((x, y) => _ellipse(x, y, .62 * math.cos(i * .38 - .3), .62 * math.sin(i * .38 - .3), .14, .09), rampGreen, pillow: .15),
        ],
        _sph(rampGold, .22, cy: .62),
      ];
    case 'c_judobelt':
      return [
        _Layer((x, y) => _box(x, y, 0, -.2, .9, .14, .04), rampDark, pillow: .15),
        _Layer((x, y) => _uni(_poly(x, y, const [Offset(-.1, -.2), Offset(-.5, .8), Offset(-.25, .85), Offset(.05, -.1)]), _poly(x, y, const [Offset(.1, -.2), Offset(.5, .8), Offset(.25, .85), Offset(-.05, -.1)])), rampDark, pillow: .15),
        _Layer((x, y) => _box(x, y, 0, -.2, .18, .2, .05), rampDark, pillow: .35),
      ];
    case 'c_paddle':
      return [
        _Layer((x, y) => _ellipse(x, y, 0, -.2, .55, .6), rampRed, pillow: .3),
        _Layer((x, y) => _int(_ellipse(x, y, 0, -.2, .55, .6), _box(x, y, .5, -.2, .5, 1, 0)), rampBlue, pillow: .3),
        _Layer((x, y) => _box(x, y, 0, .65, .12, .28, .04), rampDark, pillow: .1),
      ];
    case 'c_shoe':
      return [
        _Layer((x, y) => _uni(_box(x, y, -.35, -.05, .32, .35, .15), _box(x, y, .1, .2, .75, .2, .16)), rampBlue, pillow: .3),
        _Layer((x, y) => _box(x, y, .1, .45, .78, .07, .04), rampWhite, pillow: .05),
        _Layer((x, y) => _poly(x, y, const [Offset(-.5, 0), Offset(.1, .1), Offset(-.5, .2)]), rampWhite, pillow: .05),
      ];
    case 'c_goggles':
      return [
        _Layer((x, y) => _box(x, y, 0, 0, .95, .06, 0), rampDark, pillow: .05),
        _Layer((x, y) => _uni(_ellipse(x, y, -.38, 0, .32, .26), _ellipse(x, y, .38, 0, .32, .26)), rampBlue, pillow: .35),
        _Layer((x, y) => _uni(_ellipse(x, y, -.45, -.08, .1, .07), _ellipse(x, y, .31, -.08, .1, .07)), rampWhite, pillow: .05),
      ];
    case 'c_foil':
      return [
        _Layer((x, y) => _poly(x, y, const [Offset(.72, -.82), Offset(.82, -.72), Offset(-.25, .32), Offset(-.32, .25)]), rampSteel, pillow: .1),
        _Layer((x, y) => _ellipse(x, y, -.32, .32, .28, .1), rampGold, pillow: .2),
        _Layer((x, y) => _poly(x, y, const [Offset(-.38, .38), Offset(-.3, .46), Offset(-.72, .88), Offset(-.8, .8)]), rampBrown, pillow: .1),
      ];
    case 'c_barbell':
      return [
        _Layer((x, y) => _box(x, y, 0, 0, .95, .05, .02), rampSteel, pillow: .05),
        for (final cx in [-.62, .62]) _Layer((x, y) => _box(x, y, cx, 0, .12, .5, .04), rampRed, pillow: .25),
        for (final cx in [-.82, .82]) _Layer((x, y) => _box(x, y, cx, 0, .08, .35, .03), rampDark, pillow: .2),
      ];
    case 'c_ribbon':
      return [
        _Layer((x, y) {
          final c = math.sin(x * 4) * .35;
          return (y - c).abs() - .12 + (x.abs() > .85 ? 9 : 0);
        }, rampPink, pillow: .2),
        _Layer((x, y) => _box(x, y, -.82, .25, .05, .35, .02), rampBrown, pillow: .05),
      ];
    case 'c_puck':
      return [
        _Layer((x, y) => _poly(x, y, const [Offset(.55, -.85), Offset(.7, -.78), Offset(-.1, .4), Offset(-.25, .35)]), rampBrown, pillow: .1),
        _Layer((x, y) => _box(x, y, -.35, .45, .4, .1, .05), rampBrown, pillow: .15),
        _Layer((x, y) => _ellipse(x, y, .4, .55, .3, .14), rampDark, pillow: .25),
      ];
    case 'c_hand':
      return [
        _sph(rampOrange, .38, cx: .3, cy: -.4),
        _Layer((x, y) => _uni(_box(x, y, -.15, .3, .38, .4, .12), _uni(_uni(_box(x, y, -.42, -.12, .08, .28, .06), _box(x, y, -.22, -.2, .08, .32, .06)), _uni(_box(x, y, -.02, -.16, .08, .3, .06), _box(x, y, .2, .05, .08, .22, .06)))), rampCream, pillow: .25),
      ];
    case 'c_wave':
      return [
        _Layer((x, y) => y > .2 + math.sin(x * 5) * .12 && y < .85 && x.abs() < .9 ? -1 : 1, rampBlue, pillow: .1),
        _sph(rampGold, .32, cx: .1, cy: -.25),
        _Layer((x, y) => _uni(_box(x, y, .1, -.25, .32, .03, 0), _box(x, y, .1, -.25, .03, .32, 0)), rampDark, pillow: .02),
      ];
    case 'c_skis':
      return [
        for (final dx in [-.18, .18]) _Layer((x, y) => _poly(x, y, [Offset(dx - .12, .85), Offset(dx + .12, .85), Offset(dx + .1, -.6), Offset(dx, -.85), Offset(dx - .1, -.6)]), rampRed, pillow: .2),
        _Layer((x, y) => _uni(_box(x, y, -.6, 0, .04, .75, 0), _box(x, y, .6, 0, .04, .75, 0)), rampSteel, pillow: .05),
      ];
    case 'c_skate':
      return [
        _Layer((x, y) => _uni(_box(x, y, -.2, -.25, .35, .45, .12), _box(x, y, .15, .15, .6, .18, .12)), rampWhite, pillow: .3),
        _Layer((x, y) => _box(x, y, .05, .55, .75, .05, .03), rampSteel, pillow: .05),
        _Layer((x, y) => _uni(_box(x, y, -.35, .42, .04, .1, 0), _box(x, y, .45, .42, .04, .1, 0)), rampSteel, pillow: .02),
      ];
    case 'c_target':
      return [
        _sph(rampWhite, .85),
        _sph(rampRed, .65),
        _sph(rampWhite, .45),
        _sph(rampRed, .25),
        _Layer((x, y) => _poly(x, y, const [Offset(.05, -.05), Offset(.9, -.75), Offset(.95, -.7), Offset(.1, 0)]), rampBrown, pillow: .05),
      ];
    case 'c_bike':
      return [
        for (final cx in [-.5, .5]) _Layer((x, y) => _sub(_circle(x, y, cx, .3, .38), _circle(x, y, cx, .3, .3)), rampDark, pillow: .1),
        _Layer((x, y) => _uni(_uni(_poly(x, y, const [Offset(-.5, .3), Offset(-.08, .32), Offset(.12, -.2), Offset(-.2, -.2)]).abs() - .05, _poly(x, y, const [Offset(.12, -.2), Offset(.5, .3), Offset(.44, .32), Offset(.08, -.16)])), _box(x, y, .25, -.38, .15, .04, .02)), rampRed, pillow: .1),
      ];
    case 'c_oar':
      return [
        _Layer((x, y) => _poly(x, y, const [Offset(-.8, .75), Offset(-.72, .82), Offset(.45, -.35), Offset(.37, -.42)]), rampBrown, pillow: .1),
        _Layer((x, y) => _ellipse(x, y, .55, -.55, .3, .18) + (0), rampGold, pillow: .3),
      ];
    case 'c_stone':
      return [
        _Layer((x, y) => _ellipse(x, y, 0, .3, .78, .42), rampSteel, pillow: .3),
        _Layer((x, y) => _box(x, y, 0, .02, .6, .08, .06), rampRed, pillow: .1),
        _Layer((x, y) => _uni(_box(x, y, 0, -.28, .08, .25, .04), _box(x, y, .25, -.48, .3, .07, .04)), rampRed, pillow: .15),
      ];
    case 'c_legend':
      // Efsane kartı: altın çerçeveli, ortasında yıldız olan oyuncu kartı.
      return [
        _Layer((x, y) => _box(x, y, 0, 0, .62, .86, .12), rampGold, pillow: .3),
        _Layer((x, y) => _box(x, y, 0, -.05, .46, .66, .08), rampViolet, pillow: .2),
        _Layer((x, y) => _poly(x, y, [for (var i = 0; i < 10; i++) Offset((i.isEven ? .36 : .15) * math.sin(i * math.pi / 5), -.12 - (i.isEven ? .36 : .15) * math.cos(i * math.pi / 5))]), rampGold, pillow: .25),
        _Layer((x, y) => _box(x, y, 0, .6, .4, .07, .03), rampWhite, pillow: .05),
      ];
    case 'pizza':
      return [
        _Layer(
          (x, y) => _poly(x, y, const [Offset(-.7, -.62), Offset(.7, -.62), Offset(0, .86)]),
          rampGold,
          pillow: .25,
        ),
        _Layer((x, y) => _box(x, y, 0, -.66, .74, .12, .1), rampBrown, pillow: .12),
        _sph(rampRed, .12, cx: -.2, cy: -.25),
        _sph(rampRed, .12, cx: .22, cy: -.18),
        _sph(rampRed, .1, cx: 0, cy: .25),
      ];
    case 'egg':
      return [
        _Layer(
          (x, y) => _uni(_uni(_circle(x, y, -.25, .05, .5), _circle(x, y, .3, -.1, .45)), _circle(x, y, .1, .35, .4)),
          rampWhite,
          pillow: .2,
        ),
        _sph(rampGold, .28, cx: 0, cy: 0),
      ];
    case 'balloon':
      return [
        _Layer((x, y) => _box(x, y, 0, .75, .2, .14, .04), rampBrown, pillow: .1),
        _Layer(
          (x, y) => _uni(
            _box((x - y) * .7071 + .32, (x + y) * .7071 - .1, 0, 0, .015, .2, 0),
            _box((x + y) * .7071 - .32, (y - x) * .7071 - .1, 0, 0, .015, .2, 0),
          ),
          rampBrown,
          pillow: .02,
        ),
        _Layer(
          (x, y) => _uni(
            _circle(x, y, 0, -.3, .58),
            _poly(x, y, const [Offset(-.5, -.05), Offset(.5, -.05), Offset(.18, .45), Offset(-.18, .45)]),
          ),
          rampRed,
          pillow: .35,
        ),
        _Layer(
          (x, y) => _int(
            _uni(
              _circle(x, y, 0, -.3, .58),
              _poly(x, y, const [Offset(-.5, -.05), Offset(.5, -.05), Offset(.18, .45), Offset(-.18, .45)]),
            ),
            _ellipse(x, y, 0, -.1, .2, .9),
          ),
          rampGold,
          pillow: .2,
        ),
      ];
    case 'sun':
      return [
        _Layer(
          (x, y) {
            var d = 9.0;
            for (var k = 0; k < 8; k++) {
              final a = k * math.pi / 4;
              final rx = x * math.cos(a) + y * math.sin(a), ry = -x * math.sin(a) + y * math.cos(a);
              d = _uni(d, _box(rx, ry, .72, 0, .14, .07, .04));
            }
            return d;
          },
          rampOrange,
          pillow: .08,
        ),
        _sph(rampGold, .5),
      ];
    case 'briefcase':
      return [
        _Layer(
          (x, y) => _sub(_box(x, y, 0, -.5, .26, .18, .08), _box(x, y, 0, -.44, .16, .12, .02)),
          rampDark,
          pillow: .08,
        ),
        _Layer((x, y) => _box(x, y, 0, .15, .82, .55, .12), rampBrown, pillow: .3),
        _Layer((x, y) => _box(x, y, 0, .02, .82, .04, 0), rampBrown, pillow: .02),
        _Layer((x, y) => _box(x, y, 0, .04, .1, .08, .02), rampGold, pillow: .05, bias: .1),
      ];
    case 'bulb':
      return [
        _Layer((x, y) => _box(x, y, 0, .62, .22, .2, .05), rampSteel, pillow: .1),
        _Layer(
          (x, y) => _uni(
            _circle(x, y, 0, -.18, .52),
            _poly(x, y, const [Offset(-.3, .2), Offset(.3, .2), Offset(.2, .46), Offset(-.2, .46)]),
          ),
          rampGold,
          pillow: .35,
          bias: .08,
        ),
      ];
    case 'gavel':
      return [
        _Layer((x, y) => _box(x, y, 0, .8, .6, .1, .04), rampBrown, pillow: .1),
        _Layer((x, y) => _box(x, y, 0, -.45, .5, .24, .06), rampBrown, pillow: .2),
        _Layer((x, y) => _box(x, y, 0, .2, .09, .45, .03), rampGold, pillow: .1),
      ];
    default:
      return [_sph(rampViolet, .62)];
  }
}

/// İkonun katmanları, Blender'a aktarmak için (tool/blender/katman_aktar_test.dart).
@visibleForTesting
List<({Sdf sdf, List<Color> ramp, Offset? sphereC, double sphereR, double pillow, double bias})> spriteLayers(String kind) => [
  for (final l in _layers(kind))
    (sdf: l.sdf, ramp: l.ramp, sphereC: l.sphereC, sphereR: l.sphereR, pillow: l.pillow, bias: l.bias),
];

final Map<String, ui.Image> _cache = {};
final Map<int, ui.Image> _shadows = {};

/// [w] genişliğindeki ikonun zemin gölgesi (w × w*0.48 alanın ortasında), 2x çözünürlükte.
ui.Image _shadowImage(double w) {
  const k = 2.0;
  final iw = (w * k).ceil(), ih = (w * .48 * k).ceil();
  final rec = ui.PictureRecorder();
  final c = Canvas(rec)..scale(k);
  c.drawOval(
    Rect.fromCenter(center: Offset(w * .52, w * .24), width: w * .62, height: w * .12),
    Paint()
      ..color = const Color(0x40000000)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * .06),
  );
  final pic = rec.endRecording();
  final img = pic.toImageSync(iw, ih);
  pic.dispose();
  return img;
}

/// Uygulama ikonu: Blender'da çizilmiş 3B nesne ([Salon]). Görsel yoksa
/// piksel yedeği çizilir; [cells] yalnız yedekte piksel ızgara boyutudur (küçük = daha iri piksel).
class Sprite extends StatelessWidget {
  const Sprite(this.kind, {super.key, this.size = 32, this.cells, this.shadow = true});
  final String kind;
  final double size;
  final double? cells;
  final bool shadow;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.square(size),
      painter: _SpritePainter(kind, (cells ?? (size / 1.25)).clamp(12, 40).roundToDouble(), shadow),
    ),
  );
}

/// İkonu doğrudan tuvale basar (dövüş sahnesindeki taç, kalp, ödül).
void paintSprite(Canvas canvas, Rect r, String kind) {
  if (Salon.instance.paintIkon(canvas, r.inflate(r.width * .05), kind)) return;
  final img = _cache.putIfAbsent('$kind/24', () => _SpritePainter._raster(kind, 24));
  canvas.drawImageRect(img, const Rect.fromLTWH(0, 0, 24, 24), r, Paint()..filterQuality = FilterQuality.none);
}

class _SpritePainter extends CustomPainter {
  _SpritePainter(this.kind, this.n, this.shadow) : super(repaint: Salon.instance);
  final String kind;
  final double n;
  final bool shadow;

  @override
  void paint(Canvas canvas, Size size) {
    if (shadow) {
      // Bulanık gölge her karede yeniden hesaplanmasın (iPhone her karede bütün
      // ekranı çizer): boyuta göre bir kez görüntüye çizilir, sonra basılır.
      final w = size.width;
      final sh = _shadows.putIfAbsent(w.round(), () => _shadowImage(w));
      canvas.drawImageRect(sh, Rect.fromLTWH(0, 0, sh.width.toDouble(), sh.height.toDouble()),
          Rect.fromLTWH(0, size.height * .92 - w * .24, w, w * .48), Paint()..filterQuality = FilterQuality.low);
    }
    // Blender çizimi hazırsa o; değilse eski piksel ikon.
    if (Salon.instance.paintIkon(canvas, (Offset.zero & size).inflate(size.width * .05), kind)) return;
    final img = _cache.putIfAbsent('$kind/${n.toInt()}', () => _raster(kind, n.toInt()));
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.none,
    );
  }

  /// Her piksel hücresi tek renk: ızgara boyutunda bir görüntü üretilir,
  /// büyütülürken yumuşatılmaz (keskin piksel).
  static ui.Image _raster(String kind, int n) {
    final layers = _layers(kind);
    const l = [-0.55, -0.65, 0.52];
    final ll = math.sqrt(l[0] * l[0] + l[1] * l[1] + l[2] * l[2]);
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    final paint = Paint();
    for (var j = 0; j < n; j++) {
      for (var i = 0; i < n; i++) {
        final x = ((i + .5) / n) * 2 - 1, y = ((j + .5) / n) * 2 - 1;
        Color? col;
        for (final L in layers) {
          final d = L.sdf(x, y);
          if (d > 0) continue;
          double nx, ny, nz;
          if (L.sphereC != null) {
            nx = (x - L.sphereC!.dx) / L.sphereR;
            ny = (y - L.sphereC!.dy) / L.sphereR;
            nz = math.sqrt(math.max(1 - nx * nx - ny * ny, 0.0));
          } else {
            double h(double a, double b) => math.sqrt((-L.sdf(a, b) / L.pillow).clamp(0.0, 1.0));
            const e = .04;
            final dx = (h(x + e, y) - h(x - e, y)) / (2 * e);
            final dy = (h(x, y + e) - h(x, y - e)) / (2 * e);
            nx = -dx * .35;
            ny = -dy * .35;
            nz = 1;
            final m = math.sqrt(nx * nx + ny * ny + nz * nz);
            nx /= m;
            ny /= m;
            nz /= m;
          }
          var v = (nx * l[0] + ny * l[1] + nz * l[2]) / ll;
          final spec = math.pow(math.max(v, 0.0), 18).toDouble();
          v = (v * .5 + .5) * .85 + spec * .5 + L.bias;
          if (ny > .6) v += .06;
          final steps = L.ramp.length;
          final t = (_bayer[j % 4][i % 4] / 16.0 - .5) * 0.9;
          final idx = (v * (steps - 1) + t).round().clamp(0, steps - 1);
          col = L.ramp[idx];
        }
        if (col == null) continue;
        paint.color = col;
        canvas.drawRect(Rect.fromLTWH(i.toDouble(), j.toDouble(), 1, 1), paint);
      }
    }
    final pic = rec.endRecording();
    final img = pic.toImageSync(n, n);
    pic.dispose();
    return img;
  }

  @override
  bool shouldRepaint(_SpritePainter o) => o.kind != kind || o.n != n || o.shadow != shadow;
}

/// Tüm ikon türleri (önizleme/test için).
const spriteKinds = [
  'robot', 'people', 'globe', 'eye', 'mystery', 'gallery', 'search', 'cloud', 'star', 'check', 'up', //
  'ball', 'trophy', 'clipboard', 'paw', 'fish', 'castle', 'city', 'bolt', 'ghost', 'tent', 'rocket', //
  'crown', 'car', 'house', 'gamepad', 'bowl', 'cupcake', 'pin', 'mic', //
  'medal', 'goal', 'glove', 'shield', 'flag', 'basket', 'volley', 'tennis', 'tooth', 'heart', 'bone', 'mask', 'skull', 'flame', //
  'clock', 'potion', 'sword', 'tv', 'film', 'pencil', 'palm', 'phone', 'pizza', 'egg', 'balloon', 'sun', //
  'briefcase', 'bulb',
];

/// İkonlarla aynı piksel motoruyla çizilen yazı (geri sayım: 3-2-1, BAŞLA!).
/// Her harf 5x8'lik bir bitmap; her bitmap pikseli [k] ikon hücresine bölünür,
/// böylece ikonlardaki hacim, ışık ve dither aynen görünür.
class PixelText extends StatelessWidget {
  const PixelText(this.text, {super.key, required this.height, this.ramp = rampGold, this.outline = rampBrown});
  final String text;
  final double height;
  final List<Color> ramp;
  final List<Color> outline;

  static const _k = 4; // bitmap pikseli başına hücre

  static const _glyphs = <String, List<String>>{
    '1': ['..##..', '.###..', '####..', '..##..', '..##..', '..##..', '######', '......'],
    '2': ['.####.', '##..##', '....##', '...##.', '..##..', '.##...', '######', '......'],
    '3': ['#####.', '....##', '....##', '.####.', '....##', '....##', '#####.', '......'],
    'B': ['####.', '#...#', '#...#', '####.', '#...#', '#...#', '####.', '.....'],
    'A': ['.###.', '#...#', '#...#', '#####', '#...#', '#...#', '#...#', '.....'],
    'Ş': ['.####', '#....', '#....', '.###.', '....#', '....#', '####.', '..#..'],
    'L': ['#....', '#....', '#....', '#....', '#....', '#....', '#####', '.....'],
    'E': ['#####', '#....', '#....', '####.', '#....', '#....', '#####', '.....'],
    'M': ['#...#', '##.##', '#.#.#', '#.#.#', '#...#', '#...#', '#...#', '.....'],
    'U': ['#...#', '#...#', '#...#', '#...#', '#...#', '#...#', '.###.', '.....'],
    'P': ['####.', '#...#', '#...#', '####.', '#....', '#....', '#....', '.....'],
    'R': ['####.', '#...#', '#...#', '####.', '#.#..', '#..#.', '#...#', '.....'],
    'O': ['.###.', '#...#', '#...#', '#...#', '#...#', '#...#', '.###.', '.....'],
    'Ç': ['.####', '#....', '#....', '#....', '#....', '#....', '.####', '..#..'],
    'I': ['###', '.#.', '.#.', '.#.', '.#.', '.#.', '###', '...'],
    'K': ['#...#', '#..#.', '#.#..', '##...', '#.#..', '#..#.', '#...#', '.....'],
    'T': ['#####', '..#..', '..#..', '..#..', '..#..', '..#..', '..#..', '.....'],
    ' ': ['...', '...', '...', '...', '...', '...', '...', '...'],
    '!': ['..#..', '..#..', '..#..', '..#..', '..#..', '.....', '..#..', '.....'],
  };

  static List<Offset> _cells(String text) {
    final out = <Offset>[];
    var col = 1;
    for (final ch in text.characters) {
      final g = _glyphs[ch];
      if (g == null) {
        col += 4;
        continue;
      }
      final gw = g.first.length;
      final w = ch == '!' ? 3 : gw;
      final off = ch == '!' ? -1 : 0;
      for (var r = 0; r < g.length; r++) {
        for (var c = 0; c < gw; c++) {
          if (g[r][c] == '#') out.add(Offset((col + c + off).toDouble(), (r + 1).toDouble()));
        }
      }
      col += w + 1;
    }
    // Boş satır/sütunları kırp: yazı görüntünün tam ortasında dursun.
    final minX = out.map((o) => o.dx).reduce(math.min), minY = out.map((o) => o.dy).reduce(math.min);
    final maxX = out.map((o) => o.dx).reduce(math.max), maxY = out.map((o) => o.dy).reduce(math.max);
    final moved = [for (final o in out) Offset(o.dx - minX + 1, o.dy - minY + 1)];
    return moved..add(Offset(maxX - minX + 3, maxY - minY + 3)); // son eleman: genişlik, yükseklik
  }

  static final Map<String, ui.Image> _imgs = {};

  static ui.Image _raster(String text, List<Color> ramp, List<Color> outline) {
    final all = _cells(text);
    final dim = all.removeLast();
    final w = dim.dx.toInt() * _k, h = dim.dy.toInt() * _k;
    // Bitmap birimlerinde, birleşik kare piksellerin işaretli uzaklığı.
    double sdf(double u, double v, double grow) {
      var d = 1e9;
      for (final c in all) {
        final qx = (u - (c.dx + .5)).abs() - .5 - grow;
        final qy = (v - (c.dy + .5)).abs() - .5 - grow;
        final o =
            math.sqrt(math.pow(math.max(qx, 0.0), 2) + math.pow(math.max(qy, 0.0), 2)) +
            math.min(math.max(qx, qy), 0.0);
        if (o < d) d = o;
      }
      return d;
    }

    const l = [-0.55, -0.65, 0.52];
    final ll = math.sqrt(l[0] * l[0] + l[1] * l[1] + l[2] * l[2]);
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    final paint = Paint();
    for (var j = 0; j < h; j++) {
      for (var i = 0; i < w; i++) {
        final u = (i + .5) / _k, v = (j + .5) / _k;
        Color? col;
        for (final layer in [(outline, .55, .5, -0.2), (ramp, 0.0, .6, 0.05)]) {
          final (rmp, grow, pillow, bias) = layer;
          if (sdf(u, v, grow) > 0) continue;
          double hgt(double a, double b) => math.sqrt((-sdf(a, b, grow) / pillow).clamp(0.0, 1.0));
          const e = .12;
          var nx = -(hgt(u + e, v) - hgt(u - e, v)) / (2 * e) * .35;
          var ny = -(hgt(u, v + e) - hgt(u, v - e)) / (2 * e) * .35;
          var nz = 1.0;
          final m = math.sqrt(nx * nx + ny * ny + nz * nz);
          nx /= m;
          ny /= m;
          nz /= m;
          var lv = (nx * l[0] + ny * l[1] + nz * l[2]) / ll;
          final spec = math.pow(math.max(lv, 0.0), 18).toDouble();
          lv = (lv * .5 + .5) * .85 + spec * .5 + bias;
          if (ny > .6) lv += .06;
          final steps = rmp.length;
          final t = (_bayer[j % 4][i % 4] / 16.0 - .5) * 0.5;
          col = rmp[(lv * (steps - 1) + t).round().clamp(0, steps - 1)];
        }
        if (col == null) continue;
        paint.color = col;
        canvas.drawRect(Rect.fromLTWH(i.toDouble(), j.toDouble(), 1, 1), paint);
      }
    }
    final pic = rec.endRecording();
    final img = pic.toImageSync(w, h);
    pic.dispose();
    return img;
  }

  @override
  Widget build(BuildContext context) =>
      YaldizYazi(text, height: height, yedek: Builder(builder: _piksel));

  Widget _piksel(BuildContext context) {
    final img = _imgs.putIfAbsent(
      '$text/${ramp.first.toARGB32()}/${outline.first.toARGB32()}',
      () => _raster(text, ramp, outline),
    );
    final width = height * img.width / img.height;
    return RepaintBoundary(
      child: CustomPaint(size: Size(width, height), painter: _ImagePainter(img)),
    );
  }
}

class _ImagePainter extends CustomPainter {
  _ImagePainter(this.img);
  final ui.Image img;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawImageRect(
    img,
    Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
    Offset.zero & size,
    Paint()..filterQuality = FilterQuality.none,
  );

  @override
  bool shouldRepaint(_ImagePainter o) => o.img != img;
}

/// Uygulama ikonlarının piksel karşılığı; eşi yoksa normal Icon çizilir.
class PixelIcon extends StatelessWidget {
  const PixelIcon(this.icon, {super.key, this.size = 24, this.color});
  final IconData icon;
  final double size;
  final Color? color;

  static final Map<int, String> _map = {
    Icons.play_arrow_rounded.codePoint: 'play',
    Icons.play_circle_fill_rounded.codePoint: 'play',
    Icons.add_rounded.codePoint: 'plus',
    Icons.add_circle_rounded.codePoint: 'plus',
    Icons.tag_rounded.codePoint: 'hash',
    Icons.ios_share_rounded.codePoint: 'share',
    Icons.copy_rounded.codePoint: 'copy',
    Icons.check_circle_rounded.codePoint: 'ok',
    Icons.hourglass_top_rounded.codePoint: 'hourglass',
    Icons.hourglass_empty_rounded.codePoint: 'hourglass',
    Icons.info_outline_rounded.codePoint: 'info',
    Icons.help_outline_rounded.codePoint: 'question',
    Icons.emoji_emotions_outlined.codePoint: 'smile',
    Icons.lock_rounded.codePoint: 'lock',
    Icons.lock_open_rounded.codePoint: 'lock',
    Icons.replay_rounded.codePoint: 'replay',
    Icons.casino_rounded.codePoint: 'dice',
    Icons.payments_rounded.codePoint: 'coin',
    Icons.savings_rounded.codePoint: 'coin',
    Icons.account_balance_wallet_rounded.codePoint: 'coin',
    Icons.swap_horiz_rounded.codePoint: 'swap',
    Icons.mail_outline_rounded.codePoint: 'mail',
    Icons.delete_outline_rounded.codePoint: 'trash',
    Icons.delete_forever_outlined.codePoint: 'trash',
    Icons.block_rounded.codePoint: 'block',
    Icons.person_remove_outlined.codePoint: 'block',
    Icons.inventory_2_rounded.codePoint: 'chest',
    Icons.public_rounded.codePoint: 'globe',
    Icons.emoji_events_rounded.codePoint: 'trophy',
    Icons.workspace_premium_rounded.codePoint: 'crown',
    Icons.flag_outlined.codePoint: 'flag',
    Icons.flag_rounded.codePoint: 'flag',
    Icons.edit_rounded.codePoint: 'pencil',
    Icons.timer_rounded.codePoint: 'clock',
    Icons.timer_off_rounded.codePoint: 'clock',
    Icons.person_outline_rounded.codePoint: 'person',
    Icons.groups_rounded.codePoint: 'people',
    Icons.search_rounded.codePoint: 'search',
    Icons.home_rounded.codePoint: 'house',
    Icons.grid_view_rounded.codePoint: 'grid',
    Icons.bar_chart_rounded.codePoint: 'chart',
    Icons.tune_rounded.codePoint: 'gear',
    Icons.auto_awesome_rounded.codePoint: 'star',
    Icons.ondemand_video_rounded.codePoint: 'tv',
    Icons.wifi_off_rounded.codePoint: 'cloud',
    Icons.trending_up_rounded.codePoint: 'ok',
    Icons.trending_down_rounded.codePoint: 'block',
    Icons.gavel_rounded.codePoint: 'gavel',
    Icons.description_outlined.codePoint: 'clipboard',
    Icons.article_outlined.codePoint: 'book',
    Icons.privacy_tip_outlined.codePoint: 'shield',
    Icons.photo_library_outlined.codePoint: 'gallery',
    Icons.alternate_email_rounded.codePoint: 'person',
  };

  @override
  Widget build(BuildContext context) {
    final k = _map[icon.codePoint];
    final sz = size;
    if (k == null) return Icon(icon, size: size, color: color);
    return Center(
      widthFactor: 1,
      heightFactor: 1,
      child: SizedBox.square(
        dimension: sz,
        // Sprite tuvalinin kenar payını telafi et: ikon kutusunu doldursun.
        child: OverflowBox(
          maxWidth: sz * 1.3,
          maxHeight: sz * 1.3,
          child: Sprite(k, size: sz * 1.3, cells: 16, shadow: false),
        ),
      ),
    );
  }
}
