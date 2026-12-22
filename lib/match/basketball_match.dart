import '../widgets/joy_settings.dart';
import '../widgets/auction_board.dart' show paintMatte;
import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;
import 'game_ticker.dart';

import 'package:flutter/material.dart';
import '../l10n/lang.dart';
import 'ratings.dart';

import 'tournament_screen.dart' show trUpper;

import '../widgets/game_tutorial.dart' show PixelCard, PixelButton, PixelCloseButton;

import '../widgets/pixel_text.dart';
import 'package:flutter/services.dart';

import '../app/fonts.dart';
import '../core/models.dart';
import '../online/match_link.dart';
import '../online/online_verdict.dart';
import '../widgets/game_joystick.dart';
import '../widgets/game_orb.dart';
import '../widgets/sprites.dart';
import 'athlete3d.dart';
import 'figure3d.dart';
import 'kit.dart';
import 'football_match.dart' show MatchTeam, shortName;
import 'landscape.dart';
import 'match_audio.dart';
import '../sports/sport_core.dart' show athleteNumber;
import 'venue3d.dart';
import 'sideline3d.dart';
import 'view3d.dart';
import 'venue.dart';
import 'match_pause.dart';

/// Basketbol maçı: futboldaki gibi joystick'le kendi oyuncunu yönetirsin.
/// Yukarıdan görünen tam saha, 5'e 5. Sen yukarıdaki potaya hücum edersin.
///  - Top sendeyken: PAS, ŞUT (basılı tut, halka yeşildeyken bırak), KOŞ.
///  - Savunmada: ÇAL (top sürene yakınken), BLOK (şut atana yakınken), KOŞ.
/// Kartın gücü: hücum (şut isabeti), atletizm (hız), savunma (çalma, blok).
Future<(int, int)?> showBasketballMatch(
  BuildContext context, {
  required Category category,
  required MatchTeam me,
  required MatchTeam rival,
  String? tournament,
  MatchLink? link,
}) => Navigator.of(context).push<(int, int)?>(
  MaterialPageRoute(builder: (_) => PausableMatch(link: link, child: BasketballMatchScreen(me: me, rival: rival, tournament: tournament, link: link))),
);

bool isBasketballCategory(Category c) => c.id == 'basketball_stars';

// Saha ölçüleri (metre). y=0 üst çizgi: senin hücum ettiğin pota yukarıda.
const _w = 15.0, _l = 28.0;
const _hoopY = 1.6;
const _three = 6.75;

/// Maç gerçek zamanda 60 sn; oyun %72 tempoda akar (futbolla aynı his).
const _pace = 0.72;
const _matchSeconds = 60.0 * _pace;

class _P {
  _P(this.team, this.slot, this.item, this.home)
    : pos = home,
      atk = _score(item, 0),
      ath = _score(item, 1),
      def = _score(item, 2);
  final int team, slot;
  final Item? item;
  Offset pos, vel = Offset.zero;

  /// Yarı sahadaki yeri (hücum ettiği potaya göre), 0..1.
  final Offset home;
  final double atk, ath, def;
  double stealCd = 0, jump = 0;

  /// ÇAL basıldı: kısa süre top sürene atılma isteği (futboldaki KAP gibi).
  double stealBuf = 0;

  static double _score(Item? it, int i) {
    if (it == null) return 5;
    // Yıldız kadroda sezon reytingi: hücum = şut, atletizm = hız, savunma = savunma + güç.
    final r = it.categoryId == 'basketball_stars' ? Rating.of(it) : null;
    if (r != null) {
      final def = (it.scores['savunma'] ?? 6).toDouble();
      return [Rating.to10(r.value('ŞUT')), Rating.to10(r.value('HIZ')), def * 0.6 + Rating.to10(r.value('GÜÇ')) * 0.4][i];
    }
    final v = it.scores.values.toList();
    return (i < v.length ? v[i] : 5).toDouble();
  }

  double get speed => 4.6 + ath * 0.22;
  String get name => item?.name ?? '';
}

class _Flight {
  _Flight(this.from, this.to, this.dur, {this.shot = false, this.made = false, this.pts = 2, this.target});
  final Offset from, to;
  final double dur;
  final bool shot, made;
  final int pts;
  final _P? target; // pas alıcısı
  double t = 0;
}

class _BSim {
  /// 3 boyutlu görünümün kamerası; [viewZ] boştaki topun yumuşatılmış yüksekliği.
  final rig = CamRig();
  double viewZ = 0;
  _BSim(MatchTeam a, MatchTeam b, {int seed = 7}) : rng = Random(seed) {
    // Hücum yerleşimi (potaya göre): oyun kurucu, iki kanat, iki uzun.
    const spots = [Offset(0.5, 0.62), Offset(0.15, 0.4), Offset(0.85, 0.4), Offset(0.3, 0.18), Offset(0.7, 0.18)];
    for (final (t, team) in [(0, a), (1, b)]) {
      for (var i = 0; i < 5; i++) {
        final it = i < team.items.length ? team.items[i] : null;
        final p = _P(t, i, it, spots[i]);
        p.pos = _spotWorld(t, spots[i], attacking: false);
        players.add(p);
      }
    }
    _tipOff(0);
  }

  final Random rng;
  final players = <_P>[];
  final score = [0, 0];
  double time = 0, intro = 2.4 * _pace;
  int attack = 0; // hücumdaki takım
  _P? owner;
  _Flight? flight;
  Offset loose = Offset.zero, looseVel = Offset.zero;
  bool isLoose = false;
  double possClock = 0, stamina = 1, banner = 0, meter = -1;
  String? bannerText;
  int controlled = 0; // benim takımımda kontrol ettiğim oyuncu (indeks)
  final events = <String>[];

  bool get over => time >= _matchSeconds;
  Iterable<_P> team(int t) => players.where((p) => p.team == t);
  _P get me => players[controlled];

  /// Çevrimiçi host: ikinci takımı (üstte) misafir yönetir.
  bool remote = false;
  int controlled2 = 5;
  _P get me2 => players[controlled2];
  Offset rJoy = Offset.zero;
  /// Savunmada son otomatik oyuncu geçişinden beri geçen süre.
  double switchT = 0, switchT2 = 0;
  bool rPass = false, rDown = false, rUp = false, rSteal = false, rBlock = false, rSprint = false;
  double stamina2 = 1, meter2 = -1;

  /// Topu alan oyuncu, takımının kontrol ettiği oyuncu olur.
  void _take(_P p) {
    if (p.team == 0) {
      controlled = players.indexOf(p);
    } else if (remote) {
      controlled2 = players.indexOf(p);
    }
  }

  /// Takımın topu tutan/çalan/atan oyuncusu girdisiyle oynar.
  void _humanInput(_P m, double dt, Offset joy, {required bool pass, required bool down, required bool up, required bool steal, required bool block, required bool second}) {
    var mt = second ? meter2 : meter;
    if (owner == m) {
      if (down && mt < 0) mt = 0;
      if (mt >= 0) mt = min(1.0, mt + dt * 1.15);
      if (up && mt >= 0) {
        _shoot(m, timing: mt);
        mt = -1;
      } else if (pass) {
        _passFrom(m, joy);
      }
    } else {
      mt = -1;
      // ÇAL: kısa süre istek kalır; top süren menzildeyse ona atılır ve dener.
      if (steal) m.stealBuf = 0.4;
      if (m.stealBuf > 0) {
        m.stealBuf -= dt;
        final o = owner;
        if (o == null || o.team == m.team) {
          m.stealBuf = 0;
        } else {
          final d = o.pos - m.pos;
          if (d.distance > 1.0 && d.distance < 4.5) {
            m.pos += d / d.distance * min(d.distance - 0.8, m.speed * 2.4 * dt); // topa atıl
          }
          if (d.distance <= 2.2 && m.stealCd <= 0) {
            _trySteal(m, human: true);
            m.stealBuf = 0;
          } else if (m.stealBuf <= 0 && d.distance > 2.2) {
            _say('UZAK!');
          }
        }
      }
      if (block) m.jump = 0.45;
    }
    if (second) {
      meter2 = mt;
    } else {
      meter = mt;
    }
  }

  /// Takımın hücum ettiği pota.
  static Offset hoop(int t) => Offset(_w / 2, t == 0 ? _hoopY : _l - _hoopY);

  /// Yarı saha yerleşimini dünyaya çevirir. [attacking] değilse kendi
  /// potasının önünde, savunma yerinde durur.
  static Offset _spotWorld(int t, Offset s, {required bool attacking}) {
    final h = hoop(attacking ? t : 1 - t);
    final dir = h.dy < _l / 2 ? 1.0 : -1.0; // potadan sahaya doğru
    final depth = attacking ? (1.2 + s.dy * 8.2) : (1.0 + s.dy * 4.5);
    return Offset(1.2 + s.dx * (_w - 2.4), h.dy + dir * depth);
  }

  void _say(String s) {
    bannerText = s;
    banner = 1.4;
  }

  void _tipOff(int t) {
    attack = t;
    flight = null;
    isLoose = false;
    possClock = 0;
    final pg = team(t).first;
    // Kendi sahasından başlar
    final own = hoop(1 - t);
    final dir = own.dy < _l / 2 ? 1.0 : -1.0;
    for (final p in players) {
      p.pos = _spotWorld(p.team, p.home, attacking: p.team == t);
      p.vel = Offset.zero;
    }
    pg.pos = Offset(_w / 2, own.dy + dir * 11.5); // orta sahanın hemen gerisinden
    owner = pg;
    _take(pg);
  }

  // ---------------------------------------------------------------- adım
  void step(double dt, Offset joy, {bool pass = false, bool shootDown = false, bool shootUp = false, bool steal = false, bool block = false, bool sprint = false}) {
    if (intro > 0) {
      intro -= dt;
      return;
    }
    if (over) return;
    time += dt;
    banner = max(0, banner - dt);
    possClock += dt;
    for (final p in players) {
      p.stealCd = max(0, p.stealCd - dt);
      p.jump = max(0, p.jump - dt);
    }
    final running = sprint && stamina > 0.05 && joy.distance > 0.2;
    stamina = (stamina + (running ? -dt * 0.35 : dt * 0.18)).clamp(0.0, 1.0);

    // Savunmada kontrol: topa en yakın oyuncum (otomatik geçiş).
    // Geçiş yapışkan: başka biri belirgin şekilde yakın değilse ve son geçişten
    // beri biraz zaman geçmediyse kontrol aynı oyuncuda kalır (joystickle
    // koşarken oyuncu atlamasın).
    switchT += dt;
    if (attack == 1 && !isLoose && flight == null && switchT > 0.7) {
      final ball = ballPos;
      var best = me;
      for (final p in team(0)) {
        if ((p.pos - ball).distance < (best.pos - ball).distance - 3) best = p;
      }
      if (best != me) {
        controlled = players.indexOf(best);
        switchT = 0;
      }
    }
    switchT2 += dt;
    if (remote && attack == 0 && !isLoose && flight == null && switchT2 > 0.7) {
      final ball = ballPos;
      var best = me2;
      for (final p in team(1)) {
        if ((p.pos - ball).distance < (best.pos - ball).distance - 3) best = p;
      }
      if (best != me2) {
        controlled2 = players.indexOf(best);
        switchT2 = 0;
      }
    }

    // Kendi oyuncum
    final m = me;
    final v = joy.distance > 1 ? joy / joy.distance : joy;
    m.vel = JoySettings.ease(m.vel, v * m.speed * (running ? 1.35 : 1), dt);
    _move(m, dt);

    _P? m2;
    if (remote) {
      m2 = me2;
      final run2 = rSprint && stamina2 > 0.05 && rJoy.distance > 0.2;
      stamina2 = (stamina2 + (run2 ? -dt * 0.35 : dt * 0.18)).clamp(0.0, 1.0);
      final v2 = rJoy.distance > 1 ? rJoy / rJoy.distance : rJoy;
      m2.vel = JoySettings.ease(m2.vel, v2 * m2.speed * (run2 ? 1.35 : 1), dt);
      _move(m2, dt);
    }

    // Diğerleri
    for (final p in players) {
      if (p == m || p == m2) continue;
      _ai(p, dt);
      _move(p, dt);
    }

    // Girdiler
    _humanInput(m, dt, joy, pass: pass, down: shootDown, up: shootUp, steal: steal, block: block, second: false);
    if (m2 != null && flight == null) {
      _humanInput(m2, dt, rJoy, pass: rPass, down: rDown, up: rUp, steal: rSteal, block: rBlock, second: true);
    }
    rPass = rDown = rUp = rSteal = rBlock = false;

    _ballStep(dt);
  }

  /// Host → misafir: maçın durumu (hostun bakışıyla).
  Map<String, dynamic> snapshot() {
    final f = flight;
    return {
      'pl': [for (final p in players) [p.pos.dx, p.pos.dy, p.vel.dx, p.vel.dy, p.jump]],
      'sc': score,
      't': time,
      'in': intro,
      'at': attack,
      'ow': owner == null ? -1 : players.indexOf(owner!),
      'lo': isLoose ? [loose.dx, loose.dy] : null,
      'fl': f == null ? null : [f.from.dx, f.from.dy, f.to.dx, f.to.dy, f.dur, f.t, f.shot ? 1 : 0, f.made ? 1 : 0, f.pts, f.target == null ? -1 : players.indexOf(f.target!)],
      'c2': controlled2,
      'm2': meter2,
      's2': stamina2,
      'bn': banner,
      'bt': bannerText,
    };
  }

  /// Misafir: iki durum arasında hareketi yerelde sürdürür (atlayarak ilerlemez).
  void glide(double dt) {
    _net += dt;
    if (intro > 0 || over || _net > 0.25) return;
    for (final p in players) {
      p.pos = Offset((p.pos.dx + p.vel.dx * dt).clamp(0.4, _w - 0.4), (p.pos.dy + p.vel.dy * dt).clamp(0.4, _l - 0.4));
    }
    final f = flight;
    if (f != null) f.t = min(f.dur, f.t + dt);
  }

  double _net = 0;

  /// Misafir: hostun durumunu sahayı 180° çevirerek uygular. Misafirin
  /// simülasyonu kendi bakışıyla kurulur (0 = misafir), host oyuncuları 5..9'dur.
  void apply(Map<String, dynamic> m) {
    _net = 0;
    Offset flip(num x, num y) => Offset(_w - x.toDouble(), _l - y.toDouble());
    int map(int i) => i < 0 ? -1 : (i + 5) % 10;
    final pl = m['pl'] as List;
    for (var i = 0; i < players.length && i < pl.length; i++) {
      final x = (pl[i] as List).cast<num>();
      final p = players[map(i)];
      p.pos = flip(x[0], x[1]);
      p.vel = Offset(-x[2].toDouble(), -x[3].toDouble());
      p.jump = x[4].toDouble();
    }
    final sc = (m['sc'] as List).cast<num>();
    final before = (score[0], score[1], flight?.shot ?? false);
    score[0] = sc[1].toInt();
    score[1] = sc[0].toInt();
    time = (m['t'] as num).toDouble();
    intro = (m['in'] as num).toDouble();
    attack = 1 - (m['at'] as num).toInt();
    final ow = map((m['ow'] as num).toInt());
    owner = ow < 0 ? null : players[ow];
    final lo = m['lo'] as List?;
    isLoose = lo != null;
    if (lo != null) loose = flip(lo[0] as num, lo[1] as num);
    final fl = (m['fl'] as List?)?.cast<num>();
    if (fl == null) {
      flight = null;
    } else {
      final tg = map(fl[9].toInt());
      flight = _Flight(flip(fl[0], fl[1]), flip(fl[2], fl[3]), fl[4].toDouble(), shot: fl[6] == 1, made: fl[7] == 1, pts: fl[8].toInt(), target: tg < 0 ? null : players[tg])
        ..t = fl[5].toDouble();
    }
    controlled = map((m['c2'] as num).toInt());
    meter = (m['m2'] as num).toDouble();
    stamina = (m['s2'] as num).toDouble();
    banner = (m['bn'] as num).toDouble();
    bannerText = switch (m['bt'] as String?) {
      'TOP ÇALINDI!' => 'TOPU KAPTIRDIN',
      'TOPU KAPTIRDIN' => 'TOP ÇALINDI!',
      'PAS ARASI!' => 'PAS KESİLDİ',
      'PAS KESİLDİ' => 'PAS ARASI!',
      final t => t,
    };
    if (score[0] > before.$1) events.add('score');
    if (score[1] > before.$2) events.add('concede');
    if (!before.$3 && (flight?.shot ?? false)) events.add('shot');
  }

  void _move(_P p, double dt) {
    p.pos += p.vel * dt;
    p.pos = Offset(p.pos.dx.clamp(0.4, _w - 0.4), p.pos.dy.clamp(0.4, _l - 0.4));
    // Çarpışma: oyuncular iç içe girmesin
    for (final q in players) {
      if (q == p) continue;
      final d = p.pos - q.pos;
      final dist = d.distance;
      if (dist < 0.7 && dist > 0.001) p.pos += d / dist * (0.7 - dist) * 0.5;
    }
  }

  Offset get ballPos {
    if (flight != null) {
      final f = flight!;
      return Offset.lerp(f.from, f.to, (f.t / f.dur).clamp(0.0, 1.0))!;
    }
    if (isLoose) return loose;
    return owner!.pos;
  }

  /// Havadaki topun yüksekliği (0..1), çizim için.
  double get ballHeight {
    final f = flight;
    if (f == null) return 0;
    final k = (f.t / f.dur).clamp(0.0, 1.0);
    return sin(k * pi) * (f.shot ? 1.0 : 0.35);
  }

  void _ai(_P p, double dt) {
    final attacking = p.team == attack;
    Offset target;
    var sp = p.speed * 0.85;
    if (isLoose) {
      // Seken topa en yakın iki oyuncu koşar
      final near = [...players]..sort((a, b) => (a.pos - loose).distance.compareTo((b.pos - loose).distance));
      target = near.indexOf(p) < 2 ? loose : _spotWorld(p.team, p.home, attacking: p.team == attack);
    } else if (attacking) {
      if (owner == p) {
        target = _botCarry(p, dt);
        sp = p.speed;
      } else {
        // Boşluk yarat: yerine koş, hafif salınım
        final s = _spotWorld(p.team, p.home, attacking: true);
        target = s + Offset(sin(time * 0.9 + p.slot) * 0.8, cos(time * 0.7 + p.slot) * 0.5);
      }
    } else {
      // Adam adama savunma: eşindeki rakip ile pota arasına gir
      final man = team(1 - p.team).elementAt(p.slot);
      final h = hoop(1 - p.team);
      final toward = h - man.pos;
      final gap = owner == man ? 1.0 : 1.6;
      target = man.pos + (toward.distance > 0 ? toward / toward.distance * gap : Offset.zero);
      // Bot savunmacı: top sürene yakınsa çalmayı dener, şutta blok
      if (p.team == 1 && !remote && owner == man) {
        if ((p.pos - man.pos).distance < 1.2 && rng.nextDouble() < dt * (0.25 + p.def * 0.05)) _trySteal(p);
      }
    }
    final d = target - p.pos;
    p.vel = d.distance < 0.15 ? Offset.zero : d / d.distance * min(sp, d.distance * 4);
  }

  /// Bot top sürer: potaya yürür; boşsa şut, sıkışınca pas.
  Offset _botCarry(_P p, double dt) {
    final h = hoop(p.team);
    final dist = (p.pos - h).distance;
    final defs = team(1 - p.team).toList()..sort((a, b) => (a.pos - p.pos).distance.compareTo((b.pos - p.pos).distance));
    final press = (defs.first.pos - p.pos).distance;
    final think = rng.nextDouble() < dt * 5;
    if (think && possClock > 0.3) {
      final open = press > 1.6;
      if (dist < 2.2 || (open && dist < _three + 0.6 && rng.nextDouble() < 0.45 + p.atk * 0.04) || (dist < 5.5 && rng.nextDouble() < 0.6) || possClock > 2.8) {
        _shoot(p, timing: 0.62 + rng.nextDouble() * 0.26);
        return p.pos;
      }
      if (press < 0.9 && dist > 5 && rng.nextDouble() < 0.3) {
        _passFrom(p, Offset.zero);
        return p.pos;
      }
    }
    // Savunmacıdan sıyrılarak potaya
    final toH = (h - p.pos) / max(0.01, dist);
    final side = Offset(-toH.dy, toH.dx) * (sin(time * 1.3 + p.slot) * 0.7);
    return p.pos + (toH + side) * 3;
  }

  void _passFrom(_P p, Offset joy) {
    final mates = team(p.team).where((q) => q != p).toList();
    _P? best;
    var bestScore = -1e9;
    for (final q in mates) {
      final d = q.pos - p.pos;
      if (d.distance < 1) continue;
      var s = -d.distance * 0.25;
      if (joy.distance > 0.3) s += (d / d.distance).dx * joy.dx + (d / d.distance).dy * joy.dy * 3;
      // Önü açık mı: savunmacı uzaklığı
      final cover = team(1 - p.team).map((o) => (o.pos - q.pos).distance).reduce(min);
      s += cover * 0.8;
      // Potaya yakın olan biraz daha cazip
      s -= (q.pos - hoop(p.team)).distance * 0.08;
      if (s > bestScore) {
        bestScore = s;
        best = q;
      }
    }
    if (best == null) return;
    final to = best.pos + best.vel * 0.3;
    flight = _Flight(p.pos, to, ((to - p.pos).distance / 14).clamp(0.18, 0.6), target: best);
    owner = null;
    events.add('pass');
  }

  void _shoot(_P p, {required double timing}) {
    final h = hoop(p.team);
    final dist = (p.pos - h).distance;
    final pts = dist > _three ? 3 : 2;
    final dunk = dist < 1.6;
    // İsabet: mesafe, kart hücumu, zamanlama (0.75 ideal) ve savunma baskısı
    final timingK = 1 - ((timing - 0.75).abs() / 0.25).clamp(0.0, 1.0) * 0.55;
    final base = dunk ? 0.8 : (dist < 4 ? 0.66 : (dist < _three ? 0.5 : 0.38));
    final defs = team(1 - p.team).toList();
    final press = defs.map((o) => (o.pos - p.pos).distance).reduce(min);
    final pressK = (press / 2.2).clamp(p.team == 1 && !remote ? 0.6 : 0.42, 1.0);
    var prob = base * (0.7 + p.atk * 0.045) * timingK * pressK;
    // Geride kalan bot biraz toparlanır (maç kopmasın).
    if (p.team == 1 && !remote && score[0] - score[1] >= 8) prob = min(0.9, prob + 0.2);
    // Blok: yakındaki savunmacı zıplıyorsa (insan) ya da bot karar verirse
    for (final o in defs) {
      final close = (o.pos - p.pos).distance < 1.3;
      if (!close) continue;
      final jumping = o.jump > 0 || (o.team == 1 && !remote && rng.nextDouble() < 0.18 + o.def * 0.03);
      if (jumping && rng.nextDouble() < 0.25 + o.def * 0.04 - p.atk * 0.015) {
        _say('BLOK!');
        events.add('block');
        owner = null;
        isLoose = true;
        loose = p.pos;
        looseVel = Offset((rng.nextDouble() - 0.5) * 5, (o.pos.dy - p.pos.dy).sign * 3);
        return;
      }
    }
    final made = rng.nextDouble() < prob.clamp(0.05, 0.95);
    final to = made ? h : h + Offset((rng.nextDouble() - 0.5) * 1.6, (rng.nextDouble() - 0.5) * 1.2);
    flight = _Flight(p.pos, to, dunk ? 0.3 : 0.55 + dist * 0.03, shot: true, made: made, pts: pts);
    owner = null;
    if (dunk) _say('SMAÇ!');
    events.add('shot');
  }

  void _trySteal(_P p, {bool human = false}) {
    if (p.stealCd > 0 || owner == null || owner!.team == p.team) return;
    final o = owner!;
    if ((o.pos - p.pos).distance > (human ? 2.2 : 1.4)) return;
    p.stealCd = human ? 1.2 : 1.0; // art arda basarak top kesin alınmasın
    // İnsan oyuncu için şans yüksek (futboldaki KAP ile aynı his); bot düşük kalır.
    final prob = human
        ? (0.33 + (p.def - o.atk) * 0.05).clamp(0.15, 0.6)
        : (0.1 + p.def * 0.03 - o.atk * 0.018).clamp(0.05, 0.38);
    if (rng.nextDouble() < prob) {
      owner = p;
      attack = p.team;
      possClock = 0;
      _say(p.team == 0 ? L('TOP ÇALINDI!') : 'TOPU KAPTIRDIN');
      events.add('steal');
      _take(p);
    } else if (human) {
      _say('KAÇIRDIN');
    }
  }

  void _ballStep(double dt) {
    final f = flight;
    if (f != null) {
      f.t += dt;
      // Pas yolda kesilebilir
      if (!f.shot) {
        final at = ballPos;
        for (final o in players) {
          if (o.team == f.target!.team) continue;
          if ((o.pos - at).distance < 0.55 && rng.nextDouble() < dt * (1.2 + o.def * 0.25)) {
            flight = null;
            owner = o;
            attack = o.team;
            possClock = 0;
            _say(o.team == 0 ? 'PAS ARASI!' : L('PAS KESİLDİ'));
            _take(o);
            return;
          }
        }
      }
      if (f.t >= f.dur) {
        flight = null;
        if (f.shot) {
          if (f.made) {
            final t = (f.to - hoop(0)).distance < 0.1 ? 0 : 1;
            score[t] += f.pts;
            _say(f.pts == 3 ? L('ÜÇLÜK!') : 'SAYI!');
            events.add(t == 0 ? 'score' : 'concede');
            _tipOff(1 - t);
          } else {
            // Ribaunt: top potadan seker
            isLoose = true;
            loose = f.to;
            final h = f.to.dy < _l / 2 ? 1.0 : -1.0;
            looseVel = Offset((rng.nextDouble() - 0.5) * 4, h * (2 + rng.nextDouble() * 2.5));
            events.add('miss');
          }
        } else {
          owner = f.target;
          attack = f.target!.team;
          _take(f.target!);
        }
      }
      return;
    }
    if (isLoose) {
      loose += looseVel * dt;
      looseVel *= pow(0.12, dt).toDouble();
      loose = Offset(loose.dx.clamp(0.3, _w - 0.3), loose.dy.clamp(0.3, _l - 0.3));
      _P? got;
      var best = 0.75;
      for (final p in players) {
        // Savunma ribauntu avantajı: potanın önünde duran taraf.
        final d = (p.pos - loose).distance - (p.ath + p.def) * 0.015 - (p.team != attack ? 0.25 : 0);
        if (d < best) {
          best = d;
          got = p;
        }
      }
      if (got != null) {
        isLoose = false;
        owner = got;
        if (got.team != attack) possClock = 0;
        attack = got.team;
        _take(got);
        events.add('rebound');
      }
    }
  }
}

// ======================================================================= ekran

class BasketballMatchScreen extends StatefulWidget {
  const BasketballMatchScreen({super.key, required this.me, required this.rival, this.tournament, this.link});
  final MatchTeam me, rival;
  final String? tournament;

  /// Çevrimiçi: iki telefon aynı maçı görür. Maçı host (küçük koltuk)
  /// yönetir; misafir yalnız joystick ve tuş basışlarını yollar.
  final MatchLink? link;

  @override
  State<BasketballMatchScreen> createState() => _BasketballMatchScreenState();
}

class _BasketballMatchScreenState extends State<BasketballMatchScreen> with SingleTickerProviderStateMixin {
  late final _BSim sim = _BSim(widget.me, widget.rival);
  late final GameTicker _ticker = GameTicker(_tick);
  final _audio = MatchAudio();
  Duration _last = Duration.zero;
  Offset _joy = Offset.zero;
  bool _pass = false, _shootDown = false, _shootUp = false, _steal = false, _block = false, _sprint = false;
  bool _ended = false, _floorHit = false;

  // ------------------------------------------------------------ çevrimiçi
  bool _offline = false;

  /// Çevrimiçi maç erken bitti: 'disconnect' ya da 'noshow'.
  String? _cut;
  MatchLink? get _link => _offline ? null : widget.link;
  bool get _guest => _link != null && !_link!.host;
  final _sent = <String, int>{'p': 0, 'd': 0, 'u': 0, 's': 0, 'b': 0};
  final _seen = <String, int>{'p': 0, 'd': 0, 'u': 0, 's': 0, 'b': 0};
  Timer? _net;

  void _openLink() {
    final l = widget.link!;
    sim.remote = l.host;
    if (l.host) sim.controlled2 = sim.players.indexOf(sim.team(1).first);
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
        // Misafirin yönü hostun sahasında terstir.
        l.sendInput({'j': [-_joy.dx, -_joy.dy], 'r': _sprint, ..._sent});
      }
    });
  }

  @override
  void initState() {
    super.initState();
    allowLandscape();
    if (widget.link != null) _openLink();
    _ticker.start();
    _audio.start();
  }

  @override
  void dispose() {
    portraitOnly();
    _net?.cancel();
    widget.link?.close();
    _ticker.dispose();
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
      sim.rSprint = inp['r'] == true;
      bool fresh(String k) {
        final n = (inp[k] as num?)?.toInt() ?? 0;
        if (n <= _seen[k]!) return false;
        _seen[k] = n;
        return true;
      }
      if (fresh('p')) sim.rPass = true;
      if (fresh('d')) sim.rDown = true;
      if (fresh('u')) sim.rUp = true;
      if (fresh('s')) sim.rSteal = true;
      if (fresh('b')) sim.rBlock = true;
    }
    if (_guest) {
      // Misafir hesaplamaz: maçı hosttan alır, basışlarını sayar.
      for (final (k, on) in [('p', _pass), ('d', _shootDown), ('u', _shootUp), ('s', _steal), ('b', _block)]) {
        if (on) _sent[k] = _sent[k]! + 1;
      }
      _pass = _shootDown = _shootUp = _steal = _block = false;
      sim.glide(dt * _pace);
    } else {
      // Sabit adım
      var left = dt * _pace;
      while (left > 0) {
        final s = min(1 / 120, left);
        sim.step(s, _joy, pass: _pass, shootDown: _shootDown, shootUp: _shootUp, steal: _steal, block: _block, sprint: _sprint);
        _pass = _shootDown = _shootUp = _steal = _block = false;
        left -= s;
      }
    }
    for (final e in sim.events) {
      switch (e) {
        case 'score':
          _audio.play('swish', volume: 0.8);
          _audio.play('goal', volume: 0.7);
          HapticFeedback.mediumImpact();
        case 'concede':
          _audio.play('swish', volume: 0.6);
          _audio.play('groan');
        case 'miss':
          _audio.play('rim', volume: 0.7);
        case 'block' || 'steal':
          _audio.play('ooh');
          HapticFeedback.lightImpact();
        case 'shot' || 'pass':
          _audio.play('kick', volume: 0.3);
      }
    }
    sim.events.clear();
    // Top sektirme sesi: top yere değdiği anda (çizimle aynı faz)
    final ph = sin(sim.time * 9);
    final dribbling = sim.owner != null && sim.flight == null && !sim.isLoose && sim.intro <= 0;
    if (dribbling && ph < -0.95 && !_floorHit) _audio.play('dribble', volume: 0.55);
    _floorHit = ph < -0.95;
    final ballY = sim.ballPos.dy;
    _audio.intensity((1 - (min(ballY, _l - ballY) / (_l / 2))).clamp(0.0, 1.0));
    if (sim.over && !_ended) {
      _ended = true;
      _audio.play('buzzer', volume: 0.8);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final mine = sim.attack == 0;
    return Scaffold(
      backgroundColor: const Color(0xFF0E0C12),
      body: Stack(
        children: [
          Positioned.fill(
            child: sportCanvas(context, (t) => _CourtPainter(sim, widget.me.color, widget.rival.color, t), pad.top + 84),
          ),
          // Skor tablosu
          scoreboardAt(context, _scoreboard()),
          nameStripAt(context, _nameStrip()),
          Positioned(
            top: pad.top + 12,
            left: pad.left + 12,
            child: PixelCloseButton(onTap: () => Navigator.pop(context)),
          ),
          if (sim.banner > 0 && sim.bannerText != null)
            Positioned(
              top: pad.top + (isLand(context) ? 74 : 140),
              left: 0,
              right: 0,
              child: Center(
                child: Opacity(
                  opacity: sim.banner.clamp(0.0, 1.0),
                  child: Text(
                    L(sim.bannerText!),
                    style: TextStyle(fontFamily: pixelFont, 
                      fontSize: 27,
                      color: const Color(0xFFFFE15A),
                      shadows: const [Shadow(color: Color(0xFF2A1A04), offset: Offset(3, 3))],
                    ),
                  ),
                ),
              ),
            ),
          // Kontroller
          // Anahtar şart: yazı çıkıp kaybolunca kontroller yeniden kurulup basılı parmak kopmasın.
          Positioned(
            key: const ValueKey('controls'),
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: 212 + pad.bottom,
              padding: EdgeInsets.fromLTRB(14, 10, 14, 8 + pad.bottom),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0x33000000)],
                ),
              ),
              child: sideRow(
                context,
                GameJoystick(size: 150, onChanged: (v) => _joy = landJoy(context, v)),
                SizedBox(
                    width: 206,
                    height: 186,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: mine
                          ? [
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: GameOrb(
                                  label: L('ŞUT'),
                                  sprite: 'basket',
                                  size: 100,
                                  ramp: rampRed,
                                  charge: sim.meter >= 0 ? sim.meter : null,
                                  sweet: true,
                                  onDown: () => _shootDown = true,
                                  onUp: () => _shootUp = true,
                                ),
                              ),
                              Positioned(
                                right: 106,
                                bottom: 0,
                                child: GameOrb(label: L('PAS'), sprite: 'swap', size: 84, ramp: rampBlue, onDown: () => _pass = true),
                              ),
                              Positioned(right: 30, bottom: 108, child: _sprintOrb()),
                            ]
                          : [
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: GameOrb(label: L('BLOK'), sprite: 'palm', size: 100, ramp: rampIndigo, onDown: () => _block = true),
                              ),
                              Positioned(
                                right: 106,
                                bottom: 0,
                                child: GameOrb(label: L('ÇAL'), sprite: 'shield', size: 84, ramp: rampRed, onDown: () => _steal = true),
                              ),
                              Positioned(right: 30, bottom: 108, child: _sprintOrb()),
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
                color: const Color(0xDD0E0C12),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFFFFB13A))),
                      const SizedBox(height: 16),
                      Text(
                        _link?.connected == false ? L('Bağlanılıyor…') : 'Rakip bekleniyor… ${_link?.waitLeft ?? 0} sn',
                        style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                      const SizedBox(height: 6),
                      Text(L('Aynı sahada karşılaşacaksınız'), style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 13, color: Colors.white70)),
                    ],
                  ),
                ),
              ),
            ),
          if (sim.intro > 0 && (_link == null || _link!.started)) Positioned.fill(child: _introView()),
          if (sim.over) Positioned.fill(child: HidePause(child: _endView())),
          if (widget.link != null && (_cut != null || sim.over))
            Positioned.fill(
              child: Builder(builder: (_) {
                final (a, b) = (sim.score[0], sim.score[1]);
                return OnlineVerdict(link: widget.link!, mine: _cut == 'noshow' ? 1 : a, theirs: _cut == 'noshow' ? 0 : b, reason: _cut ?? 'final');
              }),
            ),
        ],
      ),
    );
  }

  Widget _sprintOrb() => GameOrb(
    label: L('KOŞ'),
    sprite: 'bolt',
    size: 64,
    ramp: rampGreen,
    charge: sim.stamina,
    onDown: () => _sprint = true,
    onUp: () => _sprint = false,
  );

  /// Futboldaki gibi isimler üstte: iki takımın kadrosu; kontrol ettiğin sarı,
  /// top kimdeyse yanında top.
  Widget _nameStrip() {
    Widget chip(_P p) {
      final ctl = p == sim.me && p.team == 0;
      final ball = sim.owner == p;
      return Container(
        margin: const EdgeInsets.all(1.5),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: ctl ? const Color(0xFF3A3010) : const Color(0xCC111418),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: ctl ? const Color(0xFFFFE15A) : const Color(0x22FFFFFF)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 3, height: 9, color: p.team == 0 ? widget.me.color : widget.rival.color),
            const SizedBox(width: 3),
            Text(
              shortName(p.item?.name),
              style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 9, fontWeight: FontWeight.w800, height: 1, color: ctl ? const Color(0xFFFFE15A) : Colors.white),
            ),
            if (ball) ...[
              const SizedBox(width: 3),
              Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFFE8772E), shape: BoxShape.circle)),
            ],
          ],
        ),
      );
    }

    return Column(
      children: [
        for (final t in [0, 1]) Wrap(alignment: WrapAlignment.center, children: [for (final p in sim.team(t)) chip(p)]),
      ],
    );
  }

  Widget _scoreboard() {
    final t = max(0, (_matchSeconds - sim.time) / _pace).ceil();
    Widget side(MatchTeam team, int s, bool left) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!left) Text('$s', style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900, fontSize: 26, )),
        if (!left) const SizedBox(width: 10),
        Container(width: 10, height: 26, decoration: BoxDecoration(color: team.color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 104),
          child: Text(
            team.name.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 0.3),
          ),
        ),
        if (left) const SizedBox(width: 10),
        if (left) Text('$s', style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900, fontSize: 26, )),
      ],
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: BoxDecoration(
        color: const Color(0xE60D0D11),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          side(widget.me, sim.score[0], true),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$t', style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900, fontSize: 18, color: Color(0xFFFFB13A))),
                const Text('SN', style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white54)),
              ],
            ),
          ),
          side(widget.rival, sim.score[1], false),
        ],
      ),
    );
  }

  Widget _introView() => Container(
    color: const Color(0x99000000),
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('BASKETBOL', style: TextStyle(fontFamily: pixelFont, fontSize: 27, letterSpacing: 4, color: Color(0xFFFFB13A))),
        const SizedBox(height: 8),
        Text('${widget.me.name}  vs  ${widget.rival.name}', style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 18),
        const Text(
          'Joystick: oyuncunu yönet\nŞUT basılı tut, halka yeşildeyken bırak\nSavunmada ÇAL ve BLOK',
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 13.5, height: 1.5, color: Colors.white70, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );

  Widget _endView() {
    final (a, b) = (sim.score[0], sim.score[1]);
    final win = a > b, draw = a == b;
    return Container(
      color: const Color(0xCC000000),
      alignment: Alignment.center,
      child: PixelCard(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            draw ? L('BERABERE') : (win ? L('KAZANDIN!') : L('KAYBETTİN')),
            style: TextStyle(fontFamily: pixelFont, 
              fontSize: 28,
              letterSpacing: 2,
              color: win ? const Color(0xFFFFE15A) : Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          Text('$a - $b', style: TextStyle(fontFamily: pixelFont, fontSize: 37, )),
          const SizedBox(height: 24),
          PixelButton(width: 240, label: trUpper(widget.tournament != null ? L('Devam') : L('Bitir')), onTap: () => Navigator.pop(context, (a, b))),
        ],
      )),
    );
  }
}

/// Yuvarlak piksel tuş (futboldakiyle aynı aile). [sweet]: şut halkasında
/// ideal bırakma bölgesini yeşil gösterir.
// ======================================================================= saha

class _CourtPainter extends CustomPainter {
  _CourtPainter(this.sim, this.c0, this.c1, this.top);
  final double top;
  final _BSim sim;
  final Color c0, c1;

  @override
  void paint(Canvas canvas, Size size) =>
      view3dOn ? _paintRaw(canvas, size) : paintMatte(canvas, size, () => _paintRaw(canvas, size));

  // ---------------------------------------------------------------- 3 boyut
  /// 1 metre = kaç saha birimi (saha 40 x 60'lık stadyuma ortalanır).
  static const _k = 60 / (_l + 1.2);
  static Offset _f(Offset p) => const Offset(20, 30) + (p - const Offset(_w / 2, _l / 2)) * _k;
  static const _rimZ = 7.7;
  static ui.Picture? _court;

  void _paint3d(Canvas canvas, Size size) {
    final cam = sim.rig.broadcast(size, target: _f(sim.ballPos), span: 35, landSpan: 72, follow: const Offset(0.45, 0.6), pitch: 0.62, zoom: sim.banner > 0 ? 1.1 : 1);
    paintStadium3d(canvas, size, cam, c0: c0, c1: c1, time: sim.time, surface: const Color(0xFF5A2C16), excite: sim.banner > 0 ? 1.0 : 0.0, crowd: CrowdStyle.arena, stand: const Color(0xFF33222C), indoor: true);
    if (_court == null || _courtKey != (c0, c1)) {
      final rec = ui.PictureRecorder();
      _ground(Canvas(rec), _k * groundRes, (p) => _f(p) * groundRes);
      _court = rec.endRecording();
      _courtKey = (c0, c1);
    }
    cam.onGround(canvas, () => canvas.drawPicture(_court!));

    final list = DepthList(cam);
    Sideline3d(canvas, cam, list, time: sim.time, c0: c0, c1: c1, excite: sim.banner > 0).build(SideScene.basket, play: Rect.fromPoints(_f(Offset.zero), _f(const Offset(_w, _l))));
    for (final p in sim.players) {
      final a = _figure(canvas, cam, p);
      list.add(_f(p.pos), () => _man(canvas, cam, p, a));
    }
    for (final top in [true, false]) {
      list.add(_f(Offset(_w / 2, top ? _hoopY : _l - _hoopY)), () => _hoop3d(canvas, cam, top));
    }
    if (!_held) {
      final g = _f(sim.ballPos);
      list.add(g, () => _ball3d(canvas, cam, g), bias: -0.2);
    }
    list.paint();
    spotBeams(canvas, size, cam, const Offset(20, 30));
    paintVignette3d(canvas, size);
  }

  static (Color, Color)? _courtKey;

  /// Topun yarıçapı (saha birimi).
  static const _ballR = 0.42;
  bool get _held => sim.owner != null && sim.flight == null && !sim.isLoose;

  /// Uçan top: elden çıkar, çembere ya da arkadaşının ellerine gider; sonra
  /// potadan yere düşer. Oyuncuların içinden geçmez.
  void _ball3d(Canvas canvas, Cam3D cam, Offset g) {
    final f = sim.flight;
    var b = (g.dx, g.dy, sim.viewZ);
    if (f != null) {
      final k = (f.t / f.dur).clamp(0.0, 1.0), way = _f(f.to) - _f(f.from), len = way.distance, d = len < 0.01 ? Offset.zero : way / len;
      final lay = f.shot && (f.to - f.from).distance < 2.6;
      final z0 = f.shot ? (lay ? 5.2 : 6.3) : 3.75, to = f.shot ? _rimZ : 3.65;
      sim.viewZ = z0 + (to - z0) * k + sin(k * pi) * (f.shot ? 1.2 + (f.to - f.from).distance * 0.35 : 0.6);
      // Top oyuncunun ortasından değil, uzattığı ellerinden çıkar
      final lead = min(f.shot ? 1.1 : 1.8, len * 0.4), q = g + d * (lead * (1 - k) - (f.shot ? 0 : lead * k));
      b = (q.dx, q.dy, sim.viewZ);
    } else {
      sim.viewZ += (_ballR - sim.viewZ) * CamRig.ease(0.16);
      b = (g.dx, g.dy, sim.viewZ);
    }
    for (final p in sim.players) {
      final w = AthleteMotion.of(p).world;
      if (w != null && (Offset(w[0].$1, w[0].$2) - Offset(b.$1, b.$2)).distance < 2.4) b = clearBall(b, _ballR, w, athleteK, flat: b.$3 < 1);
    }
    _ballShade(canvas, cam, b);
    _ballAt3(canvas, cam, b);
  }

  void _ballShade(Canvas canvas, Cam3D cam, V3 b) {
    final g = Offset(b.$1, b.$2), u = cam.scaleAt(g);
    canvas.drawOval(Rect.fromCenter(center: cam.at(g), width: u * (0.8 + b.$3 * 0.05), height: u * 0.45), Paint()..color = const Color(0x55000000));
  }

  void _ballAt3(Canvas canvas, Cam3D cam, V3 b) {
    final g = Offset(b.$1, b.$2), z = b.$3;
    final c = cam.at(g, z), br = cam.scaleAt(g, z) * _ballR;
    ballSeen = cam.at(g, z);
    canvas.drawCircle(c, br + max(0.8, br * 0.1), Paint()..color = const Color(0xFF3A1A08));
    canvas.drawCircle(c, br, Paint()..color = const Color(0xFFE8731F));
    canvas.drawCircle(c - Offset(br * 0.3, br * 0.35), br * 0.3, Paint()..color = const Color(0x66FFD9B0));
    final seam = Paint()
      ..color = const Color(0xFF3A1A08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(0.8, br * 0.12);
    canvas.drawLine(c - Offset(br, 0), c + Offset(br, 0), seam);
    canvas.drawArc(Rect.fromCircle(center: c - Offset(br * 1.1, 0), radius: br), -0.9, 1.8, false, seam);
    canvas.drawArc(Rect.fromCircle(center: c + Offset(br * 1.1, 0), radius: br), pi - 0.9, 1.8, false, seam);
  }

  /// Pota: pedli dikme, konsol, cam panya, turuncu çember ve file.
  void _hoop3d(Canvas canvas, Cam3D cam, bool top) {
    final dir = top ? 1.0 : -1.0;
    final h = _f(Offset(_w / 2, top ? _hoopY : _l - _hoopY));
    final by = h.dy - dir * 1.0; // panya düzlemi
    final py = h.dy - dir * 4.6; // dikme
    void stem() {
      final m = Mesh3D(cam);
      m.box(Rect.fromCenter(center: Offset(h.dx, py), width: 1.8, height: 1.6), 0, 3.4, const Color(0xFF1F4FD1));
      m.box(Rect.fromCenter(center: Offset(h.dx, py), width: 0.7, height: 0.7), 3.4, _rimZ + 1.6, const Color(0xFF3A404C));
      m.box(Rect.fromLTRB(h.dx - 0.25, min(py, by), h.dx + 0.25, max(py, by)), _rimZ + 0.9, _rimZ + 1.5, const Color(0xFF3A404C));
      m.flush(canvas);
    }

    void board() {
      canvas.save();
      // Panya yazı düzlemi: x sağa, y aşağı
      canvas.transform(cam.plane((h.dx - 2.3, by, _rimZ + 3.0), (0.1, 0, 0), (0, 0, -0.1)));
      const r = Rect.fromLTWH(0, 0, 46, 34);
      canvas.drawRect(r, Paint()..color = const Color(0x88DDEFFF));
      canvas.drawPath(
        Path()
          ..moveTo(4, 34)
          ..lineTo(20, 0)
          ..lineTo(28, 0)
          ..lineTo(12, 34)
          ..close(),
        Paint()..color = const Color(0x33FFFFFF),
      );
      canvas.drawRect(r, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 2.4);
      canvas.drawRect(const Rect.fromLTWH(15, 13, 16, 14), Paint()..color = const Color(0xFFD7262E)..style = PaintingStyle.stroke..strokeWidth = 2);
      canvas.restore();
    }

    void rim() {
      const n = 14, rr = 0.95;
      final net = Paint()
        ..color = const Color(0xCCFFFFFF)
        ..strokeWidth = max(0.8, cam.scaleAt(h) * 0.07);
      Offset ring(double i, double r, double z) => cam.at(h + Offset(cos(i * 2 * pi / n), sin(i * 2 * pi / n)) * r, z);
      for (var i = 0; i < n; i++) {
        for (final d in [-0.5, 0.5]) {
          canvas.drawLine(ring(i + 0.0, rr, _rimZ), ring(i + d, rr * 0.75, _rimZ - 0.8), net);
          canvas.drawLine(ring(i + d, rr * 0.75, _rimZ - 0.8), ring(i + 0.0, rr * 0.55, _rimZ - 1.6), net);
        }
      }
      line3d(canvas, cam, Offset(h.dx, by), _rimZ, Offset(h.dx, h.dy - dir * rr), _rimZ, 0.35, const Color(0xFFB8420E));
      final path = Path()..addPolygon([for (var i = 0; i < 24; i++) ring(i * n / 24, rr, _rimZ)], true);
      final w = cam.scaleAt(h, _rimZ);
      canvas.drawPath(path, Paint()..color = const Color(0xFF7A2A06)..style = PaintingStyle.stroke..strokeWidth = w * 0.34);
      canvas.drawPath(path, Paint()..color = const Color(0xFFFF6A1A)..style = PaintingStyle.stroke..strokeWidth = w * 0.2);
    }

    canvas.drawOval(Rect.fromCenter(center: cam.at(h), width: cam.scaleAt(h) * 2.4, height: cam.scaleAt(h) * 1.2), Paint()..color = const Color(0x33000000));
    // Kameraya göre arkadaki parça önce
    if (cam.depthXY(h.dx, py) >= cam.depth(h)) {
      stem();
      board();
      rim();
    } else {
      rim();
      board();
      stem();
    }
  }

  void _paintRaw(Canvas canvas, Size size) {
    if (view3dOn) return _paint3d(canvas, size);
    // Stadyum futboldakinin birebir aynısı; basketbol sahası onun içine sığar.
    final (field, fu) = paintFootballStadium(
      canvas,
      size,
      c0: c0,
      c1: c1,
      time: sim.time,
      surface: const Color(0xFF5A2C16),
      excite: sim.banner > 0 ? 1.0 : 0.0,
      crowd: CrowdStyle.arena,
      stand: const Color(0xFF1E1218),
    );
    _u = fu;
    final s = min(field.width / (_w + 1.2), field.height / (_l + 1.2));
    final o = Offset(field.center.dx - _w * s / 2, field.center.dy - _l * s / 2);
    Offset w2s(Offset p) => o + p * s;
    _ground(canvas, s, w2s);
    for (final top in [true, false]) {
      _hoop2d(canvas, s, w2s, top);
    }

    // Oyuncular (yukarıdakiler önce)
    final ps = [...sim.players]..sort((a, b) => a.pos.dy.compareTo(b.pos.dy));
    // İsim etiketleri en sonda, çakışanlar kaydırılarak çizilir.
    for (final p in ps) {
      final at = w2s(p.pos);
      upright(canvas, at, () {
        final cam = flatCam3d(_f(p.pos), at, _u, land: sportLand), a = _figure(canvas, cam, p);
        _man(canvas, cam, p, a);
      });
    }
    _ballAndRest(canvas, size, s, w2s);
  }

  /// Parke ve çizgiler (3 boyutta yere serilir).
  void _ground(Canvas canvas, double s, Offset Function(Offset) w2s) {
    final o = w2s(Offset.zero);
    final court = Rect.fromLTWH(o.dx, o.dy, _w * s, _l * s);
    canvas.drawRect(court, Paint()..color = const Color(0xFFD39A5B));
    for (var x = 0.0; x < _w; x += 0.75) {
      canvas.drawRect(
        Rect.fromLTWH(o.dx + x * s, o.dy, s * 0.06, _l * s),
        Paint()..color = const Color(0xFFBF8549).withValues(alpha: 0.6),
      );
    }
    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.5, s * 0.07);
    canvas.drawRect(court, line);
    canvas.drawLine(w2s(const Offset(0, _l / 2)), w2s(const Offset(_w, _l / 2)), line);
    canvas.drawCircle(w2s(const Offset(_w / 2, _l / 2)), 1.8 * s, line);
    canvas.drawCircle(w2s(const Offset(_w / 2, _l / 2)), 1.8 * s, Paint()..color = const Color(0x33FFFFFF));
    for (final top in [true, false]) {
      final hy = top ? _hoopY : _l - _hoopY;
      final dir = top ? 1.0 : -1.0;
      // Boya alanı
      final key = Rect.fromPoints(w2s(Offset(_w / 2 - 2.45, top ? 0 : _l)), w2s(Offset(_w / 2 + 2.45, top ? 5.8 : _l - 5.8)));
      canvas.drawRect(key, Paint()..color = (top ? c1 : c0).withValues(alpha: 0.35));
      canvas.drawRect(key, line);
      canvas.drawCircle(w2s(Offset(_w / 2, top ? 5.8 : _l - 5.8)), 1.8 * s, line);
      // Üçlük çizgisi: yan düz kısımlar + yay
      final hc = w2s(Offset(_w / 2, hy));
      canvas.drawLine(w2s(Offset(0.9, top ? 0 : _l)), w2s(Offset(0.9, hy + dir * 2.9)), line);
      canvas.drawLine(w2s(Offset(_w - 0.9, top ? 0 : _l)), w2s(Offset(_w - 0.9, hy + dir * 2.9)), line);
      final a0 = asin(((_w / 2 - 0.9) / _three).clamp(-1.0, 1.0));
      canvas.drawArc(
        Rect.fromCircle(center: hc, radius: _three * s),
        top ? pi / 2 - a0 : -pi / 2 - a0,
        a0 * 2,
        false,
        line,
      );
    }
  }

  void _hoop2d(Canvas canvas, double s, Offset Function(Offset) w2s, bool top) {
      final hy = top ? _hoopY : _l - _hoopY;
      final dir = top ? 1.0 : -1.0;
      final hc = w2s(Offset(_w / 2, hy));
      // Pota: dikme + koruma pedi, cam panya (beyaz çerçeve, kırmızı kare),
      // turuncu çember ve file.
      final px = s;
      final pole = w2s(Offset(_w / 2, top ? -0.9 : _l + 0.9));
      final boardC = w2s(Offset(_w / 2, hy - dir * 0.45));
      canvas.drawRect(Rect.fromPoints(pole - Offset(px * 0.16, 0), boardC + Offset(px * 0.16, 0)), Paint()..color = const Color(0xFF2B2F38));
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: pole, width: px * 0.9, height: px * 0.6), Radius.circular(px * 0.12)),
        Paint()..color = const Color(0xFF1F4FD1),
      );
      // Panya: gölge, cam, çerçeve, hedef kare
      final board = Rect.fromCenter(center: boardC, width: 2.2 * px, height: px * 0.42);
      canvas.drawRect(board.shift(Offset(px * 0.08, px * 0.1)), Paint()..color = const Color(0x55000000));
      canvas.drawRect(board, Paint()..color = const Color(0xCCDDEFFF));
      canvas.drawRect(Rect.fromLTWH(board.left, board.top, board.width * 0.45, board.height * 0.35), Paint()..color = const Color(0x88FFFFFF));
      canvas.drawRect(board, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = max(1.5, px * 0.07));
      canvas.drawRect(
        Rect.fromCenter(center: boardC, width: px * 0.75, height: px * 0.26),
        Paint()..color = const Color(0xFFD7262E)..style = PaintingStyle.stroke..strokeWidth = max(1.2, px * 0.05),
      );
      // Çemberi panyaya bağlayan demir
      canvas.drawLine(boardC, hc, Paint()..color = const Color(0xFFE0571A)..strokeWidth = max(1.5, px * 0.08));
      // File: çemberden aşağı daralan ağ
      final net = Paint()
        ..color = const Color(0xDDFFFFFF)
        ..strokeWidth = max(0.8, px * 0.035);
      final rimR = 0.42 * px, low = hc + Offset(0, rimR * 0.9), lowR = rimR * 0.55;
      for (var k = 0; k < 8; k++) {
        final a = pi * k / 7;
        final up = hc + Offset(cos(a) * rimR, sin(a) * rimR * 0.85);
        final dn = low + Offset(cos(a + 0.35) * lowR, sin(a + 0.35) * lowR * 0.6);
        canvas.drawLine(up, dn, net);
        final dn2 = low + Offset(cos(a - 0.35) * lowR, sin(a - 0.35) * lowR * 0.6);
        canvas.drawLine(up, dn2, net);
      }
      canvas.drawOval(Rect.fromCenter(center: low, width: lowR * 2, height: lowR * 1.2), net..style = PaintingStyle.stroke);
      // Çember: koyu kontur, turuncu, parlak üst
      canvas.drawCircle(hc, rimR, Paint()..color = const Color(0xFF7A2A06)..style = PaintingStyle.stroke..strokeWidth = max(3, px * 0.15));
      canvas.drawCircle(hc, rimR, Paint()..color = const Color(0xFFFF6A1A)..style = PaintingStyle.stroke..strokeWidth = max(2, px * 0.09));
      canvas.drawArc(Rect.fromCircle(center: hc, radius: rimR), pi * 1.1, pi * 0.6, false,
          Paint()..color = const Color(0xFFFFB98A)..style = PaintingStyle.stroke..strokeWidth = max(1, px * 0.04));
  }

  /// Futbol ölçeği: oyuncular futboldakiyle aynı boyda çizilir.
  double _u = 1;

  /// Topun, elinde tutanın eline göre dünyadaki yeri.
  V3? _inHand;

  /// Oyuncunun duruşu: sürme, şut, turnike, blok, savunma.
  AthletePainter _figure(Canvas canvas, Cam3D cam, _P p) {
    const k = athleteK;
    final at = _f(p.pos), ball = _f(sim.ballPos), own = sim.owner, t = sim.time + p.slot * 0.7 + p.team * 2;
    final has = own == p && sim.flight == null && !sim.isLoose;
    final hoop = _f(_BSim.hoop(p.team));
    final guard = own != null && own.team != p.team;
    final charge = has ? (p == sim.me ? sim.meter : (sim.remote && p == sim.me2 ? sim.meter2 : -1.0)) : -1.0;
    final m = AthleteMotion.of(p)..tick(at, look: has ? hoop - at : ball - at, strafe: guard || charge >= 0);
    // Topu elinden çıkardı: şut mu, pas mı?
    if (m.flag && !has) {
      final f = sim.flight;
      if (f != null && f.shot) {
        m.start((f.to - f.from).distance < 2.6 ? 'turnike' : 'sut');
      } else if (f != null) {
        m.start('pas');
      }
    }
    m.flag = has;

    final q = guard ? Pose.ready(t, low: 0.15, wide: 0.27) : Pose.idle(t);
    q.run(m.phase, m.speed);
    q
      ..headTurn = m.headTo((has ? hoop : ball) - at)
      ..bend += (m.turn * 1.6).clamp(-0.25, 0.25);
    if (guard && m.speed < 2.4) {
      final close = (own.pos - p.pos).distance < 3;
      q.hands = [(-0.5, 0.34, close ? 1.5 + sin(t * 9) * 0.08 : 1.12), (0.5, 0.34, close ? 1.3 - sin(t * 9) * 0.08 : 1.12)];
    }
    final shot = m.at('sut', 0.75), lay = m.at('turnike', 0.7), pass = m.at('pas', 0.35);
    final bounce = cos(sim.time * 4.5).abs(); // 0 yerde, 1 elde: yere vurup seker
    if (p.jump > 0) {
      q
        ..lift = sin(p.jump / 0.45 * pi) * 0.6
        ..lean = -0.04
        ..hands = [(-0.16, 0.24, 2.05), (0.16, 0.28, 2.1)]
        ..feet = [(-0.12, -0.1, 0.1), (0.12, -0.16, 0.14)];
    } else if (shot >= 0) {
      // Sıçrayarak şut: bilek topun arkasından düşer
      q
        ..lift = sin(pi * min(1, shot * 1.15)) * 0.42
        ..lean = -0.03
        ..twist = 0.16
        ..hands = [(-0.12, 0.3, 1.86 - 0.5 * ease01((shot - 0.5) * 2)), (0.12, 0.36 + 0.1 * min(1, shot * 4), 2.06 - 0.6 * ease01((shot - 0.6) * 2.5))]
        ..feet = [(-0.12, -0.04, 0.08), (0.12, -0.08, 0.1)];
    } else if (lay >= 0) {
      // Turnike / smaç: tek ayakla yükselir, eli çembere uzanır
      final e = sin(pi * min(1, lay * 1.05));
      q
        ..lift = e * 0.85
        ..lean = 0.1
        ..twist = 0.5 * e
        ..hands = [(-0.42, 0.3, 1.25), (0.1, 0.42, 1.2 + 0.95 * e)]
        ..feet = [(-0.1, -0.24, 0.12), (0.12, 0.28, 0.07 + 0.5 * e)];
    } else if (pass >= 0) {
      final e = 1 - ease01((pass - 0.4) / 0.6);
      q
        ..mix(0, (-0.1, 0.62, 1.34), e)
        ..mix(1, (0.1, 0.62, 1.34), e)
        ..lean += 0.14 * e;
    } else if (charge >= 0) {
      // Şuta kurulur: çömelir, top alnına çıkar
      final e = ease01(charge * 2.4);
      q
        ..pz -= 0.2 * e * (1 - charge * 0.4)
        ..lean = 0.14
        ..hands = [vMix((-0.2, 0.42, 1.16), (-0.2, 0.46, 1.66), e), vMix((0.2, 0.42, 1.16), (0.2, 0.46, 1.66), e)];
    } else if (has) {
      q
        ..pz -= 0.07
        ..lean += 0.12
        ..mix(0, (-0.42, 0.34, 1.12), 0.8)
        ..hands[1] = (0.46, 0.42, 0.84 + bounce * 0.24);
    } else if (sim.flight != null && !sim.flight!.shot && sim.flight!.target == p) {
      q.hands = [(-0.2, 0.52, 1.3), (0.2, 0.52, 1.3)]; // pası karşılar
    } else if (own != null && own.team == p.team && m.speed < 0.8 && (own.pos - p.pos).distance < 9) {
      q.hands = [(-0.26, 0.36, 1.3), (0.26, 0.36, 1.32)]; // pas ister
    }

    final j = m.ease(q.build(), shot >= 0 || lay >= 0 || p.jump > 0 || has ? 0.6 : 0.42).toList();
    if (has) {
      const r = _ballR / k;
      if (charge >= 0) {
        _inHand = holdBoth(j, vMul(vAdd(j[Joint.ha], j[Joint.ha + 1]), 0.5), r);
      } else {
        // Sürme: top avucun altından yere vurup döner, bacağa girmez
        final h = j[Joint.ha + 1], top = h.$3 - r - 0.045;
        final b = clearBall((h.$1, h.$2, r + max(0.0, top - r) * bounce), r, j, 1, flat: true);
        if (bounce > 0.8) palm(j, 1, b, r, const (0, -0.1, 1));
        _inHand = b;
      }
      _inHand = m.out(_inHand!, at);
    }
    final color = p.team == 0 ? c0 : c1;
    final a = AthletePainter(
      canvas,
      cam,
      j,
      AthleteLook(
        name: p.item?.name ?? '${p.team}${p.slot}',
        kit: Kit.plain(color),
        shorts: Color.lerp(color, Colors.black, 0.3),
        socks: Colors.white,
        shoes: const Color(0xFFF1F2F5),
        sleeveless: true,
        number: '${athleteNumber(p.name) ?? (p.slot * 7 + 4 + p.team * 3) % 99}',
        bulk: 0.98 + (p.def - 5) * 0.012,
      ),
      at,
      m.fwd,
      0,
      k,
    );
    m.world = a.w;
    return a;
  }

  void _man(Canvas canvas, Cam3D cam, _P p, AthletePainter a) {
    final at = _f(p.pos);
    if (p == sim.me) athleteRing(canvas, cam, at, const Color(0xFFFFE9A8));
    final b = _held && sim.owner == p ? _inHand : null;
    a.ground();
    if (b != null) {
      sim.viewZ = b.$3;
      _ballShade(canvas, cam, b);
    }
    a.paint(extra: [if (b != null) (cam.depthXY(b.$1, b.$2, b.$3), () => _ballAt3(canvas, cam, b))]);
    if (p == sim.me) athleteArrow(canvas, a.s[Joint.head] - Offset(0, a.u * 0.44), a.u);
  }

  void _ballAndRest(Canvas canvas, Size size, double s, Offset Function(Offset) w2s) {
    // Top: sahibi varsa elinin altında sektirilir
    final own = sim.owner;
    if (own != null && sim.flight == null && !sim.isLoose) return; // oyuncuyla birlikte çizildi
    _looseBall(canvas, s, w2s);
  }

  void _looseBall(Canvas canvas, double s, Offset Function(Offset) w2s) {
    final bp = w2s(sim.ballPos);
    final h = sim.ballHeight;
    final br = s * (0.26 + h * 0.18);
    final lifted = bp - Offset(0, h * s * 2.4 + (sim.owner != null ? s * 0.1 : 0));
    canvas.drawOval(Rect.fromCenter(center: bp + Offset(0, s * 0.2), width: br * 1.6, height: br * 0.7), Paint()..color = const Color(0x66000000));
    canvas.drawCircle(lifted, br + 1.2, Paint()..color = const Color(0xFF3A1A08));
    canvas.drawCircle(lifted, br, Paint()..color = const Color(0xFFE8731F));
    canvas.drawLine(lifted - Offset(br, 0), lifted + Offset(br, 0), Paint()..color = const Color(0xFF3A1A08)..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

/// Testler için: tüm maçı ekransız oynatır. [play] ise "insan" oyuncu potaya
/// yürür, yakınken şut atar, savunmada topa koşup çalmayı dener.
final debugTally = <String, int>{};

@visibleForTesting
(int, int) debugBasketballRun(MatchTeam a, MatchTeam b, {required bool play, int seed = 7}) {
  final s = _BSim(a, b, seed: seed);
  var charging = 0.0;
  var guard = 0;
  while (!s.over && guard++ < 200000) {
    var joy = Offset.zero;
    var down = false, up = false, steal = false;
    if (play) {
      final m = s.me;
      if (s.owner == m) {
        final h = _BSim.hoop(0);
        final d = h - m.pos;
        joy = d.distance > 0 ? d / d.distance : Offset.zero;
        if (d.distance < 2.5 || charging > 0) {
          if (charging == 0) down = true;
          charging += 1 / 120;
          if (charging > 0.65) {
            up = true;
            charging = 0;
          }
        }
      } else {
        // Top ile kendi potası arasında, 1.6 m mesafede durur.
        final own = _BSim.hoop(1);
        final b = s.ballPos;
        final toward = own - b;
        final spot = b + (toward.distance > 0 ? toward / toward.distance * 1.6 : Offset.zero);
        final d = (s.isLoose && (b - m.pos).distance < 4 ? b : spot) - m.pos;
        joy = d.distance > 0.3 ? d / d.distance : Offset.zero;
        steal = d.distance < 1.2 && s.rng.nextDouble() < 0.02; // insan: arada bir dener
      }
    }
    final att = s.attack;
    s.step(1 / 120, joy, shootDown: down, shootUp: up, steal: steal);
    for (final e in s.events) {
      debugTally['$att:$e'] = (debugTally['$att:$e'] ?? 0) + 1;
    }
    s.events.clear();
  }
  return (s.score[0], s.score[1]);
}

/// Test: çevrimiçi basket. İki taraf da potaya koşup şut atar; misafirin
/// girdisi çevrilerek hosta gider. (hostun skoru, misafirin gördüğü skor)
@visibleForTesting
((int, int), (int, int)) debugBasketballOnline(MatchTeam a, MatchTeam b, {bool play = true, int seed = 7}) {
  final host = _BSim(a, b, seed: seed)..remote = true;
  host.controlled2 = host.players.indexOf(host.team(1).first);
  final guest = _BSim(b, a, seed: seed + 3);
  guest.apply(host.snapshot());
  // Basit pilot: top bendeyse potaya koş, yakınsa şut; değilse topa koş, çal.
  (Offset, bool, bool, bool) pilot(_BSim s, _P m, double charge) {
    if (s.owner == m) {
      final d = _BSim.hoop(0) - m.pos;
      final near = d.distance < 2.5;
      return (d / max(0.01, d.distance), near && charge == 0, near && charge > 0.65, false);
    }
    // Top ile kendi potası arasında, 1.6 m mesafede durur.
    final b = s.ballPos, toward = _BSim.hoop(1) - b;
    final spot = b + (toward.distance > 0 ? toward / toward.distance * 1.6 : Offset.zero);
    final d = (s.isLoose && (b - m.pos).distance < 4 ? b : spot) - m.pos;
    return (d.distance > 0.3 ? d / d.distance : Offset.zero, false, false, d.distance < 1.2);
  }
  var hc = 0.0, gc = 0.0;
  var guard = 0;
  while (!host.over && guard++ < 200000) {
    final (hj, hd, hu, hs) = pilot(host, host.me, hc);
    hc = hu ? 0 : (hd || hc > 0 ? hc + 1 / 120 : 0);
    if (play) {
      final (gj, gd, gu, gs) = pilot(guest, guest.me, gc);
      gc = gu ? 0 : (gd || gc > 0 ? gc + 1 / 120 : 0);
      host.rJoy = Offset(-gj.dx, -gj.dy);
      host.rDown = gd;
      host.rUp = gu;
      host.rSteal = gs && host.rng.nextDouble() < 0.02;
    }
    host.step(1 / 120, hj, shootDown: hd, shootUp: hu, steal: hs && host.rng.nextDouble() < 0.02);
    host.events.clear();
    guest.apply(host.snapshot());
    guest.events.clear();
  }
  return ((host.score[0], host.score[1]), (guest.score[0], guest.score[1]));
}

/// Test: çevrimiçi savunmada top iki savunmacının arasında gidip gelirken
/// misafirin kontrolü 3 saniyede kaç kez oyuncu değiştirir.
@visibleForTesting
int debugGuestSwitches(MatchTeam a, MatchTeam b) {
  final s = _BSim(a, b)
    ..remote = true
    ..intro = 0
    ..attack = 0;
  var last = s.controlled2, n = 0;
  final own = s.team(0).first;
  for (var i = 0; i < 360; i++) {
    s
      ..attack = 0
      ..flight = null
      ..isLoose = false
      ..owner = own;
    own.pos = Offset(_w / 2 + sin(i / 120 * pi * 4) * _w * 0.35, 8);
    s.step(1 / 120, Offset.zero);
    if (s.controlled2 != last) n++;
    last = s.controlled2;
  }
  return n;
}
