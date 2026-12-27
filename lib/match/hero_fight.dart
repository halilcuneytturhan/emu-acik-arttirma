part of 'beast_match.dart';

/// Kahraman ve kötü kategorileri: aynı arenada insan gövdeli dövüş.
bool isHeroCategory(Category c) => c.id == 'superheroes' || c.id == 'supervillains' || isPowerCategory(c);

/// Dövüşe çıkan kahraman. Adı, renkleri ve kıyafeti bize özeldir: karttaki
/// tanınmış karakterin adı, amblemi ya da kostümü arenada kullanılmaz.
class HeroLook {
  HeroLook(this.name, this.power, this.c, this.a, this.f, {this.special, this.prop = '', this.fx});
  final String name;
  final BeastPower power;
  final Color c, a;

  /// Güç kategorileri: özel hareketin adı, eldeki eşya ve parıltı rengi.
  final String? special;
  final String prop;
  final Color? fx;

  /// c pelerin, m göz maskesi, k kask, h kapüşon, b iri, f uçar,
  /// n maskesiz, t sarık, r taç.
  final String f;
  bool has(String x) => f.split(' ').contains(x);

  static HeroLook? of(String id) => _heroes[id];
  static final _made = <String, HeroLook>{};
  static HeroLook? forItem(Category c, Item i) => isPowerCategory(c) ? _made.putIfAbsent('${i.id}|${i.name}', () => _powerLook(c, i)) : (isHeroCategory(c) ? of(i.id.split('.').last) : null);

  BeastLook get body => BeastLook(BeastShape.brute, c, a, size: has('b') ? 1.2 : 1.05);

  BeastKit get kit => BeastKit(prop == 's' ? 'KILIÇ' : 'YUMRUK', has('b') ? 'EZ' : 'TEKME', special ?? switch (power) {
    BeastPower.beam => 'IŞIN',
    BeastPower.wave => 'ŞOK DALGASI',
    BeastPower.ram => 'HÜCUM',
    BeastPower.dive => 'GÖK İNİŞİ',
    BeastPower.grab => 'KAVRA',
    BeastPower.roar => 'FIRTINA',
    BeastPower.poison => 'ZEHİRLİ SİS',
    BeastPower.charm => 'ZİHİN GÜCÜ',
  }, power, claw: prop == 's');

  late final AthleteLook look = AthleteLook(
    name: name,
    kit: Kit(primary: c, secondary: a, pattern: KitPattern.plain, number: a),
    trousers: Color.lerp(c, Colors.black, .28),
    shorts: a,
    shoes: a,
    gloves: a,
    longSleeves: true,
    bulk: has('b') ? 1.5 : 1.12,
  );
}

final _heroes = <String, HeroLook>{
  'superman': HeroLook('Göktan', BeastPower.dive, Color(0xFF3CBCA7), Color(0xFFF78A1E), 'c f'),
  'wonder_woman': HeroLook('Alaza', BeastPower.ram, Color(0xFF873CBC), Color(0xFF1E8AF7), 'c'),
  'batman': HeroLook('Gölgehan', BeastPower.grab, Color(0xFFBC3C67), Color(0xFF1EF78A), 'h'),
  'orumcek_adam': HeroLook('Sarmaşık', BeastPower.grab, Color(0xFF51BC3C), Color(0xFFF7E61E), 'm'),
  'demir_adam': HeroLook('Çarkan', BeastPower.beam, Color(0xFF3C87BC), Color(0xFFF7AF1E), 'k'),
  'kaptan_amerika': HeroLook('Burçhan', BeastPower.ram, Color(0xFFBC783C), Color(0xFF1EAFF7), 'm c'),
  'thor': HeroLook('Gürlek', BeastPower.wave, Color(0xFF9C3CBC), Color(0xFFF7D31E), 'c b'),
  'hulk': HeroLook('Kayabaş', BeastPower.wave, Color(0xFF3C71BC), Color(0xFFF7831E), 'b'),
  'flash': HeroLook('Yelkovan', BeastPower.ram, Color(0xFF3CA7BC), Color(0xFFF71EF7), 'm'),
  'doktor_strange': HeroLook('Sihriban', BeastPower.beam, Color(0xFF3CBC7C), Color(0xFFF71EAF), 'h'),
  'kara_panter': HeroLook('Pusat', BeastPower.ram, Color(0xFFBC873C), Color(0xFF1EF7F7), 'm'),
  'wolverine': HeroLook('Törpü', BeastPower.ram, Color(0xFFBC3C91), Color(0xFF1EAFF7), 'm'),
  'yesil_fener': HeroLook('Işılay', BeastPower.beam, Color(0xFFBC3C7C), Color(0xFFF7F71E), 'm f'),
  'aquaman': HeroLook('Dalgar', BeastPower.wave, Color(0xFF6B3CBC), Color(0xFF1EF7D3), 'c'),
  'kaptan_marvel': HeroLook('Yıldıran', BeastPower.beam, Color(0xFF3CBC91), Color(0xFFF7661E), 'm f'),
  'scarlet_witch': HeroLook('Efsunay', BeastPower.charm, Color(0xFF3CBCBC), Color(0xFFF7C11E), 'c'),
  'black_widow': HeroLook('Çevikay', BeastPower.poison, Color(0xFF71BC3C), Color(0xFFAF1EF7), 'm'),
  'hawkeye': HeroLook('Okyar', BeastPower.beam, Color(0xFFBC5C3C), Color(0xFF1ED3F7), 'h'),
  'cyborg': HeroLook('Somunbey', BeastPower.beam, Color(0xFFBC9C3C), Color(0xFF661EF7), 'k'),
  'profesor_x': HeroLook('Düşünür', BeastPower.charm, Color(0xFF3C91BC), Color(0xFFF71E8A), 'c'),
  'storm': HeroLook('Boraysu', BeastPower.roar, Color(0xFF3CBC71), Color(0xFF1E66F7), 'c f'),
  'vision': HeroLook('Saydam', BeastPower.beam, Color(0xFFBC7C3C), Color(0xFFF71EF7), 'k'),
  'karinca_adam': HeroLook('Zerrecik', BeastPower.dive, Color(0xFF713CBC), Color(0xFF78F71E), 'k'),
  'shazam': HeroLook('Şimşekalp', BeastPower.beam, Color(0xFF3C9CBC), Color(0xFFF71ED3), 'c m'),
  'daredevil': HeroLook('Sezgin', BeastPower.ram, Color(0xFF3CBCB2), Color(0xFFF7C11E), 'h'),
  'batgirl': HeroLook('Geceay', BeastPower.grab, Color(0xFFBC673C), Color(0xFF1EF7AF), 'm c'),
  'silver_surfer': HeroLook('Astrona', BeastPower.dive, Color(0xFFBC3CBC), Color(0xFFF7D31E), 'f k'),
  'ghost_rider': HeroLook('Korkor', BeastPower.wave, Color(0xFF3CBC9C), Color(0xFFF71EAF), 'h'),
  'doktor_manhattan': HeroLook('Atomer', BeastPower.beam, Color(0xFFBC623C), Color(0xFFF7F71E), 'm f'),
  'green_arrow': HeroLook('Temren', BeastPower.poison, Color(0xFFA73CBC), Color(0xFFF7AF1E), 'h'),
  'nightwing': HeroLook('Akrobey', BeastPower.dive, Color(0xFFBC713C), Color(0xFFF71E8A), 'm'),
  'moon_knight': HeroLook('Hilalbey', BeastPower.dive, Color(0xFFBC3C5C), Color(0xFF1EAFF7), 'h c'),
  'thanos': HeroLook('Devran', BeastPower.wave, Color(0xFF3CBC7C), Color(0xFFF7C11E), 'b'),
  'joker': HeroLook('Şamatacı', BeastPower.poison, Color(0xFF3C87BC), Color(0xFFF7781E), 'm'),
  'lex_luthor': HeroLook('Hesapçı', BeastPower.beam, Color(0xFFBC8D3C), Color(0xFFAF1EF7), 'm'),
  'magneto': HeroLook('Mıknatıs', BeastPower.grab, Color(0xFF71BC3C), Color(0xFF1EAFF7), 'k'),
  'doktor_doom': HeroLook('Demirdük', BeastPower.beam, Color(0xFFBC3C51), Color(0xFFF7C11E), 'h'),
  'loki': HeroLook('Dalavere', BeastPower.charm, Color(0xFFBC673C), Color(0xFF1E8AF7), 'c m'),
  'darkseid': HeroLook('Karataş', BeastPower.beam, Color(0xFF3CBC51), Color(0xFFF7AF1E), 'b'),
  'ultron': HeroLook('Devre', BeastPower.beam, Color(0xFF913CBC), Color(0xFF8AF71E), 'k'),
  'venom': HeroLook('Katran', BeastPower.grab, Color(0xFF3C71BC), Color(0xFFF7F71E), 'b m'),
  'yesil_cin_green_goblin': HeroLook('Gulyaban', BeastPower.poison, Color(0xFFBC3C51), Color(0xFF1ED3F7), 'h f'),
  'doktor_ahtapot': HeroLook('Kolbastı', BeastPower.grab, Color(0xFFBC3C91), Color(0xFFF7F71E), 'm'),
  'bane': HeroLook('Balyoz', BeastPower.wave, Color(0xFF3C91BC), Color(0xFFF7661E), 'b k'),
  'harley_quinn': HeroLook('Cümbüş', BeastPower.ram, Color(0xFFBCB23C), Color(0xFFAF1EF7), 'm'),
  'kizil_kafatasi': HeroLook('Paslı', BeastPower.beam, Color(0xFF3C7CBC), Color(0xFF66F71E), 'h'),
  'avci_kraven': HeroLook('Tuzakçı', BeastPower.grab, Color(0xFF3CBCA7), Color(0xFFF71E66), 'h'),
  'galactus': HeroLook('Karadelik', BeastPower.wave, Color(0xFFBC673C), Color(0xFF661EF7), 'b k'),
  'brainiac': HeroLook('Verilord', BeastPower.charm, Color(0xFFBC3C7C), Color(0xFF1EF7F7), 'k'),
  'penguen': HeroLook('Buzluk', BeastPower.wave, Color(0xFF3CB2BC), Color(0xFFF71E66), 'c'),
  'mystique': HeroLook('Binyüz', BeastPower.charm, Color(0xFFBC913C), Color(0xFFF71EF7), 'h'),
  'deathstroke': HeroLook('Kılçık', BeastPower.ram, Color(0xFF3CBC9C), Color(0xFFF71EF7), 'm'),
  'sinestro': HeroLook('Korkutan', BeastPower.beam, Color(0xFF7CBC3C), Color(0xFFF7661E), 'm c'),
  'kingpin': HeroLook('Kasabaşı', BeastPower.wave, Color(0xFF713CBC), Color(0xFFF7C11E), 'b'),
  'hela': HeroLook('Karayel', BeastPower.roar, Color(0xFF3C91BC), Color(0xFFF7C11E), 'c f'),
  'killmonger': HeroLook('Yırtıcı', BeastPower.ram, Color(0xFFBC3C67), Color(0xFFF7F71E), 'm'),
  'ra_s_al_ghul': HeroLook('Kadim', BeastPower.poison, Color(0xFFBC3CBC), Color(0xFFF79D1E), 'h'),
  'scarecrow_korkuluk': HeroLook('Samancı', BeastPower.poison, Color(0xFF3C67BC), Color(0xFFF7C11E), 'h'),
  'carnage': HeroLook('Keşmekeş', BeastPower.grab, Color(0xFF3CA7BC), Color(0xFFF7C11E), 'm'),
  'reverse_flash': HeroLook('Tersyüz', BeastPower.ram, Color(0xFF913CBC), Color(0xFF1EF742), 'm'),
  'cheetah': HeroLook('Çizgili', BeastPower.ram, Color(0xFF3C7CBC), Color(0xFFF71E8A), 'm'),
  'mandarin': HeroLook('Mühürdar', BeastPower.beam, Color(0xFF71BC3C), Color(0xFFF78A1E), 'c'),
};

/// Kahramanın duruşu: aynı hamle durumundan insan gövdesi kurar.
Pose _heroPose(Beast b, double time) {
  final q = b._q, up = sin(q * pi), i = b.alt.isOdd ? 1 : 0, sx = i == 0 ? -1.0 : 1.0;
  final p = Pose.ready(time + b.side, low: .09, wide: .2);
  p.hands = [(-.2, .34, 1.36), (.22, .26, 1.3)];
  p.elbow = [(-.5, -.3, -.8), (.5, -.3, -.8)];
  if (b.hero!.has('f')) p.lift = .16 + sin(time * 2.6 + b.side) * .05;
  void both(V3 l, V3 r, double k) {
    p.mix(0, l, k);
    p.mix(1, r, k);
  }

  final special = b.move == _Move.special, power = b.kit.power;
  final cast = special && const {BeastPower.wave, BeastPower.roar, BeastPower.poison, BeastPower.charm}.contains(power);
  switch (b.act) {
    case _Act.windup:
      if (special) {
        cast ? both((-.3, .05, 2), (.3, .05, 2), q) : both((-.25, -.1, 1.1), (.25, -.1, 1.1), q);
        p.pz -= .12 * q;
      } else if (b.move == _Move.heavy) {
        p.pz -= .1 * q;
        p.twist = -.5 * sx * q;
        if (b.kit.heavy == 'EZ') both((-.15, .1, 2), (.15, .1, 2), q);
      } else {
        p.mix(i, (sx * .28, -.1, 1.25), q);
        p.twist = sx * .35 * q;
      }
    case _Act.strike:
      if (special && power == BeastPower.beam) {
        both((-.1, .62, 1.36), (.1, .62, 1.36), 1);
        p.lean = .1;
        p.feet = [(-.15, -.25, .07), (.15, .22, .07)];
      } else if (special && power == BeastPower.wave) {
        both((-.2, .5, .5), (.2, .5, .5), min(1, q * 4));
        p.pz -= .3 * min(1, q * 4);
        p.lean = .7;
      } else if (cast) {
        both((-.55, .35, 1.5), (.55, .35, 1.5), 1);
      } else if (special && power == BeastPower.ram) {
        p.lean = .8;
        p.run(b.gait, 6);
        p.mix(1, (.12, .62, 1.3), 1);
      } else if (special && power == BeastPower.dive) {
        p.lift += up * 1.1;
        p.lean = .5;
        p.step(1, (.1, .5, .55), 1);
        p.step(0, (-.1, -.3, .5), 1);
      } else if (special) {
        both((-.2, .6, 1.3), (.2, .6, 1.3), 1);
        p.lean = .4;
      } else if (b.move == _Move.heavy && b.kit.heavy == 'EZ') {
        both((-.12, .55, .8), (.12, .55, .8), min(1, q * 3));
        p.lean = .55;
      } else if (b.move == _Move.heavy) {
        // Yandan tekme: ayak rakibin göğsüne uzanır.
        p.step(1, (.06, .82, 1.15), up * 1.5);
        p.lean = -.25 * up;
        p.hipTwist = -.5 * up;
      } else {
        p.mix(i, (sx * .06, .66, 1.42), up * 1.6);
        p.twist = -sx * .55 * up;
        p.lean = .18;
        p.step(i, (sx * .16, .2, .07), up);
      }
    case _Act.recover:
      p.pz -= .06 * (1 - q);
    case _Act.dodge:
      p.pz -= .28 * up;
      p.lean = .5 * up;
    case _Act.down:
      final k = q < .2 ? q * 5 : (q > .7 ? (1 - q) / .3 : 1.0);
      p.tilt = -1.5 * k;
    case _Act.held:
      both((-.2, .15, 1), (.2, .15, 1), 1);
      p.lean = .2 + sin(time * 24) * .1;
    case _Act.dead:
      p.tilt = -1.5 * min(1, b.t * 2.2);
    case _Act.none:
      if (b.stun > 0) {
        p.headF = .12;
        p.lean = .35;
        both((-.3, .05, .9), (.3, .05, .9), 1);
      } else if (b.walk > .05) {
        p.run(b.gait, 1 + b.walk * 3);
      }
  }
  return p;
}

/// Kahramanın gövdesi: tek parça giysi, çizme ve maske.
class _HeroBody extends AthletePainter {
  _HeroBody(Canvas c, Cam3D cam, List<V3> j, this.h, Offset org, Offset fwd, double z, double k) : super(c, cam, j, h.look, org, fwd, z, k);
  final HeroLook h;

  @override
  void leg(int i) {
    super.leg(i);
    final kn = s[Joint.kn + i], ft = s[Joint.ft + i], toe = s[Joint.toe + i], top = Offset.lerp(kn, ft, .35)!;
    final r1 = u * .084, r2 = u * .076, f = u * .062;
    outline(top, ft, r1, r2);
    outline(ft, toe, f, f * .9);
    seg(ft, toe, f, f * .9, h.a);
    seg(top, ft, r1, r2, h.a);
  }

  @override
  void gear(double size, double away, double right) {
    final side = away.abs() < .55 && right.abs() > .3, back = !side && away > 0;
    c.save();
    c.translate(0, -u * .02);
    if (side && right < 0) c.scale(-1, 1);
    c.translate(-size / 2, -size / 2);
    c.scale(size / 13);
    final p = Paint()..isAntiAlias = false;
    void r(double x, double y, double w, double k, Color col) => c.drawRect(Rect.fromLTWH(x, y, w, k), p..color = col);
    const o = Color(0xFF120D0A);
    final hood = h.has('h'), helm = h.has('k'), dark = Color.lerp(h.c, Colors.black, .3)!;
    if (hood || helm) {
      // Başlık ya da kask: tepe, yanlar ve arkada ense örtülü.
      r(2, -1, 8, 1, o);
      r(1, 0, 10, back ? 11 : 5, o);
      r(0, 1, 12, back ? 9 : 5, o);
      r(1, 1, 10, back ? 9 : 4, h.c);
      r(2, 0, 8, 1, h.c);
      if (!back) {
        if (side) {
          r(0, 5, 5, 6, o);
          r(1, 5, 3, 5, dark);
        } else {
          r(0, 5, 2, 6, o);
          r(10, 5, 2, 6, o);
          r(1, 5, 1, 5, dark);
          r(10, 5, 1, 5, dark);
        }
      }
      r(3, 1, 3, 1, Color.lerp(h.c, Colors.white, .4)!);
      if (helm) r(side ? 4 : 5, -2, side ? 5 : 2, back ? 8 : 4, h.a);
    }
    if (h.has('t')) {
      // Sarık
      r(1, -1, 10, 1, o);
      r(0, 0, 12, 4, o);
      r(1, 0, 10, 3, h.a);
      r(2, 1, 8, 1, Color.lerp(h.a, Colors.black, .22)!);
      r(4, -1, 4, 1, Color.lerp(h.c, Colors.white, .15)!);
    } else if (h.has('r')) {
      // Taç
      const gold = Color(0xFFF4C430);
      r(1, 0, 10, 3, o);
      r(2, 1, 8, 1, gold);
      for (final x in const [2.0, 5.0, 8.0]) {
        r(x - .5, -2, 3, 3, o);
        r(x, -1, 2, 2, gold);
      }
    }
    if (h.has('n')) {
      c.restore();
      return;
    }
    // Göz maskesi: bakışı beyaz.
    final band = helm ? h.a : (h.has('m') ? h.c : dark);
    if (back) {
      if (!hood && !helm) r(1, 5, 10, 1, band);
    } else if (side) {
      r(1, 5, 11, 2, band);
      r(8, 5, 2, 2, Colors.white);
      r(9, 5, 1, 2, o);
    } else {
      r(1, 5, 10, 2, band);
      r(3, 5, 2, 2, Colors.white);
      r(7, 5, 2, 2, Colors.white);
    }
    c.restore();
  }
}

/// Kahramanı çizer: pelerin arkada, gövde, maske ve göğüste taş.
void paintHero(Canvas canvas, Cam3D cam, Beast b, double time) {
  final h = b.hero!, m = AthleteMotion.of(b), fwd = Offset.fromDirection(b.face);
  final j = m.ease(_heroPose(b, time).build(), b.act == _Act.strike ? .7 : .4);
  final a = _HeroBody(canvas, cam, j, h, b.pos, fwd, 0, athleteK * (h.has('b') ? 1.12 : .98))..flash = b.flash > 0 ? 1 : 0;
  a.ground();
  void cape() {
    if (!h.has('c')) return;
    final l = a.w[Joint.sh], r = a.w[Joint.sh + 1], pel = a.w[Joint.pelvis];
    final back = 0.5 + b.walk * .9 + (b.act == _Act.strike ? .8 : 0), sway = sin(time * 5 + b.side) * .16;
    final low = b.act == _Act.dead || b.act == _Act.down;
    V3 hem(V3 s, double k) => (pel.$1 + (s.$1 - pel.$1) * 1.6 - fwd.dx * back - fwd.dy * (sway + k), pel.$2 + (s.$2 - pel.$2) * 1.6 - fwd.dy * back + fwd.dx * (sway + k), low ? .1 : max(.25, pel.$3 - 1.7 + b.walk * .5));
    final pts = [a.pt(l), a.pt(r), a.pt(hem(r, 0)), a.pt(vMix(hem(l, .2), hem(r, .2), .5)), a.pt(hem(l, 0))];
    final path = Path()..addPolygon(pts, true);
    canvas.drawPath(path, Paint()..color = h.a);
    canvas.drawPath(Path()..addPolygon([pts[0], Offset.lerp(pts[0], pts[1], .45)!, pts[3], pts[4]], true), Paint()..color = const Color(0x22000000));
    canvas.drawPath(path, Paint()..color = figureInk..style = PaintingStyle.stroke..strokeWidth = a.line * 1.6..strokeJoin = StrokeJoin.round);
  }

  // Kamera sırtını görüyorsa pelerin gövdenin önünde kalır.
  final backView = fwd.dx * cam.fx + fwd.dy * cam.fy > .15;
  if (!backView) cape();
  a.paint();
  if (!backView) {
    final (p, n) = a.skinAt(.68, 0);
    final face = -(n.$1 * cam.fx + n.$2 * cam.fy);
    if (face > .15) {
      final o = a.pt(p), r = a.u * .075;
      canvas.drawPath(Path()..addPolygon([o + Offset(0, -r * 1.2), o + Offset(r * face, 0), o + Offset(0, r * 1.2), o + Offset(-r * face, 0)], true), Paint()..color = h.a);
    }
  }
  if (h.prop.isNotEmpty) _paintProp(canvas, a, h, fwd);
  if (backView) cape();
  if (h.fx != null) _paintAura(canvas, a, b, h.fx!, time);
}

/// Kahramanın küçük yüzü: maskeli piksel portre (yedek sırası ve sonuç kartı).
class HeroIcon extends StatelessWidget {
  const HeroIcon(this.hero, {super.key, required this.size, required this.edge});
  final HeroLook hero;
  final double size;
  final Color edge;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _HeroIconPainter(hero, edge));
}

class _HeroIconPainter extends CustomPainter {
  const _HeroIconPainter(this.h, this.edge);
  final HeroLook h;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 16;
    void r(double x, double y, double w, double k, Color c) => canvas.drawRect(Rect.fromLTWH(x * u, y * u, w * u + .3, k * u + .3), Paint()..color = c);
    final skin = faceFor(h.name).look.skinColor, dark = Color.lerp(h.c, Colors.black, .45)!;
    r(0, 0, 16, 16, edge);
    r(1, 1, 14, 14, Color.lerp(h.c, Colors.black, .72)!);
    r(2, 12, 12, 3, h.c);
    if (h.has('c')) {
      r(1, 11, 2, 4, h.a);
      r(13, 11, 2, 4, h.a);
    }
    r(7, 13, 2, 2, h.a);
    r(4, 3, 8, 9, skin);
    if (h.has('k') || h.has('h')) {
      r(3, 2, 10, 4, h.c);
      r(3, 2, 2, h.has('k') ? 9 : 10, h.c);
      r(11, 2, 2, h.has('k') ? 9 : 10, h.c);
      r(7, 2, 2, 3, h.a);
    } else {
      r(4, 2, 8, 2, dark);
    }
    if (h.has('t')) {
      r(3, 1, 10, 4, h.a);
      r(3, 3, 10, 1, Color.lerp(h.a, Colors.black, .25)!);
    } else if (h.has('r')) {
      r(4, 1, 8, 2, const Color(0xFFF4C430));
    }
    if (h.has('n')) {
      r(5, 6, 2, 2, const Color(0xFF1E1510));
      r(9, 6, 2, 2, const Color(0xFF1E1510));
    } else {
      if (!h.has('h')) r(4, 6, 8, 2, h.has('m') ? h.c : dark);
      r(5, 6, 2, 2, Colors.white);
      r(9, 6, 2, 2, Colors.white);
    }
    r(6, 10, 4, 1, const Color(0xFF5A2A22));
  }

  @override
  bool shouldRepaint(_HeroIconPainter old) => old.h != h || old.edge != edge;
}
