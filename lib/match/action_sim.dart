import 'dart:math';

import 'package:flutter/material.dart';

import '../core/models.dart';
import '../widgets/joy_settings.dart';
import 'football_match.dart' show MatchTeam;

/// Kendi oyunu olan olimpik dallar. Hepsi aynı çatıyı kullanır (sporcular,
/// kontroller, çevrimiçi durum) ama her dalın kuralı ayrıdır.
enum ActSport {
  surf('SÖRF', 4, 45, 'Dalgada kal, figürle puan topla.', 'Joystick ile dalgada yukarı aşağı kay: hız toplarsın.\nTepeye çıkınca FİGÜR. Köpüğe yakın kal ama yakalanma.'),
  skate('KAYKAY', 4, 45, 'Rampada en yüksek puan kazanır.', 'Rampanın dibinde POMPA: hızlan ve yüksel.\nHavada DÖN\'e basılı tut, tahta düzken bırak.'),
  horse('BİNİCİLİK', 4, 0, 'Engelleri devirmeden en hızlı tur.', 'Joystick yukarı hızlı, aşağı yavaş.\nEngele gelince ZIPLA. Her devrilen engel +4 saniye.'),
  sail('YELKEN', 8, 0, 'Şamandıraları sırayla dön, önce bitir.', 'Joystick ile dümen tut. Rüzgâra karşı düz gidilmez, çapraz git.\nASIL kısa süre hızlandırır.'),
  pentathlon('MODERN PENTATLON', 8, 0, 'Eskrim, yüzme, binicilik, atış ve koşu.', 'Eskrim: ŞİMDİ yazınca vur. Yüzme ve koşu: sırayla bas.\nBinicilik: engelde bas. Atış: ibre yeşildeyken bas.'),
  climb('SPOR TIRMANIŞ', 8, 0, 'Duvarın tepesine ilk varan kazanır.', 'Parlayan tutamak soldaysa SOL, sağdaysa SAĞ.\nSarı tutamakta SIÇRA. Yanlış basarsan kayarsın.'),
  triathlon('TRİATLON', 8, 0, 'Yüz, pedal çevir, koş.', 'İki tuşa sırayla bas: yüzmede sakin, bisiklet ve koşuda hızlı.\nAlan değişince DEĞİŞTİR. Sonda ATAK.'),
  snowboard('SNOWBOARD', 8, 0, 'Kapılardan geç, rampada figür yap.', 'Joystick ile sağa sola kay, kapıların arasından geç.\nRampada FİGÜR: iniş sonrası hızlanırsın.'),
  skijump('KAYAKLA ATLAMA', 4, 0, 'İki atlayışta en çok puan kazanır.', 'Rampanın ucunda SIÇRA.\nHavada joystick ile ibreyi ortada tut, yere yakın İNİŞ.');

  const ActSport(this.title, this.count, this.limit, this.sub, this.how);
  final String title, sub, how;

  /// Sporcu sayısı (iki takım toplamı) ve puanlı dallarda süre.
  final int count, limit;

  /// Süreyle değil puanla sıralanan dallar.
  bool get judged => this == surf || this == skate || this == skijump;

  /// Joystick'li mi, iki tuşla ritim mi?
  bool get joystick => this == surf || this == horse || this == sail || this == snowboard || this == skijump;

  static ActSport? of(String? key) => values.where((s) => s.name == key).firstOrNull;
}

/// Bir sporcunun o anki kontrolü. [l] [m] [r] bu adımda basılan tuş sayısı.
/// [joy] yelkende sahadaki yön; diğerlerinde x sağ, y aşağı.
class Ctl {
  Ctl({this.joy = Offset.zero, this.l = 0, this.m = 0, this.r = 0, this.held = false});
  Offset joy;
  int l, m, r;

  /// Sağ tuş basılı mı?
  bool held;
}

class ActP {
  ActP(this.team, this.item, this.lane) {
    final v = item?.scores.values.toList() ?? const <int>[];
    skill = v.isEmpty ? 5 : v.fold(0, (a, b) => a + b) / v.length;
  }
  final int team, lane;
  final Item? item;
  late final double skill;
  bool human = false, remote = false;

  /// Yol, yanal kayma, hız, yön, yükseklik ve dala göre anlamı değişen sayaçlar.
  double d = 0, lat = 0, v = 0, h = -pi / 2, z = 0, u = 0, w = 0, e = 1, f = 0;
  double since = 9, trip = 0, t1 = 0, t2 = 0, boost = 0, score = 0, stride = 0, msgT = 0;
  Offset p = Offset.zero;
  int foot = -1, stage = 0, n = 0, miss = 0;
  double? finish;
  String msg = '';

  /// Bot kararı (gönderilmez).
  double aiT = 0, aiX = 0, bias = 0;

  /// Sörfte oyuncunun yumuşatılmış joystick'i (gönderilmez).
  Offset hand = Offset.zero;

  /// Teknenin dönüş hızı (gönderilmez).
  double turn = 0;

  /// Gerçek oyuncunun parmağı: joystick ince ayarla okunur (bot zaten ölçülüdür).
  double _soft(double x) => human || remote ? JoySettings.fine(x) : x.clamp(-1.0, 1.0);
  int aiN = 0;

  String get name => item?.name ?? '';

  void say(String s, [double t = 0.9]) {
    msg = s;
    msgT = t;
  }

  List<Object?> pack() => [d, lat, v, h, z, u, w, e, f, trip, t1, t2, boost, score, stride, msgT, p.dx, p.dy, foot, stage, n, miss, finish, msg];

  void unpack(List x) {
    double g(int i) => (x[i] as num).toDouble();
    d = g(0);
    lat = g(1);
    v = g(2);
    h = g(3);
    z = g(4);
    u = g(5);
    w = g(6);
    e = g(7);
    f = g(8);
    trip = g(9);
    t1 = g(10);
    t2 = g(11);
    boost = g(12);
    score = g(13);
    stride = g(14);
    msgT = g(15);
    p = Offset(g(16), g(17));
    foot = (x[18] as num).toInt();
    stage = (x[19] as num).toInt();
    n = (x[20] as num).toInt();
    miss = (x[21] as num).toInt();
    finish = (x[22] as num?)?.toDouble();
    msg = x[23] as String;
  }
}

/// Bir çizgi boyunca parkur: noktalar, uzunluk, yön.
class ActPath {
  ActPath(this.pts) {
    cum.add(0);
    for (var i = 1; i < pts.length; i++) {
      cum.add(cum.last + (pts[i] - pts[i - 1]).distance);
    }
  }
  final List<Offset> pts;
  final cum = <double>[];
  double get length => cum.last;

  /// [d] yolundaki nokta ve yön; [lat] sağa kayma.
  (Offset, Offset) at(double d, [double lat = 0]) {
    final x = d.clamp(0.0, length - 0.001);
    var lo = 0, hi = cum.length - 1;
    while (hi - lo > 1) {
      final m = (lo + hi) ~/ 2;
      cum[m] <= x ? lo = m : hi = m;
    }
    final t = pts[lo + 1] - pts[lo], l = t.distance;
    final dir = t / l;
    return (pts[lo] + dir * (d - cum[lo]).clamp(-6.0, d > length ? 8.0 : l) + Offset(-dir.dy, dir.dx) * lat, dir);
  }
}

/// S biçimli yol: soldan yukarı, ortadan aşağı, sağdan yukarı.
final serpentine = ActPath([
  for (var y = 54.0; y > 14; y -= 1) Offset(7, y),
  for (var i = 0; i <= 24; i++) Offset(13.5 - cos(i * pi / 24) * 6.5, 14 - sin(i * pi / 24) * 6.5),
  for (var y = 15.0; y < 46; y += 1) Offset(20, y),
  for (var i = 0; i <= 24; i++) Offset(26.5 - cos(i * pi / 24) * 6.5, 46 + sin(i * pi / 24) * 6.5),
  for (var y = 45.0; y >= 8; y -= 1) Offset(33, y),
]);

/// Binicilik parkuru: yumuşak dönüşlü kapalı tur.
final horseCourse = () {
  const c = [
    Offset(9, 48), Offset(9, 30), Offset(10, 13), Offset(20, 8), Offset(30, 13), Offset(30, 25), Offset(21, 31), //
    Offset(20, 40), Offset(29, 43), Offset(32, 50), Offset(22, 54), Offset(12, 53),
  ];
  final out = <Offset>[];
  for (var i = 0; i < c.length; i++) {
    final a = c[(i - 1 + c.length) % c.length], b = c[i], e = c[(i + 1) % c.length], f = c[(i + 2) % c.length];
    for (var k = 0; k < 12; k++) {
      final t = k / 12;
      out.add((b * 2 + (e - a) * t + (a * 2 - b * 5 + e * 4 - f) * (t * t) + (b * 3 - a - e * 3 + f) * (t * t * t)) * 0.5);
    }
  }
  return ActPath([...out, out.first]);
}();

const triSwim = 40.0, triBike = 112.8;
const pentFences = [58.0, 68.0, 78.0];
const pentShoot = 91.0;
const horseLaps = 2;
final horseFences = [for (var i = 0; i < 6; i++) horseCourse.length * (i + 0.6) / 6.2];
final snowGates = [for (var i = 0; i < 11; i++) (12.0 + i * 12.4, i.isEven ? 2.3 : -2.3)];
const snowGateHalf = 1.45;
const snowKickers = [30.0, 79.0, 130.0];
const sailMarks = [Offset(20, 8), Offset(34, 30), Offset(9, 47)];
const climbHolds = 40;
const climbStep = 0.62;
const jumpEdge = 45.0;
const jumpLanes = [8.0, 32.0, 16.0, 24.0];

/// Atlama tepesinin yüksekliği.
double hillZ(double y) => y > jumpEdge ? 9 + pow(max(0.0, y - jumpEdge), 1.25) * 0.38 : ((y - 10) * 0.27).clamp(0.0, 7.6);

/// Yelkenin rüzgâra göre hızı (0..1). [a]: rüzgârın geldiği yönle açı.
double sailPolar(double a) {
  const t = [(0.0, .08), (.55, .16), (.75, .68), (1.05, .86), (1.6, 1.0), (2.3, .95), (3.15, .74)];
  a = a.abs();
  for (var i = 1; i < t.length; i++) {
    if (a <= t[i].$1) return t[i - 1].$2 + (t[i].$2 - t[i - 1].$2) * (a - t[i - 1].$1) / (t[i].$1 - t[i - 1].$1);
  }
  return t.last.$2;
}

double _wrap(double a) => atan2(sin(a), cos(a));

class ActSim {
  ActSim(this.sport, MatchTeam a, MatchTeam b, {int seed = 7}) : rng = Random(seed) {
    final per = sport.count ~/ 2;
    int sum(Item x) => x.scores.values.fold(0, (p, q) => p + q);
    List<Item?> best(MatchTeam t) {
      final l = t.items.whereType<Item>().toList()..sort((x, y) => sum(y).compareTo(sum(x)));
      if (t.lead != null && l.remove(t.lead)) l.insert(0, t.lead!);
      return [for (var i = 0; i < per; i++) i < l.length ? l[i] : null];
    }

    final ta = best(a), tb = best(b);
    final mine = per == 4 ? const [3, 1, 5, 7] : const [0, 2], theirs = per == 4 ? const [4, 2, 6, 0] : const [1, 3];
    for (var i = 0; i < per; i++) {
      ps.add(ActP(0, ta[i], mine[i])..human = i == 0);
      ps.add(ActP(1, tb[i], theirs[i]));
    }
    // Tutamaklar ve eskrim işaretleri iki telefonda da aynı olsun diye durumla gönderilir.
    for (var i = 0; i < climbHolds; i++) {
      holds.add(i > 4 && i % 9 == 7 ? 2 : (i == 0 ? 0 : (rng.nextDouble() < 0.72 ? 1 - holds.lastWhere((h) => h < 2, orElse: () => 1) : rng.nextInt(2))));
    }
    var t = 0.0;
    for (var i = 0; i < 3; i++) {
      t += 1.3 + rng.nextDouble() * 1.4;
      signals.add(t);
      t += 1.0;
    }
    for (final p in ps) {
      p.bias = rng.nextDouble() - 0.5;
      p.aiT = 0.2 + rng.nextDouble() * 0.3;
      _place(p);
    }
  }

  final ActSport sport;
  final Random rng;
  final ps = <ActP>[];
  final holds = <int>[];
  final signals = <double>[];
  final knocked = <(int, int)>{};
  final events = <String>[];
  double time = 0, intro = 3.2, countdown = 2.4, raceTime = 0, banner = 0, _end = 0;
  String? bannerText;
  bool started = false, over = false;

  /// Kamera yumuşatması (yalnız ekranda).
  Offset? camF;
  double camZ = 0;

  /// Misafirin son kontrolü.
  Ctl remoteCtl = Ctl();

  ActP get me => ps.firstWhere((p) => p.human);
  double get wind => -pi / 2 + 0.22 * sin(raceTime * 0.13);
  int get sailGoal => sailMarks.length * 2 + 1;
  Offset sailMark(int n) => n >= sailGoal - 1 ? const Offset(20, 27) : sailMarks[n % sailMarks.length];

  void _say(String s, [double t = 1.2]) {
    bannerText = s;
    banner = t;
  }

  void _ev(ActP p, String e) {
    if (p.human) events.add(e);
  }

  double lane8(int l) => (l - 3.5) * 0.98;

  void _place(ActP p) {
    switch (sport) {
      case ActSport.triathlon || ActSport.pentathlon || ActSport.snowboard:
        p.lat = lane8(p.lane);
        _onPath(p, serpentine);
      case ActSport.horse:
        p.lat = (p.lane - 1.5) * 1.9;
        _onPath(p, horseCourse);
      case ActSport.sail:
        p.p = Offset(6 + p.lane * 4.0, 53);
        p.h = -pi / 2 + (p.lane.isEven ? 0.85 : -0.85);
        p.aiN = p.lane.isEven ? 1 : -1;
      case ActSport.climb:
        p.p = Offset(20 + (p.lane - 3.5) * 3.5, 14.4);
      case ActSport.skijump:
        p.p = Offset(jumpLanes[p.lane], 59);
        p.z = hillZ(59);
        p.t1 = 0.8 + p.lane * 0.5;
        p.stage = 0;
        p.w = 0;
        p.u = 0;
        p.v = 0;
      case ActSport.skate:
        p.foot = p.lane.isEven ? 1 : -1;
        p.w = 0.72;
        p.p = Offset(20, 42 - p.lane * 5.5);
      case ActSport.surf:
        p.w = 5;
        p.u = 0.5;
        p.e = 0.3;
    }
  }

  void _onPath(ActP p, ActPath path) {
    final (q, dir) = path.at(sport == ActSport.horse ? p.d % path.length : p.d, p.lat);
    p.p = q;
    p.h = atan2(dir.dy, dir.dx);
  }

  // ------------------------------------------------------------- sıralama

  /// Büyük olan önde.
  double rank(ActP p) {
    if (sport.judged) return p.score;
    if (p.finish != null) return 1e6 - p.finish! - (sport == ActSport.horse ? p.miss * 4 : 0);
    return switch (sport) {
      ActSport.climb => p.n + 0.0,
      ActSport.sail => p.n * 100 - (p.p - sailMark(p.n)).distance,
      ActSport.horse => p.d - p.miss * 20,
      ActSport.pentathlon when p.stage == 0 => -p.u,
      _ => p.d + p.stage * 0.01 + p.n * 0.001,
    };
  }

  List<ActP> standings() => [...ps]..sort((a, b) {
    final c = rank(b).compareTo(rank(a));
    return c != 0 ? c : a.lane.compareTo(b.lane);
  });
  int position(ActP p) => standings().indexOf(p) + 1;
  List<int> get points => sport.count == 8 ? const [10, 8, 6, 5, 4, 3, 2, 1] : const [10, 7, 4, 2];

  (int, int) teamPoints() {
    final st = standings();
    var a = 0, b = 0;
    for (var i = 0; i < st.length; i++) {
      st[i].team == 0 ? a += points[i] : b += points[i];
    }
    return (a, b);
  }

  // ---------------------------------------------------------------- adım

  void step(double dt, Ctl mine) {
    time += dt;
    banner = max(0, banner - dt);
    if (over) return;
    if (intro > 0) {
      intro -= dt;
      if (intro <= 0) _say('HAZIR', 1.6);
      return;
    }
    if (!started) {
      countdown -= dt;
      if (countdown <= 0) {
        started = true;
        events.add('gun');
        _say('BAŞLA!', 0.9);
      }
      return;
    }
    raceTime += dt;
    for (final p in ps) {
      p.msgT = max(0, p.msgT - dt);
      p.trip = max(0, p.trip - dt);
      p.boost = max(0, p.boost - dt);
      p.since += dt;
      final done = p.finish != null;
      final c = done ? Ctl() : (p.human ? mine : (p.remote ? remoteCtl : ai(p, dt)));
      _stepOne(p, c, dt);
    }
    if (sport == ActSport.snowboard || sport == ActSport.sail) _separate();
    remoteCtl
      ..l = 0
      ..m = 0
      ..r = 0;
    _checkEnd(dt);
  }

  void _checkEnd(double dt) {
    final pilots = ps.where((p) => p.human || p.remote);
    if (sport.limit > 0) {
      if (raceTime >= sport.limit) _finishAll();
    } else if (ps.every((p) => p.finish != null)) {
      _end += dt;
      if (_end > 1.4) _finishAll();
    } else if (pilots.every((p) => p.finish != null && raceTime - p.finish! > 7) || raceTime > 150) {
      _finishAll();
    }
  }

  void _finishAll() {
    if (over) return;
    if (!sport.judged) {
      // Geride kalanlar sıralarını korur.
      final late = standings().where((p) => p.finish == null).toList();
      var t = raceTime;
      for (final p in late) {
        t += 1.1;
        p.finish = t;
      }
    }
    over = true;
    events.add('end');
  }

  void _goal(ActP p) {
    p.finish = raceTime;
    if (p.human) {
      final pos = position(p);
      events.add(pos <= 3 ? 'podium' : 'finish');
      _say(pos == 1 ? 'BİRİNCİ!' : 'P$pos', 1.8);
    }
  }

  void _stepOne(ActP p, Ctl c, double dt) {
    switch (sport) {
      case ActSport.climb:
        _climb(p, c, dt);
      case ActSport.triathlon:
        _triathlon(p, c, dt);
      case ActSport.pentathlon:
        _pentathlon(p, c, dt);
      case ActSport.horse:
        _horse(p, c, dt);
      case ActSport.sail:
        _sail(p, c, dt);
      case ActSport.snowboard:
        _snow(p, c, dt);
      case ActSport.skijump:
        _jump(p, c, dt);
      case ActSport.skate:
        _skate(p, c, dt);
      case ActSport.surf:
        _surf(p, c, dt);
    }
  }

  // ------------------------------------------------------------- tırmanış
  void _climb(ActP p, Ctl c, double dt) {
    p.t1 = max(0, p.t1 - dt);
    if (p.finish == null && p.trip <= 0 && p.t1 <= 0.06) {
      final hit = c.l > 0 ? 0 : (c.r > 0 ? 1 : (c.m > 0 ? 2 : -1));
      if (hit >= 0) {
        if (hit == holds[p.n]) {
          p.t1 = hit == 2 ? 0.32 : 0.2;
          p.t2 = p.t1;
          p.n++;
          _ev(p, 'step');
          if (p.n >= climbHolds) _goal(p);
        } else {
          p.trip = 0.6;
          p.say('KAYDIN!');
          _ev(p, 'stumble');
        }
      }
    }
    p.z = (p.n - (p.t2 > 0 ? p.t1 / p.t2 : 0)) * climbStep - (p.trip > 0 ? sin(p.trip / 0.6 * pi) * 0.4 : 0);
  }

  // ----------------------------------------------------------- ritim ortak
  /// İki tuşa sırayla basma: [best] saniyedeki en uygun vuruş. Aynı tuşa iki
  /// kez basmak tökezletir, fazla hızlı basmak yorar.
  void _rhythm(ActP p, Ctl c, double dt, double best, double top) {
    final hit = c.l > 0 ? 0 : (c.r > 0 ? 1 : -1);
    if (hit >= 0 && (hit != p.foot || p.since > 0.09)) { // sekme sayılmaz
      if (hit == p.foot && p.since < 1.2) {
        p.trip = max(p.trip, 0.25);
        _ev(p, 'stumble');
      } else {
        p.f = p.f * 0.55 + (1 / max(0.06, p.since)).clamp(0.0, best * 1.7) / best * 0.45;
        _ev(p, 'step');
      }
      p.foot = hit;
      p.since = 0;
    }
    if (p.since > 1.6 / best) p.f = max(0, p.f - dt * 1.8);
    // Fazla hız suda ve yolda işe yaramaz, yalnız yorar.
    final f = min(p.f, 1.05);
    p.e = (p.e + (p.f > 1.05 ? -(p.f - 1.0) * 0.5 : 0.035) * dt).clamp(0.0, 1.0);
    if (c.m > 0 && p.boost <= 0 && p.e > 0.3) {
      p.boost = 1.7;
      p.e -= 0.28;
      _ev(p, 'boost');
    }
    final target = top * (0.93 + p.skill * 0.018) * f * (p.e < 0.03 ? 0.75 : 1) * (p.boost > 0 ? 1.13 : 1) * (p.trip > 0 ? 0.5 : 1);
    p.v += (target - p.v).clamp(-5 * dt, 4 * dt);
    p.d += p.v * dt;
    p.stride += p.v * dt;
  }

  void _triathlon(ActP p, Ctl c, double dt) {
    if (p.finish != null) return _coast(p, serpentine, dt);
    if (p.w > 0) {
      // Değişim alanı: malzemeyi değiştirmeden çıkılmaz.
      p.v = 0;
      if (c.m > 0) {
        p.w = 0;
        p.foot = -1;
        p.f = 0.45;
        p.say(p.stage == 1 ? 'BİSİKLET' : 'KOŞU');
        _ev(p, 'boost');
      }
      return;
    }
    _rhythm(p, c, dt, const [4.0, 6.0, 7.0][p.stage], const [3.2, 7.2, 4.9][p.stage]);
    if (p.stage < 2 && p.d >= const [triSwim, triBike][p.stage]) {
      p.stage++;
      p.w = 1;
      p.aiT = 0.35 + rng.nextDouble() * 0.6 - p.skill * 0.02;
    }
    if (p.d >= serpentine.length) _goal(p);
    _onPath(p, serpentine);
  }

  void _coast(ActP p, ActPath path, double dt) {
    p.v *= pow(0.2, dt).toDouble();
    p.d += p.v * dt;
    p.stride += p.v * dt;
    _onPath(p, path);
  }

  // ------------------------------------------------------------- pentatlon
  /// 0 eskrim, 1 yüzme, 2 binicilik, 3 atış, 4 koşu.
  void _pentathlon(ActP p, Ctl c, double dt) {
    if (p.finish != null) return _coast(p, serpentine, dt);
    final press = c.l + c.m + c.r > 0;
    switch (p.stage) {
      case 0:
        // Her işarette ilk basış sayılır; erken basan ceza alır.
        if (p.n < 3) {
          final g = signals[p.n];
          if (press) {
            final early = raceTime < g;
            p.u += early ? 1.0 : raceTime - g;
            p.say(early ? 'ERKEN!' : 'DOKUNUŞ!');
            p.t2 = 0.3;
            _ev(p, early ? 'stumble' : 'hit');
            p.n++;
            if (early) p.t1 = g; // bu işaret boşa gitti
          } else if (raceTime > g + 1.0) {
            p.u += 1.0;
            p.n++;
          }
        }
        p.t2 = max(0, p.t2 - dt);
        if (raceTime > signals.last + 1.2) {
          p.stage = 1;
          p.n = 0;
          final best = ps.map((q) => q.u).reduce(min);
          p.w = max(0.0, p.u - best) * 0.8; // eskrimde geride kalan geç başlar
        }
      case 1:
        if (p.w > 0) {
          p.w = max(0, p.w - dt);
          return;
        }
        _rhythm(p, c, dt, 4, 3.4);
        if (p.d >= triSwim) {
          p.stage = 2;
          p.f = 0;
        }
        _onPath(p, serpentine);
      case 2:
        p.t2 = max(0, p.t2 - dt);
        p.v += ((p.trip > 0 ? 2.2 : 6.6 + p.skill * 0.04) - p.v).clamp(-9 * dt, 5 * dt);
        final was = p.d;
        if (press && p.t2 <= 0) {
          p.t2 = 0.7;
          _ev(p, 'jump');
        }
        p.d += p.v * dt;
        p.stride += p.v * dt;
        for (final (i, x) in pentFences.indexed) {
          if (was < x && p.d >= x) _fence(p, i, 0.12, 0.58);
        }
        p.z = p.t2 > 0 ? sin(p.t2 / 0.7 * pi) * 1.9 : 0;
        if (p.d >= pentShoot && p.t2 <= 0) {
          p.stage = 3;
          p.v = 0;
          p.n = 0;
          p.z = 0;
          p.u = rng.nextDouble() * 6;
          p.t1 = 0.4;
        }
        _onPath(p, serpentine);
      case 3:
        p.u += dt * 3.3;
        p.t1 = max(0, p.t1 - dt);
        if (c.l + c.m + c.r > 0 && p.t1 <= 0) {
          if (sin(p.u).abs() < 0.36) {
            p.n++;
            p.t1 = 0.35;
            p.say('${p.n}/5');
            _ev(p, 'hit');
          } else {
            p.t1 = 0.75;
            p.say('KAÇTI');
            _ev(p, 'stumble');
          }
          if (p.n >= 5) {
            p.stage = 4;
            p.foot = -1;
            p.f = 0.4;
            p.e = 1;
          }
        }
      case _:
        _rhythm(p, c, dt, 7, 4.9);
        if (p.d >= serpentine.length) _goal(p);
        _onPath(p, serpentine);
    }
  }

  /// Engelin üstünden geçiş: zıplama [lo]-[hi] arasında (kalan süre) olmalı.
  void _fence(ActP p, int i, double lo, double hi) {
    if (p.t2 > lo && p.t2 < hi) return;
    knocked.add((p.lane, i));
    p.miss++;
    p.trip = 0.7;
    p.v *= 0.5;
    p.say(sport == ActSport.horse ? '+4 sn' : 'DEVRİLDİ');
    _ev(p, 'hurdle');
  }

  // ------------------------------------------------------------- binicilik
  void _horse(ActP p, Ctl c, double dt) {
    if (p.finish != null) return _coast(p, horseCourse, dt);
    p.t2 = max(0, p.t2 - dt);
    final want = p.trip > 0 ? 3.0 : (6.4 - c.joy.dy.clamp(-1.0, 1.0) * 2.6) * (0.97 + p.skill * 0.005);
    p.v += (want - p.v).clamp(-8 * dt, 4 * dt);
    if (c.r + c.m > 0 && p.t2 <= 0) {
      p.t2 = 0.72;
      _ev(p, 'jump');
    }
    final was = p.d;
    p.d += p.v * dt;
    p.stride += p.v * dt;
    for (var lap = 0; lap < horseLaps; lap++) {
      for (final (i, x) in horseFences.indexed) {
        final at = x + lap * horseCourse.length;
        // Çok hızlı gelince doğru anı tutturmak zorlaşır.
        final tight = max(0.0, p.v - 7.2) * 0.05;
        if (was < at && p.d >= at) _fence(p, i + lap * horseFences.length, 0.12 + tight, 0.6 - tight);
      }
    }
    p.z = p.t2 > 0 ? sin(p.t2 / 0.72 * pi) * 2.0 : 0;
    if (p.d >= horseCourse.length * horseLaps) _goal(p);
    _onPath(p, horseCourse);
  }

  // ---------------------------------------------------------------- yelken
  void _sail(ActP p, Ctl c, double dt) {
    if (p.finish != null) {
      p.v *= pow(0.4, dt).toDouble();
    } else {
      // Dümen yumuşak döner: istenen yöne yaklaşınca yavaşlar, savrulmaz.
      final turn = c.joy.distance > 0.2 ? (_wrap(atan2(c.joy.dy, c.joy.dx) - p.h) * 4).clamp(-2.1, 2.1) : 0.0;
      p.turn += (turn - p.turn) * min(1, dt * 12);
      p.h += p.turn * dt;
      p.h = _wrap(p.h);
      p.e = min(1, p.e + dt / 11);
      if (c.r + c.m > 0 && p.e >= 0.99) {
        p.e = 0;
        p.boost = 2.2;
        _ev(p, 'boost');
      }
      final want = 6.4 * sailPolar(_wrap(p.h - wind)) * (0.94 + p.skill * 0.009) * (p.boost > 0 ? 1.22 : 1);
      p.v += (want - p.v).clamp(-2.6 * dt, 3.0 * dt);
      p.u = _wrap(p.h - wind);
    }
    final q = p.p + Offset(cos(p.h), sin(p.h)) * p.v * dt;
    p.p = Offset(q.dx.clamp(1.6, 38.4), q.dy.clamp(1.6, 58.4));
    p.stride += p.v * dt;
    if (p.finish == null && (p.p - sailMark(p.n)).distance < 3.1) {
      p.n++;
      _ev(p, 'hit');
      if (p.n >= sailGoal) {
        _goal(p);
      } else {
        p.say('${p.n}/$sailGoal');
      }
    }
  }

  void _separate() {
    for (var i = 0; i < ps.length; i++) {
      for (var j = i + 1; j < ps.length; j++) {
        final a = ps[i], b = ps[j];
        if (sport == ActSport.snowboard) {
          if (a.finish != null || b.finish != null || a.z > 0.3 || b.z > 0.3) continue;
          final dd = (a.d - b.d).abs(), dl = b.lat - a.lat;
          if (dd > 1.5 || dl.abs() > 1.3) continue;
          final push = (1.3 - dl.abs()) * 0.5 * (dl == 0 ? 1 : dl.sign);
          a.lat = (a.lat - push * 0.3).clamp(-3.8, 3.8);
          b.lat = (b.lat + push * 0.3).clamp(-3.8, 3.8);
        } else {
          final d = b.p - a.p, l = d.distance;
          if (l > 2.4) continue;
          final n = l < 0.01 ? const Offset(1, 0) : d / l;
          a.p -= n * (2.4 - l) / 2;
          b.p += n * (2.4 - l) / 2;
        }
      }
    }
  }

  // ------------------------------------------------------------- snowboard
  void _snow(ActP p, Ctl c, double dt) {
    if (p.finish != null) return _coast(p, serpentine, dt);
    final air = p.t2 > 0;
    p.t2 = max(0, p.t2 - dt);
    if (air && p.t2 <= 0) {
      if (p.foot == 1) {
        p.boost = 1.5;
        p.say('TEMİZ İNİŞ!');
        _ev(p, 'hit');
      }
      p.foot = 0;
    }
    final jx = p._soft(c.joy.dx);
    if (!air) {
      p.u += (jx - p.u) * min(1, dt * 8);
      p.lat = (p.lat + p.u * 4.6 * dt).clamp(-3.8, 3.8);
    }
    final want = (5.9 + p.skill * 0.05) * (1 - p.u.abs() * 0.1) * (p.boost > 0 ? 1.2 : 1) * (p.trip > 0 ? 0.55 : 1);
    p.v += (want - p.v).clamp(-6 * dt, 3.4 * dt);
    final was = p.d;
    p.d += p.v * dt;
    p.stride += p.v * dt;
    p.t1 = max(0, p.t1 - dt);
    if (c.r + c.m > 0 && !air && p.t1 <= 0) p.t1 = 0.45; // figür niyeti: rampaya kadar geçerli
    for (final (x, side) in snowGates) {
      if (was < x && p.d >= x) {
        if ((p.lat - side).abs() < snowGateHalf || p.t2 > 0) {
          p.n++;
          p.boost = max(p.boost, 0.7);
          _ev(p, 'step');
        } else {
          p.miss++;
          p.v *= 0.5;
          p.trip = 0.6;
          p.say('KAPI KAÇTI');
          _ev(p, 'stumble');
        }
      }
    }
    for (final x in snowKickers) {
      if (was < x && p.d >= x) {
        p.foot = p.t1 > 0 ? 1 : 0;
        p.t2 = p.foot == 1 ? 0.95 : 0.5;
        _ev(p, 'jump');
      }
    }
    p.z = p.t2 > 0 ? sin(p.t2 / (p.foot == 1 ? 0.95 : 0.5) * pi) * (p.foot == 1 ? 2.6 : 1.1) : 0;
    if (p.d >= serpentine.length) _goal(p);
    _onPath(p, serpentine);
  }

  // -------------------------------------------------------- kayakla atlama
  /// 0 bekleme, 1 rampa, 2 uçuş, 3 indi. [w] denge, [f] kalkış kalitesi,
  /// [n] atlayış, [stride] son mesafe (metre).
  void _jump(ActP p, Ctl c, double dt) {
    final press = c.r + c.m > 0;
    switch (p.stage) {
      case 0:
        p.t1 -= dt;
        if (p.t1 <= 0 && p.finish == null) {
          p.stage = 1;
          p.f = 0;
          p.v = 1;
          p.foot = 0;
        }
      case 1:
        p.v += 5.2 * dt;
        p.p = Offset(p.p.dx, p.p.dy - p.v * dt);
        final left = (p.p.dy - jumpEdge) / p.v; // uca kalan süre
        if (press && p.foot == 0) {
          p.foot = 1;
          p.f = (1 - max(0.0, left - 0.05) / 0.45).clamp(0.0, 1.0);
          p.say(p.f > 0.8 ? 'MÜKEMMEL!' : (p.f > 0.4 ? 'İYİ' : 'ERKEN'));
          _ev(p, p.f > 0.4 ? 'boost' : 'stumble');
        }
        if (p.p.dy <= jumpEdge) {
          p.stage = 2;
          p.u = 0.6 + 2.4 * p.f; // dikey hız
          p.v = 10.2 + p.skill * 0.04;
          p.w = (rng.nextDouble() - 0.5) * 0.5;
          p.t2 = 0;
          p.foot = 0;
          p.z = 9;
        } else {
          p.z = hillZ(p.p.dy);
        }
      case 2:
        p.t2 += dt;
        // Denge kendi hâline bırakılırsa bozulur.
        final gust = sin(raceTime * 2.3 + p.bias * 12) * 0.5;
        p.w = (p.w + (p.w * 0.9 + gust + p._soft(c.joy.dy) * 2.4) * dt).clamp(-1.0, 1.0);
        final lift = 1 - p.w.abs();
        p.u -= (5.6 - 2.6 * lift) * dt;
        p.z += p.u * dt;
        p.p = Offset(p.p.dx, p.p.dy - p.v * dt);
        final h = p.z - hillZ(p.p.dy);
        if (press && p.foot == 0) p.foot = h < 1.7 ? 2 : 1; // 2: temiz iniş
        if (h <= 0 || p.p.dy < 3) {
          p.z = hillZ(p.p.dy);
          final fall = p.w.abs() > 0.9 && p.foot != 2;
          final m = 60 + (jumpEdge - p.p.dy) * 2.6;
          final style = fall ? 0.0 : (p.foot == 2 ? 20.0 : 10.0) + 10 * lift;
          p.stride = m;
          p.score += m + style;
          p.say(fall ? 'DÜŞTÜ ${m.round()} m' : '${m.round()} m', 2.2);
          if (fall) p.trip = 1.6;
          _ev(p, fall ? 'hurdle' : 'podium');
          p.stage = 3;
          p.n++;
          p.t1 = 3.0;
        }
      case _:
        p.v = max(0, p.v - 9 * dt);
        p.p = Offset(p.p.dx, max(2.5, p.p.dy - p.v * dt));
        p.z = hillZ(p.p.dy);
        p.t1 -= dt;
        if (p.t1 <= 0 && p.finish == null) {
          if (p.n >= 2) {
            p.finish = raceTime;
          } else {
            _place(p);
          }
        }
    }
  }

  // ---------------------------------------------------------------- kaykay
  static const passTime = 1.15;

  /// Rampada havada kalınacak süre.
  static double airTime(double w) => 0.42 + (w - 1) * 0.95;

  /// [w] yükseklik (1 = rampanın ağzı), [t1] geçiş 0..1, [foot] yön,
  /// [u] dönüş açısı, [n] bu geçişte pompa yapıldı mı.
  void _skate(ActP p, Ctl c, double dt) {
    if (p.trip > 0) {
      p.stage = 0;
      return;
    }
    if (p.stage == 0) {
      p.t1 += dt / passTime;
      if (c.l > 0 && p.n == 0) {
        final off = (p.t1 - 0.5).abs();
        p.n = 1;
        if (off < 0.2) {
          p.w = min(1.85, p.w + 0.34 * (1 - off / 0.25));
          p.say(off < 0.07 ? 'TAM ZAMANINDA' : 'POMPA', 0.5);
          _ev(p, 'boost');
        } else {
          _ev(p, 'stumble');
        }
      }
      if (p.t1 >= 1) {
        p.t1 = 0;
        p.n = 0;
        if (p.w > 1) {
          p.stage = 1;
          p.t2 = 0;
          p.u = 0;
          p.v = airTime(p.w);
          _ev(p, 'jump');
        } else {
          p.foot = -p.foot;
          p.w = max(0.45, p.w * 0.95);
        }
      }
      return;
    }
    p.t2 += dt;
    if (c.held || c.r > 0) p.u += (7.6 + p.skill * 0.06) * dt;
    if (p.t2 >= p.v) {
      final half = (p.u / pi).round();
      final err = (p.u - half * pi).abs();
      if (p.u > 0.5 && (half == 0 || err > 0.85)) {
        p.trip = 1.5;
        p.w = 0.7;
        p.say('DÜŞTÜ!');
        _ev(p, 'hurdle');
      } else if (half > 0) {
        final clean = err < 0.35;
        final pts = half * 100 * (0.6 + p.w * 0.4) * (clean ? 1.25 : 1) * (half == p.miss ? 0.7 : 1);
        p.score += pts;
        p.miss = half; // üst üste aynı figür az puan
        p.say('${half * 180}  +${pts.round()}');
        _ev(p, half >= 3 ? 'podium' : 'hit');
      }
      p.w = max(0.5, p.w * (p.trip > 0 ? 1 : 0.9));
      p.stage = 0;
      p.foot = -p.foot;
      p.u = 0;
    }
  }

  // ------------------------------------------------------------------ sörf
  /// Dalganın açıldığı yön: çift kulvar sola, tek kulvar sağa.
  static double surfDir(ActP p) => p.lane.isEven ? -1 : 1;

  /// [w] köpüğe uzaklık, [u] dalgadaki yükseklik (1 tepe), [e] hız.
  void _surf(ActP p, Ctl c, double dt) {
    if (p.trip > 0) {
      if (p.trip - dt <= 0) {
        p.w = 6;
        p.u = 0.45;
        p.e = 0.25;
      }
      return;
    }
    p.t2 = max(0, p.t2 - dt);
    if (p.t2 > 0) {
      p.u = max(0.35, p.u - dt * 0.8);
      p.w -= 0.5 * dt;
      p.z = sin(p.t2 / 0.7 * pi) * 1.8;
      return;
    }
    p.z = 0;
    if (p.human || p.remote) p.hand = JoySettings.ease(p.hand, c.joy, dt);
    final j = p.human || p.remote ? p.hand : c.joy;
    final up = -j.dy.clamp(-1.0, 1.0), ahead = j.dx.clamp(-1.0, 1.0) * surfDir(p);
    final old = p.u;
    p.u = (p.u + up * 1.25 * dt).clamp(0.0, 1.0);
    p.v = (p.u - old) / dt;
    p.e = (p.e + (p.v.abs() * 0.42 - 0.13) * dt).clamp(0.0, 1.0);
    p.w = min(13, p.w + (ahead * 2.4 - 1.0 + p.e * 0.5) * dt);
    p.stride += (3 + p.e * 4) * dt;
    if (p.w < 2.6 && p.u > 0.25 && p.u < 0.75) {
      p.score += 46 * (0.4 + p.e) * dt;
      if (p.msgT <= 0) p.say('TÜP!', 0.6);
    } else {
      p.score += 7 * p.e * (1 - p.w / 15) * dt;
    }
    if (c.r + c.m > 0) {
      if (p.u > 0.78 && p.e > 0.22) {
        final pts = 130 * p.e * (1.35 - p.w / 14) * (0.9 + p.skill * 0.02);
        p.score += pts;
        p.say('+${pts.round()}');
        p.e *= 0.4;
        p.t2 = 0.7;
        p.n++;
        _ev(p, 'podium');
      } else {
        _ev(p, 'stumble');
      }
    }
    if (p.w <= 0.35) {
      p.trip = 2.4;
      p.say('KÖPÜK YUTTU');
      _ev(p, 'hurdle');
    }
  }

  // ------------------------------------------------------------------ botlar

  /// Botun bu adımdaki kontrolü: oyuncuyla aynı tuşlara basar.
  Ctl ai(ActP p, double dt) {
    final c = Ctl();
    p.aiT -= dt;
    final k = p.skill;
    double r() => rng.nextDouble();
    void tap(double cadence) {
      if (p.aiT > 0) return;
      p.aiT = 1 / (cadence * (0.8 + k * 0.014 + p.bias * 0.07)) * (0.88 + r() * 0.24);
      p.foot == 0 ? c.r = 1 : c.l = 1;
    }

    switch (sport) {
      case ActSport.climb:
        if (p.aiT <= 0 && p.t1 <= 0 && p.trip <= 0 && p.n < climbHolds) {
          final h = r() < 0.94 + k * 0.004 ? holds[p.n] : 1 - min(1, holds[p.n]);
          h == 0 ? c.l = 1 : (h == 1 ? c.r = 1 : c.m = 1);
          p.aiT = 0.2 + 0.31 + (10 - k) * 0.016 + p.bias * 0.05 + r() * 0.1;
        }
      case ActSport.triathlon:
        if (p.w > 0) {
          if (p.aiT <= 0) c.m = 1;
        } else {
          tap(const [4.0, 6.0, 7.0][p.stage]);
          if (p.d > serpentine.length * 0.8 && r() < dt) c.m = 1;
        }
      case ActSport.pentathlon:
        switch (p.stage) {
          case 0:
            if (p.n < 3 && raceTime > signals[p.n] + p.aiX) {
              c.r = 1;
              p.aiX = 0.2 + (10 - k) * 0.02 + r() * 0.2;
            }
          case 2:
            final next = pentFences.where((x) => x > p.d).firstOrNull;
            if (next != null && p.t2 <= 0 && next - p.d < p.v * p.aiX) {
              c.r = 1;
              p.aiX = _takeoff(k);
            }
          case 3:
            if (p.t1 <= 0 && p.aiT <= 0 && sin(p.u).abs() < 0.3) {
              // Kötü nişancı bazen anı kaçırır
              if (r() < 0.55 + k * 0.035) c.r = 1;
              p.aiT = 0.3;
            }
          case _:
            tap(p.stage == 1 ? 4 : 7);
        }
      case ActSport.horse:
        if (p.aiX == 0) p.aiX = _takeoff(k);
        c.joy = Offset(0, -0.1 - k * 0.025 - p.bias * 0.2);
        final l = horseCourse.length, x = p.d % l;
        final next = [for (final f in horseFences) f, horseFences.first + l].firstWhere((f) => f > x);
        if (p.t2 <= 0 && next - x < p.v * p.aiX) {
          c.r = 1;
          p.aiX = _takeoff(k);
        }
      case ActSport.sail:
        c.joy = _helm(p);
        if (p.e >= 1 && r() < dt * (0.1 + k * 0.03)) c.r = 1;
      case ActSport.snowboard:
        final gate = snowGates.where((g) => g.$1 > p.d).firstOrNull;
        if (p.aiT <= 0) {
          p.aiT = 1.0;
          p.aiX = (r() - 0.5) * (3.6 - k * 0.2);
        }
        final want = gate == null ? p.lat : gate.$2 + p.aiX;
        c.joy = Offset(((want - p.lat) * 1.2).clamp(-1.0, 1.0), 0);
        final ramp = snowKickers.where((x) => x > p.d).firstOrNull;
        if (ramp != null && ramp - p.d < p.v * 0.3 && p.t1 <= 0 && r() < dt * (1 + k)) c.r = 1;
      case ActSport.skijump:
        if (p.stage == 1) {
          final left = (p.p.dy - jumpEdge) / p.v;
          if (p.aiX == 0) p.aiX = 0.03 + r() * (0.42 - k * 0.03);
          if (left < p.aiX) c.r = 1;
        } else if (p.stage == 2) {
          p.aiX = 0;
          if (p.aiT <= 0) {
            p.aiT = 0.12 + (10 - k) * 0.02;
            p.aiN = p.w > 0.08 ? -1 : (p.w < -0.08 ? 1 : 0);
          }
          c.joy = Offset(0, p.aiN * 0.75);
          final h = p.z - hillZ(p.p.dy);
          if (h < 1.0 && p.u < 0 && r() < dt * (2 + k * 0.6)) c.r = 1;
        }
      case ActSport.skate:
        if (p.stage == 0) {
          if (p.t1 < 0.1) p.aiX = 0.5 + (r() - 0.5) * (0.46 - k * 0.03);
          if (p.n == 0 && p.t1 > p.aiX) c.l = 1;
          p.aiN = 0;
        } else {
          // Sığacağı kadar yarım dönüş yapar
          if (p.aiN == 0) p.aiN = max(1, ((p.v - 0.06) * (7.6 + k * 0.06) / pi + (r() - 0.62) * 0.7).floor());
          c.held = p.u < p.aiN * pi - 0.12;
        }
      case ActSport.surf:
        // Tepe ile dip arasında gidip gelir, hız dolunca tepede figür yapar.
        if (p.aiN == 0) p.aiN = 1;
        if (p.u > 0.93) p.aiN = -1;
        if (p.u < 0.12) p.aiN = 1;
        final keep = 3.6 + (10 - k) * 0.35 + p.bias * 2;
        c.joy = Offset((p.w < keep ? 0.9 : 0.0) * surfDir(p), -p.aiN * (0.5 + k * 0.03));
        if (p.u > 0.85 && p.e > 0.5 && r() < dt * (2 + k * 0.6)) c.r = 1;
    }
    return c;
  }

  double _takeoff(double k) => 0.36 + (rng.nextDouble() - 0.5) * (rng.nextDouble() < 0.34 - k * 0.028 ? 0.95 : 0.2);

  /// Bot dümeni: rüzgâra karşı volta atarak, yoksa doğruca şamandıraya.
  Offset _helm(ActP p) {
    final d = sailMark(p.n) - p.p;
    final want = atan2(d.dy, d.dx), rel = _wrap(want - wind);
    var h = want;
    if (rel.abs() < 0.8) {
      final side = Offset(-sin(wind), cos(wind));
      final off = d.dx * side.dx + d.dy * side.dy; // şamandıra rüzgârın ne kadar yanında
      final room = 4.5 + p.bias * 3;
      if (off > room || p.p.dx < 3) p.aiN = 1;
      if (off < -room || p.p.dx > 37) p.aiN = -1;
      h = wind + p.aiN * (0.86 - p.skill * 0.006);
    }
    return Offset(cos(h), sin(h));
  }

  // ---------------------------------------------------------------- çevrimiçi

  /// Misafir hesaplamaz: iki durum arasında hareketi yerelde sürdürür.
  void glide(double dt) {
    time += dt;
    banner = max(0, banner - dt);
    if (!started || over) return;
    raceTime += dt;
    for (final p in ps) {
      switch (sport) {
        case ActSport.sail:
          p.p += Offset(cos(p.h), sin(p.h)) * p.v * dt;
          p.stride += p.v * dt;
        case ActSport.skijump:
          if (p.stage > 0) p.p += Offset(0, -p.v * dt);
          if (p.stage == 2) p.z += p.u * dt;
          if (p.stage == 1) p.z = hillZ(p.p.dy);
        case ActSport.skate:
          p.stage == 0 ? (p.trip > 0 ? null : p.t1 = min(1, p.t1 + dt / passTime)) : p.t2 = min(p.v, p.t2 + dt);
        case ActSport.surf:
          if (p.trip <= 0) p.stride += (3 + p.e * 4) * dt;
        case ActSport.climb:
          break;
        case ActSport.pentathlon when p.stage == 0 || p.stage == 3 || p.w > 0:
          if (p.stage == 3) p.u += dt * 3.3;
        case ActSport.triathlon when p.w > 0:
          break;
        case _:
          p.d += p.v * dt;
          p.stride += p.v * dt;
          _onPath(p, sport == ActSport.horse ? horseCourse : serpentine);
      }
    }
  }

  Map<String, dynamic> snapshot() => {
    't': time,
    'in': intro,
    'cd': countdown,
    'rt': raceTime,
    'bn': banner,
    'bt': bannerText,
    'st': started,
    'ov': over,
    'ho': holds,
    'sg': signals,
    'kn': [for (final (a, b) in knocked) [a, b]],
    'ps': [for (final p in ps) p.pack()],
  };

  void apply(Map<String, dynamic> m) {
    final was = started, wasOver = over, fin = me.finish, miss = me.miss, n = me.n;
    double g(String k) => (m[k] as num).toDouble();
    time = g('t');
    intro = g('in');
    countdown = g('cd');
    raceTime = g('rt');
    banner = g('bn');
    bannerText = m['bt'] as String?;
    started = m['st'] == true;
    over = m['ov'] == true;
    holds.setAll(0, [for (final x in m['ho'] as List) (x as num).toInt()]);
    signals.setAll(0, [for (final x in m['sg'] as List) (x as num).toDouble()]);
    knocked
      ..clear()
      ..addAll([for (final k in m['kn'] as List) (((k as List)[0] as num).toInt(), (k[1] as num).toInt())]);
    final list = m['ps'] as List;
    for (var i = 0; i < ps.length && i < list.length; i++) {
      ps[i].unpack(list[i] as List);
    }
    if (started && !was) events.add('gun');
    if (over && !wasOver) events.add('end');
    if (me.miss > miss && !sport.judged) events.add('hurdle');
    if (me.n > n) events.add('step');
    if (fin == null && me.finish != null && !over) {
      final pos = position(me);
      events.add(pos <= 3 ? 'podium' : 'finish');
      _say(pos == 1 ? 'BİRİNCİ!' : 'P$pos', 1.8);
    }
  }
}

/// Testler: ekransız oyun. [drive] false ise oyuncu hiçbir şeye basmaz.
@visibleForTesting
({int a, int b, int place, double time, double mine, String log}) debugActionRun(ActSport s, MatchTeam a, MatchTeam b, {int seed = 1, bool drive = true}) {
  final sim = ActSim(s, a, b, seed: seed);
  const dt = 1 / 120;
  for (var i = 0; i < 120 * 200 && !sim.over; i++) {
    sim.step(dt, drive && sim.started ? sim.ai(sim.me, dt) : Ctl());
    sim.events.clear();
  }
  final (x, y) = sim.teamPoints();
  return (a: x, b: y, place: sim.position(sim.me), time: sim.raceTime, mine: sim.me.score, log: [for (final p in sim.standings()) '${p.human ? '*' : ''}${s.judged ? p.score.round() : p.finish?.toStringAsFixed(1)}/${p.miss}'].join(' '));
}

/// Test: çevrimiçi; misafirin kontrolü hosta gider, host durumu misafire döner.
@visibleForTesting
((int, int), (int, int), double) debugActionOnline(ActSport s, MatchTeam a, MatchTeam b, {bool drive = true}) {
  final host = ActSim(s, a, b, seed: 3), guest = ActSim(s, a, b, seed: 9);
  final far = host.ps[1]..remote = true;
  guest.ps[0].human = false;
  guest.ps[1].human = true;
  const dt = 1 / 120;
  for (var i = 0; i < 120 * 200 && !host.over; i++) {
    if (drive && host.started) host.remoteCtl = host.ai(far, dt);
    host.step(dt, host.started ? host.ai(host.me, dt) : Ctl());
    host.events.clear();
    if (i % 6 == 0 || host.over) guest.apply(host.snapshot());
    guest.events.clear();
  }
  return (host.teamPoints(), guest.teamPoints(), host.rank(far));
}
