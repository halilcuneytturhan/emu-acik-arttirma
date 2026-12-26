import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui show PointMode;
import 'game_ticker.dart';
import 'combat_pick.dart' show pickOrPlay;

import 'package:flutter/material.dart';
import '../app/fonts.dart';
import '../l10n/lang.dart';

import 'tournament_screen.dart' show trUpper;

import '../widgets/joy_settings.dart';
import '../widgets/game_tutorial.dart' show PixelCard, PixelButton, PixelCloseButton;

import '../widgets/pixel_text.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import '../online/match_link.dart';
import '../online/online_verdict.dart';
import '../sports/motor_game.dart' show VehicleKind, VehicleLook, paintTopVehicle;
import 'vehicles3d.dart';
import '../widgets/game_joystick.dart';
import '../widgets/game_orb.dart';
import '../widgets/sprites.dart';
import 'football_match.dart' show MatchTeam, shortName;
import 'landscape.dart';
import 'match_audio.dart';
import 'models3d.dart';
import 'sideline3d.dart';
import 'venue3d.dart';
import 'view3d.dart';
import 'venue.dart';
import 'match_pause.dart';

part 'motor_scene.dart';

/// Motor sporları: futbol gibi tam ekran pist. Sen ve rakibin teke tek
/// 3 tur yarışırsınız; seçtiğin pilotu joystick ile sürersin. Ayarlardan
/// "Takım yarışı" açılırsa iki takımın beşer pilotu (10 araç) piste çıkar ve
/// bitiş sırasına göre F1 puanları takım skorunu verir.
Future<(int, int)?> showMotorMatch(
  BuildContext context, {
  required Category category,
  required MatchTeam me,
  required MatchTeam rival,
  String? tournament,
  MatchLink? link,
}) => Navigator.of(context).push<(int, int)?>(
  MaterialPageRoute(builder: (_) => link != null ? PausableMatch(link: link, child: MotorMatchScreen(me: me, rival: rival, tournament: tournament, dirt: category.id == 'all_terrain', link: link)) : pickOrPlay(me: me, rival: rival, tournament: tournament, title: L('PİLOTUNU SEÇ'), question: L('Bu yarışta hangi pilotu sen süreceksin?'), play: (a, b) => PausableMatch(child: MotorMatchScreen(me: a, rival: b, tournament: tournament, dirt: category.id == 'all_terrain')))),
);

/// Arazi parkuru (toprak pist); her yola uygun araçlar kategorisi.
bool _dirt = false;

/// Pilotlarda soyadı; arabalarda model adı (uzunsa markasız).
String _label(_Car c) {
  if (_dirt) {
    final n = c.name.replaceAll(RegExp(r'\s*\(.*?\)'), '');
    return n.length <= 16 ? n : n.split(' ').first;
  }
  if (c.look.type != VehicleKind.road) return shortName(c.name);
  final n = c.name.replaceAll(RegExp(r'\(.*?\)'), '').replaceAll('"', '').trim();
  if (n.length <= 13) return n;
  final rest = n.substring(n.indexOf(' ') + 1);
  return rest.length <= 16 ? rest : rest.split(' ').first;
}

bool isMotorCategory(Category c) => const {'motorsport_stars', 'dream_garage', 'classic_cars', 'all_terrain'}.contains(c.id);

// Pist alanı (birim ≈ metre/2). Saha futboldaki gibi ekrana sabit sığar.
const _fw = 100.0, _fh = 150.0;
const _half = 4.6; // pist yarı genişliği
const _offAt = _half + 0.6; // aracın ortası bunu geçerse pist dışı sayılır
const _carU = 7.6 / 16; // araç çizim birimi (u) → pist birimi

const _gridSide = 2.6; // ızgarada orta çizgiden uzaklık
const _laps = 3;
const _points = [25, 18, 15, 12, 10, 8, 6, 4, 2, 1];
const _matchSeconds = 90.0; // güvenlik sınırı; yarış normalde 50-65 sn

/// Parkurlar: orta çizginin Catmull-Rom kontrol noktaları. Hepsi sol
/// düzlükte (x=12) yukarı doğru start alır; pit binası bu düzlüğün solunda.
const _layouts = <(String, List<Offset>)>[
  ('BOĞAZ GP', [
    Offset(12, 104), Offset(12, 50), Offset(18, 16), Offset(46, 9), Offset(80, 14), Offset(88, 38), Offset(66, 50), //
    Offset(46, 62), Offset(54, 82), Offset(86, 86), Offset(90, 118), Offset(78, 140), Offset(44, 143), Offset(16, 134),
  ]),
  ('ANADOLU OVALİ', [
    Offset(12, 100), Offset(12, 40), Offset(24, 11), Offset(50, 7), Offset(76, 11), Offset(88, 40), Offset(80, 75), //
    Offset(88, 110), Offset(76, 139), Offset(50, 143), Offset(24, 139),
  ]),
  ('KAPADOKYA VİRAJLARI', [
    Offset(12, 110), Offset(12, 32), Offset(24, 10), Offset(40, 16), Offset(42, 44), Offset(60, 48), Offset(64, 18), //
    Offset(84, 13), Offset(90, 40), Offset(80, 68), Offset(56, 76), Offset(58, 96), Offset(88, 104), Offset(90, 134), //
    Offset(60, 143), Offset(30, 141), Offset(14, 130),
  ]),
  ('EGE SAHİL', [
    Offset(12, 98), Offset(12, 30), Offset(30, 10), Offset(52, 24), Offset(70, 10), Offset(90, 24), Offset(72, 50), //
    Offset(58, 68), Offset(72, 86), Offset(90, 114), Offset(70, 141), Offset(48, 124), Offset(28, 142), Offset(12, 128),
  ]),
];

class _Track {
  _Track(this.name, List<Offset> ctrl) {
    const per = 60;
    final n = ctrl.length;
    for (var i = 0; i < n; i++) {
      final p0 = ctrl[(i - 1 + n) % n], p1 = ctrl[i], p2 = ctrl[(i + 1) % n], p3 = ctrl[(i + 2) % n];
      for (var k = 0; k < per; k++) {
        final t = k / per, t2 = t * t, t3 = t2 * t;
        pts.add(
          (p1 * 2 + (p2 - p0) * t + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2 + (p1 * 3 - p0 - p2 * 3 + p3) * t3) * 0.5,
        );
      }
    }
    cum.add(0);
    for (var i = 1; i <= pts.length; i++) {
      cum.add(cum.last + (pts[i % pts.length] - pts[i - 1]).distance);
    }
    length = cum.last;
    for (var i = 0; i < pts.length; i++) {
      final d = pts[(i + 1) % pts.length] - pts[i];
      tan.add(d / d.distance);
    }
    for (var i = 0; i < pts.length; i++) {
      final a = (i - 6 + pts.length) % pts.length, b = (i + 6) % pts.length;
      curve.add(_angle(tan[a], tan[b]).abs());
      bend.add(_angle(tan[a], tan[b]) / max(1e-6, (cum[b] - cum[a] + length) % length));
    }
  }

  final String name;
  final pts = <Offset>[];
  final cum = <double>[];
  final tan = <Offset>[];
  final curve = <double>[];

  /// İşaretli eğrilik (1 / yarıçap); + ise viraj [normal] yönüne döner.
  final bend = <double>[];

  /// [lane] keskin virajın içinde kalıyorsa dönülebilecek kadar dışarı alınır.
  double safeLane(int i, double lane) {
    final k = bend[i];
    if (k.abs() < 0.06 || lane * k <= 0) return lane;
    final most = max(0.0, 1 / k.abs() - 5.5);
    return lane.abs() > most ? most * lane.sign : lane;
  }
  late final double length;
  int get n => pts.length;

  static double _angle(Offset a, Offset b) => atan2(a.dx * b.dy - a.dy * b.dx, a.dx * b.dx + a.dy * b.dy);

  /// [guess] çevresinde en yakın nokta.
  int nearest(Offset p, int guess) {
    var best = guess, bd = double.infinity;
    for (var k = -30; k <= 30; k++) {
      final i = (guess + k + n) % n;
      final d = (pts[i] - p).distanceSquared;
      if (d < bd) {
        bd = d;
        best = i;
      }
    }
    return best;
  }

  /// [i]'den [dist] birim ilerideki indeks.
  int ahead(int i, double dist) {
    final step = length / n;
    return (i + (dist / step).round()) % n;
  }

  /// Pist ortasından sola dik birim vektör.
  Offset normal(int i) => Offset(-tan[i].dy, tan[i].dx);
}

final _tracks = [for (final (n, c) in _layouts) _Track(n, c)];

/// Bu yarışın parkuru (yarış başında seçilir).
var _track = _tracks.first;

class _Car {
  _Car(this.team, this.item, this.color)
    : hiz = _score(item, 0),
      zeka = _score(item, 1),
      samp = _score(item, 2),
      look = VehicleLook.forName(item?.name ?? '', color) {
    final f = vehicleFootprint(look);
    hl = (f.front + f.back) / 2 * _carU;
    hw = f.half * _carU;
    mid = (f.front - f.back) / 2 * _carU;
  }
  final int team;
  final Item? item;
  final Color color;
  final double hiz, zeka, samp;
  final VehicleLook look;

  /// Çizilen aracın yarı boyu, yarı eni ve ortasının [pos]'tan öne kayması.
  late final double hl, hw, mid;
  Offset get fwd => Offset(cos(h), sin(h));
  Offset get center => pos + fwd * mid;
  Offset pos = Offset.zero;
  double h = -pi / 2, v = 0, lane = 0, laneT = 0;
  int idx = 0, lap = -1;
  bool human = false, off = false;

  /// Çevrimiçi host: bu aracı misafir sürer (bot değil).
  bool remote = false;
  double? finishTime;
  double wobble = 0;

  /// Oyuncunun aracının o anki dönüş hızı (rad/sn): direksiyon yumuşakça döner.
  double turn = 0;

  /// Motosiklet mi (yarış motoru)? Virajda içeri yatar.
  bool get bike => look.type == VehicleKind.moto;

  /// Yalnız görüntü: aracın yatışı (rad, + sağa). Motosiklet virajın içine
  /// yatar, arabanın gövdesi dışa yaslanır. Dönüş hızı, yavaşlama (birim/sn²)
  /// ve tekerin dönüşü de buradan gelir.
  double lean = 0, yawRate = 0, slow = 0, spin = 0, _leanH = -pi / 2, _leanV = 0;
  void tickLean(double dt) {
    final rate = atan2(sin(h - _leanH), cos(h - _leanH)) / dt;
    _leanH = h;
    yawRate += (rate - yawRate) * min(1.0, dt * 10);
    slow += ((_leanV - v) / dt - slow) * min(1.0, dt * 10);
    _leanV = v;
    spin += v * dt * 0.9;
    if (look.type == VehicleKind.craft) return;
    final to = bike ? (rate * v * 0.012).clamp(-0.6, 0.6) : (rate * v * -0.0011).clamp(-0.06, 0.06);
    lean += (to - lean) * min(1.0, dt * 6);
  }

  /// Göstergedeki hız: aracın türüne göre gerçeğe yakın.
  int get kmh => (v / 33 * switch (look.type) {
    VehicleKind.f1 => 315,
    VehicleKind.moto => 300,
    VehicleKind.classic => 210,
    VehicleKind.craft => 90,
    _ => _dirt ? 150 : 230,
  }).round();

  /// Misafir: hosttan gelen son yön.
  double netH = -pi / 2;

  static double _score(Item? it, int i) {
    if (it == null) return 5;
    final v = it.scores.values.toList();
    return (i < v.length ? v[i] : 5).toDouble();
  }

  double get vmax => 25 + hiz * 1.0;
  double get progress => lap * _track.length + _track.cum[idx];
  String get name => item?.name ?? '';
}

class _MSim {
  /// 3 boyutlu görünümün kamerası.
  final rig = CamRig();
  final fx = _RaceFx();
  _MSim(MatchTeam a, MatchTeam b, {int seed = 7, int? layout, bool duel = false}) : rng = Random(seed) {
    layoutIndex = (layout ?? seed) % _tracks.length;
    _track = _tracks[layoutIndex];
    List<Item?> five(MatchTeam t) {
      final list = t.items.whereType<Item>().toList()
        ..sort((x, y) => y.scores.values.fold<int>(0, (p, q) => p + q).compareTo(x.scores.values.fold<int>(0, (p, q) => p + q)));
      // Seçilen sporcu öne: oyuncunun kendisi o olur.
      if (t.lead != null && list.remove(t.lead)) list.insert(0, t.lead!);
      return [for (var i = 0; i < 5; i++) i < list.length ? list[i] : null];
    }

    final fa = five(a), fb = five(b);
    // Izgara: güçlü pilotlar önde, takımlar karışık (bir senden, bir rakipten).
    final order = <_Car>[];
    for (var i = 0; i < 5; i++) {
      final mine = _Car(0, fa[i], a.color), theirs = _Car(1, fb[i], b.color);
      if (i == 0) mine.human = true;
      // Sen ilk sırada değil, ikinci sıradan başlarsın (yarışın tadı).
      order.addAll(i.isEven ? [theirs, mine] : [mine, theirs]);
    }
    all = cars = order;
    var i = 0, back = 0.0;
    for (var g = 0; g < cars.length; g++) {
      final c = cars[g], from = back + (g == 0 ? 5.0 : 5.2);
      // Virajda iç taraf sıkışır: kimseye değmeyen ilk yere kadar geri git.
      do {
        i = (i - 1 + _track.n) % _track.n;
        back = _track.length - _track.cum[i];
        c.pos = _track.pts[i] + _track.normal(i) * (g.isEven ? _gridSide : -_gridSide);
        c.h = atan2(_track.tan[i].dy, _track.tan[i].dx);
      } while (back < from || cars.take(g).any((o) => _overlap(o, c, 0.5) != null));
      c.idx = i;
      grid.add((c.pos, i));
      c.lane = g.isEven ? _gridSide : -_gridSide;
      c.laneT = 1.5 + g * 0.15; // önce düz kalkarlar
    }
    me = cars.firstWhere((c) => c.human);
    this.duel = duel;
  }

  /// Teke tek yarış: yalnız iki takımın baş pilotları (ızgaranın ilk iki aracı).
  /// Kapatılınca kalan sekiz araç da ızgaradaki yerlerinden katılır.
  bool get duel => cars.length == 2;
  set duel(bool v) => cars = v ? all.sublist(0, 2) : all;

  late final int layoutIndex;

  /// Başlangıç kutuları: yer ve pist noktası.
  final grid = <(Offset, int)>[];

  final Random rng;
  late List<_Car> cars;
  late final List<_Car> all;
  late _Car me;
  double time = 0, countdown = 4.2, banner = 0, nitro = 1, boost = 0;

  /// Çevrimiçi host: misafirin aracı için girdiler ve nitrosu.
  Offset rJoy = Offset.zero;
  bool rBrake = false;

  /// Misafirin direksiyonu; null ise eski sürüm ya da 2 boyutlu görünüm (yön yollar).
  double? rSteer;
  double nitro2 = 1, boost2 = 0;

  double _boostOf(_Car c) => c.remote ? boost2 : (c.human ? boost : 0);

  /// Çevrimiçi host: misafir NİTRO'ya bastı.
  void remoteNitro() {
    if (racing && nitro2 >= 1) {
      nitro2 = 0;
      boost2 = 1.6;
    }
  }
  String? bannerText;
  final events = <String>[];
  bool _done = false;
  bool get over => _done;
  int finishedCount = 0;

  bool get racing => countdown <= 0 && !_done;

  /// Sıralama: bitirenler bitiş zamanına göre, diğerleri ilerlemeye göre.
  List<_Car> standings() {
    final l = [...cars];
    l.sort((a, b) {
      final fa = a.finishTime, fb = b.finishTime;
      if (fa != null && fb != null) return fa.compareTo(fb);
      if (fa != null) return -1;
      if (fb != null) return 1;
      return b.progress.compareTo(a.progress);
    });
    return l;
  }

  (int, int) teamPoints() {
    final s = standings();
    // Teke tekte öndeki 1-0 öndedir.
    if (duel) return s.first.team == 0 ? (1, 0) : (0, 1);
    var a = 0, b = 0;
    for (var i = 0; i < s.length; i++) {
      if (s[i].team == 0) {
        a += _points[i];
      } else {
        b += _points[i];
      }
    }
    return (a, b);
  }

  /// Teke tekte öndekiyle arkadakinin arası (saniye).
  double get gap {
    final s = standings();
    if (s[1].finishTime != null) return s[1].finishTime! - s[0].finishTime!;
    return max(0.0, (s[0].progress - s[1].progress) / max(12.0, s[1].v));
  }

  int position(_Car c) => standings().indexOf(c) + 1;

  void _say(String s) {
    bannerText = s;
    banner = 1.5;
  }

  /// [steer] verilirse direksiyondur (-1 sol, 1 sağ) ve [joy] yalnız gazdır;
  /// verilmezse araç [joy]'un sahadaki yönüne döner.
  void step(double dt, Offset joy, {bool brake = false, bool useNitro = false, double? steer}) {
    if (_done) return;
    time += dt;
    banner = max(0, banner - dt);
    if (countdown > 0) {
      final before = countdown;
      countdown -= dt;
      for (final k in [3.2, 2.4, 1.6, 0.8]) {
        if (before > k && countdown <= k) events.add('beep');
      }
      if (countdown <= 0) {
        events.add('go');
        _say('BAŞLA!');
      }
      return;
    }
    nitro = min(1, nitro + dt / 9);
    boost = max(0, boost - dt);
    nitro2 = min(1, nitro2 + dt / 9);
    boost2 = max(0, boost2 - dt);
    if (useNitro && nitro >= 1) {
      nitro = 0;
      boost = 1.6;
      events.add('rev');
    }
    for (final c in cars) {
      if (c.human) {
        _drive(c, dt, joy, brake, steer);
      } else if (c.remote) {
        _drive(c, dt, rJoy, rBrake, rSteer);
      } else {
        _ai(c, dt);
      }
    }
    _collide(dt);
    for (final c in cars) {
      final prev = c.idx;
      c.idx = _track.nearest(c.pos, c.idx);
      if (prev > _track.n * 0.8 && c.idx < _track.n * 0.2) {
        c.lap++;
        if (c.lap >= _laps && c.finishTime == null) {
          c.finishTime = time;
          finishedCount++;
          if (c.human) {
            final p = position(c);
            _say(p == 1 ? 'KAZANDIN! P1' : 'BİTİŞ: P$p');
            events.add(p <= 3 ? 'score' : 'finish');
          } else if (finishedCount == 1) {
            _say('${_label(c)} kazandı');
          }
        } else if (c.human && c.lap > 0 && c.lap < _laps) {
          _say(c.lap == _laps - 1 ? 'SON TUR!' : 'TUR ${c.lap + 1}/$_laps');
          events.add('lap');
        }
      } else if (prev < _track.n * 0.2 && c.idx > _track.n * 0.8) {
        c.lap--;
      }
      final d = (c.pos - _track.pts[c.idx]).distance;
      final wasOff = c.off;
      c.off = d > _offAt;
      if (c.human && c.off && !wasOff && time - _skidAt > 1.5) {
        _skidAt = time;
        events.add('skid');
      }
    }
    // Sen bitirince diğerleri 4 sn daha sürer, sonra sıra kesinleşir.
    // Çevrimiçide iki gerçek pilotun da bitirmesi beklenir.
    final pilots = cars.where((c) => c.human || c.remote);
    if (pilots.every((c) => c.finishTime != null && time - c.finishTime! > 4)) _done = true;
    if (finishedCount == cars.length || time >= _matchSeconds) _done = true;
  }

  /// Host → misafir: yarışın tüm durumu.
  Map<String, dynamic> snapshot() => {
    'ly': layoutIndex,
    't': time,
    'cd': countdown,
    'bn': banner,
    'bt': bannerText,
    'n2': nitro2,
    'b2': boost2,
    'dn': _done,
    'fc': finishedCount,
    'cs': [
      for (final c in cars)
        [c.pos.dx, c.pos.dy, c.h, c.v, c.idx, c.lap, c.off ? 1 : 0, c.finishTime ?? -1, c.wobble],
    ],
  };

  /// Misafir: iki durum arasında araçları son hız ve dönüşleriyle sürdürür.
  void glide(double dt) {
    _net += dt;
    if (!racing || _net > 0.25) return;
    for (final c in cars) {
      c.h += c.turn * dt;
      c.pos += c.fwd * c.v * dt;
      _keepIn(c);
    }
  }

  double _net = 0, _netT = 0;

  /// Misafir: hostun durumunu uygular. Kendi aracının nitrosu benim göstergemdir.
  void apply(Map<String, dynamic> m) {
    _track = _tracks[(m['ly'] as num).toInt() % _tracks.length];
    final before = countdown;
    final myFinish = me.finishTime, myLap = me.lap;
    final wasOff = me.off;
    _net = 0;
    time = (m['t'] as num).toDouble();
    final gap = time - _netT;
    _netT = time;
    countdown = (m['cd'] as num).toDouble();
    banner = (m['bn'] as num).toDouble();
    bannerText = m['bt'] as String?;
    nitro = (m['n2'] as num).toDouble();
    boost = (m['b2'] as num).toDouble();
    _done = m['dn'] == true;
    finishedCount = (m['fc'] as num).toInt();
    final cs = m['cs'] as List;
    // Eski sürümdeki ev sahibi 10 araçla yarıştırır.
    if ((cs.length == 2) != duel) duel = cs.length == 2;
    for (var i = 0; i < cars.length && i < cs.length; i++) {
      final c = cars[i], x = (cs[i] as List).cast<num>();
      // Çarpışma gibi ani kaymalar iki duruma yayılır: araç sıçramadan yerine oturur.
      final to = Offset(x[0].toDouble(), x[1].toDouble()), miss = c.pos - to;
      c.pos = gap > 0.03 && gap < 0.5 && miss.distance < 3 ? to + miss * 0.5 : to;
      // Dönüş hızı iki durumun farkından bulunur (glide için).
      c.turn = gap > 0.01 && gap < 0.5 ? (_wrap(x[2] - c.netH) / gap).clamp(-3.6, 3.6) : 0;
      c.h = c.netH = x[2].toDouble();
      c.v = x[3].toDouble();
      c.idx = x[4].toInt();
      c.lap = x[5].toInt();
      c.off = x[6] == 1;
      c.finishTime = x[7] < 0 ? null : x[7].toDouble();
      c.wobble = x[8].toDouble();
    }
    for (final k in [3.2, 2.4, 1.6, 0.8]) {
      if (before > k && countdown <= k) events.add('beep');
    }
    if (before > 0 && countdown <= 0) events.add('go');
    if (me.off && !wasOff) events.add('skid');
    if (myFinish == null && me.finishTime != null) {
      final p = position(me);
      _say(p == 1 ? 'KAZANDIN! P1' : 'BİTİŞ: P$p');
      events.add(p <= 3 ? 'score' : 'finish');
    } else if (me.lap > myLap && me.lap > 0 && me.lap < _laps) {
      _say(me.lap == _laps - 1 ? 'SON TUR!' : 'TUR ${me.lap + 1}/$_laps');
      events.add('lap');
    }
  }

  void _move(_Car c, double dt) {
    var cap = c.vmax * (_boostOf(c) > 0 ? 1.3 : 1);
    if (c.off) cap *= 0.45;
    if (c.v > cap) c.v = max(cap, c.v - 40 * dt);
    c.pos += Offset(cos(c.h), sin(c.h)) * c.v * dt;
    _keepIn(c);
  }

  /// Aracın hiçbir köşesi haritadan taşmaz.
  void _keepIn(_Car c) {
    final f = c.fwd, m = c.center;
    final ex = f.dx.abs() * c.hl + f.dy.abs() * c.hw, ey = f.dy.abs() * c.hl + f.dx.abs() * c.hw;
    c.pos += Offset(m.dx.clamp(ex, _fw - ex) - m.dx, m.dy.clamp(ey, _fh - ey) - m.dy);
  }

  void _turn(_Car c, double target, double dt, double rate) {
    var d = target - c.h;
    while (d > pi) {
      d -= 2 * pi;
    }
    while (d < -pi) {
      d += 2 * pi;
    }
    c.h += d.clamp(-rate * dt, rate * dt);
  }

  static double _wrap(double a) => atan2(sin(a), cos(a));

  /// Aracın bulunduğu şeritte yolun ilerisine bakan yön (yol tutma yardımı).
  double _roadDir(_Car c) {
    final ti = _track.ahead(c.idx, 7 + c.v * 0.3);
    final lane = _track.safeLane(ti, _lat(c).clamp(-_half + 1.2, _half - 1.2));
    final d = _track.pts[ti] + _track.normal(ti) * lane - c.pos;
    return atan2(d.dy, d.dx);
  }

  /// Direksiyonun yetişebileceği hız: dar viraj yaklaşınca araç biraz yavaşlar.
  double _cornerSpeed(_Car c) {
    var k = 0.01;
    for (var d = 0.0; d <= 16; d += 2) {
      k = max(k, _track.bend[_track.ahead(c.idx, d)].abs());
    }
    return 2.6 / k;
  }

  void _drive(_Car c, double dt, Offset joy, bool brake, double? steer) {
    final m = joy.distance.clamp(0.0, 1.0);
    if (c.finishTime != null) {
      _ai(c, dt);
      return;
    }
    // NİTRO tek başına da gaz verir: duran araç basınca kalkar.
    final push = m > 0.2, gas = push || _boostOf(c) > 0;
    var turn = 0.0;
    if (steer != null) {
      // Direksiyon dönüş hızını verir: bırakınca araç olduğu yöne düz gider,
      // geri savrulmaz. Direksiyon ortadayken yolu hafifçe kendisi tutar.
      final hold = 1 - steer.abs();
      // Motosiklet ince ve çeviktir: direksiyonu daha yumuşak, yolu daha sıkı tutar.
      if (c.v > 1) turn = (_wrap(_roadDir(c) - c.h) * (c.bike ? 3.8 : 3.2)).clamp(-1.8, 1.8) * hold;
      turn = (turn + steer * (c.bike ? 2.4 : 2.7)) * (0.35 + 0.65 * min(1.0, c.v / 10));
    } else if (gas) {
      var to = push ? atan2(joy.dy, joy.dx) : _roadDir(c);
      // Joystick aşağı yukarı yolu gösteriyorsa yola doğru yumuşar.
      final road = _wrap(_roadDir(c) - to);
      if (road.abs() < 0.5) to += road * 0.6;
      turn = (_wrap(to - c.h) * 7).clamp(-3.6, 3.6);
    }
    c.turn += (turn - c.turn) * min(1.0, dt * (steer != null ? (c.bike ? 6 : 8) : 18));
    c.h += c.turn * dt;
    if (gas) {
      // Direksiyonla sürerken gaz tamdır; sert dönüşte araç biraz yavaşlar.
      final power = steer != null ? 1 - 0.3 * steer.abs() : (push ? 0.35 + 0.65 * m : 1.0);
      var target = c.vmax * power * (_boostOf(c) > 0 ? 1.3 : 1);
      if (steer != null) target = min(target, max(c.vmax * 0.5, _cornerSpeed(c)));
      c.v += (target - c.v).clamp(-20 * dt, 16 * dt);
    } else {
      c.v = max(0, c.v - 7 * dt);
    }
    if (brake) c.v = max(0, c.v - 34 * dt);
    _move(c, dt);
  }

  void _ai(_Car c, double dt) {
    // Şerit: ara sıra değişir. Pistin bir yanında kalınır ki geçene yer olsun.
    c.laneT -= dt;
    if (c.laneT <= 0) {
      c.laneT = 1.5 + rng.nextDouble() * 2.5;
      c.lane = (rng.nextBool() ? 1 : -1) * (1.2 + rng.nextDouble() * 1.5);
    }
    final lat = _lat(c), nrm = _track.normal(c.idx);
    var follow = double.infinity;
    // Önde, yolumuzu kesen en yakın araç
    _Car? block;
    var blockGap = double.infinity;
    for (final o in cars) {
      if (o == c) continue;
      final gap = _along(c, o) - c.hl - o.hl;
      if (gap < -1 || gap > 34) continue;
      final side = (_lat(o) - lat).abs(), need = c.hw + o.hw;
      final vo = max(0.0, _pace(c, o, o.v));
      if (side < need + 0.25) {
        // Arkasındayız: arayı koruyacak kadar hız
        follow = min(follow, vo + sqrt(2 * 18 * max(0.0, gap - 0.8)) + min(0.0, gap - 0.8) * 3);
      }
      if (gap < 5 + max(0.0, c.v - vo) * 1.1 && vo < c.v + 2 && gap < blockGap && side < need + 0.4) {
        block = o;
        blockGap = gap;
      }
    }
    // Sollama: yanında tam bir araç boşluğu kalan taraftan geç.
    if (block != null) {
      final o = block, slow = o.v < 8;
      final need = c.hw + o.hw + 0.6, ol = _lat(o), limit = slow ? _offAt + 0.8 : _offAt - 0.8;
      double? best;
      for (final l in [ol - need, ol + need]) {
        if (l.abs() > limit || !_sideFree(c, l, o)) continue;
        if (best == null || (l - lat).abs() < (best - lat).abs()) best = l;
      }
      if (best != null) {
        c.lane = best;
        c.laneT = 0.9;
        // Duran aracın dibinde kaldıysa yanına doğru kayarak kurtulur.
        if (slow && blockGap < 4 && c.v < 8) c.pos += nrm * (best - lat).clamp(-5.0, 5.0) * dt;
      }
    }
    // Yanımızda araç varken onun üstüne kırma.
    var lo = -_offAt - 0.8, hi = _offAt + 0.8;
    for (final o in cars) {
      if (o == c || _along(c, o).abs() > c.hl + o.hl + 1.2) continue;
      final ol = _lat(o), need = c.hw + o.hw + 0.4;
      if ((ol - lat).abs() < need * 0.6) continue; // tam önde ya da arkada
      if (ol > lat) {
        hi = min(hi, ol - need);
      } else {
        lo = max(lo, ol + need);
      }
    }
    final lane = lo > hi ? (lo + hi) / 2 : c.lane.clamp(lo, hi);
    final look = 6 + c.v * 0.3;
    final ti = _track.ahead(c.idx, look);
    final target = _track.pts[ti] + _track.normal(ti) * _track.safeLane(ti, lane);
    _turn(c, atan2(target.dy - c.pos.dy, target.dx - c.pos.dx), dt, 3.2);
    // Önümüzdeki virajın keskinliğine göre hız
    var curve = 0.0;
    for (var k = 1; k <= 6; k++) {
      curve = max(curve, _track.curve[_track.ahead(c.idx, k * 5.0)]);
    }
    final corner = (curve * (0.76 - c.zeka * 0.032)).clamp(0.0, 0.55);
    // Hata: zayıf pilot ara sıra geniş açar
    c.wobble = max(0, c.wobble - dt);
    if (c.wobble <= 0 && rng.nextDouble() < dt * (0.08 - c.samp * 0.007)) c.wobble = 0.7;
    final skill = 0.93 + c.hiz * 0.012;
    // Tamamen durmaz: takılırsa yavaşça yanından süzülür.
    final vt = min(c.vmax * skill * (1 - corner) * (c.wobble > 0 ? 0.7 : 1), max(5.0, follow));
    c.v += (vt - c.v).clamp(-26 * dt, 13 * dt);
    _move(c, dt);
  }

  /// Aracın pist ortasından yana uzaklığı (sol +).
  double _lat(_Car c) {
    final d = c.center - _track.pts[c.idx], n = _track.normal(c.idx);
    return d.dx * n.dx + d.dy * n.dy;
  }

  /// [o], [c]'nin pist boyunca ne kadar önünde (arkadaysa eksi).
  double _along(_Car c, _Car o) {
    final l = _track.length;
    final d = (_track.cum[o.idx] - _track.cum[c.idx] + l * 1.5) % l - l / 2;
    return d + o.mid - c.mid;
  }

  /// [o]'nun [c] yönündeki hızı; aynı yöne gidenlerde (virajda da) hızı aynen.
  static double _pace(_Car c, _Car o, double v) {
    final k = c.fwd.dx * o.fwd.dx + c.fwd.dy * o.fwd.dy;
    return k > 0.75 ? v : v * k;
  }

  /// [c], [lane]'e geçerse [skip] dışındaki araçlardan birine değer mi?
  bool _sideFree(_Car c, double lane, _Car skip) {
    final lat = _lat(c);
    for (final o in cars) {
      if (o == c || o == skip) continue;
      final gap = _along(c, o).abs() - c.hl - o.hl;
      if (gap > 1.5) continue;
      final ol = _lat(o), need = c.hw + o.hw + 0.3;
      if (ol > min(lat, lane) - need && ol < max(lat, lane) + need) return false;
    }
    return true;
  }

  /// İki aracın (yönüyle dönen dikdörtgenler) iç içe geçme derinliği ve
  /// [a]'dan [b]'ye en kısa ayrılma yönü. Değmiyorlarsa null.
  static (Offset, double)? _overlap(_Car a, _Car b, [double skin = 0]) {
    final d = b.center - a.center;
    final reach = a.hl + a.hw + b.hl + b.hw + skin;
    if (d.distanceSquared > reach * reach) return null;
    final fa = a.fwd, fb = b.fwd;
    var best = double.infinity;
    var dir = Offset.zero;
    for (final x in [fa, Offset(-fa.dy, fa.dx), fb, Offset(-fb.dy, fb.dx)]) {
      double r(_Car c, Offset f) => (f.dx * x.dx + f.dy * x.dy).abs() * c.hl + (-f.dy * x.dx + f.dx * x.dy).abs() * c.hw;
      final p = d.dx * x.dx + d.dy * x.dy;
      final depth = r(a, fa) + r(b, fb) + skin - p.abs();
      if (depth <= 0) return null;
      if (depth < best) {
        best = depth;
        dir = p < 0 ? -x : x;
      }
    }
    return (dir, best);
  }

  /// Araçlar arasında bırakılan ince pay: kalabalıkta kalan küçük hata görünmez.
  static const _skin = 0.12;

  void _collide(double dt) {
    for (var pass = 0; pass < 6; pass++) {
      var hit = false;
      for (var i = 0; i < cars.length; i++) {
        for (var j = i + 1; j < cars.length; j++) {
          final a = cars[i], b = cars[j];
          final o = _overlap(a, b, _skin);
          if (o == null) continue;
          hit = true;
          final (n, depth) = o;
          // Hız yalnız ilk turda değişir; sonraki turlar kalabalığı ayırır.
          if (pass == 0) _bump(a, b, n, dt);
          final before = a.pos;
          a.pos -= n * (depth / 2);
          _keepIn(a);
          // Kenara dayanan aracın gidemediği yolu öbürü gider.
          final went = before - a.pos;
          final rest = depth - max(0.0, went.dx * n.dx + went.dy * n.dy);
          final from = b.pos;
          b.pos += n * rest;
          _keepIn(b);
          final gone = b.pos - from;
          final left = rest - (gone.dx * n.dx + gone.dy * n.dy);
          if (left > 1e-6) {
            a.pos -= n * left;
            _keepIn(a);
          }
        }
      }
      if (!hit) break;
    }
  }

  /// Çarpışmanın hıza etkisi. Burnuyla vuran, öndekinin hızına iner; yandan
  /// sürtünen çok az yavaşlar.
  double _crashAt = -9, _skidAt = -9;

  void _bump(_Car a, _Car b, Offset n, double dt) {
    final va = a.v, vb = b.v;
    void one(_Car c, double cv, _Car o, double ov, Offset to) {
      final f = c.fwd;
      final nose = f.dx * to.dx + f.dy * to.dy;
      if (nose > 0.7) {
        final along = _pace(c, o, ov);
        // Ağır ağır itebilir: kilitlenen kalabalık çözülür.
        if (cv > along) c.v = max(min(cv, 5.0), along * 0.97);
      } else if (nose > -0.7) {
        c.v *= 1 - 0.25 * dt;
      }
    }

    one(a, va, b, vb, n);
    one(b, vb, a, va, -n);
    final rel = a.fwd * va - b.fwd * vb;
    if ((a.human || b.human) && rel.dx * n.dx + rel.dy * n.dy > 6 && time - _crashAt > 0.8) {
      // Temas sürdükçe her adımda değil, bir kez ses çıkar.
      _crashAt = time;
      events.add('crash');
    }
  }
}

// ======================================================================= ekran

class MotorMatchScreen extends StatefulWidget {
  const MotorMatchScreen({super.key, required this.me, required this.rival, this.tournament, this.layout, this.dirt = false, this.link});
  final MatchTeam me, rival;
  final bool dirt;

  /// Parkur (boşsa rastgele).
  final int? layout;
  final String? tournament;

  /// Çevrimiçi: iki telefon aynı yarışı görür. Yarışı host (küçük koltuk)
  /// yönetir; misafir yalnız joystick, fren ve nitro basışını yollar.
  final MatchLink? link;

  @override
  State<MotorMatchScreen> createState() => _MotorMatchScreenState();
}

class _MotorMatchScreenState extends State<MotorMatchScreen> with SingleTickerProviderStateMixin {
  late final _MSim sim = (() {
    _dirt = widget.dirt;
    // Misafir: yarış hostun sırasıyla kurulur (0 = host); parkur hosttan gelir.
    return _MSim(_guestView ? widget.rival : widget.me, _guestView ? widget.me : widget.rival, seed: Random().nextInt(1 << 20), layout: widget.layout, duel: !JoySettings.teamRace);
  })();

  bool get _guestView => widget.link != null && !widget.link!.host;

  // ------------------------------------------------------------ çevrimiçi
  bool _offline = false;

  /// Çevrimiçi maç erken bitti: 'disconnect' ya da 'noshow'.
  String? _cut;
  MatchLink? get _link => _offline ? null : widget.link;
  bool get _guest => _link != null && !_link!.host;
  int _nitros = 0, _seenNitros = 0;
  Timer? _net;

  Color _col(int team) => (team == 0) != _guestView ? widget.me.color : widget.rival.color;

  /// Benim puanım önce.
  (int, int) _myPoints() {
    final (a, b) = sim.teamPoints();
    return _guestView ? (b, a) : (a, b);
  }

  void _openLink() {
    final l = widget.link!;
    // Izgarada ilk araç ikinci takımın (misafirin) en iyi pilotu.
    final guestCar = sim.cars.firstWhere((c) => c.team == 1);
    if (l.host) {
      guestCar.remote = true;
    } else {
      sim.me.human = false;
      guestCar.human = true;
      sim.me = guestCar;
    }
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
        final joy = _joy;
        l.sendInput({'j': [joy.dx, joy.dy], 's': _steer, 'b': _braking, 'n': _nitros, 'd': 1});
      }
    });
  }
  late final GameTicker _ticker = GameTicker(_tick);
  final _audio = MatchAudio();
  Duration _last = Duration.zero;
  /// Joystick'in ekrandaki hâli. 3 boyutta kamera aracın arkasındadır: yukarı
  /// itmek ileri, yana itmek dönüş, aşağı çekmek frendir.
  Offset _raw = Offset.zero;
  Offset get _joy => view3dOn ? chaseSteer(_raw, sim.me.h) : landJoy(context, _raw);
  double? get _steer => view3dOn ? JoySettings.fine(_raw.dx) : null;
  bool get _braking => _brake || (view3dOn && chaseBrake(_raw));
  bool _brake = false, _nitro = false, _ended = false;

  /// Yarış başladı ama aracın duruyor: gazın joystick'te olduğunu söyle.
  bool get _idle => sim.racing && sim.me.finishTime == null && sim.me.v < 1 && !_braking;

  Widget _gasHint(EdgeInsets pad) => Positioned(
    key: const ValueKey('gasHint'),
    left: pad.left + 14,
    bottom: pad.bottom + 170 * max(1.0, JoySettings.scale),
    child: IgnorePointer(
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        decoration: BoxDecoration(color: const Color(0xDD14161C), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFE6B53A), width: 2)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform.translate(
              offset: Offset(0, -2 * sin(_last.inMilliseconds / 130)),
              child: const Icon(Icons.keyboard_double_arrow_up_rounded, size: 28, color: Color(0xFFFFE15A)),
            ),
            Text(L('JOYSTICK\'İ İLERİ İT'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white)),
          ],
        ),
      ),
    ),
  );

  @override
  void initState() {
    super.initState();
    allowLandscape();
    if (widget.link != null) _openLink();
    _ticker.start();
    _audio.start();
    _audio.startEngine();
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
      // Eski sürümdeki misafir teke teki bilmez: onunla 10 araç yarışır.
      if (sim.duel && sim.countdown > 0 && j != null && inp['d'] == null) sim.duel = false;
      sim.rJoy = j == null ? Offset.zero : Offset((j[0] as num).toDouble(), (j[1] as num).toDouble());
      sim.rBrake = inp['b'] == true;
      sim.rSteer = (inp['s'] as num?)?.toDouble().clamp(-1.0, 1.0);
      final n = (inp['n'] as num?)?.toInt() ?? 0;
      while (_seenNitros < n) {
        _seenNitros++;
        sim.remoteNitro();
      }
    }
    if (_guest) {
      // Misafir hesaplamaz: yarışı hosttan alır.
      if (_nitro) _nitros++;
      _nitro = false;
      sim.glide(dt);
    } else {
      var left = dt;
      final joy = _joy, brake = _braking, steer = _steer;
      while (left > 0) {
        final s = min(1 / 120, left);
        sim.step(s, joy, brake: brake, useNitro: _nitro, steer: steer);
        _nitro = false;
        left -= s;
      }
    }
    for (final c in sim.cars) {
      c.tickLean(dt);
    }
    sim.fx.tick(sim, dt);
    for (final e in sim.events) {
      switch (e) {
        case 'beep':
          _audio.play('beep', volume: 0.8);
        case 'go':
          _audio.play('beep_go', volume: 0.9);
          _audio.play('goal', volume: 0.4);
        case 'rev':
          _audio.play('rev', volume: 0.8);
          HapticFeedback.mediumImpact();
        case 'crash':
          sim.fx.sparks(sim.me);
          _audio.play('crash', volume: 0.7);
          HapticFeedback.heavyImpact();
        case 'skid':
          _audio.play('skid', volume: 0.6);
        case 'lap':
          _audio.play('ooh', volume: 0.4);
        case 'score':
          _audio.play('goal', volume: 0.7);
        case 'finish':
          _audio.play('applause', volume: 0.7);
      }
    }
    sim.events.clear();
    _audio.engine(sim.me.v / sim.me.vmax);
    _audio.intensity(sim.racing ? 0.5 : 0.2);
    if (sim.over && !_ended) {
      _ended = true;
      _audio.engine(0);
      _audio.play('whistle_end', volume: 0.5);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: const Color(0xFF101418),
      body: Stack(
        children: [
          Positioned.fill(child: sportCanvas(context, (t) => _CircuitPainter(sim, _col(0), _col(1), t), pad.top + 84)),
          scoreboardAt(context, _scoreboard()),
          nameStripAt(context, _nameStrip()),
          Positioned(
            top: pad.top + 12,
            left: pad.left + 12,
            child: PixelCloseButton(onTap: () => Navigator.pop(context)),
          ),
          if (sim.countdown > 0) Positioned(top: pad.top + (isLand(context) ? 74 : 150), left: 0, right: 0, child: Center(child: _lights())),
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
                      fontSize: 23,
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
              height: 212 + pad.bottom,
              padding: EdgeInsets.fromLTRB(14, 10, 14, 8 + pad.bottom),
              child: sideRow(
                context,
                GameJoystick(size: 150, onChanged: (v) => _raw = v),
                SizedBox(
                    width: 206,
                    height: 186,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: GameOrb(
                            label: L('NİTRO'),
                            sprite: 'flame',
                            size: 100,
                            ramp: rampOrange,
                            charge: sim.nitro,
                            onDown: () => _nitro = true,
                          ),
                        ),
                        Positioned(
                          right: 106,
                          bottom: 0,
                          child: GameOrb(
                            label: L('FREN'),
                            sprite: 'shield',
                            size: 84,
                            ramp: rampRed,
                            onDown: () => _brake = true,
                            onUp: () => _brake = false,
                          ),
                        ),
                      ],
                    ),
                  ),
                inset: 14,
              ),
            ),
          ),
          if (_idle) _gasHint(pad),
          if (_link != null && !_link!.started)
            Positioned.fill(
              child: ColoredBox(
                color: const Color(0xDD101418),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFFFFB13A))),
                      const SizedBox(height: 16),
                      Text(
                        _link?.connected == false ? L('Bağlanılıyor…') : 'Rakip bekleniyor… ${_link?.waitLeft ?? 0} sn',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                      const SizedBox(height: 6),
                      Text(L('Aynı pistte yarışacaksınız'), style: TextStyle(fontSize: 13, color: Colors.white70)),
                    ],
                  ),
                ),
              ),
            ),
          if (sim.over) Positioned.fill(child: HidePause(child: _endView())),
          if (widget.link != null && (_cut != null || sim.over))
            Positioned.fill(
              child: Builder(builder: (_) {
                final (a, b) = _myPoints();
                return OnlineVerdict(link: widget.link!, mine: _cut == 'noshow' ? 1 : a, theirs: _cut == 'noshow' ? 0 : b, reason: _cut ?? 'final');
              }),
            ),
        ],
      ),
    );
  }

  Widget _lights() {
    // 4 ışık sırayla yanar, hepsi sönünce yarış başlar.
    final lit = ((4.2 - sim.countdown) / 0.8).floor().clamp(0, 4);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: const Color(0xEE111114), borderRadius: BorderRadius.circular(14)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_track.name, style: TextStyle(fontFamily: pixelFont, fontSize: 13, letterSpacing: 2, color: Color(0xFFFFB13A))),
          const SizedBox(height: 8),
          Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 4; i++)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 6),
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < lit ? const Color(0xFFFF2A2A) : const Color(0xFF3A1414),
                boxShadow: i < lit ? const [BoxShadow(color: Color(0xAAFF2A2A), blurRadius: 12)] : null,
              ),
            ),
        ],
          ),
        ],
      ),
    );
  }

  Widget _scoreboard() {
    final (a, b) = _myPoints();
    final lap = (sim.me.lap + 1).clamp(1, _laps);
    Widget side(MatchTeam team, int s, bool left) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!left && !sim.duel) Text('$s', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 24, )),
        if (!left && !sim.duel) const SizedBox(width: 8),
        Container(width: 10, height: 26, decoration: BoxDecoration(color: team.color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 84),
          child: Text(
            team.name.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
          ),
        ),
        if (left && !sim.duel) const SizedBox(width: 8),
        if (left && !sim.duel) Text('$s', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 24, )),
      ],
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      decoration: BoxDecoration(
        color: const Color(0xE60D0D11),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          side(widget.me, a, true),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('P${sim.position(sim.me)}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Color(0xFFFFB13A))),
                Text(Lf('TUR {n}', {'n': '$lap/$_laps'}), style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white54)),
              ],
            ),
          ),
          side(widget.rival, b, false),
        ],
      ),
    );
  }

  /// Futboldaki gibi isimler üstte: canlı sıralama şeridi.
  Widget _nameStrip() {
    final st = sim.standings();
    Widget chip(int i) {
      final c = st[i];
      return FittedBox(fit: BoxFit.scaleDown, child: Container(
        margin: const EdgeInsets.all(1.5),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: c.human ? const Color(0xFF3A3010) : const Color(0xCC111418),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: c.human ? const Color(0xFFFFE15A) : const Color(0x22FFFFFF)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${i + 1}', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Colors.white54, height: 1)),
            const SizedBox(width: 3),
            Container(width: 3, height: 9, color: c.color),
            const SizedBox(width: 3),
            Text(
              i == 1 && sim.duel && sim.racing ? '${_label(c)}  +${sim.gap.toStringAsFixed(1)} ${L('sn')}' : _label(c),
              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, height: 1, color: c.human ? const Color(0xFFFFE15A) : Colors.white),
            ),
          ],
        ),
      ));
    }

    return Wrap(alignment: WrapAlignment.center, children: [for (var i = 0; i < st.length; i++) chip(i)]);
  }

  Widget _endView() {
    final (a, b) = _myPoints();
    final win = a > b;
    final st = sim.standings();
    return Container(
      color: const Color(0xDD000000),
      alignment: Alignment.center,
      child: PixelCard(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            win ? L('KAZANDIN!') : (a == b ? L('BERABERE') : L('KAYBETTİN')),
            style: TextStyle(fontFamily: pixelFont, fontSize: 27, color: win ? const Color(0xFFFFE15A) : Colors.white),
          ),
          if (!sim.duel) Text(Lf('{0} - {1} puan', {'0': '$a', '1': '$b'}), style: TextStyle(fontFamily: pixelFont, fontSize: 22, )),
          const SizedBox(height: 12),
          for (var i = 0; i < st.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1.5),
              child: SizedBox(
                width: 260,
                child: Row(
                  children: [
                    SizedBox(width: 30, child: Text('P${i + 1}', style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white70))),
                    Container(width: 8, height: 16, color: st[i].color),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _label(st[i]),
                        style: TextStyle(fontWeight: FontWeight.w800, color: st[i].human ? const Color(0xFFFFE15A) : Colors.white),
                      ),
                    ),
                    Text(sim.duel ? (st[i].finishTime == null ? '-' : '${(st[i].finishTime! - 4.2).toStringAsFixed(1)} ${L('sn')}') : '+${_points[i]}', style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white70)),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 18),
          PixelButton(width: 240, label: trUpper(widget.tournament != null ? L('Devam') : L('Bitir')), onTap: () => Navigator.pop(context, (a, b))),
        ],
      )),
    );
  }
}

// ======================================================================= pist

/// Takip kamerasında joystick → gaz ve saha yönü. [yaw]: aracın yönü.
/// Dönüşü asıl direksiyon (`steer`) belirler; yön yalnız direksiyonu bilmeyen
/// eski sürümdeki rakip içindir, o yüzden aracın az yanını gösterir.
Offset chaseSteer(Offset j, double yaw) {
  final m = j.distance;
  if (m < 0.01 || chaseBrake(j)) return Offset.zero;
  final a = JoySettings.fine(j.dx) * 0.35;
  return Offset(cos(yaw + a), sin(yaw + a)) * m;
}

/// Joystick aşağı çekilmiş mi (fren)?
bool chaseBrake(Offset j) => j.dy > 0.45 && j.dx.abs() < j.dy * 0.8;

class _CircuitPainter extends CustomPainter {
  _CircuitPainter(this.sim, this.c0, this.c1, this.top);
  final _MSim sim;
  final Color c0, c1;
  final double top;

  // ---------------------------------------------------------------- 3 boyut
  /// Pist birimi → saha birimi (100x150 → 40x60).
  static const _k = 0.4;
  static final Map<String, List<Offset>> _treeCache = {};

  static List<Offset> get _trees => _treeCache[_track.name] ??= () {
    final r = Random(4);
    return [
      for (var i = 0; i < 34; i++)
        if (Offset(12 + r.nextDouble() * 76, 14 + r.nextDouble() * 122) case final p when _track.pts.every((q) => (q - p).distance > _half + 5)) p,
    ];
  }();

  static final _marshalCache = <String, List<Offset>>{};

  /// Pist görevlileri: yolun dışında, başka bir yol parçasına girmeyen noktalar.
  static List<Offset> get _marshals => _marshalCache[_track.name] ??= [
    for (var i = 7; i < _track.n; i += 22)
      for (final sd in [-1.0, 1.0])
        if (_track.pts[i] + _track.normal(i) * sd * (_half + 5.2) case final p when (i ~/ 22).isEven == sd > 0 && _track.pts.every((q) => (q - p).distance > _half + 3.6)) p,
  ];

  void _paint3d(Canvas canvas, Size size) {
    final land = size.width > size.height;
    final me = sim.me;
    final cam = sim.rig.chase(
      size,
      target: me.pos * _k + Offset(sin(sim.time * 47), cos(sim.time * 39)) * 0.035 * sim.fx.shake,
      heading: me.h,
      dist: 11,
      focal: (land ? size.width * 0.5 : size.width * 1.12) * (1.05 - 0.12 * sim.fx.rush),
      bounds: field3d.inflate(1.2),
      pitch: land ? 0.36 : 0.42,
    );
    paintStadium3d(canvas, size, cam, c0: c0, c1: c1, time: sim.time, surface: _dirt ? const Color(0xFF6E8A3A) : const Color(0xFF2F6E3A), excite: sim.banner > 0 ? 0.8 : 0.0, crowd: CrowdStyle.motor, stand: const Color(0xFF2A2E38));

    final m = Mesh3D(cam);
    (double, double, double) g(Offset p, [double z = 0]) => (p.dx * _k, p.dy * _k, z);
    for (var y = 0.0; y < _fh; y += 10) {
      m.ground(Rect.fromLTWH(0, y * _k, 40, 5 * _k), _dirt ? const Color(0xFF75903F) : const Color(0xFF32753D));
    }
    grass(m, cam, size);
    final n = _track.n;
    // Yalnız kameranın önündeki parçalar
    final seen = [for (final p in _track.pts) onView(cam, size, p * _k, 3.5)];
    void band(double a, double b, Color Function(int i) col, {bool Function(int i)? when, int step = 1}) {
      for (var i = 0; i < n; i += step) {
        final j = (i + step) % n;
        if (!seen[i] && !seen[j]) continue;
        if (when != null && !when(i)) continue;
        final p = _track.pts[i], q = _track.pts[j], np = _track.normal(i), nq = _track.normal(j);
        m.poly([g(p + np * a), g(p + np * b), g(q + nq * b), g(q + nq * a)], _hazed(col(i), cam.depth(p * _k)));
      }
    }

    final side = _dirt ? const Color(0xFF8A6A3E) : const Color(0xFFCDBB8A);
    if (!_dirt) {
      // Sert virajın dışında çakıl havuzu
      for (final sd in [-1.0, 1.0]) {
        band(sd * _half, sd * (_half + 3.4), (i) => (i ~/ 2).isEven ? const Color(0xFFBCA673) : const Color(0xFFB39C69), when: (i) => _track.bend[i] * sd < -0.05);
      }
    }
    band(-_half - 1.6, _half + 1.6, (_) => side, step: 2);
    final road = _dirt ? const Color(0xFFA9784A) : const Color(0xFF54575D);
    final road2 = Mesh3D.shade(road, 0.975);
    band(-_half, _half, (i) => (i ~/ 14).isEven ? road : road2, step: 2);
    roadWear(m, cam, size, seen);
    if (_dirt) {
      for (final off in [-2.6, -0.9, 0.9, 2.6]) {
        band(off - 0.2, off + 0.2, (_) => const Color(0x30402010));
      }
    } else {
      for (final sd in [-1.0, 1.0]) {
        band(sd * _half, sd * (_half + 1.1), (i) => (i ~/ 2).isEven ? const Color(0xFFD7262E) : Colors.white, when: (i) => _track.curve[i] >= 0.1);
        band(sd * (_half - 0.35), sd * _half, (_) => const Color(0xCCFFFFFF));
      }
      band(-0.14, 0.14, (_) => const Color(0x66FFFFFF), when: (i) => (i ~/ 3).isEven);
    }
    // Start çizgisi ve grid kutuları
    final n0 = _track.normal(0), t0 = _track.tan[0], p0 = _track.pts[0];
    for (var r = 0; r < 2; r++) {
      for (var k = 0; k < 8; k++) {
        final a = p0 + n0 * (-_half + k * _half / 4) + t0 * (r * 0.9);
        m.poly([g(a), g(a + n0 * (_half / 4)), g(a + n0 * (_half / 4) + t0 * 0.9), g(a + t0 * 0.9)], (k + r).isEven ? Colors.white : const Color(0xFF111114));
      }
    }
    for (final (at, i) in sim.grid.take(sim.cars.length)) {
      final tn = _track.tan[i], nr = _track.normal(i);
      final c = at + tn * 4.9;
      m.poly([g(c - nr * 1.7), g(c + nr * 1.7), g(c + nr * 1.7 - tn * 0.4), g(c - nr * 1.7 - tn * 0.4)], const Color(0xAAFFFFFF));
    }
    // Pit yolu
    m.ground(const Rect.fromLTRB(0.2, 19.6, 2.4, 38), const Color(0xFF55595F));

    final list = DepthList(cam);
    // Pit garajları
    for (var i = 0; i < 10; i++) {
      final r = Rect.fromLTWH(-0.4, 20 + i * 1.76, 1.3, 1.6);
      list.add(r.center, () => m.box(r, 0, 1.5, i.isEven ? c0 : c1, top: const Color(0xFFDADDE3)), bias: 1);
    }
    for (final t in _trees) {
      final p = t * _k;
      if (cam.depth(p) > 5 && onView(cam, size, p, 1.6)) list.add(p, () => addTree3d(m, p, 0.85));
    }
    // Start kapısı
    final ga = (p0 + n0 * (_half + 2)) * _k, gb = (p0 - n0 * (_half + 2)) * _k;
    list.add(p0 * _k, () {
      for (final q in [ga, gb]) {
        m.box(Rect.fromCenter(center: q, width: 0.3, height: 0.3), 0, 3.9, const Color(0xFFC9CED6));
      }
      for (var i = 0; i < 16; i++) {
        for (var j = 0; j < 2; j++) {
          final a = Offset.lerp(ga, gb, i / 16)!, b = Offset.lerp(ga, gb, (i + 1) / 16)!, z = 2.9 + j * 0.5;
          m.poly([(a.dx, a.dy, z), (b.dx, b.dy, z), (b.dx, b.dy, z + 0.5), (a.dx, a.dy, z + 0.5)], (i + j).isEven ? Colors.white : const Color(0xFF15161A));
        }
      }
    });
    if (_dirt) {
      for (var i = 0; i < n; i += 9) {
        if (_track.curve[i] < 0.1) continue;
        for (final sd in [-1.0, 1.0]) {
          final p = (_track.pts[i] + _track.normal(i) * sd * (_half + 2.2)) * _k;
          list.add(p, () => m.box(Rect.fromCenter(center: p, width: 0.9, height: 0.6), 0, 0.5, const Color(0xFFE2C25A)));
        }
      }
    }
    barriers(m, cam, size, list);
    if (JoySettings.effects) {
      final edge = Sideline3d(canvas, cam, list, time: sim.time, c0: c0, c1: c1);
      for (final (i, q) in _marshals.indexed) {
        final p = q * _k, d = cam.depth(p);
        if (d > 5 && d < 42 && onView(cam, size, p, 1)) edge.marshal(p, i);
      }
    }
    // Araçlar: ≈ 7.6 pist birimi boyunda
    for (final c in sim.cars) {
      final p = c.pos * _k;
      // Kamerayla aracın arasına giren araç görüşü kapatmasın.
      if (!c.human && cam.depth(p) < 6.2) continue;
      list.add(p, () {
        addVehicle3d(m, p, c.h, _carU * _k, c.look, boost: c.human ? sim.boost : 0, time: sim.time, lean: c.lean, spin: c.spin);
        if (!c.human) {
          // Takım renginde ok: kimin aracı olduğu uzaktan belli olsun
          final z = 2.0, a = cam.at(p, z), u = cam.scaleAt(p, z) * 0.28;
          if (cam.depth(p, z) > 4) m.tri(a, a + Offset(-u, -u * 1.2), a + Offset(u, -u * 1.2), (c.team == 0 ? c0 : c1).toARGB32());
        }
      });
    }
    list.paint();
    m.flush(canvas);
    puffs(canvas, cam);
    paintVignette3d(canvas, size);
    rushLines(canvas, size);
    final map = land ? Rect.fromLTWH(size.width - 100, 76, 72, 108) : Rect.fromLTWH(12, top + 74, 64, 96);
    _minimap(canvas, map);
    speedo(canvas, map);
  }

  /// Kuş bakışı küçük harita: takip kamerasında kimin nerede olduğu görünsün.
  void _minimap(Canvas canvas, Rect r) {
    canvas.drawRRect(RRect.fromRectAndRadius(r.inflate(5), const Radius.circular(8)), Paint()..color = const Color(0x99101216));
    Offset w(Offset p) => r.topLeft + Offset(p.dx / _fw * r.width, p.dy / _fh * r.height);
    final path = Path()..addPolygon([for (final p in _track.pts) w(p)], true);
    canvas.drawPath(path, Paint()..color = const Color(0xFFE6E9EE)..style = PaintingStyle.stroke..strokeWidth = 3.5);
    canvas.drawPath(path, Paint()..color = const Color(0xFF4A4D53)..style = PaintingStyle.stroke..strokeWidth = 2);
    for (final c in sim.cars) {
      if (c.human) continue;
      canvas.drawCircle(w(c.pos), 2.4, Paint()..color = c.team == 0 ? c0 : c1);
    }
    canvas.drawCircle(w(sim.me.pos), 4.4, Paint()..color = const Color(0xFF15161A));
    canvas.drawCircle(w(sim.me.pos), 3.4, Paint()..color = const Color(0xFFFFE15A));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (view3dOn) return _paint3d(canvas, size);
    // Stadyum futboldakinin birebir aynısı; pist (100x150) aynı orana sahip, tam oturur.
    final (fr, _) = paintFootballStadium(
      canvas,
      size,
      c0: c0,
      c1: c1,
      time: sim.time,
      surface: _dirt ? const Color(0xFF6E8A3A) : const Color(0xFF2F6E3A),
      excite: sim.banner > 0 ? 0.8 : 0.0,
      crowd: CrowdStyle.motor,
      stand: const Color(0xFF1A1C20),
    );
    final s = min(fr.width / _fw, fr.height / _fh);
    final o = Offset(fr.center.dx - _fw * s / 2, fr.center.dy - _fh * s / 2);
    Offset w(Offset p) => o + p * s;
    final field = Rect.fromLTWH(o.dx, o.dy, _fw * s, _fh * s);
    for (var y = 0.0; y < _fh; y += 10) {
      canvas.drawRect(Rect.fromLTWH(field.left, o.dy + y * s, field.width, 5 * s), Paint()..color = _dirt ? const Color(0xFF7A9443) : const Color(0xFF357A41));
    }

    // Pit binası ve pit yolu (start düzlüğünün solunda)
    final pit = Rect.fromPoints(w(const Offset(0.8, 50)), w(const Offset(5.0, 94)));
    canvas.drawRect(pit.inflate(s * 0.5), Paint()..color = const Color(0xFF55595F));
    for (var i = 0; i < 10; i++) {
      final g = Rect.fromLTWH(pit.left, pit.top + i * pit.height / 10, pit.width * 0.55, pit.height / 10 - s * 0.4);
      canvas.drawRect(g, Paint()..color = (i.isEven ? c0 : c1).withValues(alpha: 0.85));
    }
    canvas.drawRect(Rect.fromLTWH(pit.left + pit.width * 0.6, pit.top, pit.width * 0.4, pit.height), Paint()..color = const Color(0xFF6A6E75));
    // Ağaçlar (iç saha)
    final tr = Random(4);
    for (var i = 0; i < 26; i++) {
      final p = Offset(30 + tr.nextDouble() * 50, 30 + tr.nextDouble() * 95);
      final idx = _track.nearest(p, (tr.nextDouble() * _track.n).floor());
      if ((_track.pts[idx] - p).distance < _half + 4) continue;
      // Gerçek en yakın noktayı tam taramayla doğrula
      var ok = true;
      for (var k = 0; k < _track.n; k += 6) {
        if ((_track.pts[k] - p).distance < _half + 4) {
          ok = false;
          break;
        }
      }
      if (!ok) continue;
      canvas.drawCircle(w(p) + Offset(s * 0.5, s * 0.6), s * 2.2, Paint()..color = const Color(0x55000000));
      canvas.drawCircle(w(p), s * 2.2, Paint()..color = const Color(0xFF1F5A2C));
      canvas.drawCircle(w(p) - Offset(s * 0.6, s * 0.6), s * 1.2, Paint()..color = const Color(0xFF2D7A3D));
    }

    // Pist: kaçış alanı, bordürler, asfalt
    final path = Path()..moveTo(w(_track.pts[0]).dx, w(_track.pts[0]).dy);
    for (final p in _track.pts.skip(1)) {
      path.lineTo(w(p).dx, w(p).dy);
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..color = _dirt ? const Color(0xFF8A6A3E) : const Color(0xFFCDBB8A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (_half * 2 + 3.2) * s
        ..strokeJoin = StrokeJoin.round,
    );
    // Bordür: virajlarda kırmızı-beyaz
    for (var i = 0; i < _track.n; i += 2) {
      if (_track.curve[i] < 0.1 || _dirt) continue;
      final nrm = _track.normal(i);
      for (final side in [-1.0, 1.0]) {
        final c = w(_track.pts[i] + nrm * side * (_half + 0.45));
        canvas.drawCircle(c, s * 0.75, Paint()..color = (i ~/ 2).isEven ? const Color(0xFFD7262E) : Colors.white);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = _dirt ? const Color(0xFFA9784A) : const Color(0xFF4A4D53)
        ..style = PaintingStyle.stroke
        ..strokeWidth = _half * 2 * s
        ..strokeJoin = StrokeJoin.round,
    );
    if (_dirt) {
      // Tekerlek izleri, çamur birikintileri ve saman balyaları
      final rut = Paint()
        ..color = const Color(0x30402010)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.35;
      for (final off in [-2.6, -0.9, 0.9, 2.6]) {
        final rp = Path();
        for (var i = 0; i <= _track.n; i++) {
          final k = i % _track.n;
          final q = w(_track.pts[k] + _track.normal(k) * off);
          i == 0 ? rp.moveTo(q.dx, q.dy) : rp.lineTo(q.dx, q.dy);
        }
        canvas.drawPath(rp, rut);
      }
      final mr = Random(9);
      for (var j = 0; j < 14; j++) {
        final i = mr.nextInt(_track.n);
        final c = w(_track.pts[i] + _track.normal(i) * ((mr.nextDouble() - 0.5) * _half * 1.4));
        canvas.drawOval(Rect.fromCenter(center: c, width: s * (2 + mr.nextDouble() * 2), height: s * (1.2 + mr.nextDouble())), Paint()..color = const Color(0x8A5A3A1E));
      }
      for (var i = 0; i < _track.n; i += 9) {
        if (_track.curve[i] < 0.1) continue;
        final nrm = _track.normal(i);
        final side = _track.curve[i] > 0 ? 1.0 : -1.0;
        final c = w(_track.pts[i] + nrm * side * (_half + 1.2));
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: s * 1.8, height: s * 1.2), Radius.circular(s * 0.3)), Paint()..color = const Color(0xFFE2C25A));
        canvas.drawLine(c - Offset(s * 0.9, 0), c + Offset(s * 0.9, 0), Paint()..color = const Color(0xFFB8963A)..strokeWidth = 1);
      }
    }
    // Kenar çizgileri
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0x22FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.5,
    );
    // Start/bitiş çizgisi (damalı) ve grid kutuları
    final n0 = _track.normal(0), t0 = _track.tan[0];
    for (var r = 0; r < 2; r++) {
      for (var k = 0; k < 8; k++) {
        final a = _track.pts[0] + n0 * (-_half + k * _half / 4) + t0 * (r * 0.9);
        final quad = Path()
          ..moveTo(w(a).dx, w(a).dy)
          ..lineTo(w(a + n0 * (_half / 4)).dx, w(a + n0 * (_half / 4)).dy)
          ..lineTo(w(a + n0 * (_half / 4) + t0 * 0.9).dx, w(a + n0 * (_half / 4) + t0 * 0.9).dy)
          ..lineTo(w(a + t0 * 0.9).dx, w(a + t0 * 0.9).dy)
          ..close();
        canvas.drawPath(quad, Paint()..color = (k + r).isEven ? Colors.white : const Color(0xFF111114));
      }
    }
    for (final (at, i) in sim.grid.take(sim.cars.length)) {
      final c = w(at + _track.tan[i] * 3.3);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(atan2(_track.tan[i].dy, _track.tan[i].dx) + pi / 2);
      canvas.drawRect(Rect.fromLTWH(-s * 1.4, -s * 1.6, s * 2.8, s * 0.3), Paint()..color = const Color(0x88FFFFFF));
      canvas.restore();
    }

    // Araçlar
    for (final c in sim.cars) {
      final p = w(c.pos);
      canvas.drawOval(Rect.fromCenter(center: p + Offset(s * 0.4, s * 0.6), width: s * 4.4, height: s * 4.4), Paint()..color = const Color(0x44000000));
      if (c.human) {
        canvas.drawCircle(
          p,
          s * 4.2,
          Paint()
            ..color = const Color(0xFFFFE15A)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(c.h + pi / 2);
      final u = s * _carU;
      paintTopVehicle(canvas, 0, 0, u, c.look);
      if (c.human && sim.boost > 0) {
        final fl = Paint()..color = const Color(0xCCFFB13A);
        canvas.drawPath(
          Path()
            ..moveTo(-u * 2, u * 8)
            ..lineTo(u * 2, u * 8)
            ..lineTo(0, u * (12 + sin(sim.time * 40) * 2))
            ..close(),
          fl,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

/// Testler için: yarışı ekransız oynatır. [play] ise "insan" pilot pisti
/// takip eder (joystick'i önündeki noktaya iter), virajlarda biraz yavaşlar.
(int, int) debugMotorRun(MatchTeam a, MatchTeam b, {bool play = true, int seed = 1}) {
  final sim = _MSim(a, b, seed: seed);
  final rng = Random(seed * 13 + 1);
  const dt = 1 / 120;
  var noise = Offset.zero;
  for (var i = 0; i < 120 * 120 && !sim.over; i++) {
    var joy = Offset.zero;
    if (play) {
      final c = sim.me;
      final ti = _track.ahead(c.idx, 8 + c.v * 0.3);
      final d = _track.pts[ti] - c.pos;
      if (i % 30 == 0) noise = Offset(rng.nextDouble() - 0.5, rng.nextDouble() - 0.5) * 0.5;
      var curve = 0.0;
      for (var k = 1; k <= 5; k++) {
        curve = max(curve, _track.curve[_track.ahead(c.idx, k * 5.0)]);
      }
      final mag = (1 - curve * 0.9).clamp(0.45, 1.0);
      final dir = d / d.distance + noise;
      joy = dir / dir.distance * mag;
    }
    sim.step(dt, joy, useNitro: play && rng.nextDouble() < 0.01);
  }
  return sim.teamPoints();
}

/// Test: takip kamerasıyla sürüş. Sürücü, kameranın baktığı yöne göre hedefi
/// görür ve joystick'i o tarafa yatırır (120 ms gecikmeli tepki; [shaky]: eli
/// titrer). (sıra puanları, pist dışında geçen süre oranı, saniyedeki sağ-sol
/// savrulma sayısı)
@visibleForTesting
((int, int), double, double) debugMotorChase(MatchTeam a, MatchTeam b, {int seed = 1, double gain = 1.0, double shaky = 0, bool duel = false, int? layout}) {
  final sim = _MSim(a, b, seed: seed, layout: layout, duel: duel);
  final hand = Random(seed + 99);
  var yaw = sim.me.h, off = 0, n = 0, swings = 0, shake = 0.0, side = 0.0;
  final lag = <Offset>[];
  for (var f = 0; f < 60 * 120 && !sim.over; f++) {
    final c = sim.me;
    final d = _track.pts[_track.ahead(c.idx, 9 + c.v * 0.3)] - c.pos;
    final e = atan2(d.dy, d.dx) - yaw;
    if (f % 12 == 0) shake = (hand.nextDouble() - 0.5) * 2 * shaky;
    final a = (atan2(sin(e), cos(e)) * gain + shake).clamp(-1.4, 1.4);
    lag.add(Offset(sin(a), -cos(a)) * (a.abs() > 0.7 ? 0.7 : 1.0));
    final joy = lag.length > 7 ? lag[lag.length - 8] : Offset.zero;
    final was = c.h;
    for (var k = 0; k < 2; k++) {
      sim.step(1 / 120, chaseSteer(joy, c.h), steer: JoySettings.fine(joy.dx));
    }
    // Belirgin dönüşün yön değiştirmesi savrulmadır.
    final rate = atan2(sin(c.h - was), cos(c.h - was)) * 60;
    if (rate.abs() > 0.6) {
      if (rate * side < 0) swings++;
      side = rate;
    }
    final t = c.h - yaw;
    yaw += atan2(sin(t), cos(t)) * 0.07;
    if (sim.racing && c.finishTime == null) {
      n++;
      if (c.off) off++;
    }
  }
  return (sim.teamPoints(), off / max(1, n), swings / max(1, n / 60));
}

/// Test: düzlükte yana kısa bir itiş, sonra bırakma. Dönen: itişle dönülen açı
/// ve bıraktıktan sonra aracın yolun öbür yanına savrulduğu en büyük açı.
@visibleForTesting
(double, double) debugMotorFlick(MatchTeam a, MatchTeam b) {
  final sim = _MSim(a, b, layout: 1);
  final c = sim.me;
  sim.cars = [c];
  void run(double t, Offset j) {
    for (var i = 0; i < t * 120; i++) {
      sim.step(1 / 120, chaseSteer(j, c.h), steer: JoySettings.fine(j.dx));
    }
  }

  run(5.0, const Offset(0, -1));
  final h0 = c.h;
  run(0.2, const Offset(0.8, -0.6));
  final turned = c.h - h0;
  var back = 0.0;
  for (var i = 0; i < 10; i++) {
    run(0.05, const Offset(0, -1));
    back = max(back, h0 - c.h);
  }
  return (turned, back);
}

/// Test: takip kamerasında joystick ileri itilince aracın [seconds] saniyede
/// aldığı yol ve rakibinki (geri sayım bittikten sonra).
@visibleForTesting
(double, double) debugMotorStart(MatchTeam a, MatchTeam b, {required int layout, double seconds = 5, bool duel = true}) {
  final sim = _MSim(a, b, layout: layout, duel: duel);
  final foe = sim.cars.firstWhere((c) => c != sim.me);
  var mine = 0.0, theirs = 0.0;
  for (var t = 0.0; t < 4.3 + seconds; t += 1 / 60) {
    final p = sim.me.pos, q = foe.pos;
    sim.step(1 / 60, chaseSteer(const Offset(0, -1), sim.me.h), steer: 0);
    mine += (sim.me.pos - p).distance;
    theirs += (foe.pos - q).distance;
  }
  return (mine, theirs);
}

/// Test: çevrimiçi yarış. Misafir aracını hostun simülasyonunda sürer; misafir
/// hostun durumunu uygular. (hostun puanları, misafirin gördüğü puanlar, misafir aracının bitiş süresi)
@visibleForTesting
((int, int), (int, int), double?) debugMotorOnline(MatchTeam a, MatchTeam b, {bool drive = true, int seed = 1}) {
  Offset follow(_Car c) {
    final ti = _track.ahead(c.idx, 8 + c.v * 0.3);
    final d = _track.pts[ti] - c.pos;
    var curve = 0.0;
    for (var k = 1; k <= 5; k++) {
      curve = max(curve, _track.curve[_track.ahead(c.idx, k * 5.0)]);
    }
    return d / d.distance * (1 - curve * 0.9).clamp(0.45, 1.0);
  }

  final host = _MSim(a, b, seed: seed);
  final guest = _MSim(a, b, seed: seed + 5);
  final hostGuestCar = host.cars.firstWhere((c) => c.team == 1)..remote = true;
  final gCar = guest.cars.firstWhere((c) => c.team == 1);
  guest.me.human = false;
  gCar.human = true;
  guest.me = gCar;
  const dt = 1 / 120;
  for (var i = 0; i < 120 * 200 && !host.over; i++) {
    // Misafir kendi ekranındaki aracını izler (gecikmesiz varsayım).
    host.rJoy = drive && guest.racing ? follow(guest.me) : Offset.zero;
    host.step(dt, host.racing ? follow(host.me) : Offset.zero);
    host.events.clear();
    guest.apply(host.snapshot());
    guest.events.clear();
  }
  return (host.teamPoints(), guest.teamPoints(), hostGuestCar.finishTime);
}

/// Test: [cars] adlı araçlarla yarış. Dönen: en derin iç içe geçme (pist
/// birimi), en uzun takılma (sn; yarış sürerken yerinde sayan araç), haritadan
/// taşma, bitiren araç sayısı, süre, sollama sayısı, bir adımdaki en
/// büyük kayma, bir saniyedeki en çok yana gidip gelme (titreme), botların
/// ortalama turu ve oyuncunun sırası.
@visibleForTesting
({double overlap, double stuck, double outside, int finished, double time, int passes, double jump, int shake, double lap, int place}) debugMotorContact(MatchTeam a, MatchTeam b, {int seed = 1, int? layout, bool drive = true, bool guest = false}) {
  final host = _MSim(a, b, seed: seed, layout: layout);
  final seen = guest ? _MSim(a, b, seed: seed + 5, layout: layout) : host;
  var deep = 0.0, stuck = 0.0, out = 0.0, passes = 0, jump = 0.0;
  final still = List.filled(host.cars.length, 0.0);
  final side = List.filled(host.cars.length, 0.0), flips = List.filled(host.cars.length, 0);
  var shake = 0;
  final mark = [for (final c in host.cars) c.pos];
  var order = host.standings();
  void check() {
    for (var i = 0; i < seen.cars.length; i++) {
      final c = seen.cars[i], f = c.fwd, m = c.center;
      for (var j = i + 1; j < seen.cars.length; j++) {
        deep = max(deep, _MSim._overlap(c, seen.cars[j])?.$2 ?? 0);
      }
      for (final (x, y) in [(1, 1), (1, -1), (-1, 1), (-1, -1)]) {
        final q = m + f * (c.hl * x) + Offset(-f.dy, f.dx) * (c.hw * y);
        out = max(out, max(max(-q.dx, q.dx - _fw), max(-q.dy, q.dy - _fh)));
      }
    }
  }

  check();
  const dt = 1 / 120;
  for (var k = 0; k < 120 * 120 && !host.over; k++) {
    var joy = Offset.zero;
    if (drive) {
      final c = host.me, d = _track.pts[_track.ahead(c.idx, 8 + c.v * 0.3)] - c.pos;
      var curve = 0.0;
      for (var q = 1; q <= 5; q++) {
        curve = max(curve, _track.curve[_track.ahead(c.idx, q * 5.0)]);
      }
      joy = d / d.distance * (1 - curve * 0.9).clamp(0.45, 1.0);
    }
    final was = [for (final c in host.cars) c.pos];
    host.step(dt, joy);
    host.events.clear();
    if (guest) seen.apply(host.snapshot());
    seen.events.clear();
    check();
    if (!host.racing) continue;
    for (var i = 0; i < host.cars.length; i++) {
      final c = host.cars[i];
      final go = c.pos - was[i], sd = go.dx * -c.fwd.dy + go.dy * c.fwd.dx;
      jump = max(jump, go.distance);
      if (k % 120 == 0) flips[i] = 0;
      if (sd.abs() > 0.04) {
        if (sd * side[i] < 0) shake = max(shake, ++flips[i]);
        side[i] = sd;
      }
      if (!drive && c.human) continue;
      still[i] += dt;
      if ((c.pos - mark[i]).distance > 4) {
        mark[i] = c.pos;
        still[i] = 0;
      }
      stuck = max(stuck, still[i]);
    }
    if (k % 60 == 0) {
      final now = host.standings();
      for (var i = 0; i < now.length; i++) {
        if (now[i] != order[i]) passes++;
      }
      order = now;
    }
  }
  // Botların ortalama kaçıncı turda olduğu ve benim sıram
  final lap = host.cars.where((c) => !c.human).fold(0.0, (t, c) => t + c.progress / _track.length);
  return (overlap: deep, stuck: stuck, outside: out, finished: host.finishedCount, time: host.time, passes: passes, jump: jump, shake: shake, lap: lap / 9, place: host.position(host.me));
}

/// Test: misafir saniyede 20 durum alırken 60 karede araçların bir karede en
/// çok ne kadar sıçradığı (gerçek yola göre fazlası, pist birimi).
@visibleForTesting
double debugGuestJump(MatchTeam a, MatchTeam b, {bool glide = true}) {
  final host = _MSim(a, b, seed: 2), guest = _MSim(a, b, seed: 2);
  var worst = 0.0;
  for (var i = 0; i < 60 * 25; i++) {
    host.step(1 / 60, const Offset(0, -1), steer: 0);
    final was = [for (final c in guest.cars) c.pos];
    if (i % 3 == 0) {
      guest.apply(host.snapshot());
    } else if (glide) {
      guest.glide(1 / 60);
    }
    if (!host.racing || host.time < 8) continue;
    for (final (k, c) in guest.cars.indexed) {
      worst = max(worst, (c.pos - was[k]).distance - c.v / 60);
    }
  }
  return worst;
}

/// Test: teke tek yarış. (pistteki araç, puanlar, en sık çarpma sesi: bir
/// saniyedeki sayı, eski sürüm misafirin gördüğü araç, yeni misafirin gördüğü)
@visibleForTesting
({int cars, (int, int) score, int crash, int oldHost, int newHost}) debugMotorDuel(MatchTeam a, MatchTeam b) {
  final sim = _MSim(a, b, seed: 3, duel: true);
  // Yeni misafir, ev sahibi kaç araçla yarıştırıyorsa ona uyar.
  final guest = _MSim(a, b, seed: 3, duel: true)..apply(_MSim(a, b, seed: 3).snapshot());
  final old = guest.cars.length;
  guest.apply(sim.snapshot());
  var crash = 0, most = 0;
  for (var i = 0; i < 120 * 120 && !sim.over; i++) {
    if (i % 120 == 0) crash = 0;
    final c = sim.me, d = _track.pts[_track.ahead(c.idx, 8 + c.v * 0.3)] - c.pos;
    sim.step(1 / 120, d / d.distance);
    crash += sim.events.where((e) => e == 'crash').length;
    most = max(most, crash);
    sim.events.clear();
  }
  return (cars: sim.cars.length, score: sim.teamPoints(), crash: most, oldHost: old, newHost: guest.cars.length);
}
