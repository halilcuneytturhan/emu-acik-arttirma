part of 'combat_match.dart';

class _F {
  _F(this.side, this.item, Discipline ring)
    : guc = _score(item, 0),
      cev = _score(item, 1),
      day = _score(item, 2),
      disc = ring,
      style = _Style.of(item, ring) {
    hp = maxHp;
    face = side == 0 ? -pi / 2 : pi / 2;
  }
  final int side; // 0 ben (altta başlar), 1 rakip
  final Item? item;
  final double guc, cev, day;
  final Discipline disc;
  final _Style style;

  /// Siklete göre boy: hafif sikletler en çok %11 küçük çizilir.
  double get bodyScale => (0.89 + (kilo - 50) * 0.0019).clamp(0.89, 1.04);
  late final double kilo = fighterKilo(item);

  /// Siklet farkı: 1 eşit, büyük olan ağır. Eskrimde kilonun önemi yok.
  double over(_F o) => disc.sword ? 1 : pow(kilo / o.kilo, 0.75).toDouble().clamp(0.55, 1.8);
  Offset pos = Offset.zero, vel = Offset.zero;
  double hp = 100, stamina = 1;

  double atk = 0; // saldırı animasyonu kalan süre
  int atkKind = 0; // 0 hafif, 1 ağır, 2 yere alma (tuş)
  _Move mv = _Move.all[_A.jab]!;
  bool atkHit = false; // bu saldırı darbe anını geçti mi
  double cd = 0, stun = 0, flash = 0;
  int chain = 0; // art arda hızlı vuruş
  double chainT = 0;

  /// Son sayılan boğuşma basışı ve yakın zamandaki dalış denemeleri.
  double tapAt = -1, shots = 0;

  /// Vuruş bitmeden basılan tuş kısa süre bekletilir (tepki kaçmasın).
  int qBtn = -1;
  Offset qJoy = Offset.zero;
  double qT = 0;

  bool block = false, _blockKey = false;
  double blockT = 9; // gardın kaç saniyedir kalkık olduğu
  double evade = 0; // kaçış kalan süre
  int evadeDir = 0; // 0 geri, 1 / -1 yana eğilme
  double counter = 0; // karşı vuruş penceresi

  // Yenen darbenin izi (görüntü): nereye, hangi yandan
  double hurt = 0;
  _Zone hurtZone = _Zone.head;
  int hurtSide = 1;
  bool hurtHard = false;

  /// Birikmiş yıpranma 0..1: kafa şişer, bacak ağırlaşır, gövde nefes keser.
  double headDmg = 0, legDmg = 0, bodyDmg = 0;

  double grip = 0; // rakibi kavramış: kalan süre
  double fly = 0, flyMax = 1; // havada (atılıyor)
  bool flyOver = false;
  Offset flyFrom = Offset.zero, flyTo = Offset.zero;
  double ground = 0; // yerde kalan süre
  double lock = 0; // rakibine bitiriş deniyor: ilerleme 0..1
  _Lock lockKind = _Lock.choke;
  double lockT = 0;
  bool rocked = false; // MMA: nakavtın eşiğinde, yerde

  bool down = false;
  int knockdowns = 0, points = 0, landed = 0, thrown = 0, waza = 0;
  double downT = 0;

  /// Baktığı yön (rad); yerdeyken donar.
  double face = 0;

  static double _score(Item? it, int i) {
    if (it == null) return 5;
    final v = it.scores.values.toList();
    return (i < v.length ? v[i] : 5).toDouble();
  }

  double get maxHp => 160 + day * 8;
  double get speed => (2.0 + cev * 0.12) * (1 - 0.35 * legDmg) * (disc.sword ? 1 : (1 + (75 - kilo) * 0.0025).clamp(0.9, 1.07)) * (stamina < 0.25 ? 0.82 : 1);
  double get _quick => atkKind == 0 && mv.heavy ? 0.7 : 1; // ağır hamlenin hızlı hâli
  double get windup => mv.wind * _quick - cev * 0.005;
  double get total => windup + mv.rec * _quick;
  double get flyQ => fly > 0 ? 1 - fly / flyMax : 0;
  bool get lying => ground > 0 || fly > 0 || down;
  int get lead => style.lefty ? 1 : -1; // öndeki yan: -1 sol
  String get name => item?.name ?? '';
  Offset get fwd => Offset(cos(face), sin(face));

  /// Raunt başında ve ayrılınca hareketler sıfırlanır.
  void calm() {
    vel = Offset.zero;
    atk = stun = cd = evade = counter = grip = fly = ground = lock = hurt = qT = 0;
    qBtn = -1;
    chain = 0;
    block = _blockKey = rocked = false;
  }
}

class _CSim {
  _CSim(this.teamA, this.teamB, {int seed = 7, Discipline? discipline}) : rng = Random(seed) {
    disc = discipline ?? Discipline.of(bestOf(teamA));
    f = [_F(0, bestOf(teamA), disc), _F(1, bestOf(teamB), disc)];
    _reset();
  }

  final MatchTeam teamA, teamB;

  /// Kamera ve gövde yumuşatması (yalnız görüntü).
  final view = _View();
  final Random rng;
  late final List<_F> f;
  late final Discipline disc;
  int round = 1;
  double time = 0, clock = _roundSec, pause = 0, intro = _introSec, banner = 0, shake = 0;
  static const _introSec = 3.6;
  double _stop = 0; // sert darbede kısacık donma
  String? bannerText;
  bool _done = false, ko = false;
  int? koWinner;

  /// Nakavtın türü ('NAKAVT', 'PES', 'TUŞ'…) sonuç kartında yazar.
  String koHow = 'NAKAVT';
  final events = <String>[];
  Offset? refPos;
  final sparks = <(Offset, double, bool)>[]; // yer, kalan süre, ağır mı

  /// Raunt raunt puanlar (hakem kartı).
  final cards = <List<int>>[];

  /// Küçük bilgi yazıları: yan, metin, kalan süre (skorun altında).
  final tips = <(int, String, double)>[];
  void _tip(int side, String s, [double t = 1.1]) {
    tips.removeWhere((x) => x.$1 == side);
    tips.add((side, s, t));
  }

  bool get over => _done;
  _F get me => f[0];
  _F get foe => f[1];

  /// Raunt arası: iki dövüşçü de köşesinde oturur.
  bool get resting => pause > 0 && !ko && !_done && round < _rounds && clock <= 0;
  static Offset cornerOf(int side) => side == 0 ? const Offset(0.85, _ring - 0.85) : const Offset(_ring - 0.85, 0.85);

  /// Çevrimiçi host: rakip dövüşçüyü misafir yönetir (bot değil).
  bool remote = false;
  Offset rJoy = Offset.zero;
  bool rLight = false, rHeavy = false, rBlock = false, rTake = false;

  /// Rakip çok gerideyse toparlanır, çok öndeyse biraz geri çekilir (maç kopmasın).
  double get botEdge {
    if (remote) return 1;
    final d = me.points - foe.points;
    return d >= 8 ? 1.3 : (d <= -10 ? 0.8 : 1.0);
  }

  void _say(String s, [double t = 1.4]) {
    bannerText = s;
    banner = t;
  }

  void _reset() {
    // Eskrim: pistin iki ucunda; diğerleri karşılıklı köşeler
    final k = disc.sword ? 0.2 : 0.22;
    me.pos = Offset(_ring / 2, _ring * (0.5 + k));
    foe.pos = Offset(_ring / 2, _ring * (0.5 - k));
    for (final x in f) {
      x.calm();
      x.face = x.side == 0 ? -pi / 2 : pi / 2;
    }
  }

  void step(double dt, Offset joy, {bool light = false, bool heavy = false, bool block = false, bool take = false}) {
    if (_stop > 0) {
      _stop -= dt;
      _queue(me, joy, light, heavy, take);
      return;
    }
    time += dt;
    for (final x in f) {
      x.flash = max(0, x.flash - dt);
      x.hurt = max(0, x.hurt - dt);
    }
    banner = max(0, banner - dt);
    shake = max(0, shake - dt);
    _fade(dt);
    if (_done) return;
    if (intro > 0) {
      intro -= dt;
      if (intro <= 0) {
        events.add('bell');
        _say('RAUNT 1');
      }
      return;
    }
    if (pause > 0) {
      _paused(dt);
      return;
    }
    if (f.any((x) => x.down)) {
      _count(dt);
      return;
    }

    clock -= dt;
    if (clock <= 0) {
      clock = 0;
      events.add('bell');
      cards.add([me.points - _sum(0), foe.points - _sum(1)]);
      pause = round >= _rounds ? 2.0 : _breakSec;
      _say(round >= _rounds ? L('MAÇ BİTTİ') : 'RAUNT SONU');
      for (final x in f) {
        x.calm();
      }
      return;
    }

    _guard(me, block, joy);
    _move(me, joy, dt);
    if (light) _press(me, 0, joy);
    if (heavy) _press(me, 1, joy);
    if (take && disc.takedown) _press(me, 2, joy);
    if (remote) {
      _guard(foe, rBlock, rJoy);
      _move(foe, rJoy, dt);
      if (rLight) _press(foe, 0, rJoy);
      if (rHeavy) _press(foe, 1, rJoy);
      if (rTake && disc.takedown) _press(foe, 2, rJoy);
      rLight = rHeavy = rTake = false;
    } else {
      _bot(dt);
    }
    for (final x in f) {
      _update(x, dt);
      if (pause > 0) return;
    }
    _bodies(dt);
    for (final x in f) {
      _turn(x, dt);
    }
  }

  void _queue(_F x, Offset joy, bool light, bool heavy, bool take) {
    if (!light && !heavy && !take) return;
    x.qBtn = take && disc.takedown ? 2 : (heavy ? 1 : 0);
    x.qJoy = joy;
    x.qT = 0.25;
  }

  int _sum(int i) => cards.fold(0, (a, c) => a + c[i]);

  void _fade(double dt) {
    for (var i = sparks.length - 1; i >= 0; i--) {
      final s = sparks[i];
      sparks[i] = (s.$1, s.$2 - dt, s.$3);
      if (sparks[i].$2 <= 0) sparks.removeAt(i);
    }
    for (var i = tips.length - 1; i >= 0; i--) {
      final s = tips[i];
      tips[i] = (s.$1, s.$2, s.$3 - dt);
      if (tips[i].$3 <= 0) tips.removeAt(i);
    }
  }

  /// Raunt arası, maç sonu ve nakavt sonrası bekleme.
  void _paused(double dt) {
    pause -= dt;
    for (final x in f) {
      // Son hareket yarım kalmasın: atılan düşer, düşen yatar, vuran toparlanır
      if (x.fly > 0) {
        x.fly = max(0, x.fly - dt);
        x.pos = _inside(Offset.lerp(x.flyFrom, x.flyTo, x.fly > 0 ? x.flyQ : 1)!);
        if (x.fly <= 0) _land(f[1 - x.side], x);
      }
      x.atk = max(0, x.atk - dt);
      if (x.down) x.downT += dt;
    }
    // Pes ettiren kilidi bırakır, ayağa kalkıp sevinir
    if (ko && pause < _koSec - 1.6) me.lock = foe.lock = 0;
    if (resting) {
      for (final x in f) {
        x.stamina = min(1, x.stamina + dt * 0.24);
        x.hp = min(x.maxHp, x.hp + dt * (1.2 + x.day * 0.2));
        // Köşesine yürür, oturur
        final to = cornerOf(x.side) - x.pos;
        x.vel = to.distance > 0.08 && !disc.sword ? to / to.distance * min(3.4, to.distance * 6) : Offset.zero;
        x.pos += x.vel * dt;
        final want = to.distance > 0.3 ? to.direction : (const Offset(_ring / 2, _ring / 2) - x.pos).direction;
        x.face += _arc(want - x.face) * min(1, dt * 9);
      }
    }
    if (pause > 0) return;
    pause = 0;
    if (ko || round >= _rounds) {
      _finish();
    } else {
      round++;
      clock = _roundSec;
      for (final x in f) {
        x.headDmg *= 0.75;
        x.legDmg *= 0.6;
        x.bodyDmg *= 0.6;
      }
      _reset();
      events.add('bell');
      _say('RAUNT $round');
    }
  }

  /// Yere düşen: hakem sayar.
  void _count(double dt) {
    for (final x in f) {
      if (!x.down) {
        // Ayaktaki tarafsız köşeye çekilir
        final away = x.pos - f[1 - x.side].pos;
        if (away.distance < 2.4) x.vel = away / max(0.1, away.distance) * 1.5;
        x.pos = _inside(x.pos + x.vel * dt);
        x.vel *= 0.94;
        x.atk = max(0, x.atk - dt);
        continue;
      }
      x.downT += dt;
      final count = (x.downT / 0.45).floor() + 1;
      if (count != _lastCount) {
        _lastCount = count;
        if (count <= 10) _say('$count', 0.42);
        events.add('count');
      }
      final getUp = upAt(x);
      if (count >= getUp) {
        x.down = false;
        x.hp = max(x.hp, x.maxHp * (0.25 + x.day * 0.015));
        x.stun = 0.6;
        _lastCount = 0;
        _say('DEVAM!');
      } else if (count > 10) {
        x.downT = max(x.downT, 1);
        _win(1 - x.side, 'NAKAVT', 'NAKAVT!', 'NAKAVT OLDUN');
        return;
      }
    }
  }

  /// Kaçıncı sayıda kalkar (99: kalkamaz).
  static int upAt(_F x) => x.knockdowns < 2 ? 4 + (10 - x.day).clamp(0, 4).toInt() : 99;

  int _lastCount = 0;

  void _win(int side, String how, String mine, String theirs) {
    if (ko) return;
    ko = true;
    koWinner = side;
    koHow = how;
    cards.add([me.points - _sum(0), foe.points - _sum(1)]);
    _say(side == 0 ? mine : theirs, 2.4);
    events.add(side == 0 ? 'ko' : 'concede');
    pause = _koSec;
  }

  // ------------------------------------------------------------- hareket
  static double _arc(double a) => atan2(sin(a), cos(a));

  Offset _inside(Offset p) => disc.sword
      ? Offset(p.dx.clamp(_ring / 2 - 0.45, _ring / 2 + 0.45), p.dy.clamp(0.4, _ring - 0.4)) // dar pist
      : Offset(p.dx.clamp(0.5, _ring - 0.5), p.dy.clamp(0.5, _ring - 0.5));

  void _turn(_F x, double dt) {
    final o = f[1 - x.side];
    if (x.lying || (o.fly > 0 && x.atk > 0)) return;
    final d = o.pos - x.pos;
    if (o.ground > 0 && disc == Discipline.mma) {
      x.face = o.face + pi;
    } else if (d.distance > 0.15) {
      x.face += _arc(d.direction - x.face) * min(1, dt * 12);
    }
  }

  void _guard(_F x, bool key, Offset joy) {
    final fresh = key && !x._blockKey;
    x._blockKey = key;
    final free = x.stun <= 0 && x.atk <= 0 && !x.lying && x.evade <= 0;
    // BLOK'a joystick iterek basmak: eğilip kaçma
    if (fresh && free && joy.distance > 0.55 && x.stamina > 0.06 && f[1 - x.side].grip <= 0) {
      final axis = f[1 - x.side].pos - x.pos, u = axis / max(0.01, axis.distance);
      final fw = joy.dx * u.dx + joy.dy * u.dy, la = joy.dx * u.dy - joy.dy * u.dx;
      if (fw < 0.6) {
        x.evade = 0.36;
        x.evadeDir = la.abs() > fw.abs() ? (la > 0 ? 1 : -1) : 0;
        x.stamina -= 0.05;
        x.block = false;
        events.add('dodge');
        return;
      }
    }
    final on = key && x.stun <= 0 && x.atk <= 0 && x.fly <= 0 && x.evade <= 0;
    if (on && !x.block) x.blockT = 0;
    x.block = on;
  }

  void _move(_F x, Offset joy, double dt) {
    final o = f[1 - x.side];
    if (x.fly > 0) return;
    if (x.stun > 0 || x.down || x.ground > 0 || x.lock > 0) {
      x.vel *= 0.85;
    } else if (x.evade > 0) {
      final d = x.pos - o.pos, u = d / max(0.01, d.distance);
      final way = x.evadeDir == 0 ? u : Offset(-u.dy, u.dx) * x.evadeDir.toDouble() * 0.7;
      x.vel = way * (x.evade > 0.14 ? 3.0 : 0.8);
    } else {
      final held = x.grip > 0 || o.grip > 0;
      final slow = held ? 0.3 : (x.block ? 0.45 : (x.atk > 0 ? 0.3 : 1.0));
      var want = (joy.distance > 1 ? joy / joy.distance : joy) * x.speed * slow;
      // Vuruşta öne basar: hamle rakibe ulaşsın
      if (x.atk > 0 && !x.atkHit && x.mv.strike && !x.mv.onGround && o.fly <= 0) {
        final d = o.pos - x.pos, dist = d.distance;
        final ideal = disc.sword ? 1.5 : (x.mv.isKick ? 1.15 : 0.95);
        if (dist > ideal && dist < x.mv.reach + 0.5) want += d / dist * (disc.sword ? 3.2 : 1.5);
      }
      x.vel = Offset.lerp(x.vel, want, min(1, dt * 12))!;
    }
    x.pos += x.vel * dt;
  }

  /// İki gövdenin birbirine göre yeri: kavrama, yerde üstte kalma, itişme.
  void _bodies(double dt) {
    for (final x in f) {
      final o = f[1 - x.side];
      if (x.fly > 0) {
        final q = x.flyQ;
        x.pos = Offset.lerp(x.flyFrom, x.flyTo, x.flyOver ? q : min(1, q * 1.3))!;
        continue;
      }
      if (x.ground > 0) {
        // Üstteki: MMA'da bacakların arasında, güreş ve judoda yan kontrolde
        final u = x.fwd;
        final want = x.pos + (disc == Discipline.mma ? u * 0.12 : Offset(-u.dy, u.dx) * 0.42);
        if (o.fly <= 0) o.pos = Offset.lerp(o.pos, want, min(1, dt * 8))!;
      } else if (x.grip > 0 && o.fly <= 0) {
        final d = o.pos - x.pos, dist = max(0.01, d.distance);
        final fix = d / dist * (dist - 0.68) * min(1.0, dt * 14) / 2;
        x.pos += fix;
        o.pos -= fix;
      }
    }
    final d = foe.pos - me.pos, dist = d.distance;
    final near = me.grip > 0 || foe.grip > 0 ? 0.6 : (disc.sword ? 1.0 : (disc.grapple ? 0.8 : 0.9));
    if (dist < near && dist > 0 && !me.lying && !foe.lying) {
      final push = d / dist * (near - dist) / 2;
      me.pos -= push;
      foe.pos += push;
    }
    for (final x in f) {
      x.pos = _inside(x.pos);
    }
  }

  // ------------------------------------------------------------- hamleler

  /// Bir tuşa basıldı: duruma göre vuruş, çırpınma, kurtulma ya da bitiriş.
  void _press(_F x, int btn, Offset joy) {
    final o = f[1 - x.side];
    if (x.down || x.fly > 0 || o.down) return;
    // Boğuşmada saniyede en çok ~5 basış sayılır: hız yarışı değil, tempo
    if (x.lock > 0 || o.lock > 0 || x.ground > 0 || (o.grip > 0 && btn == 0)) {
      if (time - x.tapAt < 0.19 && time >= x.tapAt) return;
      x.tapAt = time;
    }
    if (x.lock > 0) {
      x.lock += 0.026 + x.guc * 0.0012;
      return;
    }
    if (o.lock > 0) {
      o.lock -= (0.024 + x.guc * 0.0012) * (o.lockKind == _Lock.triangle ? 0.8 : 1); // üçgenden çıkmak zor
      return;
    }
    if (x.ground > 0) {
      if (btn == 2 && disc == Discipline.mma && x.cd <= 0) return _sweep(x, o);
      x.ground = max(0, x.ground - (x.rocked ? 0.06 : 0.09));
      return;
    }
    if (o.grip > 0) {
      if (btn == 0 || x.cd > 0 || x.stun > 0) {
        o.grip -= 0.16;
        if (o.grip <= 0) {
          o.stun = 0.25;
          _tip(x.side, 'KURTULDU');
        }
        return;
      }
      // Tutulan FIRLAT'a basarsa: ters çevirme denemesi
      x.cd = 0.8;
      x.stamina = max(0, x.stamina - 0.1);
      if (rng.nextDouble() < 0.26 + (x.guc - o.guc) * 0.03 + (x.stamina - o.stamina) * 0.2) {
        o.grip = 0;
        o.atk = 0;
        o.stun = 0.3;
        x.grip = 1.2;
        x.counter = 1.0;
        x.cd = 0;
        _tip(x.side, 'TERS ÇEVİRDİ!');
        _start(x, _Move.pick(disc, 1, _aim(x, joy), false, 0.7, 0), 1);
      }
      return;
    }
    if (x.atk > 0 || x.cd > 0 || x.stun > 0 || x.evade > 0) {
      x.qBtn = btn;
      x.qJoy = joy;
      x.qT = 0.22;
      return;
    }
    if (o.ground > 0 && o.fly <= 0) {
      _onTop(x, o, btn, joy);
      return;
    }
    if (btn == 2) {
      _start(x, _Move.all[_A.shoot]!, 2);
      return;
    }
    if (x.chainT <= 0) x.chain = 0;
    final d = (o.pos - x.pos).distance;
    final aim = _aim(x, joy);
    var m = _Move.pick(disc, btn, aim, _back(x, joy), d, x.chain);
    // Kavramışken aynı tuş: rakibi kendine çekip dengesini bozar
    if (m.a == _A.grip && x.grip > 0) m = _Move.all[_A.snap]!;
    _start(x, m, btn);
  }

  /// Joystick yönü dövüş eksenine göre: 1 yukarı (kafa), -1 aşağı (gövde).
  int _aim(_F x, Offset joy) {
    final u = axisOf(x), l = u.distance;
    if (l < 0.01 || joy.distance < 0.5) return 0;
    // Ekranın yukarısı: iki dövüşçü yan yana durunca kameradan uzağa olan yön
    final up = (joy.dx * u.dy - joy.dy * u.dx) / l, fw = (joy.dx * u.dx + joy.dy * u.dy) / l;
    return up.abs() < 0.45 || up.abs() < fw.abs() * 0.8 ? 0 : (up > 0 ? 1 : -1);
  }

  /// Dövüş ekseni: rakibe doğru. MMA'da yerde gövdeler üst üstedir, yön
  /// aradaki mesafeden değil bakıştan alınır.
  Offset axisOf(_F x) {
    final o = f[1 - x.side];
    return disc == Discipline.mma && (x.ground > 0 || o.ground > 0) ? x.fwd : o.pos - x.pos;
  }

  bool _back(_F x, Offset joy) {
    final u = f[1 - x.side].pos - x.pos;
    return joy.dx * u.dx + joy.dy * u.dy < -0.5 * max(0.01, u.distance);
  }

  void _start(_F x, _Move m, int btn) {
    final cost = btn == 0 ? min(m.cost, 0.08) : m.cost;
    if (x.stamina < cost * 0.6) {
      if (x.side == 0) _tip(0, 'NEFESİN KALMADI', 0.8);
      return;
    }
    x.stamina = max(0, x.stamina - cost);
    x.mv = m;
    x.atkKind = btn;
    x.atk = x.total;
    x.atkHit = false;
    x.block = false;
    x.evade = 0;
    x.cd = x.total + (btn == 0 ? 0.05 : (btn == 1 ? 0.24 : 0.9));
    x.thrown++;
    if (btn == 0) {
      x.chain++;
      x.chainT = x.total + 0.45;
    } else {
      x.chain = 0;
    }
    events.add('swing');
  }

  /// Yerdeki rakibin üstünde: vur ya da bitiriş dene.
  void _onTop(_F x, _F o, int btn, Offset joy) {
    if (disc == Discipline.mma) {
      final aim = _aim(x, joy);
      if (btn < 2) return _start(x, _Move.all[btn == 0 ? (aim < 0 ? _A.gnpBody : _A.gnp) : (aim < 0 ? _A.gnpRib : _A.gnpElbow)]!, btn);
      return _lockOn(x, o, lockFor(aim, joy.distance > 0.5));
    }
    if (disc == Discipline.wrestling) {
      if (btn == 0) return _start(x, _Move.all[_A.roll]!, 0);
      return _lockOn(x, o, _Lock.pin);
    }
    if (disc == Discipline.judo) return _lockOn(x, o, _Lock.hold);
    _start(x, _Move.all[_A.gnp]!, btn); // boksta yere düşene vurulmaz: buraya gelmez
  }

  /// Kilit tuşu: yukarı üçgen boğma, aşağı kol kilidi, yana Kimura, düz boğma.
  static _Lock lockFor(int aim, bool side) => aim > 0 ? _Lock.triangle : (aim < 0 ? _Lock.armbar : (side ? _Lock.kimura : _Lock.choke));

  /// MMA'da alttaki ters çevirmeyi dener: tutarsa üste geçer.
  void _sweep(_F x, _F o) {
    x.cd = 0.9;
    x.stamina = max(0, x.stamina - 0.08);
    final p = 0.17 + (x.over(o) - 1) * 0.2 + (x.guc - o.guc) * 0.02 + (x.stamina - o.stamina) * 0.15;
    if (rng.nextDouble() > (x.rocked ? p * 0.5 : p)) {
      events.add('block');
      return;
    }
    x.ground = 0;
    if (x.rocked) {
      x.rocked = false;
      x.hp = max(x.hp, x.maxHp * 0.16);
    }
    x.points += 2;
    _fall(x, o, 1.6 + x.guc * 0.05);
    events.add('swing');
    _tip(x.side, 'TERS ÇEVİRDİ!', 1.2);
  }

  void _lockOn(_F x, _F o, _Lock k) {
    if (x.stamina < 0.1) return;
    x.stamina -= 0.1;
    x.lockKind = k;
    x.lock = 0.14 + 0.32 * (1 - o.hp / o.maxHp);
    x.lockT = 0;
    x.atk = 0;
    o.block = false;
    events.add('block');
    _tip(x.side, k.label, 1.2);
  }

  void _update(_F x, double dt) {
    final o = f[1 - x.side];
    x.cd = max(0, x.cd - dt);
    x.stun = max(0, x.stun - dt);
    x.evade = max(0, x.evade - dt);
    x.counter = max(0, x.counter - dt);
    x.chainT = max(0, x.chainT - dt);
    x.shots = max(0, x.shots - dt / 9);
    x.blockT += dt;
    if (x.stun > 0 || x.lying) x.grip = 0;
    if (x.grip > 0) x.grip = max(0, x.grip - dt);
    final rest = (0.1 + x.day * 0.012) * (x.block ? 0.5 : 1) * (1 - 0.5 * x.bodyDmg);
    if (x.lock <= 0) x.stamina = min(1, x.stamina + dt * rest);
    if (x.fly > 0) {
      x.fly -= dt;
      if (x.fly <= 0) {
        x.fly = 0;
        _land(o, x);
      }
      return;
    }
    if (x.ground > 0 && o.lock <= 0) {
      x.ground -= dt;
      if (x.ground <= 0) {
        x.ground = 0;
        x.stun = 0.25;
        x.cd = 0;
        if (x.rocked) {
          x.rocked = false;
          x.hp = max(x.hp, x.maxHp * 0.16);
        }
        o.atk = 0;
        // Kalkınca aralarında mesafe açılır
        final d = x.pos - o.pos;
        x.vel = (d.distance > 0.05 ? d / d.distance : -x.fwd) * 3;
      }
    }
    if (x.lock > 0) {
      x.lockT += dt;
      o.ground = max(o.ground, 0.5);
      final k = x.lockKind;
      x.lock += dt * (0.10 + (x.over(o) - 1) * 0.08 + x.guc * 0.012 - o.guc * 0.008 - o.stamina * 0.05 + switch (k) { _Lock.hold => 0.06, _Lock.armbar => 0.03, _Lock.triangle => -0.015, _ => 0.0 });
      // Boğma nefesi, Kimura omzu yıpratır
      if (k == _Lock.choke || k == _Lock.triangle) o.stamina = max(0, o.stamina - dt * 0.04);
      if (k == _Lock.kimura) o.hp = max(1, o.hp - dt * 4);
      x.stamina = max(0, x.stamina - dt * 0.06);
      o.stamina = max(0, o.stamina - dt * 0.05);
      if (x.lock >= 1) {
        x.lock = 1;
        final (how, a, b) = switch (k) {
          _Lock.pin => ('TUŞ', 'TUŞ! KAZANDIN', 'TUŞ OLDUN'),
          _Lock.hold => ('İPPON', 'İPPON! KAZANDIN', 'İPPON OLDU'),
          _ => ('PES', 'PES ETTİRDİN!', 'PES ETTİN'),
        };
        x.points += 5;
        _win(x.side, how, a, b);
        return;
      }
      if (x.lock <= 0 || x.lockT > (k == _Lock.armbar ? 3.3 : 4.2)) {
        x.lock = 0;
        x.stun = 0.35;
        x.cd = 0.6;
        o.ground = 0;
        o.stun = 0;
        o.rocked = false;
        o.vel = (o.pos - x.pos) * 4;
        _tip(o.side, 'KURTULDU');
      }
    }
    if (x.atk > 0) {
      x.atk -= dt;
      final elapsed = x.total - x.atk;
      // Yere almada bacaklara dalış: rakibe doğru hızla atılır.
      if (x.mv.a == _A.shoot && !x.atkHit) {
        final to = o.pos - x.pos;
        if (to.distance > 0.6) x.vel = to / to.distance * (4.2 + x.cev * 0.15);
      }
      if (!x.atkHit && elapsed >= x.windup) {
        x.atkHit = true;
        _resolve(x, o);
      }
      if (x.atk <= 0) {
        x.atk = 0;
        // Omuz/kalça atışında sırtını dönmüştü
        if (x.mv.a == _A.shoulder || x.mv.a == _A.hip) x.face = _arc((o.pos - x.pos).direction);
      }
    }
    // Bekleyen tuş
    if (x.qT > 0) {
      x.qT -= dt;
      if (x.qBtn >= 0 && x.atk <= 0 && x.cd <= 0 && x.stun <= 0 && x.evade <= 0) {
        final b = x.qBtn;
        x.qBtn = -1;
        x.qT = 0;
        _press(x, b, x.qJoy);
      }
    }
  }

  void _miss(_F a, _F b, double cost) {
    a.stamina = max(0, a.stamina - cost * 0.4);
    a.chain = 0;
  }

  void _resolve(_F a, _F b) {
    final m = a.mv, heavy = a.atkKind >= 1;
    final to = b.pos - a.pos, d = to.distance;
    if (b.down || b.fly > 0) return;
    if (!m.onGround && b.ground > 0) return;
    if (d > m.reach + 0.12) return _miss(a, b, m.cost);
    final edge = a.side == 1 ? botEdge : 1.0;
    final at = Offset.lerp(a.pos, b.pos, 0.8)!;
    // Eğilip kaçtı: boşa giden vuruş karşı vuruş fırsatı verir
    if (b.evade > 0.04 && m.a != _A.low && m.a != _A.lowLunge && !(m.a == _A.shoot && b.evadeDir != 0)) {
      a.stun = 0.24;
      b.evade = 0;
      b.cd = 0;
      b.counter = 0.8;
      _tip(b.side, 'KAÇTI!', 0.7);
      return _miss(a, b, m.cost);
    }
    if (m.a == _A.grip) return _gripOn(a, b);
    if (m.isThrow) return _throw(a, b, edge);
    if (m.a == _A.shoot) return _takedown(a, b, at, edge);

    var dmg = (heavy ? 8 + a.guc * 1.1 : 3.5 + a.guc * 0.45) * m.mul * edge * disc.power * a.over(b);
    dmg *= 1.15 - b.day * 0.025;
    dmg *= 0.7 + 0.3 * min(1, (a.stamina + m.cost) / 0.35); // yorgun el hafif iner
    if (a.style.sig == m.a) dmg *= 1.12;
    final counter = a.counter > 0;
    if (counter) dmg *= 1.45;

    if (b.block) {
      final perfect = b.blockT < 0.16 && b.ground <= 0;
      events.add('block');
      sparks.add((at, 0.2, false));
      if (perfect) {
        a.stun = 0.26;
        b.counter = 0.8;
        b.cd = 0;
        _tip(b.side, disc.sword ? 'PARAD!' : 'TAM BLOK!', 0.8);
        return;
      }
      if (disc.sword) return;
      final leg = m.zone == _Zone.leg;
      // Gard kafayı korur, aşağısı biraz açıkta kalır: yukarı/aşağı karıştırmak işe yarar
      final low = m.zone == _Zone.body && !m.isKick;
      dmg *= leg ? 0.6 : (heavy ? (low ? 0.42 : 0.3) : (low ? 0.3 : 0.12));
      if (heavy) b.stun = 0.2;
      b.stamina = max(0, b.stamina - (heavy ? 0.12 : 0.04));
      if (leg) b.legDmg = min(1, b.legDmg + 0.04);
      b.hp = max(1, b.hp - dmg);
      return;
    }

    a.landed++;
    // Hızlı vuruş 1 sayı (kafaya tekme 2), ağır hamle kendi sayısı
    a.points += heavy || m.a == _A.roll ? m.pts : (m.isKick && m.zone == _Zone.head ? 2 : 1);
    b.flash = 0.12;
    b.hurt = heavy ? 0.5 : 0.28;
    b.hurtZone = m.zone;
    b.hurtHard = heavy;
    b.hurtSide = switch (m.a) {
      _A.hook || _A.bodyHook || _A.gnpBody || _A.push || _A.axe => a.lead,
      _ => -a.lead,
    };
    b.grip = 0;
    sparks.add((at, heavy ? 0.35 : 0.22, heavy));
    events.add(heavy ? 'hit_heavy' : 'hit');
    if (a.chain >= 3 && a.side == 0 && !heavy) _tip(0, 'KOMBO', 0.8);
    if (counter) {
      a.counter = 0;
      _tip(a.side, disc.sword ? 'RİPOST!' : 'KONTRA!', 0.9);
    }
    if (heavy || counter) {
      shake = 0.16;
      _stop = 0.05;
    }

    // Eskrim: her dokunuş bir sayı, iki taraf ayrılır; 15'e ulaşan kazanır.
    if (disc.sword) {
      a.points = min(15, a.points);
      b.hp = b.maxHp * (1 - a.points / 15);
      final u = to / max(0.01, d);
      a.vel = -u * 2.2;
      b.vel = u * 2.6;
      b.stun = 0.6;
      a.cd = max(a.cd, 0.7);
      if (a.points >= 15) _win(a.side, '15 SAYI', 'İLK 15 SAYI!', 'RAKİP 15 SAYI YAPTI');
      return;
    }

    final onGround = b.ground > 0;
    if (onGround) {
      if (b.block) dmg *= 0.5;
      if (m.a == _A.roll) b.ground = max(b.ground, 0.7);
    } else {
      b.stun = heavy ? (m.zone == _Zone.head ? 0.45 : 0.36) : (m.zone == _Zone.head ? 0.17 : 0.13);
      b.vel = to / max(0.01, d) * (m.a == _A.push ? 4.0 : (heavy ? 2.6 : 1.1)) * a.over(b);
    }
    switch (m.zone) {
      case _Zone.head:
        b.headDmg = min(1, b.headDmg + dmg / b.maxHp * 1.1);
      case _Zone.body:
        b.bodyDmg = min(1, b.bodyDmg + dmg / b.maxHp * 1.6);
        b.stamina = max(0, b.stamina - (heavy ? 0.13 : 0.04));
      case _Zone.leg:
        b.legDmg = min(1, b.legDmg + dmg / b.maxHp * 2.2);
    }
    b.hp -= dmg;
    // Yıpranmış çeneye tam oturan sert vuruş canı bitmeden de düşürür
    final flash = heavy && m.zone == _Zone.head && !disc.grapple && b.headDmg > 0.3 && rng.nextDouble() < (b.headDmg - 0.25) * 0.16;
    // Karaciğer: yıpranmış gövdeye oturan kroşe nefesi keser, iki büklüm eder
    if (m.a == _A.bodyHook && b.hp > 0 && b.bodyDmg > 0.3 && rng.nextDouble() < (b.bodyDmg - 0.2) * (heavy ? 0.4 : 0.2)) {
      b.stun = 0.8;
      b.hurt = 0.5;
      b.hurtHard = true;
      b.stamina = max(0, b.stamina - 0.25);
      _tip(a.side, 'KARACİĞER!', 1.3);
      if (b.bodyDmg > 0.7 && b.hp < b.maxHp * 0.4) return _drop(a, b);
    }
    if (b.hp <= 0 || flash) _drop(a, b);
  }

  /// Rakip düştü: boks ve taekwondoda sayım, MMA'da yerde devam.
  void _drop(_F a, _F b) {
    b.hp = max(0, b.hp);
    if (disc.grapple) {
      b.hp = max(1, b.hp); // güreş ve judoda can bitince yalnız gücü tükenir
      b.stamina = min(b.stamina, 0.1);
      return;
    }
    if (disc == Discipline.mma) {
      if (b.rocked && b.hp <= 0) {
        a.points += 5;
        b.ground = 9;
        return _win(a.side, 'TEKNİK NAKAVT', 'TEKNİK NAKAVT!', 'TEKNİK NAKAVT OLDUN');
      }
      b.knockdowns++;
      a.points += 3;
      if (b.knockdowns > 2) {
        b.down = true;
        b.downT = 0;
        return _win(a.side, 'NAKAVT', 'NAKAVT!', 'NAKAVT OLDUN');
      }
      b.rocked = true;
      b.hp = max(b.hp, b.maxHp * 0.13);
      _fall(a, b, 2.6);
      events.add(b.side == 1 ? 'knockdown' : 'knocked');
      _say(b.side == 1 ? 'YERDE! BİTİR!' : 'YERDESİN! KALK!', 1.0);
      return;
    }
    b.down = true;
    b.downT = 0;
    b.stun = 0;
    b.atk = 0;
    b.block = false;
    b.knockdowns++;
    a.points += 5;
    _lastCount = 0;
    events.add(b.side == 1 ? 'knockdown' : 'knocked');
    _say('YERDE!', 0.9);
  }

  /// Sırt üstü düşüş (dalış, çelme, sert darbe).
  void _fall(_F a, _F b, double groundT, {bool over = false}) {
    b.calm();
    b.flyOver = over;
    b.fly = b.flyMax = over ? 0.58 : 0.36;
    b.flyFrom = b.pos;
    final u = (b.pos - a.pos) / max(0.01, (b.pos - a.pos).distance);
    b.face = (-u).direction;
    b.flyTo = _inside(over ? a.pos - u * 0.75 : b.pos + u * 0.25);
    b.ground = groundT;
  }

  /// Atılan yere çarptı.
  void _land(_F a, _F b) {
    shake = max(shake, b.flyOver ? 0.26 : 0.16);
    sparks.add((b.pos, 0.3, true));
    events.add('slam');
  }

  void _gripOn(_F a, _F b) {
    if (b.block && rng.nextDouble() < 0.5 + b.cev * 0.02) {
      events.add('block');
      _tip(b.side, 'KAVRATMADI', 0.8);
      a.stun = 0.15;
      return;
    }
    // İkisi birden kavrarsa güçlü olan üstünlük kurar
    if (b.grip > 0) return;
    a.grip = 1.7 + a.guc * 0.05;
    a.cd = 0.12;
    b.atk = 0;
    b.stun = 0;
    b.block = false;
    events.add('block');
    if (a.side == 0) _tip(0, 'KAVRADIN: FIRLAT!', 1.1);
    if (a.side == 1) _tip(0, 'KAVRANDIN: KURTUL!', 1.1);
  }

  void _throw(_F a, _F b, double edge) {
    final m = a.mv, held = a.grip > 0;
    var p = (held ? 0.62 : 0.3) + (a.guc - b.guc) * 0.03 + (a.over(b) - 1) * 0.4 + (a.stamina - b.stamina) * 0.15 + (a.counter > 0 ? 0.2 : 0);
    if (b.block) p -= 0.28;
    if (a.style.sig == m.a) p += 0.07;
    a.grip = 0;
    if (rng.nextDouble() > p) {
      a.stun = held ? 0.3 : 0.4;
      final u = (b.pos - a.pos) / max(0.01, (b.pos - a.pos).distance);
      b.vel = u * 1.6;
      events.add('block');
      _tip(b.side, b.side == 0 ? 'SAVUNDUN!' : 'SAVUNDU', 0.8);
      return _miss(a, b, m.cost);
    }
    final counter = a.counter > 0;
    a.counter = 0;
    a.landed++;
    a.points += m.pts;
    b.hurt = 0.4;
    b.hurtZone = _Zone.body;
    b.hurtHard = true;
    b.hp = max(1, b.hp - (8 + a.guc * 1.1) * m.mul * edge * 0.9 * a.over(b));
    b.bodyDmg = min(1, b.bodyDmg + 0.1);
    final worn = 1 - b.hp / b.maxHp;
    _fall(a, b, 1.7 + a.guc * 0.05, over: m.over);
    events.add('swing');
    _tip(a.side, m.label, 1.2);
    if (disc == Discipline.judo && m.over) {
      // Temiz atış İPPON'dur; iyisi WAZA-ARİ (ikincisi İPPON eder), zayıfı YUKO.
      final q = rng.nextDouble(), ippon = 0.03 + worn * 0.22 + (counter ? 0.12 : 0);
      if (q > 0.62) return _say('YUKO', 1.0);
      a.waza++;
      if (a.waza >= 2 || q < ippon) {
        a.points += 5;
        return _win(a.side, 'İPPON', 'İPPON! KAZANDIN', 'İPPON OLDU');
      }
      _say('WAZA-ARİ', 1.0);
    } else {
      _say(a.side == 0 ? 'FIRLATTIN!' : 'FIRLATILDIN', 0.9);
    }
    if (disc == Discipline.wrestling && a.points - b.points >= 15) {
      _win(a.side, 'TEKNİK ÜSTÜNLÜK', 'TEKNİK ÜSTÜNLÜK!', 'TEKNİK ÜSTÜNLÜKLE KAYBETTİN');
    }
  }

  /// Yere alma: rakip BLOK'taysa sprawl ile savunabilir (dalan yorulur).
  /// Üst üste dalan okunur: her deneme bir sonrakini zorlaştırır.
  void _takedown(_F a, _F b, Offset at, double edge) {
    // Ağır rakibi yere almak zordur.
    final read = (0.06 + 0.26 * a.shots + (b.over(a) - 1) * 0.5).clamp(0.02, 0.9);
    a.shots = min(3, a.shots + 1);
    if (rng.nextDouble() < read + (b.block ? 0.45 + b.cev * 0.03 : 0)) {
      a.stamina = max(0, a.stamina - 0.08);
      a.stun = 0.7;
      a.vel = Offset.zero;
      events.add('block');
      sparks.add((at, 0.2, false));
      _tip(b.side, b.side == 0 ? 'SAVUNDUN!' : 'SAVUNDU', 0.9);
      return;
    }
    b.hp = max(1, b.hp - (6 + a.guc * 0.6) * edge * a.over(b));
    b.stamina = max(0, b.stamina - 0.15);
    a.points += 2;
    a.landed++;
    _fall(a, b, 1.8 + a.guc * 0.06);
    events.add('swing');
    _say(a.side == 0 ? 'YERE ALDIN!' : 'YERE ALINDIN', 0.9);
  }

  // ------------------------------------------------------------- bot
  double _think = 0, _strafe = 1, _mash = 0;
  bool _sawThreat = false, _botKey = false;

  void _bot(double dt) {
    final b = foe, m = me, plan = b.style.plan;
    final d = m.pos - b.pos;
    final dist = d.distance;
    final dir = dist > 0 ? d / dist : const Offset(0, 1);
    _think -= dt;
    if (_think <= 0) {
      _think = 0.5 + rng.nextDouble() * 0.8;
      if (rng.nextDouble() < 0.35) _strafe = -_strafe;
    }
    // Yerde, kavranmış ya da bitirişte: tuşa arka arkaya basar
    if (b.ground > 0 || b.lock > 0 || m.lock > 0 || m.grip > 0) {
      _guard(b, m.lock <= 0 && b.ground > 0 && rng.nextDouble() < 0.5, Offset.zero);
      _mash -= dt * (3.2 + b.guc * 0.22) * botEdge;
      if (_mash <= 0) {
        _mash += 1;
        _press(b, m.grip > 0 && rng.nextDouble() < 0.12 ? 1 : (b.ground > 0 && m.lock <= 0 && disc.takedown && rng.nextDouble() < 0.06 ? 2 : 0), Offset.zero);
      }
      _move(b, Offset.zero, dt);
      return;
    }
    // Ekranın yukarısı/aşağısı yönünde nişan (oyuncunun joystick'iyle aynı kural)
    Offset aim(double high, double low) {
      final r = rng.nextDouble();
      final up = Offset(dir.dy, -dir.dx);
      return r < high ? up : (r < high + low ? -up : Offset.zero);
    }

    // Savunma: oyuncu saldırıya kalkınca blok ya da kaçış
    final threat = m.atk > 0 && !m.atkHit && dist < m.mv.reach + 0.4;
    // Her saldırıya bir kez karar verir (refleks: çeviklik)
    if (threat && !_sawThreat) {
      _sawThreat = true;
      final mood = botEdge > 1 ? 1.25 : (botEdge < 1 ? 0.7 : 1.0);
      final p = (0.12 + b.cev * 0.025) * plan.guard * mood, e = (0.03 + b.cev * 0.011) * plan.evade * mood;
      final r = rng.nextDouble();
      if (b.atk <= 0 && r < e) {
        _botKey = false;
        _guard(b, false, Offset.zero);
        _guard(b, true, rng.nextBool() ? -dir : Offset(-dir.dy, dir.dx) * _strafe);
        _guard(b, false, Offset.zero);
      } else if (b.atk <= 0 && r < e + p) {
        _botKey = true;
      }
    } else if (!threat) {
      _sawThreat = false;
      if (_botKey && rng.nextDouble() < dt * 6) _botKey = false;
    }
    if (b.stun > 0 || b.down) _botKey = false;
    _guard(b, _botKey, Offset.zero);
    if (b.stun > 0 || b.down) {
      _move(b, Offset.zero, dt);
      return;
    }
    final tired = b.stamina < 0.25;
    final ideal = tired ? 2.4 : plan.range;
    var joy = Offset.zero;
    if (dist > ideal + 0.2) {
      joy = dir;
    } else if (dist < ideal - 0.3) {
      joy = -dir;
    }
    joy += Offset(-dir.dy, dir.dx) * _strafe * 0.55 * plan.circle;
    // Köşeye sıkışmasın: merkeze çekil
    const c = Offset(_ring / 2, _ring / 2);
    if ((b.pos - c).distance > _ring * 0.36) joy += (c - b.pos) / _ring;
    _move(b, joy, dt);
    if (b.cd > 0 || b.atk > 0 || b.evade > 0) return;
    // Yerdeki oyuncunun üstünde: vur ya da bitirişe git
    if (m.ground > 0) {
      if (m.fly > 0 || rng.nextDouble() > dt * 4 * botEdge) return;
      final finish = disc.grapple ? 0.4 : 0.16 + 0.1 * plan.shoot;
      final k = rng.nextDouble() < finish ? (disc == Discipline.mma ? 2 : 1) : (disc == Discipline.judo ? 1 : (rng.nextDouble() < 0.35 && disc == Discipline.mma ? 1 : 0));
      _press(b, k, k == 2 && rng.nextDouble() < 0.3 ? b.fwd : aim(k == 2 ? 0.3 : 0, 0.35));
      return;
    }
    // Kavramışken kısa süre sonra atar
    if (b.grip > 0) {
      if (rng.nextDouble() < dt * 3.4 * disc.pace * botEdge) _press(b, 1, aim(plan.high, plan.low));
      return;
    }
    // Karşı vuruş fırsatı
    if (b.counter > 0 && dist < 1.3 && rng.nextDouble() < dt * 9) return _press(b, rng.nextDouble() < 0.4 ? 1 : 0, aim(0.4, 0.2));
    // Yere alma denemesi (MMA/güreş): orta mesafeden dalar
    if (disc.takedown && !b.block && dist > 0.9 && dist < 1.7 && b.stamina > 0.3) {
      if (rng.nextDouble() < plan.shoot * botEdge * dt * (disc.grapple ? 0.3 : 0.26)) return _press(b, 2, Offset.zero);
    }
    final reach = switch (disc) { Discipline.fencing => 2.0, Discipline.taekwondo => 1.45, Discipline.mma => plan.range > 1.25 ? 1.42 : 1.25, _ => 1.2 };
    if (!b.block && dist < reach) {
      final aggro = (0.9 + b.guc * 0.06) * botEdge * plan.aggro * (tired ? 0.4 : 1);
      // Seri: tutturduğu vuruşun arkasını getirir
      final flow = b.chain > 0 && b.chain < 3 && b.chainT > 0 ? 3.2 : 1.0;
      if (rng.nextDouble() < aggro * flow * disc.pace * dt * 1.7) _press(b, rng.nextDouble() < plan.heavy ? 1 : 0, aim(plan.high, plan.low));
    }
  }

  void _finish() {
    _done = true;
    for (final x in f) {
      x.vel = Offset.zero;
    }
    events.add('end');
  }

  /// Sonuç: nakavtta kazanana +10; puanlar eşitse canı fazla olan +1.
  (int, int) result() {
    var a = me.points, b = foe.points;
    if (koWinner == 0) a += 10;
    if (koWinner == 1) b += 10;
    if (koWinner == 0 && a <= b) a = b + 1;
    if (koWinner == 1 && b <= a) b = a + 1;
    if (a == b) {
      if (me.hp / me.maxHp >= foe.hp / foe.maxHp) {
        a++;
      } else {
        b++;
      }
    }
    return (a, b);
  }

  /// Ekran görüntüsü testleri için sabit sahne: 'gnp', 'govde', 'alt' ya da kilit adı.
  void _pose(String k) {
    if (_done) return;
    intro = banner = 0;
    clock = 20;
    final under = k == 'alt', top = under ? foe : me, low = under ? me : foe;
    low
      ..ground = 2
      ..hp = low.maxHp * 0.6;
    top.stamina = 1;
    if (_Lock.values.any((l) => l.name == k)) {
      top
        ..lockKind = _Lock.values.byName(k)
        ..lock = 0.5
        ..lockT = 0;
    } else if (top.atk <= 0) {
      top.cd = 0;
      _start(top, _Move.all[k == 'govde' ? _A.gnpBody : _A.gnp]!, 0);
    }
  }

  // ------------------------------------------------------------- çevrimiçi
  int _seq = 0, _seen = 0;
  final _sent = <List<Object>>[];

  /// Host: bu karede olanları misafire de gönderilecekler listesine yazar.
  void share() {
    for (final e in events) {
      if (e == 'count') continue;
      _sent.add([++_seq, e]);
    }
    while (_sent.length > 10) {
      _sent.removeAt(0);
    }
  }

  static double _r(double v) => (v * 1000).roundToDouble() / 1000;

  /// Host → misafir: maçın durumu (hostun bakışıyla). İlk 19 alan eski
  /// sürümle aynıdır; yenileri sona eklenir.
  Map<String, dynamic> snapshot() => {
    'f': [
      for (final x in f)
        [
          for (final v in [x.pos.dx, x.pos.dy, x.vel.dx, x.vel.dy, x.hp, x.stamina, x.atk]) _r(v),
          x.atkKind, x.atkHit ? 1 : 0, _r(x.cd), _r(x.stun), _r(x.flash), x.block ? 1 : 0, x.down ? 1 : 0, x.knockdowns, x.points, x.landed, _r(x.downT), _r(x.ground), //
          x.mv.a.index, _r(x.evade), x.evadeDir, _r(x.hurt), x.hurtZone.index, x.hurtSide, x.hurtHard ? 1 : 0, _r(x.headDmg), _r(x.legDmg), _r(x.bodyDmg), //
          _r(x.grip), _r(x.fly), _r(x.flyMax), x.flyOver ? 1 : 0, _r(x.lock), x.lockKind.index, x.rocked ? 1 : 0, x.thrown, _r(x.face), x.chain, //
        ],
    ],
    'g': [round, _r(time), _r(clock), _r(pause), _r(intro), _r(banner), _r(shake), _done ? 1 : 0, ko ? 1 : 0, koWinner ?? -1],
    'bt': bannerText,
    'sp': [for (final (o, t, h) in sparks) [_r(o.dx), _r(o.dy), _r(t), h ? 1 : 0]],
    'kh': koHow,
    'c': cards,
    'tp': [for (final (s, t, l) in tips) [s, t, _r(l)]],
    'ev': List.of(_sent),
  };

  double _net = 0;

  /// Misafir: iki durum arasında dövüşçüleri yerelde sürdürür; hareketler
  /// saniyede 20 mesaja takılmadan akar.
  void glide(double dt) {
    _net += dt;
    if (_done || _net > 0.25) return;
    time += dt;
    for (final x in f) {
      x.hurt = max(0, x.hurt - dt);
      if (intro > 0) continue;
      if (x.down) x.downT += dt;
      if (pause > 0 && !resting) continue;
      if (x.atk > 0) x.atk = max(0.001, x.atk - dt);
      if (x.evade > 0) x.evade = max(0.001, x.evade - dt);
      if (x.fly > 0) x.fly = max(0.001, x.fly - dt);
      if (!x.lying) x.pos += x.vel * dt;
    }
  }

  static const _pairs = {
    'NAKAVT!': 'NAKAVT OLDUN',
    'TEKNİK NAKAVT!': 'TEKNİK NAKAVT OLDUN',
    'TUŞ! KAZANDIN': 'TUŞ OLDUN',
    'İPPON! KAZANDIN': 'İPPON OLDU',
    'PES ETTİRDİN!': 'PES ETTİN',
    'İLK 15 SAYI!': 'RAKİP 15 SAYI YAPTI',
    'YERDE! BİTİR!': 'YERDESİN! KALK!',
    'YERE ALDIN!': 'YERE ALINDIN',
    'FIRLATTIN!': 'FIRLATILDIN',
    'SAVUNDUN!': 'SAVUNDU',
    'KAVRADIN: FIRLAT!': 'KAVRANDIN: KURTUL!',
    'TEKNİK ÜSTÜNLÜK!': 'TEKNİK ÜSTÜNLÜKLE KAYBETTİN',
  };
  static final _swap = {for (final e in _pairs.entries) ...{e.key: e.value, e.value: e.key}};
  static const _swapEvent = {'knockdown': 'knocked', 'knocked': 'knockdown', 'ko': 'concede', 'concede': 'ko'};

  /// Hostun durumunu uygular. [flip]: misafir ringi 180° çevirir (hep altta);
  /// tekrar görüntüsü çevirmeden yükler.
  void apply(Map<String, dynamic> m, {bool flip = true}) {
    _net = 0;
    Offset at(num x, num y) => flip ? Offset(_ring - x.toDouble(), _ring - y.toDouble()) : Offset(x.toDouble(), y.toDouble());
    final fs = m['f'] as List;
    final landed = [f[0].landed, f[1].landed];
    final g = (m['g'] as List).cast<num>();
    final wasRound = round, wasIntro = intro, wasDone = _done;
    for (var i = 0; i < 2; i++) {
      final x = f[i], v = (fs[flip ? 1 - i : i] as List).cast<num>();
      x.pos = at(v[0], v[1]);
      x.vel = Offset(v[2].toDouble(), v[3].toDouble()) * (flip ? -1.0 : 1.0);
      x.hp = v[4].toDouble();
      x.stamina = v[5].toDouble();
      x.atkKind = v[7].toInt();
      x.atkHit = v[8] == 1;
      x.cd = v[9].toDouble();
      x.stun = v[10].toDouble();
      x.flash = v[11].toDouble();
      x.block = v[12] == 1;
      x.down = v[13] == 1;
      x.knockdowns = v[14].toInt();
      x.points = v[15].toInt();
      x.landed = v[16].toInt();
      x.downT = v[17].toDouble();
      x.ground = v.length > 18 ? v[18].toDouble() : 0;
      if (v.length > 38) {
        x.mv = _Move.all[_A.values[v[19].toInt().clamp(0, _A.values.length - 1)]]!;
        x.evade = v[20].toDouble();
        x.evadeDir = v[21].toInt();
        x.hurt = v[22].toDouble();
        x.hurtZone = _Zone.values[v[23].toInt().clamp(0, 2)];
        x.hurtSide = v[24].toInt();
        x.hurtHard = v[25] == 1;
        x.headDmg = v[26].toDouble();
        x.legDmg = v[27].toDouble();
        x.bodyDmg = v[28].toDouble();
        x.grip = v[29].toDouble();
        x.fly = v[30].toDouble();
        x.flyMax = max(0.01, v[31].toDouble());
        x.flyOver = v[32] == 1;
        x.lock = v[33].toDouble();
        x.lockKind = _Lock.values[v[34].toInt().clamp(0, _Lock.values.length - 1)];
        x.rocked = v[35] == 1;
        x.thrown = v[36].toInt();
        x.face = v[37].toDouble() + (flip ? pi : 0);
        x.chain = v[38].toInt();
      } else {
        // Eski sürümlü host: hamleyi tuştan çıkar
        if (v[6] > x.atk) x.mv = x.atkKind == 2 ? _Move.all[_A.shoot]! : _Move.pick(disc, x.atkKind, 0, false, 1.1, x.landed);
        if (x.flash > 0) x.hurt = max(x.hurt, 0.25);
      }
      x.atk = v[6].toDouble();
    }
    if ((fs[0] as List).length <= 38) {
      for (final x in f) {
        if (!x.lying) x.face = (f[1 - x.side].pos - x.pos).direction;
      }
    }
    round = g[0].toInt();
    time = g[1].toDouble();
    clock = g[2].toDouble();
    pause = g[3].toDouble();
    intro = g[4].toDouble();
    banner = g[5].toDouble();
    shake = g[6].toDouble();
    _done = g[7] == 1;
    ko = g[8] == 1;
    koWinner = g[9] < 0 ? null : (flip ? 1 - g[9].toInt() : g[9].toInt());
    final bt = m['bt'] as String?;
    bannerText = flip ? _swap[bt] ?? bt : bt;
    koHow = m['kh'] as String? ?? (disc.grapple ? 'TUŞ' : 'NAKAVT');
    cards
      ..clear()
      ..addAll([
        for (final c in (m['c'] as List? ?? const []))
          flip ? [((c as List)[1] as num).toInt(), (c[0] as num).toInt()] : [((c as List)[0] as num).toInt(), (c[1] as num).toInt()],
      ]);
    tips
      ..clear()
      ..addAll([
        for (final t in (m['tp'] as List? ?? const []))
          (flip && !(t as List)[1].toString().startsWith('KAVRA') ? 1 - (t[0] as num).toInt() : ((t as List)[0] as num).toInt(), flip ? _swap[t[1]] ?? t[1] as String : t[1] as String, (t[2] as num).toDouble()),
      ]);
    sparks
      ..clear()
      ..addAll([
        for (final s in (m['sp'] as List))
          (at((s as List)[0] as num, s[1] as num), (s[2] as num).toDouble(), s[3] == 1),
      ]);
    if (!flip) return;
    final ev = m['ev'] as List?;
    if (ev != null) {
      for (final e in ev) {
        final n = ((e as List)[0] as num).toInt();
        if (n <= _seen) continue;
        _seen = n;
        events.add(_swapEvent[e[1]] ?? e[1] as String);
      }
      return;
    }
    for (var i = 0; i < 2; i++) {
      if (f[i].landed > landed[i]) events.add(f[i].atkKind == 1 ? 'hit_heavy' : 'hit');
    }
    if (round != wasRound || (wasIntro > 0 && intro <= 0)) events.add('bell');
    if (_done && !wasDone) events.add('end');
  }
}
