import '../widgets/joy_settings.dart';
import '../app/fonts.dart';
import '../widgets/auction_board.dart' show paintMatte;
import 'dart:async';
import 'dart:math';
import 'game_ticker.dart';
import 'combat_pick.dart' show pickOrPlay;

import 'package:flutter/material.dart';
import '../l10n/lang.dart';
import 'ratings.dart';

import 'tournament_screen.dart' show trUpper;

import '../widgets/game_tutorial.dart' show PixelCard, PixelButton, PixelCloseButton;

import '../widgets/pixel_text.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import '../online/match_link.dart';
import '../online/online_verdict.dart';
import '../widgets/game_joystick.dart';
import '../widgets/game_orb.dart';
import '../widgets/sprites.dart';
import 'football_match.dart' show MatchTeam, shortName;
import 'athlete3d.dart';
import 'figure3d.dart';
import 'kit.dart';
import 'landscape.dart';
import 'match_audio.dart';
import 'venue3d.dart';
import 'sideline3d.dart';
import 'view3d.dart';
import 'venue.dart';
import 'match_pause.dart';

/// Tenis maçı: futbol ve basketbol gibi tam ekran, joystick'li.
/// Takımın en güçlü kartı kortta oynar; skor tie-break gibi sayılır
/// (7 sayıyı alan kazanır; süre bitince önde olan, eşitse altın sayı).
Future<(int, int)?> showTennisMatch(
  BuildContext context, {
  required Category category,
  required MatchTeam me,
  required MatchTeam rival,
  String? tournament,
  bool volley = false,
  bool table = false,
  MatchLink? link,
}) => Navigator.of(context).push<(int, int)?>(
  MaterialPageRoute(builder: (_) => link != null ? PausableMatch(link: link, child: TennisMatchScreen(me: me, rival: rival, tournament: tournament, volley: volley, table: table, link: link)) : pickOrPlay(me: me, rival: rival, tournament: tournament, title: volley ? L('OYUNCUNU SEÇ') : L('TENİSÇİNİ SEÇ'), question: volley ? L('Bu maça hangi oyuncunla çıkıyorsun?') : L('Bu maça hangi tenisçinle çıkıyorsun?'), play: (a, b) => PausableMatch(child: TennisMatchScreen(me: a, rival: b, tournament: tournament, volley: volley, table: table)))),
);

bool isTennisCategory(Category c) => c.id == 'tennis_stars';

// Kort ölçüleri (metre). y=0 rakibin dip çizgisi, sen alttasın.
const _cw = 10.97, _cl = 23.77;
const _sx0 = 1.37, _sx1 = _cw - 1.37; // tekler çizgileri
const _net = _cl / 2;
const _svc = 6.40; // servis çizgisinin fileye uzaklığı
const _netH = 0.914;

/// Masa tenisi: masa, tekler çizgileri arasında ve dip çizgilerden bu kadar
/// içeridedir; oyuncular masanın gerisinde durur. Yer, masadan bu kadar aşağıda.
const _tableIn = 3.0, _tableDrop = -1.9;
const _g = 9.8;
const _target = 7;

/// Maç gerçek zamanda 60 sn; oyun %80 tempoda akar.
const _pace = 0.8;
const _matchSeconds = 60.0 * _pace;

class _TP {
  _TP(this.side, this.item)
    : vurus = _score(item, 0),
      hareket = _score(item, 1),
      mental = _score(item, 2);
  final int side; // 0 ben (altta), 1 rakip (üstte)
  final Item? item;
  final double vurus, hareket, mental;
  Offset pos = Offset.zero, vel = Offset.zero;
  double swing = 0;

  static double _score(Item? it, int i) {
    if (it == null) return 5;
    // Voleybolda sezon reytingi: vuruş = smaç + güç, hareket = hız, mental = genel seviye.
    final r = it.categoryId == 'volleyball_stars' ? Rating.of(it) : null;
    if (r != null) {
      return [(Rating.to10(r.value('SMAÇ')) * 2 + Rating.to10(r.value('GÜÇ'))) / 3, Rating.to10(r.value('HIZ')), Rating.to10(r.overall)][i];
    }
    final v = it.scores.values.toList();
    return (i < v.length ? v[i] : 5).toDouble();
  }

  double get speed => 4.4 + hareket * 0.22;
  double get reach => 1.25 + hareket * 0.03;
  String get name => item?.name ?? '';
}

/// En güçlü kart (puan toplamı en yüksek olan).
Item? bestOf(MatchTeam t) {
  if (t.lead != null) return t.lead;
  Item? best;
  var bv = -1.0;
  for (final it in t.items) {
    if (it == null) continue;
    final v = it.scores.values.fold<double>(0, (a, b) => a + b);
    if (v > bv) {
      bv = v;
      best = it;
    }
  }
  return best;
}

class _TSim {
  /// 3 boyutlu görünümün kamerası.
  final rig = CamRig();
  _TSim(MatchTeam a, MatchTeam b, {int seed = 7, this.table = false}) : rng = Random(seed) {
    p = [_TP(0, bestOf(a)), _TP(1, bestOf(b))];
    firstServer = rng.nextInt(2);
    _setupServe();
  }

  final Random rng;

  /// Masa tenisi kuralları: vole yok, servis önce kendi yarında seker, servis iki sayıda bir değişir.
  final bool table;
  double get _in => table ? _tableIn : 0;
  Offset? _serveTo;
  late final List<_TP> p;
  final score = [0, 0];
  late int firstServer;

  /// Çevrimiçi host: üstteki oyuncuyu misafir yönetir (bot değil).
  bool remote = false;
  Offset rMove = Offset.zero;
  bool rHit = false, rLob = false, rSprint = false;
  double stamina2 = 1;

  // Top
  Offset ball = Offset.zero;
  double z = 0, vz = 0;
  Offset bv = Offset.zero;
  bool live = false, serving = true, secondServe = false;
  int lastHitter = 0, bounces = 0;
  bool bouncedValid = false; // ilk sekme doğru yerde mi oldu
  bool serveBall = false; // havadaki top servis mi

  double time = 0, intro = 2.4 * _pace, pause = 0, banner = 0, stamina = 1;
  double serveWait = 0;
  String? bannerText;
  int rally = 0;
  final events = <String>[];

  bool get over => _done;
  bool _done = false;
  bool get golden => time >= _matchSeconds && score[0] == score[1];

  int get server {
    final n = score[0] + score[1];
    // Tie-break düzeni: ilk sayı A, sonra her iki sayıda bir değişir.
    final k = table ? n ~/ 2 : (n == 0 ? 0 : ((n + 1) ~/ 2));
    return k.isEven ? firstServer : 1 - firstServer;
  }

  /// Sayı çiftse sağ (deuce) taraftan servis.
  bool get deuceSide => (score[0] + score[1]).isEven;

  /// Rakip 2+ sayı gerideyse biraz toparlanır (maç kopmasın).
  bool get botBoost => !remote && score[0] - score[1] >= 2;

  _TP get me => p[0];
  _TP get foe => p[1];

  void _say(String s) {
    bannerText = s;
    banner = 1.4;
  }

  void _setupServe() {
    live = false;
    serving = true;
    secondServe = false;
    rally = 0;
    final s = server;
    // Servis atan dip çizginin arkasında, çapraz tarafta.
    final right = deuceSide;
    for (final pl in p) {
      final bottom = pl.side == 0;
      final y = bottom ? _cl + 0.6 : -0.6;
      // Alttaki oyuncu için "sağ" x büyük; üstteki için x küçük.
      final serverX = bottom == right ? _cw / 2 + 1.6 : _cw / 2 - 1.6;
      if (pl.side == s) {
        pl.pos = Offset(bottom ? serverX : _cw - serverX, y);
      } else {
        // Karşılayan: çapraz kutunun arkasında
        final rx = pl.side == 0 ? (right ? _cw / 2 + 2.6 : _cw / 2 - 2.6) : (right ? _cw / 2 - 2.6 : _cw / 2 + 2.6);
        pl.pos = Offset(rx, bottom ? _cl + 0.4 : 0.3);
      }
      if (table) pl.pos = Offset(_cw / 2 + (bottom ? 1.4 : -1.4), bottom ? _cl - _tableIn + 1.3 : _tableIn - 1.3);
      pl.vel = Offset.zero;
    }
    _serveTo = null;
    final sp = p[s].pos;
    ball = sp + Offset(s == 0 ? 0.35 : -0.35, 0);
    z = 1.0;
    vz = 0;
    bv = Offset.zero;
    serveWait = s == 1 && !remote ? 0.9 : 3.0; // sen 3 sn içinde atmazsan otomatik
  }

  // ------------------------------------------------------------------ fizik

  /// Topu [from]'dan [to]'ya [t] sn'de, [z0] yüksekliğinden yere düşecek şekilde at.
  void _launch(Offset from, Offset to, double t, double z0) {
    ball = from;
    z = z0;
    bv = (to - from) / t;
    vz = (0.5 * _g * t * t - z0) / t;
    bounces = 0;
    bouncedValid = false;
    live = true;
  }

  /// Topun bir sonraki vuruş için en iyi yerini tahmin eder (ilk sekmeden sonra
  /// yükselip inerken bel hizası). Sekmeden önce ulaşılabilirse vole noktası.
  Offset predictHit(_TP pl) {
    var b = ball, v = bv, zz = z, vzz = vz;
    var bn = bounces;
    const dt = 1 / 60;
    Offset? best;
    for (var i = 0; i < 240; i++) {
      b += v * dt;
      vzz -= _g * dt;
      zz += vzz * dt;
      if (table && bn == 1 && _offTable(b)) {
        // Masadan çıkan top yere kadar iner
        if (zz <= _tableDrop) break;
      } else if (zz <= 0) {
        zz = 0;
        vzz = -vzz * 0.62;
        v *= 0.8;
        bn++;
        if (bn >= 2) break;
      }
      final mine = pl.side == 0 ? b.dy > _net + 1 : b.dy < _net - 1;
      if (!mine) continue;
      if (table && (pl.side == 0 ? b.dy < _cl - _tableIn - 0.4 : b.dy > _tableIn + 0.4)) continue;
      if (bn == 1 && vzz < 0 && zz < 1.2) return b;
      best ??= bn == 1 ? b : null;
    }
    return best ?? b;
  }

  bool _offTable(Offset b) => b.dx < _sx0 || b.dx > _sx1 || b.dy < _tableIn || b.dy > _cl - _tableIn;

  /// Topun ilk yere değeceği nokta (sekmeden önceyse).
  Offset landing() {
    if (bounces > 0) return ball;
    // z + vz t - g t²/2 = 0
    final t = (vz + sqrt(vz * vz + 2 * _g * max(0, z))) / _g;
    return ball + bv * t;
  }

  void _endPoint(int winner, String why) {
    if (!live && !serving) return;
    live = false;
    serving = false;
    score[winner]++;
    events.add(winner == 0 ? 'score' : 'concede');
    _say(why);
    pause = 1.2;
    if (score[winner] >= _target || (time >= _matchSeconds && score[0] != score[1])) {
      _done = true;
    }
  }

  // ------------------------------------------------------------------ vuruş

  /// [pl] topa vurur. [aim] -1..1 yön, [lob] yüksek top.
  void _hit(_TP pl, double aim, {bool lob = false, double? quality}) {
    final bottom = pl.side == 0;
    final d = (ball - pl.pos).distance;
    var q = quality ?? (1 - (d / pl.reach) * 0.55 - ((z - 0.9).abs() / 2.2)).clamp(0.0, 1.0);
    if (z > 2.4 && !lob) {
      // Smaç: yüksek top sert iner
      q = min(1, q + 0.25);
    }
    pl.swing = 0.3;
    rally++;
    events.add(lob ? 'lob' : 'hit');
    // Hedef: rakip yarı saha
    final cx = _cw / 2 + aim * (table ? 2.7 : 3.3);
    final depth = lob ? 1.6 + rng.nextDouble() * 1.4 : 2.2 + rng.nextDouble() * 3.4;
    final ty = bottom ? _in + depth * (table ? 0.8 : 1) : _cl - _in - depth * (table ? 0.8 : 1);
    final err = (1 - q) * (table ? 1.3 : 1.9) + (10 - pl.vurus) * 0.16 + (10 - pl.mental) * 0.05;
    final ang = rng.nextDouble() * pi * 2;
    final rad = err * sqrt(rng.nextDouble());
    final tgt = Offset(cx + cos(ang) * rad, ty + sin(ang) * rad * 1.2);
    final t = lob ? 1.9 : (1.3 - pl.vurus * 0.035) * (z > 2.4 ? 0.8 : 1.0);
    final from = ball;
    final z0 = max(0.5, z);
    _launch(from, tgt, t, z0);
    serveBall = false;
    lastHitter = pl.side;
    // Kötü vuruş fileye takılabilir
    if (!lob && rng.nextDouble() < (1 - q) * 0.18 + (10 - pl.mental) * 0.006) {
      vz *= 0.55;
    }
  }

  void _serve(_TP pl, {required bool human, double quality = 0.8}) {
    final bottom = pl.side == 0;
    if (table) {
      // Önce kendi yarısında sektirir, sonra rakip yarıya gönderir.
      final out = rng.nextDouble() < (pl.side == 1 && botBoost ? 0.02 : 0.1 - pl.vurus * 0.008) + (1 - quality) * 0.08;
      final deep = 1.4 + rng.nextDouble() * 3.4;
      _serveTo = Offset(out ? (rng.nextBool() ? _sx0 - 0.9 : _sx1 + 0.9) : _sx0 + 1 + rng.nextDouble() * (_sx1 - _sx0 - 2), bottom ? _in + deep : _cl - _in - deep);
      pl.swing = 0.3;
      events.add('serve');
      _launch(ball, Offset(ball.dx + (_serveTo!.dx - ball.dx) * 0.15, bottom ? _cl - _in - 1.6 : _in + 1.6), 0.4, 1.3);
      serving = false;
      serveBall = true;
      lastHitter = pl.side;
      rally = 0;
      return;
    }
    final right = deuceSide;
    // Çapraz servis kutusu (karşı yarıda)
    final boxX0 = (bottom == right) ? _sx0 : _cw / 2;
    final boxX1 = boxX0 + (_sx1 - _sx0) / 2;
    final boxY0 = bottom ? _net - _svc : _net;
    final boxY1 = boxY0 + _svc;
    final strong = !secondServe;
    final aimX = boxX0 + (boxX1 - boxX0) * (0.2 + rng.nextDouble() * 0.6);
    final aimY = bottom ? boxY0 + 0.8 + rng.nextDouble() * 1.6 : boxY1 - 0.8 - rng.nextDouble() * 1.6;
    final faultP = (pl.side == 1 && botBoost ? 0.3 : 1.0) * (strong ? 0.22 - pl.vurus * 0.012 + (1 - quality) * 0.2 : 0.04);
    var tgt = Offset(aimX, aimY);
    if (rng.nextDouble() < faultP) {
      // Hatalı servis: kutunun dışına
      tgt += Offset((rng.nextBool() ? 1 : -1) * 1.6, bottom ? -1.5 : 1.5);
    }
    final t = strong ? 1.05 - pl.vurus * 0.03 : 1.35;
    pl.swing = 0.3;
    events.add('serve');
    _launch(ball, tgt, t, 2.6);
    serving = false;
    serveBall = true;
    lastHitter = pl.side;
    rally = 0;
  }

  bool _inServiceBox(Offset b, int hitter) {
    final bottom = hitter == 0;
    final right = deuceSide;
    final boxX0 = (bottom == right) ? _sx0 : _cw / 2;
    final boxX1 = boxX0 + (_sx1 - _sx0) / 2;
    final y0 = bottom ? _net - _svc : _net;
    return b.dx >= boxX0 - 0.05 && b.dx <= boxX1 + 0.05 && b.dy >= y0 - 0.05 && b.dy <= y0 + _svc + 0.05;
  }

  bool _inSingles(Offset b, int hitter) {
    final half = hitter == 0 ? (b.dy >= _in - 0.05 && b.dy <= _net) : (b.dy >= _net && b.dy <= _cl - _in + 0.05);
    return half && b.dx >= _sx0 - 0.05 && b.dx <= _sx1 + 0.05;
  }

  // ------------------------------------------------------------------ adım

  void step(double dt, Offset joy, {bool hit = false, bool lob = false, bool sprint = false}) {
    if (_done) return;
    time += dt;
    banner = max(0, banner - dt);
    for (final pl in p) {
      pl.swing = max(0, pl.swing - dt);
    }
    if (intro > 0) {
      intro -= dt;
      return;
    }
    if (pause > 0) {
      pause -= dt;
      if (pause <= 0) {
        if (golden) _say('ALTIN SAYI!');
        _setupServe();
      }
      return;
    }

    // Benim hareketim
    final run = sprint && stamina > 0.05;
    stamina = (stamina + (run ? -0.45 : 0.22) * dt).clamp(0.0, 1.0);
    var mv = joy;
    if (mv.distance < 0.15 && live && bv.dy > 0) {
      // Joystick boştayken topa doğru hafif yardım
      final spot = predictHit(me) + const Offset(-0.5, 0.3);
      final d = spot - me.pos;
      mv = d.distance > 0.3 ? d / d.distance * min(0.55, (d.distance - 0.3) * 2) : Offset.zero;
    }
    if (!serving) {
      me.vel = JoySettings.ease(me.vel, mv * me.speed * (run ? 1.35 : 1), dt);
      me.pos += me.vel * dt;
    }
    me.pos = Offset(me.pos.dx.clamp(-1.5, _cw + 1.5), me.pos.dy.clamp(table ? _cl - _tableIn + 0.5 : _net + 0.6, _cl + 1.4));

    // Rakip
    if (remote) {
      _remote(dt);
    } else {
      _bot(dt);
    }

    if (serving) {
      serveWait -= dt;
      final s = p[server];
      ball = s.pos + Offset(s.side == 0 ? 0.35 : -0.35, 0);
      z = 1.0 + max(0, sin(time * 3)) * 0.4;
      if (s.side == 0 && (hit || serveWait <= 0)) {
        _serve(s, human: true, quality: hit ? 0.85 : 0.6);
      } else if (s.side == 1 && (serveWait <= 0 || (remote && rHit))) {
        _serve(s, human: remote, quality: remote && rHit ? 0.85 : 0.6);
      }
      rHit = rLob = false;
      return;
    }
    if (!live) return;

    // Benim vuruşum
    if (hit || lob) {
      final d = (ball - me.pos).distance;
      final coming = lastHitter == 1;
      if (coming && d < me.reach && z < 3.0 && ball.dy > _net && (!table || bounces == 1)) {
        final aim = joy.dx.abs() > 0.2 ? joy.dx.clamp(-1.0, 1.0) : (foe.pos.dx < _cw / 2 ? 0.75 : -0.75) * (rng.nextDouble() * 0.6 + 0.4);
        _hit(me, aim, lob: lob);
      } else {
        me.swing = 0.25; // boşa sallama
      }
    }

    _ballStep(dt);
  }

  /// Çevrimiçi host: misafirin oyuncusu (üstte). [rMove] hostun yönünde gelir.
  void _remote(double dt) {
    final b = foe;
    final run = rSprint && stamina2 > 0.05;
    stamina2 = (stamina2 + (run ? -0.45 : 0.22) * dt).clamp(0.0, 1.0);
    if (!serving) {
      b.vel = JoySettings.ease(b.vel, rMove * b.speed * (run ? 1.35 : 1), dt);
      b.pos += b.vel * dt;
    } else {
      b.vel = Offset.zero;
    }
    b.pos = Offset(b.pos.dx.clamp(-1.5, _cw + 1.5), b.pos.dy.clamp(-1.4, table ? _tableIn - 0.5 : _net - 0.6));
    if (!live || serving || !(rHit || rLob)) {
      rHit = rLob = false;
      return;
    }
    final d = (ball - b.pos).distance;
    if (lastHitter == 0 && d < b.reach && z < 3.0 && ball.dy < _net && (!table || bounces == 1)) {
      final aim = rMove.dx.abs() > 0.2 ? rMove.dx.clamp(-1.0, 1.0) : (me.pos.dx < _cw / 2 ? 0.75 : -0.75) * (rng.nextDouble() * 0.6 + 0.4);
      _hit(b, aim, lob: rLob);
    } else {
      b.swing = 0.25;
    }
    rHit = rLob = false;
  }

  /// Misafirin joystick'i: boştayken topa doğru hafif yardım (kendi bakışında).
  Offset assistMove(Offset joy) {
    if (joy.distance >= 0.15 || !live || bv.dy <= 0) return joy;
    final spot = predictHit(me) + const Offset(-0.5, 0.3);
    final d = spot - me.pos;
    return d.distance > 0.3 ? d / d.distance * min(0.55, (d.distance - 0.3) * 2) : Offset.zero;
  }

  /// Host → misafir: maçın tüm durumu (hostun bakışıyla).
  Map<String, dynamic> snapshot() => {
    'pl': [for (final x in p) [x.pos.dx, x.pos.dy, x.vel.dx, x.vel.dy, x.swing]],
    'sc': score,
    'fs': firstServer,
    'b': [ball.dx, ball.dy, z, vz, bv.dx, bv.dy],
    'f': [live, serving, secondServe, bouncedValid, serveBall, _done],
    'lh': lastHitter,
    'bo': bounces,
    't': time,
    'in': intro,
    'pa': pause,
    'bn': banner,
    'bt': bannerText,
    'ra': rally,
    'st2': stamina2,
  };

  /// Misafir: iki durum arasında oyuncuları ve topu yerelde sürdürür.
  void glide(double dt) {
    _net0 += dt;
    if (intro > 0 || pause > 0 || _done || _net0 > 0.25) return;
    for (final x in p) {
      x.pos += x.vel * dt;
    }
    if (!live || serving) return;
    ball += bv * dt;
    vz -= _g * dt;
    z = max(0, z + vz * dt);
  }

  double _net0 = 0;

  /// Misafir: hostun durumunu kortu 180° çevirerek uygular (misafir hep altta).
  void apply(Map<String, dynamic> m) {
    _net0 = 0;
    Offset flip(num x, num y) => Offset(_cw - x.toDouble(), _cl - y.toDouble());
    final pl = m['pl'] as List;
    final before = (score[0], score[1], bounces, p[1].swing);
    for (var i = 0; i < 2; i++) {
      final x = (pl[1 - i] as List).cast<num>();
      p[i].pos = flip(x[0], x[1]);
      p[i].vel = Offset(-x[2].toDouble(), -x[3].toDouble());
      p[i].swing = x[4].toDouble();
    }
    final sc = (m['sc'] as List).cast<num>();
    score[0] = sc[1].toInt();
    score[1] = sc[0].toInt();
    firstServer = 1 - (m['fs'] as num).toInt();
    final b = (m['b'] as List).cast<num>();
    ball = flip(b[0], b[1]);
    z = b[2].toDouble();
    vz = b[3].toDouble();
    bv = Offset(-b[4].toDouble(), -b[5].toDouble());
    final f = (m['f'] as List).cast<bool>();
    live = f[0];
    serving = f[1];
    secondServe = f[2];
    bouncedValid = f[3];
    serveBall = f[4];
    _done = f[5];
    lastHitter = 1 - (m['lh'] as num).toInt();
    bounces = (m['bo'] as num).toInt();
    time = (m['t'] as num).toDouble();
    intro = (m['in'] as num).toDouble();
    pause = (m['pa'] as num).toDouble();
    banner = (m['bn'] as num).toDouble();
    // Sayı yazıları misafirin bakışına çevrilir.
    bannerText = switch (m['bt'] as String?) {
      'KAZANAN VURUŞ!' => 'SAYI RAKİBİN',
      'SAYI RAKİBİN' => 'KAZANAN VURUŞ!',
      final t => t,
    };
    rally = (m['ra'] as num).toInt();
    stamina = (m['st2'] as num).toDouble();
    if (score[0] > before.$1) events.add('score');
    if (score[1] > before.$2) events.add('concede');
    if (bounces > before.$3) events.add('bounce');
    if (p[1].swing > before.$4 + 0.1 || p[0].swing > 0.29) events.add('hit');
  }

  void _bot(double dt) {
    final b = foe;
    Offset target;
    if (serving) {
      b.vel = Offset.zero;
      return;
    }
    if (live && lastHitter == 0) {
      final spot = predictHit(b) + const Offset(0.5, -0.3);
      target = spot;
    } else {
      // Ortaya, dip çizginin biraz arkasına dön
      target = Offset(_cw / 2 + (ball.dx - _cw / 2) * 0.3, table ? _tableIn - 1.3 : -0.8);
    }
    final d = target - b.pos;
    final sp = b.speed * (botBoost ? 1.15 : 0.92);
    b.vel = d.distance > 0.15 ? d / d.distance * min(sp, d.distance * 6) : Offset.zero;
    b.pos += b.vel * dt;
    b.pos = Offset(b.pos.dx.clamp(-1.5, _cw + 1.5), b.pos.dy.clamp(-0.9, table ? _tableIn - 0.5 : _net - 0.6));

    // Auta gidecek topa vurmaz, bırakır.
    final goingOut = live && bounces == 0 && !(serveBall && !table ? _inServiceBox(landing(), 0) : _inSingles(landing(), 0));
    if (live && lastHitter == 0 && ball.dy < _net && !goingOut) {
      final dd = (ball - b.pos).distance;
      final ok = bounces == 1 ? (vz < 0 && z < 1.3) || z < 0.35 : (!table && z < 1.8 && ball.dy < _net - 3.5);
      if (dd < b.reach + (botBoost ? 0.4 : 0) && ok) {
        // Hata: zayıf mental, uzaktan uzanma, sert top
        final speed = bv.distance;
        final errP = (0.05 + (10 - b.mental) * 0.022 + (dd / b.reach) * 0.08 + max(0, speed - 16) * 0.012).clamp(0.03, 0.5);
        // Geride kalan rakip toparlanır (maç kopmasın).
        final errK = botBoost ? 0.25 : 1.0;
        if (rng.nextDouble() < errP * errK) {
          // Bot hatası: auta ya da fileye
          final aim = (rng.nextDouble() - 0.5) * 2;
          _hit(b, aim, quality: 0.0);
          if (rng.nextBool()) {
            vz *= 0.45;
          } else {
            bv = Offset(bv.dx * 1.6 + (aim > 0 ? 3 : -3), bv.dy * 1.25);
          }
          return;
        }
        final aim = me.pos.dx > _cw / 2 ? -0.55 - rng.nextDouble() * 0.4 : 0.55 + rng.nextDouble() * 0.4;
        final lob = !table && me.pos.dy < _net + 4 && rng.nextDouble() < 0.5;
        _hit(b, aim, lob: lob, quality: botBoost ? 1.0 : 0.55 + b.mental * 0.04);
      }
    }
  }

  void _ballStep(double dt) {
    final prevY = ball.dy;
    ball += bv * dt;
    vz -= _g * dt;
    z += vz * dt;
    // File
    if ((prevY - _net) * (ball.dy - _net) < 0 && z < _netH) {
      events.add('net');
      if (serveBall && !secondServe && lastHitter == server) {
        _fault('FİLE');
      } else {
        _endPoint(1 - lastHitter, L('FİLE!'));
      }
      return;
    }
    if (z <= 0 && !(table && bounces == 1 && _offTable(ball) && z > _tableDrop)) {
      z = table && bounces == 1 && _offTable(ball) ? _tableDrop : 0;
      if (_serveTo case final to?) {
        // Masa tenisi servisi: kendi yarıda sekti, rakip yarıya geçer.
        events.add('bounce');
        _serveTo = null;
        final t = 1.0 - p[lastHitter].vurus * 0.012;
        bv = (to - ball) / t;
        vz = 0.5 * _g * t;
        return;
      }
      bounces++;
      events.add('bounce');
      if (bounces == 1) {
        final valid = serveBall && !table ? _inServiceBox(ball, lastHitter) : _inSingles(ball, lastHitter);
        if (!valid) {
          if (serveBall && !secondServe) {
            _fault('SERVİS HATASI');
          } else {
            _endPoint(1 - lastHitter, serveBall ? L('ÇİFT HATA') : 'AUT!');
          }
          return;
        }
        bouncedValid = true;
      } else {
        // İkinci sekme: vuran kazanır
        final ace = serveBall && rally == 0;
        _endPoint(lastHitter, ace ? 'AS!' : (lastHitter == 0 ? L('KAZANAN VURUŞ!') : L('SAYI RAKİBİN')));
        return;
      }
      vz = -vz * 0.62;
      bv *= 0.8;
    }
    // Top kortun çok dışına kaçtıysa (sekmeden sonra) — vuran kazanır
    if (bouncedValid && (ball.dy < -6 || ball.dy > _cl + 6 || ball.dx < -5 || ball.dx > _cw + 5)) {
      _endPoint(lastHitter, lastHitter == 0 ? L('KAZANAN VURUŞ!') : L('SAYI RAKİBİN'));
    }
  }

  void _fault(String why) {
    _say(why);
    events.add('fault');
    live = false;
    secondServe = true;
    serving = true;
    _serveTo = null;
    final s = p[server];
    ball = s.pos;
    z = 1;
    bv = Offset.zero;
    serveWait = s.side == 1 && !remote ? 0.9 : 3.0;
    // ikinci servise küçük bekleme
    pause = 0;
  }
}

// ======================================================================= ekran

class TennisMatchScreen extends StatefulWidget {
  const TennisMatchScreen({super.key, required this.me, required this.rival, this.tournament, this.volley = false, this.table = false, this.link});
  final MatchTeam me, rival;
  final String? tournament;

  /// Çevrimiçi: iki telefon aynı maçı görür. Maçı host (küçük koltuk)
  /// yönetir; misafir yalnız hareketini ve vuruşlarını yollar.
  final MatchLink? link;

  /// Voleybol: aynı oyun, salon sahası, yüksek file, voleybol topu, raketsiz.
  final bool volley, table;

  @override
  State<TennisMatchScreen> createState() => _TennisMatchScreenState();
}

class _TennisMatchScreenState extends State<TennisMatchScreen> with SingleTickerProviderStateMixin {
  late final _TSim sim = _TSim(widget.me, widget.rival, table: widget.table);
  late final GameTicker _ticker = GameTicker(_tick);
  final _audio = MatchAudio();
  Duration _last = Duration.zero;
  Offset _joy = Offset.zero;
  bool _hit = false, _lob = false, _sprint = false, _ended = false;

  // ------------------------------------------------------------ çevrimiçi
  bool _offline = false;

  /// Çevrimiçi maç erken bitti: 'disconnect' ya da 'noshow'.
  String? _cut;
  MatchLink? get _link => _offline ? null : widget.link;
  bool get _guest => _link != null && !_link!.host;
  int _hits = 0, _lobs = 0, _seenHits = 0, _seenLobs = 0;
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
        // Misafirin yönü hostun kortunda terstir.
        final mv = sim.assistMove(_joy);
        l.sendInput({'m': [-mv.dx, -mv.dy], 'h': _hits, 'l': _lobs, 's': _sprint});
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
      final m = inp['m'] as List?;
      sim.rMove = m == null ? Offset.zero : Offset((m[0] as num).toDouble(), (m[1] as num).toDouble());
      sim.rSprint = inp['s'] == true;
      final h = (inp['h'] as num?)?.toInt() ?? 0, lb = (inp['l'] as num?)?.toInt() ?? 0;
      if (h > _seenHits) {
        _seenHits = h;
        sim.rHit = true;
      }
      if (lb > _seenLobs) {
        _seenLobs = lb;
        sim.rLob = true;
      }
    }
    if (_guest) {
      // Misafir hesaplamaz: maçı hosttan alır, basışlarını sayar.
      if (_hit) _hits++;
      if (_lob) _lobs++;
      _hit = _lob = false;
      sim.glide(dt * _pace);
    } else {
      var left = dt * _pace;
      while (left > 0) {
        final s = min(1 / 120, left);
        sim.step(s, _joy, hit: _hit, lob: _lob, sprint: _sprint);
        _hit = _lob = false;
        left -= s;
      }
    }
    for (final e in sim.events) {
      switch (e) {
        case 'score':
          _audio.play('applause', volume: 0.9);
          HapticFeedback.mediumImpact();
        case 'concede':
          _audio.play('applause', volume: 0.5);
          _audio.play('groan', volume: 0.35);
        case 'hit' || 'serve' || 'lob':
          _audio.play('racket', volume: 0.7);
          HapticFeedback.selectionClick();
        case 'bounce':
          _audio.play('bounce_tennis', volume: 0.45);
        case 'net' || 'fault':
          _audio.play('ooh', volume: 0.6);
      }
    }
    sim.events.clear();
    _audio.intensity((sim.rally / 8).clamp(0.0, 1.0));
    if (sim.over && !_ended) {
      _ended = true;
      _audio.play('whistle_end', volume: 0.8);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final myServe = sim.serving && sim.server == 0;
    return Scaffold(
      backgroundColor: const Color(0xFF0E1A14),
      body: Stack(
        children: [
          Positioned.fill(
            child: sportCanvas(context, (t) => _CourtPainter(sim, widget.me.color, widget.rival.color, t, volley: widget.volley, table: widget.table), pad.top + 84),
          ),
          scoreboardAt(context, _scoreboard()),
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
                      fontSize: 25,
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
                      children: [
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: GameOrb(
                            label: myServe ? L('SERVİS') : (widget.volley ? L('SMAÇ') : L('VUR')),
                            sprite: widget.volley ? 'volley' : 'tennis',
                            size: 100,
                            ramp: rampGreen,
                            onDown: () => _hit = true,
                          ),
                        ),
                        Positioned(
                          right: 106,
                          bottom: 0,
                          child: GameOrb(label: widget.volley ? L('MANŞET') : 'LOB', sprite: 'cloud', size: 84, ramp: rampBlue, onDown: () => _lob = true),
                        ),
                        Positioned(
                          right: 30,
                          bottom: 108,
                          child: GameOrb(
                            label: L('KOŞ'),
                            sprite: 'bolt',
                            size: 64,
                            ramp: rampOrange,
                            charge: sim.stamina,
                            onDown: () => _sprint = true,
                            onUp: () => _sprint = false,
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
                color: const Color(0xDD0E1A14),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFFFFE15A))),
                      const SizedBox(height: 16),
                      Text(
                        _link?.connected == false ? L('Bağlanılıyor…') : 'Rakip bekleniyor… ${_link?.waitLeft ?? 0} sn',
                        style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                      const SizedBox(height: 6),
                      Text(L('Aynı kortta karşılaşacaksınız'), style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 13, color: Colors.white70)),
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

  Widget _scoreboard() {
    final t = max(0, (_matchSeconds - sim.time) / _pace).ceil();
    Widget side(MatchTeam team, _TP pl, int s, bool left, bool serve) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!left) Text('$s', style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900, fontSize: 26, )),
        if (!left) const SizedBox(width: 10),
        Container(width: 10, height: 26, decoration: BoxDecoration(color: team.color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 96),
          child: Column(
            crossAxisAlignment: left ? CrossAxisAlignment.start : CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                shortName(pl.name).toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 0.3),
              ),
              Text(
                serve ? L('● SERVİS') : team.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 9, fontWeight: FontWeight.w800, color: serve ? const Color(0xFFD7F03A) : Colors.white54),
              ),
            ],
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
          side(widget.me, sim.me, sim.score[0], true, sim.server == 0),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  sim.golden ? L('ALTIN') : '$t',
                  style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900, fontSize: 18, color: Color(0xFFD7F03A)),
                ),
                Text(L('TIE-BREAK'), style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 8, fontWeight: FontWeight.w800, color: Colors.white54)),
              ],
            ),
          ),
          side(widget.rival, sim.foe, sim.score[1], false, sim.server == 1),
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
        Text(widget.table ? L('MASA TENİSİ') : widget.volley ? 'VOLEYBOL' : L('TENİS'), style: TextStyle(fontFamily: pixelFont, fontSize: 27, letterSpacing: 4, color: Color(0xFFD7F03A))),
        const SizedBox(height: 8),
        Text(
          '${shortName(sim.me.name)}  vs  ${shortName(sim.foe.name)}',
          style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 18, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 4),
        Text(widget.table ? L('Takımların en güçlü oyuncuları masada') : L('Takımların en güçlü tenisçileri kortta'), style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 12, color: Colors.white54, fontWeight: FontWeight.w700)),
        const SizedBox(height: 18),
        Text(
          widget.table ? L('Joystick: yana kay ve vuruş yönünü seç\nTop masada sekince VUR, yüksek dönüş için LOB\n7 sayıyı alan kazanır') : L('Joystick: koş ve vuruş yönünü seç\nTop yanına gelince VUR, rakip fileye gelirse LOB\n7 sayıyı alan kazanır'),
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 13.5, height: 1.5, color: Colors.white70, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );

  Widget _endView() {
    final (a, b) = (sim.score[0], sim.score[1]);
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
          const SizedBox(height: 10),
          Text('$a - $b', style: TextStyle(fontFamily: pixelFont, fontSize: 37, )),
          const SizedBox(height: 24),
          PixelButton(width: 240, label: trUpper(widget.tournament != null ? L('Devam') : L('Bitir')), onTap: () => Navigator.pop(context, (a, b))),
        ],
      )),
    );
  }
}

// ======================================================================= kort

class _CourtPainter extends CustomPainter {
  _CourtPainter(this.sim, this.c0, this.c1, this.top, {this.volley = false, this.table = false});
  final double top;
  final bool volley, table;
  final _TSim sim;
  final Color c0, c1;

  @override
  void paint(Canvas canvas, Size size) =>
      view3dOn ? _paintRaw(canvas, size) : paintMatte(canvas, size, () => _paintRaw(canvas, size));

  /// Kort zemini, çizgiler ve servis kutusu (3 boyutta yere serilir).
  void _ground(Canvas canvas, double s, Offset Function(Offset) w) {
    final o = w(Offset.zero);
    final courtRect = Rect.fromLTWH(o.dx, o.dy, _cw * s, _cl * s);

    if (table) {
      if (!view3dOn) _tableTop(canvas, w, s);
    } else if (volley) {
      _volleyCourt(canvas, w, s, courtRect);
    } else {
    // Sert kort: dış yeşil, iç mavi
      canvas.drawRect(courtRect, Paint()..color = const Color(0xFF2F6FB3));
      final line = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.4, s * 0.07);
      canvas.drawRect(Rect.fromLTWH(o.dx, o.dy, _cw * s, _cl * s), line);
      canvas.drawLine(w(const Offset(_sx0, 0)), w(const Offset(_sx0, _cl)), line);
      canvas.drawLine(w(const Offset(_sx1, 0)), w(const Offset(_sx1, _cl)), line);
      canvas.drawLine(w(const Offset(_sx0, _net - _svc)), w(const Offset(_sx1, _net - _svc)), line);
      canvas.drawLine(w(const Offset(_sx0, _net + _svc)), w(const Offset(_sx1, _net + _svc)), line);
      canvas.drawLine(w(const Offset(_cw / 2, _net - _svc)), w(const Offset(_cw / 2, _net + _svc)), line);
      canvas.drawLine(w(const Offset(_cw / 2, 0)), w(const Offset(_cw / 2, 0.3)), line);
      canvas.drawLine(w(const Offset(_cw / 2, _cl)), w(const Offset(_cw / 2, _cl - 0.3)), line);

    }
    // Servis kutusu vurgusu (servis sırasında)
    if (sim.serving && !volley && !table) {
      final bottom = sim.server == 0;
      final right = sim.deuceSide;
      final x0 = (bottom == right) ? _sx0 : _cw / 2;
      final y0 = bottom ? _net - _svc : _net;
      canvas.drawRect(
        Rect.fromPoints(w(Offset(x0, y0)), w(Offset(x0 + (_sx1 - _sx0) / 2, y0 + _svc))),
        Paint()..color = const Color(0x33D7F03A),
      );
    }
  }

  // ---------------------------------------------------------------- 3 boyut
  double get _k => table ? 0.8 : 60 / (_cl + 5.4);

  /// Masanın yerden yüksekliği (dünya birimi).
  double get _lift => table ? 1.9 : 0;
  Offset _f(Offset p) => const Offset(20, 30) + (p - const Offset(_cw / 2, _cl / 2)) * _k;

  void _paint3d(Canvas canvas, Size size) {
    final cam = sim.rig.broadcast(size, target: Offset.lerp(_f(sim.ball), _f(sim.me.pos), 0.4)!, span: table ? 15 : 31, landSpan: table ? 34 : 72, follow: const Offset(0.4, 0.35), pitch: volley || table ? 0.52 : 0.6, lift: size.width > size.height ? 0 : 34);
    paintStadium3d(
      canvas,
      size,
      cam,
      c0: c0,
      c1: c1,
      time: sim.time,
      surface: table ? const Color(0xFF9C3A34) : volley ? const Color(0xFF1F5FA8) : const Color(0xFF3E8E5E),
      excite: sim.banner > 0 ? 0.8 : 0.0,
      crowd: volley || table ? CrowdStyle.arena : CrowdStyle.tennis,
      stand: volley || table ? const Color(0xFF242C3E) : const Color(0xFF24402F),
      indoor: volley || table,
    );
    cam.onGround(canvas, () => _ground(canvas, _k * groundRes, (p) => _f(p) * groundRes));

    // Vuruş menzili halkası yerde, oyuncunun altında
    final me = sim.me;
    final d = (sim.ball - me.pos).distance;
    if (sim.live && sim.lastHitter == 1 && sim.ball.dy > _net && d < me.reach * 1.6) {
      final ok = d < me.reach && sim.z < 3;
      cam.onGround(
        canvas,
        () => canvas.drawCircle(
          _f(me.pos) * groundRes,
          me.reach * _k * groundRes,
          Paint()
            ..color = ok ? const Color(0xCCD7F03A) : const Color(0x55FFFFFF)
            ..style = PaintingStyle.stroke
            ..strokeWidth = ok ? 4 : 2,
        ),
      );
    }

    final list = DepthList(cam);
    Sideline3d(canvas, cam, list, time: sim.time, c0: c0, c1: c1, excite: sim.banner > 0).build(
      table ? SideScene.tableTennis : (volley ? SideScene.volley : SideScene.tennis),
      play: table ? Rect.fromPoints(_f(_tableRect.topLeft), _f(_tableRect.bottomRight)) : Rect.fromPoints(_f(Offset.zero), _f(const Offset(_cw, _cl))),
    );
    for (final pl in sim.p) {
      final g = _f(pl.pos);
      final a = _figure(canvas, cam, pl);
      list.add(g, () => _playerRaw(canvas, cam, pl, a));
    }
    // Hakem, yandan bakışta kortun karşı kenarında oturur (oyunu kapatmaz).
    final chair = _f(Offset(size.width > size.height ? -1.6 : _cw + 1.5, _net));
    list.add(chair, () => _umpire3d(canvas, cam, chair));
    final mid = _f(const Offset(_cw / 2, _net));
    if (table) list.add(mid, () => _table3d(canvas, cam), bias: (size.width > size.height ? 4.4 : 7.6) * _k);
    list.add(mid, () => _net3d(canvas, cam));
    final bs = _ballSpot(), b = Offset(bs.$1, bs.$2);
    if (!sim.serving) list.add(b, () {
      final u = cam.scaleAt(b), under = table && !sim._offTable(sim.ball) ? _lift : 0.0;
      final z = bs.$3;
      canvas.drawOval(Rect.fromCenter(center: cam.at(b, under), width: u * (1.0 + z * 0.04) * (table ? 0.6 : 1), height: u * (table ? 0.28 : 0.5)), Paint()..color = const Color(0x66000000));
      _ballAt(canvas, cam.at(b, z), cam.scaleAt(b, z) * _ballR);
    }, bias: -0.3);
    list.paint();
    if (volley || table) spotBeams(canvas, size, cam, const Offset(20, 30));
    paintVignette3d(canvas, size);
  }

  /// Hakem kulesi: merdivenli yüksek sandalye, üstünde hakem.
  void _umpire3d(Canvas canvas, Cam3D cam, Offset c) {
    final m = Mesh3D(cam);
    for (final (dx, dy) in [(-0.8, -0.8), (0.8, -0.8), (-0.8, 0.8), (0.8, 0.8)]) {
      m.box(Rect.fromCenter(center: c + Offset(dx, dy), width: 0.25, height: 0.25), 0, 3.2, const Color(0xFF1F5E3A));
    }
    m.box(Rect.fromCenter(center: c, width: 2.0, height: 2.0), 3.2, 3.6, const Color(0xFF2E7D4F));
    m.flush(canvas);
    _umpire(canvas, cam, c, 3.6);
  }

  static const _tableRect = Rect.fromLTRB(_sx0, _tableIn, _sx1, _cl - _tableIn);

  /// Masa tenisi masası: ayaklar, kalın tabla, beyaz çizgiler.
  void _table3d(Canvas canvas, Cam3D cam) {
    final m = Mesh3D(cam), r = Rect.fromPoints(_f(_tableRect.topLeft), _f(_tableRect.bottomRight)), z = _lift;
    m.ground(r.shift(const Offset(0.4, 0.4)), const Color(0x44000000), 0.03);
    for (final x in [r.left + 0.6, r.right - 0.6]) {
      for (final y in [r.top + 1.2, r.center.dy - 0.7, r.center.dy + 0.7, r.bottom - 1.2]) {
        m.box(Rect.fromCenter(center: Offset(x, y), width: 0.24, height: 0.24), 0, z - 0.2, const Color(0xFF2A2C33));
      }
    }
    m.box(r, z - 0.22, z, const Color(0xFF174A86), top: const Color(0xFF1F6BBF));
    const w = 0.13;
    for (final l in [
      Rect.fromLTRB(r.left, r.top, r.right, r.top + w), Rect.fromLTRB(r.left, r.bottom - w, r.right, r.bottom), //
      Rect.fromLTRB(r.left, r.top, r.left + w, r.bottom), Rect.fromLTRB(r.right - w, r.top, r.right, r.bottom),
      Rect.fromCenter(center: r.center, width: w * 0.6, height: r.height),
    ]) {
      m.ground(l, Colors.white, z + 0.01);
    }
    m.flush(canvas);
  }

  /// 2 boyutta masa (üstten).
  void _tableTop(Canvas canvas, Offset Function(Offset) w, double s) {
    final r = Rect.fromPoints(w(_tableRect.topLeft), w(_tableRect.bottomRight));
    canvas.drawRect(r.shift(Offset(s * 0.4, s * 0.5)), Paint()..color = const Color(0x55000000));
    canvas.drawRect(r, Paint()..color = const Color(0xFF1F6BBF));
    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.4, s * 0.1);
    canvas.drawRect(r, line);
    canvas.drawLine(r.topCenter, r.bottomCenter, line..strokeWidth = 1.2);
  }

  void _net3d(Canvas canvas, Cam3D cam) {
    final a = _f(Offset(table ? _sx0 - 0.3 : -0.9, _net)), b = _f(Offset(table ? _sx1 + 0.3 : _cw + 0.9, _net));
    final hi = volley ? 5.0 : _lift + _netH * _k * 1.05, lo = volley ? 2.7 : _lift;
    Offset pt(double t, double z) => cam.at(Offset.lerp(a, b, t)!, z);
    canvas.drawPath(Path()..addPolygon([pt(0, lo), pt(1, lo), pt(1, hi), pt(0, hi)], true), Paint()..color = const Color(0x44101010));
    final mesh = Paint()
      ..color = const Color(0x77FFFFFF)
      ..strokeWidth = 0.8;
    for (var i = 0; i <= 44; i++) {
      canvas.drawLine(pt(i / 44, lo), pt(i / 44, hi), mesh);
    }
    for (var i = 0; i <= 4; i++) {
      final z = lo + (hi - lo) * i / 4;
      canvas.drawLine(pt(0, z), pt(1, z), mesh);
    }
    line3d(canvas, cam, a, hi, b, hi, table ? 0.14 : 0.28, Colors.white);
    if (!volley && !table) {
      // Orta bant
      final c = Offset.lerp(a, b, 0.5)!;
      line3d(canvas, cam, c, 0, c, hi, 0.2, Colors.white);
    }
    for (final p in [a, b]) {
      line3d(canvas, cam, p, _lift, p, hi + 0.15, table ? 0.16 : 0.32, const Color(0xFF2A2C33));
    }
    if (volley) {
      for (final p in [_f(const Offset(0, _net)), _f(const Offset(_cw, _net))]) {
        for (var i = 0; i < 6; i++) {
          line3d(canvas, cam, p, hi - 0.6 + i * 0.4, p, hi - 0.2 + i * 0.4, 0.16, i.isEven ? const Color(0xFFD7262E) : Colors.white, cap: StrokeCap.butt);
        }
      }
    }
  }

  void _paintRaw(Canvas canvas, Size size) {
    if (view3dOn) return _paint3d(canvas, size);
    // Stadyum futboldakinin birebir aynısı; kort (kaçış alanıyla) onun içine sığar.
    final (field, fu) = paintFootballStadium(
      canvas,
      size,
      c0: c0,
      c1: c1,
      time: sim.time,
      surface: table ? const Color(0xFF9C3A34) : volley ? const Color(0xFF1F5FA8) : const Color(0xFF3E8E5E),
      excite: sim.banner > 0 ? 0.8 : 0.0,
      crowd: volley || table ? CrowdStyle.arena : CrowdStyle.tennis,
      stand: volley || table ? const Color(0xFF141A26) : const Color(0xFF15241A),
    );
    _u = fu * (table ? 1.4 : 1);
    final s = min(field.width / (_cw + 3.4), field.height / (_cl + 5.4)) * (table ? 0.95 : 1);
    final o = Offset(field.center.dx - _cw * s / 2, field.center.dy - _cl * s / 2);
    Offset w(Offset p) => o + p * s;
    _ground(canvas, s, w);

    final players = [...sim.p]..sort((a, b) => a.pos.dy.compareTo(b.pos.dy));
    // Üstteki oyuncu fileden önce, alttaki sonra çizilir.
    for (final pl in players.where((q) => q.pos.dy < _net)) {
      _player(canvas, pl, w(pl.pos), s);
    }
    _netPaint(canvas, w, s);
    // Hakem sandalyesi (filenin sağ ucunda)
    final ch = w(const Offset(_cw + 1.1, _net));
    canvas.drawRect(Rect.fromCenter(center: ch + Offset(0, -s * 0.2), width: s * 0.9, height: s * 1.3), Paint()..color = const Color(0xFF1F5E3A));
    canvas.drawRect(Rect.fromCenter(center: ch + Offset(0, -s * 0.2), width: s * 0.9, height: s * 1.3).deflate(2), Paint()..color = const Color(0xFF2E7D4F));
    // Hakem: oyuncularla aynı boyda (futbol ölçeği), sandalyede
    upright(canvas, ch, () => _umpire(canvas, flatCam3d(const Offset(48, 30), ch, _u, land: sportLand), const Offset(48, 30), 0));
    _ball(canvas, w, s, beforeNet: true);
    for (final pl in players.where((q) => q.pos.dy >= _net)) {
      _player(canvas, pl, w(pl.pos), s);
    }
    _ball(canvas, w, s, beforeNet: false);

    // Vuruş menzili halkası: top yakınsa ve sana geliyorsa
    final me = sim.me;
    final d = (sim.ball - me.pos).distance;
    if (sim.live && sim.lastHitter == 1 && sim.ball.dy > _net && d < me.reach * 1.6) {
      final ok = d < me.reach && sim.z < 3;
      canvas.drawCircle(
        w(me.pos),
        me.reach * s,
        Paint()
          ..color = ok ? const Color(0xCCD7F03A) : const Color(0x55FFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = ok ? 3 : 1.5,
      );
    }
  }

  void _volleyCourt(Canvas canvas, Offset Function(Offset) w, double s, Rect court) {
    // Salon sahası: dışı mavi serbest bölge, içi turuncu; 3 m hücum çizgileri.
    canvas.drawRect(court.inflate(s * 1.4), Paint()..color = const Color(0xFF1F5FA8));
    canvas.drawRect(court, Paint()..color = const Color(0xFFE8873A));
    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.6, s * 0.08);
    canvas.drawRect(court, line);
    const atk = _cl / 6; // hücum çizgisi (gerçekte 3 m / 9 m)
    canvas.drawLine(w(const Offset(0, _net - atk)), w(const Offset(_cw, _net - atk)), line);
    canvas.drawLine(w(const Offset(0, _net + atk)), w(const Offset(_cw, _net + atk)), line);
    final tp = TextPainter(
      text: TextSpan(text: 'EMU', style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: s * 1.6, fontWeight: FontWeight.w900, color: const Color(0x33FFFFFF), letterSpacing: s * 0.2)),
      textDirection: TextDirection.ltr,
    )..layout();
    for (final y in [_net / 2, _net * 1.5]) {
      tp.paint(canvas, w(Offset(_cw / 2, y)) - Offset(tp.width / 2, tp.height / 2));
    }
  }

  void _netPaint(Canvas c, Offset Function(Offset) w, double s) {
    final a = w(Offset(table ? _sx0 - 0.3 : -0.9, _net)), b = w(Offset(table ? _sx1 + 0.3 : _cw + 0.9, _net));
    final h = s * (volley ? 1.7 : 0.75);
    c.drawRect(Rect.fromLTRB(a.dx, a.dy - h, b.dx, a.dy), Paint()..color = const Color(0x55101010));
    final mesh = Paint()
      ..color = const Color(0x88FFFFFF)
      ..strokeWidth = 0.7;
    for (var x = a.dx; x < b.dx; x += 4) {
      c.drawLine(Offset(x, a.dy - h), Offset(x, a.dy), mesh);
    }
    c.drawRect(Rect.fromLTRB(a.dx, a.dy - h - 2, b.dx, a.dy - h + 1), Paint()..color = Colors.white);
    for (final x in [a.dx, b.dx]) {
      c.drawRect(Rect.fromLTWH(x - 2, a.dy - h - 4, 4, h + 4), Paint()..color = const Color(0xFF222222));
    }
    if (volley) {
      // Kırmızı-beyaz antenler (saha çizgisinin üstünde)
      for (final x in [w(const Offset(0, _net)).dx, w(const Offset(_cw, _net)).dx]) {
        for (var i = 0; i < 6; i++) {
          c.drawRect(Rect.fromLTWH(x - 1.5, a.dy - h - s * 0.9 + i * s * 0.15, 3, s * 0.15), Paint()..color = i.isEven ? const Color(0xFFD7262E) : Colors.white);
        }
      }
    }
  }

  void _ball(Canvas c, Offset Function(Offset) w, double s, {required bool beforeNet}) {
    final top = sim.ball.dy < _net;
    if (top != beforeNet || sim.serving) return; // servis öncesi top avuçta
    final g = w(sim.ball);
    final r = s * 0.16 + 1.2;
    c.drawOval(Rect.fromCenter(center: g, width: r * 2.4, height: r * 1.0), Paint()..color = const Color(0x55000000));
    var b = g - Offset(0, sim.z * s * 1.1);
    for (final p in sim.p) {
      final m = AthleteMotion.of(p), a = _figs[p.side];
      if (a == null || !sim.live || sim.lastHitter != p.side || m.act == '' || m.actT >= 0.3) continue;
      if (m.actT < 0.07 || m.mark == null) m.mark = _touch(a, p);
      final at = w(p.pos), q = a.pt(m.mark!) - at; // dik çizilen oyuncunun yerinden
      b = Offset.lerp(at + (sportLand ? Offset(q.dy, -q.dx) : q), b, ease01((m.actT - 0.05) / 0.24))!;
    }
    _ballAt(c, b, r);
  }

  void _ballAt(Canvas c, Offset at, double r) {
    ballSeen = at;
    if (volley) {
      // Voleybol topu: büyük, sarı-mavi-beyaz paneller
      final vr = r;
      c.drawCircle(at, vr + 1, Paint()..color = const Color(0xFF1A2440));
      c.drawCircle(at, vr, Paint()..color = Colors.white);
      final rect = Rect.fromCircle(center: at, radius: vr);
      final spin = sim.time * 6;
      for (final (k, col) in [(0, const Color(0xFFFFD23F)), (2, const Color(0xFF1F5FD1)), (4, const Color(0xFFFFD23F))]) {
        c.drawArc(rect.deflate(vr * 0.15), spin + k * pi / 3, pi / 3, false, Paint()..color = col..style = PaintingStyle.stroke..strokeWidth = vr * 0.55);
      }
      return;
    }
    c.drawCircle(at, r + 1, Paint()..color = table ? const Color(0xFF7A4A10) : const Color(0xFF3B4A10));
    c.drawCircle(at, r, Paint()..color = table ? const Color(0xFFFFF3E0) : const Color(0xFFD7F03A));
  }

  void _player(Canvas canvas, _TP p, Offset at, double s) => upright(canvas, at, () {
    final cam = flatCam3d(_f(p.pos), at, _u, land: sportLand);
    _playerRaw(canvas, cam, p, _figure(canvas, cam, p));
  });

  /// Futbol ölçeği: oyuncular futboldakiyle aynı boyda.
  double _u = 1;

  static final _umpireKey = Object();

  /// Hakem: sandalyede oturur, gözü ve başı topla gider gelir.
  void _umpire(Canvas canvas, Cam3D cam, Offset c, double z) {
    final mid = _f(const Offset(_cw / 2, _net)), m = AthleteMotion.of(_umpireKey)..tick(c, look: mid - c);
    final q = seated(sim.time, 0.0)..headTurn = m.headTo(_f(sim.ball) - c);
    AthletePainter(canvas, cam, m.ease(q.build(), 0.2), officialLook('hakem'), c, m.fwd, z, athleteK).paint();
  }

  /// Topun çizilen yarıçapı (saha birimi).
  double get _ballR => volley ? 0.46 : (table ? 0.17 : 0.27);

  /// Elin ya da raketin topa değdiği nokta: top hep yüzeyin önündedir.
  V3 _touch(AthletePainter a, _TP p) {
    final m = AthleteMotion.of(p), net = (0.0, p.side == 0 ? -1.0 : 1.0, 0.0), h = a.hand(1);
    if (volley) {
      if (m.act == 'manset') return vAdd(vMul(vAdd(a.hand(0), h), 0.5), (0, net.$2 * 0.1, _ballR + 0.2));
      return vAdd(h, vAdd(vMul(net, _ballR + 0.12), (0, 0, 0.12)));
    }
    final (c, _, _, n, _) = _face(a, p);
    return vAdd(c, vMul(n, _ballR + 0.08));
  }

  /// Topun çizileceği yer: vuruşta raketin yüzünden çıkar, sonra gerçek yoluna
  /// girer; raketin, oyuncunun ya da masanın içine girmez.
  V3 _ballSpot() {
    final g = _f(sim.ball);
    var b = (g.dx, g.dy, _ballR + _lift + (table ? sim.z : max(0.0, sim.z)) * _k * 1.05);
    for (final p in sim.p) {
      final m = AthleteMotion.of(p), a = _figs[p.side];
      if (a == null) continue;
      if (sim.live && sim.lastHitter == p.side && m.actT < 0.3 && m.act != '') {
        if (m.actT < 0.07 || m.mark == null) m.mark = _touch(a, p);
        b = vMix(m.mark!, b, ease01((m.actT - 0.05) / 0.24));
      }
      if (vLen(vSub(b, a.w[Joint.chest])) > 5) continue;
      if (!volley) {
        final (c, dir, ax, n, r) = _face(a, p);
        final d = vSub(b, c), side = vDot(d, n), need = _ballR + 0.06;
        final x = vDot(d, ax) / (r + _ballR), y = vDot(d, dir) / (r * 1.2 + _ballR);
        if (side.abs() < need && x * x + y * y < 1) b = vAdd(b, vMul(n, need - side));
      }
      b = clearBall(b, _ballR, a.w, athleteK);
    }
    return b;
  }

  final _figs = <int, AthletePainter>{};

  /// Duruş: servis, düz, ters, smaç, manşet, bekleyiş.
  AthletePainter _figure(Canvas canvas, Cam3D cam, _TP p) {
    const k = athleteK;
    final at = _f(p.pos), ball = _f(sim.ball), to = ball - at, t = sim.time + p.side * 1.7;
    final net = Offset(0, p.side == 0 ? -1.0 : 1.0);
    final m = AthleteMotion.of(p)..tick(at, look: net, strafe: true);
    final serving = sim.serving && sim.server == p.side;
    // Yeni vuruş: topun hangi yanda ve ne yükseklikte olduğuna göre seçilir
    if (p.swing > 0 && !m.flag) {
      final lat = to.dx * m.right.dx + to.dy * m.right.dy, high = sim.z > (volley ? 1.9 : 2.2);
      final served = m.side == 9;
      m.start(served && !table ? 'servis' : (high && !table ? 'smac' : (volley ? 'manset' : (lat < -0.25 ? 'ters' : 'duz'))));
    }
    m.flag = p.swing > 0;
    if (serving) m.side = 9; // sıradaki vuruş servistir

    final q = Pose.ready(t, low: table ? 0.14 : 0.1, wide: table ? 0.28 : 0.22);
    q.run(m.phase, m.speed);
    // Yan adımda bacaklar gidilen yöne açılır
    q.headTurn = m.headTo(to);
    if (volley) {
      q.hands = [(-0.24, 0.4, 1.12), (0.24, 0.4, 1.12)];
    } else {
      q.hands = [(-0.12, 0.38, 1.08), (0.24, 0.36, 1.1)];
    }
    const d = 0.46;
    final over = max(m.at('servis', d), m.at('smac', d)), fore = m.at('duz', d), back = m.at('ters', d), bump = m.at('manset', d);
    // Vuruş yayı: temas anı başta, kalan süre kolun savruluşu
    V3 sweep(double x, V3 b, V3 c) => x < 0.2 ? b : vMix(b, c, ease01((x - 0.2) / 0.5));
    // Raket topun yüksekliğinde karşılar
    final hz = (_lift / k + sim.z * _k * 1.05 / k - 0.2).clamp(0.75, 1.45);
    if (over >= 0) {
      q
        ..lift = (volley || m.act == 'smac' ? 0.5 : 0.16) * sin(pi * min(1, over * 1.2))
        ..lean = -0.08 + 0.34 * ease01(over * 1.6)
        ..twist = 0.3 - 1.0 * ease01(over * 2)
        ..hands[1] = sweep(over, (0.12, 0.34, 2.06), (-0.26, 0.46, 0.98))
        ..hands[0] = vMix((-0.2, 0.36, 1.8), (-0.3, 0.12, 1.05), ease01(over * 2));
    } else if (fore >= 0) {
      q
        ..twist = 0.35 - 1.1 * ease01(fore * 1.8)
        ..lean += 0.06
        ..hands[1] = sweep(fore, (0.42, 0.52, hz), (-0.3, 0.36, 1.58))
        ..hands[0] = (-0.42, 0.26, 1.18);
    } else if (back >= 0) {
      q
        ..twist = -0.4 + 1.05 * ease01(back * 1.8)
        ..hands[1] = sweep(back, (-0.14, 0.56, hz), (0.56, 0.36, 1.5))
        ..hands[0] = table ? (-0.4, 0.2, 1.1) : vMix((-0.5, 0.06, 1.0), (-0.44, -0.2, 1.1), ease01(back * 2));
    } else if (bump >= 0) {
      // Manşet: iki kol kenetli, dizden yukarı itiş
      final e = sin(pi * min(1, bump * 1.2));
      q
        ..pz -= 0.2 * (1 - e)
        ..lean = 0.34
        ..hands = [(-0.05, 0.6, 0.92 + 0.34 * e), (0.05, 0.6, 0.92 + 0.34 * e)]
        ..elbow = [(-0.3, 0, -1), (0.3, 0, -1)];
    } else if (serving) {
      // Topu sektirip havaya atar
      final toss = max(0.0, sin(t * 3));
      q
        ..pz = 0.9
        ..lean = 0.02
        ..twist = 0.4
        ..hands[0] = (-0.3, 0.5, 1.06 + 0.4 * toss)
        ..hands[1] = volley ? (0.3, -0.05, 1.5) : (0.36, -0.1, 1.05 + 0.5 * toss);
    } else if (volley && sim.live && to.distance < 9 && sim.z > 1.6) {
      q.hands = [(-0.2, 0.32, 1.72), (0.2, 0.32, 1.72)]; // parmak pas hazırlığı
    } else if (!volley && sim.live && sim.lastHitter != p.side && to.distance < 11) {
      // Top gelirken raketi geri alır
      final lat = to.dx * m.right.dx + to.dy * m.right.dy, e = 1 - to.distance / 11;
      q
        ..twist += (lat < -0.25 ? -0.7 : 0.7) * e
        ..mix(1, lat < -0.25 ? (-0.4, 0.12, 1.02) : (0.66, -0.1, 1.02), e * 1.4);
    }
    if (over >= 0 || fore >= 0 || back >= 0 || bump >= 0) m.side = 1;

    final color = p.side == 0 ? c0 : c1;
    final a = AthletePainter(
      canvas,
      cam,
      m.ease(q.build(), p.swing > 0 || over >= 0 || fore >= 0 || back >= 0 ? 0.72 : 0.36),
      AthleteLook(
        name: p.item?.name ?? 'tenis${p.side}',
        kit: Kit.plain(color),
        shorts: volley || table ? const Color(0xFF15141A) : Colors.white,
        socks: Colors.white,
        shoes: const Color(0xFFF1F2F5),
        number: volley ? '${(p.side * 5 + 7)}' : null,
      ),
      at,
      m.fwd,
      0,
      k,
    );
    m.world = a.w;
    return _figs[p.side] = a;
  }

  void _playerRaw(Canvas canvas, Cam3D cam, _TP p, AthletePainter a) {
    final at = _f(p.pos), m = AthleteMotion.of(p);
    if (p.side == 0) athleteRing(canvas, cam, at, const Color(0xFFFFE9A8));
    // Servisten önce top öteki avuçtadır, havaya atılır
    V3? held;
    if (sim.serving && sim.server == p.side) {
      final toss = max(0.0, sin((sim.time + p.side * 1.7) * 3)), h = a.hand(0);
      held = clearBall((h.$1, h.$2, h.$3 + _ballR + 0.13 + toss * 1.1), _ballR, a.w, athleteK);
    }
    a
      ..ground()
      ..paint(extra: [
        if (!volley) (a.depthOf(Joint.ha + 1) - 0.12, () => _racket(canvas, cam, a, p)),
        if (held != null) (cam.depthXY(held.$1, held.$2, held.$3) - 0.1, () => _ballAt(canvas, a.pt(held!), cam.scaleAt(Offset(held.$1, held.$2), held.$3) * _ballR)),
      ]);
    if (sim.live && sim.lastHitter == p.side && m.act != '' && m.mark != null) hitBurst(canvas, a.pt(m.mark!), m.actT / 0.25, a.u * 0.22);
    if (p.side == 0) athleteArrow(canvas, a.s[Joint.head] - Offset(0, a.u * 0.44), a.u);
  }

  /// Raketin yüzü: (orta, sap ekseni, en ekseni, fileye bakan dikme, yarıçap).
  (V3, V3, V3, V3, double) _face(AthletePainter a, _TP p) {
    final h = a.hand(1), e = a.w[Joint.el + 1], fw = (0.0, p.side == 0 ? -1.0 : 1.0, 0.0);
    // Sap ön kolun uzantısı; yüz hep fileye dönük kalır
    // Beklerken raket yana yatar, yüzün önüne gelmez
    final m0 = AthleteMotion.of(p), rest = ease01((m0.actT - 0.35) / 0.3) * (table ? 0.8 : 1.3);
    var dir = vAdd(vUnit(vSub(h, e)), (m0.right.dx * rest, m0.right.dy * rest, 0.45));
    dir = vUnit(vSub(dir, vMul(fw, vDot(dir, fw) * 0.75)));
    final ax = vUnit((dir.$2 * fw.$3 - dir.$3 * fw.$2, dir.$3 * fw.$1 - dir.$1 * fw.$3, dir.$1 * fw.$2 - dir.$2 * fw.$1));
    var n = vUnit((ax.$2 * dir.$3 - ax.$3 * dir.$2, ax.$3 * dir.$1 - ax.$1 * dir.$3, ax.$1 * dir.$2 - ax.$2 * dir.$1));
    if (vDot(n, fw) < 0) n = vMul(n, -1);
    final m = a.metre, r = (table ? 0.115 : 0.17) * m;
    return (vAdd(h, vMul(dir, (table ? 0.1 : 0.3) * m + r * 1.15)), dir, ax, n, r);
  }

  /// Raket elde, ön kolun uzantısında; yüzü vuruş yönüne bakar.
  void _racket(Canvas canvas, Cam3D cam, AthletePainter a, _TP p) {
    final h = a.hand(1);
    final (c, dir, ax, _, r) = _face(a, p);
    line3d(canvas, cam, Offset(h.$1, h.$2), h.$3, Offset(c.$1, c.$2), c.$3, table ? 0.16 : 0.13, table ? const Color(0xFF8A5A2A) : const Color(0xFF16161B));
    final path = Path()..addPolygon([for (var i = 0; i < 18; i++) a.pt(vAdd(c, vAdd(vMul(ax, cos(i * pi / 9) * r), vMul(dir, sin(i * pi / 9) * r * 1.2))))], true);
    canvas.drawPath(path, Paint()..color = table ? const Color(0xFFD7262E) : const Color(0x66FFFFFF));
    if (!table) {
      final str = Paint()..color = const Color(0x88FFFFFF)..strokeWidth = 0.7;
      for (final s in const [-0.5, 0.0, 0.5]) {
        final w = sqrt(1 - s * s);
        canvas.drawLine(a.pt(vAdd(c, vAdd(vMul(ax, s * r), vMul(dir, -w * r * 1.2)))), a.pt(vAdd(c, vAdd(vMul(ax, s * r), vMul(dir, w * r * 1.2)))), str);
        canvas.drawLine(a.pt(vAdd(c, vAdd(vMul(dir, s * r * 1.2), vMul(ax, -w * r)))), a.pt(vAdd(c, vAdd(vMul(dir, s * r * 1.2), vMul(ax, w * r)))), str);
      }
    }
    canvas.drawPath(path, Paint()..color = const Color(0xFF16161B)..style = PaintingStyle.stroke..strokeWidth = max(1.4, a.u * (table ? 0.02 : 0.034)));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

/// Testler için: maçı ekransız oynatır. [play] ise "insan" oyuncu topa koşar,
/// menzildeyken VUR'a basar (gerçek bir oyuncu gibi bazen geç kalır).
final debugTennisTally = <String, int>{};

(int, int) debugTennisRun(MatchTeam a, MatchTeam b, {bool play = true, int seed = 1, bool table = false}) {
  final sim = _TSim(a, b, seed: seed, table: table);
  final rng = Random(seed * 31 + 5);
  const dt = 1 / 120;
  var reactLeft = 0.0;
  for (var i = 0; i < 120 * 400 && !sim.over; i++) {
    var joy = Offset.zero;
    var hit = false;
    if (play && sim.live && sim.lastHitter == 1) {
      final spot = sim.predictHit(sim.me) + const Offset(-0.5, 0.3);
      final d = spot - sim.me.pos;
      joy = d.distance > 0.25 ? d / d.distance : Offset.zero;
      final dd = (sim.ball - sim.me.pos).distance;
      if (dd < sim.me.reach && sim.ball.dy > _net && sim.z < 2.2) {
        reactLeft -= dt;
        if (reactLeft <= 0) {
          hit = rng.nextDouble() < 0.9;
          reactLeft = 0.05 + rng.nextDouble() * 0.12;
          if (hit) joy = Offset((rng.nextDouble() - 0.5) * 2, 0);
        }
      }
    } else if (play && sim.serving && sim.server == 0) {
      hit = rng.nextDouble() < 0.02;
    }
    sim.step(dt, joy, hit: hit);
    for (final e in sim.events) {
      debugTennisTally[e] = (debugTennisTally[e] ?? 0) + 1;
    }
    if (sim.banner > 1.39 && sim.bannerText != null) debugTennisTally['!${sim.bannerText}'] = (debugTennisTally['!${sim.bannerText}'] ?? 0) + 1;
    sim.events.clear();
  }
  return (sim.score[0], sim.score[1]);
}

/// Test: çevrimiçi tenis. Misafir kendi (çevrilmiş) kortunda topa koşar ve
/// vurur; host maçı yönetir. (hostun skoru, misafirin gördüğü skor, misafirin vuruş sayısı)
@visibleForTesting
((int, int), (int, int), int) debugTennisOnline(MatchTeam a, MatchTeam b, {bool play = true, int seed = 1, bool table = false}) {
  final host = _TSim(a, b, seed: seed, table: table)..remote = true;
  final guest = _TSim(b, a, seed: seed + 3, table: table);
  guest.apply(host.snapshot());
  const dt = 1 / 120;
  var guestHits = 0;
  for (var i = 0; i < 120 * 200 && !host.over; i++) {
    // Host oyuncusu: topa koşar, menzildeyse vurur.
    var hj = Offset.zero;
    var hHit = false;
    if (host.live && host.lastHitter == 1) {
      final d = host.predictHit(host.me) + const Offset(-0.5, 0.3) - host.me.pos;
      hj = d.distance > 0.3 ? d / d.distance : Offset.zero;
      hHit = (host.ball - host.me.pos).distance < host.me.reach && host.ball.dy > _net && host.z < 2.2;
    }
    if (host.serving && host.server == 0) hHit = true;
    // Misafir: kendi bakışında aynı şeyi yapar, girdisi çevrilip hosta gider.
    if (play) {
      final mv = guest.assistMove(Offset.zero);
      host.rMove = Offset(-mv.dx, -mv.dy);
      final canHit = guest.live && guest.lastHitter == 1 && (guest.ball - guest.me.pos).distance < guest.me.reach && guest.ball.dy > _net && guest.z < 2.2;
      if (canHit || (guest.serving && guest.server == 0)) {
        host.rHit = true;
        if (canHit) guestHits++;
      }
    }
    host.step(dt, hj, hit: hHit);
    host.events.clear();
    guest.apply(host.snapshot());
    guest.events.clear();
  }
  return ((host.score[0], host.score[1]), (guest.score[0], guest.score[1]), guestHits);
}
