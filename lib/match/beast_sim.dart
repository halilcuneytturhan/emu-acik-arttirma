part of 'beast_match.dart';

/// Özel hareketin türü.
enum BeastPower { roar, poison, grab, ram, dive, wave, charm, beam }

/// Hayvanın hamle takımı: tuş adları ve özel hareketi.
class BeastKit {
  const BeastKit(this.bite, this.heavy, this.special, this.power, {this.claw = false});
  final String bite, heavy, special;
  final BeastPower power;

  /// Vuruşun izi pençe çizgisi mi?
  final bool claw;

  static BeastKit of(String id, BeastLook k, {bool cute = false}) {
    bool h(String s) => k.has(s);
    bool n(String s) => s.split(' ').any(id.contains);
    if (cute) return BeastKit(k.shape == BeastShape.bird ? 'GAGA' : 'PATİ', 'ATIL', 'TATLI BAKIŞ', BeastPower.charm, claw: k.shape != BeastShape.bird);
    if (n('ejderha leviathan anka simsek_kusu zumrudu simurg umay')) return const BeastKit('PENÇE', 'PİKE', 'ALEV', BeastPower.wave, claw: true);
    return switch (k.shape) {
      BeastShape.quad when h('trunk') => const BeastKit('HORTUM', 'TOSLA', 'EZ', BeastPower.wave),
      BeastShape.quad when h('bull') || h('rhino') || h('trike') || h('boar') || h('unicorn') => const BeastKit('BOYNUZ', 'TOSLA', 'HÜCUM', BeastPower.ram),
      BeastShape.quad when h('clubtail') || h('spiketail') => const BeastKit('KUYRUK', 'TOSLA', 'DÖN', BeastPower.wave),
      BeastShape.quad when h('seal') || h('wide') => const BeastKit('ISIR', 'TOSLA', 'EZ', BeastPower.wave),
      BeastShape.quad when h('horse') || h('wool') => const BeastKit('ÇİFTE', 'TOSLA', 'HÜCUM', BeastPower.ram),
      BeastShape.quad when h('bear') => const BeastKit('PENÇE', 'ATIL', 'KÜKRE', BeastPower.roar, claw: true),
      BeastShape.quad when h('dog') => const BeastKit('ISIR', 'ATIL', 'ULU', BeastPower.roar),
      BeastShape.quad => const BeastKit('PENÇE', 'ATIL', 'KÜKRE', BeastPower.roar, claw: true),
      BeastShape.ape => const BeastKit('YUMRUK', 'ATIL', 'GÖĞÜS DÖV', BeastPower.roar),
      BeastShape.serpent when h('thick') => const BeastKit('ISIR', 'ATIL', 'SIKIŞTIR', BeastPower.grab),
      BeastShape.serpent => const BeastKit('ISIR', 'ATIL', 'ZEHİR', BeastPower.poison),
      BeastShape.lizard when h('croc') => const BeastKit('ISIR', 'ATIL', 'ÖLÜM DÖNÜŞÜ', BeastPower.grab),
      BeastShape.lizard => const BeastKit('ISIR', 'KUYRUK', 'ZEHİR', BeastPower.poison),
      BeastShape.bird => const BeastKit('GAGA', 'PENÇE', 'PİKE', BeastPower.dive, claw: true),
      BeastShape.fish => const BeastKit('ISIR', 'TOSLA', 'DEV DALGA', BeastPower.wave),
      BeastShape.octo => const BeastKit('KOL', 'ATIL', 'SIKIŞTIR', BeastPower.grab),
      BeastShape.jelly || BeastShape.frog => const BeastKit('DOKUN', 'ATIL', 'ZEHİR', BeastPower.poison),
      BeastShape.bug when h('beetle') || h('hopper') => const BeastKit('ISIR', 'TOSLA', 'HÜCUM', BeastPower.ram),
      BeastShape.bug when h('fly') => const BeastKit('SOK', 'ATIL', 'İĞNE', BeastPower.dive),
      BeastShape.bug => const BeastKit('ISIR', 'ATIL', 'ZEHİR', BeastPower.poison),
      BeastShape.rex => const BeastKit('ISIR', 'KUYRUK', 'KÜKRE', BeastPower.roar),
      BeastShape.sauropod => const BeastKit('KUYRUK', 'EZ', 'DEPREM', BeastPower.wave),
      BeastShape.brute when h('snakes') || h('dress') => const BeastKit('TIRMALA', 'ATIL', 'BÜYÜ', BeastPower.charm, claw: true),
      BeastShape.brute => const BeastKit('YUMRUK', 'EZ', 'DEPREM', BeastPower.wave),
      BeastShape.turtle => const BeastKit('ISIR', 'TOSLA', 'KABUK', BeastPower.ram),
      BeastShape.snail => const BeastKit('ISIR', 'ATIL', 'ZEHİR', BeastPower.poison),
    };
  }
}

class BeastInput {
  const BeastInput({this.joy = Offset.zero, this.bite = false, this.heavy = false, this.special = false, this.dodge = false});
  final Offset joy;
  final bool bite, heavy, special, dodge;
}

enum _Act { none, windup, strike, recover, dodge, down, held, dead }

enum _Move { bite, heavy, special }

/// Arenadaki hayvan: kart puanları vuruşunu, hızını ve canını belirler.
class Beast {
  Beast(this.item, Category c, this.side)
    : id = item.id.split('.').last,
      hero = isHeroCategory(c) ? HeroLook.of(item.id.split('.').last) : null,
      look = isHeroCategory(c) ? HeroLook.of(item.id.split('.').last)?.body ?? BeastLook.of('') : BeastLook.of(item.id.split('.').last).scaled(small),
      kit = (isHeroCategory(c) ? HeroLook.of(item.id.split('.').last)?.kit : null) ?? BeastKit.of(item.id.split('.').last, BeastLook.of(item.id.split('.').last), cute: c.id == 'cute_animals' || c.id == 'pets') {
    final keys = [for (final k in c.criteria) if (!k.computed) k];
    double s(int i) => (i < keys.length ? (item.scores[keys[i].key] ?? 5) : 5).toDouble();
    var sum = 0.0, w = 0.0;
    for (final k in keys) {
      sum += (item.scores[k.key] ?? 5) * k.weight;
      w += k.weight;
    }
    overall = w == 0 ? 5 : sum / w;
    atk = s(0);
    spd = s(1);
    maxHp = 70 + s(2) * 4 + overall * 5;
    hp = maxHp;
  }
  /// Bütün hayvanlar aynı oranda küçük: fil yine kargadan büyük kalır.
  static const small = .7;

  final Item item;
  final String id;
  final int side;
  final BeastLook look;
  final BeastKit kit;

  /// Kahraman kategorilerinde insan gövdesi; hayvanlarda boş.
  final HeroLook? hero;
  late final double atk, spd, overall, maxHp;
  late double hp;

  /// Başının üstü (yazılar ve yıldızlar için).
  double get top => hero != null ? 5.3 : look.size * 2.6 + .4;

  String get name => hero?.name ?? item.name.replaceAll(RegExp(r'\s*\(.*?\)'), '');
  double get damage => 5 + atk * .75 + overall * .55;
  double get speed => 4.6 + spd * .3;

  Offset pos = Offset.zero, vel = Offset.zero;

  /// Çevrimiçi: öbür telefonun son bildirdiği yer ve yön.
  Offset? net;
  double netFace = 0;
  double face = 0, stamina = 1, power = .25, gait = 0, walk = 0;
  double stun = 0, poison = 0, flash = 0, safe = 0, dealt = 0;
  _Act act = _Act.none;
  _Move move = _Move.bite;
  double t = 0, len = 0; // hareketin geçen süresi ve boyu
  bool hit = false;
  Offset dir = Offset.zero;
  /// Hamle bitmeden basılan tuş kısa süre saklanır: hızlı basışlar boşa gitmez.
  BeastInput? next;
  double nextT = 0;
  int alt = 0; // art arda vuruşlarda ısırma ve pençe değişir

  bool get free => act == _Act.none && stun <= 0 && hp > 0;
  double get _q => len <= 0 ? 0 : (t / len).clamp(0.0, 1.0);

  void start(_Act a, double seconds) {
    act = a;
    t = 0;
    len = seconds;
  }

  BeastPose pose(double time) {
    final o = BeastPose()
      ..t = time + side * 1.7
      ..gait = gait
      ..walk = walk
      ..flash = flash > 0 ? 1 : 0;
    if (look.flies) o.z = 1.1 + sin(time * 2.6 + side) * .12;
    if (poison > 0) o.tint = const Color(0xFF6BE04A);
    final q = _q, up = sin(q * pi);
    final claw = kit.claw && (alt.isOdd || move != _Move.bite) || kit.bite == 'YUMRUK' || kit.bite == 'KUYRUK' || kit.bite == 'HORTUM' && alt.isOdd;
    switch (act) {
      case _Act.windup:
        o.crouch = q;
        o.bite = -.35 * q;
        if (move == _Move.special) {
          o.rear = kit.power == BeastPower.ram ? 0 : q;
          o.jaw = q;
          o.crouch = 0;
        } else if (claw || move == _Move.heavy && kit.heavy == 'EZ') {
          o.rear = q * .55;
        }
      case _Act.strike:
        if (move == _Move.special && (kit.power == BeastPower.roar || kit.power == BeastPower.wave || kit.power == BeastPower.charm)) {
          o.rear = kit.power == BeastPower.wave ? max(0, 1 - q * 2.5) : 1 - q * .4;
          o.jaw = 1;
          o.swipe = kit.special == 'DÖN' ? up : 0;
        } else if (move == _Move.heavy && kit.heavy == 'KUYRUK') {
          o.swipe = up;
          o.jaw = .5;
        } else {
          o.bite = claw ? up * .35 : up;
          o.swipe = claw ? up : 0;
          o.rear = claw ? .55 * (1 - q) : 0;
          o.jaw = claw ? .6 : 1 - q * .7;
          if (move != _Move.bite && (kit.heavy == 'ATIL' || kit.power == BeastPower.dive)) o.z += up * (kit.power == BeastPower.dive && move == _Move.special ? 1.6 : 1.1);
        }
      case _Act.recover:
        o.crouch = .3 * (1 - q);
      case _Act.dodge:
        o.crouch = .6 * up;
        o.z += up * .35;
      case _Act.down:
        o.roll = q < .2 ? q * 5 : (q > .75 ? (1 - q) * 4 : 1);
        o.z = max(0, sin(min(1, q * 3) * pi)) * .8;
      case _Act.held:
        o.roll = .5 + sin(time * 22) * .3;
      case _Act.dead:
        // Yorulan hayvan yere çöker: ölmez, pes eder.
        o.crouch = min(1, t * 2.2);
        o.bite = -.3 * min(1, t * 2.2);
      case _Act.none:
        if (stun > 0) o.crouch = .7;
    }
    if (hp <= 0 && look.flies) o.z = max(0, 1.1 - t * 3);
    return o;
  }
}

class _Float {
  _Float(this.pos, this.text, this.color, {this.big = false});
  final Offset pos;
  final String text;
  final Color color;
  final bool big;
  double t = 0;
}

class _Dust {
  _Dust(this.pos, this.vel, this.z, this.vz, this.r, this.c, this.life);
  Offset pos, vel;
  double z, vz, r, life, age = 0;
  final Color c;
}

class _Slash {
  _Slash(this.pos, this.z, this.r, this.c, this.claw);
  final Offset pos;
  final double z, r;
  final Color c;
  final bool claw;
  double age = 0;
}

/// Kahramanın ışını: elden rakibe uzanır, hemen söner.
class _Ray {
  _Ray(this.from, this.to, this.color);
  final Offset from, to;
  final Color color;
  double age = 0;
}

class _Wave {
  _Wave(this.pos, this.color, this.speed, this.life);
  final Offset pos;
  final Color color;
  final double speed, life;
  double age = 0;
}

/// Gerçek zamanlı hayvan dövüşü. Yenilen hayvanın yerine sıradaki girer;
/// bütün hayvanları yenilen takım kaybeder. Kazanan hayvan canını korur.
class BeastSim implements DuelSim {
  BeastSim(Category c, MatchTeam me, MatchTeam rival, {int? seed, this.duo = false}) : rng = Random(seed) {
    teams = [
      for (final (i, t) in [me, rival].indexed) [for (final x in t.items.whereType<Item>().take(5)) Beast(x, c, i)],
    ];
    // Eksik kadroda iki taraf da aynı sayıda hayvanla çıkar.
    final n = min(teams[0].length, teams[1].length);
    if (n > 0) {
      for (final t in teams) {
        if (t.length > n) {
          final best = ([...t]..sort((a, b) => b.overall.compareTo(a.overall))).take(n).toSet();
          t.removeWhere((x) => !best.contains(x));
        }
      }
    }
    if (!duo) teams[1].shuffle(rng);
    _place(0);
    _place(1);
  }

  static const radius = 10.5, center = Offset(20, 30);
  final Random rng;

  /// İki tarafı da insan oynuyor: kadro sırası karışmaz, iki yumruk aynı hızda.
  final bool duo;
  late final List<List<Beast>> teams;
  final active = [0, 0];
  final events = <String>[];
  final floats = <_Float>[];
  final dust = <_Dust>[];
  final slashes = <_Slash>[];
  final waves = <_Wave>[];
  final rays = <_Ray>[];
  double time = 0, intro = 2.6, left = 150, shake = 0, slow = 0, bannerT = 0;
  final _swapCd = [0.0, 0.0];
  double _think = 0, _strafe = 1;
  /// Afiş kalıbı ({0} ad, {1} özel hareket); herkes kendi dilinde okur.
  String _banner = '', _bName = '', _bMove = '';
  String get banner => _banner.isEmpty ? '' : Lf(_banner, {'0': trUpper(_bName), '1': L(_bMove)});
  int fights = 1;
  bool over = false, byTime = false, _started = false;

  Beast cur(int s) => teams[s][active[s]];
  int alive(int s) => teams[s].where((x) => x.hp > 0).length;
  int get maxFights => teams[0].length + teams[1].length - 1;

  /// Yendiğin / yenilen hayvan sayısı.
  (int, int) get score => (teams[1].length - alive(1), teams[0].length - alive(0));

  /// Sonuç hiç berabere bitmez: süre dolunca önce ayakta kalan, sonra can.
  (int, int) result() {
    final (a, b) = score;
    if (a != b) return (a, b);
    double hp(int s) => teams[s].fold(0.0, (v, x) => v + max(0, x.hp) / x.maxHp);
    return hp(0) >= hp(1) ? (a + 1, b) : (a, b + 1);
  }

  void _place(int s) {
    final b = cur(s);
    final o = cur(1 - s);
    // Yeni gelen, arenadakinin karşısından girer.
    var from = Offset(s == 0 ? -1 : 1, 0);
    if (_started) {
      final d = center - o.pos;
      from = d.distance < 1 ? from : d / d.distance;
    }
    b
      ..pos = center + from * (_started ? 7.5 : 5)
      ..act = _Act.none
      ..stun = 0
      ..poison = 0
      ..safe = _started ? 1.0 : 0
      ..face = (_started ? o.pos - (center + from * 7.5) : -from).direction;
  }

  /// Yedekten değiştirme: içerideki biraz dinlenir. Çok sık yapılamaz.
  bool swap(int i, [int s = 0]) {
    if (over || intro > 0 || _swapCd[s] > 0 || i == active[s] || i < 0 || i >= teams[s].length || teams[s][i].hp <= 0 || !cur(s).free) return false;
    final old = cur(s);
    final p = old.pos, f = old.face;
    old.hp = min(old.maxHp, old.hp + old.maxHp * .08);
    active[s] = i;
    cur(s)
      ..pos = p
      ..face = f
      ..act = _Act.none
      ..stun = 0
      ..poison = 0
      ..safe = .8;
    _swapCd[s] = 5;
    _puff(p, 14, const Color(0xFFFFE9B0));
    _say('{0}', cur(s));
    return true;
  }

  void _say(String s, Beast b) {
    _banner = s;
    _bName = b.name;
    _bMove = b.kit.special;
    bannerT = 1.3;
  }

  void _show(_Float x) {
    floats.add(x);
    cues.add(['f', ..._xy(x.pos), x.text, x.color.toARGB32(), x.big]);
  }

  void _cut(_Slash x) {
    slashes.add(x);
    cues.add(['s', ..._xy(x.pos), net2(x.z), x.r, x.c.toARGB32(), x.claw]);
  }

  void _roll(_Wave x) {
    waves.add(x);
    cues.add(['w', ..._xy(x.pos), x.color.toARGB32(), x.speed, net2(x.life)]);
  }

  void _shine(_Ray x) {
    rays.add(x);
    cues.add(['y', ..._xy(x.from), ..._xy(x.to), x.color.toARGB32()]);
  }

  void _event(String e) {
    events.add(e);
    cues.add(['e', e]);
  }

  void _puff(Offset p, int n, Color c, {double z = .2}) {
    if (n > 1) cues.add(['p', ..._xy(p), n, c.toARGB32(), net2(z)]);
    _dusty(p, n, c, z);
  }

  void _dusty(Offset p, int n, Color c, double z) {
    if (!JoySettings.effects) return;
    for (var i = 0; i < n && dust.length < 90; i++) {
      final a = rng.nextDouble() * 2 * pi, v = 1 + rng.nextDouble() * 3;
      dust.add(_Dust(p + Offset.fromDirection(a, .4), Offset.fromDirection(a, v), z, 1 + rng.nextDouble() * 2.5, .14 + rng.nextDouble() * .2, c, .4 + rng.nextDouble() * .4));
    }
  }

  /// Yazı, toz, dalga ve sarsıntı: dövüşten bağımsız akar.
  void _flow(double dt) {
    cues.tick(dt);
    shake = max(0, shake - dt * 2.5);
    bannerT = max(0, bannerT - dt);
    for (final x in floats) {
      x.t += dt;
    }
    floats.removeWhere((x) => x.t > 1.2);
    for (final d in dust) {
      d
        ..age += dt
        ..pos += d.vel * dt
        ..z = max(.05, d.z + d.vz * dt)
        ..vz -= 7 * dt;
    }
    dust.removeWhere((d) => d.age > d.life);
    for (final s in slashes) {
      s.age += dt;
    }
    slashes.removeWhere((s) => s.age > .28);
    for (final w in waves) {
      w.age += dt;
    }
    waves.removeWhere((w) => w.age > w.life);
    for (final r in rays) {
      r.age += dt;
    }
    rays.removeWhere((r) => r.age > .4);
    for (final s in [0, 1]) {
      final b = cur(s);
      b.flash = max(0, b.flash - dt);
      if (b.hp <= 0) b.t += dt;
    }
  }

  /// [foe] boşsa rakibi bilgisayar oynatır.
  void step(double dt, BeastInput me, {BeastInput? foe}) {
    time += dt;
    _flow(dt);
    if (over) {
      cur(result().$1 > result().$2 ? 0 : 1).walk = 0;
      return;
    }
    if (intro > 0) {
      intro -= dt;
      if (intro <= 0) {
        _started = true;
        _event('start');
      }
      return;
    }
    // Yenilen yere düşer, kısa bir an sonra sıradaki gelir.
    for (final s in [0, 1]) {
      final b = cur(s);
      if (b.hp > 0) continue;
      if (b.t < 1.5) {
        final o = cur(1 - s);
        o.walk = 0;
        return;
      }
      if (alive(s) == 0) {
        over = true;
        _event('end');
        return;
      }
      active[s] = teams[s].indexWhere((x) => x.hp > 0);
      final w = cur(1 - s);
      w.hp = min(w.maxHp, w.hp + w.maxHp * .12); // kazanan nefeslenir
      fights++;
      _place(s);
      _puff(cur(s).pos, 16, const Color(0xFFFFE9B0));
      _say('{0}', cur(s));
    }
    left -= dt;
    for (final s in [0, 1]) {
      _swapCd[s] = max(0, _swapCd[s] - dt);
    }
    if (left <= 0) {
      left = 0;
      over = byTime = true;
      _event('end');
      return;
    }
    _drive(cur(0), cur(1), me, dt);
    _drive(cur(1), cur(0), foe ?? _brain(cur(1), cur(0), dt), dt);
    _separate();
  }

  // --------------------------------------------------------------- çevrimiçi

  final cues = DuelCues();
  static List<double> _xy(Offset p) => [net2(p.dx), net2(p.dy)];
  static Offset _flip(List<dynamic> l, [int i = 0]) => center * 2 - Offset(netD(l[i]), netD(l[i + 1]));
  static Offset _back(List<dynamic> l, [int i = 0]) => -Offset(netD(l[i]), netD(l[i + 1]));

  /// Tuşa boşuna basan misafir uyarıyı kendi telefonunda görür.
  void deny() => _show(_Float(cur(0).pos, 'Dolmadı', const Color(0xFFB8C4D6)));

  @override
  Map<String, dynamic> snapshot() => {
    'h': [
      for (final t in teams) [for (final b in t) [b.id, net2(b.hp), net2(b.dealt)]],
    ],
    'f': [
      for (final b in [cur(0), cur(1)])
        [
          ..._xy(b.pos), ..._xy(b.vel), ..._xy(b.dir), // 0-5
          for (final v in [b.face, b.stamina, b.power, b.walk, b.stun, b.poison, b.flash, b.safe, b.t, b.len]) net2(v), // 6-15
          b.act.index, b.move.index, b.alt, b.hit, // 16-19
        ],
    ],
    't': [for (final v in [time, intro, left, shake, slow, bannerT, _swapCd[0], _swapCd[1]]) net2(v)],
    'b': [_banner, _bName, _bMove],
    'q': [active[0], active[1], fights, over, byTime],
    'c': cues.share(),
  };

  @override
  void apply(Map<String, dynamic> m) {
    double d(List<dynamic> l, int i) => netD(l[i]);
    int n(List<dynamic> l, int i) => (l[i] as num).toInt();
    final r = m['q'] as List, t = m['t'] as List, b0 = m['b'] as List;
    for (final (i, raw) in (m['h'] as List).indexed) {
      final list = (raw as List).cast<List<dynamic>>(), team = teams[1 - i], by = {for (final b in team) b.id: b};
      // Sırayı ev sahibi belirler.
      if (list.every((x) => by.containsKey(x[0]))) {
        team
          ..clear()
          ..addAll([for (final x in list) by[x[0]]!]);
      }
      for (final (j, x) in list.indexed) {
        if (j >= team.length) break;
        team[j]
          ..hp = d(x, 1)
          ..dealt = d(x, 2);
      }
      active[1 - i] = min(n(r, i), team.length - 1);
    }
    for (final (i, raw) in (m['f'] as List).indexed) {
      final l = raw as List, b = cur(1 - i), act = _Act.values[n(l, 16)], at = _flip(l), q = d(l, 14);
      if ((at - b.pos).distance > 4 || b.net == null) b.pos = at;
      b
        ..net = at
        ..vel = _back(l, 2)
        ..dir = _back(l, 4)
        ..netFace = d(l, 6) + pi
        ..stamina = d(l, 7)
        ..power = d(l, 8)
        ..walk = d(l, 9)
        ..stun = d(l, 10)
        ..poison = d(l, 11)
        ..flash = d(l, 12)
        ..safe = d(l, 13)
        ..t = act == b.act && q > b.t - .12 && q < b.t + .05 ? b.t : q
        ..len = d(l, 15)
        ..act = act
        ..move = _Move.values[n(l, 17)]
        ..alt = n(l, 18)
        ..hit = l[19] as bool;
    }
    time = d(t, 0);
    intro = d(t, 1);
    _started = intro <= 0;
    left = d(t, 2);
    shake = d(t, 3);
    slow = d(t, 4);
    bannerT = d(t, 5);
    _swapCd.setAll(0, [d(t, 7), d(t, 6)]);
    _banner = b0[0] as String;
    _bName = b0[1] as String;
    _bMove = b0[2] as String;
    fights = n(r, 2);
    over = r[3] as bool;
    byTime = r[4] as bool;
    for (final c in cues.fresh(m['c'])) {
      switch (c[0]) {
        case 'f':
          floats.add(_Float(_flip(c, 1), c[3] as String, Color(n(c, 4)), big: c[5] as bool));
        case 's':
          slashes.add(_Slash(_flip(c, 1), d(c, 3), d(c, 4), Color(n(c, 5)), c[6] as bool));
        case 'w':
          waves.add(_Wave(_flip(c, 1), Color(n(c, 3)), d(c, 4), d(c, 5)));
        case 'y':
          rays.add(_Ray(_flip(c, 1), _flip(c, 3), Color(n(c, 5))));
        case 'p':
          _dusty(_flip(c, 1), n(c, 3), Color(n(c, 4)), d(c, 5));
        case 'e':
          final e = c[1] as String;
          events.add(e == 'ko_me' ? 'ko_them' : (e == 'ko_them' ? 'ko_me' : e));
      }
    }
  }

  @override
  void glide(double dt) {
    _flow(dt);
    if (over) return;
    intro = max(0, intro - dt);
    if (intro > 0) return;
    final k = 1 - exp(-16 * dt);
    for (final b in [cur(0), cur(1)]) {
      if (b.hp > 0) b.t += dt;
      b.gait += b.walk * b.speed * dt * 2.6 / b.look.size;
      final at = b.net;
      if (at == null) continue;
      b.net = at + b.vel * dt;
      b.pos = Offset.lerp(b.pos, b.net, k)!;
      final d = b.netFace - b.face;
      b.face += atan2(sin(d), cos(d)) * k;
    }
  }

  double _gap(Beast a, Beast b) => (a.pos - b.pos).distance - (a.look.reach + b.look.reach) * .76;

  /// Bilgisayar: yaklaşır, etrafında döner, kızaran hazırlıktan kaçar.
  BeastInput _brain(Beast b, Beast o, double dt) {
    _think -= dt;
    final d = o.pos - b.pos, n = d / max(.01, d.distance), side = Offset(-n.dy, n.dx), gap = _gap(b, o);
    if (_think <= 0) {
      _think = .24 + rng.nextDouble() * .36 - b.overall * .012;
      if (rng.nextDouble() < .3) _strafe = -_strafe;
      if (b.free) {
        final danger = o.act == _Act.windup && gap < 2.2;
        if (danger && rng.nextDouble() < .2 + b.spd * .03) return BeastInput(joy: side * _strafe - n * .4, dodge: true);
        if (b.power >= 1 && gap < (b.kit.power == BeastPower.ram || b.kit.power == BeastPower.dive || b.kit.power == BeastPower.beam ? 6 : 1.6) && o.safe <= 0) return BeastInput(joy: n, special: true);
        if (gap < .7 && o.act != _Act.dodge) {
          final r = rng.nextDouble();
          if (r < .2 && b.stamina > .4) return BeastInput(joy: n, heavy: true);
          if (r < .88) return BeastInput(joy: n, bite: true);
        } else if (gap > 1.6 && gap < 4 && b.stamina > .5 && rng.nextDouble() < .22) {
          return BeastInput(joy: n, heavy: true);
        }
      }
    }
    final tired = b.stamina < .25;
    return BeastInput(joy: (n * (tired ? -.5 : (gap > .4 ? 1 : .05)) + side * _strafe * (gap < 3 ? .5 : .15)) * .85);
  }

  void _drive(Beast b, Beast o, BeastInput inp, double dt) {
    if (b.hp <= 0) return;
    b.stamina = min(1, b.stamina + dt * .22);
    b.power = min(1, b.power + dt * .025);
    b.safe = max(0, b.safe - dt);
    b.vel *= exp(-6 * dt);
    b.pos += b.vel * dt;
    if (b.poison > 0) {
      b.poison -= dt;
      b.hp = max(1, b.hp - 3.2 * dt); // zehir tek başına bitirmez
    }
    final to = o.pos - b.pos;
    if (b.stun > 0) {
      b.stun -= dt;
      b.walk = 0;
      _clamp(b);
      return;
    }
    b.t += dt;
    if (b.act != _Act.none && (inp.bite || inp.heavy || inp.special || inp.dodge)) {
      b.next = inp;
      b.nextT = .3;
    }
    b.nextT -= dt;
    if (b.act == _Act.none && b.next != null) {
      if (b.nextT > 0) inp = BeastInput(joy: inp.joy, bite: b.next!.bite, heavy: b.next!.heavy, special: b.next!.special, dodge: b.next!.dodge);
      b.next = null;
    }
    switch (b.act) {
      case _Act.none:
        final j = inp.joy, m = min(1.0, j.distance);
        if (inp.dodge && b.stamina >= .25) {
          b
            ..stamina -= .25
            ..dir = m > .2 ? j / j.distance : -to / max(.01, to.distance)
            ..safe = .34
            ..start(_Act.dodge, .32);
          _puff(b.pos, 6, const Color(0xFFD8C49A));
          _event('dodge');
          break;
        }
        if (inp.special) {
          if (b.power >= 1) {
            _begin(b, _Move.special, .42);
            _say('{0}: {1}!', b);
            break;
          } else if (b.side == 0) {
            _show(_Float(b.pos, 'Dolmadı', const Color(0xFFB8C4D6)));
          }
        }
        if (inp.heavy && b.stamina >= .3) {
          b.stamina -= .3;
          _begin(b, _Move.heavy, .3);
          break;
        }
        if (inp.bite) {
          b.alt++;
          _begin(b, _Move.bite, b.side == 0 || duo ? .1 : .24);
          break;
        }
        if (m > .08) {
          final n = j / j.distance, v = b.speed * m;
          b.pos += n * v * dt;
          b.gait += v * dt * 2.6 / b.look.size;
          b.walk = m;
          // Yakındayken rakibe bakar, uzakta gittiği yöne.
          _turn(b, to.distance < 6.5 ? to : n, dt);
        } else {
          b.walk = max(0, b.walk - dt * 5);
          _turn(b, to, dt);
        }
      case _Act.windup:
        b.walk = 0;
        _turn(b, to, dt * 1.6);
        if (b.t >= b.len) _strike(b, o);
      case _Act.strike:
        final n = Offset.fromDirection(b.face), q = b._q;
        final dash = switch (b.move) {
          _Move.bite => 5.0,
          _Move.heavy => b.kit.heavy == 'KUYRUK' ? 3.0 : 15.0,
          _Move.special => b.kit.power == BeastPower.ram || b.kit.power == BeastPower.dive ? 19.0 : (b.kit.power == BeastPower.poison || b.kit.power == BeastPower.grab ? 11.0 : 0.0),
        };
        if (!b.hit && _gap(b, o) > .1) b.pos += n * dash * (1 - q * .5) * dt;
        b.gait += dash * dt * 2;
        if (dash > 12) _puff(b.pos, 1, const Color(0xFFD8C49A));
        if (!b.hit && q > .15 && _gap(b, o) < _range(b)) _land(b, o);
        if (b.t >= b.len) {
          if (!b.hit && b.move != _Move.special && o.act == _Act.dodge && _gap(b, o) < 3) _show(_Float(o.pos, 'KAÇTI!', const Color(0xFF7CE38B)));
          b.start(_Act.recover, b.move == _Move.bite ? .14 : (b.hit ? .3 : .55));
        }
      case _Act.dodge:
        b.pos += b.dir * (b.speed * 1.9 + 3) * (1 - b._q * .6) * dt;
        b.gait += dt * 20;
        if (b.t >= b.len) b.act = _Act.none;
      case _Act.recover || _Act.down || _Act.held:
        b.walk = 0;
        if (b.t >= b.len) {
          if (b.act == _Act.down) b.safe = .5;
          b.act = _Act.none;
        }
      case _Act.dead:
        break;
    }
    _clamp(b);
  }

  void _turn(Beast b, Offset to, double dt) {
    if (to.distance < .01) return;
    final d = to.direction - b.face, a = atan2(sin(d), cos(d));
    b.face += a * min(1, dt * 9);
  }

  void _clamp(Beast b) {
    final d = b.pos - center;
    if (d.distance > radius) b.pos = center + d / d.distance * radius;
  }

  void _separate() {
    final a = cur(0), b = cur(1), d = b.pos - a.pos, need = (a.look.reach + b.look.reach) * .76;
    if (a.hp <= 0 || b.hp <= 0 || d.distance >= need) return;
    final n = d.distance < .01 ? const Offset(1, 0) : d / d.distance, k = (need - d.distance) / 2;
    // İri hayvan yerinden az oynar.
    final w = b.look.size / (a.look.size + b.look.size);
    a.pos -= n * k * 2 * w;
    b.pos += n * k * 2 * (1 - w);
    _clamp(a);
    _clamp(b);
  }

  void _begin(Beast b, _Move m, double wind) {
    b
      ..move = m
      ..hit = false
      ..start(_Act.windup, wind);
  }

  double _range(Beast b) => switch (b.move) { _Move.bite => .95, _Move.heavy => 1.15, _Move.special => 1.3 };

  void _strike(Beast b, Beast o) {
    final p = b.kit.power;
    if (b.move != _Move.special) {
      b.start(_Act.strike, b.move == _Move.bite ? .22 : .36);
      return;
    }
    b.power = 0;
    b.start(_Act.strike, p == BeastPower.ram ? .55 : .5);
    final gap = _gap(b, o);
    void wave(Color c, double r) => _roll(_Wave(b.pos, c, 16, r / 16));
    switch (p) {
      case BeastPower.roar || BeastPower.charm:
        final charm = p == BeastPower.charm;
        wave(charm ? const Color(0xFFFF9AD0) : const Color(0xFFFFE15A), 9);
        _event('roar');
        shake = .3;
        b.hit = true;
        if (gap < 6.5 && o.safe <= 0) {
          o.act = _Act.none;
          o.stun = 1.5;
          _damage(b, o, b.damage * .9, push: 5, heavy: false);
          if (o.hp > 0) _show(_Float(o.pos, charm ? 'BÜYÜLENDİ!' : 'DONDU KALDI!', const Color(0xFFFFE15A), big: true));
        }
      case BeastPower.wave:
        final fire = b.kit.special == 'ALEV';
        wave(fire ? const Color(0xFFFF7A2A) : (b.kit.special == 'DEV DALGA' ? const Color(0xFF5BC8FF) : const Color(0xFFE8D2A0)), 6.5);
        _puff(b.pos, 26, fire ? const Color(0xFFFF8A3A) : const Color(0xFFD8C49A));
        _event('heavy');
        shake = .6;
        b.hit = true;
        if (gap < 4 && o.safe <= 0) _damage(b, o, b.damage * 2, push: 13, heavy: true);
      case BeastPower.beam:
        final n = Offset.fromDirection(b.face), far = b.pos + n * 11, c = b.look.b;
        _shine(_Ray(b.pos + n * 1.4, gap < 8 && o.safe <= 0 ? o.pos : far, c));
        _event('heavy');
        shake = .4;
        b.hit = true;
        // Yana kaçan rakibi ışın ıskalar.
        if (gap < 8 && o.safe <= 0) _damage(b, o, b.damage * 2, push: 10, heavy: true);
      default:
        break;
    }
  }

  void _land(Beast b, Beast o) {
    if (o.safe > 0 || o.hp <= 0) return;
    b.hit = true;
    final special = b.move == _Move.special;
    // Rakip hazırlanırken yakalarsan ya da arkasından vurursan kritik.
    final behind = cos((b.pos - o.pos).direction - o.face) < -.3;
    final crit = o.act == _Act.windup || behind;
    var dmg = b.damage * (b.move == _Move.bite ? 1 : 1.55) * (crit ? 1.35 : 1);
    if (special) {
      switch (b.kit.power) {
        case BeastPower.poison:
          o.poison = 6;
          dmg = b.damage * 1.1;
          _show(_Float(o.pos + const Offset(.5, 0), 'ZEHİRLENDİ!', const Color(0xFF8BF06A), big: true));
        case BeastPower.grab:
          dmg = b.damage * 2.2;
          _damage(b, o, dmg, push: 0, heavy: true);
          if (o.hp > 0) {
            o.start(_Act.held, 1.1);
            b.start(_Act.recover, .6);
          }
          return;
        default:
          dmg = b.damage * 2.3;
      }
    }
    if (crit && !special) _show(_Float(b.pos, 'KRİTİK!', const Color(0xFFFFE15A), big: true));
    _damage(b, o, dmg, push: b.move == _Move.bite ? 3 : 13, heavy: b.move != _Move.bite);
  }

  void _damage(Beast b, Beast o, double dmg, {required double push, required bool heavy}) {
    dmg *= .9 + rng.nextDouble() * .2;
    final n = o.pos - b.pos, u = n / max(.01, n.distance);
    b.dealt += min(dmg, o.hp);
    o.hp -= dmg;
    o.flash = .12;
    o.vel += u * push * (b.look.size / o.look.size).clamp(.6, 1.6);
    b.power = min(1, b.power + (heavy ? .16 : .11));
    o.power = min(1, o.power + .06);
    _show(_Float(o.pos, '-${dmg.round()}', heavy ? const Color(0xFFFFB13A) : Colors.white, big: heavy));
    _cut(_Slash(Offset.lerp(o.pos, b.pos, .3)!, o.look.size * 1.2, heavy ? 1.5 : 1.0, b.kit.claw ? Colors.white : const Color(0xFFFFE9A0), b.kit.claw));
    _puff(o.pos, heavy ? 14 : 5, const Color(0xFFD8C49A), z: .6);
    _event(heavy ? 'heavy' : 'hit');
    shake = max(shake, heavy ? .5 : .15);
    if (o.hp <= 0) {
      o
        ..hp = 0
        ..start(_Act.dead, 1.5);
      slow = .8;
      shake = .8;
      _event(o.side == 1 ? 'ko_them' : 'ko_me');
      _say(o.hero == null ? '{0} PES ETTİ!' : '{0} YENİLDİ!', o);
    } else if (heavy && push > 0) {
      o.start(_Act.down, .85); // ağır darbe devirir
    } else if (o.act == _Act.windup && o.move == _Move.bite) {
      o.start(_Act.recover, .2); // hızlı vuran öbürünün hamlesini bozar
    }
  }
}
