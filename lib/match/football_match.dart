import 'dart:async';
import '../widgets/character_duel.dart' show MatchCheer;
import '../widgets/game_tutorial.dart';
import '../core/ball_skin.dart';
import '../core/goal_fx.dart';
import 'dart:math';
import 'dart:ui' as ui;
import 'dart:ui' show PointMode;
import 'mac_cizim.dart';
import 'game_ticker.dart';

import 'package:flutter/material.dart';
import '../l10n/lang.dart';

import '../widgets/game_tutorial.dart' show PixelButton, PixelCloseButton;

import '../widgets/pixel_text.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../app/fonts.dart';
import '../core/models.dart';
import '../core/wallet.dart';
import '../widgets/character_avatar.dart';
import '../game/lineup.dart';
import '../widgets/sprites.dart';
import '../online/match_link.dart';
import '../online/online_verdict.dart';
import 'athlete3d.dart';
import 'figure3d.dart';
import 'kit.dart';
import 'landscape.dart' show allowLandscape, landSideWidth, portraitOnly;
import 'match_audio.dart';
import 'player_look.dart';
import '../widgets/rating_badge.dart';
import 'ratings.dart';
import 'tournament_screen.dart' show trUpper;
import 'sideline3d.dart' show Sideline3d, turf;
import 'venue.dart' show paintOutside, paintStadiumShell;
import 'venue3d.dart';
import 'view3d.dart';
import 'match_pause.dart';
import '../widgets/joy_settings.dart';
import 'tv_score.dart';

part 'football_show.dart';
part 'football_freekick.dart';

/// Kurulan kadrolarla oynanan 2D halısaha maçı (5'e 5, üstten yayın kamerası).
///
/// Sen alttaki takımı yönetirsin (yukarı hücum edersin); rakip bilgisayardır.
/// Oyuncuların gücü seçimlerinden gelir: hız (hücum + form), şut (hücum +
/// kalite), top kapma (savunma), kalecide kurtarış (savunma + kalite).
class MatchTeam {
  const MatchTeam({required this.name, required this.color, required this.items, required this.formation, this.kit, this.arena = false, this.lead});

  /// Bireysel sporlarda maça seçilen sporcu (seçim ekranından); yoksa en güçlüsü.
  final Item? lead;

  MatchTeam withLead(Item it) => MatchTeam(name: name, color: color, items: items, formation: formation, kit: kit, arena: arena, lead: it);

  /// Futbol dışı (arena düellosu) takımı: kurada forma yerine kart görseli.
  final bool arena;

  /// Kişiye özel forma (Pro); yoksa takım renginde düz forma.
  final Kit? kit;
  final String name;
  final Color color;

  /// Yuva sırasıyla oyuncular (boş yuva null): 0 forvet … 4 kaleci.
  final List<Item?> items;
  final Formation formation;
}

/// Maçı açar; bitince skoru (sen, rakip) döndürür. Maç yarıda bırakılırsa null.
/// [tournament] verilirse maç sonunda "Rövanş" yerine "Devam" çıkar.
Future<(int, int)?> showFootballMatch(
  BuildContext context, {
  required MatchTeam me,
  required MatchTeam rival,
  String? tournament,
  MatchLink? link,
  bool twoPlayer = false,
}) {
  final r = distinctRival(me, rival);
  return Navigator.of(context).push<(int, int)?>(
    MaterialPageRoute<(int, int)?>(
      builder: (_) => PausableMatch(link: link, ranked: !twoPlayer, child: FootballMatchScreen(me: me, rival: r, tournament: tournament, link: link, twoPlayer: twoPlayer)),
    ),
  );
}

/// İki takım sahada karışmasın: rakibin rengi seninkine benziyorsa değiştirir.
MatchTeam distinctRival(MatchTeam me, MatchTeam rival) {
  final mine = [me.kit?.primary ?? me.color, if (me.kit != null) me.kit!.secondary];
  if (!mine.any((c) => kitColorsClash(c, rival.kit?.primary ?? rival.color))) return rival;
  return MatchTeam(name: rival.name, color: contrastingKitColor(mine), items: rival.items, formation: rival.formation, arena: rival.arena);
}

/// Oyun zemini: çim (futbol), buz (buz hokeyi), salon (hentbol), havuz (su topu).
enum PitchStyle { grass, ice, court, water }

/// Aynı motoru kullanan dört dalın ayrılan kuralları.
extension PitchRules on PitchStyle {
  /// Futbol ve hentbol 2 yarı, buz hokeyi 3 periyot, su topu 4 çeyrek.
  int get periods => switch (this) { PitchStyle.ice => 3, PitchStyle.water => 4, _ => 2 };

  /// Skorborddaki maç ve uzatma dakikası.
  int get minutes => switch (this) { PitchStyle.grass => 90, PitchStyle.water => 32, _ => 60 };
  int get extraMinutes => switch (this) { PitchStyle.grass => 30, PitchStyle.court => 10, _ => 5 };

  /// Su topunda uzatma yok: berabere biten maç doğrudan penaltıya gider.
  bool get hasExtra => this != PitchStyle.water;

  /// Buz hokeyinde uzatmada ilk gol maçı bitirir.
  bool get goldenGoal => this == PitchStyle.ice;

  /// Yalnız futbolda hakem yarı sonlarına ek süre verir; diğerlerinde saat durur, süre bitince maç biter.
  bool get hasAdded => this == PitchStyle.grass;

  /// Top elle oynanır: penaltıda da atanın elindedir, havadan elle yakalanır.
  bool get byHand => this == PitchStyle.court || this == PitchStyle.water;

  String periodName(int n) => switch (this) { PitchStyle.ice => '$n. PERİYOT', PitchStyle.water => '$n. ÇEYREK', _ => '$n. YARI' };
}

/// Hentbolda kale alanının yarıçapı: içine yalnız kaleci girer.
const double kGoalArea = 9;

/// Su topunda hücum süresi (gerçek zamanda 20 sn).
const double kAttackSeconds = 20 * _pace;

// ---- saha ölçüleri ----
// 5'e 5 oyunda oyuncular birbirine girmesin diye geniş: eskisi 40×60 idi.
const double kW = 52, kH = 78, kGoal = 11, kBar = 2.4;

/// Stadyumun büyütme oranı (tribün 40×60 birimlik sahaya göre çizilir).
const double kStadium = kW / field3dWidth;

/// Çevrimiçi mesajlarda eski ölçü (40×60, 60 sn) kullanılır: eski sürümle
/// eşleşen telefonlar da aynı maçı doğru görür.
const double _net = 40 / kW;

/// Ceza sahası (yarı genişlik, derinlik) ve penaltı noktası (kaleden uzaklık).
/// Orta yuvarlağın yarıçapı.
const double kCircle = 6;
const double kBoxHalf = 15, kBoxDepth = 14, kPenSpot = 9.5;

/// Maçın akış hızı: fizik sabit adımlı kalır, gerçek zamana göre %72 hızda
/// ilerler (daha sakin, okunur bir maç).
const _pace = 0.72;

/// Maç gerçek zamanda 90 sn sürer (oyun saatinde 90 × [_pace]).
const _matchSeconds = 90.0 * _pace;
const _introSeconds = 3.2 * _pace + _walkSeconds;
const _gold = Color(0xFFE6B53A);
const _goldLight = Color(0xFFFFE9A8);
const _numbers = [9, 10, 7, 4, 1];

String shortName(String? n) {
  if (n == null || n.isEmpty) return '—';
  final clean = n.replaceAll(RegExp(r'\(.*?\)'), '').trim();
  final parts = clean.split(RegExp(r'\s+'));
  if (parts.length < 2) return clean;
  const particles = {'van', 'de', 'di', 'da', 'dos', 'del', 'von'};
  final k = parts.length - 2;
  return particles.contains(parts[k].toLowerCase()) ? '${parts[k]} ${parts.last}' : parts.last;
}

String teamCode(String name) {
  final letters = name.replaceAll(RegExp(r'[^A-Za-zÇĞİÖŞÜçğıöşü]'), '').toUpperCase();
  return letters.isEmpty ? 'TAK' : letters.substring(0, min(3, letters.length));
}

/// Stadyum panolarında dönen reklamlar: yalnızca EMU uygulamaları. Yeni uygulama eklemek için bu listeye bir satır yeter.
class MatchAd {
  const MatchAd(this.text, this.bg, this.fg);
  final String text;
  final Color bg, fg;
}

const matchAds = <MatchAd>[
  MatchAd('EmuAstro', Color(0xFF221A5C), Color(0xFFC6B6FB)),
  MatchAd('EmuGider', Color(0xFF0B5E36), Color(0xFF9EEBC8)),
  MatchAd('EmuEzan', Color(0xFF0E2A4A), Color(0xFFFFE9A8)),
  MatchAd('EmuFit', Color(0xFFD7262E), Color(0xFFFFFFFF)),
  MatchAd('EmuPromt', Color(0xFF15110A), Color(0xFFE6B53A)),
  MatchAd('EmuKim', Color(0xFF7B3FD0), Color(0xFFFFFFFF)),
  MatchAd('EmuMakrofiş', Color(0xFFF08A24), Color(0xFF15110A)),
  MatchAd('EmuYuva', Color(0xFF3FA9F5), Color(0xFF0A1A2A)),
  MatchAd('EmuMini', Color(0xFFE85AA0), Color(0xFFFFFFFF)),
];

class _P {
  _P({required this.team, required this.slot, required this.item, required this.home, required this.gk})
    : number = _numbers[slot],
      pix = faceFor(item?.name),
      skin = PlayerLook.of(item?.name).skinColor;
  final int team; // 0 = sen (alt), 1 = rakip (üst)
  final int slot;
  final Item? item;
  final Offset home;
  final bool gk;
  final int number;
  final Color skin;
  final PixelFace pix;
  Offset pos = Offset.zero;
  Offset face = const Offset(0, -1);
  double tackleCd = 0;
  double tackleBuf = 0; // KAP basıldı: kısa süre topa atılma isteği
  double lunge = 0; // topa atılma (kayarak müdahale) süresi
  double stun = 0; // top kaptırınca kısa sersemleme
  double run = 0; // koşu animasyonu fazı
  double moved = 0; // bu karede ne kadar koştu
  double dive = 0; // kaleci atlayışı: -1 sola, 1 sağa (0: ayakta)
  Offset mv = Offset.zero; // insanın yumuşatılmış joystick'i
  Offset? tpos; // çevrimiçi misafir: hosttan gelen hedef konum

  /// Bu maçtaki enerjisi (0..1): depar ve çalım harcar, güçlü oyuncu daha geç yorulur.
  double energy = 1;

  /// Çalım: süre (bu sırada top kapılamaz) ve bekleme.
  double skill = 0, skillCd = 0;
  Offset skillDir = Offset.zero;

  /// Rakibe ne zamandır baskı yapıyor (önce karşılar, sonra topa girer).
  double pressT = 0;

  /// Savunma arkasına koşu: kalan süre ve bir sonrakine kadar bekleme.
  double runT = 0, runCd = 0;

  int _s(String k) => (item?.scores[k] ?? 5).clamp(1, 10);

  late final Rating? rating = Rating.of(item);
  late final (double, double, double, double, double) _attr = () {
    final it = item, r = rating;
    final form = it?.scores['form'] ?? it?.scores['quality'] ?? 5;
    if (it == null || r == null) {
      final q = _s('quality').toDouble();
      return ((_s('attack') + form) / 2, _s('attack') * 0.6 + q * 0.4, (_s('defense') + q) / 2, q, _s('defense') * 0.6 + q * 0.4);
    }
    double v(String k) => Rating.to10(r.value(k));
    final o = Rating.to10(r.overall);
    if (r.labels.first == 'REFLEKS') return (max(1.0, o - 2.5), max(1.0, v('AYAK') - 3.5), v('GÜÇ'), o, v('REFLEKS') * 0.75 + v('GÜÇ') * 0.25);
    if (r.labels.contains('ŞUT')) return (v('HIZ'), v('ŞUT'), v('GÜÇ'), o, 3 + _s('defense') * 0.25);
    // Hentbol, buz hokeyi, su topu: güç, teknik, kondisyon
    return ((v('KONDİSYON') + v('TEKNİK')) / 2, (v('TEKNİK') + v('GÜÇ')) / 2, v('GÜÇ'), o, o);
  }();

  /// Reytingden gelen özellikler (1-10): hız, şut, güç ve genel seviye.
  double get pace10 => _attr.$1;
  double get shot => _attr.$2;
  double get power => _attr.$3;
  double get level => _attr.$4;
  double get keeper => _attr.$5;
  double get speed => ((gk ? 8.9 : 9.6) + 0.6 * pace10) * (energy < 0.15 ? 0.9 : 1);
  double get tackle {
    final d = item?.scores['defense'];
    return d == null ? (level + power) / 2 : d * 0.65 + power * 0.35;
  }

  double get dribble => level * 0.5 + pace10 * 0.25 + _s('attack') * 0.25;

  String get label => shortName(item?.name);
}

class Goal {
  const Goal(this.team, this.minute, this.name, [this.added = 0]);
  final int team, minute;

  /// Ek sürenin kaçıncı dakikası (0: normal süre).
  final int added;
  final String name;

  /// "37'" ya da "90+2'".
  String get when => added > 0 ? "$minute+$added'" : "$minute'";
}

/// Çevrimiçi maçta misafirin (üst takım) o anki girdisi, host koordinatlarında.
class FootballInput {
  const FootballInput({this.joy = Offset.zero, this.pass = false, this.tackle = false, this.shot, this.sprint = false});
  final Offset joy;
  final bool pass, tackle, sprint;
  final double? shot;
}

/// Botların oyun tarzı: her maçta her takıma rastgele biri düşer, böylece
/// botlar hep aynı oynamaz. Maçın sonlarında geride olan takım öne açılır.
class BotStyle {
  const BotStyle(this.name, {this.shoot = 1, this.passRate = 0.6, this.passPressure = 2.6, this.press = 1, this.push = 1, this.deep = 1, this.wide = 0, this.pressers = 1});
  final String name;
  final double shoot; // şut mesafesi çarpanı
  final double passRate; // baskı yokken pas verme olasılığı
  final double passPressure; // rakip bu kadar yakınsa pas düşünür
  final double press; // topa basma hızı
  final double push; // hücumda öne çıkma
  final double deep; // savunmada geri çekilme
  final double wide; // kanatlara açılma
  final int pressers; // topa aynı anda basan oyuncu

  static const all = [
    BotStyle('Dengeli'),
    BotStyle('Hücumcu', shoot: 1.25, passRate: 0.4, press: 1.08, push: 1.35, deep: 0.6),
    BotStyle('Pas oyunu', shoot: 0.8, passRate: 0.85, passPressure: 3.4, push: 1.1),
    BotStyle('Kontra', shoot: 1.2, passRate: 0.5, press: 0.85, push: 1.25, deep: 2.2),
    BotStyle('Kanat', shoot: 0.95, passRate: 0.6, push: 1.15, wide: 0.5),
    BotStyle('Ağır pres', shoot: 1.05, passRate: 0.55, press: 1.12, push: 1.2, deep: 0.4, pressers: 2),
    BotStyle('Bireysel', shoot: 1.1, passRate: 0.25, passPressure: 1.8, push: 1.2),
  ];
}

double _r3(double v) => (v * 1000).roundToDouble() / 1000;

class _Sim {
  _Sim(this.me, this.rival, {this.pitch = PitchStyle.grass, Random? rng}) : rng = rng ?? Random() {
    for (var t = 0; t < 2; t++) {
      final team = t == 0 ? me : rival;
      for (var s = 0; s < 5; s++) {
        final (fx, fy) = team.formation.positions[s];
        var x = 5 + fx * (kW - 10);
        var y = kH / 2 + 3 + fy * (kH / 2 - 6);
        if (s == 4) y = kH - 2.5;
        if (t == 1) {
          x = kW - x;
          y = kH - y;
        }
        players.add(_P(team: t, slot: s, item: team.items[s], home: Offset(x, y), gk: s == 4));
      }
    }
    kickoff(1);
    cam = const Offset(kW / 2, kH / 2 + 4);
  }

  final MatchTeam me, rival;
  final PitchStyle pitch;
  final players = <_P>[];
  final Random rng;

  /// Takımların bu maçtaki bot tarzı (senin takım arkadaşların da buna göre oynar).
  late final List<BotStyle> styles = [
    BotStyle.all[rng.nextInt(BotStyle.all.length)],
    BotStyle.all[rng.nextInt(BotStyle.all.length)],
  ];

  /// Son bölümde geride olan takım daha çok öne çıkar.
  double _urgency(int team) {
    final behind = team == 0 ? score1 - score0 : score0 - score1;
    if (behind <= 0 || time < endTime * 0.6) return 1;
    return 1.3;
  }
  Offset ball = const Offset(kW / 2, kH / 2);
  Offset ballV = Offset.zero;
  double ballZ = 0, ballVz = 0, ballSpin = 0;
  final trail = <Offset>[];
  _P? owner;
  _P? lastKicker;

  /// Havadaki şut: sürtünme az, kaleci şutun gücüne ve atanın şut değerine göre kurtarır.
  bool shotLive = false;
  bool _counted = false; // bu şut isabetli sayıldı mı
  final _tried = <_P>{}; // bu şuta uzanıp yetişemeyenler
  double shotDist = 0;

  /// Duran top (taç / korner / aut atışı) ve kullanan oyuncu.
  String? setPiece;
  _P? setTaker;
  double setT = 0;

  /// Pasın gönderildiği oyuncu: topa koşar, senin takımındaysa kontrol ona geçer.
  _P? passTo;
  double passT = 0;
  double noPickup = 0;
  int score0 = 0, score1 = 0;
  double time = 0;
  double intro = _introSeconds;
  double pause = 0;
  String? banner, bannerSub;
  double bannerT = 0, bannerMax = 1;
  bool bigBanner = false;
  Offset cam = Offset.zero;

  /// Gerçek zaman (duraklamalarda da akar): panolar, animasyonlar.
  double clock = 0;

  /// Yalnız görüntü: akan zaman (tribün, hava), çimdeki izler (yer, yön, an),
  /// hava durumu; [ghost] ağır çekim tekrarda oynatılan kopyadır.
  double fx = 0;
  final marks = <(Offset, Offset, double)>[];
  MatchWeather weather = MatchWeather.clear;
  bool ghost = false;

  /// Gol sevincinden sonra başlama vuruşunu yapacak takım (-1: sevinç yok).
  int _after = -1;
  bool _walked = false;

  /// Pas sayıları (denenen, bulan) ve havadaki pasın takımı.
  final passes = [0, 0], passOk = [0, 0];
  int _passBy = -1;
  double stamina = 1;
  bool sprinting = false;

  // istatistik
  final poss = [0.0, 0.0];
  final shots = [0, 0];
  final onTarget = [0, 0];
  final saves = [0, 0];
  final fouls = [0, 0];
  final goals = <Goal>[];
  final events = <String>[]; // ekrana titreşim ipuçları

  /// Uzatma (15+15, toplam 30 saniye) ve penaltı atışları.
  static const extraSeconds = 30.0 * _pace;
  bool extra = false, pens = false, pensDone = false, extraHalf = false;
  /// Oynanan yarı/periyot/çeyrek (başlama vuruşu her seferinde diğer takıma geçer).
  int period = 1;

  /// Altın gol atıldı: sevinç bitince maç biter.
  bool golden = false;

  /// Su topu: hücum süresi ve kime işlediği (-1: işlemiyor).
  double attackLeft = kAttackSeconds;
  int _attackBy = -1;
  final penGoals = [0, 0];
  final penKicks = <List<bool>>[[], []];
  double penT = 0;

  /// Ek süre: hakemin gösterdiği dakika (0: verilmedi), oynanan ek süre (saniye)
  /// ve bu yarıda gol, faul ve duran toplarla kaybolan dakika.
  int addedMinutes = 0;
  double addedT = 0, _lost = 0;

  /// Saatte bir dakika; atak bitmezse gösterilen süreden sonra en çok bu kadar dakika daha beklenir.
  static const _minuteSeconds = _matchSeconds / 90, _attackGrace = 12;

  /// Ek sürenin kaçıncı dakikası (0: normal süre).
  int get addedMinute => addedMinutes == 0 ? 0 : (addedT / _minuteSeconds).floor() + 1;
  String get minuteText => addedMinutes == 0 ? "$minute'" : "$minute+$addedMinute'";

  /// Oynanan yarının bittiği an.
  double get _halfEnd => extra
      ? (extraHalf || pitch.goldenGoal ? endTime : _matchSeconds + extraSeconds / 2)
      : _matchSeconds * period / pitch.periods;

  /// Hakemin düdüğü beklettiği atak: top hücum eden takımda rakip yarıda, havadaki
  /// şut, atılacak korner/serbest vuruş ya da kale önünde sahipsiz top.
  bool get _attackOn {
    if (shotLive) return true;
    final o = owner;
    if (o != null && o.gk) return false;
    final team = o?.team ?? lastKicker?.team;
    if (o == null && min((ball - goalOf(0)).distance, (ball - goalOf(1)).distance) < 15) return true;
    return team != null && (ball.dy - attackGoal(team).dy).abs() < kH * 0.46;
  }

  /// Yarı sonunda ek süreyi işletir; oyun sürüyorsa true. Saat bitişin hemen
  /// önünde tutulur, böylece eski sürümdeki misafir de maçı bitmiş saymaz.
  bool _playAdded(double dt) {
    if (!pitch.hasAdded || (addedMinutes == 0 && time < _halfEnd)) return false;
    if (addedMinutes == 0) {
      addedMinutes = (1 + _lost).round().clamp(1, 6);
      _flash('EK SÜRE', "+$addedMinutes'");
    } else {
      addedT += dt;
    }
    final left = addedMinutes * _minuteSeconds - addedT;
    if (left > 0 || shotLive || (_attackOn && left > -_attackGrace * _minuteSeconds)) {
      time = _halfEnd - 0.01;
      return true;
    }
    time = _halfEnd;
    addedMinutes = 0;
    addedT = _lost = 0;
    return false;
  }

  double get endTime => _matchSeconds + (extra ? extraSeconds : 0);
  bool get over => (time >= endTime && (!pens || pensDone)) || (golden && pause <= 0);
  int get minute => addedMinutes > 0 ? _minuteAt(time).round() : _minuteAt(time).floor();
  double _minuteAt(double time) => time <= _matchSeconds
      ? (time / _matchSeconds * pitch.minutes).clamp(0, pitch.minutes).toDouble()
      : (pitch.minutes + (time - _matchSeconds) / extraSeconds * pitch.extraMinutes).clamp(pitch.minutes, pitch.minutes + pitch.extraMinutes).toDouble();

  /// Maç sonucu. Penaltıyla biten maçta kazanan, sonucu kullanan ekranlar
  /// (turnuva, kart) kazananı görsün diye bir fazla sayılır.
  (int, int) get result => switch (penWinner) {
    0 => (score0 + 1, score1),
    1 => (score0, score1 + 1),
    _ => (score0, score1),
  };

  /// Penaltı kazananı (yoksa null).
  int? get penWinner => pensDone ? (penGoals[0] > penGoals[1] ? 0 : 1) : null;

  void _bigBanner(String t, String? sub, double secs) {
    banner = t;
    bannerSub = sub;
    bannerT = bannerMax = secs;
    bigBanner = true;
    pause = secs;
  }

  /// Penaltılar: takımlar sırayla atar; 5'er atıştan sonra eşitse tek tek devam.
  /// Atışları insan oyuncular kendisi yapar: atan taraf joystick'le köşe seçip
  /// ŞUT/PAS'a basar; kaleci taraf joystick'le atlayacağı yönü seçer. Süre
  /// dolarsa o anki seçim geçerli olur. Botlar rastgele seçer.
  bool penAiming = false;
  /// Penaltı kamerası (0 = tüm saha, 1 = kaleye yakın plan); ressam yumuşatır.
  double penCam = 0;

  /// 3 boyutlu görünümün kamerası.
  final rig = CamRig();

  /// Penaltı kamerasının yakınlığı (Normal = 1, 2x, 3x); her maçta Normal başlar,
  /// oyuncu üstteki tuşla değiştirir.
  double penZoom = 1;

  /// Penaltı golünde ağın parlaması (1 → 0).
  double penNet = 0;
  double penAimT = 0;
  int penTeam = 0;
  int penShot = 0; // -1 sol, 0 orta, 1 sağ (saha yönü)
  int penDive = 0;
  double _penBotAt = 0;
  _P? _penKicker;

  /// Nişan ve kalecinin atlayacağı yer: -1 sol direk, 1 sağ direk (kale genişliği birimi).
  double penAimX = 0, penDiveX = 0;
  bool _penTouched = false;

  /// Atış uçuşu: top kaleye gider, kaleci atlar; ardından sonuç gösterilir.
  bool penFlying = false;
  double _penFlyT = 0;
  Offset _penFrom = Offset.zero, _penTo = Offset.zero, _penEnd = Offset.zero;
  double _penKeeperFrom = 0, _penKeeperTo = 0;
  bool _penScored = false, _penSaved = false;
  static const _penFly = 0.6, _penAfter = 0.45;
  static const penAimSeconds = 3.5;

  /// Bu takımı şu an bir insan mı oynuyor?
  bool penHuman(int team) => team == 0 || human1;

  static int _dir(double x) => x < -0.35 ? -1 : (x > 0.35 ? 1 : 0);

  /// İnsan kaleci atladı mı (KAP/ATLA tuşu). Atlamazsa ortada kalır.
  bool penJumped = false;

  /// Maçtan kalan top sahibi penaltıda unutulmasın: yoksa top beyaz noktada
  /// değil, son taşıyan oyuncunun (çoğu kez kalecinin) elinde görünür.
  void _freeBall() {
    owner = passTo = setTaker = null;
    setPiece = null;
    shotLive = false;
    ballV = Offset.zero;
    ballZ = ballVz = 0;
    trail.clear();
  }

  /// Top bu oyuncunun elinde/ayağında mı. Elle oynanan dallarda penaltıyı atan
  /// da topu atana kadar elinde tutar.
  bool holds(_P p) => owner == p || (penAiming && pitch.byHand && p == _penKicker);

  void _penaltyStep(double dt, Offset joy0, bool commit0, FootballInput? remote, {bool dive0 = false}) {
    if (penFlying) {
      _penFlightStep(dt);
      return;
    }
    if (!penAiming) {
      penT -= dt;
      if (penT > 0) return;
      if (pensDone) return;
      // Yeni atış: top beyaz noktada, kaleci çizgide.
      _freeBall();
      final n0 = penKicks[0].length, n1 = penKicks[1].length;
      penTeam = n0 <= n1 ? 0 : 1;
      final shooters = players.where((p) => p.team == penTeam && !p.gk).toList()
        ..sort((a, b) => b.shot.compareTo(a.shot));
      final k = _penKicker = shooters[penKicks[penTeam].length % shooters.length];
      final keeper = players.firstWhere((p) => p.team != penTeam && p.gk);
      final g = attackGoal(penTeam);
      final towards = g.dy < kH / 2 ? 1.0 : -1.0;
      final spot = Offset(kW / 2, g.dy + towards * kPenSpot);
      // Diğerleri ceza sahasının hemen dışında yan yana bekler (sahnede görünsün).
      final waiting = players.where((p) => p != k && p != keeper).toList()..sort((a, b) => a.team != b.team ? a.team - b.team : a.slot - b.slot);
      for (var i = 0; i < waiting.length; i++) {
        final p = waiting[i];
        // Gerçek maçtaki gibi ceza sahasının gerisinde, kaleye dönük yan yana beklerler.
        final x0 = kW / 2 + (i - (waiting.length - 1) / 2) * 3.0;
        p.pos = Offset(x0, g.dy + towards * 16.5);
        p.face = Offset(0, -towards);
        p.dive = 0; // önceki atışta atlayan kaleci yerde yatık kalmasın
      }
      k.pos = spot + Offset(0, towards * 1.6);
      keeper.pos = Offset(kW / 2, g.dy + towards * 0.6);
      ball = spot;
      ballZ = 0;
      keeper.dive = 0;
      penShot = 0;
      penDive = 0;
      penAimX = 0;
      penDiveX = 0;
      _penTouched = false;
      penJumped = false;
      penAimT = penAimSeconds;
      _penBotAt = 0.9 + rng.nextDouble() * 1.4;
      penAiming = true;
      final shooterHuman = penHuman(penTeam);
      final keeperHuman = penHuman(1 - penTeam);
      banner = shooterHuman && penTeam == 0
          ? 'PENALTI SENDE'
          : (keeperHuman && penTeam == 1 ? 'KALECİ SENSİN' : 'PENALTI');
      bannerSub = shooterHuman && penTeam == 0
          ? 'Joystick ile nişanı kaydır, ŞUT\'a bas'
          : (keeperHuman && penTeam == 1 ? 'Joystick ile yön seç, ATLA ile sıçra' : k.label);
      bannerT = bannerMax = penAimSeconds;
      bigBanner = false;
      return;
    }

    penAimT -= dt;
    // İnsan seçimleri: takım 0 bu cihazın oyuncusu, takım 1 ikinci oyuncu/misafir.
    bool fired(int team) {
      if (team == 0) return commit0;
      return human1 && remote != null && (remote.pass || remote.shot != null);
    }

    final st = penTeam, kt = 1 - penTeam;
    Offset? joyOf(int team) => team == 0 ? joy0 : (human1 && remote != null ? remote.joy : null);
    // Nişangâh joystick'le kale ağzında gezer; bırakınca yerinde kalır.
    final sj = joyOf(st);
    if (sj != null && sj.distance > 0.15) {
      _penTouched = true;
      penAimX += ((sj.dx * 1.1).clamp(-1.15, 1.15) - penAimX) * min(1.0, dt * 10);
    }
    // İnsan kaleci: joystick yönü seçer, ATLA (KAP) basınca o yöne sıçrar.
    // Atladıktan sonra yön kilitlenir; hiç atlamazsa ortada kalır.
    final kJump = kt == 0 ? dive0 : (human1 && remote != null && remote.tackle);
    final kj = joyOf(kt);
    if (penHuman(kt) && kJump && !penJumped) {
      penJumped = true;
      // Sıçrarken o anki joystick yönü kesinleşir.
      if (kj != null && kj.distance > 0.15) penDiveX = kj.dx.clamp(-1.0, 1.0);
    }
    if (kj != null && kj.distance > 0.15 && !penJumped) {
      penDiveX += ((kj.dx * 1.0).clamp(-1.0, 1.0) - penDiveX) * min(1.0, dt * 10);
    }
    penShot = _dir(penAimX);
    penDive = _dir(penDiveX);
    // Kaleci çizgide hafifçe tartılır (seçtiği tarafa kayar).
    final keeper0 = players.firstWhere((p) => p.team == kt && p.gk);
    final g0 = attackGoal(st);
    keeper0.pos = Offset(kW / 2 + penDiveX * kGoal * 0.08, keeper0.pos.dy);
    keeper0.face = Offset(0, g0.dy < kH / 2 ? 1 : -1);
    final elapsed = penAimSeconds - penAimT;
    var shoot = penAimT <= 0;
    if (penHuman(st)) {
      if (fired(st)) shoot = true;
    } else if (elapsed >= _penBotAt) {
      shoot = true;
    }
    if (penHuman(st)) {
      bannerSub = st == 0 ? 'Nişanı kaydır  •  ŞUT\'a bas' : 'Rakip nişan alıyor…';
    } else if (penHuman(kt) && kt == 0) {
      bannerSub = penJumped ? 'Atladın!' : 'Yön seç  •  ATLA ile sıçra';
    }
    if (!shoot) return;

    // Atış: bot nişan alır / bot kaleci tahmin eder.
    final k = _penKicker!;
    final keeper = keeper0;
    // Bot ya da süresi dolup hiç nişan almamış oyuncu: rastgele bir yere vurur.
    if (!penHuman(st) || (!_penTouched && penAimT <= 0)) penAimX = (rng.nextDouble() * 2 - 1) * 0.92;
    if (!penHuman(kt)) {
      penDiveX = (rng.nextInt(3) - 1) * 0.7;
    } else if (!penJumped) {
      penDiveX = 0; // atlamayan kaleci ortada kalır
    }
    // Şutun isabeti: zayıf şutçu nişandan biraz sapar.
    final aim = penAimX + (rng.nextDouble() * 2 - 1) * (0.16 - 0.012 * k.shot).clamp(0.02, 0.14);
    final dive = penDiveX.abs() < 0.3 ? 0.0 : penDiveX.sign * 0.7;
    penShot = _dir(aim);
    penDive = _dir(dive);
    final wide = aim.abs() > 1.0;
    final reach = (0.36 + 0.03 * (keeper.keeper - 5)).clamp(0.24, 0.5);
    _penSaved = !wide && (aim - dive).abs() < reach;
    _penScored = !wide && !_penSaved;
    final g = attackGoal(st);
    final towards = g.dy < kH / 2 ? 1.0 : -1.0; // kaleden sahaya doğru
    _penFrom = ball;
    _penTo = Offset(kW / 2 + (_penScored ? aim.clamp(-0.72, 0.72) : aim) * kGoal * 0.5, g.dy + towards * 0.2);
    _penEnd = _penScored
        ? Offset(_penTo.dx.clamp(kW / 2 - kGoal * 0.22, kW / 2 + kGoal * 0.22), g.dy - towards * 1.3) // ağların derinine
        : _penSaved
        ? Offset(_penTo.dx + (aim >= dive ? 1 : -1) * 4.5, g.dy + towards * 5) // kaleciden seker
        : Offset(_penTo.dx + aim.sign * 2.5, g.dy - towards * 2.5); // direğin dışından aut
    _penKeeperFrom = keeper.pos.dx;
    _penKeeperTo = kW / 2 + dive * kGoal * 0.5;
    _penFlyT = 0;
    penAiming = false;
    penFlying = true;
    k.pos = _penFrom + Offset(0, towards * 0.7);
    events.add('kick');
    banner = null;
  }

  /// Uçuş: top kaleye gider, kaleci atlar; sonra top ağlara/dışarı/kaleciden seker.
  void _penFlightStep(double dt) {
    _penFlyT += dt;
    final st = penTeam, kt = 1 - penTeam;
    final keeper = players.firstWhere((p) => p.team == kt && p.gk);
    final t = (_penFlyT / _penFly).clamp(0.0, 1.0);
    // Kaleci top ayaktan çıkınca kısa bir gecikmeyle atlar.
    final kd = Curves.easeOut.transform(((_penFlyT - 0.08) / (_penFly * 0.8)).clamp(0.0, 1.0));
    keeper.pos = Offset(_penKeeperFrom + (_penKeeperTo - _penKeeperFrom) * kd, keeper.pos.dy);
    keeper.dive = (_penKeeperTo - kW / 2).abs() < 0.2 ? 0 : (_penKeeperTo - kW / 2).sign * kd;
    trail.add(ball);
    if (trail.length > 8) trail.removeAt(0);
    if (_penFlyT <= _penFly) {
      ball = Offset.lerp(_penFrom, _penTo, Curves.easeIn.transform(t * 0.35 + t * 0.65))!;
      ballZ = sin(t * pi) * 0.9 + t * 0.6;
      ballSpin += dt * 20;
      return;
    }
    final t2 = ((_penFlyT - _penFly) / _penAfter).clamp(0.0, 1.0);
    ball = Offset.lerp(_penTo, _penEnd, Curves.easeOut.transform(t2))!;
    ballZ = _penSaved ? (1 - t2) * 0.8 : (_penScored ? 0.6 * (1 - t2) : 1.0 * (1 - t2));
    ballSpin += dt * 12;
    if (t2 < 1) return;
    _penFinish(st);
  }

  void _penFinish(int st) {
    penFlying = false;
    trail.clear();
    ballZ = 0;
    final k = _penKicker!;
    final scored = _penScored;
    penKicks[st].add(scored);
    if (scored) penGoals[st]++;
    if (scored) penNet = 1;
    events.add(scored ? (st == 0 ? 'goal' : 'conceded') : 'save');
    final a0 = penKicks[0].length, a1 = penKicks[1].length;
    var done = false;
    if (a0 <= 5 && a1 <= 5) {
      final left0 = 5 - a0, left1 = 5 - a1;
      if (penGoals[0] + left0 < penGoals[1] || penGoals[1] + left1 < penGoals[0]) done = true;
      if (a0 == 5 && a1 == 5 && penGoals[0] != penGoals[1]) done = true;
    } else if (a0 == a1 && penGoals[0] != penGoals[1]) {
      done = true;
    }
    banner = scored ? 'PENALTI GOL!' : (_penSaved ? 'KURTARDI!' : 'KAÇTI!');
    bannerSub = '${k.label}  •  ${Lf('Penaltılar {0} - {1}', {'0': penGoals[0], '1': penGoals[1]})}';
    bannerT = bannerMax = 1.6;
    bigBanner = false;
    penT = 1.8;
    if (done) {
      pensDone = true;
      events.add('whistle_end');
    }
  }

  double aiThink = 0;

  /// Senin kontrolündeki kalecinin topu tuttuğu süre (çok uzarsa kendiliğinden pas).
  double gkHold = 0;

  double _ballSide = 1, _ballOff = 0;

  /// Elden çıkan top gerçek yoluna yumuşak girer (yalnız çizim).
  V3 ballLag = (0, 0, 0);

  /// Topun çizileceği yer. Top süren oyuncu ekranda yukarı (arkasını dönüp)
  /// bakıyorsa top gövdesinin üstüne binmesin diye ayağının yanına kayar.
  /// Yalnız görüntüdür, oyunu etkilemez.
  Offset ballView(bool land) {
    final up = land ? const Offset(-1, 0) : const Offset(0, -1), right = land ? const Offset(0, -1) : const Offset(1, 0);
    final o = owner;
    var want = 0.0;
    if (o != null) {
      final d = ball - o.pos;
      final away = d.dx * up.dx + d.dy * up.dy, lat = d.dx * right.dx + d.dy * right.dy;
      if (lat.abs() > 0.35) _ballSide = lat.sign;
      if (away > 0) want = _ballSide * max(0.0, 1.35 - lat * _ballSide) * min(1.0, away / 0.5);
    }
    _ballOff += (want - _ballOff) * CamRig.ease(0.25);
    return ball + right * _ballOff;
  }

  void kickoff(int conceded) {
    for (final p in players) {
      p.pos = p.home;
      p.tackleCd = p.skill = p.skillCd = p.pressT = p.runT = 0;
      p.runCd = 1 + rng.nextDouble() * 2;
      p.energy = min(1, p.energy + 0.3);
      p.face = Offset(0, p.team == 0 ? -1 : 1);
    }
    ball = const Offset(kW / 2, kH / 2);
    ballV = Offset.zero;
    ballZ = ballVz = 0;
    trail.clear();
    final starter = players.firstWhere((p) => p.team == conceded && p.slot == 0);
    starter.pos = Offset(kW / 2, kH / 2 + (conceded == 0 ? 1.2 : -1.2));
    // Santra yapmayan takım, gerçekteki gibi orta yuvarlağın dışında ve kendi
    // sahasında bekler (oyuncular ve top iç içe görünmez).
    const mid = Offset(kW / 2, kH / 2);
    for (final p in players.where((p) => p.team != conceded && !p.gk)) {
      final own = p.team == 0 ? 1.0 : -1.0;
      var dx = p.pos.dx - mid.dx;
      const need = kCircle + 1.2;
      if ((p.pos - mid).distance >= need) continue;
      // Tam ortadaysa biraz yanda durur: kafası topu kapatmaz.
      if (dx.abs() < 4.5) dx = dx < 0 ? -4.5 : 4.5;
      p.pos = Offset(mid.dx + dx, mid.dy + own * sqrt(need * need - dx * dx));
    }
    owner = starter;
    noPickup = 0;
    aiThink = 0.6;
    picked = null;
    auto0 = auto1 = null;
    _attackBy = -1;
    attackLeft = kAttackSeconds;
  }

  Offset goalOf(int team) => Offset(kW / 2, team == 0 ? kH : 0);
  Offset attackGoal(int team) => goalOf(1 - team);

  /// Oyuncu kendi ceza sahasında mı (22 x 9 m).
  bool inOwnBox(_P p) => (p.pos.dx - kW / 2).abs() <= kBoxHalf && (p.pos.dy - goalOf(p.team).dy).abs() <= kBoxDepth;

  /// Oyuncunun dokunarak seçtiği takım arkadaşı (yalnızca kendi takımı, kaleci hariç).
  _P? picked;

  /// Ölçüm ve testler: iki takımı da bilgisayar oynar.
  bool allBots = false;

  /// Çevrimiçi maçta üst takımı da bir insan (misafir telefon) yönetir.
  bool human1 = false;
  _P? picked1;
  double stamina1 = 1;
  bool sprinting1 = false;

  /// Sahada [p] noktasına en yakın kendi oyuncunu seçer. Rakip ya da kaleciye
  /// dokunmak hiçbir şey yapmaz.
  bool pickAt(Offset p, {double radius = 2.2, int team = 0}) {
    _P? best;
    var bd = radius;
    for (final q in players) {
      if (q.team != team || q.gk) continue;
      final d = (q.pos - p).distance;
      if (d < bd) {
        bd = d;
        best = q;
      }
    }
    if (best == null) {
      // Daha yakında bir rakip varsa yanlışlıkla seçme yapılmaz.
      return false;
    }
    for (final q in players) {
      if (q.team != team && (q.pos - p).distance < bd * 0.6) return false;
    }
    _choose(best, team);
    return true;
  }

  /// Oyuncunun kendi seçtiği adam: otomatik seçim onu bir süre değiştirmez.
  /// (Top rakipteyken [picked] hemen bırakılır; kontrolü [auto0] sürdürür.)
  void _choose(_P p, int team) {
    if (team == 0) {
      picked = auto0 = p;
      autoT0 = -_holdPick;
    } else {
      picked1 = auto1 = p;
      autoT1 = -_holdPick;
    }
  }

  static const _holdPick = 2.0;

  /// Top sende değilken DEĞİŞTİR kullanılabilir (kendi pasın yoldayken değil).
  bool canSwitch([int team = 0]) => !pens && !over && (owner != null ? owner!.team != team : passTo?.team != team);

  /// Art arda DEĞİŞTİR basışlarında gezilen oyuncular ve son basışın anı.
  final _seen = [<_P>{}, <_P>{}];
  final _seenAt = [-9.0, -9.0];

  /// DEĞİŞTİR: topa en yakın öbür oyuncuya geçer; art arda basınca sıradakine.
  void switchPlayer([int team = 0]) {
    if (!canSwitch(team)) return;
    final cur = controlled(team), seen = _seen[team];
    if (clock - _seenAt[team] > 1.5) seen.clear();
    _seenAt[team] = clock;
    seen.add(cur);
    final mine = [for (final p in players) if (p.team == team && !p.gk && p != cur) p];
    if (mine.isEmpty) return;
    var free = [for (final p in mine) if (!seen.contains(p)) p];
    if (free.isEmpty) {
      seen
        ..clear()
        ..add(cur);
      free = mine;
    }
    _choose(free.reduce((a, b) => (a.pos - ball).distance < (b.pos - ball).distance ? a : b), team);
  }

  _P controlled([int team = 0]) {
    _P keep(_P p) {
      // Kesin seçimler (top sende, pas alıcısı, dokunarak seçilen) otomatik
      // seçimi de günceller: top elden çıkınca kontrol aynı oyuncuda kalır.
      if (!p.gk) {
        if (team == 0) {
          auto0 = p;
        } else {
          auto1 = p;
        }
      }
      return p;
    }

    if (setPiece != null && setTaker != null && setTaker!.team == team && !setTaker!.gk) return keep(setTaker!);
    // Top kendi kalecindeyse (geri pas, kurtarış) kontrol ona geçer: oradan pas atılır.
    if (owner != null && owner!.team == team) return keep(owner!);
    final pk = team == 0 ? picked : picked1;
    if (pk != null) return keep(pk);
    if (owner == null && passTo != null && passTo!.team == team) return keep(passTo!);
    // Otomatik seçim yapışkan: her karede "topa en yakın" yeniden seçilirse
    // joystickle koşarken kontrol oyuncudan oyuncuya atlar. Yalnızca başka bir
    // oyuncu belirgin şekilde daha yakınsa ve son geçişten beri biraz zaman
    // geçtiyse kontrol ona geçer.
    final mine = players.where((p) => p.team == team && !p.gk);
    final near = mine.reduce((a, b) => (a.pos - ball).distance < (b.pos - ball).distance ? a : b);
    var cur = team == 0 ? auto0 : auto1;
    final t = team == 0 ? autoT0 : autoT1;
    if (cur == null || cur.team != team || cur.gk) {
      cur = near;
    } else if (near != cur) {
      final dc = (cur.pos - ball).distance, dn = (near.pos - ball).distance;
      if (t > 0.7 && (dn < dc - 5 || (dc > 14 && dn < dc - 2))) {
        cur = near;
        if (team == 0) {
          autoT0 = 0;
        } else {
          autoT1 = 0;
        }
      }
    }
    if (team == 0) {
      auto0 = cur;
    } else {
      auto1 = cur;
    }
    return cur;
  }

  /// Otomatik kontrol edilen oyuncu ve son geçişten beri geçen süre.
  _P? auto0, auto1;
  double autoT0 = 0, autoT1 = 0;

  void kick(_P p, Offset target, double power, {double spread = 0, double lift = 0}) {
    var dir = target - p.pos;
    if (dir.distance < 0.01) dir = p.face;
    dir = dir / dir.distance;
    final a = atan2(dir.dy, dir.dx) + (rng.nextDouble() * 2 - 1) * spread;
    ballV = Offset(cos(a), sin(a)) * power;
    ballVz = lift;
    ball = p.pos + Offset(cos(a), sin(a)) * 1.2;
    lastKicker = p;
    _tried.clear();
    shotLive = false;
    curl = Offset.zero;
    fkCorner = 0;
    owner = null;
    noPickup = 0.25;
    setPiece = null;
    setTaker = null;
    events.add('kick');
    _passBy = -1;
  }

  void pass(_P p, {Offset? hint}) {
    if (p.team == 0) {
      picked = null; // pas sonrası kontrol alıcıya geçer
    } else {
      picked1 = null;
    }
    // Kaleci de pas seçeneği: joystick geriye (kaleye) bakıyorsa geri pas ona gider.
    final mates = players.where((q) => q.team == p.team && q != p).toList();
    if (mates.isEmpty) return;
    passes[p.team]++;
    final toGoal = attackGoal(p.team) - p.pos;
    final fwd = hint != null && hint.distance > 0.2 ? hint / hint.distance : toGoal / toGoal.distance;
    _P best = mates.first;
    var bestV = -1e9;
    for (final q in mates) {
      final d = q.pos - p.pos;
      final dist = d.distance;
      final align = (d.dx * fwd.dx + d.dy * fwd.dy) / max(dist, 0.1);
      var open = 0.0;
      for (final o in players.where((o) => o.team != p.team)) {
        final t = (((o.pos - p.pos).dx * d.dx + (o.pos - p.pos).dy * d.dy) / max(dist * dist, .01)).clamp(0.0, 1.0);
        open += max(0, 3.4 - (o.pos - (p.pos + d * t)).distance);
        // Kaleci rakibin yanındaki arkadaşına oynamaz.
        if (p.gk) open += max(0, 7 - (o.pos - q.pos).distance) * 0.5;
      }
      final steer = hint != null && hint.distance > 0.2 ? 5.0 : 4.2;
      final v = align * steer - open * (p.gk ? 2.4 : 1.7) - (dist > 28 ? (dist - 28) * .3 : 0) - (dist < 5 ? 2 : 0);
      if (v > bestV) {
        bestV = v;
        best = q;
      }
    }
    // Kanattan ceza sahasındaki arkadaşa: orta (kafa vuruşu yüksekliğinde iner).
    final g = attackGoal(p.team);
    final wide = (p.pos.dx - kW / 2).abs() > kGoal && (p.pos.dy - g.dy).abs() < 24;
    if (pitch == PitchStyle.grass && wide && !best.gk && (best.pos - g).distance < 16 && (best.pos - p.pos).distance > 12) {
      cross(p, best.pos + best.face * 1.2, to: best);
      _passBy = p.team;
      return;
    }
    final dist = (best.pos - p.pos).distance;
    final lofted = dist > 22 && pitch != PitchStyle.ice;
    // Koşan arkadaşın önüne: ara pası.
    final lead = best.moved > 0 ? best.face * min(6.0, dist * 0.2) : best.face * dist * 0.05;
    passTo = best;
    passT = 2;
    kick(
      p,
      best.pos + lead,
      (lofted ? 21 : 21.5) + p.level * 0.5 + dist * 0.22,
      spread: max(0.01, 0.085 - p.level * 0.007),
      lift: lofted ? 6 + dist * 0.12 : 0,
    );
    _passBy = p.team;
  }

  /// Orta: top [spot] noktasına kafa vurulacak yükseklikte iner.
  void cross(_P p, Offset spot, {_P? to}) {
    final dist = (spot - p.pos).distance;
    const v = 25.0;
    final t = dist / v * 1.08;
    kick(p, spot, v, spread: max(0.015, 0.09 - p.level * 0.007), lift: 14 * t + 1.7 / t);
    passTo = to;
    passT = t + 0.8;
  }

  void shoot(_P p, {double aimX = 0, double power = 0.6}) {
    final g = attackGoal(p.team);
    final target = Offset(g.dx + aimX * kGoal * 0.42 + (rng.nextDouble() * 2 - 1) * 1.2, g.dy);
    shots[p.team]++;
    _counted = false;
    passTo = null;
    final dist = (g - p.pos).distance;
    kick(
      p,
      target,
      // Gerçek şut gücü: iyi forvet uzaktan da sert ve isabetli vurur.
      21 + power * 14 + p.shot * 1.3,
      // Uzaktan şut daha az isabetli: mesafe arttıkça sapma büyür. Baskı altında da.
      spread: max(0.014, 0.055 + power * 0.08 - p.shot * 0.0075) * (1 + max(0.0, dist - 13) * 0.07) * (_pressure(p) < 2.6 ? 1.35 : 1),
      // Abanılan şut havalanabilir: şutu iyi olan topu aşağıda tutar.
      lift: power > 0.75 ? (power - 0.6) * 14 + rng.nextDouble() * (power - 0.7) * (1 - p.shot / 13) * 60 : 1.5,
    );
    shotLive = true;
    shotDist = dist;
  }

  /// En yakın rakibin uzaklığı.
  double _pressure(_P p) {
    var d = 99.0;
    for (final o in players) {
      if (o.team != p.team && !o.gk) d = min(d, (o.pos - p.pos).distance);
    }
    return d;
  }

  /// Çalım: kısa bir atakla rakibin yanından geçer. Yakındaki rakip, çalım
  /// becerisi yüksekse yerinde kalır. Enerji harcar.
  bool dribbleMove(_P p, Offset joy) {
    if (p.gk || p.skillCd > 0 || p.energy < 0.2 || setPiece != null) return false;
    p.skillCd = 1.6;
    p.energy = max(0, p.energy - 0.18);
    _P? near;
    for (final o in players) {
      if (o.team == p.team || o.gk) continue;
      if (near == null || (o.pos - p.pos).distance < (near.pos - p.pos).distance) near = o;
    }
    var dir = joy.distance > 0.2 ? joy / joy.distance : p.face;
    final d = near == null ? Offset.zero : near.pos - p.pos;
    if (near != null && d.distance < 4.5 && d.distance > 0.01) {
      final n = d / d.distance;
      // Rakibin üstüne gidiyorsa yana kır.
      if (dir.dx * n.dx + dir.dy * n.dy > 0.5) {
        final side = Offset(-n.dy, n.dx);
        final s0 = dir.dx * side.dx + dir.dy * side.dy;
        dir = n * 0.55 + side * (s0.abs() > 0.05 ? s0.sign : (p.pos.dx < kW / 2 ? 1 : -1) * side.dx.sign) * 0.85;
        dir = dir / dir.distance;
      }
      if (rng.nextDouble() < (0.55 + 0.06 * (p.dribble - near.tackle)).clamp(0.2, 0.9)) {
        near.stun = 0.6;
        near.pressT = 0;
      }
    }
    p.skill = 0.32;
    p.skillDir = dir;
    events.add('skill');
    return true;
  }

  /// Top kapma. İnsanın KAP'ı daha geniş menzilli ve daha etkilidir: oyuncu
  /// topa doğru atılır, arkadan gelmek ve iyi savunmacı olmak şansı artırır.
  bool tryTackle(_P d, {bool human = false}) {
    final o = owner;
    // Kaleci ceza sahasında topu elleriyle tutuyorsa alınamaz; sahanın dışına
    // taşırsa her oyuncu gibi top kapılabilir.
    if (o == null || o.team == d.team || d.tackleCd > 0 || d.stun > 0 || o.skill > 0 || setPiece != null || (o.gk && inOwnBox(o))) return false;
    final gap = o.pos - d.pos;
    if (gap.distance > (human ? 2.5 : 2.0)) return false;
    d.tackleCd = human ? 0.45 : 0.7;
    // Beceri kadar güç de belirler: güçlü oyuncu topu gövdesiyle saklar.
    var p = (human ? 0.6 : 0.29) + 0.05 * (d.tackle - o.dribble) + 0.03 * (d.power - o.power);
    // Arkadan mı giriyor (taşıyanın sırtından)?
    final behind = gap.distance > 0.01 && (gap.dx * o.face.dx + gap.dy * o.face.dy) / gap.distance > 0.5;
    if (human) {
      // Önden (taşıyanın baktığı yönden) girmek temiz kapma; arkadan riskli değil ama zor.
      final facing = gap.distance > 0.01 ? -(gap.dx * o.face.dx + gap.dy * o.face.dy) / gap.distance : 0.0;
      p += facing * 0.08;
      if (d.lunge > 0) p += 0.08;
    }
    if (rng.nextDouble() < p.clamp(human ? 0.35 : 0.12, human ? 0.92 : 0.8)) {
      owner = d;
      noPickup = 0;
      aiThink = 0.6;
      o.stun = 0.5; // top kaptıran hemen geri alamaz
      o.tackleCd = 0.6;
      d.lunge = 0;
      // Top kapanın önüne düşer, hemen hücuma döner.
      d.face = gap.distance > 0.01 ? gap / gap.distance : d.face;
      events.add('tackle');
      if (human || o.team == 0 || d.team == 0) {
        // Bilgi yazısı yok: oyun akışı kesilmesin (ses yeterli).
      }
      return true;
    }
    if (behind && rng.nextDouble() < (human ? 0.4 : 0.22)) {
      _foul(d, o);
      return false;
    }
    if (human) {
      d.stun = 0.3; // boşa atıldı: kısa toparlanma
      events.add('miss');
    }
    return false;
  }

  /// Faul: top rakibe geçer, serbest vuruş. Ceza sahasının içindeyse çizgiye alınır.
  void _foul(_P by, _P on) {
    final g = goalOf(by.team);
    final towards = g.dy < kH / 2 ? 1.0 : -1.0;
    var spot = Offset(on.pos.dx.clamp(2.0, kW - 2), on.pos.dy.clamp(4.0, kH - 4));
    if ((spot.dx - kW / 2).abs() < kBoxHalf && (spot.dy - g.dy).abs() < kBoxDepth + 1) spot = Offset(spot.dx, g.dy + towards * (kBoxDepth + 1));
    fouls[by.team]++;
    _lost += 0.4;
    by.stun = 0.5;
    _startSetPiece('free', on.team, spot);
  }

  void _go(_P p, Offset dir, double step) {
    if (p.stun > 0) step *= 0.35;
    p.pos += dir * step;
    // Yön açıyla döner: tam geriye dönüşte de yüzü (ve ayağındaki top) takılmaz.
    final a = atan2(p.face.dy, p.face.dx);
    final d = atan2(dir.dy, dir.dx) - a;
    final to = a + atan2(sin(d), cos(d)) * 0.35;
    p.face = Offset(cos(to), sin(to));
    p.run += step * 1.9;
    p.moved = step;
  }

  void moveTo(_P p, Offset target, double dt, [double factor = 1]) {
    final d = target - p.pos;
    final dist = d.distance;
    if (dist < 0.15) return;
    _go(p, d / dist, min(dist, p.speed * factor * dt));
  }

  void step(
    double dt,
    Offset joy, {
    required bool passTap,
    required double? shotPower,
    required bool sprint,
    bool tackleTap = false,
    FootballInput? remote,
  }) {
    // Top başka bir oyuncuya geçince dokunarak seçim bırakılır.
    if (picked != null && owner != null && owner != picked) picked = null;
    if (picked1 != null && owner != null && owner != picked1) picked1 = null;
    for (final p in players) {
      p.moved = 0;
    }
    // Kamera her zaman yumuşakça topu izler.
    clock += dt;
    cam += (ball + const Offset(0, 4) - cam) * min(1.0, dt * 2.6);
    if (bannerT > 0) bannerT -= dt;
    if (intro > 0) {
      intro -= dt;
      if (intro > _introSeconds - _walkSeconds) {
        _walked = true;
        walkOut(dt);
      } else if (_walked) {
        _walked = false;
        kickoff(1);
        if (pitch == PitchStyle.water) _sprintStart();
      }
      if (intro <= 0) events.add('whistle');
      return;
    }
    if (over) return;
    if (pens) {
      _penaltyStep(dt, joy, passTap || shotPower != null, human1 ? (remote ?? const FootballInput()) : null, dive0: tackleTap);
      return;
    }
    if (pause > 0) {
      pause -= dt;
      if (_after >= 0 && pause > 0) celebrate(dt);
      if (pause <= 0) {
        banner = null;
        bigBanner = false;
        if (golden) {
          events.add('whistle_end');
        } else if (_after >= 0) {
          kickoff(_after);
        }
        _after = -1;
      }
      return;
    }
    time += dt;
    if (_playAdded(dt)) {
      // Ek süre ya da bitmesi beklenen atak oynanıyor.
    } else if (time >= endTime) {
      if (score0 == score1 && !extra && pitch.hasExtra) {
        extra = true;
        time = _matchSeconds;
        events.add('whistle');
        _bigBanner('UZATMALAR', pitch.goldenGoal ? L('İlk gol kazanır') : '${pitch.extraMinutes ~/ 2} + ${pitch.extraMinutes ~/ 2}', 2.2);
        kickoff(1);
        return;
      } else if (score0 == score1) {
        pens = true;
        _freeBall();
        time = endTime;
        penT = 2.2;
        events.add('whistle');
        _bigBanner('PENALTILAR', L('Kazanan penaltılarla belli olacak'), 2.0);
        return;
      }
      events.add('whistle_end');
    } else if (!extra && period < pitch.periods && time >= _matchSeconds * period / pitch.periods) {
      // Ara: yeni yarıda/periyotta başlama vuruşunu diğer takım yapar.
      period++;
      events.add('whistle');
      _bigBanner(pitch.periodName(period), null, 1.5);
      kickoff(period.isEven ? 0 : 1);
      if (pitch == PitchStyle.water) _sprintStart();
    } else if (extra && !extraHalf && !pitch.goldenGoal && time >= _matchSeconds + extraSeconds / 2) {
      extraHalf = true;
      events.add('whistle');
      _bigBanner('UZATMA 2. YARI', null, 1.5);
      kickoff(0);
    }
    noPickup = max(0, noPickup - dt);
    autoT0 += dt;
    autoT1 += dt;
    for (final p in players) {
      p.tackleCd = max(0, p.tackleCd - dt);
      p.stun = max(0, p.stun - dt);
      p.skillCd = max(0, p.skillCd - dt);
      p.energy = min(1, p.energy + 0.1 * dt);
      if (p.skill > 0) {
        p.skill = max(0, p.skill - dt);
        if (p == owner) _go(p, p.skillDir, p.speed * 1.45 * dt);
      }
    }
    if (owner != null) {
      poss[owner!.team] += dt;
      if (_passBy >= 0) {
        if (owner!.team == _passBy) passOk[_passBy]++;
        _passBy = -1;
      }
    }

    if (pitch == PitchStyle.water && _attackClock(dt)) return;

    // ---- senin oyuncun (ve çevrimiçide rakibin oyuncusu) ----
    final c = allBots ? null : controlled();
    if (c != null) _human(0, c, joy, passTap: passTap, shotPower: shotPower, sprint: sprint, tackleTap: tackleTap, dt: dt);
    final c1 = human1 ? controlled(1) : null;
    if (c1 != null) {
      final r = remote ?? const FootballInput();
      _human(1, c1, r.joy, passTap: r.pass, shotPower: r.shot, sprint: r.sprint, tackleTap: r.tackle, dt: dt);
    }

    // Kaleci topu en fazla 4 sn tutar; sonra kendiliğinden oyunu başlatır.
    final hold = owner;
    if (hold != null && hold.gk && (hold == c || hold == c1)) {
      gkHold += dt;
      if (gkHold > 4) pass(hold);
    } else {
      gkHold = 0;
    }

    // ---- diğer oyuncular ----
    final att = owner?.team;
    if (owner != null || passT <= 0) passTo = null;
    passT -= dt;
    for (final p in players) {
      if (p == c || p == c1) continue;
      if (p == passTo && owner == null) {
        // Pası karşıla: topun birazdan geleceği yere koş.
        moveTo(p, ball + ballV * 0.18, dt, 1.0);
        continue;
      }
      if (p.gk) {
        _keeper(p, dt);
        continue;
      }
      if (p == owner && setPiece != null && p == setTaker) {
        setT -= dt;
        if (setT <= 0) _aiSetPiece(p);
        continue;
      }
      // Baraj vuruşa kadar yerinden oynamaz, topa bakar.
      if ((setPiece == 'free' || wallHold > 0) && wall[p] != null) {
        if ((p.pos - wall[p]!).distance > 0.2) moveTo(p, wall[p]!, dt, 0.8);
        final d = ball - p.pos;
        if (d.distance > 0.1) p.face = d / d.distance;
        continue;
      }
      if (p == owner) {
        _carrier(p, dt);
        continue;
      }
      _offBall(p, dt, att, c, c1);
    }

    // Topu biri aldıysa baraj dağılır; yoksa kesen oyuncu olduğu yerde donardı.
    wallHold = owner != null && setPiece == null ? 0 : max(0, wallHold - dt);

    // ---- top ----
    if (owner != null) {
      final o = owner!;
      ball = o.pos + o.face * (1.0 + 0.18 * sin(o.run * 2)); // dripling
      ballV = Offset.zero;
      ballZ = ballVz = 0;
      ballSpin += o.moved * 2;
      trail.clear();
    } else {
      if (!shotLive) curl = Offset.zero;
      ballV += curl * dt;
      ball += ballV * dt;
      ballSpin += ballV.distance * dt;
      ballV *= exp(-(shotLive ? 0.3 : (ballZ > 0.05 ? 0.25 : 1.1)) * dt);
      if (ballV.distance < 12) shotLive = false;
      if (ballV.distance < 0.4) ballV = Offset.zero;
      if (ballZ > 0 || ballVz != 0) {
        ballZ += ballVz * dt;
        ballVz -= 28 * dt;
        if (ballZ <= 0) {
          ballZ = 0;
          ballVz = ballVz.abs() > 3 ? -ballVz * 0.42 : 0;
          ballV *= 0.85;
        }
      }
      trail.add(ball);
      if (trail.length > 8 || ballV.distance < 18) trail.removeAt(0);
      wallBlock();
      _walls();
      if (_goalCheck()) return;
      if ((noPickup <= 0 || shotLive) && owner == null) _pickup();
    }
    _keepOff();
    for (final p in players) {
      p.pos = Offset(p.pos.dx.clamp(1.0, kW - 1), p.pos.dy.clamp(1.0, kH - 1));
    }
    _separate();
    if (pitch == PitchStyle.court) _goalArea();
  }

  /// Hentbol: kale alanına kaleciden başkası giremez.
  void _goalArea() {
    for (final p in players) {
      if (p.gk) continue;
      for (final g in [goalOf(0), goalOf(1)]) {
        final d = p.pos - g;
        if (d.distance < kGoalArea + 0.6) p.pos = g + d / max(d.distance, 0.01) * (kGoalArea + 0.6);
      }
    }
  }

  /// Su topu: her çeyrek yüzme yarışıyla başlar. Top ortada boştur, iki takım
  /// kendi kale çizgisinden topa yüzer.
  void _sprintStart() {
    _freeBall();
    for (final team in [0, 1]) {
      final goal = goalOf(team), own = team == 0 ? -1.0 : 1.0;
      final line = players.where((p) => p.team == team && !p.gk).toList()..sort((a, b) => a.home.dx.compareTo(b.home.dx));
      // Yüzücüler çizgi boyunca eşit aralıkla dizilir; kimse kaleciyle ya da arkadaşıyla üst üste binmez.
      for (final (i, p) in line.indexed) {
        p.pos = Offset(goal.dx * 2 * (i + 0.5) / line.length, goal.dy + own * 6);
      }
      for (final p in players.where((p) => p.team == team && p.gk)) {
        p.pos = Offset(goal.dx, goal.dy + own * 2.5);
      }
    }
  }

  /// Su topu: hücum süresi dolarsa top rakibe geçer. Geçtiyse true döner.
  bool _attackClock(double dt) {
    final o = owner;
    if (o != null && o.team != _attackBy) {
      _attackBy = o.team;
      attackLeft = kAttackSeconds;
    }
    if (_attackBy < 0 || setPiece != null || shotLive) return false;
    attackLeft -= dt;
    if (attackLeft > 0) return false;
    final next = 1 - _attackBy;
    _startSetPiece('free', next, Offset(ball.dx.clamp(2.0, kW - 2), ball.dy.clamp(6.0, kH - 6)));
    _flash('SÜRE DOLDU', next == 0 ? me.name : rival.name);
    return true;
  }

  /// Topsuz oyuncu. Hücumda alan açar (boşa kaçar, savunma arkasına koşar);
  /// savunmada yalnız bir kişi topa çıkar, diğerleri adam ve alan tutar.
  void _offBall(_P p, double dt, int? att, _P? c, _P? c1) {
    final st = styles[p.team];
    final g = goalOf(p.team), up = p.team == 0 ? -1.0 : 1.0;
    p.runCd -= dt;
    p.runT = max(0, p.runT - dt);
    if (att != p.team) {
      // Takımın topa çıkan oyuncusu: yakındaysa insanın oyuncusu, değilse en yakın.
      final mine = p.team == 0 ? c : c1;
      final chaser = _chaserOf(p.team);
      final humanOn = owner != null && mine != null && !mine.gk && (mine.pos - ball).distance < 9;
      final second = !humanOn && st.pressers > 1 && owner != null ? _chaserOf(p.team, skip: chaser) : null;
      if ((chaser == p && !humanOn) || (second == p && (p.pos - ball).distance < 14)) {
        _press(p, dt, (chaser == p ? 0.95 : 0.85) * st.press, chaser == p ? 0 : 2.5);
        return;
      }
      p.pressT = 0;
      // Alan: topun arkasında, yatayda topa biraz kayarak.
      final zone = Offset(p.home.dx * 0.75 + ball.dx * 0.25, p.home.dy - up * 3 * st.deep + (ball.dy - kH / 2) * 0.42);
      var target = zone;
      if (att != null) {
        final man = _markOf(p, c, c1);
        if (man != null) {
          // Adamın kale tarafında durur; topa uzaksa daha gevşek tutar.
          final toGoal = g - man.pos;
          final far = (man.pos - ball).distance;
          final spot = man.pos + toGoal / max(toGoal.distance, 0.1) * (2.6 + (far * 0.12).clamp(0.0, 3.0));
          target = Offset.lerp(zone, spot, far < 26 ? 0.7 : 0.4)!;
        }
      }
      moveTo(p, _spaced(p, target, 7), dt, (target - p.pos).distance > 6 ? 0.88 : 0.7);
      return;
    }
    // Hücum: diziliş öne kayar, kanatlar açılır.
    p.pressT = 0;
    final goal = attackGoal(p.team);
    final shift = 13.0 * st.push * _urgency(p.team);
    final hx = p.home.dx + (p.home.dx - kW / 2) * (0.12 + st.wide * 0.4);
    var target = Offset(hx * 0.85 + ball.dx * 0.15, p.home.dy + up * shift + (ball.dy - kH / 2) * 0.5);
    final front = (p.home.dy - kH / 2).abs() < 10 || p.slot == 0;
    final ballFar = (ball.dy - goal.dy).abs();
    if (setPiece == 'corner') {
      target = p.slot == 3 ? Offset(kW / 2, goal.dy - up * 27) : Offset(kW / 2 + const [0.0, -6.0, 6.0][p.slot % 3], goal.dy - up * (6.0 + p.slot * 1.5));
    } else if (front && p.runT <= 0 && p.runCd <= 0 && owner != null && !owner!.gk && ballFar < 48) {
      // Savunma arkasına koşu
      p.runT = 1.3;
      p.runCd = 2.2 + rng.nextDouble() * 2.5;
    }
    if (p.runT > 0) {
      target = Offset(p.pos.dx + (kW / 2 - p.pos.dx) * 0.25, goal.dy - up * 7);
    } else if (front && ballFar < 22 && (ball.dx - kW / 2).abs() > kGoal) {
      // Top kanatta: ortaya gelecek topa ceza sahasına gir.
      target = Offset(kW / 2 + (ball.dx < kW / 2 ? 3.0 : -3.0) + (p.slot - 1) * 3, goal.dy - up * 9);
    }
    // Kendisini tutan rakipten bir iki adım uzaklaş (pas açısı).
    for (final o in players) {
      if (o.team == p.team || o.gk) continue;
      final d = target - o.pos;
      if (d.distance < 4 && d.distance > 0.01) target += d / d.distance * (4 - d.distance);
    }
    moveTo(p, _spaced(p, target, 11), dt, p.runT > 0 ? 1.12 : ((target - p.pos).distance > 7 ? 0.88 : 0.68));
  }

  /// Topa çıkan savunmacı: önce kale tarafında karşılar, sonra topa girer.
  void _press(_P p, double dt, double pace, double cover) {
    final o = owner;
    if (o == null) {
      moveTo(p, ball + ballV * 0.2, dt, pace);
      return;
    }
    final toGoal = goalOf(p.team) - o.pos;
    final n = toGoal / max(toGoal.distance, 0.1);
    final d = (p.pos - o.pos).distance;
    p.pressT = d < 6 ? p.pressT + dt : 0;
    // Kaleye yakında beklemez, hemen girer.
    final wait = toGoal.distance < 18 ? 0.35 : 0.9;
    final gap = p.pressT > wait ? 0.6 : 3.4;
    moveTo(p, o.pos + n * (gap + cover) + o.face * o.speed * 0.12, dt, p.pressT > wait ? pace * 1.08 : pace);
    if (p.pressT > wait && !tryTackle(p) && p.tackleCd > 0.6) p.pressT = 0;
  }

  /// Savunmacının tutacağı rakip: kaleye en yakın rakipten başlayarak
  /// herkese ayrı bir adam düşer (iki kişi aynı adama gitmez).
  _P? _markOf(_P me, _P? c, _P? c1) {
    final g = goalOf(me.team);
    final free = [for (final q in players) if (q.team == me.team && !q.gk && q != c && q != c1) q];
    final men = [for (final q in players) if (q.team != me.team && !q.gk && q != owner) q]
      ..sort((a, b) => (a.pos - g).distance.compareTo((b.pos - g).distance));
    for (final m in men) {
      if (free.isEmpty) return null;
      final d = free.reduce((a, b) => (a.pos - m.pos).distance + (a.home - m.pos).distance * 0.5 < (b.pos - m.pos).distance + (b.home - m.pos).distance * 0.5 ? a : b);
      if (d == me) return m;
      free.remove(d);
    }
    return null;
  }

  /// Hedefi takım arkadaşlarından en az [gap] birim uzakta tutar.
  Offset _spaced(_P p, Offset target, double gap) {
    var t = target;
    for (final q in players) {
      if (q == p || q.team != p.team || q.gk) continue;
      final d = t - q.pos;
      if (d.distance < gap && d.distance > 0.01) t += d / d.distance * (gap - d.distance) * 0.6;
    }
    return Offset(t.dx.clamp(2.0, kW - 2), t.dy.clamp(3.0, kH - 3));
  }

  /// Takımların o an elle yönetilen oyuncuları.
  final List<_P?> _hand = [null, null];

  void _human(
    int team,
    _P c,
    Offset joy, {
    required bool passTap,
    required double? shotPower,
    required bool sprint,
    required bool tackleTap,
    required double dt,
  }) {
    final run = sprint && c.energy > 0.05 && joy.distance > 0.1;
    // Depar gücü yer: kondisyonu iyi (güçlü) oyuncu daha uzun koşar.
    if (run) c.energy = max(0, c.energy - (0.62 - 0.025 * c.power) * dt);
    if (!run) c.energy = min(1, c.energy + 0.1 * dt);
    if (team == 0) {
      sprinting = run;
      stamina = c.energy;
    } else {
      sprinting1 = run;
      stamina1 = c.energy;
    }
    final frozen = setPiece != null && setTaker == c;
    if (frozen && fkAiming(team)) {
      moveAim(team, joy, dt);
      final d = attackGoal(team) + Offset(fkAim[team].dx * kGoal / 2, 0) - c.pos;
      c.face = d / d.distance;
    } else if (frozen && joy.distance > 0.2) {
      c.face = joy / joy.distance; // yerinden oynamaz, yalnızca yönünü çevirir
    }
    if (tackleTap && owner == c) {
      dribbleMove(c, joy);
    }
    final push = joy.distance > 0.08;
    // Kontrol yeni geçtiyse eski hızı taşımaz.
    if (_hand[team] != c) c.mv = Offset.zero;
    _hand[team] = c;
    c.mv = frozen ? Offset.zero : JoySettings.ease(c.mv, !push ? Offset.zero : (joy.distance > 1 ? joy / joy.distance : joy), dt);
    if (!frozen && c.skill <= 0 && c.mv.distance > 0.08 && (push || c != passTo)) {
      final v = c.mv;
      final f = (run ? 1.32 : 1.0) * (owner == c ? 0.9 : 1.0);
      _go(c, v / v.distance, v.distance * c.speed * f * dt);
    } else if (c == passTo && owner == null) {
      moveTo(c, ball + ballV * 0.18, dt, 1.0); // joystick boştaysa pası kendisi karşılar
    }
    if (passTap) owner == c ? pass(c, hint: joy) : switchPlayer(team);
    // KAP: kısa süre "atılma" isteği kalır; rakip menzile girince kapar.
    if (tackleTap && owner != c) c.tackleBuf = 0.35;
    if (c.tackleBuf > 0) {
      c.tackleBuf -= dt;
      final o = owner;
      if (o == null || o.team == team) {
        c.tackleBuf = 0;
      } else {
        final d = o.pos - c.pos;
        if (d.distance > 1.4 && d.distance < 5.5 && c.stun <= 0) {
          c.lunge = 0.18;
          _go(c, d / d.distance, min(d.distance - 1.2, c.speed * 2.6 * dt)); // topa atıl
        }
        if (tryTackle(c, human: true)) c.tackleBuf = 0;
      }
    }
    c.lunge = max(0, c.lunge - dt);
    if (shotPower != null && owner == c) {
      if (setPiece == 'throw') {
        pass(c, hint: joy); // taç elle atılır: şut yok
      } else if (setPiece == 'corner' && pitch != PitchStyle.grass) {
        pass(c, hint: joy); // kafa vuruşu yok: korner elle/sopayla oynanır
      } else if (setPiece == 'corner') {
        final g = attackGoal(team);
        cross(c, Offset(kW / 2 + joy.dx * 6, g.dy + (team == 0 ? 1 : -1) * (5 + shotPower * 4)));
      } else if (fkShot && setTaker == c) {
        freeShot(c, fkKind[team], fkAim[team], shotPower);
      } else {
        shoot(c, aimX: joy.dx.clamp(-1.0, 1.0), power: shotPower);
      }
    }
  }

  /// Havadan gelen orta: kaleye yakın hücumcu kafa vurur, savunmacı uzaklaştırır.
  bool _header() {
    final k = lastKicker;
    if (k == null || shotLive || ballZ < 0.9 || ballZ > 2.7 || ballVz > 0) return false;
    final g = attackGoal(k.team);
    if ((ball - g).distance > 15) return false;
    _P? close(bool mate) {
      _P? b;
      for (final p in players) {
        if (p.gk || p == k || (p.team == k.team) != mate || p.stun > 0) continue;
        final d = (p.pos - ball).distance;
        if (d < 2.2 && (b == null || d < (b.pos - ball).distance)) b = p;
      }
      return b;
    }

    final a = close(true), d = close(false);
    if (a == null && d == null) return false;
    // Hava topu mücadelesi: güçlü olan kazanır.
    final win = a != null && (d == null || rng.nextDouble() < (0.5 + 0.06 * (a.power - d.power)).clamp(0.2, 0.8));
    passTo = null;
    if (win) {
      a.pos = Offset.lerp(a.pos, ball, 0.5)!;
      final dist = (g - ball).distance;
      final z = ballZ;
      shots[a.team]++;
      _counted = false;
      kick(a, Offset(g.dx + (rng.nextDouble() * 2 - 1) * kGoal * 0.42, g.dy), 20 + a.power * 1.1, spread: max(0.03, 0.16 - a.shot * 0.01));
      ballZ = z;
      ballVz = -2;
      shotLive = true;
      shotDist = dist + 3;
    } else {
      final z = ballZ;
      kick(d!, ball + Offset((ball.dx < kW / 2 ? -1 : 1) * 8, (g.dy < kH / 2 ? 1 : -1) * 14), 20, spread: 0.3, lift: 5);
      ballZ = z;
    }
    return true;
  }

  void _pickup() {
    if (pitch == PitchStyle.grass && _header()) return;
    _P? best;
    var bd = 99.0;
    for (final p in players) {
      final d = (p.pos - ball).distance;
      // Kaleci şutta uzanır: refleksi iyi olan daha uzağa yetişir.
      final reach = p.gk ? (shotLive ? 2.3 + 0.12 * p.keeper : 2.35) : 1.4;
      final maxZ = p.gk ? kBar + 0.3 : (pitch.byHand ? 2.6 : 1.1);
      // Şut: arkadaşı kesmez; rakip bir kez uzanır, yetişemezse top geçer.
      if (shotLive && (p.team == lastKicker?.team || _tried.contains(p))) continue;
      if (d < reach && ballZ < maxZ && d < bd) {
        best = p;
        bd = d;
      }
    }
    if (best == null) return;
    final fast = (ballV.distance > 24 || shotLive) && lastKicker?.team != best.team;
    if (best.gk && fast) {
      if (shotLive && !_counted) {
        _counted = true;
        onTarget[1 - best.team]++;
      }
      final shooter = lastKicker;
      final power = shotLive && shooter != null ? (shooter.shot - 5) * 0.03 : 0.0;
      // Uzaktan gelen şutu kaleci çok daha kolay görür ve çıkarır.
      final far = shotLive ? max(0.0, shotDist - 13) * 0.028 : 0.0;
      // Yakından vurulan şuta tepki vermek zordur.
      final close = shotLive ? max(0.0, 15 - shotDist) * 0.058 : 0.0;
      final save = (0.4 + 0.055 * best.keeper - 0.004 * ballV.distance - 0.05 * ballZ - power + far - close - fkCorner * 0.4).clamp(0.15, 0.93);
      if (rng.nextDouble() < save) {
        saves[best.team]++;
        _flash(best.team == 0 ? L('KURTARIŞ!') : L('Kaleci çıkardı'), best.label);
        events.add('save');
        // Kaleci çoğunlukla topu tutar; çok sert ya da yüksek şutları yana çeler.
        final parry = (0.08 + 0.006 * max(0.0, ballV.distance - 26) + 0.12 * ballZ - 0.012 * max(0.0, shotDist - 14)).clamp(0.03, 0.4);
        if (rng.nextDouble() < parry) {
          // Çeldi: top yana seker.
          ballV = Offset((rng.nextBool() ? 1 : -1) * (6 + rng.nextDouble() * 8), -ballV.dy * 0.35);
          ballVz = 4;
          noPickup = 0.35;
          lastKicker = best;
        } else {
          owner = best;
          ballV = Offset.zero;
          ballVz = 0;
          ballZ = 0;
          shotLive = false;
          aiThink = 1.2; // topu tutup biraz bekler, sonra oyunu başlatır
        }
      } else {
        _tried.add(best);
        ballV = ballV * 0.85;
        noPickup = 0.3;
      }
    } else if (fast && shotLive) {
      // Şutun önüne giren savunmacı: çoğunlukla bloklar, bazen top geçer.
      if (rng.nextDouble() < 0.45 + 0.03 * best.tackle) {
        final a = atan2(ballV.dy, ballV.dx) + pi + (rng.nextDouble() * 2 - 1) * 1.3;
        ballV = Offset(cos(a), sin(a)) * (7 + rng.nextDouble() * 7);
        ballVz = 3;
        shotLive = false;
        lastKicker = best;
        noPickup = 0.3;
        events.add('tackle');
      } else {
        _tried.add(best);
      }
    } else if (fast && rng.nextDouble() < 0.5) {
      ballV = ballV * 0.6;
      noPickup = 0.15;
    } else {
      owner = best;
      if (best.gk) aiThink = 0.9;
    }
  }

  _P _chaserOf(int team, {_P? skip}) {
    final ps = players.where((p) => p.team == team && !p.gk && p != skip);
    return ps.reduce((a, b) => (a.pos - ball).distance < (b.pos - ball).distance ? a : b);
  }

  void _keeper(_P p, double dt) {
    final g = goalOf(p.team);
    final towards = p.team == 0 ? -1.0 : 1.0;
    p.face = Offset(0, towards);
    if (p == owner) {
      aiThink -= dt;
      if (aiThink <= 0) pass(p);
      return;
    }
    // Hentbol: kale alanında kalan topu yalnız kaleci alabilir.
    if (pitch == PitchStyle.court && owner == null && !shotLive && (ball - g).distance < kGoalArea + 1.5) {
      moveTo(p, ball + ballV * 0.15, dt, 1.0);
      return;
    }
    var tx = ball.dx;
    if (owner == null && ballV.distance > 10 && (ballV.dy * -towards) > 0) {
      final t = (g.dy - ball.dy) / ballV.dy;
      if (t > 0 && t < 2) tx = ball.dx + ballV.dx * t;
    }
    // Top yaklaştıkça kaleci çizgiden biraz çıkar (açıyı daraltır).
    final near = (ball - g).distance;
    var out = near < 18 ? 2.2 + (18 - near) * 0.12 : 2.2;
    // Karşı karşıya: önünde savunmacı yoksa açıyı kapatmaya çıkar.
    final o = owner;
    if (o != null && o.team != p.team && near < 17) {
      final alone = !players.any((q) => q.team == p.team && !q.gk && (q.pos - g).distance < near && (q.pos - o.pos).distance < 5);
      if (alone) out += 2.4;
    }
    final target = Offset(tx.clamp(kW / 2 - kGoal / 2 + 0.5, kW / 2 + kGoal / 2 - 0.5), g.dy + towards * out);
    // Şut geliyorsa kaleci topa doğru atılır.
    moveTo(p, target, dt, shotLive && owner == null ? 1.7 : 1.1);
    p.face = Offset(0, towards);
    if (owner != null && owner!.team != p.team && (owner!.pos - p.pos).distance < 2.5) tryTackle(p);
  }

  void _carrier(_P p, double dt) {
    final g = attackGoal(p.team);
    final distGoal = (g - p.pos).distance;
    final rivals = players.where((o) => o.team != p.team && !o.gk);
    final pressure = rivals.map((o) => (o.pos - p.pos).distance).reduce(min);
    aiThink -= dt;
    if (aiThink <= 0) {
      final st = styles[p.team];
      // Uzaktan şansını yalnız şutu iyi olan dener; çoğunlukla ceza sahasına girer.
      final range = (18 + max(0.0, p.shot - 6) * 1.7) * st.shoot * (_urgency(p.team) > 1 ? 1.15 : 1);
      final angle = (p.pos.dx - kW / 2).abs() < (p.pos.dy - g.dy).abs() * 1.3 + 3;
      if (distGoal < range && angle && (_laneOpen(p.pos, g, p.team) || distGoal < (pitch == PitchStyle.court ? kGoalArea + 2.5 : 9))) {
        shoot(p, aimX: (rng.nextDouble() * 2 - 1), power: 0.45 + rng.nextDouble() * 0.45);
        aiThink = 0.5;
        return;
      }
      // Kanattan orta
      final wideNow = (p.pos.dx - kW / 2).abs() > kGoal && (p.pos.dy - g.dy).abs() < 18;
      final box = players.any((q) => q.team == p.team && q != p && !q.gk && (q.pos - g).distance < 15);
      if (wideNow && box && rng.nextDouble() < 0.6) {
        pass(p, hint: (g - p.pos) / distGoal);
        aiThink = 0.5;
        return;
      }
      if (pressure < st.passPressure + 0.6 && rng.nextDouble() < st.passRate) {
        pass(p);
        aiThink = 0.5;
        return;
      }
      // Baskı yokken de oyunu kurar: öndeki boş arkadaşa.
      if (pressure < 9 && rng.nextDouble() < st.passRate * 0.1) {
        pass(p);
        aiThink = 0.6;
        return;
      }
      if (pressure < 2.8 && p.dribble > 6 && rng.nextDouble() < 0.22) dribbleMove(p, (g - p.pos) / distGoal);
      aiThink = 0.2 + rng.nextDouble() * 0.2;
    }
    if (p.skill > 0) return;
    var dir = (g - p.pos) / distGoal;
    // Kanat tarzı: top taşıyan önce çizgiye açılır, sonra içeri kat eder.
    final wide = styles[p.team].wide;
    if (wide > 0 && distGoal > 18) dir += Offset((p.pos.dx < kW / 2 ? -1 : 1) * wide * 0.8, 0);
    final near = rivals.reduce((a, b) => (a.pos - p.pos).distance < (b.pos - p.pos).distance ? a : b);
    final away = p.pos - near.pos;
    if (away.distance < 6.5 && away.distance > 0.01) {
      // Rakibin yanından dolaş: geri kaçmak yerine boş tarafa kır.
      final n = away / away.distance;
      final side = Offset(-n.dy, n.dx);
      final s0 = dir.dx * side.dx + dir.dy * side.dy;
      final k = (6.5 - away.distance) * 0.16;
      dir += side * (s0 >= 0 ? 1 : -1) * k + n * k * 0.5;
    }
    final target = p.pos + dir * 3;
    moveTo(p, Offset(target.dx.clamp(2.5, kW - 2.5), target.dy.clamp(2.0, kH - 2)), dt, 0.94);
  }

  /// [a]'dan [b]'ye giden yolda rakip var mı (kaleci sayılmaz)?
  bool _laneOpen(Offset a, Offset b, int team) {
    final d = b - a, l = d.distance;
    if (l < 0.1) return true;
    for (final o in players) {
      if (o.team == team || o.gk) continue;
      final t = (((o.pos - a).dx * d.dx + (o.pos - a).dy * d.dy) / (l * l)).clamp(0.0, 1.0);
      if (t > 0.03 && (o.pos - (a + d * t)).distance < 1.2) return false;
    }
    return true;
  }

  /// Top çizgiyi geçti mi: taç, korner ya da aut atışı.
  void _walls() {
    final b = ball;
    final mouth = (b.dx - kW / 2).abs() < kGoal / 2;
    final last = lastKicker?.team ?? 1;
    if (pitch == PitchStyle.ice) return _boards(mouth);
    if (b.dx < 0 || b.dx > kW) {
      // Taç: son dokunanın rakibi atar.
      _startSetPiece('throw', 1 - last, Offset(b.dx < 0 ? 0.3 : kW - 0.3, b.dy.clamp(2.0, kH - 2)));
      return;
    }
    final out = b.dy < -0.2 || b.dy > kH + 0.2;
    if (out && (!mouth || ballZ >= kBar)) {
      final top = b.dy < 0;
      final defending = top ? 1 : 0; // o çizgideki kaleyi savunan takım
      final near = (b.dx - kW / 2).abs() < kGoal / 2 + 4 && ballV.distance > 12;
      if (near) {
        events.add('ooh');
        _flash(ballZ >= kBar ? L('Üstten dışarı') : L('Az farkla dışarı!'), null);
      }
      // Hentbolda kaleciden çıkan top kalecinindir; su topunda korner yalnız
      // kaleciden çıkan topta olur.
      final corner = last == defending && switch (pitch) { PitchStyle.court => !lastKicker!.gk, PitchStyle.water => lastKicker!.gk, _ => true };
      if (corner) {
        _startSetPiece('corner', 1 - defending, Offset(b.dx < kW / 2 ? 0.6 : kW - 0.6, top ? 0.6 : kH - 0.6));
      } else {
        _startSetPiece('goalkick', defending, Offset(kW / 2 + (b.dx < kW / 2 ? -3 : 3), top ? 3.5 : kH - 3.5));
      }
    }
  }

  /// Buz hokeyi: taç ve aut yok, disk bandlardan seker.
  void _boards(bool mouth) {
    var hit = false;
    if (ball.dx < 0.4 || ball.dx > kW - 0.4) {
      ballV = Offset(ballV.dx.abs() * (ball.dx < 1 ? 0.7 : -0.7), ballV.dy * 0.9);
      hit = true;
    }
    if ((ball.dy < 0.2 || ball.dy > kH - 0.2) && (!mouth || ballZ >= kBar)) {
      ballV = Offset(ballV.dx * 0.9, ballV.dy.abs() * (ball.dy < 1 ? 0.7 : -0.7));
      if (shotLive && (ball.dx - kW / 2).abs() < kGoal / 2 + 4) events.add('ooh');
      hit = true;
      ball = Offset(ball.dx, ball.dy.clamp(0.2, kH - 0.2));
    }
    if (!hit) return;
    ball = Offset(ball.dx.clamp(0.4, kW - 0.4), ball.dy);
    shotLive = false;
  }

  /// Duran top: [team] tarafından [spot] noktasından kullanılır.
  void _startSetPiece(String kind, int team, Offset spot) {
    final pool = players.where((p) => p.team == team && (kind == 'goalkick' ? p.gk : !p.gk));
    final taker = pool.reduce((a, b) => (a.pos - spot).distance < (b.pos - spot).distance ? a : b);
    final inward = Offset(kW / 2, kH / 2) - spot;
    final dir = inward / inward.distance;
    taker.pos = spot - dir * 0.9;
    taker.face = dir;
    ball = spot;
    ballV = Offset.zero;
    ballZ = ballVz = 0;
    trail.clear();
    owner = taker;
    passTo = null;
    setPiece = kind;
    _lost += 0.15;
    setTaker = taker;
    setT = 1.0;
    aiThink = 1.0;
    fkAim[team] = Offset(spot.dx < kW / 2 ? 0.6 : -0.6, 0.6);
    _buildWall(kind, team, spot);
    _keepOff(dir);
    if (kind == 'corner') {
      setT = aiThink = 1.6;
      // Hücumcular ceza sahasında, savunmacılar kale taraflarında başlar.
      final g = attackGoal(team), back = g.dy < kH / 2 ? 1.0 : -1.0;
      final box = [for (final p in players) if (p.team == team && !p.gk && p != taker && p.slot != 3) p];
      final men = [for (final p in players) if (p.team != team && !p.gk) p];
      for (var i = 0; i < box.length; i++) {
        box[i].pos = Offset(kW / 2 + (i * 2 - box.length + 1) * 4.0, g.dy + back * (8.5 + i * 1.5));
        if (i < men.length) men[i].pos = box[i].pos - Offset(i.isEven ? 1.6 : -1.6, back * 2.2);
      }
    }
    _flash(switch (kind) {
      'throw' => pitch == PitchStyle.water ? 'SERBEST ATIŞ' : 'TAÇ',
      'corner' => 'KORNER',
      'free' => 'FAUL',
      _ => pitch.byHand ? 'KALECİ ATIŞI' : L('AUT ATIŞI'),
    }, team == 0 ? me.name : rival.name);
    events.add('whistle');
  }

  /// Serbest vuruş: iki takımın nişanı (kale genişliği ve yüksekliği oranı),
  /// seçilen vuruş, topun falsosu, vuruşun köşeye yakınlığı.
  final fkAim = [const Offset(0.6, 0.6), const Offset(0.6, 0.6)];
  final fkKind = [FreeKind.curl, FreeKind.curl];
  Offset curl = Offset.zero;
  double fkCorner = 0, wallHold = 0;
  double? fkPower;
  final fkCam = _FkCam();

  /// Barajdakiler ve yerleri (yalnız kaleye yakın serbest vuruşta).
  final wall = <_P, Offset>{};

  /// Kaleye yakın faulde topla kale arasına üç kişilik baraj kurulur. Elle
  /// yönetilen savunmacı barajın dışında kalır.
  void _buildWall(String kind, int team, Offset spot) {
    wall.clear();
    if (kind != 'free' || pitch == PitchStyle.water || pitch == PitchStyle.ice) return;
    final to = attackGoal(team) - spot;
    if (to.distance > 36 || to.distance < 9) return;
    final n = to / to.distance, side = Offset(-n.dy, n.dx);
    final hands = {if (!allBots) controlled(), if (human1) controlled(1)};
    final men = [for (final p in players) if (p.team != team && !p.gk && !hands.contains(p)) p]
      ..sort((a, b) => (a.pos - spot).distance.compareTo((b.pos - spot).distance));
    final w = men.take(3).toList();
    for (final (i, p) in w.indexed) {
      wall[p] = spot + n * (_freeGap + 0.4) + side * (i - (w.length - 1) / 2) * 1.35;
      p.pos = wall[p]!;
      p.face = -n;
      p.mv = Offset.zero;
    }
  }

  static const _freeGap = 7.0;

  /// Duran top kullanılana kadar rakipler topa yaklaşamaz (elle yönetilen de).
  void _keepOff([Offset? dir]) {
    final t = setTaker;
    if (setPiece == null || t == null) return;
    final spot = t.pos, keep = setPiece == 'free' ? _freeGap : 5.0;
    for (final o in players) {
      if (o.team == t.team || o.gk) continue;
      final d = o.pos - spot;
      if (d.distance < keep) o.pos = spot + (d.distance < 0.01 ? dir ?? t.face : d / d.distance) * keep;
    }
  }

  /// Bilgisayarın duran topu kullanması.
  void _aiSetPiece(_P p) {
    if (setPiece == 'corner' && pitch == PitchStyle.grass) {
      final g = attackGoal(p.team);
      cross(p, Offset(kW / 2 + (rng.nextDouble() * 2 - 1) * 6, g.dy + (g.dy == 0 ? 1 : -1) * (5.5 + rng.nextDouble() * 4)));
    } else if (fkShot && (attackGoal(p.team) - p.pos).distance < 25 && rng.nextDouble() < 0.45 + p.shot * 0.04) {
      aiFreeKick(p);
    } else if (setPiece == 'free' && !fkShot && (attackGoal(p.team) - p.pos).distance < 22 && rng.nextDouble() < 0.4 + p.shot * 0.05) {
      shoot(p, aimX: rng.nextDouble() * 2 - 1, power: 0.6 + rng.nextDouble() * 0.2);
    } else {
      pass(p);
    }
  }

  bool _goalCheck() {
    if ((ball.dx - kW / 2).abs() >= kGoal / 2) return false;
    if (ball.dy < -0.5) {
      score0++;
      _goal(0);
      return true;
    }
    if (ball.dy > kH + 0.5) {
      score1++;
      _goal(1);
      return true;
    }
    return false;
  }

  void _goal(int scorer) {
    final k = lastKicker;
    final own = k == null || k.team != scorer;
    final name = own ? 'Kendi kalesine' : k.label;
    if (!own && !k.gk && !_counted) onTarget[scorer]++;
    _counted = false;
    final g = Goal(scorer, max(1, minute), name, addedMinute);
    goals.add(g);
    _lost += 0.7;
    banner = 'GOOOL!';
    bannerSub = '$name ${g.when}';
    bannerT = bannerMax = _cheerSeconds;
    bigBanner = true;
    // Sevinç, ardından ağır çekim tekrar; başlama vuruşu ondan sonra.
    pause = _cheerSeconds + _replaySeconds;
    events.add(scorer == 0 ? 'goal' : 'conceded');
    owner = passTo = setTaker = null;
    setPiece = null;
    shotLive = false;
    _passBy = -1;
    trail.clear();
    _after = 1 - scorer;
    if (extra && pitch.goldenGoal) golden = true;
  }

  void _flash(String t, String? sub) {
    if (pause > 0) return;
    banner = t;
    bannerSub = sub;
    bannerT = bannerMax = 1.1;
    bigBanner = false;
  }

  void _separate() {
    for (var i = 0; i < players.length; i++) {
      for (var j = i + 1; j < players.length; j++) {
        final a = players[i], b = players[j];
        final d = b.pos - a.pos;
        final dist = d.distance;
        // Aynı takım daha geniş yer tutar; itişmede güçlü olan yerini korur.
        final room = a.team == b.team ? 2.6 : 1.9;
        if (dist > 0.01 && dist < room) {
          final push = d / dist * (room - dist);
          final k = (0.5 + (a.power - b.power) * 0.05).clamp(0.2, 0.8);
          if (a != owner) a.pos -= push * (1 - k);
          if (b != owner) b.pos += push * k;
        }
      }
    }
  }

  // ---- çevrimiçi: saha durumunu aktarma ----

  int _ix(_P? p) => p == null ? -1 : players.indexOf(p);

  /// Host: saha durumunun özeti (host koordinatlarında).
  Map<String, dynamic> snapshot(List<String> evs) => {
    'T': [
      time <= _matchSeconds ? time * 60 / 90 : 60 * _pace + time - _matchSeconds,
      intro,
      pause,
      clock,
      stamina,
      stamina1,
      sprinting ? 1 : 0,
      sprinting1 ? 1 : 0,
      score0,
      score1,
      bannerT,
      bannerMax,
      bigBanner ? 1 : 0,
      extra ? 1 : 0,
      pens ? 1 : 0,
      pensDone ? 1 : 0,
      penGoals[0],
      penGoals[1],
    ].map((v) => _r3(v.toDouble())).toList(),
    'B': [ball.dx * _net, ball.dy * _net, ballZ, ballSpin].map(_r3).toList(),
    'P': [
      for (final p in players) ...[p.pos.dx * _net, p.pos.dy * _net, p.face.dx, p.face.dy, p.run, p.moved].map(_r3),
    ],
    'o': _ix(owner),
    'st': _ix(setTaker),
    'sp': setPiece,
    'pt': _ix(passTo),
    // Misafir de aynı oyuncuyu işaretli görsün: o an gerçekten yönetilenler.
    'k0': _ix(controlled()),
    'k1': _ix(controlled(1)),
    'fa': [fkAim[0].dx, fkAim[0].dy, fkKind[0].index, fkAim[1].dx, fkAim[1].dy, fkKind[1].index].map((v) => _r3(v.toDouble())).toList(),
    'bn': banner,
    'bs': bannerSub,
    // Penaltı: nişan alınıyor mu, atan takım, nişan, kaleci tarafı, kaleci atlayışları.
    'pn': [penAiming ? 1 : 0, penTeam, penAimX, penDiveX, for (final p in players) if (p.gk) p.dive].map((v) => _r3(v.toDouble())).toList(),
    'S': [...poss.map(_r3), ...shots, ...onTarget, ...saves],
    'X': [...passes, ...passOk, ...fouls],
    'G': [
      for (final g in goals) [g.team, g.minute, g.name, g.added],
    ],
    'ek': [addedMinutes, _r3(addedT)],
    'e': evs,
  };

  Offset? _tball;

  /// Misafir: hosttan gelen durumu aynalayarak uygular (misafir hep alttaki
  /// takımdır). Ekranda çalınacak olayları (misafirin bakışından) döndürür.
  List<String> applySnapshot(Map<String, dynamic> m) {
    int mi(int i) => i < 0 ? -1 : (i < 5 ? i + 5 : i - 5);
    _P? at(Object? i) {
      final k = mi((i as num?)?.toInt() ?? -1);
      return k < 0 || k >= players.length ? null : players[k];
    }

    Offset mirror(double x, double y) => Offset(kW - x / _net, kH - y / _net);
    final t = [for (final v in m['T'] as List) (v as num).toDouble()];
    time = t[0] <= 60 * _pace ? t[0] * 90 / 60 : _matchSeconds + t[0] - 60 * _pace;
    intro = t[1];
    pause = t[2];
    clock = t[3];
    stamina = t[5];
    stamina1 = t[4];
    sprinting = t[7] > 0;
    sprinting1 = t[6] > 0;
    score0 = t[9].toInt();
    score1 = t[8].toInt();
    bannerT = t[10];
    bannerMax = t[11];
    bigBanner = t[12] > 0;
    if (t.length > 17) {
      extra = t[13] > 0;
      pens = t[14] > 0;
      pensDone = t[15] > 0;
      penGoals[0] = t[17].toInt();
      penGoals[1] = t[16].toInt();
    }
    final b = [for (final v in m['B'] as List) (v as num).toDouble()];
    _tball = mirror(b[0], b[1]);
    ballZ = b[2];
    ballSpin = b[3];
    final ps = [for (final v in m['P'] as List) (v as num).toDouble()];
    for (var i = 0; i < 10 && i * 6 + 5 < ps.length; i++) {
      final p = players[mi(i)];
      final o = i * 6;
      p.tpos = mirror(ps[o], ps[o + 1]);
      p.face = Offset(-ps[o + 2], -ps[o + 3]);
      p.run = ps[o + 4];
      p.moved = ps[o + 5];
    }
    owner = at(m['o']);
    setTaker = at(m['st']);
    setPiece = m['sp'] as String?;
    passTo = at(m['pt']);
    picked = at(m['k1']);
    picked1 = at(m['k0']);
    banner = switch (m['bn'] as String?) {
      'KURTARIŞ!' => 'Kaleci çıkardı',
      'Kaleci çıkardı' => 'KURTARIŞ!',
      'TOPU KAPTIN!' => 'TOP KAPILDI',
      'TOP KAPILDI' => 'TOPU KAPTIN!',
      'PENALTI SENDE' => 'KALECİ SENSİN',
      'KALECİ SENSİN' => 'PENALTI SENDE',
      final x => x,
    };
    bannerSub = switch (m['bs'] as String?) {
      'Rakip nişan alıyor…' => 'Nişanı kaydır  •  ŞUT\'a bas',
      'Nişanı kaydır  •  ŞUT\'a bas' => 'Rakip nişan alıyor…',
      'Joystick ile nişanı kaydır, ŞUT\'a bas' => 'Joystick ile atlayacağın yönü seç',
      'Joystick ile atlayacağın yönü seç' => 'Joystick ile nişanı kaydır, ŞUT\'a bas',
      final x => x,
    };
    final fa = [for (final v in (m['fa'] as List? ?? const [])) (v as num).toDouble()];
    if (fa.length >= 6) {
      // Misafirin seçtiği vuruş kendi telefonunda hemen görünür; nişan hosttan gelir.
      fkAim[0] = Offset(-fa[3], fa[4]);
      fkAim[1] = Offset(-fa[0], fa[1]);
      fkKind[1] = FreeKind.values[fa[2].toInt().clamp(0, 2)];
    }
    final pn = [for (final v in (m['pn'] as List? ?? const [])) (v as num).toDouble()];
    if (pn.length >= 4) {
      penAiming = pn[0] > 0;
      penTeam = 1 - pn[1].toInt();
      penAimX = -pn[2];
      penDiveX = -pn[3];
      final gks = [for (final p in players) if (p.gk) p];
      // Host'un sırası: 0. takımın kalecisi, sonra 1. takımınki; misafirde takımlar yer değiştirir.
      for (var i = 0; i < gks.length && 4 + i < pn.length; i++) {
        gks[gks.length - 1 - i].dive = -pn[4 + i];
      }
    }
    final st = [for (final v in m['S'] as List) (v as num).toDouble()];
    if (st.length >= 8) {
      poss[0] = st[1];
      poss[1] = st[0];
      shots[0] = st[3].toInt();
      shots[1] = st[2].toInt();
      onTarget[0] = st[5].toInt();
      onTarget[1] = st[4].toInt();
      saves[0] = st[7].toInt();
      saves[1] = st[6].toInt();
    }
    final x = [for (final v in (m['X'] as List? ?? const [])) (v as num).toInt()];
    if (x.length >= 6) {
      for (final (i, l) in [passes, passOk, fouls].indexed) {
        l[0] = x[i * 2 + 1];
        l[1] = x[i * 2];
      }
    }
    goals
      ..clear()
      ..addAll([for (final g in m['G'] as List) Goal(1 - ((g as List)[0] as num).toInt(), (g[1] as num).toInt(), g[2] as String, g.length > 3 ? (g[3] as num).toInt() : 0)]);
    final ek = m['ek'] as List?;
    addedMinutes = (ek?[0] as num?)?.toInt() ?? 0;
    addedT = (ek?[1] as num?)?.toDouble() ?? 0;
    return [
      for (final e in (m['e'] as List? ?? const []).cast<String>())
        switch (e) {
          'goal' => 'conceded',
          'conceded' => 'goal',
          _ => e,
        },
    ];
  }

  /// Misafir: iki durum arasında oyuncuları ve topu yumuşakça kaydırır.
  void smooth(double dt) {
    final k = min(1.0, dt * 14);
    for (final p in players) {
      final t = p.tpos;
      if (t == null) continue;
      p.pos = (t - p.pos).distance > 6 ? t : Offset.lerp(p.pos, t, k)!;
    }
    final tb = _tball;
    if (tb != null) {
      final jump = (tb - ball).distance;
      ball = jump > 8 ? tb : Offset.lerp(ball, tb, min(1.0, dt * 18))!;
      if (owner == null && jump < 8) {
        trail.add(ball);
        if (trail.length > 8) trail.removeAt(0);
      } else {
        trail.clear();
      }
    }
    cam += (ball + const Offset(0, 4) - cam) * min(1.0, dt * 2.6);
  }

  /// Maçın yıldızı: en çok gol atan; gol yoksa kazanan (berabere: senin) kalecin.
  _P mvpPlayer() {
    _P? best;
    for (final p in players) {
      if (goalsOf(p) > 0 && (best == null || goalsOf(p) > goalsOf(best) || (goalsOf(p) == goalsOf(best) && p.team == (score0 >= score1 ? 0 : 1) && best.team != p.team))) best = p;
    }
    return best ?? players.firstWhere((p) => p.team == (result.$1 >= result.$2 ? 0 : 1) && p.gk);
  }

  int goalsOf(_P p) => goals.where((g) => g.team == p.team && g.name == p.label).length;
}

class FootballMatchScreen extends StatefulWidget {
  const FootballMatchScreen({super.key, required this.me, required this.rival, this.tournament, this.link, this.twoPlayer = false, this.pitch = PitchStyle.grass});

  /// Dalın zemini ve kuralları.
  final PitchStyle pitch;

  /// Aynı telefonda iki kişi: üst takımı karşıdaki oyuncu, üstteki ters
  /// çevrilmiş tuşlarla yönetir.
  final bool twoPlayer;
  final MatchTeam me, rival;

  /// Çevrimiçi maç: rakibi arkadaşın yönetir (host fiziği çalıştırır).
  final MatchLink? link;

  /// Turnuva turu adı ("Yarı final" gibi); varsa maç sonunda Devam çıkar.
  final String? tournament;

  /// Testler/ekran görüntüsü için: maç doğrudan penaltı atışlarıyla başlar.
  @visibleForTesting
  static bool debugStartPenalties = false;

  /// Ekran görüntüsü için hava durumu (null: rastgele).
  @visibleForTesting
  static MatchWeather? debugWeather;

  /// Ekran görüntüsü ve test için: maç, kaleye giden bir şutla başlar.
  @visibleForTesting
  static bool debugGoal = false;

  /// Görüntü testi: maç, kaleye yakın bir serbest vuruşla başlar.
  @visibleForTesting
  static bool debugFree = false;

  @override
  State<FootballMatchScreen> createState() => _FootballMatchScreenState();
}

class _FootballMatchScreenState extends State<FootballMatchScreen> with SingleTickerProviderStateMixin {
  /// Testler için: joystick'in o anki yönü.
  @visibleForTesting
  Offset get debugJoy => _p1.joy;

  late _Sim sim = _newSim();
  final _replay = _Replay();

  /// Hava: çoğu maç açık, bazıları yağmurlu; kar yalnız kışın. Çevrimiçinde
  /// iki telefonda da aynı olsun diye maç kimliğinden seçilir.
  _Sim _newSim() {
    final id = widget.link?.matchId;
    final n = id == null ? Random().nextInt(100) : id.codeUnits.fold(7, (a, c) => (a * 31 + c) % 9973) % 100;
    final month = DateTime.now().month, winter = month == 12 || month < 3;
    return _Sim(widget.me, widget.rival, pitch: widget.pitch)
      ..weather = FootballMatchScreen.debugWeather ?? (n < 20 ? MatchWeather.rain : (winter && n < 42 ? MatchWeather.snow : MatchWeather.clear));
  }

  /// Dokunarak geçme: tanıtımın çıkış töreni, kadro ekranı ve gol tekrarı.
  /// Çevrimiçinde iki telefon aynı anda ilerlesin diye geçilmez.
  bool get _canSkip => _link == null;

  /// Çıkış töreni ya da tekrar oynuyor: tuşlar ve skorbord gizlenir.
  bool get _show => _replay.on || sim.intro > _introSeconds - _walkSeconds;
  void _skip() {
    if (!_canSkip) return;
    const lineup = _introSeconds - _walkSeconds;
    if (sim.intro > lineup) {
      sim.intro = lineup;
    } else if (sim.intro > 0.3) {
      sim.intro = 0.3;
    } else if (_replay.on) {
      sim.pause = min(sim.pause, 0.01);
    }
  }

  /// Görüntü katmanı: tekrar kaydı, çim izleri, akan zaman.
  void _tickShow(double dt) {
    sim.fx += dt;
    _replay.tick(sim, dt);
    if (sim.marks.isNotEmpty && sim.fx - sim.marks.first.$3 > 14) sim.marks.removeAt(0);
  }
  final GoalFx _goalFx = GoalFxStore.selected;

  late final GameTicker _ticker = GameTicker(_tick);
  final _audio = MatchAudio();

  /// Skorbordda: senin seçtiğin karakter ve rakibe paketten farklı bir hayvan.
  late final EmuCharacter? _myChar = () {
    try {
      return characterById(Wallet.instance.selected) ?? characters.first;
    } catch (_) {
      return null;
    }
  }();
  late final EmuCharacter? _rivalChar = () {
    final pool = characters.where((c) => !c.pack.pro && !c.pack.special && c != _myChar).toList();
    if (pool.isEmpty || _myChar == null) return null;
    return pool[widget.rival.name.hashCode.abs() % pool.length];
  }();
  static const _step = 1 / 120;
  double _acc = 0;
  Duration _last = Duration.zero;

  /// Alttaki oyuncunun (sen) ve aynı telefonda ikinci oyuncunun tuşları.
  final _p1 = _Pad(), _p2 = _Pad();

  // ---- çevrimiçi ----
  MatchLink? get _link => widget.link;
  Map<String, dynamic>? _inState; // misafir: işlenmemiş son durum
  final _outEvents = <String>[]; // host: gönderilecek olaylar
  double _sendAcc = 0;
  // host: misafirin işlenmiş dokunuş sayaçları
  int _rP = 0, _rK = 0, _rH = 0, _rPk = 0;
  // misafir: gönderilen dokunuş sayaçları
  int _cP = 0, _cK = 0, _cH = 0, _cPk = 0;
  double _hp = 0;
  Offset _pk = Offset.zero;
  bool _inputDirty = false;

  @override
  void initState() {
    super.initState();
    if (FootballMatchScreen.debugStartPenalties) {
      sim
        ..intro = 0
        ..extra = widget.pitch.hasExtra
        ..pens = true
        ..penT = 0.3;
      sim.time = sim.endTime;
    }
    if (FootballMatchScreen.debugFree) sim.debugFreeSpot();
    if (FootballMatchScreen.debugGoal) sim.debugShotOnGoal();
    activeBallSkin = BallSkinStore.selected;
    activePitch = widget.pitch;
    if (widget.twoPlayer) sim.human1 = true;
    // Tek kişilik ve çevrimiçi maçta telefon yan çevrilebilir; iki kişilikte
    // telefon masada dik durur.
    if (!widget.twoPlayer) {
      allowLandscape(this);
    }
    final l = _link;
    if (l != null) {
      sim.human1 = l.host;
      l.onState = (m) => _inState = m;
      l.onChange = () {
        if (mounted) setState(() {});
      };
      l.onRematch = () {
        if (mounted) setState(_restartOnline);
      };
      l.onEmoji = (e) => _float(e, mine: false);
      unawaited(l.open().catchError((_) {}));
    }
    _ticker.start();
    unawaited(_audio.start());
  }

  /// Host: misafirin son girdisini tek adımlık girdiye çevirir.
  FootballInput _remoteInput() {
    final i = _link!.input;
    int n(String k) => (i[k] as num?)?.toInt() ?? 0;
    final j = i['j'] as List?;
    final joy = j == null ? Offset.zero : Offset((j[0] as num).toDouble(), (j[1] as num).toDouble());
    final pass = n('p') > _rP, tackle = n('k') > _rK, shot = n('h') > _rH;
    _rP = max(_rP, n('p'));
    _rK = max(_rK, n('k'));
    _rH = max(_rH, n('h'));
    if (n('pk') > _rPk) {
      _rPk = n('pk');
      final q = i['q'] as List?;
      if (q != null) sim.pickAt(Offset((q[0] as num).toDouble(), (q[1] as num).toDouble()) / _net, team: 1);
    }
    sim.fkKind[1] = FreeKind.values[((i['fk'] as num?)?.toInt() ?? 0).clamp(0, 2)];
    return FootballInput(
      joy: joy,
      pass: pass,
      tackle: tackle,
      shot: shot ? ((i['hp'] as num?)?.toDouble() ?? 0.5) : null,
      sprint: i['s'] == true,
    );
  }

  /// Misafir: tuş/joystick durumunu hosta gönderir (host koordinatlarında).
  void _guestTick(double dt) {
    final l = _link!;
    if (_p1.pass) _cP++;
    if (_p1.tackle) _cK++;
    if (_p1.release != null) {
      _cH++;
      _hp = _p1.release!;
    }
    if (_p1.pass || _p1.tackle || _p1.release != null) _inputDirty = true;
    _p1.pass = _p1.tackle = false;
    _p1.release = null;
    final m = _inState;
    _inState = null;
    if (m != null) _play(sim.applySnapshot(m));
    sim.smooth(dt);
    _tickShow(dt);
    _sendAcc += dt;
    if (_inputDirty || _sendAcc >= 0.05) {
      _sendAcc = 0;
      _inputDirty = false;
      l.sendInput({
        'j': [-_myJoy.dx, -_myJoy.dy],
        's': _p1.sprint,
        'p': _cP,
        'k': _cK,
        'h': _cH,
        'hp': _hp,
        'pk': _cPk,
        'fk': sim.fkKind[0].index,
        'q': [_pk.dx * _net, _pk.dy * _net],
      });
    }
  }

  @override
  void dispose() {
    final l = _link;
    if (l != null) unawaited(l.close());
    portraitOnly(this);
    _ticker.dispose();
    unawaited(_audio.dispose());
    super.dispose();
  }

  void _tick(Duration t) {
    final dt = ((t - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 20);
    _last = t;
    if (dt <= 0) return;
    sim.fkPower = _p1.charge;
    for (final q in [_p1, _p2]) {
      if (q.charge != null) q.charge = min(1, q.charge! + dt * 1.4);
    }
    final l = _link;
    if (l != null && _cut == null && !sim.over && (l.waitedTooLong || l.peerGone)) {
      // Rakip gelmedi ya da uzun süre koptu: maç biter, sonuç sunucuda tek olur.
      setState(() => _cut = l.started ? 'disconnect' : 'noshow');
    }
    if (_cut != null) return;
    if (l != null && !l.started) {
      setState(() {});
      return;
    }
    if (l != null && !l.host) {
      _guestTick(dt);
      setState(() {});
      return;
    }
    // Sabit adımlı fizik: her cihazda aynı hız ve davranış (çevrimiçi için şart).
    _acc += dt * _pace;
    var first = true;
    while (_acc >= _step) {
      sim.step(
        _step,
        _myJoy,
        passTap: _p1.pass && first,
        tackleTap: _p1.tackle && first,
        shotPower: first ? _p1.release : null,
        sprint: _p1.sprint,
        remote: _input1(first),
      );
      if (first) {
        for (final q in [_p1, _p2]) {
          q.pass = false;
          q.tackle = false;
          q.release = null;
        }
      }
      first = false;
      _acc -= _step;
    }
    if (l != null) {
      _outEvents.addAll(sim.events);
      _sendAcc += dt;
      if (_sendAcc >= 0.05) {
        _sendAcc = 0;
        l.sendState(sim.snapshot(List.of(_outEvents)));
        _outEvents.clear();
      }
    }
    _play(sim.events);
    sim.events.clear();
    _tickShow(dt);
    setState(() {});
  }

  /// Joystick ekran yönü → saha yönü (yan ekranda saha 90° dönük: sağ = hücum).
  Offset _pitchJoy(Offset j) => _land ? Offset(j.dy, -j.dx) : j;

  /// Serbest vuruşta kamera arkadan bakar: yatayda da joystick ekrana göredir.
  Offset get _myJoy => view3dOn && sim.fkAiming(0) ? _p1.joy : _pitchJoy(_p1.joy);

  /// Üst takımın insan girdisi: aynı telefondaki ikinci oyuncu ya da
  /// çevrimiçi misafir. Üstteki tuşlar ters durduğu için yönler aynalanır.
  FootballInput? _input1(bool first) {
    if (!sim.human1) return null;
    if (widget.twoPlayer) {
      final q = _p2;
      return FootballInput(joy: -q.joy, pass: first && q.pass, tackle: first && q.tackle, shot: first ? q.release : null, sprint: q.sprint);
    }
    return first ? _remoteInput() : FootballInput(joy: _remoteJoy(), sprint: _link!.input['s'] == true);
  }

  Offset _remoteJoy() {
    final j = _link!.input['j'] as List?;
    return j == null ? Offset.zero : Offset((j[0] as num).toDouble(), (j[1] as num).toDouble());
  }

  /// Maç olaylarının sesi ve titreşimi.
  void _play(List<String> events) {
    for (final e in events) {
      if (e == 'goal' || e == 'conceded') _replay.goal();
      if (e == 'tackle' || e == 'miss') {
        // Kayan savunmacının çimde bıraktığı iz
        final p = sim.players.reduce((a, b) => (a.pos - sim.ball).distance < (b.pos - sim.ball).distance ? a : b);
        sim.marks.add((p.pos, p.face, sim.fx));
        if (sim.marks.length > 14) sim.marks.removeAt(0);
      }
      switch (e) {
        case 'goal':
          HapticFeedback.heavyImpact();
          _audio.play('goal');
          MatchCheer.score(true);
        case 'conceded':
          HapticFeedback.heavyImpact();
          MatchCheer.score(false);
          _audio.play('groan');
        case 'save':
          HapticFeedback.mediumImpact();
          _audio.play('ooh');
        case 'ooh':
          _audio.play('ooh', volume: 0.8);
        case 'tackle':
          HapticFeedback.mediumImpact();
        case 'whistle':
          _audio.play('whistle', volume: 0.7);
        case 'whistle_end':
          _audio.play('whistle_end', volume: 0.8);
        case 'kick':
          HapticFeedback.selectionClick();
          _audio.play('kick', volume: 0.5);
      }
    }
    // Top kaleye yaklaştıkça tribün coşar.
    final dGoal = min((sim.ball - const Offset(kW / 2, 0)).distance, (sim.ball - const Offset(kW / 2, kH)).distance);
    _audio.intensity(sim.over ? 0.2 : 1 - dGoal / 26);
  }

  Widget _overlay(String title, String sub, {bool spinner = false}) => ColoredBox(
    color: const Color(0xE607080A),
    child: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (spinner) const CircularProgressIndicator(color: _gold),
              if (spinner) const SizedBox(height: 22),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: pixelFont, color: _goldLight, fontSize: 22, ),
              ),
              const SizedBox(height: 10),
              Text(
                sub,
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, color: Colors.white70, fontSize: 15),
              ),
              const SizedBox(height: 26),
              OutlinedButton(onPressed: () => Navigator.pop(context), child: Text(spinner ? L('Vazgeç') : L('Çık'))),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _waitView() => _overlay(Lf('Rakip bekleniyor… {0} sn', {'0': _link?.waitLeft ?? 0}), Lf('{0} da "Maçı oyna"ya bastığında maç başlar.', {'0': widget.rival.name}), spinner: true);

  Widget _rematchButton(MatchLink l) {
    final gone = l.peerGone;
    final label = gone ? L('Rakip ayrıldı') : (l.myRematch ? L('Rakip bekleniyor…') : (l.peerRematch ? L('Rövanş! Rakip istiyor') : L('Rövanş')));
    return FilledButton(
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
      onPressed: gone || l.myRematch ? null : l.requestRematch,
      child: Text(label, style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900, fontSize: 16)),
    );
  }

  void _restart() => setState(() {
    sim = _newSim();
    _replay.clear();
  });

  /// Çevrimiçi maç erken bitti: 'disconnect' ya da 'noshow'.
  String? _cut;

  /// Çevrimiçi rövanş: iki taraf da sıfırdan, aynı kimliklerle yeni maça başlar.
  void _restartOnline() {
    final l = _link!;
    sim = _newSim()..human1 = l.host;
    _replay.clear();
    _rP = _rK = _rH = _rPk = 0;
    _cP = _cK = _cH = _cPk = 0;
    _outEvents.clear();
    _inState = null;
    _acc = 0;
    _floaters.clear();
  }

  // ---- emoji tepkileri ----
  static const _emojis = ['😂', '🔥', '😱', '👏', '😡'];
  final _floaters = <(String, bool, DateTime)>[];
  bool _emojiOpen = false;
  DateTime _lastEmoji = DateTime(2000);

  void _float(String e, {required bool mine}) {
    if (!mounted) return;
    setState(() {
      _floaters.add((e, mine, DateTime.now()));
      if (_floaters.length > 8) _floaters.removeAt(0);
    });
    if (!mine) HapticFeedback.selectionClick();
  }

  void _sendEmoji(String e) {
    final now = DateTime.now();
    if (now.difference(_lastEmoji) < const Duration(milliseconds: 700)) return;
    _lastEmoji = now;
    _link?.sendEmoji(e);
    _float(e, mine: true);
  }

  /// Uçuşan emojiler: seninkiler aşağıdan, rakibinki yukarıdan gelir.
  List<Widget> _floaterViews(Size screen) {
    final now = DateTime.now();
    _floaters.removeWhere((f) => now.difference(f.$3) > const Duration(milliseconds: 2200));
    return [
      for (final (i, f) in _floaters.indexed)
        () {
          final t = now.difference(f.$3).inMilliseconds / 2200;
          final rise = Curves.easeOut.transform(t.clamp(0.0, 1.0)) * 140;
          final x = screen.width * (f.$2 ? 0.30 : 0.70) + ((i * 37) % 60 - 30);
          final y = f.$2 ? screen.height * 0.62 - rise : screen.height * 0.18 + rise * 0.6;
          return Positioned(
            left: x - 24,
            top: y,
            child: IgnorePointer(
              child: Opacity(
                opacity: t < 0.75 ? 1 : ((1 - t) / 0.25).clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: 0.6 + min(1.0, t * 6) * 0.6,
                  child: Text(f.$1, style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 40)),
                ),
              ),
            ),
          );
        }(),
    ];
  }

  // ---- bağlantı göstergesi ----
  Widget _netBadge() {
    final l = _link!;
    final ms = l.rtt;
    final lost = l.peerLost || !l.connected;
    final color = lost
        ? const Color(0xFFE5484D)
        : (ms == null
              ? Colors.white54
              : (ms < 150 ? const Color(0xFF3DD68C) : (ms < 300 ? const Color(0xFFF5C542) : const Color(0xFFE5484D))));
    final text = lost ? L('koptu') : (ms == null ? '…' : '$ms ms');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: const Color(0x99000000), borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Container(
              width: 4,
              height: 6.0 + i * 4,
              margin: const EdgeInsets.only(right: 2),
              decoration: BoxDecoration(
                color: (lost ? 0 : (ms == null ? 1 : (ms < 150 ? 3 : (ms < 300 ? 2 : 1)))) > i ? color : Colors.white24,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, color: color, fontSize: 11, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  Widget _emojiBar() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (_emojiOpen)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(color: const Color(0xCC000000), borderRadius: BorderRadius.circular(22)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final e in _emojis)
                GestureDetector(
                  onTap: () => _sendEmoji(e),
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: Text(e, style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 24)),
                  ),
                ),
            ],
          ),
        ),
      const SizedBox(width: 4),
      IconButton(
        onPressed: () => setState(() => _emojiOpen = !_emojiOpen),
        icon: Icon(_emojiOpen ? Icons.close_rounded : Icons.emoji_emotions_outlined, color: Colors.white),
        style: IconButton.styleFrom(backgroundColor: const Color(0x66000000)),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final topInset = MediaQuery.paddingOf(context).top;
    final screen = MediaQuery.sizeOf(context);
    _land = !widget.twoPlayer && screen.width > screen.height;
    final two = widget.twoPlayer;
    final frame = _Frame(land: _land, top: _land ? 64 : (two ? 212 + topInset : 175), bottom: _land ? 12 : (two ? 212 + bottomInset : 180));
    return Scaffold(
      backgroundColor: const Color(0xFF07080A),
      body: Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, box) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) {
                  final cam = view3dOn && !two ? sim.rig.cam : null;
                  final p = cam?.toGround(d.localPosition) ?? frame.toPitch(box.biggest, d.localPosition);
                  // İki kişilikte ekranın üst yarısı üstteki oyuncunun.
                  final team = two && d.localPosition.dy < box.maxHeight / 2 ? 1 : 0;
                  if (sim.pickAt(p, team: team)) HapticFeedback.selectionClick();
                  if (_link != null && !_link!.host) {
                    _pk = Offset(kW - p.dx, kH - p.dy);
                    _cPk++;
                    _inputDirty = true;
                  }
                },
                child: CustomPaint(
                  size: box.biggest,
                  painter: _PitchPainter(_replay.ghost ?? sim, widget.me.color, widget.rival.color, [widget.me.kit, widget.rival.kit], frame, three: view3dOn && !two, replay: _replay.on ? _replay : null, goalT: _replay.sinceGoal),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Stack(
              children: [
                if (two)
                  // İki kişilikte skorbord yan durur: iki taraf da okuyabilir.
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: RotatedBox(
                        quarterTurns: 1,
                        child: SizedBox(
                          width: max(200.0, screen.height - 2 * 212 - topInset - bottomInset - 20),
                          child: FittedBox(fit: BoxFit.scaleDown, child: _scoreboard()),
                        ),
                      ),
                    ),
                  )
                else
                  // Kapat ve duraklat tuşlarının arasına sığar (dar telefonda küçülür).
                  Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 56),
                      child: FittedBox(fit: BoxFit.scaleDown, child: Opacity(opacity: _show || sim.intro > 0 ? 0 : 1, child: _scoreboard())),
                    ),
                  ),
                // Giriş ve tekrarda kendi kapat tuşu üstte çizilir: iki tane binmesin.
                if (!_replay.on && sim.intro <= 0) Positioned(
                  top: two ? null : 12,
                  left: two ? null : 12,
                  right: two ? 4 : null,
                  bottom: two ? (screen.height - topInset - bottomInset) / 2 - 24 : null,
                  child: PixelCloseButton(onTap: () => Navigator.maybePop(context)),
                ),
                // Senin golünde seçtiğin gol efekti patlar.
                if (sim.banner == 'GOOOL!' && sim.bannerT > 0 && sim.goals.isNotEmpty && sim.goals.last.team == 0)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: GoalFxPainter(_goalFx, (1 - sim.bannerT / sim.bannerMax).clamp(0.0, 1.0), seed: sim.goals.length),
                      ),
                    ),
                  ),
                if (sim.banner != null && sim.bannerT > 0) _bannerView(),
                if (!two && !_show && sim.intro <= 0 && sim.fkAiming(0)) _freeKinds(),
                // Kontrol ettiğin oyuncu: sol üstte, kapat tuşunun altında küçük kart (sahayı kapatmaz).
                if (!two)
                  Positioned(
                    top: _land ? 50 : 74 + _scorerLine,
                    left: 12,
                    child: Opacity(opacity: _show || sim.intro > 0 ? 0 : 1, child: _controlledChip()),
                  ),
              ],
            ),
          ),
          if (_land)
            Positioned(left: 0, right: 0, bottom: 0, child: Opacity(opacity: _show ? 0 : 1, child: _controls(_p1, 0, height: 280, inset: bottomInset)))
          else ...[
            Positioned(left: 0, right: 0, bottom: 0, child: Opacity(opacity: _show ? 0 : 1, child: _controls(_p1, 0, height: 212, inset: bottomInset))),
            if (widget.twoPlayer)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: Opacity(opacity: _show ? 0 : 1, child: RotatedBox(quarterTurns: 2, child: _controls(_p2, 1, height: 212, inset: topInset))),
              ),
          ],
          if (sim.pens && !sim.pensDone)
            Positioned(
              // Dikeyde skor tabelası ve oyuncu kartı üstte: düğmeler onların altına iner.
              // Yatayda duraklat tuşunun ve tabelanın altında.
              top: topInset + (_land ? 68 : 136 + _scorerLine),
              right: 12 + MediaQuery.paddingOf(context).right,
              child: _penZoomChip(),
            ),
          if (_replay.on) Positioned.fill(child: _replayView()),
          if (sim.intro > 0)
            Positioned.fill(
              // Çevrimiçinde geçilmez: dokunuşlar alttaki tuşlara iner.
              child: IgnorePointer(ignoring: !_canSkip, child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _skip,
                child: sim.intro > _introSeconds - _walkSeconds ? _walkView() : _introView(),
              )),
            ),
          if (_replay.on || sim.intro > 0)
            Positioned(
              top: topInset + 12,
              left: MediaQuery.paddingOf(context).left + 12,
              child: PixelCloseButton(onTap: () => Navigator.maybePop(context)),
            ),
          if (sim.over)
            Positioned.fill(
              // Son düdükten sonra sonuç yumuşakça gelir.
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 700),
                builder: (context, v, child) => Opacity(opacity: v, child: child),
                child: HidePause(child: _endView()),
              ),
            ),
          if (_link != null && !_link!.started) Positioned.fill(child: _waitView()),
          if (_link != null && _link!.started) ...[
            ..._floaterViews(screen),
            Positioned(
              // Yan ekranda sağ üst köşe boş; dikte skorbordu kapatmasın diye tuşların üstünde.
              // Yatayda duraklatma tuşunun altına iner.
              top: _land ? topInset + (sim.pens && !sim.pensDone ? 112 : 62) : null,
              bottom: _land ? null : 222 + bottomInset,
              right: 8 + MediaQuery.paddingOf(context).right,
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [_netBadge(), const SizedBox(height: 6), _emojiBar()]),
            ),
          ],
          if (_cut != null && _link != null)
            Positioned.fill(
              child: OnlineVerdict(
                link: _link!,
                mine: _cut == 'noshow' ? 1 : sim.score0,
                theirs: _cut == 'noshow' ? 0 : sim.score1,
                reason: _cut!,
              ),
            ),
        ],
      ),
    );
  }

  /// Kontrol ettiğin oyuncu: yüz, numara, isim ve dayanıklılık.
  /// Bir oyuncunun joystick + tuş şeridi ([team] 0: alttaki, 1: üstteki).
  /// Yatayda tuş kümesi sahanın yanındaki boşluğa sığacak kadar küçülür:
  /// tuşlar panoları ve sahayı kapatmaz.
  /// Yatayda çentik sağdaysa tuş yazısı altında kalmasın.
  double get _notchGap => min(14.0, MediaQuery.paddingOf(context).right);

  Widget _fitSide(bool land, Widget cluster) {
    if (!land) return cluster;
    // Yatayda tuşlar sahanın yanındaki boşluğu doldurana kadar büyür (küçük kalmasın).
    final side = landSideWidth(context) - 24 - _notchGap;
    return SizedBox(width: side, child: FittedBox(fit: BoxFit.contain, alignment: Alignment.bottomRight, child: cluster));
  }

  Widget _controls(_Pad pad, int team, {required double height, required double inset}) {
    // Penaltıda: atan ŞUT'u, kaleci ATLA'yı (KAP) kullanır.
    final penOn = sim.pens && sim.penAiming;
    final keeperPen = penOn && sim.penTeam != team;
    final mine = penOn ? sim.penTeam == team : sim.owner?.team == team;
    final land = _land;
    return Container(
      height: height + inset,
      padding: EdgeInsets.fromLTRB(land ? 20 : 12, 10, land ? 20 + _notchGap : 12, 8 + inset),
      decoration: BoxDecoration(
        gradient: land
            ? null
            : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0x99000000)]),
      ),
      child: LayoutBuilder(builder: (_, c) => _narrow(land, c, Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Joystick: sabit merkez, sol bölgenin herhangi bir yerinden sürüklenir.
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final center = Offset(min(land ? 96 : 66, box.maxWidth / 2), box.maxHeight / 2);
                final sc = JoySettings.scale;
                void update(Offset local) {
                  if (pad.anchor != null) pad.anchor = JoySettings.follow(pad.anchor!, local, 44 * sc);
                  final v = JoySettings.vector(local - (pad.anchor ?? center), 44 * sc);
                  setState(() => pad.joy = v);
                }
                void end(PointerEvent e) {
                  if (e.pointer != pad.pointer) return;
                  setState(() {
                    pad.pointer = null;
                    pad.anchor = null;
                    pad.joy = Offset.zero;
                  });
                }
                // Ham dokunuş: sürükleme eşiği beklenmez, parmak değdiği an oyuncu döner.
                return Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) {
                    // En son değen parmak joystick'i alır: önceki parmağın kalkışı
                    // kaçırıldıysa (ör. ekran yeniden kurulurken) joystick takılı kalmaz.
                    if (pad.pointer == e.pointer) return;
                    pad.pointer = e.pointer;
                    pad.anchor = JoySettings.floating ? e.localPosition : center;
                    update(e.localPosition);
                  },
                  onPointerMove: (e) {
                    if (e.pointer == pad.pointer) update(e.localPosition);
                  },
                  onPointerUp: end,
                  onPointerCancel: end,
                  child: CustomPaint(size: Size.infinite, painter: _JoyPainter(center, pad.joy, scale: sc)),
                );
              },
            ),
          ),
          // Konsol düzeni: büyük ŞUT sağ altta, KAP yanında; PAS ve KOŞ üstte yay çizer.
          _fitSide(
            land,
            // Oyuncunun tuş boyutu ayarı (sağ alttan büyür/küçülür).
            Transform.scale(
            scale: JoySettings.buttons,
            alignment: Alignment.bottomRight,
            child: SizedBox(
            width: 212,
            height: 186,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: _HoldBtn(
                    label: L('ŞUT'),
                    sprite: widget.pitch == PitchStyle.water ? 'volley' : 'ball',
                    size: 100,
                    ramp: rampGold,
                    barRamp: rampRed,
                    dim: !mine,
                    charge: pad.charge ?? 0,
                    onDown: () => setState(() => pad.charge = 0),
                    onUp: () => setState(() {
                      if (pad.charge != null) pad.release = max(0.15, pad.charge!);
                      pad.charge = null;
                    }),
                  ),
                ),
                Positioned(
                  right: 108,
                  bottom: 0,
                  child: _HoldBtn(
                    label: keeperPen ? L('ATLA') : (mine && !penOn ? L('ÇALIM') : L('KAP')),
                    sprite: mine && !penOn ? 'bolt' : 'shield',
                    size: 88,
                    ramp: rampRed,
                    dim: keeperPen ? false : (penOn || (!mine && sim.owner == null)),
                    onDown: () => pad.tackle = true,
                    onUp: () {},
                  ),
                ),
                // Yatayda çentik sağdaysa PAS onun altında kalmaz: içeri kayar.
                Positioned(
                  right: land && _notchGap > 0 ? 30 : 4,
                  bottom: 100,
                  child: _HoldBtn(
                    // Top rakipteyken aynı tuş oyuncu değiştirir.
                    label: !mine && sim.canSwitch(team) ? L('DEĞİŞTİR') : L('PAS'),
                    sprite: 'swap',
                    size: 66,
                    ramp: rampBlue,
                    dim: !mine && !sim.canSwitch(team),
                    onDown: () => pad.pass = true,
                    onUp: () {},
                  ),
                ),
                Positioned(
                  right: land && _notchGap > 0 ? 97 : 90,
                  bottom: 86,
                  child: _HoldBtn(
                    label: widget.pitch == PitchStyle.water ? L('YÜZ') : L('KOŞ'),
                    sprite: 'bolt',
                    size: 62,
                    ramp: rampGreen,
                    charge: (team == 0 ? sim.stamina : sim.stamina1),
                    barRamp: rampGreen,
                    onDown: () => setState(() => pad.sprint = true),
                    onUp: () => setState(() => pad.sprint = false),
                  ),
                ),
              ],
            ),
          ),
          ),
          ),
        ],
      ))),
    );
  }

  /// Serbest vuruşta vuruş seçimi: plase, sert, aşırtma.
  Widget _freeKinds() => Positioned(
    left: _land ? 0 : 12,
    right: _land ? 0 : 12,
    bottom: _land ? 6 : 210,
    child: Center(
      child: SizedBox(
        width: _land ? 204 : 216,
        child: Row(
          children: [
            for (final k in FreeKind.values)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: sim.fkKind[0] == k,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() {
                      sim.fkKind[0] = k;
                      _inputDirty = true;
                    }),
                    child: Padding(
                      // Tuş küçük görünür, dokunma alanı parmağa yeter.
                      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
                      child: CustomPaint(
                        painter: PixelPanelPainter(2, sim.fkKind[0] == k ? const Color(0xFFE6B53A) : const Color(0xE61A1428), sim.fkKind[0] == k ? rampGold : rampSteel, thin: true),
                        child: SizedBox(
                          height: 30,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(L(k.label), style: TextStyle(fontFamily: pixelFont, fontSize: 12, color: sim.fkKind[0] == k ? const Color(0xFF2A1C00) : Colors.white)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  /// Dar telefonda joystick ile tuşlar birlikte küçülür (kenardan taşmaz).
  Widget _narrow(bool land, BoxConstraints c, Widget row) {
    const need = 336.0;
    if (land || c.maxWidth >= need) return row;
    return FittedBox(fit: BoxFit.contain, alignment: Alignment.bottomCenter, child: SizedBox(width: need, height: c.maxHeight * need / c.maxWidth, child: row));
  }

  bool _land = false;

  /// Küçük kart: yüz, numara, ad, reyting; altında özellikler ve ince kondisyon çubuğu.
  Widget _controlledChip() {
    final c = sim.controlled();
    final hasBall = sim.owner == c;
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 3, 8, 3),
      decoration: BoxDecoration(
        color: const Color(0xD90D0D11),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: hasBall ? _goldLight : const Color(0x33FFFFFF), width: hasBall ? 1.6 : 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 22,
            height: 22,
            padding: const EdgeInsets.all(1),
            decoration: BoxDecoration(color: widget.me.color.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(6)),
            child: PixelFaceIcon(c.item?.name, size: 20),
          ),
          const SizedBox(width: 5),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(color: _gold, borderRadius: BorderRadius.circular(3)),
                    child: Text(
                      '${c.number}',
                      style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 9, fontWeight: FontWeight.w900, color: Color(0xFF15110A)),
                    ),
                  ),
                  const SizedBox(width: 4),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 90),
                    // Uzun ad kesilmez, küçülür.
                    child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(
                      c.item?.name ?? '—',
                      maxLines: 1,
                      style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 11, height: 1.2, fontWeight: FontWeight.w900, color: Colors.white),
                    )),
                  ),
                  if (c.rating != null) ...[const SizedBox(width: 4), RatingBadge(c.item, size: 9)],
                ],
              ),
              if (c.rating != null)
                Text(
                  c.rating!.line,
                  style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 8, height: 1.3, fontWeight: FontWeight.w800, color: Color(0xCCFFFFFF)),
                ),
              const SizedBox(height: 2),
              SizedBox(
                width: 70,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: sim.stamina,
                    minHeight: 2,
                    color: const Color(0xFF2FBF86),
                    backgroundColor: const Color(0x22FFFFFF),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _scoreboard() {
    final last = sim.goals.isEmpty ? null : sim.goals.last;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TvScore(
        me: widget.me,
        rival: widget.rival,
        a: '${sim.score0}',
        b: '${sim.score1}',
        clock: sim.over ? L('MS') : sim.minuteText,
        hot: !sim.over && sim.minute >= widget.pitch.minutes * 0.94,
        crests: _myChar == null || _rivalChar == null ? null : (CharacterAvatar(_myChar, size: 28, aura: false), CharacterAvatar(_rivalChar, size: 28, aura: false)),
        note: [
          // Su topunda kalan hücum süresi (gerçek saniye) yazar.
          if (_attackShown) '${L('HÜCUM')} ${(max(0.0, sim.attackLeft) / _pace).ceil()}',
          // Gösterilen ek süre, yarı bitene kadar skorun altında kalır.
          if (sim.addedMinutes > 0 && !sim.over) "${L('EK SÜRE')} +${sim.addedMinutes}'",
          if (last != null) '${Lb(last.name)} ${last.when}',
        ].fold<String?>(null, (a, x) => a == null ? x : '$a  •  $x'),
      ),
    );
  }

  /// Dikeyde skorun altına golcü satırı açılınca altındakiler iner.
  double get _scorerLine => sim.goals.isEmpty && !_attackShown && sim.addedMinutes == 0 ? 0 : 28;
  bool get _attackShown => widget.pitch == PitchStyle.water && !sim.pens && !sim.over;

  /// Yazı ([a] istenen yer) skor/oyuncu kartı ile tuşların arasında kalır.
  double _bannerSpot(double a, bool big) {
    final pad = MediaQuery.paddingOf(context);
    final h = MediaQuery.sizeOf(context).height - pad.vertical, own = big ? 72.0 : 46.0;
    if (widget.twoPlayer || h < own + 100) return a;
    double at(double top) => 2 * top / (h - own) - 1;
    final lo = at(_land ? 98 : 142 + _scorerLine), hi = _land ? 1.0 : at(h - 218 - own);
    return hi <= lo ? lo : a.clamp(lo, hi);
  }

  Widget _bannerView() {
    final k = (sim.bannerT / sim.bannerMax).clamp(0.0, 1.0);
    final appear = ((1 - k) < 0.15 ? (1 - k) / 0.15 : (k < 0.15 ? k / 0.15 : 1.0)).clamp(0.0, 1.0);
    final big = sim.bigBanner;
    final tint = sim.goals.isNotEmpty && sim.goals.last.team == 1 ? widget.rival.color : _gold;
    final ink = big && tint.computeLuminance() > 0.4 ? const Color(0xFF15110A) : Colors.white;
    // Penaltıda küçük yazı, yatayda en altta: oyuncuları ve sahayı kapatmasın.
    final small = sim.pens && !sim.pensDone && !big;
    // Rakip atarken senin kalen aşağıdadır; yazı kaleciyi örtmesin diye yukarı çıkar.
    final penSpot = sim.penTeam == 1 ? -0.28 : 0.36;
    return Align(
      alignment: Alignment(0, _bannerSpot(sim.pens && !sim.pensDone ? (_land ? (small ? 1.0 : 0.9) : penSpot) : (_replay.sinceGoal >= 0 ? (_land ? 0.82 : 0.4) : (big ? -0.15 : (_land ? -0.5 : -0.6))), big)),
      child: IgnorePointer(
        child: Opacity(
          opacity: appear,
          child: Transform.scale(
            scale: 0.8 + 0.2 * appear,
            child: Container(
              width: big ? double.infinity : null,
              padding: EdgeInsets.symmetric(horizontal: big ? 22 : (small ? 9 : 16), vertical: big ? 6 : (small ? 2 : 5)),
              decoration: BoxDecoration(
                gradient: big ? LinearGradient(colors: [Colors.transparent, tint.withValues(alpha: 0.92), Colors.transparent]) : null,
                color: big ? null : const Color(0xCC000000),
                borderRadius: big ? null : BorderRadius.circular(small ? 8 : 14),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                    // İtalik ilk harf kesilmesin diye iki yanda boşluk.
                    big ? ' ${L(sim.banner!)} ' : L(sim.banner!),
                    style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                      fontSize: big ? (sim.pens ? 34 : 40) : (small ? 11 : 17),
                      height: small ? 1.25 : null,
                      fontWeight: FontWeight.w900,
                      fontStyle: big ? FontStyle.italic : null,
                      letterSpacing: big ? 3 : 1,
                      color: big ? ink : _goldLight,
                    ),
                  ),
                  ),
                  if (sim.bannerSub != null)
                    Text(
                      Lb(sim.bannerSub!),
                      style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: big ? 15 : (small ? 9 : 12), height: small ? 1.25 : null, fontWeight: FontWeight.w800, color: big ? ink : Colors.white),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Emote paketi tarzı piksel tuşlar: seçili olan altın, diğerleri çelik.
  Widget _penZoomChip() {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (final z in const [1.0, 2.0, 3.0])
        Padding(
          padding: const EdgeInsets.only(left: 6),
          child: PixelButton(
            label: z == 1 ? L('NORMAL') : '${z.toInt()}X',
            onTap: () => setState(() => sim.penZoom = z),
            ramp: sim.penZoom == z ? rampGold : rampSteel,
            // Yatayda küçük: duraklat tuşuna, tabelaya ve emoji tuşuna değmez.
            width: _land ? (z == 1 ? 80 : 46) : (z == 1 ? 96 : 58),
            height: _land ? 36 : 44,
            fontSize: _land ? 13 : 15,
          ),
        ),
    ]);
  }

  static TextStyle _tv(double size, Color c, [FontWeight w = FontWeight.w900]) =>
      TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: size, fontWeight: w, color: c);

  /// Skorbordun yerinde ince şerit: takımlar, altında küçük bilgi satırı.
  /// Sahayı ve oyuncuları kapatmaz.
  Widget _topStrip(String line, {String mid = 'VS'}) => SafeArea(
    child: Align(
      alignment: Alignment.topCenter,
      child: Container(
        margin: const EdgeInsets.fromLTRB(56, 6, 56, 0),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        constraints: const BoxConstraints(maxWidth: 340),
        decoration: BoxDecoration(color: const Color(0xCC101318), borderRadius: BorderRadius.circular(12)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(width: 5, height: 18, color: widget.me.color),
                const SizedBox(width: 8),
                Expanded(child: Text(widget.me.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _tv(15, Colors.white))),
                Text(mid, style: TextStyle(fontFamily: pixelFont, fontSize: mid == 'VS' ? 14 : 22, height: 1, fontWeight: FontWeight.w900, color: _goldLight)),
                Expanded(child: Text(widget.rival.name, textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis, style: _tv(15, Colors.white))),
                const SizedBox(width: 8),
                Container(width: 5, height: 18, color: widget.rival.color),
              ],
            ),
            Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: _tv(11, const Color(0xBBFFFFFF), FontWeight.w700)),
          ],
        ),
      ),
    ),
  );

  /// Takımlar sahaya çıkarken: maçın adı ve hava durumu.
  Widget _walkView() {
    final weather = widget.pitch != PitchStyle.grass || !JoySettings.effects ? null : switch (sim.weather) {
      MatchWeather.clear => L('Hava açık'),
      MatchWeather.rain => L('Yağmurlu'),
      MatchWeather.snow => L('Karlı'),
    };
    return _topStrip([(widget.tournament == null ? null : trUpper(widget.tournament!)) ?? switch (widget.pitch) {
      PitchStyle.grass => L('HALISAHA DERBİSİ'),
      PitchStyle.ice => L('BUZ DERBİSİ'),
      PitchStyle.court => L('SALON DERBİSİ'),
      PitchStyle.water => L('HAVUZ DERBİSİ'),
    }, ?weather].join('  •  '));
  }

  /// Ağır çekim tekrar: sinema bantları, "TEKRAR" etiketi ve golcü.
  Widget _replayView() {
    final g = sim.goals.isEmpty ? null : sim.goals.last;
    final pad = MediaQuery.paddingOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _skip,
      child: Column(
        children: [
          Container(
            height: 52 + pad.top, // kapat ve duraklat tuşları bandın içinde kalır
            color: const Color(0xFF07080A),
            padding: EdgeInsets.only(top: pad.top),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Opacity(opacity: (sim.fx * 2).floor().isEven ? 1 : 0.25, child: Container(width: 10, height: 10, decoration: const BoxDecoration(color: Color(0xFFE5342E), shape: BoxShape.circle))),
                const SizedBox(width: 8),
                Text(L('TEKRAR'), style: _tv(15, Colors.white).copyWith(letterSpacing: 3)),
              ],
            ),
          ),
          const Spacer(),
          // Golcü alt bandın içinde yazar: görüntünün üstüne binmez.
          Container(
            height: (_land ? 40 : 64) + pad.bottom,
            color: const Color(0xFF07080A),
            padding: EdgeInsets.fromLTRB(16 + pad.left, 0, 16 + pad.right, pad.bottom),
            child: Row(
              children: [
                if (g != null) ...[
                  Container(width: 5, height: 26, color: g.team == 0 ? widget.me.color : widget.rival.color),
                  const SizedBox(width: 8),
                  if (sim.star != null) ...[PixelFaceIcon(sim.star!.item?.name, size: 30), const SizedBox(width: 8)],
                  Expanded(child: Text('${Lb(g.name)}  ${g.when}', maxLines: 1, overflow: TextOverflow.ellipsis, style: _tv(15, Colors.white))),
                ] else
                  const Spacer(),
                if (_canSkip) Text(L('Geçmek için dokun'), style: _tv(12, const Color(0xAAFFFFFF), FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Başlamadan önce: oyuncuların adları sahada yazar (bkz. [_ShowPaint.names]),
  /// geri sayım üstteki şeridin ortasındadır.
  Widget _introView() => _topStrip(
    Lf('Diziliş {0} / {1}', {'0': widget.me.formation.id, '1': widget.rival.formation.id}),
    mid: '${(sim.intro / (_introSeconds - _walkSeconds) * 3).ceil().clamp(1, 3)}',
  );

  Widget _endView() {
    final (w0, w1) = sim.result;
    final r = w0 > w1 ? L('GALİBİYET') : (w0 < w1 ? L('MAĞLUBİYET') : L('BERABERLİK'));
    final total = sim.poss[0] + sim.poss[1];
    final p0 = total == 0 ? 50 : (sim.poss[0] / total * 100).round();
    int passPct(int t) => sim.passes[t] == 0 ? 0 : (sim.passOk[t] / sim.passes[t] * 100).round();
    final best = sim.mvpPlayer();
    return Container(
      color: const Color(0xF6120319),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
          child: Column(
            children: [
              TvFullTime(
                title: L('MAÇ SONU'),
                sub: sim.pensDone ? Lf('Penaltılar {0} - {1}', {'0': sim.penGoals[0], '1': sim.penGoals[1]}) : (sim.extra ? L('Uzatmalar sonunda') : null),
                me: widget.me,
                rival: widget.rival,
                a: sim.score0,
                b: sim.score1,
                goals: [for (final g in sim.goals) (g.team, '${Lb(g.name)} ${g.when}')],
                stats: [
                  ('Topla oynama', p0, 100 - p0, '%'),
                  ('Şut', sim.shots[0], sim.shots[1], ''),
                  ('İsabetli şut', sim.onTarget[0], sim.onTarget[1], ''),
                  ('Kurtarış', sim.saves[0], sim.saves[1], ''),
                  ('Pas', sim.passes[0], sim.passes[1], ''),
                  ('İsabetli pas', passPct(0), passPct(1), '%'),
                  ('Faul', sim.fouls[0], sim.fouls[1], ''),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                r,
                style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 18, letterSpacing: 3, fontWeight: FontWeight.w900, color: _goldLight),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Tv.plum,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: Color.lerp(best.team == 0 ? widget.me.color : widget.rival.color, Colors.black, 0.45), borderRadius: BorderRadius.circular(12)),
                      child: PixelFaceIcon(best.item?.name, size: 52),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            const Icon(Icons.star_rounded, color: _gold, size: 18),
                            const SizedBox(width: 4),
                            Flexible(child: Text(L('MAÇIN ADAMI'), style: _tv(12, _gold).copyWith(letterSpacing: 2))),
                          ]),
                          Text(best.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: _tv(19, Colors.white)),
                          Text(
                            '${best.team == 0 ? widget.me.name : widget.rival.name}${sim.goalsOf(best) > 0 ? '  •  ${Lf('{0} gol', {'0': '${sim.goalsOf(best)}'})}' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _tv(13, Colors.white70, FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    RatingBadge(best.item),
                  ],
                ),
              ),
              if (widget.me.items.any((i) => Rating.of(i)?.season ?? false)) ...[
                const SizedBox(height: 12),
                Text(
                  Lf('Reytingler: {0} sezonu · bırakanlar zirve dönemi', {'0': ratingSeason}),
                  textAlign: TextAlign.center,
                  style: _tv(12, const Color(0x99FFFFFF), FontWeight.w700),
                ),
              ],
              const SizedBox(height: 24),
              if (widget.tournament != null)
                PixelButton(label: L('DEVAM'), onTap: () => Navigator.pop(context, sim.result))
              else ...[
                if (widget.link == null)
                  PixelButton(label: L('RÖVANŞ'), onTap: _restart)
                else
                  _rematchButton(widget.link!),
                const SizedBox(height: 8),
                PixelButton(label: L('KAPAT'), onTap: () => Navigator.pop(context, sim.result), ramp: rampViolet, height: 46, fontSize: 15),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Sahanın ekrana yerleşimi: dik ya da yan ekran, üst/alt boşluklar.
class _Frame {
  const _Frame({required this.land, required this.top, required this.bottom});
  final bool land;
  final double top, bottom;

  /// Ölçek ve sahanın sol üst köşesinin ekrandaki yeri.
  (double, Offset) geom(Size size) {
    final h = size.height - top - bottom;
    final (fw, fh) = land ? (kH, kW) : (kW, kH);
    final scale = min(size.width / (fw + 5.6), h / (fh + 5.6));
    return (scale, Offset((size.width - fw * scale) / 2, top + (h - fh * scale) / 2));
  }

  /// Saha noktası → ekran. Yan ekranda oyuncular dik kalır, yalnız konumlar döner.
  Offset at(Offset o, double scale, Offset p) => land ? o + Offset(kH - p.dy, p.dx) * scale : o + p * scale;

  Offset toPitch(Size size, Offset s) {
    final (scale, o) = geom(size);
    final q = (s - o) / scale;
    return land ? Offset(q.dy, kH - q.dx) : q;
  }
}

/// Bir oyuncunun joystick ve tuş durumu.
class _Pad {
  Offset joy = Offset.zero;
  Offset? anchor; // hareketli joystickte parmağın ilk dokunduğu yer
  int? pointer;
  bool pass = false, tackle = false, sprint = false;
  double? charge; // ŞUT basılıyken 0..1
  double? release;
}

/// Emote paketiyle aynı piksel dilinde, basılı tutulabilen düğme:
/// kademeli piksel köşeler, sol üstten ışık, alt gölge, içinde piksel ikon
/// ve [charge] varsa altta bloklardan oluşan dolum çubuğu.
class _HoldBtn extends StatefulWidget {
  const _HoldBtn({
    required this.label,
    required this.sprite,
    required this.size,
    required this.ramp,
    required this.onDown,
    required this.onUp,
    this.charge,
    this.barRamp = rampGold,
    this.dim = false,
  });

  /// Şu an işe yaramıyorsa soluk görünür (yine de basılabilir).
  final bool dim;
  final String label;
  final String sprite;
  final double size;
  final List<Color> ramp;
  final double? charge;
  final List<Color> barRamp;
  final VoidCallback onDown, onUp;

  @override
  State<_HoldBtn> createState() => _HoldBtnState();
}

class _HoldBtnState extends State<_HoldBtn> {
  bool _down = false;

  void _set(bool v) {
    if (_down == v) return;
    setState(() => _down = v);
    v ? widget.onDown() : widget.onUp();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final u = s / 16; // piksel birimi
    final full = (widget.charge ?? 0) >= 0.999;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: widget.dim ? 0.45 : 1,
        child: SizedBox(
          width: s,
          height: s + u,
          child: Stack(
            children: [
              Positioned.fill(child: CustomPaint(painter: _RoundBtnPainter(widget.ramp, _down, widget.charge, widget.barRamp, full))),
              Positioned(
                left: 0,
                right: 0,
                top: (_down ? u : 0) + s * 0.2,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Sprite(widget.sprite, size: s * 0.36, cells: 16),
                    SizedBox(height: u * 0.4),
                    // Uzun yazı (DEĞİŞTİR) tuşa sığacak kadar küçülür.
                    SizedBox(
                      width: s * 0.72,
                      child: FittedBox(fit: BoxFit.scaleDown, child: Text(
                        widget.label,
                        style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                          fontWeight: FontWeight.w900,
                          fontSize: max(11.0, s * 0.14),
                          letterSpacing: widget.label.length > 7 ? 0 : 1.5,
                          color: widget.ramp[5],
                          shadows: [Shadow(color: widget.ramp[0], offset: Offset(u * 0.5, u * 0.5))],
                        ),
                      )),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Yuvarlak piksel tuş (konsol tarzı): koyu dış hat, ışıklı üst, dolum
/// halkası (ŞUT gücü, KOŞ dayanıklılığı) tuşun çevresinde bloklar halinde.
class _RoundBtnPainter extends CustomPainter {
  _RoundBtnPainter(this.ramp, this.down, this.charge, this.barRamp, this.full);
  final List<Color> ramp, barRamp;
  final bool down, full;
  final double? charge;

  void _disc(Canvas c, Offset o, double r, double u, Color col) {
    final p = Paint()..color = col;
    final n = (r / u).round();
    for (var y = -n; y < n; y++) {
      final yy = y + 0.5;
      final w = sqrt(max(0, n * n - yy * yy)).round();
      c.drawRect(Rect.fromLTWH(o.dx - w * u, o.dy + y * u, w * 2 * u + 0.5, u + 0.5), p);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (tusCiz(canvas, size, ramp, basili: down, dolum: charge, dolu: full ? barRamp[5] : barRamp[4])) return;
    final u = (size.width / 30).clamp(1.5, 4.0);
    final r = size.width / 2 - u * 2;
    final c = Offset(size.width / 2, size.width / 2 + (down ? u : 0));
    if (!down) _disc(canvas, c + Offset(0, u * 1.5), r, u, const Color(0x88000000));
    _disc(canvas, c, r, u, const Color(0xFF0B0A0E));
    _disc(canvas, c, r - u, u, ramp[1]);
    _disc(canvas, c - Offset(0, u * 0.6), r - u * 2, u, down ? ramp[2] : ramp[3]);
    _disc(canvas, c + Offset(0, r * 0.35), r * 0.55, u, down ? ramp[1] : ramp[2]);
    _disc(canvas, c - Offset(r * 0.42, r * 0.5), r * 0.16, u, ramp[5]);
    // Dolum halkası
    if (charge != null) {
      const n = 20;
      final filled = (charge! * n).floor();
      for (var i = 0; i < n; i++) {
        final a = -pi / 2 + i / n * 2 * pi;
        final at = c + Offset(cos(a), sin(a)) * (r + u * 0.3);
        final on = i < filled;
        canvas.drawRect(Rect.fromCenter(center: at, width: u * 2.2, height: u * 2.2), Paint()..color = const Color(0xFF0B0A0E));
        canvas.drawRect(
          Rect.fromCenter(center: at, width: u * 1.4, height: u * 1.4),
          Paint()..color = on ? (full ? barRamp[5] : barRamp[4]) : const Color(0xFF2A2931),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_RoundBtnPainter o) => o.down != down || o.charge != charge || o.full != full || o.ramp != ramp;
}

class _JoyPainter extends CustomPainter {
  _JoyPainter(this.origin, this.joy, {this.scale = 1});
  final Offset? origin;
  final Offset joy;
  final double scale;

  /// Piksel daire: [r] birim yarıçaplı, [u] piksel boyu.
  static void _disc(Canvas c, Offset o, int r, double u, Color col, {bool ring = false}) {
    final p = Paint()..color = col;
    for (var y = -r; y < r; y++) {
      final yy = y + 0.5;
      final w = sqrt(max(0, r * r - yy * yy));
      final x0 = (-w).round(), x1 = w.round();
      if (ring) {
        final inner = sqrt(max(0, (r - 1.4) * (r - 1.4) - yy * yy)).round();
        c.drawRect(Rect.fromLTWH(o.dx + x0 * u, o.dy + y * u, (-inner - x0) * u + .5, u + .5), p);
        c.drawRect(Rect.fromLTWH(o.dx + inner * u, o.dy + y * u, (x1 - inner) * u + .5, u + .5), p);
      } else {
        c.drawRect(Rect.fromLTWH(o.dx + x0 * u, o.dy + y * u, (x1 - x0) * u + .5, u + .5), p);
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final u = 5.0 * scale;
    final raw = origin ?? Offset(70, size.height / 2);
    final o = Offset((raw.dx / u).roundToDouble() * u, (raw.dy / u).roundToDouble() * u);
    if (joystickCiz(canvas, o, 12 * u, o + joy * 40 * scale)) return;
    _disc(canvas, o, 12, u, const Color(0x44000000));
    _disc(canvas, o, 12, u, const Color(0xCC0B0A0E), ring: true);
    _disc(canvas, o, 11, u, const Color(0x55FFE9A8), ring: true);
    // Yön çentikleri
    final tick = Paint()..color = const Color(0x99FFE9A8);
    for (final d in const [Offset(0, -1), Offset(1, 0), Offset(0, 1), Offset(-1, 0)]) {
      final c = o + d * 8.5 * u;
      canvas.drawRect(Rect.fromCenter(center: c, width: u * 2, height: u * 2), tick);
    }
    // Topuz ızgaraya oturtulmaz: parmağı pürüzsüz izler.
    final k = o + joy * 40 * scale;
    _disc(canvas, k + Offset(0, u), 6, u, const Color(0x88000000));
    _disc(canvas, k, 6, u, const Color(0xFF0B0A0E));
    _disc(canvas, k, 5, u, rampGold[1]);
    _disc(canvas, k - Offset(u * .5, u * .5), 4, u, rampGold[3]);
    _disc(canvas, k - Offset(u * 1.5, u * 1.5), 2, u, rampGold[5]);
  }

  @override
  bool shouldRepaint(_JoyPainter o) => true;
}

/// Maçta kullanılan top görünümü (maç açılınca seçilen).
BallSkin activeBallSkin = ballSkins.first;

/// Aynı futbol oyunu, farklı dalın zemini ve topuyla.
PitchStyle activePitch = PitchStyle.grass;

/// Havuz kenarının fayans rengi.
const poolDeck = Color(0xFFD5E0E6);

class _PitchPainter extends CustomPainter {
  _PitchPainter(this.sim, this.c0, this.c1, this.kits, this.frame, {this.three = false, this.replay, this.goalT = -1});

  /// Oynayan ağır çekim tekrar ve golden bu yana geçen süre (-1: gol yok).
  final _Replay? replay;
  final double goalT;

  /// 3 boyutlu görünüm (iki kişilik maçta kapalı: karşıda oturana ters gelir).
  final bool three;
  final _Frame frame;
  final _Sim sim;
  final Color c0, c1;
  final List<Kit?> kits;

  static List<(Offset, int)>? _crowd;

  /// Tribündeki seyirciler (bir kez üretilir).
  static List<(Offset, int)> _crowdDots() => _crowd ??= () {
    final r = Random(7);
    final out = <(Offset, int)>[];
    for (var i = 0; i < 1400; i++) {
      final depth = 3.4 + r.nextDouble() * 9;
      final p = switch (r.nextInt(4)) {
        0 => Offset(-12 + r.nextDouble() * (kW + 24), -depth),
        1 => Offset(-12 + r.nextDouble() * (kW + 24), kH + depth),
        2 => Offset(-depth, r.nextDouble() * kH),
        _ => Offset(kW + depth, r.nextDouble() * kH),
      };
      out.add((p, r.nextInt(10)));
    }
    return out;
  }();

  static ui.Picture? _staticPic;
  static String? _staticKey;

  void _drawStatic(Canvas canvas, double scale) {
    Offset at(Offset p) => p * scale;
    // Tribün
    canvas.drawRect(
      Rect.fromPoints(at(const Offset(-13, -13)), at(const Offset(kW + 13, kH + 13))),
      Paint()..color = const Color(0xFF15181E),
    );
    final groups = List.generate(4, (_) => <Offset>[]);
    for (final (p, k) in _crowdDots()) {
      groups[k < 3 ? 0 : (k < 6 ? 1 : (k < 8 ? 2 : 3))].add(at(p));
    }
    final cols = [c0, c1, const Color(0xFFDADDE3), const Color(0xFF4A505C)];
    for (var g = 0; g < 4; g++) {
      canvas.drawPoints(
        PointMode.points,
        groups[g],
        Paint()
          ..color = cols[g].withValues(alpha: 0.8)
          ..strokeWidth = scale * 0.55
          ..strokeCap = StrokeCap.round,
      );
    }

    // Reklam panoları
    final board = Rect.fromPoints(at(const Offset(-2.8, -2.8)), at(const Offset(kW + 2.8, kH + 2.8)));
    canvas.drawRRect(RRect.fromRectAndRadius(board, Radius.circular(scale)), Paint()..color = const Color(0xFF1B1E24));

    _drawGround(canvas, scale);
    _goal(canvas, at, scale, true);
    _goal(canvas, at, scale, false);
  }

  /// Yalnız oyun zemini ve çizgiler (3 boyutta yere serilir).
  void _drawGround(Canvas canvas, double scale) {
    Offset at(Offset p) => p * scale;
    final field = Offset.zero & Size(kW * scale, kH * scale);
    // Çim: biçilmiş şeritler + hafif dama
    final all = Rect.fromPoints(at(const Offset(-1.4, -1.4)), at(const Offset(kW + 1.4, kH + 1.4)));
    // Havuzda su yalnız oyun alanıdır; çevresi kuru, fayanslı kenardır.
    final pool = activePitch == PitchStyle.water, grass = pool ? field : all;
    if (pool) {
      canvas.drawRect(all, Paint()..color = poolDeck);
      final tile = Paint()..color = const Color(0x33506878)..strokeWidth = max(0.6, scale * 0.06);
      for (var x = -1.4; x <= kW + 1.4; x += 1.4) {
        canvas.drawLine(at(Offset(x, -1.4)), at(Offset(x, kH + 1.4)), tile);
      }
      for (var y = -1.4; y <= kH + 1.4; y += 1.4) {
        canvas.drawLine(at(Offset(-1.4, y)), at(Offset(kW + 1.4, y)), tile);
      }
      canvas.drawRect(field.inflate(scale * 0.25), Paint()..color = const Color(0xFF14507C));
    }
    final (base, band) = switch (activePitch) {
      PitchStyle.grass => (const Color(0xFF2B7A3B), const Color(0xFF318A43)),
      PitchStyle.ice => (const Color(0xFFE6F1F8), const Color(0xFFEEF6FB)),
      PitchStyle.court => (const Color(0xFF2F6FB3), const Color(0xFF3577BD)),
      PitchStyle.water => (const Color(0xFF1E88C8), const Color(0xFF2696D6)),
    };
    canvas.drawRect(grass, Paint()..color = base);
    for (var i = 0; i < 12; i += 2) {
      canvas.drawRect(
        Rect.fromLTRB(grass.left, field.top + field.height * i / 12, grass.right, field.top + field.height * (i + 1) / 12),
        Paint()..color = band,
      );
    }
    if (activePitch == PitchStyle.court) {
      // Hentbol: turuncu oyun alanı, kale önünde 6 m alanı
      canvas.drawRect(field, Paint()..color = const Color(0xFFE8873A));
      for (final top in [true, false]) {
        final c = at(Offset(kW / 2, top ? 0 : kH));
        canvas.drawArc(Rect.fromCircle(center: c, radius: 9 * scale), top ? 0 : pi, pi, true, Paint()..color = const Color(0xFF2F6FB3));
      }
    }
    if (activePitch == PitchStyle.water) {
      // Havuz: kulvar halatları ve dalgacıklar
      final r = Random(3);
      for (var i = 0; i < 90; i++) {
        final p = Offset(grass.left + r.nextDouble() * grass.width, grass.top + r.nextDouble() * grass.height);
        canvas.drawArc(Rect.fromCenter(center: p, width: scale * 2, height: scale * 0.8), pi * 1.1, pi * 0.8, false, Paint()..color = const Color(0x33FFFFFF)..style = PaintingStyle.stroke..strokeWidth = 1);
      }
      for (final x in [0.0, kW]) {
        for (var y = 0.0; y < kH; y += 1.2) {
          canvas.drawCircle(at(Offset(x, y)), scale * 0.35, Paint()..color = (y ~/ 1.2).isEven ? const Color(0xFFFFD23F) : const Color(0xFFD7262E));
        }
      }
    }
    if (activePitch == PitchStyle.ice) {
      // Buz: kırmızı orta çizgi, mavi çizgiler
      canvas.drawLine(at(const Offset(0, kH / 2)), at(const Offset(kW, kH / 2)), Paint()..color = const Color(0xFFD7262E)..strokeWidth = scale * 0.6);
      for (final y in [kH / 3, kH * 2 / 3]) {
        canvas.drawLine(at(Offset(0, y)), at(Offset(kW, y)), Paint()..color = const Color(0xFF1F5FD1)..strokeWidth = scale * 0.6);
      }
    }
    for (var j = 0; j < 8; j += 2) {
      canvas.drawRect(
        Rect.fromLTWH(field.left + field.width * j / 8, field.top, field.width / 8, field.height),
        Paint()..color = const Color(0x0DFFFFFF),
      );
    }

    if (activePitch == PitchStyle.grass) {
      turf(canvas, grass, scale, n: 700);
      // Kale önü ve orta nokta: maç boyunca aşınmış çim
      for (final (c, w, h) in [(const Offset(kW / 2, 2.2), 7.0, 3.0), (const Offset(kW / 2, kH - 2.2), 7.0, 3.0), (const Offset(kW / 2, kH / 2), 4.0, 2.6)]) {
        final r = Rect.fromCenter(center: at(c), width: w * scale, height: h * scale);
        canvas.drawOval(r, Paint()..shader = const RadialGradient(colors: [Color(0x55A08A4E), Color(0x00A08A4E)]).createShader(r));
      }
    }

    // Çizgiler
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.5, scale * 0.18)
      ..color = activePitch == PitchStyle.ice ? const Color(0xAAD7262E) : const Color(0xE6FFFFFF);
    final dot = Paint()..color = Colors.white;
    if (activePitch == PitchStyle.water) {
      // Su topu: saha çizgisi yok; 2 m (kırmızı) ve 5 m (sarı) işaretleri, orta çizgi beyaz şamandıra
      for (final (y, col) in [(5.2, const Color(0xFFD7262E)), (kPenSpot, const Color(0xFFFFD23F)), (kH / 2, Colors.white), (kH - kPenSpot, const Color(0xFFFFD23F)), (kH - 5.2, const Color(0xFFD7262E))]) {
        for (final x in [-0.6, kW + 0.6]) {
          canvas.drawCircle(at(Offset(x, y)), scale * 0.6, Paint()..color = col);
        }
      }
      return;
    }
    canvas.drawRect(field, line);
    canvas.drawLine(at(const Offset(0, kH / 2)), at(const Offset(kW, kH / 2)), line);
    canvas.drawCircle(at(const Offset(kW / 2, kH / 2)), kCircle * scale, line);
    canvas.drawCircle(at(const Offset(kW / 2, kH / 2)), scale * 0.3, dot);
    for (final top in [true, false]) {
      final y = top ? 0.0 : kH;
      final dir = top ? 1.0 : -1.0;
      canvas.drawRect(Rect.fromPoints(at(Offset(kW / 2 - kBoxHalf, y)), at(Offset(kW / 2 + kBoxHalf, y + dir * kBoxDepth))), line);
      canvas.drawRect(Rect.fromPoints(at(Offset(kW / 2 - 6, y)), at(Offset(kW / 2 + 6, y + dir * 3.5))), line);
      canvas.drawCircle(at(Offset(kW / 2, y + dir * kPenSpot)), scale * 0.35, dot);
      // Ceza yayı: ceza sahası dışında kalan kısım
      canvas.drawArc(
        Rect.fromCircle(center: at(Offset(kW / 2, y + dir * kPenSpot)), radius: 6 * scale),
        (top ? 0.0 : pi) + asin((kBoxDepth - kPenSpot) / 6),
        pi - 2 * asin((kBoxDepth - kPenSpot) / 6),
        false,
        line,
      );
    }
    for (final c in [const Offset(0, 0), const Offset(kW, 0), const Offset(0, kH), const Offset(kW, kH)]) {
      final start = c.dx == 0 ? (c.dy == 0 ? 0.0 : -pi / 2) : (c.dy == 0 ? pi / 2 : pi);
      canvas.drawArc(Rect.fromCircle(center: at(c), radius: scale * 1.2), start, pi / 2, false, line);
    }
  }

  static ui.Picture? _groundPic;
  static PitchStyle? _groundKey;

  /// Topun ve kalenin yüksekliği, iri başlı oyunculara orantılı görünsün diye
  /// 3 boyutta bu kadar büyütülür (ikisi birlikte: direk üstü yine üst).
  static const _zGain = 2.35;

  void _paint3d(Canvas canvas, Size size) {
    final pen = sim.pens && !sim.pensDone;
    final close = pen && sim.penZoom > 1;
    final goalY = sim.attackGoal(sim.penTeam).dy;
    final goal = goalT >= 0;
    // Tanıtımda sahaya çıkanlara, gol sevincinde golcüye yaklaşır.
    final walk = sim.intro > _introSeconds - _walkSeconds;
    final hero = goal && !pen ? sim.star?.pos ?? sim.ball : (walk ? Offset(kW / 2 - 4, kH / 2) : null);
    var cam = replay != null ? replayCam(size) : sim.rig.broadcast(
      size,
      target: hero ?? (close ? Offset(kW / 2, goalY < kH / 2 ? 5.5 : kH - 7) : sim.ball),
      follow: close || hero != null ? const Offset(1, 1) : const Offset(0.66, 0.72),
      middle: const Offset(kW / 2, kH / 2),
      span: 38,
      landSpan: 76,
      zoom: close ? sim.penZoom * 0.85 : (goal ? 1.75 : (walk ? 1.3 : 1.0)),
      pitch: close ? (size.width > size.height ? 0.5 : 0.64) : (goal ? 0.56 : (walk ? 0.5 : 0.68)),
      speed: close ? 0.05 : 0.07,
    );
    if (replay == null && !pen) cam = sim.rig.cam = sim.fkCam.blend(size, cam, sim);
    final dGoal = min((sim.ball - const Offset(kW / 2, 0)).distance, (sim.ball - const Offset(kW / 2, kH)).distance);
    paintStadium3d(
      canvas,
      size,
      cam,
      c0: c0,
      c1: c1,
      time: sim.fx,
      surface: switch (activePitch) {
        PitchStyle.grass => const Color(0xFF2B7A3B),
        PitchStyle.ice => const Color(0xFFE6F1F8),
        PitchStyle.court => const Color(0xFF2F6FB3),
        PitchStyle.water => poolDeck,
      },
      excite: goal ? 1 : 0,
      show: StadiumShow(
        names: [trUpper(sim.me.name), trUpper(sim.rival.name)],
        score: '${sim.score0} - ${sim.score1}',
        clock: sim.minuteText,
        goalT: goalT,
        scorer: sim.goals.isEmpty ? 0 : sim.goals.last.team,
        tension: (1 - dGoal / 24).clamp(0.0, 1.0),
      ),
      grow: kStadium,
      indoor: activePitch != PitchStyle.grass,
    );
    if (_groundKey != activePitch) {
      final rec = ui.PictureRecorder();
      _drawGround(Canvas(rec), groundRes);
      _groundPic = rec.endRecording();
      _groundKey = activePitch;
    }
    cam.onGround(canvas, () => canvas.drawPicture(_groundPic!));
    if (activePitch == PitchStyle.grass) skids(canvas, cam);

    // Topun izi: havadaki yüksekliğiyle birlikte yerde kalır
    for (var i = 1; i < sim.trail.length; i++) {
      line3d(canvas, cam, sim.trail[i - 1], 0.1, sim.trail[i], 0.1, 0.55 * i / sim.trail.length, Colors.white.withValues(alpha: 0.05 + 0.25 * i / sim.trail.length));
    }
    final pt = sim.passTo;
    if (sim.owner == null && pt != null && pt.team == 0) {
      final d = pt.pos - sim.ball;
      final n = (d.distance / 0.9).floor();
      for (var i = 0; i < n; i += 2) {
        line3d(canvas, cam, sim.ball + d * (i / n), 0.05, sim.ball + d * ((i + 1) / n), 0.05, 0.22, const Color(0xAAFFE9A8));
      }
    }

    final ctrl = sim.ghost || goalT >= 0 || sim.intro > 0 ? null : sim.controlled();
    final list = DepthList(cam);
    sideline(canvas, cam, list);
    _ballSetup(size.width > size.height);
    _held = null;
    for (final p in sim.players) {
      list.add(p.pos, activePitch == PitchStyle.water ? _swimmer(canvas, cam, p, p == ctrl) : _player(canvas, cam, p, p == ctrl));
    }
    _ballSettle(_held);
    for (final top in [true, false]) {
      final y = top ? 0.0 : kH;
      final shake = sim.penNet > 0 && (goalY < kH / 2) == top ? sin(sim.penNet * 30) * 0.4 * sim.penNet : 0.0;
      if (size.width > size.height) {
        // Yandan: arka direk ve ağ oyuncuların arkasında, öndeki direk önünde
        list.add(Offset(kW / 2 - kGoal / 2, y), () => _goal3d(canvas, cam, top, shake));
        list.add(Offset(kW / 2 + kGoal / 2, y), () => line3d(canvas, cam, Offset(kW / 2 + kGoal / 2, y), 0, Offset(kW / 2 + kGoal / 2, y), kBar * _zGain, 0.34, Colors.white));
      } else {
        list.add(Offset(kW / 2, y), () => _goal3d(canvas, cam, top, shake), bias: top ? 0.6 : -0.6);
      }
    }
    // Top: gölge yerde kalır, top yükseldikçe ayrılır
    final bp = Offset(_spot.$1, _spot.$2);
    void ball() => _drawBall(canvas, cam);

    // Yerdeki top oyuncularla derinlik sırasına girer: arkadaki top öndeki
    // oyuncunun üstüne binmez. Havadaki ve penaltıdaki top hep görünür.
    final sorted = !pen && sim.ballZ < 1;
    if (sorted && !walk && _holder == null) list.add(bp, ball);
    list.paint();
    if (sim.intro > 0 && !walk) names(canvas, size, cam.at, cam.scaleAt);
    if (sim.penNet > 0) sim.penNet = max(0.0, sim.penNet - 0.02);
    _penaltyAim(canvas, (p) => cam.at(p, 0.6), cam.scaleAt(sim.attackGoal(sim.penTeam)));
    freeAim(canvas, (p, z) => cam.at(p, z * _zGain), cam.scaleAt(sim.attackGoal(0)));

    if (!sorted && !walk && _holder == null) ball();
    if (JoySettings.effects && replay == null) confetti(canvas, cam);
    sky(canvas, size);
    paintVignette3d(canvas, size);
  }

  void _goal3d(Canvas canvas, Cam3D cam, bool top, double shake) {
    const l = kW / 2 - kGoal / 2, r = kW / 2 + kGoal / 2, h = kBar * _zGain;
    final y = top ? 0.0 : kH, dir = top ? -1.0 : 1.0;
    // Ağ: üstte sığ, altta derin
    final backTop = y + dir * 1.0, backLow = y + dir * (2.6 + shake);
    final net = Paint()
      ..color = const Color(0x77FFFFFF)
      ..strokeWidth = 1;
    void ln(double x1, double y1, double z1, double x2, double y2, double z2) => canvas.drawLine(cam.at(Offset(x1, y1), z1), cam.at(Offset(x2, y2), z2), net);
    for (var i = 0; i <= 12; i++) {
      final x = l + kGoal * i / 12;
      ln(x, y, h, x, backTop, h);
      ln(x, backTop, h, x, backLow, 0);
    }
    for (var i = 0; i <= 6; i++) {
      final t = i / 6, yy = backTop + (backLow - backTop) * (1 - t), z = h * t;
      ln(l, yy, z, r, yy, z);
      for (final x in [l, r]) {
        ln(x, y, z, x, yy, z);
      }
    }
    for (final x in [l, r]) {
      for (final t in [0.35, 0.7]) {
        ln(x, y + (backTop - y) * t, h, x, y + (backLow - y) * t, 0);
      }
    }
    for (final (a, za, b, zb) in [(l, 0.0, l, h), (r, 0.0, r, h), (l, h, r, h)]) {
      line3d(canvas, cam, Offset(a, y), za, Offset(b, y), zb, 0.34, Colors.white);
    }
  }

  /// Ekran noktasını saha koordinatına çevirir (paint ile aynı yerleşim).
  @override
  void paint(Canvas canvas, Size size) {
    if (three) return _paint3d(canvas, size);
    // Yayın kamerası: hafif yakın plan, topu izler, saha dışına taşmaz.
    // Saha tam ekrana sığdırılır ve ortalanır: her yeri her an görünür.
    // Üstte skorbord, altta kontroller için pay bırakılır.
    final (scale, o) = frame.geom(size);
    Offset at(Offset p) => frame.at(o, scale, p);

    // Penaltıda kamera kaleye yaklaşır: top uçuşu ve kaleci atlayışı görünsün.
    final camT = sim.pens && !sim.pensDone && sim.penZoom > 1 ? 1.0 : 0.0;
    sim.penCam += (camT - sim.penCam) * 0.08;
    if ((sim.penCam - camT).abs() < 0.002) sim.penCam = camT;
    final zoomed = sim.penCam > 0.001;
    if (zoomed) {
      // Kamera sabit: penaltı noktası ile kale arası ortada, kale tamamen görünür.
      final gy = sim.attackGoal(sim.penTeam).dy;
      final tw = gy < kH / 2 ? 1.0 : -1.0;
      final focus = at(Offset(kW / 2, gy + tw * 6));
      final e = Curves.easeInOut.transform(sim.penCam);
      final z = 1 + (max(sim.penZoom, 2.0) - 1) * e;
      final c = size.center(Offset.zero) + const Offset(0, -10);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(z);
      canvas.translate(-(c.dx + (focus.dx - c.dx) * e), -(c.dy + (focus.dy - c.dy) * e));
    }

    // Sabit katman (tribün, panolar, çim, çizgiler, kaleler) bir kez çizilip saklanır.
    paintOutside(canvas, size, sim.time);
    paintStadiumShell(canvas, Rect.fromPoints(at(const Offset(-13, -13)), at(const Offset(kW + 13, kH + 13))), scale);
    final key = '$scale|${c0.toARGB32()}|${c1.toARGB32()}|${frame.land}|$activePitch';
    if (_staticKey != key) {
      final rec = ui.PictureRecorder();
      _drawStatic(Canvas(rec), scale);
      _staticPic = rec.endRecording();
      _staticKey = key;
    }
    canvas.save();
    if (frame.land) {
      // Yan ekran: saha 90° döner, kendi kalen solda, hücum sağa.
      canvas.translate(o.dx + kH * scale, o.dy);
      canvas.rotate(pi / 2);
    } else {
      canvas.translate(o.dx, o.dy);
    }
    canvas.drawPicture(_staticPic!);
    canvas.restore();
    _adBoards(canvas, at, scale);

    // Oyuncular: yukarıdakiler önce (derinlik)
    final ctrl = sim.ghost || goalT >= 0 || sim.intro > 0 ? null : sim.controlled();
    double row(Offset p) => frame.land ? p.dx : p.dy; // ekranda aşağısı öndedir
    _ballSetup(frame.land);
    _held = null;
    final draw = <_P, void Function()>{};
    for (final p in sim.players) {
      final flat = flatCam3d(p.pos, at(p.pos), scale * 1.05, land: frame.land);
      draw[p] = activePitch == PitchStyle.water ? _swimmer(canvas, flat, p, p == ctrl) : _player(canvas, flat, p, p == ctrl);
    }
    _ballSettle(_held);
    final bp = Offset(_spot.$1, _spot.$2);
    var ballDrawn = _holder != null;
    var ballDue = !ballDrawn && !(sim.pens && !sim.pensDone) && sim.ballZ < 1;
    final ordered = [...sim.players]..sort((a, b) => row(a.pos).compareTo(row(b.pos)));
    for (final p in ordered) {
      if (ballDue && row(p.pos) > row(bp)) {
        ballDue = false;
        ballDrawn = true;
        _ball(canvas, at, scale, frame.land);
      }
      draw[p]!();
    }

    // Pas çizgisi: topun gittiği arkadaşın
    final pt = sim.passTo;
    if (sim.owner == null && pt != null && pt.team == 0) {
      final a = at(sim.ball), b = at(pt.pos);
      final d = b - a;
      final n = (d.distance / (scale * 0.9)).floor();
      final dash = Paint()
        ..color = const Color(0xAAFFE9A8)
        ..strokeWidth = scale * 0.22
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < n; i += 2) {
        canvas.drawLine(a + d * (i / n), a + d * ((i + 1) / n), dash);
      }
    }

    // Top izi
    for (var i = 1; i < sim.trail.length; i++) {
      canvas.drawLine(
        at(sim.trail[i - 1]),
        at(sim.trail[i]),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.05 + 0.3 * i / sim.trail.length)
          ..strokeWidth = scale * 0.6 * i / sim.trail.length
          ..strokeCap = StrokeCap.round,
      );
    }
    if (sim.penNet > 0) {
      final gy = sim.attackGoal(sim.penTeam).dy;
      final back = gy < kH / 2 ? -1.9 : kH + 1.9;
      final shake = sin(sim.penNet * 30) * 0.25 * sim.penNet;
      canvas.drawRect(
        Rect.fromPoints(at(Offset(kW / 2 - kGoal / 2, gy)), at(Offset(kW / 2 + kGoal / 2, back + shake))),
        Paint()..color = Colors.white.withValues(alpha: 0.45 * sim.penNet),
      );
      sim.penNet = max(0.0, sim.penNet - 0.02);
    }
    _penaltyAim(canvas, at, scale);
    freeAim(canvas, (p, z) => at(p) - Offset(0, z * scale), scale);
    if (!ballDrawn) _ball(canvas, at, scale, frame.land);
    if (sim.intro > 0 && sim.intro <= _introSeconds - _walkSeconds) names(canvas, size, at, (_) => scale * 1.2);
    if (zoomed) canvas.restore();

    // Vinyet
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const RadialGradient(
          radius: 0.9,
          colors: [Color(0x00000000), Color(0x88000000)],
          stops: [0.6, 1],
        ).createShader(Offset.zero & size),
    );
  }

  static final _adText = <String, TextPainter>{};

  /// Gerçek stadyum panosu gibi dönen reklamlar: pano dikey dilimlerden
  /// oluşur, dilimler soldan sağa sırayla dönüp bir sonraki reklamı gösterir.
  /// Kale çizgisinde panolar kalenin iki yanında (arkası boş).
  void _adBoards(Canvas canvas, Offset Function(Offset) at, double scale) {
    const period = 4.0;
    final clock = sim.clock;
    final segs = <(Offset, double, double)>[];
    final side = (kW - kGoal) / 2 - 1.2;
    for (final y in [-2.1, kH + 2.1]) {
      for (final x in [side / 2 + 0.2, kW - side / 2 - 0.2]) {
        segs.add((Offset(x, y), side, 0));
      }
    }
    for (var i = 0; i < 5; i++) {
      segs.add((Offset(-2.1, kH * (i + 0.5) / 5), kH / 5, -pi / 2));
      segs.add((Offset(kW + 2.1, kH * (i + 0.5) / 5), kH / 5, pi / 2));
    }
    for (var s = 0; s < segs.length; s++) {
      final (c, len, rot) = segs[s];
      // Her pano biraz gecikmeli döner: stadyum boyunca dalga gibi.
      final local = clock - s * 0.18;
      final cycle = (local / period).floor();
      final into = local - cycle * period;
      final n = matchAds.length;
      var r = rot;
      if (frame.land) {
        r += pi / 2;
        if ((r - pi).abs() < 0.01) r = 0; // yazı ters durmasın
      }
      _board(canvas, at(c), len * scale, r, scale, matchAds[(cycle + s * 2) % n], matchAds[(cycle + s * 2 + 1) % n], into);
    }
  }

  /// Tek pano: dilimler [into] süresine göre [cur] → [next] döner.
  void _board(Canvas canvas, Offset q, double length, double rot, double scale, MatchAd cur, MatchAd next, double into) {
    const flipStart = 3.4, flipDur = 0.22, stagger = 0.025;
    canvas.save();
    canvas.translate(q.dx, q.dy);
    canvas.rotate(rot);
    final w = length - scale * 0.3, h = scale * 1.5;
    final r = Rect.fromCenter(center: Offset.zero, width: w, height: h);
    final slats = max(4, (w / (scale * 0.9)).round());
    final sw = w / slats;
    for (var i = 0; i < slats; i++) {
      final k = ((into - flipStart - i * stagger) / flipDur).clamp(0.0, 1.0);
      final showNext = k >= 0.5;
      final squash = (cos(k * pi)).abs(); // 1 → 0 → 1
      final ad = showNext ? next : cur;
      final slat = Rect.fromLTWH(r.left + i * sw, r.top, sw + 0.6, h);
      canvas.save();
      // Dilim dikey eksende döner: yalnızca kendi parçası daralıp açılır,
      // komşu dilimlerin yazısı içine taşmaz.
      canvas.clipRect(slat);
      if (squash < 0.999) {
        canvas.drawRect(slat, Paint()..color = const Color(0xFF101114));
        canvas.translate(slat.center.dx, 0);
        canvas.scale(max(0.02, squash), 1);
        canvas.translate(-slat.center.dx, 0);
        canvas.clipRect(slat);
      }
      _adFace(canvas, r, ad, scale);
      if (squash < 0.999) {
        canvas.drawRect(slat, Paint()..color = Color.fromRGBO(0, 0, 0, (1 - squash) * 0.6));
      }
      canvas.restore();
    }
    // Dilim araları ve üst ışık
    final gap = Paint()..color = const Color(0x55000000);
    for (var i = 1; i < slats; i++) {
      canvas.drawRect(Rect.fromLTWH(r.left + i * sw - 0.4, r.top, 0.8, h), gap);
    }
    canvas.drawRect(Rect.fromLTWH(r.left, r.top, r.width, scale * 0.12), Paint()..color = const Color(0x33FFFFFF));
    canvas.restore();
  }

  void _adFace(Canvas canvas, Rect r, MatchAd ad, double scale) {
    canvas.drawRect(r, Paint()..color = ad.bg);
    final key = '${ad.text}|${scale.toStringAsFixed(2)}';
    final tp = _adText.putIfAbsent(
      key,
      () => TextPainter(
        text: TextSpan(
          text: ad.text,
          style: TextStyle(
            fontFamily: AppFonts.family,
            fontSize: scale * 1.0,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.2,
            color: ad.fg,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(),
    );
    // Sığmazsa harfleri sıkıştırmak yerine yazıyı orantılı küçült.
    final f = min(1.0, (r.width - scale * 0.8) / tp.width);
    canvas.save();
    canvas.translate(r.center.dx, r.center.dy);
    canvas.scale(f, f);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  void _goal(Canvas canvas, Offset Function(Offset) at, double scale, bool top) {
    final y = top ? 0.0 : kH;
    final back = top ? -1.9 : kH + 1.9;
    const l = kW / 2 - kGoal / 2, r = kW / 2 + kGoal / 2;
    canvas.drawRect(Rect.fromPoints(at(Offset(l, y)), at(Offset(r, back))), Paint()..color = const Color(0x33FFFFFF));
    final net = Paint()
      ..color = const Color(0x66FFFFFF)
      ..strokeWidth = 1;
    for (var x = l; x <= r + 0.01; x += 0.8) {
      canvas.drawLine(at(Offset(x, y)), at(Offset(x, back)), net);
    }
    for (var k = 0.0; k <= 1.91; k += 0.475) {
      final yy = top ? -k : kH + k;
      canvas.drawLine(at(Offset(l, yy)), at(Offset(r, yy)), net);
    }
    final post = Paint()
      ..color = Colors.white
      ..strokeWidth = scale * 0.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(at(Offset(l, y)), at(Offset(r, y)), post);
    post.strokeWidth = scale * 0.25;
    canvas.drawLine(at(Offset(l, y)), at(Offset(l, back)), post);
    canvas.drawLine(at(Offset(r, y)), at(Offset(r, back)), post);
  }

  /// Kameraya dönük "chibi" futbolcu: piksel kafa, kısa forma, şort,
  /// koşarken sallanan kol ve bacaklar. [p.pos] oyuncunun yere bastığı nokta.
  /// Su topu: oyuncu suyun içinde; yalnız göğüsten yukarısı görünür, kollar
  /// sırayla kulaç atar, çevresinde dalga halkaları.
  /// Topun çizilen yarıçapı (saha birimi).
  double get _ballR => switch (activePitch) { PitchStyle.court => 0.44, PitchStyle.water => 0.5, PitchStyle.ice => 0.5, PitchStyle.grass => 0.54 };

  /// Bu karede topun yeri; elde tutuluyorsa [_holder] oyuncusuyla çizilir.
  V3 _spot = (0, 0, 0);
  _P? _holder;

  /// Oyunculardan önce: ayaktaki top gövdenin önünde, ayağın ucunda durur.
  void _ballSetup(bool land) {
    final o = sim.owner, v = sim.ballView(land);
    _holder = null;
    var g = v;
    if (o != null && activePitch != PitchStyle.water) {
      final d = v - o.pos, m = AthleteMotion.of(o);
      if (activePitch == PitchStyle.ice) {
        g = o.pos + m.fwd * 2.35 + m.right * 0.3; // disk sopanın ağzında
      } else if (d.distance < 1.55) {
        g = o.pos + (d.distance < 0.1 ? m.fwd : d / d.distance) * 1.55;
      }
    }
    _spot = (g.dx, g.dy, (activePitch == PitchStyle.ice ? 0.18 : _ballR) + sim.ballZ * _zGain);
  }

  /// Oyunculardan sonra: eldeki top ele, serbest top gövdelerin dışına.
  void _ballSettle(V3? held) {
    if (held != null) {
      sim.ballLag = vSub(held, _spot);
      _spot = held;
      return;
    }
    sim.ballLag = vMul(sim.ballLag, 1 - CamRig.ease(0.3));
    if (vLen(sim.ballLag) < 0.02) sim.ballLag = (0, 0, 0);
    _spot = vAdd(_spot, sim.ballLag);
    if (activePitch == PitchStyle.ice) return;
    for (final p in sim.players) {
      final w = AthleteMotion.of(p).world;
      if (w == null || (Offset(_spot.$1, _spot.$2) - p.pos).distance > 3) continue;
      _spot = clearBall(_spot, _ballR, w, athleteK, flat: _spot.$3 < 1);
    }
  }

  void _drawBall(Canvas canvas, Cam3D cam) {
    final g = Offset(_spot.$1, _spot.$2), u = cam.scaleAt(g), z = _spot.$3 - _ballR;
    canvas.drawOval(
      Rect.fromCenter(center: cam.at(g), width: u * (1.2 + z * 0.04), height: u * 0.7),
      Paint()..color = Color.fromRGBO(0, 0, 0, (0.5 - z * 0.026).clamp(0.15, 0.5)),
    );
    _ballAt(canvas, cam.at(g, _spot.$3), cam.scaleAt(g, _spot.$3) * _ballR);
  }

  V3? _held;

  /// Duruşu kurar, çizimi geri verir: top, bütün gövdeler belli olunca yerleşir.
  void Function() _swimmer(Canvas canvas, Cam3D cam, _P p, bool ctrl) {
    const k = athleteK;
    final m = AthleteMotion.of(p)..tick(p.pos, look: sim.ball - p.pos), t = sim.time * 2 + p.pos.dx;
    final throwT = _event(p, m);
    final q = Pose.ready(sim.time + p.slot), ph = p.run * 1.6;
    q.headTurn = m.headTo(sim.ball - p.pos);
    q.lift = 0.05 * sin(sim.time * 3 + p.slot);
    if (p.gk && p.dive != 0) {
      final d = p.dive.abs();
      q
        ..roll = p.dive.sign * (m.right.dx >= 0 ? 1 : -1) * 0.8 * d
        ..lift = 0.5 * sin(d * pi)
        ..hands = [(-0.2, 0.2, 2.0), (0.2, 0.2, 2.0)];
    } else if (throwT >= 0) {
      q.hands[1] = vMix((0.35, -0.3, 1.9), (0.05, 0.6, 1.55), ease01(throwT * 2.5));
      q.twist = 0.7 - 1.2 * ease01(throwT * 2.5);
      q.lift += 0.25 * sin(pi * throwT);
    } else if (p.moved > 0) {
      // Kulaç: kollar sırayla sudan çıkar
      q.lean = 0.7;
      for (var i = 0; i < 2; i++) {
        final a = ph + i * pi;
        q.hands[i] = ((i == 0 ? -1 : 1) * 0.28, 0.35 + cos(a) * 0.45, 1.1 + sin(a) * 0.5);
        q.elbow[i] = ((i == 0 ? -1 : 1) * 0.8, 0, 0.8);
      }
    } else {
      q.hands = [(-0.55, 0.3, 1.12 + sin(t * 3) * 0.05), (0.55, 0.3, 1.12 - sin(t * 3) * 0.05)];
    }
    const sink = -1.02 * k;
    final own = sim.holds(p);
    if (own && throwT < 0 && p.dive == 0) {
      q.hands[1] = (0.4, 0.22, 1.72);
      q.elbow[1] = (1, 0, -0.2);
    }
    final a = AthletePainter(canvas, cam, m.ease(q.build(), 0.4), _look(p), p.pos, m.fwd, sink, k);
    m.world = a.w;
    if (own) {
      // Top açık avucun üstünde
      final h = a.hand(1);
      _holder = p;
      _held = clearBall((h.$1, h.$2, h.$3 + _ballR + 0.12), _ballR, a.w, k);
    }
    return () {
    final u = cam.scaleAt(p.pos), g = cam.at(p.pos);
    // Takım rengi: bonenin yanında, suyun üstünde de renkli halka
    final team = p.team == 0 ? c0 : c1;
    cam.decal(canvas, p.pos, () {
      const r = 1.25 * groundRes;
      canvas
        ..drawCircle(Offset.zero, r, Paint()..color = team.withValues(alpha: 0.42))
        ..drawCircle(Offset.zero, r, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = groundRes * 0.36)
        ..drawCircle(Offset.zero, r, Paint()..color = team..style = PaintingStyle.stroke..strokeWidth = groundRes * 0.24);
    }, z: 0.02);
    // Dalga halkaları
    for (var i = 0; i < 2; i++) {
      final q = (t + i * 0.5) % 1.0;
      canvas.drawOval(
        Rect.fromCenter(center: g, width: u * (2.4 + q * 1.8), height: u * (0.9 + q * 0.7)),
        Paint()
          ..color = Color.fromRGBO(255, 255, 255, 0.45 * (1 - q))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
    if (ctrl || p == sim.owner) athleteRing(canvas, cam, p.pos, ctrl ? _goldLight : Colors.white70, r: 1.7);

    canvas.save();
    canvas.clipRect(Rect.fromLTRB(g.dx - u * 8, g.dy - u * 12, g.dx + u * 8, g.dy + u * 0.15));
    a.paint(legs: false, extra: [if (_holder == p) (cam.depthXY(_spot.$1, _spot.$2, _spot.$3), () => _drawBall(canvas, cam))]);
    canvas.restore();
    canvas.drawOval(Rect.fromCenter(center: g + Offset(0, u * 0.1), width: u * 1.9, height: u * 0.5), Paint()..color = const Color(0x66FFFFFF));
    if (ctrl) athleteArrow(canvas, a.s[Joint.head] - Offset(0, a.u * 0.42), a.u);
    };
  }

  /// Penaltıda nişangâh: kale ağzında gezen hedef ve toptan ona uzanan kesik çizgi.
  /// Kaleci insansa atlayacağı taraf okla gösterilir.
  void _penaltyAim(Canvas canvas, Offset Function(Offset) at, double scale) {
    if (!sim.penAiming) return;
    final st = sim.penTeam;
    final g = sim.attackGoal(st);
    final towards = g.dy < kH / 2 ? 1.0 : -1.0;
    final pulse = 0.5 + 0.5 * sin(sim.penAimT * 9);
    if (sim.penHuman(st)) {
      final x = (kW / 2 + sim.penAimX * kGoal * 0.5).clamp(kW / 2 - kGoal * 0.62, kW / 2 + kGoal * 0.62);
      final target = Offset(x, g.dy + towards * 0.5);
      final wide = sim.penAimX.abs() > 1.0;
      final col = wide ? const Color(0xFFFF6B6B) : _goldLight;
      // Kesik çizgi: toptan hedefe.
      final a = at(sim.ball), b = at(target);
      const n = 12;
      final dash = Paint()
        ..color = col.withValues(alpha: 0.85)
        ..strokeWidth = scale * 0.1
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < n; i += 2) {
        canvas.drawLine(Offset.lerp(a, b, i / n)!, Offset.lerp(a, b, (i + 1) / n)!, dash);
      }
      // Hedef: nabız gibi atan halka ve artı.
      final c = at(target);
      final rad = scale * (0.42 + 0.1 * pulse);
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = scale * 0.12
        ..color = col;
      canvas.drawCircle(c, rad, ring);
      canvas.drawLine(c + Offset(-rad * 1.5, 0), c + Offset(-rad * 0.5, 0), ring);
      canvas.drawLine(c + Offset(rad * 0.5, 0), c + Offset(rad * 1.5, 0), ring);
      canvas.drawLine(c + Offset(0, -rad * 1.5), c + Offset(0, -rad * 0.5), ring);
      canvas.drawLine(c + Offset(0, rad * 0.5), c + Offset(0, rad * 1.5), ring);
    }
    final kt = 1 - st;
    if (sim.penHuman(kt) && sim.penDiveX.abs() >= 0.3) {
      // Kaleci tarafı: kalecinin yanında ok.
      final dir = sim.penDiveX.sign;
      final k = at(Offset(kW / 2 + dir * kGoal * 0.22, g.dy + towards * 1.4));
      final arrow = Paint()..color = _goldLight.withValues(alpha: 0.6 + 0.4 * pulse);
      final w = scale * 0.55;
      canvas.drawPath(
        Path()
          ..moveTo(k.dx + dir * w, k.dy)
          ..lineTo(k.dx - dir * w * 0.4, k.dy - w * 0.7)
          ..lineTo(k.dx - dir * w * 0.4, k.dy + w * 0.7)
          ..close(),
        arrow,
      );
    }
  }

  /// Forma, numara, kaleci eldiveni, hokey kaskı.
  AthleteLook _look(_P p) {
    final base = p.team == 0 ? c0 : c1;
    final gkColor = Color.lerp(base, p.team == 0 ? const Color(0xFF1B5E20) : const Color(0xFF4A148C), 0.65)!;
    final kit = p.gk ? Kit.plain(gkColor) : (kits[p.team] ?? Kit.plain(base));
    final ice = activePitch == PitchStyle.ice, water = activePitch == PitchStyle.water;
    return AthleteLook(
      name: p.item?.name,
      kit: kit,
      shorts: water ? base : p.gk ? Color.lerp(gkColor, Colors.black, 0.3)! : kit.secondary,
      socks: p.gk ? const Color(0xFF15151A) : Colors.white,
      gloves: p.gk ? const Color(0xFFF2F2F2) : (ice ? const Color(0xFF23262E) : null),
      longSleeves: p.gk || ice,
      number: water ? null : '${p.number}',
      bare: water,
      helmet: ice ? base : null,
      cap: water ? base : null,
      capEars: p.gk ? const Color(0xFFD7262E) : Colors.white,
      trousers: ice ? kit.secondary : null,
      bulk: 0.96 + (p.power - 5) * 0.016,
    );
  }

  /// Topu ayağından ya da elinden çıkardığı anı yakalar: -1 yok, 0..1 vuruş.
  double _event(_P p, AthleteMotion m) {
    final has = sim.holds(p);
    if (m.flag && !has && sim.owner == null && sim.pause <= 0) m.start('kick');
    m.flag = has;
    return m.at('kick', 0.42);
  }

  void Function() _player(Canvas canvas, Cam3D cam, _P p, bool ctrl) {
    const k = athleteK;
    final g = cam.at(p.pos), u = cam.scaleAt(p.pos), t = sim.fx + p.slot * 1.3 + p.team;
    final m = AthleteMotion.of(p)..tick(p.pos, look: sim.intro > 0 ? p.face : sim.ball - p.pos, strafe: p.gk && sim.owner != p);
    final toBall = sim.ball - p.pos, near = toBall.distance;
    final hand = activePitch == PitchStyle.court, ice = activePitch == PitchStyle.ice;
    final kick = _event(p, m);
    if (p.lunge > 0 && m.at('slide', 0.6) < 0) m.start('slide');
    final slide = m.at('slide', 0.6);

    final bounce = cos(sim.fx * 4.5).abs();
    final gkHold = activePitch == PitchStyle.grass && p.gk && sim.owner == p && p.dive == 0 && sim.setPiece == '' && sim.intro <= 0;
    final gkUp = p.gk && sim.owner != p && near < 26 && sim.pause <= 0 && sim.intro <= 0;
    final q = gkUp ? Pose.ready(t, low: 0.16, wide: 0.24, reach: 0.3) : Pose.idle(t);
    q.run(m.phase, m.speed);
    q.headTurn = m.headTo(toBall);
    if (gkUp) q.hands = [(-0.46, 0.3, 1.05), (0.46, 0.3, 1.05)];
    // Dönüşte içe yatar
    q.bend += (m.turn * 1.6).clamp(-0.28, 0.28) * min(1.0, m.speed / 2);
    if (ice) {
      q
        ..pz -= 0.08
        ..lean += 0.2
        ..hands = [(-0.02, 0.42, 1.02), (0.26, 0.3, 0.86)];
    }

    final scorer = goalT >= 0 && !sim.ghost && sim.goals.isNotEmpty ? sim.goals.last.team : -1;
    if (scorer >= 0 && sim.owner != p) {
      if (scorer == p.team) {
        final hop = m.speed < 0.8 ? max(0.0, sin(t * 7)) : 0.0;
        q.lift = hop * 0.22;
        // Golcü uçak kollarıyla koşar, arkadaşları havaya sıçrar
        q.hands = p == sim.star && m.speed > 0.8 ? [(-0.8, 0, 1.5), (0.8, 0, 1.5)] : [(-0.36, 0.12, 1.96 + sin(t * 9) * 0.05), (0.36, 0.12, 1.96 + sin(t * 9 + 1) * 0.05)];
        q.elbow = [(-1, 0.1, 0), (1, 0.1, 0)];
        if (hop > 0) q.lean = -0.08;
      } else if (m.speed < 0.8) {
        q
          ..hands = [(-0.12, 0.06, 1.72), (0.12, 0.06, 1.72)]
          ..elbow = [(-1, 0.3, 0.2), (1, 0.3, 0.2)]
          ..lean = 0.16
          ..headTurn = 0;
      }
    } else if (sim.setPiece == 'throw' && sim.setTaker == p && sim.owner == p) {
      q
        ..hands = [(-0.1, 0.02, 2.02), (0.1, 0.02, 2.02)]
        ..elbow = [(-1, -0.2, 0.2), (1, -0.2, 0.2)]
        ..lean = -0.12;
    } else if (p.gk && p.dive != 0) {
      // Kaleci uçuşu: önce yükselir, yere paralel uzanır
      final d = p.dive.abs(), e = Curves.easeOut.transform(d), sd = p.dive.sign * (m.right.dx >= 0 ? 1.0 : -1.0);
      q
        ..roll = sd * 1.36 * e
        ..lift = 0.5 * sin(d * pi) + 0.06
        ..bend = sd * 0.16 * e
        ..pz = 0.94
        ..lean = 0
        ..hands = [(-0.14 + sd * 0.1, 0.22, 1.98), (0.14 + sd * 0.1, 0.22, 1.98)]
        ..elbow = [(-0.6, 0.6, 0), (0.6, 0.6, 0)]
        ..feet = [(-0.12, -0.05, 0.1), (0.12 + sd * 0.05, 0.2, sd > 0 ? 0.32 : 0.12)];
    } else if (slide >= 0) {
      // Kayarak müdahale: bir bacak uzanır, gövde geriye yatar
      final e = ease01(slide / 0.22) * (1 - ease01((slide - 0.6) / 0.4));
      q
        ..pz = q.pz + (0.24 - q.pz) * e
        ..lean = q.lean + (-0.72 - q.lean) * e
        ..mix(0, (-0.42, -0.42, 0.24), e)
        ..mix(1, (0.4, 0.1, 0.72), e)
        ..step(1, (0.05, 0.82, 0.12), e)
        ..step(0, (-0.24, 0.3, 0.1), e);
      q.knee[0] = (-1, 0.6, 0.2);
    } else if (p.stun > 0) {
      final e = min(1.0, p.stun / 0.35);
      q
        ..lean += 0.45 * e
        ..pz -= 0.12 * e
        ..bend += sin(t * 9) * 0.14 * e
        ..mix(0, (-0.5, 0.5, 0.95), e)
        ..mix(1, (0.5, 0.42, 1.05), e);
    } else if (kick >= 0) {
      final e = 1 - ease01((kick - 0.35) / 0.65), f = ease01(kick / 0.35);
      if (hand) {
        q
          ..mix(1, vMix((0.34, -0.25, 1.9), (0.02, 0.62, 1.45), f), e)
          ..twist += (0.7 - 1.4 * f) * e
          ..lift = 0.18 * sin(pi * min(1, kick * 1.4));
      } else if (ice) {
        q
          ..twist += (0.9 - 1.5 * f) * e
          ..hands = [vMix(q.hands[0], (-0.1, 0.5, 1.1), e), vMix(q.hands[1], vMix((0.5, -0.2, 0.9), (-0.1, 0.62, 0.9), f), e)];
      } else {
        // Vuruş ayağı geriden gelip topun içinden yukarı savrulur
        q
          ..step(1, vMix((0.12, -0.38, 0.34), (-0.05, 0.78, 0.62), f), e)
          ..step(0, (-0.12, 0.02, 0.07), e)
          ..lean = q.lean + (-0.2 - q.lean) * e
          ..mix(0, (-0.55, 0.28, 1.2), e)
          ..mix(1, (0.48, -0.36, 1.05), e)
          ..twist += -0.45 * e
          ..hipTwist += 0.5 * e;
        q.knee[1] = (0.35, 1, 0.3);
      }
    } else if (!hand && !ice && sim.ballZ > 1.2 && near < 2.6 && !p.gk) {
      // Hava topu: sıçrayıp kafa vurur
      q
        ..lift = 0.28 * (1 - near / 2.6)
        ..lean = 0.2
        ..hands = [(-0.5, 0.15, 1.2), (0.5, 0.15, 1.2)];
    } else if (gkHold) {
      q.hands = [(-0.2, 0.4, 1.2), (0.2, 0.4, 1.2)]; // kaleci topu göğsünde tutar
    } else if (hand && sim.penAiming && sim.holds(p)) {
      q.hands = [(-0.2, 0.42, 1.25), (0.2, 0.42, 1.25)]; // 7 metre: top elde
    } else if (hand && sim.owner == p) {
      q.hands[1] = (0.46, 0.42, 0.84 + bounce * 0.24);
    } else if (p.skill > 0) {
      q.bend += sin(p.skill * 22) * 0.32; // vücut çalımı
    }

    final fast = kick >= 0 || slide >= 0 || p.dive != 0;
    final j = m.ease(q.build(), fast ? 0.6 : 0.45).toList(), rb = _ballR / k;
    V3? held;
    if (hand && sim.penAiming && sim.holds(p)) {
      held = holdBoth(j, vAdd(vMul(vAdd(j[Joint.ha], j[Joint.ha + 1]), 0.5), (0, 0.04, 0)), rb);
    } else if (sim.owner == p && !sim.pens) {
      if (sim.setPiece == 'throw' && sim.setTaker == p) {
        held = holdBoth(j, (0, 0.0, 2.02), rb); // taç: iki elin arasında, başın üstünde
      } else if (gkHold) {
        held = holdBoth(j, vAdd(vMul(vAdd(j[Joint.ha], j[Joint.ha + 1]), 0.5), (0, 0.04, 0)), rb);
      } else if (hand) {
        final h = j[Joint.ha + 1], top = h.$3 - rb - 0.045;
        held = clearBall((h.$1, h.$2, rb + max(0.0, top - rb) * bounce), rb, j, 1, flat: true);
        if (bounce > 0.8) palm(j, 1, held, rb, const (0, -0.1, 1));
      }
    }
    if (held != null) {
      _holder = p;
      _held = m.out(held, p.pos);
    } else if (!ice && _spot.$3 < 1.2 && (Offset(_spot.$1, _spot.$2) - p.pos).distance < 3.2 && (p == sim.owner || kick < 0)) {
      feetOff(j, m.into(_spot, p.pos), rb); // ayak topun yüzeyinde durur
    }
    final a = AthletePainter(canvas, cam, j, _look(p), p.pos, m.fwd, 0, k);
    m.world = a.w;
    return () {
    if (three && JoySettings.effects && activePitch == PitchStyle.grass) shadows(canvas, g, u);
    if (ctrl) {
      athleteRing(canvas, cam, p.pos, _goldLight);
    } else if (p == sim.owner) {
      athleteRing(canvas, cam, p.pos, Colors.white70, r: 0.95);
    }
    a.ground();
    if (JoySettings.effects && !ice && !hand && (slide >= 0 && slide < 0.7 || m.speed > 2.6)) {
      // Kramponun kaldırdığı çim
      final n = slide >= 0 ? 7 : 3, dir = m.fwd, pt = Paint()..color = const Color(0xCC5DA84E);
      for (var i = 0; i < n; i++) {
        final f = (sim.fx * 4 + i * 0.37) % 1, o = p.pos - dir * (0.3 + f * 1.3) + m.right * (sin(i * 2.3) * 0.5);
        canvas.drawCircle(cam.at(o, sin(f * pi) * 0.7), max(0.8, u * 0.09 * (1 - f * 0.6)), pt);
      }
    }
    a.paint(extra: [
      if (_holder == p) (cam.depthXY(_spot.$1, _spot.$2, _spot.$3), () => _drawBall(canvas, cam)),
      if (ice)
        (a.depthOf(Joint.ha + 1) - 0.1, () {
          // Hokey sopası
          final h0 = a.hand(0), h1 = a.hand(1), e = p.pos + m.fwd * 1.5 + m.right * 0.5, b = e + m.fwd * 0.5 - m.right * 0.45;
          line3d(canvas, cam, Offset(h0.$1, h0.$2), h0.$3, Offset(h1.$1, h1.$2), h1.$3, 0.16, const Color(0xFFD9B36C));
          line3d(canvas, cam, Offset(h1.$1, h1.$2), h1.$3, e, 0.12, 0.16, const Color(0xFFD9B36C));
          line3d(canvas, cam, e, 0.12, b, 0.12, 0.26, const Color(0xFF16161B));
        }),
    ]);
    hitBurst(canvas, cam.at(p.pos + m.fwd * 1.2, 0.5), kick >= 0 ? kick * 1.6 : -1, u * 0.7);
    if (ctrl && !sim.fkAiming(0)) athleteArrow(canvas, a.s[Joint.head] - Offset(0, a.u * 0.44), a.u);
    };
  }

  /// 2 boyutta yerdeki/havadaki top: oyuncularla aynı eğik bakış.
  void _ball(Canvas canvas, Offset Function(Offset) at, double scale, bool land) {
    final g = Offset(_spot.$1, _spot.$2);
    _drawBall(canvas, flatCam3d(g, at(g), scale * (1 + sim.ballZ * 0.06), land: land));
  }

  void _ballAt(Canvas canvas, Offset b, double r) {
    ballSeen = b;
    switch (activePitch) {
      case PitchStyle.ice:
        // Buz hokeyi diski
        canvas.drawOval(Rect.fromCenter(center: b, width: r * 1.8, height: r * 1.2), Paint()..color = const Color(0xFF0B0A0E));
        canvas.drawOval(Rect.fromCenter(center: b - Offset(0, r * 0.15), width: r * 1.4, height: r * 0.7), Paint()..color = const Color(0xFF2A2C33));
      case PitchStyle.water:
        // Su topu: sarı, mavi çizgili
        if (topCiz(canvas, b, r * 1.1, Top.sutopu, sim.ballSpin)) return;
        canvas.drawCircle(b, r * 1.1 + max(0.8, r * 0.09), Paint()..color = const Color(0xFF14151A));
        canvas.drawCircle(b, r * 1.1, Paint()..color = const Color(0xFFFFD23F));
        canvas.drawArc(Rect.fromCircle(center: b, radius: r * 0.9), sim.ballSpin, pi * 0.8, false, Paint()..color = const Color(0xFF1F5FD1)..style = PaintingStyle.stroke..strokeWidth = r * 0.35);
      case PitchStyle.court when activeBallSkin.id == 'classic':
        // Hentbol topu: küçük, mavi-beyaz dilimli
        if (topCiz(canvas, b, r, Top.hentbol, sim.ballSpin)) return;
        canvas.drawCircle(b, r + max(0.8, r * 0.09), Paint()..color = const Color(0xFF14151A));
        canvas.drawCircle(b, r, Paint()..color = const Color(0xFF1F5FD1));
        for (var i = 0; i < 3; i++) {
          canvas.drawArc(Rect.fromCircle(center: b, radius: r * 0.98), sim.ballSpin + i * 2 * pi / 3, pi / 3, true, Paint()..color = const Color(0xFFF4F4F1));
        }
        canvas.drawCircle(b, r * 0.26, Paint()..color = const Color(0xFFFFC53A));
        canvas.drawCircle(b - Offset(r * 0.34, r * 0.4), r * 0.2, Paint()..color = const Color(0x88FFFFFF));
      case PitchStyle.court || PitchStyle.grass:
        paintBallSkin(canvas, b, r, sim.ballSpin, activeBallSkin);
    }
  }

  @override
  bool shouldRepaint(_PitchPainter o) => true;
}

/// Testler için: şutla gelen golün akışı. Sevinçte golcünün aldığı yol, tekrarın
/// başladığı ve bittiği an (gerçek saniye), tekrarda topun kaleye en yakın yeri
/// ve sonunda başlama vuruşunu yapan takım. [guest]: çevrimiçi misafir gözünden.
@visibleForTesting
({double run, double start, double end, double nearGoal, int kickoff, int goals}) debugGoalFlow(MatchTeam a, MatchTeam b, {bool guest = false}) {
  final h = _Sim(a, b)..allBots = true..debugShotOnGoal();
  final view = guest ? _Sim(b, a) : h;
  final rep = _Replay();
  var t = 0.0, acc = 0.0, run = 0.0, start = -1.0, end = -1.0, near = 99.0, goalAt = -1.0;
  Offset? from;
  for (var i = 0; i < 60 * 14 && end < 0; i++) {
    const dt = 1 / 60;
    t += dt;
    acc += dt * _pace;
    while (acc >= 1 / 120) {
      h.step(1 / 120, Offset.zero, passTap: false, shotPower: null, sprint: false);
      acc -= 1 / 120;
    }
    final ev = guest ? view.applySnapshot(h.snapshot(List.of(h.events))) : List.of(h.events);
    h.events.clear();
    if (guest) view.smooth(dt);
    if (ev.contains('goal') || ev.contains('conceded')) {
      rep.goal();
      goalAt = t;
      from = view.star?.pos;
    }
    rep.tick(view, dt);
    if (goalAt >= 0 && !rep.on && from != null && view.star != null && start < 0) run = max(run, (view.star!.pos - from).distance);
    if (rep.on) {
      if (start < 0) start = t - goalAt;
      near = min(near, (rep.ghost!.ball - Offset(kW / 2, guest ? kH : 0)).distance);
    } else if (start >= 0) {
      end = t - goalAt;
    }
  }
  return (run: run, start: start, end: end, nearGoal: near, kickoff: view.owner?.team ?? -1, goals: view.goals.length);
}

/// Testler için: topu üç farklı şekilde dışarı gönderir ve hangi duran topun
/// verildiğini (tür, kullanan takım) döndürür.
@visibleForTesting
List<String> debugOutOfBounds(MatchTeam a, MatchTeam b) {
  final out = <String>[];
  void run(Offset ball, Offset v, int kicker) {
    final s = _Sim(a, b)
      ..intro = 0
      ..owner = null
      ..ball = ball
      ..ballV = v
      ..noPickup = 5;
    s.lastKicker = s.players.firstWhere((p) => p.team == kicker && !p.gk);
    for (final p in s.players) {
      p.pos = Offset(p.gk ? kW / 2 : 6 + p.slot * 7.0, kH / 2 + (p.team == 0 ? 6 : -6));
    }
    for (var i = 0; i < 60 && s.setPiece == null; i++) {
      s.step(1 / 120, Offset.zero, passTap: false, shotPower: null, sprint: false);
    }
    out.add('${s.setPiece}:${s.setTaker?.team}');
  }

  run(const Offset(1, kH / 2), const Offset(-40, 0), 0); // yan çizgi: taç rakibe
  run(const Offset(3, 1), const Offset(0, -40), 0); // rakip kale çizgisi, hücumcu dokundu: aut
  run(const Offset(3, 1), const Offset(0, -40), 1); // kendi çizgisinden çıkardı: korner
  return out;
}

/// Testler için: kaleciye geri pas. Kaleci topu alır, kontrol ona geçer ve
/// oradan pas atılabilir; ceza sahası dışında top kaleciden kapılabilir.
@visibleForTesting
List<String> debugBackPass(MatchTeam a, MatchTeam b) {
  final s = _Sim(a, b)..intro = 0;
  final gk = s.players.firstWhere((p) => p.team == 0 && p.gk);
  final mate = s.players.firstWhere((p) => p.team == 0 && !p.gk);
  for (final p in s.players) {
    if (p.team == 1) p.pos = Offset(p.pos.dx, 5); // rakipler uzakta
    if (p.team == 0 && !p.gk) p.pos = Offset(p.pos.dx, kH / 2 - 8); // takım arkadaşları önde
  }
  gk.pos = const Offset(kW / 2, kH - 3);
  mate.pos = const Offset(kW / 2, kH - 16);
  s.owner = mate;
  s.pass(mate, hint: const Offset(0, 1)); // joystick geriye: kaleye doğru
  final target = s.passTo == gk;
  for (var i = 0; i < 360 && s.owner == null; i++) {
    s.step(1 / 120, Offset.zero, passTap: false, shotPower: null, sprint: false);
  }
  final got = s.owner == gk;
  final ctrl = s.controlled() == gk;
  s.pass(gk, hint: const Offset(0, -1));
  final out = s.passTo != null && s.passTo != gk && s.owner == null;
  // Kaleci ceza sahası dışına taşırsa rakip topu kapabilir.
  final foe = s.players.firstWhere((p) => p.team == 1 && !p.gk);
  gk.pos = const Offset(kW / 2, kH / 2);
  s.owner = gk;
  foe.pos = gk.pos + const Offset(0, -1);
  var stolen = false;
  for (var i = 0; i < 40 && !stolen; i++) {
    // Önceki deneme faul olduysa duran top ve sersemleme temizlenir.
    foe.tackleCd = foe.stun = 0;
    s.setPiece = null;
    gk.pos = const Offset(kW / 2, kH / 2);
    foe.pos = gk.pos + const Offset(0, -1);
    s.owner = gk;
    s.tryTackle(foe, human: true);
    stolen = s.owner != gk;
    if (!stolen) s.owner = gk;
  }
  return ['$target', '$got', '$ctrl', '$out', '$stolen'];
}

/// Testler için: rakip top sürerken joystickle kovalayan oyuncunun kontrolü
/// kaç kez başka oyuncuya atlar (10 saniyede).
@visibleForTesting
int debugControlSwitches(MatchTeam a, MatchTeam b) {
  final s = _Sim(a, b)..intro = 0;
  var switches = 0;
  _P? last;
  for (var i = 0; i < 1200 && !s.over; i++) {
    final c = s.controlled();
    if (last != null && c != last) switches++;
    last = c;
    // Joystick topa doğru ama yarı yarıya sapmalı tutulur (gerçek oyundaki gibi).
    final d = s.ball - c.pos;
    final j = d.distance > 0.1 ? d / d.distance : Offset.zero;
    s.step(1 / 120, Offset(j.dx * 0.6 + 0.5, j.dy * 0.6), passTap: false, shotPower: null, sprint: false);
  }
  return switches;
}

/// Testler için: kendi oyuncuna ve rakibe dokunmanın sonucu.
@visibleForTesting
List<String> debugPick(MatchTeam a, MatchTeam b) {
  final s = _Sim(a, b)..owner = null;
  final mate = s.players.firstWhere((p) => p.team == 0 && !p.gk && (p.pos - s.ball).distance > 5);
  final foe = s.players.firstWhere((p) => p.team == 1 && !p.gk && (p.pos - mate.pos).distance > 5);
  final r1 = s.pickAt(foe.pos);
  final r2 = s.pickAt(mate.pos + const Offset(0.5, 0.3));
  return ['$r1', '$r2', '${s.controlled() == mate}'];
}

/// Testler için: top rakipteyken [team] oyuncu değiştirir. (1 sn sonra hâlâ
/// seçilen oyuncuda mı, üç basışta gezilen farklı oyuncu sayısı, misafirin
/// ekranında da aynı oyuncu mu işaretli, seçilen oyuncu joystickle yürüdü mü)
@visibleForTesting
(bool, int, bool, bool) debugSwitch(MatchTeam a, MatchTeam b, {required int team, bool tap = false}) {
  final s = _Sim(a, b)
    ..human1 = true
    ..intro = 0;
  final foe = s.players.firstWhere((p) => p.team != team && p.gk);
  void run(int n, {Offset joy = Offset.zero, bool press = false}) {
    for (var i = 0; i < n; i++) {
      // Rakip kaleci topu tutsun: top hep rakipte kalır.
      s
        ..owner = foe
        ..gkHold = 0
        ..setPiece = null;
      final p = press && i == 0;
      s.step(1 / 120, team == 0 ? joy : Offset.zero, passTap: team == 0 && p, shotPower: null, sprint: false, remote: FootballInput(joy: team == 1 ? joy : Offset.zero, pass: team == 1 && p));
    }
  }

  run(30);
  final first = s.controlled(team);
  if (tap) {
    s.pickAt(s.players.firstWhere((p) => p.team == team && !p.gk && p != first).pos, team: team, radius: 0.5);
  } else {
    run(1, press: true);
  }
  final now = s.controlled(team);
  final from = now.pos;
  run(120, joy: const Offset(1, 0));
  final stays = now != first && s.controlled(team) == now;
  final walked = (now.pos.dx - from.dx) > 1;
  final g = _Sim(b, a)..applySnapshot(s.snapshot(const []));
  final same = g.players.indexOf(g.controlled(1 - team)) == (s.players.indexOf(now) + 5) % 10;
  run(300);
  final seen = {s.controlled(team)};
  for (var i = 0; i < 3; i++) {
    run(20, press: true);
    seen.add(s.controlled(team));
  }
  return (stays, seen.length, same, walked);
}

/// Testler için: host durumunu misafire aktarır; misafirde takımlar ve saha
/// aynalanmış olmalı (misafir kendi takımını altta görür).
@visibleForTesting
List<String> debugMirror(MatchTeam host, MatchTeam guest) {
  final h = _Sim(host, guest)
    ..human1 = true
    ..intro = 0;
  for (var i = 0; i < 240; i++) {
    h.step(1 / 120, const Offset(0, -1), passTap: false, shotPower: null, sprint: false, remote: const FootballInput(joy: Offset(0, 1)));
  }
  h.score0 = 2;
  h.score1 = 1;
  final g = _Sim(guest, host)..applySnapshot(h.snapshot(const ['goal']));
  for (var i = 0; i < 200; i++) {
    g.smooth(1 / 60);
  }
  final hp = h.players[0].pos, gp = g.players[5].pos;
  return [
    '${g.score0}-${g.score1}',
    '${((hp.dx + gp.dx) - kW).abs() < 0.01 && ((hp.dy + gp.dy) - kH).abs() < 0.01}',
    '${(g.ball - Offset(kW - h.ball.dx, kH - h.ball.dy)).distance < 0.01}',
    '${g.owner == null ? -1 : g.players.indexOf(g.owner!)}:${h.owner == null ? -1 : (h.players.indexOf(h.owner!) + 5) % 10}',
  ];
}

/// Testler için: [n] serbest vuruşun kaçı gol, kaçı barajdan döndü.
@visibleForTesting
(double, double) debugFreeShots(MatchTeam a, MatchTeam b, FreeKind kind, Offset aim, {double power = 0.55, double dist = 21, int n = 300}) {
  var goals = 0, blocked = 0;
  final s = _Sim(a, b)..intro = 0;
  for (var i = 0; i < n; i++) {
    final by = s.players.firstWhere((p) => p.team == 1 && !p.gk), on = s.players.firstWhere((p) => p.team == 0 && p.slot == 0);
    final g = s.attackGoal(0);
    for (final p in s.players) {
      if (p.gk) p.pos = s.goalOf(p.team) + Offset(0, p.team == 1 ? 2.2 : -2.2);
    }
    on.pos = by.pos = g + Offset(3, dist);
    s
      ..owner = on
      ..pause = 0
      .._foul(by, on);
    final was = s.score0;
    s.freeShot(s.setTaker!, kind, aim, power);
    for (var k = 0; k < 120; k++) {
      s.step(1 / 60, Offset.zero, passTap: false, shotPower: null, sprint: false);
      if (s.banner == L('BARAJDAN DÖNDÜ') && s.bannerT > 0) {
        blocked++;
        break;
      }
      if (s.score0 > was || s.owner != null || s.setPiece != null) break;
    }
    if (s.score0 > was) goals++;
    s
      ..banner = null
      ..time = 0
      ..pause = 0;
  }
  return (goals / n, blocked / n);
}

/// Testler için: faulden sonra elle yönetilen savunmacı topun üstüne koşar.
/// Dönen: (vuruşa kadar topa en yakın rakip mesafesi, barajdaki kişi, baraj
/// topla kale arasında mı).
@visibleForTesting
(double, int, bool) debugFreeKick(MatchTeam a, MatchTeam b) {
  final s = _Sim(a, b)..intro = 0;
  final by = s.players.firstWhere((p) => p.team == 0 && !p.gk), on = s.players.firstWhere((p) => p.team == 1 && !p.gk);
  final g = s.goalOf(0);
  on.pos = by.pos = Offset(kW / 2 + 4, g.dy + (g.dy < kH / 2 ? 1 : -1) * 20);
  s.owner = on;
  s._foul(by, on);
  s.pause = 0;
  s.setT = 1.5;
  final n = s.wall.length;
  final ok = s.wall.values.every((w) => (w - g).distance < (s.ball - g).distance);
  var near = 99.0;
  for (var i = 0; i < 25; i++) {
    final d = s.ball - s.controlled().pos;
    s.step(0.05, d / max(d.distance, 0.1), passTap: false, shotPower: null, sprint: true);
    if (s.setPiece == null) break;
    for (final p in s.players) {
      if (p.team == 0 && !p.gk) near = min(near, (p.pos - s.setTaker!.pos).distance);
    }
  }
  return (near, n, ok);
}

/// Testler için: KAP ile top kapma oranı (insan / bilgisayar), [n] denemede.
@visibleForTesting
(double, double) debugTackleRates(MatchTeam a, MatchTeam b, {int n = 400}) {
  final s = _Sim(a, b)..intro = 0;
  final d = s.players.firstWhere((p) => p.team == 0 && p.slot == 3);
  final o = s.players.firstWhere((p) => p.team == 1 && p.slot == 0);
  var hu = 0, ai = 0;
  for (var i = 0; i < n; i++) {
    for (final human in [true, false]) {
      o.pos = const Offset(20, 30);
      o.face = const Offset(0, 1);
      d.pos = const Offset(20, 32);
      d.tackleCd = d.stun = d.lunge = 0;
      s.setPiece = null;
      s.owner = o;
      if (s.tryTackle(d, human: human)) {
        if (human) {
          hu++;
        } else {
          ai++;
        }
      }
    }
  }
  return (hu / n, ai / n);
}

/// Testler için: berabere biten maç uzatmaya, o da berabere biterse penaltıya
/// gider. Dönen: (uzatma oldu mu, penaltı oldu mu, penaltı skoru, sonuç).
@visibleForTesting
(bool, bool, List<int>, (int, int)) debugDrawToPenalties(MatchTeam a, MatchTeam b) {
  final s = _Sim(a, b)..intro = 0;
  // Topu kimse alamasın: skor 0-0 kalsın.
  void tick(double secs) {
    for (var t = 0.0; t < secs; t += 0.05) {
      s.noPickup = 1;
      s.owner = null;
      s.ball = const Offset(kW / 2, kH / 2);
      s.ballV = Offset.zero;
      s.step(0.05, Offset.zero, passTap: false, shotPower: null, sprint: false);
    }
  }
  tick(_matchSeconds + 8);
  final ex = s.extra;
  tick(_Sim.extraSeconds + 11);
  final pn = s.pens;
  for (var i = 0; i < 20000 && !s.over; i++) { // seri uzayabilir
    s.step(0.05, Offset.zero, passTap: false, shotPower: null, sprint: false);
  }
  return (ex, pn, [...s.penGoals], s.result);
}


/// Testler için: maç, top [team] kalecisinin elindeyken berabere biter. İlk
/// penaltıda nişan alınırken: topun sahibi kaldı mı, top noktaya uzaklığı,
/// topu elinde gösterilen oyuncu atan mı (elle oynanmayan dalda kimse: null).
@visibleForTesting
({bool owned, double off, bool? shooterHolds, bool extra}) debugPenaltyBall(MatchTeam a, MatchTeam b, PitchStyle pitch, {int team = 1}) {
  final s = _Sim(a, b, pitch: pitch)..intro = 0;
  void keep() => s.owner = s.players.firstWhere((p) => p.team == team && p.gk);
  for (var i = 0; i < 20000 && !s.penAiming; i++) {
    if (!s.pens) keep();
    s.step(0.05, Offset.zero, passTap: false, shotPower: null, sprint: false);
  }
  final g = s.attackGoal(s.penTeam), spot = Offset(kW / 2, g.dy + (g.dy < kH / 2 ? 1 : -1) * kPenSpot);
  final h = s.players.where(s.holds).toList();
  return (owned: s.owner != null, off: (s.ball - spot).distance, shooterHolds: h.isEmpty ? null : h.length == 1 && h.single == s._penKicker, extra: s.extra);
}

/// Testler için: iki botun [pitch] kurallarıyla oynadığı [n] maç.
/// En çok kaç yarı/çeyrek oynandı, kullanılan duran toplar, dakika tavanı,
/// kale alanına giren saha oyuncusu, topun kimsede olmadığı en uzun süre,
/// ortalama gol, uzatmada atılan en çok gol.
@visibleForTesting
({int periods, Set<String> pieces, int minute, bool inArea, double loose, double goals, int extraGoals}) debugRules(MatchTeam a, MatchTeam b, PitchStyle pitch, {int n = 6}) {
  final pieces = <String>{};
  var periods = 0, minute = 0, goals = 0, extraGoals = 0, inArea = false, loose = 0.0;
  for (var i = 0; i < n; i++) {
    final s = _Sim(a, b, pitch: pitch, rng: Random(i + 1)) // sabit tohum: test her seferinde aynı maçları oynar
      ..allBots = true
      ..intro = 0;
    var free = 0.0, normal = 0;
    for (var k = 0; k < 60 * 400 && !s.over && !s.pens; k++) {
      s.step(1 / 60, Offset.zero, passTap: false, shotPower: null, sprint: false);
      s.events.clear();
      if (s.setPiece != null) pieces.add(s.setPiece!);
      free = s.owner == null && s.pause <= 0 ? free + 1 / 60 : 0;
      loose = max(loose, free);
      if (!s.extra) normal = s.goals.length;
      if (s.pause <= 0 && s.players.any((p) => !p.gk && min((p.pos - s.goalOf(0)).distance, (p.pos - s.goalOf(1)).distance) < kGoalArea)) inArea = true;
    }
    periods = max(periods, s.period);
    minute = max(minute, s.minute);
    goals += s.goals.length;
    extraGoals = max(extraGoals, s.goals.length - normal);
  }
  return (periods: periods, pieces: pieces, minute: minute, inArea: inArea, loose: loose, goals: goals / n, extraGoals: extraGoals);
}

/// Testler için: penaltıda oyuncu joystick'i sola tutup ŞUT'a basar.
/// Dönen: senin atışlarının yönleri, rakip atışlarda kalecinin yönleri, bitti mi.
@visibleForTesting
(List<int>, List<int>, bool) debugHumanPenalties(MatchTeam a, MatchTeam b) {
  final s = _Sim(a, b)..intro = 0;
  void tick(double secs) {
    for (var t = 0.0; t < secs; t += 0.05) {
      s.noPickup = 1;
      s.owner = null;
      s.ball = const Offset(kW / 2, kH / 2);
      s.ballV = Offset.zero;
      s.step(0.05, Offset.zero, passTap: false, shotPower: null, sprint: false);
    }
  }
  while (!s.penAiming) {
    tick(0.05);
  }
  final mine = <int>[], dives = <int>[];
  for (var i = 0; i < 4000 && !s.over; i++) {
    final before = [s.penKicks[0].length, s.penKicks[1].length];
    s.step(0.05, const Offset(-1, 0), passTap: s.penAiming && s.penTeam == 0, tackleTap: s.penAiming && s.penTeam == 1, shotPower: null, sprint: false);
    if (s.penKicks[0].length > before[0]) mine.add(s.penShot);
    if (s.penKicks[1].length > before[1]) dives.add(s.penDive);
  }
  return (mine, dives, s.pensDone);
}

/// Testler için: sadece kaleciye karşı belli mesafeden sert şutların gol oranı.
@visibleForTesting
double debugShotGoalRate(MatchTeam a, MatchTeam b, double dist, {int n = 200}) {
  var goals = 0;
  for (var i = 0; i < n; i++) {
    final s = _Sim(a, b)..intro = 0;
    final g = s.attackGoal(0);
    final shooter = s.players.firstWhere((p) => p.team == 0 && !p.gk);
    for (final p in s.players) {
      if (p != shooter && !(p.gk && p.team == 1)) p.pos = Offset(2, kH / 2 + (p.team == 0 ? 3 : -3));
    }
    shooter.pos = Offset(g.dx + (i % 5 - 2) * 2.0, g.dy + (g.dy < kH / 2 ? dist : -dist));
    s.owner = null;
    s.ball = shooter.pos;
    s.shoot(shooter, aimX: (i % 3 - 1) * 0.8, power: 0.9);
    final before = s.goals.length;
    for (var t = 0.0; t < 3 && s.goals.length == before && s.owner == null; t += 0.02) {
      s.step(0.02, Offset.zero, passTap: false, shotPower: null, sprint: false);
    }
    if (s.goals.length > before) goals++;
  }
  return goals / n;
}

/// Testler için: [n] maçı iki bilgisayar oynar. Dönen ortalamalar:
/// goller (a, b), şut, isabetli şut, faul, 5 birim içinde 3+ oyuncu olan sürenin
/// oranı, takım arkadaşlarının en yakın uzaklığı.
@visibleForTesting
Map<String, double> debugBotMatches(MatchTeam a, MatchTeam b, {int n = 20}) {
  final o = {for (final k in ['a', 'b', 'shots', 'target', 'fouls', 'crowd', 'mate', 'goalDist']) k: 0.0};
  var ticks = 0, goals = 0;
  for (var i = 0; i < n; i++) {
    final s = _Sim(a, b)
      ..allBots = true
      ..intro = 0;
    var seen = 0;
    while (s.time < _matchSeconds && !s.extra) {
      final live = s.shotDist;
      s.step(1 / 60, Offset.zero, passTap: false, shotPower: null, sprint: false);
      s.events.clear();
      if (s.goals.length > seen) {
        seen = s.goals.length;
        goals++;
        o['goalDist'] = o['goalDist']! + live;
      }
      if (s.pause > 0 || s.setPiece != null) continue;
      ticks++;
      if (s.players.where((p) => !p.gk && (p.pos - s.ball).distance < 5).length >= 4) o['crowd'] = o['crowd']! + 1;
      var m = 0.0;
      for (final p in s.players) {
        if (p.gk) continue;
        m += s.players.where((q) => q != p && q.team == p.team && !q.gk).map((q) => (q.pos - p.pos).distance).reduce(min);
      }
      o['mate'] = o['mate']! + m / 8;
    }
    o['a'] = o['a']! + s.goals.where((g) => g.team == 0).length;
    o['b'] = o['b']! + s.goals.where((g) => g.team == 1).length;
    o['shots'] = o['shots']! + s.shots[0] + s.shots[1];
    o['target'] = o['target']! + s.onTarget[0] + s.onTarget[1];
    o['fouls'] = o['fouls']! + s.fouls[0] + s.fouls[1];
  }
  for (final k in ['a', 'b', 'shots', 'target', 'fouls']) {
    o[k] = o[k]! / n;
  }
  o['crowd'] = o['crowd']! / max(1, ticks);
  o['mate'] = o['mate']! / max(1, ticks);
  o['goalDist'] = o['goalDist']! / max(1, goals);
  return o;
}

/// Testler için: bir insan oyuncunun iki oyun biçimi, [n] maçta gol ortalaması.
/// [far]: topu alınca hemen uzaktan vurur; değilse kaleye yaklaşıp vurur.
@visibleForTesting
(double, double) debugHumanStyle(MatchTeam a, MatchTeam b, {required bool far, int n = 20}) {
  var mine = 0, theirs = 0;
  for (var i = 0; i < n; i++) {
    final s = _Sim(a, b)..intro = 0;
    var cd = 0.0;
    while (s.time < _matchSeconds && !s.extra) {
      final c = s.controlled(), g = s.attackGoal(0);
      final d = g - c.pos, dist = d.distance;
      final own = s.owner == c;
      cd -= 1 / 60;
      var joy = Offset.zero, sprint = false, pass = false, tackle = false;
      double? shot;
      if (own) {
        joy = d / max(dist, 0.1);
        if (s.setPiece != null) {
          if (cd <= 0) pass = true;
        } else if (far ? dist < 38 : dist < 12) {
          if (cd <= 0) shot = 0.8;
        } else if (!far && s._pressure(c) < 3 && cd <= 0) {
          s.rng.nextBool() ? pass = true : tackle = true;
        }
        if (pass || tackle || shot != null) cd = 0.5;
      } else {
        final t = s.ball + s.ballV * 0.2 - c.pos;
        joy = t / max(t.distance, 0.1);
        if (cd <= 0 && s.owner != null && s.owner!.team == 1 && t.distance < 2.4) {
          tackle = true;
          cd = 0.6;
        }
        sprint = c.energy > 0.5;
      }
      s.step(1 / 60, joy, passTap: pass, shotPower: shot, sprint: sprint, tackleTap: tackle);
      s.events.clear();
    }
    mine += s.goals.where((g) => g.team == 0).length;
    theirs += s.goals.where((g) => g.team == 1).length;
  }
  return (mine / n, theirs / n);
}

/// Test: oyuncu yukarı koşarken joystick tam geriye çevrilir. Dönen: 0,3 sn
/// sonra yüzünün aşağı bakma oranı ve kaç birim geri koştuğu.
@visibleForTesting
(double, double) debugAboutFace(MatchTeam a, MatchTeam b) {
  final s = _Sim(a, b);
  final c = s.players.firstWhere((p) => p.team == 0 && !p.gk)
    ..pos = const Offset(kW / 2, kH / 2)
    ..face = const Offset(0, -1);
  void run(Offset j, double t) {
    for (var i = 0; i < t * 120; i++) {
      s._human(0, c, j, passTap: false, shotPower: null, sprint: false, tackleTap: false, dt: 1 / 120);
    }
  }

  run(const Offset(0, -1), 0.3);
  final y = c.pos.dy;
  run(const Offset(0, 1), 0.3);
  return (c.face.dy, c.pos.dy - y);
}

/// Test: santrada ([conceded] başlar) iki takımın birbirine en yakın iki
/// oyuncusunun arası ve orta yuvarlağın içindeki rakip sayısı.
@visibleForTesting
(double, int) debugKickoff(MatchTeam a, MatchTeam b, int conceded) {
  final s = _Sim(a, b)..kickoff(conceded);
  var near = double.infinity;
  for (final p in s.players.where((p) => p.team == 0)) {
    for (final q in s.players.where((q) => q.team == 1)) {
      near = min(near, (p.pos - q.pos).distance);
    }
  }
  return (near, s.players.where((p) => p.team != conceded && (p.pos - const Offset(kW / 2, kH / 2)).distance < kCircle).length);
}

/// Test: süre biterken top, [attack] ise senin oyuncunun ayağında rakip ceza
/// sahası önünde, değilse kendi yarında durur. [half]: 1, 2 = normal süre, 3, 4 = uzatma yarıları.
/// Dönen: gösterilen ek süre, saatteki yazı, düdüğe kadar geçen dakika; [lose]
/// verilirse top o dakikada rakip kaleciye geçer.
@visibleForTesting
({int shown, String clock, double played, bool over}) debugAdded(MatchTeam a, MatchTeam b, {required bool attack, int half = 2, double? lose, int goals = 0, PitchStyle pitch = PitchStyle.grass}) {
  const m = _Sim._minuteSeconds;
  final s = _Sim(a, b, pitch: pitch)
    ..intro = 0
    ..score0 = half < 3 ? 1 : 0
    ..period = half == 1 ? 1 : pitch.periods
    ..extra = half > 2
    ..extraHalf = half == 4;
  s
    .._lost = goals * 0.7
    ..time = s._halfEnd - 0.001;
  final me = s.players.firstWhere((p) => p.team == 0 && !p.gk), gk = s.players.firstWhere((p) => p.team == 1 && p.gk);
  final g = s.attackGoal(0), up = g.dy < kH / 2 ? 1.0 : -1.0;
  bool live() => half == 1 ? s.period == 1 : (half == 3 ? !s.extraHalf : !s.over && !s.pens);
  var played = 0.0, shown = 0, clock = '';
  while (live() && played < 60) {
    final lost = lose != null && played >= lose;
    me.pos = Offset(kW / 2, g.dy + up * (attack ? 18 : kH * 0.7));
    s
      ..setPiece = null
      ..owner = lost ? gk : me
      ..ball = lost ? gk.pos : me.pos;
    s.step(1 / 60, Offset.zero, passTap: false, shotPower: null, sprint: false);
    if (!live()) break;
    if (s.addedMinutes > 0) {
      shown = s.addedMinutes;
      clock = s.minuteText;
    }
    played += 1 / 60 / m;
  }
  return (shown: shown, clock: clock, played: played, over: s.over);
}
