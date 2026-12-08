import 'package:flutter/material.dart';

/// Süper kahramanların arenadaki kendi piksel karakterleri: her biri kendi
/// kostüm renkleri, maskesi, pelerini ve simge eşyasıyla (Kaptan Amerika'nın
/// kalkanı, Thor'un çekici, Wolverine'in pençeleri…). 20×12 ızgara, sağa bakar.
enum HeroProp { none, shield, hammer, claws, trident, bow, lasso, ring, lightning, staff }

class HeroLook {
  const HeroLook({
    required this.hair,
    required this.upper,
    required this.lower,
    required this.eye,
    required this.torso,
    required this.emblem,
    required this.arms,
    required this.gloves,
    required this.belt,
    required this.legs,
    required this.boots,
    this.cape,
    this.ears = false,
    this.longHair = false,
    this.bald = false,
    this.beard,
    this.bulky = false,
    this.wings = false,
    this.web = false,
    this.prop = HeroProp.none,
  });

  /// Saç/başlık, yüzün üst yarısı (maske ya da ten), alt yarısı, göz.
  final Color hair, upper, lower, eye;
  final Color torso, emblem, arms, gloves, belt, legs, boots;
  final Color? cape, beard;
  final bool ears, longHair, bald, bulky, wings, web;
  final HeroProp prop;

  static HeroLook? of(String name) => _heroes[name.toLowerCase()];

  /// Izgara ve renk tablosu.
  (List<String>, Map<String, Color>) build() {
    final g = List.generate(12, (_) => List.filled(20, '.'));
    void set(int x, int y, String ch) {
      if (x >= 0 && x < 20 && y >= 0 && y < 12) g[y][x] = ch;
    }

    void fill(int x0, int x1, int y, String ch) {
      for (var x = x0; x <= x1; x++) {
        set(x, y, ch);
      }
    }

    final b = bulky ? 1 : 0;
    // Pelerin (arkada, sola savrulur)
    if (cape != null) {
      for (var y = 4; y <= 10; y++) {
        fill(6 - (y - 4) ~/ 2 - b, 6 - b, y, 'C');
      }
    }
    if (longHair) {
      for (var y = 1; y <= 5; y++) {
        fill(6, 7, y, 'h');
      }
    }
    // Kafa
    if (ears) {
      set(8, 0, 'h');
      set(11, 0, 'h');
    } else if (!bald) {
      fill(8, 11, 0, 'h');
    } else {
      fill(8, 11, 0, 'D');
    }
    set(7, 1, bald ? 'D' : 'h');
    fill(8, 11, 1, 'U');
    set(7, 2, bald ? 'D' : 'h');
    fill(8, 11, 2, 'U');
    set(9, 2, 'E');
    set(11, 2, 'E');
    set(7, 3, bald ? 'D' : 'h');
    fill(8, 11, 3, 'D');
    if (beard != null) {
      fill(8, 11, 3, 'Z');
      set(10, 3, 'D');
    }
    fill(9, 10, 4, 'D');
    if (wings) {
      set(7, 1, 'X');
      set(6, 0, 'X');
    }
    // Gövde
    for (var y = 5; y <= 7; y++) {
      fill(7 - b, 12 + b, y, 'T');
    }
    fill(9, 10, 5, 'X');
    fill(9, 10, 6, 'X');
    // Kollar
    fill(5 - b, 6 - b, 5, 'A');
    fill(13 + b, 14 + b, 5, 'A');
    fill(5 - b, 6 - b, 6, 'A');
    fill(13 + b, 14 + b, 6, 'A');
    fill(5 - b, 6 - b, 7, 'G');
    fill(13 + b, 14 + b, 7, 'G');
    fill(7 - b, 12 + b, 8, 'B');
    for (var y = 9; y <= 10; y++) {
      fill(7 - b, 8, y, 'L');
      fill(11, 12 + b, y, 'L');
    }
    fill(6 - b, 8, 11, 'K');
    fill(11, 13 + b, 11, 'K');
    // Örümcek ağı deseni ve iri beyaz gözler
    if (web) {
      set(9, 1, 'E');
      set(11, 1, 'E');
      for (final (x, y) in [(10, 0), (8, 2), (10, 3), (8, 5), (11, 5), (7, 6), (12, 6), (8, 7), (11, 7), (5, 5), (14, 5), (6, 7), (13, 7)]) {
        set(x, y, 'Q');
      }
    }
    // Simge eşya (öndeki elde)
    final hx = 15 + b;
    switch (prop) {
      case HeroProp.shield:
        fill(hx, hx + 2, 4, 'R');
        set(hx - 1, 5, 'R');
        set(hx, 5, 'W');
        set(hx + 1, 5, 'V');
        set(hx + 2, 5, 'W');
        set(hx + 3, 5, 'R');
        set(hx - 1, 6, 'R');
        set(hx, 6, 'W');
        set(hx + 1, 6, 'W');
        set(hx + 2, 6, 'W');
        set(hx + 3, 6, 'R');
        fill(hx, hx + 2, 7, 'R');
      case HeroProp.hammer:
        fill(hx, hx + 2, 3, 'S');
        fill(hx, hx + 2, 4, 'S');
        set(hx + 1, 5, 'P');
        set(hx + 1, 6, 'P');
      case HeroProp.claws:
        for (var i = 0; i < 3; i++) {
          set(hx + i, 6 + i % 2, 'S');
          set(hx + i, 7, 'S');
        }
      case HeroProp.trident:
        for (var y = 2; y <= 10; y++) {
          set(hx, y, 'Y');
        }
        set(hx - 1, 1, 'Y');
        set(hx, 1, 'Y');
        set(hx + 1, 1, 'Y');
        set(hx - 1, 2, 'Y');
        set(hx + 1, 2, 'Y');
      case HeroProp.bow:
        set(hx, 3, 'P');
        set(hx + 1, 4, 'P');
        set(hx + 1, 5, 'P');
        set(hx + 1, 6, 'P');
        set(hx + 1, 7, 'P');
        set(hx, 8, 'P');
        for (var y = 4; y <= 7; y++) {
          set(hx - 1, y, 'W');
        }
      case HeroProp.lasso:
        set(hx, 7, 'Y');
        set(hx + 1, 8, 'Y');
        set(hx + 2, 8, 'Y');
        set(hx + 3, 7, 'Y');
        set(hx + 2, 6, 'Y');
      case HeroProp.ring:
        fill(hx, hx + 2, 5, 'N');
        fill(hx, hx + 2, 6, 'N');
        fill(hx, hx + 2, 7, 'N');
        set(hx + 1, 6, 'W');
      case HeroProp.lightning:
        set(hx + 2, 2, 'Y');
        set(hx + 1, 3, 'Y');
        set(hx, 4, 'Y');
        set(hx + 1, 4, 'Y');
        set(hx + 2, 4, 'Y');
        set(hx + 1, 5, 'Y');
        set(hx, 6, 'Y');
      case HeroProp.staff:
        for (var y = 3; y <= 11; y++) {
          set(hx, y, 'P');
        }
        set(hx, 2, 'N');
        set(hx - 1, 2, 'N');
        set(hx + 1, 2, 'N');
      case HeroProp.none:
        break;
    }
    final pal = <String, Color>{
      'h': hair,
      'U': upper,
      'D': lower,
      'E': eye,
      'Z': beard ?? hair,
      'T': torso,
      'X': emblem,
      'A': arms,
      'G': gloves,
      'B': belt,
      'L': legs,
      'K': boots,
      'C': cape ?? torso,
      'R': const Color(0xFFD7262E),
      'W': const Color(0xFFF4F1E6),
      'V': const Color(0xFF1F4FD1),
      'S': const Color(0xFFC9CED6),
      'Y': const Color(0xFFF2C230),
      'P': const Color(0xFF7A5230),
      'N': const Color(0xFF3CF07A),
      'Q': const Color(0xFF6E0F14),
    };
    return ([for (final r in g) r.join()], pal);
  }
}

const _skin = Color(0xFFE8B48A);
const _skinD = Color(0xFF8D5A3B);
const _black = Color(0xFF1A1A20);
const _red = Color(0xFFD7262E);
const _blue = Color(0xFF1F4FD1);
const _navy = Color(0xFF1B2A6B);
const _gold = Color(0xFFF2C230);
const _white = Color(0xFFF4F1E6);
const _gray = Color(0xFF5C6270);
const _green = Color(0xFF2FA84F);
const _purple = Color(0xFF6A3FA0);

const _heroes = <String, HeroLook>{
  'örümcek adam': HeroLook(hair: _red, upper: _red, lower: _red, eye: _white, torso: _red, emblem: _black, arms: _red, gloves: _red, belt: _blue, legs: _blue, boots: _red, web: true),
  'batman': HeroLook(hair: _black, upper: _black, lower: _skin, eye: _white, torso: _gray, emblem: _gold, arms: _gray, gloves: _black, belt: _gold, legs: _gray, boots: _black, cape: _black, ears: true),
  'superman': HeroLook(hair: _black, upper: _skin, lower: _skin, eye: _black, torso: _blue, emblem: _red, arms: _blue, gloves: _blue, belt: _red, legs: _blue, boots: _red, cape: _red),
  'wonder woman': HeroLook(hair: _black, upper: _skin, lower: _skin, eye: _black, torso: _red, emblem: _gold, arms: _skin, gloves: Color(0xFFC9CED6), belt: _gold, legs: _navy, boots: _red, longHair: true, prop: HeroProp.lasso),
  'demir adam': HeroLook(hair: _red, upper: _gold, lower: _gold, eye: Color(0xFF8FE9FF), torso: _red, emblem: Color(0xFF8FE9FF), arms: _red, gloves: _gold, belt: _gold, legs: _red, boots: _red),
  'kaptan amerika': HeroLook(hair: _blue, upper: _blue, lower: _skin, eye: _white, torso: _blue, emblem: _white, arms: _blue, gloves: _red, belt: _red, legs: _blue, boots: _red, prop: HeroProp.shield),
  'thor': HeroLook(hair: Color(0xFFE2C26A), upper: _skin, lower: _skin, eye: Color(0xFF3B7BEA), torso: Color(0xFF3A3F4B), emblem: Color(0xFFC9CED6), arms: _skin, gloves: Color(0xFF3A3F4B), belt: Color(0xFF3A3F4B), legs: _black, boots: Color(0xFF3A3F4B), cape: _red, longHair: true, beard: Color(0xFFE2C26A), prop: HeroProp.hammer),
  'hulk': HeroLook(hair: _black, upper: Color(0xFF5DAA3A), lower: Color(0xFF5DAA3A), eye: _black, torso: Color(0xFF5DAA3A), emblem: Color(0xFF4A8F2C), arms: Color(0xFF5DAA3A), gloves: Color(0xFF5DAA3A), belt: _purple, legs: _purple, boots: Color(0xFF5DAA3A), bulky: true),
  'flash': HeroLook(hair: _red, upper: _red, lower: _skin, eye: _white, torso: _red, emblem: _gold, arms: _red, gloves: _red, belt: _gold, legs: _red, boots: _gold, wings: true, prop: HeroProp.lightning),
  'doktor strange': HeroLook(hair: _black, upper: _skin, lower: _skin, eye: _black, torso: _navy, emblem: _gold, arms: _navy, gloves: _skin, belt: Color(0xFFB08A4A), legs: _navy, boots: _black, cape: _red, beard: Color(0xFF6B6B6B)),
  'kara panter': HeroLook(hair: _black, upper: _black, lower: _black, eye: _white, torso: _black, emblem: Color(0xFFC9CED6), arms: _black, gloves: _black, belt: Color(0xFFC9CED6), legs: _black, boots: _black, ears: true, prop: HeroProp.claws),
  'wolverine': HeroLook(hair: _black, upper: _gold, lower: _skin, eye: _white, torso: _gold, emblem: _blue, arms: _blue, gloves: _blue, belt: _red, legs: _blue, boots: _blue, ears: true, prop: HeroProp.claws),
  'yeşil fener': HeroLook(hair: _black, upper: _black, lower: _skin, eye: _white, torso: _green, emblem: _white, arms: _black, gloves: _white, belt: _black, legs: _green, boots: _green, prop: HeroProp.ring),
  'aquaman': HeroLook(hair: Color(0xFFC9A04A), upper: _skin, lower: _skin, eye: Color(0xFF3B7BEA), torso: Color(0xFFE08A2A), emblem: _gold, arms: _green, gloves: _green, belt: _gold, legs: _green, boots: _green, longHair: true, beard: Color(0xFFC9A04A), prop: HeroProp.trident),
  'kaptan marvel': HeroLook(hair: Color(0xFFE2C26A), upper: _skin, lower: _skin, eye: _black, torso: _blue, emblem: _gold, arms: _red, gloves: _red, belt: _red, legs: _blue, boots: _red, longHair: true),
  'scarlet witch': HeroLook(hair: Color(0xFF9A2A2A), upper: _skin, lower: _skin, eye: _black, torso: _red, emblem: Color(0xFF7A1A2A), arms: _red, gloves: _red, belt: _black, legs: Color(0xFF7A1A2A), boots: _black, cape: _red, longHair: true),
  'black widow': HeroLook(hair: Color(0xFFC0622B), upper: _skin, lower: _skin, eye: _black, torso: _black, emblem: _red, arms: _black, gloves: _black, belt: _gold, legs: _black, boots: _black, longHair: true),
  'hawkeye': HeroLook(hair: Color(0xFF8A6A3A), upper: _skin, lower: _skin, eye: _black, torso: _purple, emblem: _black, arms: _skin, gloves: _black, belt: _black, legs: _black, boots: _purple, prop: HeroProp.bow),
  'cyborg': HeroLook(hair: Color(0xFFC9CED6), upper: _skinD, lower: Color(0xFFC9CED6), eye: _red, torso: Color(0xFFC9CED6), emblem: _red, arms: _gray, gloves: Color(0xFFC9CED6), belt: _gray, legs: Color(0xFFC9CED6), boots: _gray),
  'profesör x': HeroLook(hair: _skin, upper: _skin, lower: _skin, eye: _black, torso: _navy, emblem: _white, arms: _navy, gloves: _skin, belt: _black, legs: _navy, boots: _black, bald: true),
  'storm': HeroLook(hair: _white, upper: _skinD, lower: _skinD, eye: _white, torso: _black, emblem: _gold, arms: _black, gloves: _black, belt: _gold, legs: _black, boots: _black, cape: _black, longHair: true, prop: HeroProp.lightning),
  'vision': HeroLook(hair: _red, upper: _red, lower: _red, eye: _gold, torso: Color(0xFF2E7D4A), emblem: _gold, arms: _red, gloves: _red, belt: _gold, legs: Color(0xFF2E7D4A), boots: _red, cape: _gold),
  'karınca adam': HeroLook(hair: _red, upper: Color(0xFFC9CED6), lower: Color(0xFFC9CED6), eye: _red, torso: _red, emblem: _black, arms: _black, gloves: _red, belt: _black, legs: _red, boots: _black),
  'shazam': HeroLook(hair: _black, upper: _skin, lower: _skin, eye: _black, torso: _red, emblem: _gold, arms: _red, gloves: _gold, belt: _gold, legs: _red, boots: _gold, cape: _white, prop: HeroProp.lightning),
};
