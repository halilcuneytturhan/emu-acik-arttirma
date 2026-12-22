import 'dart:async';
import 'dart:math';
import 'game_ticker.dart';

import 'package:flutter/material.dart';
import '../l10n/lang.dart';

import 'tournament_screen.dart' show trUpper;

import '../widgets/game_tutorial.dart' show PixelCard, PixelButton, PixelPanelPainter, PixelCloseButton;

import '../widgets/pixel_text.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../app/fonts.dart';
import '../core/models.dart';
import '../online/match_link.dart';
import '../online/online_verdict.dart';
import '../widgets/game_joystick.dart';
import '../widgets/game_orb.dart';
import '../widgets/sprites.dart';
import 'football_match.dart' show MatchTeam, shortName;
import 'landscape.dart';
import 'combat_pick.dart';
import 'match_audio.dart';
import 'player_look.dart';
import 'tennis_match.dart' show bestOf;
import 'venue3d.dart';
import 'view3d.dart';
import 'venue.dart';
import 'match_pause.dart';

/// Dövüş maçı: futbol gibi tam stat, ortada ring (boks), kafes (MMA), minder
/// (güreş) ya da tatami (judo, taekwondo). Takımların en güçlü dövüşçüleri
/// 3 raunt karşılaşır; nakavt maçı bitirir, yoksa isabet puanı kazanır.
Future<(int, int)?> showCombatMatch(
  BuildContext context, {
  required Category category,
  required MatchTeam me,
  required MatchTeam rival,
  String? tournament,
  MatchLink? link,
}) => Navigator.of(context).push<(int, int)?>(
  MaterialPageRoute(
    // Çevrimiçide seçim ekranı atlanır: iki taraf en güçlü dövüşçüsüyle çıkar.
    builder: (_) => link == null && me.items.whereType<Item>().length > 1 && rival.items.any((i) => i != null)
        ? CombatPickScreen(me: me, rival: rival, tournament: tournament)
        : PausableMatch(link: link, child: CombatMatchScreen(me: me, rival: rival, tournament: tournament, link: link)),
  ),
);

const _branchCats = {'boxing_stars', 'mma_stars', 'wrestling_stars', 'judo_stars', 'taekwondo_stars'};

/// Dövüş kategorileri: karışık "Dövüş Sporları" + branş başına ayrı kategoriler.
bool isCombatCategory(Category c) => c.id == 'combat_stars' || _branchCats.contains(c.id);

/// Karışık kategoride (boks, MMA, güreş… bir arada) maç öncesi dövüşçü seçilir,
/// futbol takımları gibi; branş kategorilerinde en güçlü dövüşçü çıkar.
bool combatNeedsPick(Category c) => c.id == 'combat_stars';

/// Branş: ringin/minderin tipi, tuş adları, kıyafet.
enum Discipline {
  boxing('BOKS', 'YUMRUK', 'KROŞE'),
  mma('MMA', 'YUMRUK', 'TEKME'),
  wrestling('GÜREŞ', 'KAVRA', 'FIRLAT'),
  judo('JUDO', 'KAVRA', 'FIRLAT'),
  taekwondo('TAEKWONDO', 'TEKME', 'DÖNER'),
  fencing('ESKRİM', 'HAMLE', 'ATAK');

  const Discipline(this.title, this.light, this.heavy);
  final String title, light, heavy;

  static Discipline of(Item? it) {
    final r = '${it?.role ?? ''} ${it?.name ?? ''}'.toLowerCase();
    // Tam kelime: "Muhammad" gibi adlardaki "mma" MMA sayılmasın.
    if (RegExp(r'(^|[^a-zçğıöşü])mma([^a-zçğıöşü]|$)').hasMatch(r)) return mma;
    if (r.contains('güreş') || r.contains('gures')) return wrestling;
    if (r.contains('judo')) return judo;
    if (r.contains('taekwondo')) return taekwondo;
    if (r.contains('eskrim')) return fencing;
    return boxing;
  }

  bool get grapple => this == wrestling || this == judo;

  /// Yere alma (bacaklara dalış): MMA ve güreşte üçüncü hamle.
  bool get takedown => this == mma || this == wrestling;
  bool get kicksHeavy => this == mma || this == taekwondo;
  bool get kicksLight => this == taekwondo;
  bool get gloves => this == boxing || this == mma;
  bool get sword => this == fencing;
  bool get whiteSuit => this == judo || this == taekwondo || this == fencing;
}

const _ring = 7.0; // ring içi (metre)
const _rounds = 3;
const _roundSec = 25.0;
const _breakSec = 2.6;

class _F {
  _F(this.side, this.item)
    : guc = _score(item, 0),
      cev = _score(item, 1),
      day = _score(item, 2),
      disc = Discipline.of(item) {
    hp = maxHp;
  }
  final int side; // 0 ben (altta başlar), 1 rakip
  final Item? item;
  final double guc, cev, day;
  final Discipline disc;

  /// Siklete göre boy: güçlü/ağır dövüşçüler tam boy kalır, çevik/hafif
  /// sikletler biraz (en çok %8) küçük çizilir.
  double get bodyScale => 1 - 0.08 * ((cev - guc) / 3).clamp(0.0, 1.0);
  Offset pos = Offset.zero, vel = Offset.zero;
  double hp = 100, stamina = 1;
  double atk = 0; // saldırı animasyonu kalan süre
  int atkKind = 0; // 0 hafif, 1 ağır, 2 yere alma
  double ground = 0; // yere alındı: yerde kalan süre (üstteki rakip serbest vurur)
  bool atkHit = false; // bu saldırı darbe anını geçti mi
  double cd = 0, stun = 0, flash = 0;
  bool block = false;
  bool down = false;
  int knockdowns = 0, points = 0, landed = 0;
  double downT = 0;

  static double _score(Item? it, int i) {
    if (it == null) return 5;
    final v = it.scores.values.toList();
    return (i < v.length ? v[i] : 5).toDouble();
  }

  double get maxHp => 160 + day * 8;
  double get speed => 2.0 + cev * 0.12;
  double get reach => disc.sword ? 1.9 : (atkKind == 2 ? 1.55 : (atkKind == 1 && disc.kicksHeavy ? 1.45 : 1.2));
  double windup(int k) => (k == 0 ? 0.16 : (k == 1 ? 0.34 : 0.3)) - cev * 0.006;
  double total(int k) => windup(k) + (k == 0 ? 0.14 : (k == 1 ? 0.22 : 0.32));
  String get name => item?.name ?? '';
}

class _CSim {
  /// 3 boyutlu görünümün kamerası.
  final rig = CamRig();
  _CSim(MatchTeam a, MatchTeam b, {int seed = 7, Discipline? discipline}) : rng = Random(seed) {
    f = [_F(0, bestOf(a)), _F(1, bestOf(b))];
    disc = discipline ?? f[0].disc;
    _reset();
  }

  final Random rng;
  late final List<_F> f;
  late final Discipline disc;
  int round = 1;
  double time = 0, clock = _roundSec, pause = 0, intro = 2.6, banner = 0, shake = 0;
  String? bannerText;
  bool _done = false, ko = false;
  int? koWinner;
  final events = <String>[];
  Offset? refPos;

  /// Yalnız çizim: üst üste binen dövüşçüleri ekranda iki yana açan pay.
  double spread = 0, spreadSide = 1;
  final sparks = <(Offset, double, bool)>[]; // yer, kalan süre, ağır mı

  bool get over => _done;
  _F get me => f[0];
  _F get foe => f[1];

  /// Botun bu maçtaki tarzı: her maçta farklı (hep aynı dövüşmesin).
  late final _BotPlan plan = _BotPlan.all[rng.nextInt(_BotPlan.all.length)];

  /// Çevrimiçi host: rakip dövüşçüyü misafir yönetir (bot değil).
  bool remote = false;
  Offset rJoy = Offset.zero;
  bool rLight = false, rHeavy = false, rBlock = false, rTake = false;

  /// Rakip çok gerideyse toparlanır, çok öndeyse biraz geri çekilir (maç kopmasın).
  double get botEdge {
    if (remote) return 1;
    final d = me.points - foe.points;
    return d >= 8 ? 1.35 : (d <= -10 ? 0.8 : 1.0);
  }

  void _say(String s, [double t = 1.4]) {
    bannerText = s;
    banner = t;
  }

  void _reset() {
    if (disc.sword) {
      // Eskrim: pistin iki ucunda, karşılıklı
      me.pos = const Offset(_ring / 2, _ring * 0.7);
      foe.pos = const Offset(_ring / 2, _ring * 0.3);
    } else {
      me.pos = const Offset(_ring / 2, _ring * 0.72);
      foe.pos = const Offset(_ring / 2, _ring * 0.28);
    }
    for (final x in f) {
      x.vel = Offset.zero;
      x.atk = 0;
      x.stun = 0;
      x.block = false;
    }
  }

  void step(double dt, Offset joy, {bool light = false, bool heavy = false, bool block = false, bool take = false}) {
    time += dt;
    for (final x in f) {
      x.flash = max(0, x.flash - dt);
    }
    banner = max(0, banner - dt);
    shake = max(0, shake - dt);
    for (var i = sparks.length - 1; i >= 0; i--) {
      final s = sparks[i];
      sparks[i] = (s.$1, s.$2 - dt, s.$3);
      if (sparks[i].$2 <= 0) sparks.removeAt(i);
    }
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
      pause -= dt;
      for (final x in f) {
        x.stamina = min(1, x.stamina + dt * 0.35);
        x.hp = min(x.maxHp, x.hp + dt * (1.5 + x.day * 0.25));
      }
      if (pause <= 0) {
        if (ko || round >= _rounds) {
          _finish();
        } else {
          round++;
          clock = _roundSec;
          _reset();
          events.add('bell');
          _say('RAUNT $round');
        }
      }
      return;
    }
    // Yere düşen: hakem sayar
    for (final x in f) {
      if (!x.down) continue;
      x.downT += dt;
      final count = (x.downT / 0.45).floor() + 1;
      if (count != _lastCount) {
        _lastCount = count;
        if (count <= 10) _say('$count', 0.42);
        events.add('count');
      }
      final getUp = x.knockdowns < 2 ? 4 + (10 - x.day).clamp(0, 4).toInt() : 99;
      if (count >= getUp) {
        x.down = false;
        x.hp = x.maxHp * (0.25 + x.day * 0.015);
        x.stun = 0.6;
        _lastCount = 0;
        _say('DEVAM!');
      } else if (count > 10) {
        ko = true;
        koWinner = 1 - x.side;
        _say(x.side == 0 ? 'NAKAVT OLDUN' : 'NAKAVT!', 2.4);
        events.add(x.side == 0 ? 'concede' : 'ko');
        pause = 2.4;
        return;
      }
      return;
    }

    clock -= dt;
    if (clock <= 0) {
      clock = 0;
      events.add('bell');
      pause = round >= _rounds ? 2.0 : _breakSec;
      _say(round >= _rounds ? L('MAÇ BİTTİ') : 'RAUNT SONU');
      return;
    }

    // İnsan
    me.block = block && me.stun <= 0 && me.atk <= 0;
    _move(me, joy, dt);
    if (light) _attack(me, 0);
    if (heavy) _attack(me, 1);
    if (take && disc.takedown) _attack(me, 2);
    if (remote) {
      foe.block = rBlock && foe.stun <= 0 && foe.atk <= 0;
      _move(foe, rJoy, dt);
      if (rLight) _attack(foe, 0);
      if (rHeavy) _attack(foe, 1);
      if (rTake && disc.takedown) _attack(foe, 2);
      rLight = rHeavy = rTake = false;
    } else {
      _bot(dt);
    }
    for (final x in f) {
      _update(x, dt);
    }
    // Yere alınan rakibin üstünde kal (yerde vuruş / tuş denemesi)
    for (final x in f) {
      if (x.ground <= 0) continue;
      final top = f[1 - x.side];
      final want = x.pos + Offset(0, x.side == 0 ? -0.55 : 0.55);
      top.pos = Offset.lerp(top.pos, want, min(1, dt * 8))!;
    }
    // Ayrılma
    final d = foe.pos - me.pos;
    final dist = d.distance;
    if (dist < 0.75 && dist > 0 && me.ground <= 0 && foe.ground <= 0) {
      final push = d / dist * (0.75 - dist) / 2;
      me.pos -= push;
      foe.pos += push;
    }
    for (final x in f) {
      // Eskrimde dövüş dar pistte, ileri-geri olur.
      x.pos = disc.sword
          ? Offset(x.pos.dx.clamp(_ring / 2 - 0.45, _ring / 2 + 0.45), x.pos.dy.clamp(0.4, _ring - 0.4))
          : Offset(x.pos.dx.clamp(0.4, _ring - 0.4), x.pos.dy.clamp(0.4, _ring - 0.4));
    }
  }

  int _lastCount = 0;

  /// Host → misafir: maçın durumu (hostun bakışıyla).
  Map<String, dynamic> snapshot() => {
    'f': [
      for (final x in f)
        [x.pos.dx, x.pos.dy, x.vel.dx, x.vel.dy, x.hp, x.stamina, x.atk, x.atkKind, x.atkHit ? 1 : 0, x.cd, x.stun, x.flash, x.block ? 1 : 0, x.down ? 1 : 0, x.knockdowns, x.points, x.landed, x.downT, x.ground],
    ],
    'g': [round, time, clock, pause, intro, banner, shake, _done ? 1 : 0, ko ? 1 : 0, koWinner ?? -1],
    'bt': bannerText,
    'sp': [for (final (o, t, h) in sparks) [o.dx, o.dy, t, h ? 1 : 0]],
  };

  /// Misafir: iki durum arasında dövüşçüleri yerelde sürdürür.
  void glide(double dt) {
    _net += dt;
    if (intro > 0 || pause > 0 || _done || _net > 0.25 || f.any((x) => x.down || x.ground > 0)) return;
    for (final x in f) {
      x.pos += x.vel * dt;
    }
  }

  double _net = 0;

  /// Misafir: hostun durumunu ringi 180° çevirerek uygular (misafir hep altta).
  void apply(Map<String, dynamic> m) {
    _net = 0;
    Offset flip(num x, num y) => Offset(_ring - x.toDouble(), _ring - y.toDouble());
    final fs = m['f'] as List;
    final landed = [f[0].landed, f[1].landed];
    final g = (m['g'] as List).cast<num>();
    final wasRound = round, wasIntro = intro, wasDone = _done;
    for (var i = 0; i < 2; i++) {
      final x = f[i], v = (fs[1 - i] as List).cast<num>();
      x.pos = flip(v[0], v[1]);
      x.vel = Offset(-v[2].toDouble(), -v[3].toDouble());
      x.hp = v[4].toDouble();
      x.stamina = v[5].toDouble();
      x.atk = v[6].toDouble();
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
    koWinner = g[9] < 0 ? null : 1 - g[9].toInt();
    bannerText = switch (m['bt'] as String?) {
      'NAKAVT OLDUN' => 'NAKAVT!',
      'NAKAVT!' => 'NAKAVT OLDUN',
      'TUŞ! KAZANDIN' => 'TUŞ OLDUN',
      'TUŞ OLDUN' => 'TUŞ! KAZANDIN',
      final t => t,
    };
    sparks
      ..clear()
      ..addAll([
        for (final s in (m['sp'] as List))
          (flip((s as List)[0] as num, s[1] as num), (s[2] as num).toDouble(), s[3] == 1),
      ]);
    for (var i = 0; i < 2; i++) {
      if (f[i].landed > landed[i]) events.add(f[i].atkKind == 1 ? 'hit_heavy' : 'hit');
    }
    if (round != wasRound || (wasIntro > 0 && intro <= 0)) events.add('bell');
    if (_done && !wasDone) events.add('end');
  }

  void _move(_F x, Offset joy, double dt) {
    if (x.stun > 0 || x.down) {
      x.vel *= 0.85;
    } else {
      final slow = x.block ? 0.45 : (x.atk > 0 ? 0.35 : 1.0);
      final want = (joy.distance > 1 ? joy / joy.distance : joy) * x.speed * slow;
      x.vel = Offset.lerp(x.vel, want, min(1, dt * 12))!;
    }
    x.pos += x.vel * dt;
  }

  void _attack(_F x, int k) {
    if (x.cd > 0 || x.stun > 0 || x.down || x.atk > 0 || x.ground > 0) return;
    final cost = k == 0 ? 0.07 : (k == 1 ? 0.22 : 0.2);
    if (x.stamina < cost * 0.6) return;
    x.stamina = max(0, x.stamina - cost);
    x.atk = x.total(k);
    x.atkKind = k;
    x.atkHit = false;
    x.block = false;
    x.cd = x.total(k) + (k == 0 ? 0.12 : (k == 1 ? 0.35 : 1.1));
    events.add('swing');
  }

  void _update(_F x, double dt) {
    x.cd = max(0, x.cd - dt);
    x.stun = max(0, x.stun - dt);
    x.ground = max(0, x.ground - dt);
    x.stamina = min(1, x.stamina + dt * (0.1 + x.day * 0.012) * (x.block ? 0.5 : 1));
    if (x.atk > 0) {
      x.atk -= dt;
      final elapsed = x.total(x.atkKind) - x.atk;
      // Yere almada bacaklara dalış: rakibe doğru hızla atılır.
      if (x.atkKind == 2 && !x.atkHit) {
        final o = f[1 - x.side];
        final to = o.pos - x.pos;
        if (to.distance > 0.6) x.vel = to / to.distance * (4.2 + x.cev * 0.15);
      }
      if (!x.atkHit && elapsed >= x.windup(x.atkKind)) {
        x.atkHit = true;
        _resolve(x, f[1 - x.side]);
      }
      if (x.atk < 0) x.atk = 0;
    }
  }

  void _resolve(_F a, _F b) {
    final d = (b.pos - a.pos).distance;
    final heavy = a.atkKind == 1;
    if (d > a.reach + 0.15 || b.down) return; // boşa
    final at = Offset.lerp(a.pos, b.pos, 0.7)!;
    final edge = a.side == 1 ? botEdge : 1.0;
    if (a.atkKind == 2) {
      _takedown(a, b, at, edge);
      return;
    }
    var dmg = (heavy ? 8 + a.guc * 1.1 : 3.5 + a.guc * 0.45) * edge;
    // Yerdeki rakibe vuruş: MMA'da yerde yumruk daha sert iner.
    final onGround = b.ground > 0;
    if (onGround) dmg *= disc == Discipline.mma ? 1.3 : 1.1;
    dmg *= 1.15 - b.day * 0.025;
    if (b.block) {
      dmg *= heavy ? 0.3 : 0.12;
      events.add('block');
      if (heavy) b.stun = 0.25;
      b.stamina = max(0, b.stamina - (heavy ? 0.15 : 0.05));
      sparks.add((at, 0.2, false));
      b.hp -= dmg;
      return;
    }
    b.hp -= dmg;
    b.flash = 0.18;
    b.stun = heavy ? 0.45 : 0.18;
    final dir = (b.pos - a.pos) / max(0.01, d);
    b.vel = dir * (heavy ? 3.2 : 1.4);
    a.points += (heavy ? 2 : 1) + (onGround && disc == Discipline.wrestling && heavy ? 2 : 0);
    a.landed++;
    sparks.add((at, heavy ? 0.35 : 0.22, heavy));
    events.add(heavy ? 'hit_heavy' : 'hit');
    if (heavy) shake = 0.18;
    if (b.hp <= 0) {
      b.hp = 0;
      b.down = true;
      b.downT = 0;
      b.knockdowns++;
      a.points += 5;
      _lastCount = 0;
      events.add(b.side == 1 ? 'knockdown' : 'knocked');
      _say(disc.grapple ? L('TUŞ!') : 'YERDE!', 0.9);
      if (disc.grapple && b.knockdowns >= 2) {
        // güreş/judoda ikinci düşüş: tuş, maç biter
        ko = true;
        koWinner = a.side;
        _say(a.side == 0 ? L('TUŞ! KAZANDIN') : L('TUŞ OLDUN'), 2.4);
        events.add(a.side == 0 ? 'ko' : 'concede');
        pause = 2.4;
      }
    }
  }

  /// Yere alma: rakip BLOK'taysa sprawl ile savunabilir (dalan yorulur).
  void _takedown(_F a, _F b, Offset at, double edge) {
    if (b.block && rng.nextDouble() < 0.45 + b.cev * 0.03) {
      a.stun = 0.7;
      a.vel = Offset.zero;
      events.add('block');
      sparks.add((at, 0.2, false));
      if (a.side == 0 || b.side == 0) _say(b.side == 0 ? 'SAVUNDUN!' : 'SAVUNDU', 0.8);
      return;
    }
    b.ground = 1.6 + a.guc * 0.05;
    b.stun = b.ground;
    b.block = false;
    b.atk = 0;
    b.vel = Offset.zero;
    a.vel = Offset.zero;
    b.hp -= (6 + a.guc * 0.6) * edge;
    b.stamina = max(0, b.stamina - 0.15);
    b.flash = 0.2;
    a.points += disc == Discipline.wrestling ? 3 : 2;
    a.landed++;
    shake = 0.22;
    sparks.add((at, 0.35, true));
    events.add('hit_heavy');
    _say(a.side == 0 ? 'YERE ALDIN!' : 'YERE ALINDIN', 0.9);
    if (b.hp <= 0) {
      b.hp = 1; // yere alma tek başına nakavt etmez
    }
  }

  // ------------------------------------------------------------- bot
  double _think = 0, _strafe = 1;
  bool _sawThreat = false;

  void _bot(double dt) {
    final b = foe, m = me;
    final d = m.pos - b.pos;
    final dist = d.distance;
    final dir = dist > 0 ? d / dist : const Offset(0, 1);
    _think -= dt;
    if (_think <= 0) {
      _think = 0.5 + rng.nextDouble() * 0.8;
      if (rng.nextDouble() < 0.35) _strafe = -_strafe;
    }
    // Savunma: oyuncu saldırıya kalkınca blok
    final threat = m.atk > 0 && !m.atkHit && dist < m.reach + 0.5;
    // Her saldırıya bir kez karar verir (refleks: çeviklik)
    if (threat && !_sawThreat) {
      _sawThreat = true;
      final p = (0.12 + b.cev * 0.025) * plan.guard * (botEdge > 1 ? 1.25 : (botEdge < 1 ? 0.7 : 1));
      if (b.atk <= 0 && rng.nextDouble() < p) b.block = true;
    } else if (!threat) {
      _sawThreat = false;
      if (b.block && rng.nextDouble() < dt * 6) b.block = false;
    }
    if (b.stun > 0 || b.down) {
      b.block = false;
      _move(b, Offset.zero, dt);
      return;
    }
    final tired = b.stamina < 0.25;
    final ideal = tired ? 2.4 : plan.range;
    var joy = Offset.zero;
    if (dist > ideal + 0.25) {
      joy = dir;
    } else if (dist < ideal - 0.3) {
      joy = -dir;
    }
    joy += Offset(-dir.dy, dir.dx) * _strafe * 0.55 * plan.circle;
    // Köşeye sıkışmasın: merkeze çekil
    const c = Offset(_ring / 2, _ring / 2);
    if ((b.pos - c).distance > _ring * 0.36) joy += (c - b.pos) / _ring;
    _move(b, joy, dt);
    // Yerdeki oyuncuya üstten vur
    if (m.ground > 0 && b.cd <= 0 && rng.nextDouble() < dt * 4) _attack(b, rng.nextDouble() < 0.4 ? 1 : 0);
    // Yere alma denemesi (MMA/güreş): orta mesafeden dalar
    if (disc.takedown && !b.block && b.cd <= 0 && m.ground <= 0 && dist > 0.9 && dist < 1.7 && b.stamina > 0.3) {
      if (rng.nextDouble() < plan.shoot * botEdge * dt * 0.9) _attack(b, 2);
    }
    if (!b.block && dist < b.reach + 0.05 && b.cd <= 0) {
      final aggro = (0.9 + b.guc * 0.06) * botEdge * plan.aggro * (tired ? 0.4 : 1);
      if (rng.nextDouble() < aggro * dt * 2.2) _attack(b, rng.nextDouble() < plan.heavy ? 1 : 0);
    }
  }

  void _finish() {
    _done = true;
    events.add('end');
  }

  /// Sonuç: nakavtta kazanana +10; puanlar eşitse canı fazla olan +1.
  (int, int) result() {
    var a = me.points, b = foe.points;
    if (koWinner == 0) a += 10;
    if (koWinner == 1) b += 10;
    if (a == b) {
      if (me.hp / me.maxHp >= foe.hp / foe.maxHp) {
        a++;
      } else {
        b++;
      }
    }
    return (a, b);
  }
}

/// Dövüş botunun maçlık tarzı.
class _BotPlan {
  const _BotPlan({this.aggro = 1, this.guard = 1, this.range = 1.05, this.circle = 1, this.heavy = 0.28, this.shoot = 1});
  final double aggro, guard, range, circle, heavy, shoot;
  static const all = [
    _BotPlan(), // dengeli
    _BotPlan(aggro: 1.35, guard: 0.7, range: 0.95, circle: 0.6, heavy: 0.22), // saldırgan
    _BotPlan(aggro: 0.8, guard: 1.5, range: 1.35, circle: 1.3, heavy: 0.4), // kontracı
    _BotPlan(aggro: 0.9, guard: 1.1, range: 1.15, circle: 1.6, heavy: 0.3, shoot: 0.6), // hareketli
    _BotPlan(aggro: 1.05, guard: 0.9, range: 1.2, circle: 0.8, heavy: 0.35, shoot: 2.2), // güreşçi
    _BotPlan(aggro: 1.15, guard: 1.0, range: 1.0, circle: 0.9, heavy: 0.5), // sert vurucu
  ];
}

// ======================================================================= ekran

class CombatMatchScreen extends StatefulWidget {
  const CombatMatchScreen({super.key, required this.me, required this.rival, this.tournament, this.link});
  final MatchTeam me, rival;
  final String? tournament;

  /// Çevrimiçi: iki telefon aynı maçı görür. Maçı host (küçük koltuk)
  /// yönetir; misafir yalnız hareketini ve tuşlarını yollar.
  final MatchLink? link;

  @override
  State<CombatMatchScreen> createState() => _CombatMatchScreenState();
}

class _CombatMatchScreenState extends State<CombatMatchScreen> with SingleTickerProviderStateMixin {
  // Misafir: kendi bakışıyla kurulur ama ring/branş hostun dövüşçüsünden gelir.
  late final _CSim sim = widget.link != null && !widget.link!.host
      ? _CSim(widget.me, widget.rival, discipline: Discipline.of(bestOf(widget.rival)))
      : _CSim(widget.me, widget.rival);
  late final GameTicker _loop = GameTicker(_tick);
  final _audio = MatchAudio();
  Duration _last = Duration.zero;
  Offset _joy = Offset.zero;
  bool _light = false, _heavy = false, _block = false, _take = false;

  // ------------------------------------------------------------ çevrimiçi
  bool _offline = false;

  /// Çevrimiçi maç erken bitti: 'disconnect' ya da 'noshow'.
  String? _cut;
  MatchLink? get _link => _offline ? null : widget.link;
  bool get _guest => _link != null && !_link!.host;
  int _lights = 0, _heavies = 0, _seenL = 0, _seenH = 0, _takes = 0, _seenT = 0;
  Timer? _net;

  void _openLink() {
    final l = widget.link!;
    sim.remote = l.host;
    l.onChange = () {
      if (mounted) setState(() {});
    };
    l.onState = l.host
        ? null
        : (st) {
            if (!_offline && mounted) sim.apply(st);
          };
    unawaited(l.open());
    _net = Timer.periodic(const Duration(milliseconds: 50), (_) {
      final l = _link;
      if (l != null && l.waitedTooLong) {
        // Rakip maça gelmedi: hükmen biter.
        _net?.cancel();
        setState(() => _cut = 'noshow');
        return;
      }
      if (l == null || !l.started) return;
      if (l.peerGone && !sim.over) {
        // Rakip koptu: maç o anki skorla biter, sonuç sunucuda tek olur.
        _net?.cancel();
        setState(() => _cut = 'disconnect');
        return;
      }
      if (l.host) {
        l.sendState(sim.snapshot());
      } else {
        // Misafirin yönü hostun ringinde terstir.
        l.sendInput({'j': [-_joy.dx, -_joy.dy], 'l': _lights, 'h': _heavies, 't': _takes, 'b': _block});
      }
    });
  }

  @override
  void initState() {
    super.initState();
    allowLandscape();
    if (widget.link != null) _openLink();
    _loop.start();
    _audio.start();
  }

  @override
  void dispose() {
    portraitOnly();
    _net?.cancel();
    widget.link?.close();
    _loop.dispose();
    _audio.dispose();
    super.dispose();
  }

  void _tick(Duration t) {
    if (_cut != null) return;
    final dt = ((t - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 20);
    _last = t;
    if (dt <= 0) return;
    final l = _link;
    if (l != null && !l.started) {
      setState(() {});
      return; // rakip bekleniyor
    }
    if (l != null && l.host) {
      final inp = l.input;
      final j = inp['j'] as List?;
      sim.rJoy = j == null ? Offset.zero : Offset((j[0] as num).toDouble(), (j[1] as num).toDouble());
      sim.rBlock = inp['b'] == true;
      final nl = (inp['l'] as num?)?.toInt() ?? 0, nh = (inp['h'] as num?)?.toInt() ?? 0;
      if (nl > _seenL) {
        _seenL = nl;
        sim.rLight = true;
      }
      if (nh > _seenH) {
        _seenH = nh;
        sim.rHeavy = true;
      }
      final nt = (inp['t'] as num?)?.toInt() ?? 0;
      if (nt > _seenT) {
        _seenT = nt;
        sim.rTake = true;
      }
    }
    if (_guest) {
      // Misafir hesaplamaz: maçı hosttan alır, basışlarını sayar.
      if (_light) _lights++;
      if (_heavy) _heavies++;
      if (_take) _takes++;
      _light = _heavy = _take = false;
      sim.glide(dt);
    } else {
      var left = dt;
      while (left > 0) {
        final s = min(1 / 120, left);
        sim.step(s, _joy, light: _light, heavy: _heavy, block: _block, take: _take);
        _light = _heavy = _take = false;
        left -= s;
      }
    }
    for (final e in sim.events) {
      switch (e) {
        case 'bell':
          _audio.play('bell', volume: 0.8);
        case 'hit':
          _audio.play('punch', volume: 0.8);
          _audio.play('ooh', volume: 0.15);
        case 'hit_heavy':
          _audio.play('punch_heavy', volume: 1);
          _audio.play('ooh', volume: 0.45);
          HapticFeedback.mediumImpact();
        case 'block':
          _audio.play('block', volume: 0.6);
        case 'knockdown' || 'ko':
          _audio.play('goal', volume: 0.9);
          HapticFeedback.heavyImpact();
        case 'knocked' || 'concede':
          _audio.play('groan', volume: 0.6);
          HapticFeedback.heavyImpact();
        case 'end':
          _audio.play('bell', volume: 0.9);
          _audio.play('applause', volume: 0.7);
      }
    }
    sim.events.clear();
    final close = (sim.me.pos - sim.foe.pos).distance < 1.6;
    _audio.intensity(close ? 0.7 : 0.35);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final d = sim.disc;
    return Scaffold(
      backgroundColor: const Color(0xFF0E0E12),
      body: Stack(
        children: [
          Positioned.fill(child: sportCanvas(context, (_) => _RingPainter(sim, widget.me.color, widget.rival.color), 0)),
          scoreboardAt(context, _scoreboard()),
          Positioned(
            top: pad.top + 12,
            left: pad.left + 12,
            child: PixelCloseButton(onTap: () => Navigator.pop(context)),
          ),
          if (sim.banner > 0 && sim.bannerText != null)
            Positioned(
              top: pad.top + (isLand(context) ? 74 : 150),
              left: 0,
              right: 0,
              child: Center(
                child: Opacity(
                  opacity: sim.banner.clamp(0.0, 1.0),
                  child: Text(
                    Lb(sim.bannerText!),
                    style: TextStyle(fontFamily: pixelFont, 
                      fontSize: 27,
                      color: const Color(0xFFFFE15A),
                      shadows: const [Shadow(color: Color(0xFF2A1A04), offset: Offset(3, 3))],
                    ),
                  ),
                ),
              ),
            ),
          // Anahtar şart: yazı çıkıp kaybolunca kontroller yeniden kurulup basılı parmak kopmasın.
          Positioned(
            key: const ValueKey('controls'),
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: 180 + pad.bottom,
              padding: EdgeInsets.fromLTRB(14, 10, 14, 8 + pad.bottom),
              child: sideRow(
                context,
                GameJoystick(size: 128, onChanged: (v) => _joy = landJoy(context, v)),
                SizedBox(
                    width: 176,
                    height: 158,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: GameOrb(label: d.light, sprite: 'glove', size: 82, ramp: rampRed, onDown: () => _light = true),
                        ),
                        Positioned(
                          right: 88,
                          bottom: 0,
                          child: GameOrb(
                            label: d.heavy,
                            sprite: 'flame',
                            size: 70,
                            ramp: rampOrange,
                            charge: sim.me.stamina,
                            onDown: () => _heavy = true,
                          ),
                        ),
                        if (d.takedown)
                          Positioned(
                            right: 96,
                            bottom: 80,
                            child: GameOrb(label: L('YERE AL'), sprite: 'up', size: 54, ramp: rampGold, onDown: () => _take = true),
                          ),
                        Positioned(
                          right: 24,
                          bottom: 90,
                          child: GameOrb(
                            label: L('BLOK'),
                            sprite: 'shield',
                            size: 54,
                            ramp: rampBlue,
                            onDown: () => _block = true,
                            onUp: () => _block = false,
                          ),
                        ),
                      ],
                    ),
                  ),
                inset: 14,
              ),
            ),
          ),
          if (_link != null && !_link!.started)
            Positioned.fill(
              child: ColoredBox(
                color: const Color(0xDD101014),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFFFF5A5A))),
                      const SizedBox(height: 16),
                      Text(
                        _link?.connected == false ? L('Bağlanılıyor…') : 'Rakip bekleniyor… ${_link?.waitLeft ?? 0} sn',
                        style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                      const SizedBox(height: 6),
                      Text(L('Aynı ringde karşılaşacaksınız'), style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 13, color: Colors.white70)),
                    ],
                  ),
                ),
              ),
            ),
          if (sim.intro > 0 && (_link == null || _link!.started)) Positioned.fill(child: _introView()),
          if (sim.over) Positioned.fill(child: _endView()),
          if (widget.link != null && (_cut != null || sim.over))
            Positioned.fill(
              child: Builder(builder: (_) {
                final (a, b) = sim.result();
                return OnlineVerdict(link: widget.link!, mine: _cut == 'noshow' ? 1 : a, theirs: _cut == 'noshow' ? 0 : b, reason: _cut ?? 'final');
              }),
            ),
        ],
      ),
    );
  }

  /// Futboldaki gibi isimler üstte: isim, can ve güç barları, raunt ve süre.
  Widget _scoreboard() {
    Widget side(MatchTeam team, _F x, bool left) {
      final hp = (x.hp / x.maxHp).clamp(0.0, 1.0);
      // Piksel can çubuğu: 12 blok, emote tarzı
      Widget bar(double v, Color c, double h) => Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: left ? TextDirection.ltr : TextDirection.rtl,
        children: [
          for (var i = 0; i < 12; i++)
            Container(width: 8, height: h, margin: const EdgeInsets.only(right: 1.5), color: i < (v * 12).ceil() ? c : const Color(0xFF2A2A30)),
        ],
      );
      return Column(
        crossAxisAlignment: left ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!left) Text('${x.points}', style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white70)),
              if (!left) const SizedBox(width: 6),
              Container(width: 4, height: 15, color: team.color),
              const SizedBox(width: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 96),
                child: Text(
                  shortName(x.name).toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  // Düz yazı tipi: piksel yazıda S ve Z ters gibi görünüyordu.
                  style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 15, height: 1, fontWeight: FontWeight.w900, color: left ? const Color(0xFFFFE15A) : Colors.white),
                ),
              ),
              if (left) const SizedBox(width: 6),
              if (left) Text('${x.points}', style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white70)),
            ],
          ),
          const SizedBox(height: 3),
          bar(hp, Color.lerp(const Color(0xFFE53935), const Color(0xFF5FD35F), hp)!, 8),
          const SizedBox(height: 1.5),
          bar(x.stamina, const Color(0xFFFFB13A), 3),
        ],
      );
    }

    return CustomPaint(
      painter: PixelPanelPainter(2.5, const Color(0xF0141019), rampGold, thin: true),
      child: Padding(
      padding: const EdgeInsets.fromLTRB(9, 6, 9, 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          side(widget.me, sim.me, true),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${sim.clock.ceil()}', style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900, fontSize: 26, height: 1, color: Color(0xFFFFB13A))),
                Text(Lf('RAUNT {n}', {'n': '${sim.round}/$_rounds'}), style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white60)),
              ],
            ),
          ),
          side(widget.rival, sim.foe, false),
        ],
      ),
      ),
    );
  }

  Widget _introView() => Container(
    color: const Color(0xAA000000),
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(sim.disc.title, style: TextStyle(fontFamily: pixelFont, fontSize: 27, letterSpacing: 4, color: Color(0xFFFFB13A))),
        const SizedBox(height: 8),
        Text('${shortName(sim.me.name)}  vs  ${shortName(sim.foe.name)}', style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 18, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(L('Takımların en güçlü dövüşçüleri karşı karşıya'), style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 12, color: Colors.white54, fontWeight: FontWeight.w700)),
        const SizedBox(height: 18),
        Text(
          'Joystick: hareket et\n${sim.disc.light} hızlı, ${sim.disc.heavy} sert ama yorar\n${sim.disc.takedown ? L('YERE AL: bacaklara dal, yerdeki rakibe serbest vur\n') : ''}BLOK basılı tut, darbeyi azalt (yere almayı da savuşturur)\n3 raunt: nakavt eden ya da puanı çok olan kazanır',
          textAlign: TextAlign.center,
          style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 13.5, height: 1.5, color: Colors.white70, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );

  Widget _endView() {
    final (a, b) = sim.result();
    final win = a > b;
    return Container(
      color: const Color(0xCC000000),
      alignment: Alignment.center,
      child: PixelCard(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            win ? L('KAZANDIN!') : L('KAYBETTİN'),
            style: TextStyle(fontFamily: pixelFont, fontSize: 28, letterSpacing: 2, color: win ? const Color(0xFFFFE15A) : Colors.white),
          ),
          const SizedBox(height: 6),
          Text(
            sim.koWinner != null ? (sim.disc.grapple ? L('TUŞ') : 'NAKAVT') : 'PUANLA',
            style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white54, letterSpacing: 2),
          ),
          const SizedBox(height: 8),
          Text('$a - $b', style: TextStyle(fontFamily: pixelFont, fontSize: 37, )),
          Text(
            Lf('İsabet: {0} - {1}', {'0': sim.me.landed, '1': sim.foe.landed}),
            style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white70),
          ),
          const SizedBox(height: 24),
          PixelButton(width: 240, label: trUpper(widget.tournament != null ? L('Devam') : L('Bitir')), onTap: () => Navigator.pop(context, (a, b))),
        ],
      )),
    );
  }
}

// ======================================================================= ring

class _RingPainter extends CustomPainter {
  _RingPainter(this.sim, this.c0, this.c1);
  final _CSim sim;
  final Color c0, c1;

  // ---------------------------------------------------------------- 3 boyut
  static const _k = 3.7;
  static Offset _f(Offset p) => const Offset(20, 30) + (p - const Offset(_ring / 2, _ring / 2)) * _k;

  /// Ring zemininin yerden yüksekliği.
  double get _floor => switch (sim.disc) {
    Discipline.boxing => 2.2,
    Discipline.mma => 1.8,
    _ => 0.4,
  };

  void _paint3d(Canvas canvas, Size size) {
    final land = size.width > size.height;
    final me = sim.me.pos, foe = sim.foe.pos;
    final gap = (me - foe).distance;
    final cam = sim.rig.broadcast(
      size,
      target: _f(Offset.lerp(me, foe, 0.5)!),
      span: 31,
      landSpan: 58,
      follow: const Offset(0.5, 0.45),
      pitch: 0.5,
      zoom: 1.0 + 0.16 * (1 - (gap / 4).clamp(0.0, 1.0)), // yaklaşınca kamera sokulur
      lift: land ? 24 : 56,
    );
    paintStadium3d(
      canvas,
      size,
      cam,
      c0: c0,
      c1: c1,
      time: sim.time,
      surface: const Color(0xFF1C1C24),
      excite: sim.banner > 0 || sim.shake > 0 ? 0.8 : (gap < 1.5 ? 0.25 : 0.0),
      crowd: CrowdStyle.fight,
      stand: const Color(0xFF24242E),
      indoor: true,
    );
    final z = _floor;
    // Spot ışığının yerdeki halesi ve ring kenarı seyircileri
    cam.onGround(canvas, () {
      const c = Offset(20 * groundRes, 30 * groundRes), r = 24 * groundRes;
      canvas.drawCircle(c, r, Paint()..shader = const RadialGradient(colors: [Color(0x55FFF4D0), Color(0x00FFF4D0)]).createShader(Rect.fromCircle(center: c, radius: r)));
    });
    _ringside3d(canvas, cam, land);

    // Platform ve minder
    final half = switch (sim.disc) {
      Discipline.boxing => _ring / 2 + 0.55,
      Discipline.mma => _ring / 2 + 0.75,
      _ => _ring / 2 + 0.6,
    } * _k;
    final skirt = switch (sim.disc) {
      Discipline.boxing => const Color(0xFF1B2A6B),
      Discipline.mma => const Color(0xFF1A1A20),
      Discipline.wrestling => const Color(0xFF1F4FD1),
      Discipline.judo => const Color(0xFFE8C21C),
      Discipline.taekwondo => const Color(0xFFD7262E),
      Discipline.fencing => const Color(0xFF23232B),
    };
    final m = Mesh3D(cam);
    if (sim.disc == Discipline.mma) {
      final o = _oct(half);
      for (var i = 0; i < 8; i++) {
        final a = o[i], b = o[(i + 1) % 8];
        m.poly([(b.dx, b.dy, 0), (a.dx, a.dy, 0), (a.dx, a.dy, z), (b.dx, b.dy, z)], Mesh3D.shade(skirt, i.isEven ? 1.1 : 1.2), cull: true);
      }
    } else {
      m.box(Rect.fromCenter(center: const Offset(20, 30), width: half * 2, height: half * 2), 0, z, skirt);
    }
    m.flush(canvas);
    final ring = Rect.fromCenter(center: const Offset(20, 30) * groundRes, width: _ring * _k * groundRes, height: _ring * _k * groundRes);
    const s0 = _k * groundRes;
    cam.onGround(canvas, () {
      switch (sim.disc) {
        case Discipline.boxing:
          canvas.drawRect(ring, Paint()..color = const Color(0xFFD9DEE6));
          _logo(canvas, ring.center, s0 * 1.3, const Color(0x441B2A6B));
        case Discipline.mma:
          _cage(canvas, ring, s0, under: true);
        case Discipline.wrestling:
          _wrestlingMat(canvas, ring, s0);
        case Discipline.judo || Discipline.taekwondo:
          _tatami(canvas, ring, s0);
        case Discipline.fencing:
          _piste(canvas, ring, s0);
      }
    }, z: z);

    // Hakem: dövüşçülerin yanında, iplere yakın
    final mid = Offset.lerp(me, foe, 0.5)!;
    final axis = foe - me;
    final n = axis.distance > 0 ? Offset(-axis.dy, axis.dx) / axis.distance : const Offset(1, 0);
    var ref = mid + n * 2.6;
    // Kameraya yakın durup dövüşçülerin önünü kapatmasın: hep arka tarafta.
    final back = mid - n * 2.6;
    final farther = cam.depth(_f(back)) - cam.depth(_f(ref));
    if (farther > 4) ref = back;
    if (farther.abs() <= 4 && (ref.dx < 0.5 || ref.dx > _ring - 0.5 || ref.dy < 0.5 || ref.dy > _ring - 0.5)) ref = mid - n * 2.6;
    ref = Offset(ref.dx.clamp(0.5, _ring - 0.5), ref.dy.clamp(0.6, _ring - 0.5));
    ref = sim.refPos = Offset.lerp(sim.refPos ?? ref, ref, 0.06)!;

    if (sim.disc == Discipline.boxing || sim.disc == Discipline.mma) _fence3d(canvas, cam, z, near: false);
    // Figürlerin çizim noktası gövde ortasıdır; ayaklar yere değecek kadar kaldırılır.
    Offset stand(Offset p, double scale) => cam.at(_f(p), z) - Offset(0, cam.scaleAt(_f(p), z) * _k * 0.55 * 1.45 * scale);
    // Ekranda art arda dizilen dövüşçüler (biri ötekini kapatır) çizimde iki yana açılır.
    final sMid = cam.scaleAt(_f(mid), z) * _k;
    final pMe = stand(me, sim.me.bodyScale), pFoe = stand(foe, sim.foe.bodyScale);
    final apart = pFoe - pMe;
    if (apart.dx.abs() > sMid * 0.25) sim.spreadSide = apart.dx.sign;
    final close = 1 - ((apart.distance / sMid - 1.4) / 1.2).clamp(0.0, 1.0);
    final grounded = sim.me.ground > 0 || sim.foe.ground > 0 || sim.me.down || sim.foe.down;
    final need = grounded ? 0.0 : max(0.0, 1.3 - apart.dx * sim.spreadSide / sMid) / 2 * close;
    sim.spread += (need * sim.spreadSide - sim.spread) * 0.15;
    Offset shown(_F x) => stand(x.pos, x.bodyScale) + Offset((x.side == 0 ? -1 : 1) * sim.spread * sMid, 0);
    final list = DepthList(cam);
    list.add(_f(ref), () => _refereeRaw(canvas, stand(ref, 0.9), cam.scaleAt(_f(ref), z) * _k));
    for (final x in sim.f) {
      final o = sim.f[1 - x.side];
      list.add(_f(x.pos), () => _fighterRaw(canvas, x, shown(x), shown(o), cam.scaleAt(_f(x.pos), z) * _k));
    }
    list.paint();
    for (final (p, t, heavy) in sim.sparks) {
      final s = cam.scaleAt(_f(p), z) * _k;
      _spark(canvas, cam.at(_f(p), z) - Offset(0, s * 1.6), t, heavy, s);
    }
    if (sim.disc == Discipline.boxing || sim.disc == Discipline.mma) _fence3d(canvas, cam, z, near: true);

    // Tavandan inen spot huzmeleri
    final top = cam.at(const Offset(20, 30), z);
    for (final dx in [-0.32, 0.32]) {
      final from = Offset(size.width * (0.5 + dx), 0);
      final w = cam.scaleAt(const Offset(20, 30)) * 11;
      canvas.drawPath(
        Path()
          ..moveTo(from.dx - 6, 0)
          ..lineTo(from.dx + 6, 0)
          ..lineTo(top.dx + w, top.dy)
          ..lineTo(top.dx - w, top.dy)
          ..close(),
        Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x30FFF4D0), Color(0x00FFF4D0)]).createShader(Rect.fromLTRB(0, 0, size.width, max(1, top.dy))),
      );
    }
    paintVignette3d(canvas, size);
  }

  static List<Offset> _oct(double h) {
    final k = h * 0.42;
    return [for (final (x, y) in [(-k, -h), (k, -h), (h, -k), (h, k), (k, h), (-k, h), (-h, k), (-h, -k)]) const Offset(20, 30) + Offset(x, y)];
  }

  /// Ringin ipleri ve köşe direkleri ya da kafes teli. [near]: kameraya yakın
  /// kenarlar (dövüşçülerin önünde, daha saydam).
  void _fence3d(Canvas canvas, Cam3D cam, double z, {required bool near}) {
    final box = sim.disc == Discipline.boxing;
    final h = _ring / 2 * _k + (box ? 0.3 : 1.2);
    final pts = box ? [for (final (x, y) in [(-h, -h), (h, -h), (h, h), (-h, h)]) const Offset(20, 30) + Offset(x, y)] : _oct(h);
    final mid = cam.depth(const Offset(20, 30));
    const corner = [Color(0xFFD7262E), Colors.white, Color(0xFF1F4FD1), Colors.white];
    final hi = box ? 3.6 : 5.0;
    for (var i = 0; i < pts.length; i++) {
      final a = pts[i], b = pts[(i + 1) % pts.length];
      // Köşe direği
      if ((cam.depth(a) < mid) == near) {
        line3d(canvas, cam, a, z, a, z + hi + 0.2, box ? 0.55 : 0.4, box ? const Color(0xFF26262E) : const Color(0xFF111114));
        if (box) line3d(canvas, cam, a, z + 0.6, a, z + hi - 0.2, 0.85, corner[i], cap: StrokeCap.butt);
      }
      final isNear = cam.depth(Offset.lerp(a, b, 0.5)!) < mid - 0.5;
      if (isNear != near) continue;
      final alpha = near ? 0.6 : 1.0;
      if (box) {
        for (final (zz, col) in [(1.1, const Color(0xFFD7262E)), (2.1, Colors.white), (3.1, const Color(0xFF1F4FD1))]) {
          line3d(canvas, cam, a, z + zz, b, z + zz, 0.2, col.withValues(alpha: alpha));
        }
        continue;
      }
      final mesh = Paint()
        ..color = Color.fromRGBO(20, 20, 26, near ? 0.28 : 0.6)
        ..strokeWidth = 1;
      const n = 14;
      for (var k = -5; k <= n; k++) {
        final t0 = k / n, t1 = (k + 5) / n;
        for (final flip in [false, true]) {
          // Baklava örgüsü: kenara taşan uçlar kırpılır
          final s0 = max(0.0, t0), s1 = min(1.0, t1);
          if (s0 >= s1) continue;
          double zz(double t) => (t - t0) / (t1 - t0) * hi;
          final z0 = flip ? hi - zz(s0) : zz(s0), z1 = flip ? hi - zz(s1) : zz(s1);
          canvas.drawLine(cam.at(Offset.lerp(a, b, s0)!, z + z0), cam.at(Offset.lerp(a, b, s1)!, z + z1), mesh);
        }
      }
      line3d(canvas, cam, a, z + hi, b, z + hi, 0.4, const Color(0xFFD7262E).withValues(alpha: alpha));
    }
  }

  /// Ring kenarı: karşıda ve yanlarda katlanır koltuklarda oturan seyirci.
  void _ringside3d(Canvas canvas, Cam3D cam, bool land) {
    final m = Mesh3D(cam);
    final r = Random(5);
    const skins = [0xFFE8C39E, 0xFFC68E5E, 0xFF8D5A3B];
    const suits = [0xFF2A2C38, 0xFF5A1E24, 0xFF23406B, 0xFF6B6F7A, 0xFFE8E2D6];
    final seats = <Offset>[
      for (var row = 0; row < 3; row++)
        for (var i = 0; i < 20; i++) land ? Offset(1.0 + (2 - row) * 1.9 - 2, 11 + i * 2.0) : Offset(1.0 + i * 2.0, 12.0 - (2 - row) * 2.2 - 2.0 * row + row * 2.2),
      for (final x in [2.0, 38.0])
        for (var i = 0; i < 10; i++) land ? Offset(8.0 + i * 2.4, x < 20 ? 9.0 : 51.0) : Offset(x, 18.0 + i * 2.4),
    ]..sort((a, b) => cam.depth(b).compareTo(cam.depth(a)));
    for (final p in seats) {
      final empty = r.nextDouble() < 0.12, sk = r.nextInt(3), su = r.nextInt(5);
      if (!cam.inFront(p)) continue;
      final u = cam.scaleAt(p), a = cam.at(p);
      m.rect(a.dx - u * 0.75, a.dy - u * 1.9, a.dx + u * 0.75, a.dy - u * 0.2, 0xFF8A1E24);
      if (empty) continue;
      final y = a.dy - max(0.0, sin(sim.time * 5 + p.dx + p.dy)) * u * (sim.shake > 0 ? 0.5 : 0.06);
      m.rect(a.dx - u * 0.6, y - u * 1.8, a.dx + u * 0.6, y - u * 0.4, suits[su]);
      m.rect(a.dx - u * 0.4, y - u * 2.6, a.dx + u * 0.4, y - u * 1.8, skins[sk]);
      m.rect(a.dx - u * 0.43, y - u * 2.75, a.dx + u * 0.43, y - u * 2.4, 0xFF2A1D16);
    }
    m.flush(canvas);
  }

  void _spark(Canvas canvas, Offset at, double t, bool heavy, double s) {
    final k = (heavy ? 0.35 : 0.22) - t;
    final rad = s * (heavy ? 0.5 : 0.3) * (0.6 + k * 4);
    final pts = Path();
    for (var i = 0; i < 16; i++) {
      final a = i * pi / 8;
      final rr = i.isEven ? rad : rad * 0.45;
      final pt = at + Offset(cos(a), sin(a)) * rr;
      i == 0 ? pts.moveTo(pt.dx, pt.dy) : pts.lineTo(pt.dx, pt.dy);
    }
    pts.close();
    canvas.drawPath(pts, Paint()..color = heavy ? const Color(0xEEFFB13A) : const Color(0xDDFFF4B0));
    if (heavy) canvas.drawPath(pts, Paint()..color = const Color(0xFFFFF4B0)..style = PaintingStyle.stroke..strokeWidth = 1.5);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (sim.shake > 0) {
      final k = sim.shake * 18;
      canvas.translate(sin(sim.time * 90) * k, cos(sim.time * 70) * k);
    }
    if (view3dOn) return _paint3d(canvas, size);
    final excite = sim.banner > 0 || sim.shake > 0 ? 0.8 : ((sim.me.pos - sim.foe.pos).distance < 1.5 ? 0.25 : 0);
    final (field, _) = paintFootballStadium(
      canvas,
      size,
      c0: c0,
      c1: c1,
      time: sim.time,
      surface: const Color(0xFF17171C),
      excite: excite.toDouble(),
      crowd: CrowdStyle.fight,
      stand: const Color(0xFF111116),
    );
    // Ring alanın ortasında; üstte/altta hakem masası ve ring kenarı koltukları.
    final s = min(field.width / (_ring + 1.5), field.height / (_ring + 5.5));
    final o = Offset(field.center.dx - _ring * s / 2, field.center.dy - _ring * s / 2);
    Offset w(Offset p) => o + p * s;
    final ring = Rect.fromLTWH(o.dx, o.dy, _ring * s, _ring * s);
    // Spot ışığı
    canvas.drawCircle(
      ring.center,
      ring.width * 0.95,
      Paint()..shader = RadialGradient(colors: const [Color(0x33FFF4D0), Color(0x00FFF4D0)]).createShader(Rect.fromCircle(center: ring.center, radius: ring.width * 0.95)),
    );
    _ringside(canvas, field, ring, s);
    switch (sim.disc) {
      case Discipline.boxing:
        _boxingRing(canvas, ring, s);
      case Discipline.mma:
        _cage(canvas, ring, s, under: true);
      case Discipline.wrestling:
        _wrestlingMat(canvas, ring, s);
      case Discipline.judo || Discipline.taekwondo:
        _tatami(canvas, ring, s);
      case Discipline.fencing:
        _piste(canvas, ring, s);
    }
    // Hakem: dövüşçülerin karşı tarafında
    final mid = Offset.lerp(sim.me.pos, sim.foe.pos, 0.5)!;
    final axis = sim.foe.pos - sim.me.pos;
    final n = axis.distance > 0 ? Offset(-axis.dy, axis.dx) / axis.distance : const Offset(1, 0);
    // Hakem kenarda durur: dövüşçülerin yanında, ortada değil, iplere yakın.
    var ref = mid + n * 2.6;
    if (ref.dx < 0.5 || ref.dx > _ring - 0.5 || ref.dy < 0.5 || ref.dy > _ring - 0.5) ref = mid - n * 2.6;
    ref = Offset(ref.dx.clamp(0.5, _ring - 0.5), ref.dy.clamp(0.6, _ring - 0.5));
    ref = sim.refPos = Offset.lerp(sim.refPos ?? ref, ref, 0.06)!; // yavaşça yürür
    final draw = <(double, VoidCallback)>[
      (ref.dy, () => _referee(canvas, w(ref), s)),
      for (final x in sim.f) (x.pos.dy, () => _fighter(canvas, x, w(x.pos), w(sim.f[1 - x.side].pos), s)),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    for (final d in draw) {
      d.$2();
    }
    if (sim.disc == Discipline.mma) _cage(canvas, ring, s, under: false);
    if (sim.disc == Discipline.boxing) _ropes(canvas, ring, s, front: true);
    // Darbe kıvılcımları
    for (final (p, t, heavy) in sim.sparks) {
      _spark(canvas, w(p) - Offset(0, s * 0.9), t, heavy, s);
    }
  }

  void _ringside(Canvas c, Rect field, Rect ring, double s) {
    // Hakem/basın masası (alt) ve ring kenarı koltukları
    final table = Rect.fromCenter(center: Offset(ring.center.dx, ring.bottom + s * 1.35), width: ring.width * 0.7, height: s * 0.7);
    c.drawRect(table, Paint()..color = const Color(0xFF2A2A32));
    c.drawRect(Rect.fromLTWH(table.left, table.top, table.width, s * 0.12), Paint()..color = const Color(0xFFFFB13A));
    for (var i = 0; i < 3; i++) {
      final p = Offset(table.left + table.width * (0.2 + i * 0.3), table.bottom + s * 0.35);
      c.drawCircle(p, s * 0.22, Paint()..color = const Color(0xFF1A1A20));
      c.drawCircle(p - Offset(0, s * 0.05), s * 0.15, Paint()..color = const Color(0xFFD9A77E));
    }
    // Koltuk sıraları (ringin üstünde ve altında)
    final r = Random(5);
    final skins = [const Color(0xFFE8C39E), const Color(0xFFC68E5E), const Color(0xFF8D5A3B)];
    for (final (y0, dir) in [(ring.top - s * 1.6, -1.0), (table.bottom + s * 1.2, 1.0)]) {
      for (var row = 0; row < 3; row++) {
        final y = y0 + dir * row * s * 0.9;
        if (y < field.top + s * 0.3 || y > field.bottom - s * 0.3) continue;
        for (var x = field.left + s * 0.6; x < field.right - s * 0.4; x += s * 0.75) {
          c.drawRect(Rect.fromCenter(center: Offset(x, y + s * 0.15), width: s * 0.6, height: s * 0.35), Paint()..color = const Color(0xFF8A1E24));
          if (r.nextDouble() < 0.8) {
            c.drawCircle(Offset(x, y - s * 0.05), s * 0.17, Paint()..color = skins[r.nextInt(3)]);
          }
        }
      }
    }
  }

  void _boxingRing(Canvas c, Rect ring, double s) {
    final apron = ring.inflate(s * 0.55);
    c.drawRect(apron.shift(Offset(s * 0.15, s * 0.25)), Paint()..color = const Color(0x66000000));
    c.drawRect(apron, Paint()..color = const Color(0xFF1B2A6B));
    c.drawRect(ring, Paint()..color = const Color(0xFFD9DEE6));
    // Kanvas logosu
    _logo(c, ring.center, s * 1.3, const Color(0x331B2A6B));
    _ropes(c, ring, s, front: false);
    // Köşe direkleri: kırmızı/mavi köşe, beyaz nötr
    final corners = [
      (ring.topLeft, const Color(0xFFD7262E)),
      (ring.topRight, Colors.white),
      (ring.bottomLeft, Colors.white),
      (ring.bottomRight, const Color(0xFF1F4FD1)),
    ];
    for (final (p, col) in corners) {
      c.drawCircle(p, s * 0.28, Paint()..color = const Color(0xFF111114));
      c.drawCircle(p, s * 0.22, Paint()..color = col);
    }
  }

  void _ropes(Canvas c, Rect ring, double s, {required bool front}) {
    final cols = [const Color(0xFFD7262E), Colors.white, const Color(0xFF1F4FD1)];
    for (var i = 0; i < 3; i++) {
      final lift = s * (0.12 + i * 0.22);
      final p = Paint()
        ..color = cols[i]
        ..strokeWidth = max(1.5, s * 0.08);
      if (front) {
        // Ön ip (altta) dövüşçülerin önünde
        c.drawLine(ring.bottomLeft - Offset(0, lift), ring.bottomRight - Offset(0, lift), p);
      } else {
        c.drawLine(ring.topLeft - Offset(0, lift), ring.topRight - Offset(0, lift), p);
        c.drawLine(ring.topLeft - Offset(0, lift), ring.bottomLeft - Offset(0, lift), p);
        c.drawLine(ring.topRight - Offset(0, lift), ring.bottomRight - Offset(0, lift), p);
      }
    }
  }

  Path _octagon(Rect r) {
    final k = r.width * 0.29;
    return Path()
      ..moveTo(r.left + k, r.top)
      ..lineTo(r.right - k, r.top)
      ..lineTo(r.right, r.top + k)
      ..lineTo(r.right, r.bottom - k)
      ..lineTo(r.right - k, r.bottom)
      ..lineTo(r.left + k, r.bottom)
      ..lineTo(r.left, r.bottom - k)
      ..lineTo(r.left, r.top + k)
      ..close();
  }

  void _cage(Canvas c, Rect ring, double s, {required bool under}) {
    final oct = _octagon(ring.inflate(s * 0.3));
    if (under) {
      c.drawPath(_octagon(ring.inflate(s * 0.75)), Paint()..color = const Color(0xFF111114));
      c.drawPath(oct, Paint()..color = const Color(0xFFE9ECF0));
      _logo(c, ring.center, s * 1.4, const Color(0x33D7262E));
      c.drawPath(oct, Paint()..color = const Color(0xFF1A1A20)..style = PaintingStyle.stroke..strokeWidth = s * 0.25);
      return;
    }
    // Kafes teli: önde yarı saydam ağ, direkler
    final mesh = Paint()
      ..color = const Color(0x55222228)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.5;
    c.drawPath(oct.shift(Offset(0, -s * 0.25)), mesh);
    c.drawPath(oct.shift(Offset(0, -s * 0.5)), Paint()..color = const Color(0xFF2A2A32)..style = PaintingStyle.stroke..strokeWidth = max(1.5, s * 0.1));
    final m = oct.computeMetrics().first;
    for (var i = 0; i < 8; i++) {
      final p = m.getTangentForOffset(m.length * i / 8)!.position;
      c.drawLine(p, p - Offset(0, s * 0.55), Paint()..color = const Color(0xFF111114)..strokeWidth = max(2, s * 0.14));
    }
  }

  void _wrestlingMat(Canvas c, Rect ring, double s) {
    final mat = ring.inflate(s * 0.5);
    c.drawRect(mat, Paint()..color = const Color(0xFF1F4FD1));
    final r = ring.width / 2;
    c.drawCircle(ring.center, r, Paint()..color = const Color(0xFFE8772E));
    c.drawCircle(ring.center, r * 0.86, Paint()..color = const Color(0xFFF2C21B));
    c.drawCircle(ring.center, r * 0.14, Paint()..color = Colors.transparent..style = PaintingStyle.stroke..strokeWidth = 2);
    c.drawCircle(ring.center, r * 0.14, Paint()..color = const Color(0xFFD7262E)..style = PaintingStyle.stroke..strokeWidth = 2);
    _logo(c, ring.center + Offset(0, r * 0.55), s * 0.8, const Color(0x55FFFFFF));
  }

  void _tatami(Canvas c, Rect ring, double s) {
    final judo = sim.disc == Discipline.judo;
    final mat = ring.inflate(s * 0.6);
    c.drawRect(mat, Paint()..color = judo ? const Color(0xFFE8C21C) : const Color(0xFFD7262E));
    c.drawRect(ring, Paint()..color = judo ? const Color(0xFF2F6FB3) : const Color(0xFF1F4FD1));
    final seam = Paint()
      ..color = const Color(0x22000000)
      ..strokeWidth = 1;
    for (var i = 1; i < 7; i++) {
      final x = ring.left + ring.width * i / 7;
      c.drawLine(Offset(x, ring.top), Offset(x, ring.bottom), seam);
      final y = ring.top + ring.height * i / 7;
      c.drawLine(Offset(ring.left, y), Offset(ring.right, y), seam);
    }
    _logo(c, ring.center, s * 1.2, const Color(0x33FFFFFF));
  }

  void _piste(Canvas c, Rect ring, double s) {
    // Koyu salon zemini üstünde uzun, metal eskrim pisti (dövüşçüler boyunca
    // karşılıklı); uçlarda ışıklı skor lambaları. Yatayda saha dönünce pist yatay olur.
    c.drawRect(ring.inflate(s * 0.6), Paint()..color = const Color(0xFF23232B));
    final p = Rect.fromCenter(center: ring.center, width: s * 1.7, height: ring.height + s * 0.8);
    c.drawRect(p.inflate(2), Paint()..color = const Color(0xFF0B0A0E));
    c.drawRect(p, Paint()..shader = const LinearGradient(colors: [Color(0xFFB9C0CA), Color(0xFF8C939E)]).createShader(p));
    for (final f in [0.5, 0.36, 0.64, 0.1, 0.9]) {
      final y = p.top + p.height * f;
      c.drawLine(Offset(p.left, y), Offset(p.right, y), Paint()..color = Colors.white..strokeWidth = f == 0.5 ? 2.4 : 1.4);
    }
    for (final (f, col) in [(0.03, const Color(0xFF1F4FD1)), (0.97, const Color(0xFFD7262E))]) {
      final at = Offset(p.right + s * 0.55, p.top + p.height * f);
      c.drawCircle(at, s * 0.42, Paint()..color = col.withValues(alpha: 0.25));
      c.drawCircle(at, s * 0.22, Paint()..color = col);
    }
  }

  void _logo(Canvas c, Offset at, double size, Color col) {
    final tp = TextPainter(
      text: TextSpan(text: 'EMU', style: TextStyle(fontFamily: AppFonts.family, fontSize: size, fontWeight: FontWeight.w900, color: col, letterSpacing: size * 0.1)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, at - Offset(tp.width / 2, tp.height / 2));
  }

  void _referee(Canvas c, Offset at, double s) => upright(c, at, () => _refereeRaw(c, at, s));

  void _refereeRaw(Canvas c, Offset at, double s) {
    final r = s * 0.55; // dövüşçülerle aynı boy
    c.drawOval(Rect.fromCenter(center: at + Offset(0, r * 0.9), width: r * 2, height: r * 0.8), Paint()..color = const Color(0x55000000));
    final limb = Paint()
      ..color = const Color(0xFF15151A)
      ..strokeWidth = r * 0.32
      ..strokeCap = StrokeCap.round;
    c.drawLine(at + Offset(-r * 0.3, r * 0.5), at + Offset(-r * 0.35, r * 1.3), limb);
    c.drawLine(at + Offset(r * 0.3, r * 0.5), at + Offset(r * 0.35, r * 1.3), limb);
    final shirt = RRect.fromRectAndRadius(Rect.fromCenter(center: at, width: r * 1.5, height: r * 1.4), Radius.circular(r * 0.3));
    c.drawRRect(shirt.inflate(1), Paint()..color = const Color(0xFF0B0A0E));
    c.drawRRect(shirt, Paint()..color = const Color(0xFFF2F2F2));
    c.drawRect(Rect.fromCenter(center: at - Offset(0, r * 0.55), width: r * 0.5, height: r * 0.18), Paint()..color = const Color(0xFF111114));
    // sayarken kol iner kalkar
    final counting = sim.f.any((x) => x.down);
    final armY = counting ? (sin(sim.time * 14) > 0 ? -r * 1.2 : r * 0.2) : r * 0.4;
    c.drawLine(at + Offset(r * 0.7, -r * 0.4), at + Offset(r * 1.0, armY), Paint()..color = const Color(0xFFE8C39E)..strokeWidth = r * 0.26..strokeCap = StrokeCap.round);
    c.drawCircle(at - Offset(0, r * 1.15), r * 0.55, Paint()..color = const Color(0xFFE8C39E));
    c.drawArc(Rect.fromCircle(center: at - Offset(0, r * 1.25), radius: r * 0.55), pi, pi, true, Paint()..color = const Color(0xFF3A2A20));
  }

  void _fighter(Canvas canvas, _F x, Offset at, Offset target, double s) =>
      upright(canvas, at, () => _fighterRaw(canvas, x, at, uprightPt(at, target), s));

  void _fighterRaw(Canvas canvas, _F x, Offset at, Offset target, double s) {
    final r = s * 0.55 * x.bodyScale;
    final kit = x.side == 0 ? c0 : c1;
    final face = faceFor(x.item?.name ?? 'dovus${x.side}');
    final skin = face.look.skinColor;
    final d = x.disc;
    canvas.drawOval(Rect.fromCenter(center: at + Offset(0, r * 0.95), width: r * 2.4, height: r * 0.9), Paint()..color = const Color(0x66000000));
    if (x.side == 0) {
      canvas.drawOval(
        Rect.fromCenter(center: at + Offset(0, r * 0.95), width: r * 3, height: r * 1.2),
        Paint()
          ..color = const Color(0xFFFFE15A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    if (x.down || x.ground > 0) {
      // Yerde yatıyor (nakavt ya da yere alındı)
      final body = RRect.fromRectAndRadius(Rect.fromCenter(center: at + Offset(0, r * 0.4), width: r * 3.2, height: r * 1.1), Radius.circular(r * 0.4));
      canvas.drawRRect(body.inflate(1.2), Paint()..color = const Color(0xFF0B0A0E));
      canvas.drawRRect(body, Paint()..color = d.whiteSuit ? Colors.white : skin);
      canvas.drawRect(Rect.fromCenter(center: at + Offset(r * 0.5, r * 0.4), width: r * 1.0, height: r * 1.1), Paint()..color = kit);
      canvas.save();
      canvas.translate(at.dx - r * 2.5, at.dy - r * 0.35);
      canvas.scale(r * 1.4 / 13);
      canvas.drawPicture(face.picture);
      canvas.restore();
      // dönen yıldızlar (yalnız nakavtta)
      for (var i = 0; i < (x.down ? 3 : 0); i++) {
        final a = sim.time * 5 + i * 2.1;
        canvas.drawCircle(at + Offset(-r * 1.8 + cos(a) * r * 0.7, -r * 0.6 + sin(a) * r * 0.3), r * 0.14, Paint()..color = const Color(0xFFFFE15A));
      }
      return;
    }
    final toT = target - at;
    final dir = toT.distance > 0 ? toT / toT.distance : const Offset(0, -1);
    final facingRight = dir.dx >= 0;
    final sd = facingRight ? 1.0 : -1.0;
    final bob = sin(sim.time * 7 + x.side * 2) * r * 0.06;
    final body = at - Offset(0, bob);
    final moving = x.vel.distance > 0.3;
    final step = moving ? sin(sim.time * 12 + x.side) : 0.0;
    final limb = Paint()
      ..color = skin
      ..strokeWidth = r * 0.36
      ..strokeCap = StrokeCap.round;
    final outline = Paint()
      ..color = const Color(0xFF0B0A0E)
      ..strokeWidth = r * 0.36 + 2.4
      ..strokeCap = StrokeCap.round;
    final gi = d.whiteSuit;
    final legPaint = Paint()
      ..color = gi ? Colors.white : skin
      ..strokeWidth = r * 0.4
      ..strokeCap = StrokeCap.round;
    // Saldırı ilerlemesi (0..1..0): darbe anında tam uzanır
    var ext = 0.0;
    if (x.atk > 0) {
      final tot = x.total(x.atkKind), wu = x.windup(x.atkKind);
      final el = tot - x.atk;
      ext = el < wu ? el / wu : max(0, 1 - (el - wu) / (tot - wu));
    }
    final kick = x.atk > 0 && ((x.atkKind == 1 && d.kicksHeavy) || (x.atkKind == 0 && d.kicksLight));
    final hip = body + Offset(0, r * 0.65);
    // Bacaklar (tekmede biri rakibe uzanır)
    for (final k in [-1.0, 1.0]) {
      final a = hip + Offset(k * r * 0.35, 0);
      var b = hip + Offset(k * r * 0.5 + step * k * r * 0.25, r * 0.9);
      if (kick && k == sd) b = a + Offset(dir.dx * r * (0.9 + ext * 1.9), dir.dy * r * (0.9 + ext * 1.4) - ext * r * 0.4);
      canvas.drawLine(a, b, outline);
      canvas.drawLine(a, b, legPaint);
      if (!gi) canvas.drawCircle(b, r * 0.2, Paint()..color = const Color(0xFF1A1A20)); // ayakkabı
    }
    // Şort / alt
    if (!gi) {
      canvas.drawRect(Rect.fromCenter(center: hip + Offset(0, r * 0.05), width: r * 1.6, height: r * 0.6), Paint()..color = kit);
      canvas.drawRect(Rect.fromCenter(center: hip - Offset(0, r * 0.22), width: r * 1.6, height: r * 0.14), Paint()..color = Colors.white);
    }
    // Gövde
    final torso = RRect.fromRectAndRadius(Rect.fromCenter(center: body + Offset(0, -r * 0.1), width: r * 1.7, height: r * 1.5), Radius.circular(r * 0.4));
    canvas.drawRRect(torso.inflate(1.2), Paint()..color = const Color(0xFF0B0A0E));
    if (d == Discipline.wrestling) {
      canvas.drawRRect(torso, Paint()..color = kit); // mayo
      canvas.drawRect(Rect.fromLTWH(torso.left + r * 0.35, torso.top, r * 1.0, r * 0.3), Paint()..color = skin);
    } else if (gi) {
      canvas.drawRRect(torso, Paint()..color = Colors.white); // judogi / dobok
      canvas.drawPath(
        Path()
          ..moveTo(torso.left + r * 0.45, torso.top)
          ..lineTo(body.dx, body.dy + r * 0.2)
          ..lineTo(torso.right - r * 0.45, torso.top),
        Paint()
          ..color = kit
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.16,
      );
      if (!d.sword) {
        canvas.drawRect(Rect.fromCenter(center: body + Offset(0, r * 0.45), width: r * 1.7, height: r * 0.2), Paint()..color = const Color(0xFF111114)); // kuşak
      }
    } else {
      canvas.drawRRect(torso, Paint()..color = skin); // çıplak gövde
      canvas.drawLine(body + Offset(0, -r * 0.5), body + Offset(0, r * 0.3), Paint()..color = Color.lerp(skin, Colors.black, 0.18)!..strokeWidth = 1);
    }
    if (x.flash > 0) canvas.drawRRect(torso, Paint()..color = const Color(0x88FFFFFF));
    // Kollar: gardda yüze yakın, saldırıda rakibe uzanır, blokta yüz önünde
    for (final k in [sd, -sd]) {
      final front = k == sd;
      final sh = body + Offset(k * r * 0.75, -r * 0.55);
      Offset hand;
      if (x.block) {
        hand = body + Offset(k * r * 0.3, -r * 1.25);
      } else {
        // Güreş/judoda yumruk yok: iki el birden rakibi kavramaya uzanır.
        final lead = d.grapple || x.atkKind == 2 ? 1.0 : (front ? (x.atkKind == 0 ? 1.0 : 0.0) : (x.atkKind == 1 ? 1.0 : 0.0));
        final e = kick ? 0.0 : ext * lead;
        final guard = sh + Offset(dir.dx * r * 0.55 - k * r * 0.25, -r * 0.35 + dir.dy * r * 0.3);
        final grab = d.grapple ? r * 0.3 : 0.0;
        hand = Offset.lerp(guard, sh + dir * (r * 2.6 + grab), e)!;
      }
      canvas.drawLine(sh, hand, outline);
      canvas.drawLine(sh, hand, limb);
      if (d.gloves) {
        final gc = d == Discipline.mma ? const Color(0xFF1A1A20) : (x.side == 0 ? const Color(0xFFD7262E) : const Color(0xFF1F4FD1));
        canvas.drawCircle(hand, r * (d == Discipline.mma ? 0.3 : 0.42) + 1.2, Paint()..color = const Color(0xFF0B0A0E));
        canvas.drawCircle(hand, r * (d == Discipline.mma ? 0.3 : 0.42), Paint()..color = gc);
        canvas.drawCircle(hand - Offset(r * 0.1, r * 0.12), r * 0.12, Paint()..color = const Color(0x55FFFFFF));
      } else if (d.sword) {
        if (front) {
          // Kılıç: öndeki elden rakibe doğru ince çelik
          final tip = hand + dir * (r * 2.4);
          canvas.drawLine(hand, tip, Paint()..color = const Color(0xFF0B0A0E)..strokeWidth = 3.2..strokeCap = StrokeCap.round);
          canvas.drawLine(hand, tip, Paint()..color = const Color(0xFFE4E8EE)..strokeWidth = 1.6..strokeCap = StrokeCap.round);
          canvas.drawCircle(hand + dir * (r * 0.25), r * 0.28, Paint()..color = const Color(0xFFB8BEC8)); // kabza siperi
        }
        canvas.drawCircle(hand, r * 0.22, Paint()..color = Colors.white);
      } else {
        canvas.drawCircle(hand, r * 0.22, Paint()..color = skin);
      }
    }
    // Kafa: kartın piksel yüzü
    final hs = r * 1.5;
    canvas.save();
    canvas.translate(body.dx - hs / 2, body.dy - r * 0.85 - hs);
    canvas.scale(hs / 13);
    canvas.drawPicture(face.picture);
    canvas.restore();
    if (d.sword) {
      // Eskrim maskesi: yüzün önünde koyu tel örgü
      final m = Rect.fromCenter(center: body - Offset(0, r * 0.85 + hs * 0.45), width: hs * 0.86, height: hs * 0.82);
      canvas.drawOval(m, Paint()..color = const Color(0x99101014));
      final mesh = Paint()
        ..color = const Color(0x55FFFFFF)
        ..strokeWidth = 0.6;
      for (var i = 1; i < 6; i++) {
        final xx = m.left + m.width * i / 6, yy = m.top + m.height * i / 6;
        canvas.drawLine(Offset(xx, m.top + 2), Offset(xx, m.bottom - 2), mesh);
        canvas.drawLine(Offset(m.left + 2, yy), Offset(m.right - 2, yy), mesh);
      }
      canvas.drawOval(m, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 1.4);
    }
    if (x.stun > 0.2) {
      for (var i = 0; i < 2; i++) {
        final a = sim.time * 9 + i * pi;
        canvas.drawCircle(body + Offset(cos(a) * r * 0.7, -r * 2.5 + sin(a) * r * 0.2), r * 0.12, Paint()..color = const Color(0xFFFFE15A));
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

/// Testler için: maçı ekransız oynatır. [play] ise "insan" rakibe yürür,
/// menzildeyken vurur, bazen blok yapar (gerçek bir oyuncu gibi).
(int, int, bool) debugCombatRun(MatchTeam a, MatchTeam b, {bool play = true, int seed = 1}) {
  final sim = _CSim(a, b, seed: seed);
  final rng = Random(seed * 17 + 3);
  const dt = 1 / 120;
  var react = 0.0;
  var blocking = false;
  for (var i = 0; i < 120 * 200 && !sim.over; i++) {
    var joy = Offset.zero;
    var light = false, heavy = false;
    if (play) {
      final d = sim.foe.pos - sim.me.pos;
      final dist = d.distance;
      if (dist > 1.0) joy = d / dist;
      react -= dt;
      if (react <= 0) {
        react = 0.12 + rng.nextDouble() * 0.25;
        blocking = sim.foe.atk > 0 && rng.nextDouble() < 0.4;
        if (dist < 1.25 && !blocking) {
          final k = rng.nextDouble();
          light = k < 0.55;
          heavy = k > 0.85 && sim.me.stamina > 0.4;
        }
      }
    }
    sim.step(dt, joy, light: light, heavy: heavy, block: blocking);
    sim.events.clear();
  }
  final (x, y) = sim.result();
  return (x, y, sim.koWinner != null);
}

/// Test: çevrimiçi dövüş. İki taraf da rakibine yürüyüp vurur; misafirin
/// girdisi çevrilerek hosta gider. (hostun sonucu, misafirin gördüğü sonuç, misafirin isabeti)
@visibleForTesting
((int, int), (int, int), int) debugCombatOnline(MatchTeam a, MatchTeam b, {bool play = true, int seed = 1}) {
  final host = _CSim(a, b, seed: seed)..remote = true;
  final guest = _CSim(b, a, seed: seed + 3, discipline: host.disc);
  final rng = Random(seed * 5 + 1);
  (Offset, bool, bool) pilot(_CSim s) {
    final d = s.foe.pos - s.me.pos;
    final dist = d.distance;
    final hit = dist < 1.15 && rng.nextDouble() < 0.06;
    return (dist > 1.0 ? d / dist : Offset.zero, hit && rng.nextDouble() < 0.8, hit && rng.nextDouble() < 0.15);
  }
  const dt = 1 / 120;
  for (var i = 0; i < 120 * 200 && !host.over; i++) {
    final (hj, hl, hh) = pilot(host);
    if (play) {
      final (gj, gl, gh) = pilot(guest);
      host.rJoy = Offset(-gj.dx, -gj.dy);
      host.rLight = gl;
      host.rHeavy = gh;
    }
    host.step(dt, hj, light: hl, heavy: hh);
    host.events.clear();
    guest.apply(host.snapshot());
    guest.events.clear();
  }
  return (host.result(), guest.result(), host.foe.landed);
}
