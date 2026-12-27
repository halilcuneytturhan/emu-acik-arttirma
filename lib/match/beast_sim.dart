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
      emu = isEmuCategory(c) ? EmuFighter.of(item.id.split('.').last) : null,
      hero = isHeroCategory(c) ? HeroLook.of(item.id.split('.').last) : null,
      look = isEmuCategory(c) ? EmuFighter.of(item.id.split('.').last)?.body ?? BeastLook.of('') : isHeroCategory(c) ? HeroLook.of(item.id.split('.').last)?.body ?? BeastLook.of('') : BeastLook.of(item.id.split('.').last).scaled(small),
      kit = (isEmuCategory(c) ? _emuKits[item.id.split('.').last] : isHeroCategory(c) ? HeroLook.of(item.id.split('.').last)?.kit : null) ?? BeastKit.of(item.id.split('.').last, BeastLook.of(item.id.split('.').last), cute: c.id == 'cute_animals' || c.id == 'pets') {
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

  /// EMU Karakterleri kategorisinde oyunun kendi karakteri.
  final EmuFighter? emu;
  bool get tall => hero != null || emu != null;
  late final double atk, spd, overall, maxHp;
  late double hp;

  /// Başının üstü (yazılar ve yıldızlar için).
  double get top => hero != null ? 5.3 : emu != null ? 5 : look.size * 2.6 + .4;

  String get name => hero?.name ?? item.name.replaceAll(RegExp(r'\s*\(.*?\)'), '');
  double get damage => 5 + atk * .75 + overall * .55;
  double get speed => 4.6 + spd * .3;

  Offset pos = Offset.zero, vel = Offset.zero;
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
class BeastSim {
  BeastSim(Category c, MatchTeam me, MatchTeam rival, {int? seed}) : rng = Random(seed) {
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
    teams[1].shuffle(rng);
    _place(0);
    _place(1);
  }

  static const radius = 10.5, center = Offset(20, 30);
  final Random rng;
  late final List<List<Beast>> teams;
  final active = [0, 0];
  final events = <String>[];
  final floats = <_Float>[];
  final dust = <_Dust>[];
  final slashes = <_Slash>[];
  final waves = <_Wave>[];
  final rays = <_Ray>[];
  double time = 0, intro = 2.6, left = 150, shake = 0, slow = 0, bannerT = 0, _swapCd = 0;
  double _think = 0, _strafe = 1;
  String banner = '';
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
  bool swap(int i) {
    if (over || intro > 0 || _swapCd > 0 || i == active[0] || i < 0 || i >= teams[0].length || teams[0][i].hp <= 0 || !cur(0).free) return false;
    final old = cur(0);
    final p = old.pos, f = old.face;
    old.hp = min(old.maxHp, old.hp + old.maxHp * .08);
    active[0] = i;
    cur(0)
      ..pos = p
      ..face = f
      ..act = _Act.none
      ..stun = 0
      ..poison = 0
      ..safe = .8;
    _swapCd = 5;
    _puff(p, 14, const Color(0xFFFFE9B0));
    _say(trUpper(cur(0).name));
    return true;
  }

  void _say(String s) {
    banner = s;
    bannerT = 1.3;
  }

  void _puff(Offset p, int n, Color c, {double z = .2}) {
    if (!JoySettings.effects) return;
    for (var i = 0; i < n && dust.length < 90; i++) {
      final a = rng.nextDouble() * 2 * pi, v = 1 + rng.nextDouble() * 3;
      dust.add(_Dust(p + Offset.fromDirection(a, .4), Offset.fromDirection(a, v), z, 1 + rng.nextDouble() * 2.5, .14 + rng.nextDouble() * .2, c, .4 + rng.nextDouble() * .4));
    }
  }

  void step(double dt, BeastInput me, {BeastInput? foe}) {
    time += dt;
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
    if (over) {
      cur(result().$1 > result().$2 ? 0 : 1).walk = 0;
      return;
    }
    if (intro > 0) {
      intro -= dt;
      if (intro <= 0) {
        _started = true;
        events.add('start');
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
        events.add('end');
        return;
      }
      active[s] = teams[s].indexWhere((x) => x.hp > 0);
      final w = cur(1 - s);
      w.hp = min(w.maxHp, w.hp + w.maxHp * .12); // kazanan nefeslenir
      fights++;
      _place(s);
      _puff(cur(s).pos, 16, const Color(0xFFFFE9B0));
      _say(trUpper(cur(s).name));
    }
    left -= dt;
    _swapCd = max(0, _swapCd - dt);
    if (left <= 0) {
      left = 0;
      over = byTime = true;
      events.add('end');
      return;
    }
    _drive(cur(0), cur(1), me, dt);
    _drive(cur(1), cur(0), foe ?? _brain(cur(1), cur(0), dt), dt);
    _separate();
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
          events.add('dodge');
          break;
        }
        if (inp.special) {
          if (b.power >= 1) {
            _begin(b, _Move.special, .42);
            _say('${trUpper(b.name)}: ${L(b.kit.special)}!');
            break;
          } else if (b.side == 0) {
            floats.add(_Float(b.pos, L('Dolmadı'), const Color(0xFFB8C4D6)));
          }
        }
        if (inp.heavy && b.stamina >= .3) {
          b.stamina -= .3;
          _begin(b, _Move.heavy, .3);
          break;
        }
        if (inp.bite) {
          b.alt++;
          _begin(b, _Move.bite, b.side == 0 ? .1 : .24);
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
          if (!b.hit && b.move != _Move.special && o.act == _Act.dodge && _gap(b, o) < 3) floats.add(_Float(o.pos, L('KAÇTI!'), const Color(0xFF7CE38B)));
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
    void wave(Color c, double r) => waves.add(_Wave(b.pos, c, 16, r / 16));
    switch (p) {
      case BeastPower.roar || BeastPower.charm:
        final charm = p == BeastPower.charm;
        wave(b.emu != null ? b.look.c : charm ? const Color(0xFFFF9AD0) : const Color(0xFFFFE15A), 9);
        events.add('roar');
        shake = .3;
        b.hit = true;
        if (gap < 6.5 && o.safe <= 0) {
          o.act = _Act.none;
          o.stun = 1.5;
          _damage(b, o, b.damage * .9, push: 5, heavy: false);
          if (o.hp > 0) floats.add(_Float(o.pos, charm ? L('BÜYÜLENDİ!') : L('DONDU KALDI!'), const Color(0xFFFFE15A), big: true));
        }
      case BeastPower.wave:
        final fire = b.kit.special == 'ALEV';
        wave(b.emu != null ? b.look.c : fire ? const Color(0xFFFF7A2A) : (b.kit.special == 'DEV DALGA' ? const Color(0xFF5BC8FF) : const Color(0xFFE8D2A0)), 6.5);
        _puff(b.pos, 26, fire ? const Color(0xFFFF8A3A) : const Color(0xFFD8C49A));
        events.add('heavy');
        shake = .6;
        b.hit = true;
        if (gap < 4 && o.safe <= 0) _damage(b, o, b.damage * 2, push: 13, heavy: true);
      case BeastPower.beam:
        final n = Offset.fromDirection(b.face), far = b.pos + n * 11, c = b.look.b;
        rays.add(_Ray(b.pos + n * 1.4, gap < 8 && o.safe <= 0 ? o.pos : far, b.emu != null ? b.look.c : c));
        events.add('heavy');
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
          floats.add(_Float(o.pos + const Offset(.5, 0), L('ZEHİRLENDİ!'), const Color(0xFF8BF06A), big: true));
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
    if (crit && !special) floats.add(_Float(b.pos, L('KRİTİK!'), const Color(0xFFFFE15A), big: true));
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
    floats.add(_Float(o.pos, '-${dmg.round()}', heavy ? const Color(0xFFFFB13A) : Colors.white, big: heavy));
    slashes.add(_Slash(Offset.lerp(o.pos, b.pos, .3)!, o.look.size * 1.2, heavy ? 1.5 : 1.0, b.kit.claw ? Colors.white : const Color(0xFFFFE9A0), b.kit.claw));
    _puff(o.pos, heavy ? 14 : 5, const Color(0xFFD8C49A), z: .6);
    events.add(heavy ? 'heavy' : 'hit');
    shake = max(shake, heavy ? .5 : .15);
    if (o.hp <= 0) {
      o
        ..hp = 0
        ..start(_Act.dead, 1.5);
      slow = .8;
      shake = .8;
      events.add(o.side == 1 ? 'ko_them' : 'ko_me');
      _say(Lf(o.hero == null ? '{0} PES ETTİ!' : '{0} YENİLDİ!', {'0': trUpper(o.name)}));
    } else if (heavy && push > 0) {
      o.start(_Act.down, .85); // ağır darbe devirir
    } else if (o.act == _Act.windup && o.move == _Move.bite) {
      o.start(_Act.recover, .2); // hızlı vuran öbürünün hamlesini bozar
    }
  }
}
