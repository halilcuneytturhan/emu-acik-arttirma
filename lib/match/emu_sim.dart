import 'dart:math';

import 'package:flutter/material.dart';

import '../core/emu_moves.dart';
import '../core/models.dart';
import '../core/outfit.dart';
import '../core/wallet.dart';
import '../l10n/lang.dart';
import '../online/duel_net.dart';
import 'football_match.dart' show MatchTeam;
import 'tournament_screen.dart' show trUpper;

/// Oyunun kendi karakterleri açık artırmada: bulutların üstündeki adada kapışırlar.
bool isEmuCategory(Category c) => c.id == 'emu_characters';

/// Güç yapılırken gövdenin duruşu.
enum EmuPose { cast, spin, roll, punch, air }

/// Karakterin yalnız ona ait gücü. Nasıl çalıştığı [EmuSim._power] içinde.
class EmuKit {
  const EmuKit(this.name, this.desc, this.pose, this.len, this.range, [this.tune = 1]);
  final String name, desc;
  final EmuPose pose;

  /// Süresi (sn), bilgisayarın kullanacağı uzaklık ve denge çarpanı.
  final double len, range, tune;
}

/// 30 karakter, 30 ayrı güç. [EmuKit.tune] test/emu_fight_test.dart ile ayarlanır:
/// eşit puanda hiçbir güç öne geçmez, paralı karakter üstün olmaz.
const emuKits = <String, EmuKit>{
  'pamuk': EmuKit('HAVUÇ YAĞMURU', 'Rakibini kovalayan üç havuç fırlatır.', EmuPose.cast, .7, 9, 1.00),
  'tarcin': EmuKit('AYI KUCAĞI', 'Yakalar, sıkar ve uzağa fırlatır. Kenarda çok tehlikeli.', EmuPose.punch, 1.5, 3.6, 0.57),
  'mirnav': EmuKit('PATİ YAĞMURU', 'Göz açtırmadan art arda altı pati atar.', EmuPose.punch, 1.1, 3.8, 1.17),
  'vak': EmuKit('VAK ÇIĞLIĞI', 'Sersemletir: rakibin yönleri ters döner.', EmuPose.cast, .7, 6, 1.75),
  'vrak': EmuKit('DEV SIÇRAYIŞ', 'Göğe sıçrar, gölgesiyle takip edip tepene iner.', EmuPose.air, 1.35, 9, 1.00),
  'kizil': EmuKit('KUYRUK TUZAĞI', 'Yere üç tuzak kurar: basan olduğu yere bağlanır.', EmuPose.spin, .7, 5, 1.57),
  'zibo': EmuKit('UZAY IŞINI', 'Rakibi ışınla havaya kaldırır, sonra yere çakar.', EmuPose.cast, 1.5, 8, 1.00),
  'bip': EmuKit('ELEKTRİK ŞOKU', 'Çevresine dört kez elektrik saçar.', EmuPose.cast, 1.5, 4, 1.18),
  'roket': EmuKit('KALKIŞ', 'Roket gibi uçup rakibe çarpar ve patlar.', EmuPose.air, 1.5, 9, 1.27),
  'kral': EmuKit('KRAL FERMANI', 'Gökten art arda dört altın taç yağdırır.', EmuPose.cast, .7, 9, 0.49),
  'gece': EmuKit('AY IŞIĞI', 'Karanlığa karışır, üç kez arkandan çıkıp vurur.', EmuPose.punch, 1.5, 9, 0.79),
  'lokum': EmuKit('TATLI BAKIŞ', 'Rakibi büyüler: savunmasız hâlde sana yürür.', EmuPose.spin, .6, 7, 0.40),
  'fistik': EmuKit('TOMBUL DEV', 'Dört saniye dev olur: sert vurur, yerinden oynamaz.', EmuPose.cast, .6, 6, 1.35),
  'duman': EmuKit('SİS PERDESİ', 'Sisin içinde görünmez olur, rakip orada zehirlenir.', EmuPose.spin, .6, 5, 1.24),
  'kiraz': EmuKit('ÇEKİRDEK ATIŞI', 'Ağzından dokuz çekirdeği seri atar.', EmuPose.cast, 1.3, 8, 1.19),
  'bulut': EmuKit('SAĞANAK', 'Rakibin tepesine onu kovalayan yağmur bulutu koyar.', EmuPose.cast, .6, 9, 1.05),
  'piril': EmuKit('GÖZ KAMAŞTIR', 'Parlar: gözü kamaşan rakip vuruşlarını ıskalar.', EmuPose.spin, .7, 6, 1.00),
  'mercan': EmuKit('BALONCUK HAPSİ', 'Rakibi baloncuğa kapatır. Patlatırsan çok acır.', EmuPose.cast, .7, 8, 0.70),
  'dalga': EmuKit('DEV DALGA', 'Koca bir dalga yollar, önündekini kenara sürükler.', EmuPose.cast, .8, 8, 1.48),
  'inci': EmuKit('İNCİ KABUĞU', 'Kabuğuna girer: iyileşir, vurana hasarını geri yansıtır.', EmuPose.spin, .6, 5, 0.56),
  'yosun': EmuKit('DİP SARSINTISI', 'Yerden sıra sıra kaya çıkarır, rakibi havaya atar.', EmuPose.punch, .8, 8, 0.58),
  'lacivert': EmuKit('DERİN DALIŞ', 'Yerin altına dalar, sen yönetirsin; altından fırlar.', EmuPose.air, 1.6, 8, 0.46),
  'kopuk': EmuKit('KÖPÜK BANYOSU', 'Yeri köpükle kaplar: rakip kayar, duramaz.', EmuPose.spin, .6, 6, 0.74),
  'kor': EmuKit('ALEV TAKLASI', 'Taklayla çarpar, geçtiği yer yanar.', EmuPose.roll, .8, 7, 0.70),
  'buzul': EmuKit('YERİ DONDUR', 'Rakibi buza hapseder. İlk vuruş buzu kırar, çok acır.', EmuPose.cast, .8, 5, 1.16),
  'sakura': EmuKit('ÇİÇEK FIRTINASI', 'Çevresindeki hortum rakibi içine çeker, onu iyileştirir.', EmuPose.spin, .6, 5, 1.42),
  'neon': EmuKit('LAZER ŞOV', 'Çevresinde bir tur dönen lazer tarar.', EmuPose.cast, 1.7, 7, 1.63),
  'altin_bip': EmuKit('ALTIN YUMRUK', 'Dev yumruğunu fırlatır; dönerken de çarpar.', EmuPose.punch, .8, 9, 1.00),
  'zumrut': EmuKit('MÜCEVHER KAFESİ', 'Rakibin çevresine kristal örer, sonra patlatır.', EmuPose.cast, .8, 8, 1.60),
  'simsek': EmuKit('YILDIRIM', 'Üç yıldırım düşürür ve kısa süre çok hızlanır.', EmuPose.cast, .7, 9, 1.00),
};

enum EmuAct { idle, jab, heavy, guard, dodge, power, recover, hurt, down, shoot, mount, pinned, grabbed, fall, dead }

/// Üstündeki etkiler; değeri kalan saniye.
enum EmuFx { stun, freeze, burn, poison, slow, confuse, charm, root, blind, bubble, slick, giant, reflect, haste, rage, smoke }

class EmuInput {
  const EmuInput({this.joy = Offset.zero, this.jab = false, this.heavy = false, this.power = false, this.dodge = false, this.take = false, this.guard = false});
  final Offset joy;

  /// [guard] basılı tutulur, diğerleri dokunuş.
  final bool jab, heavy, power, dodge, take, guard;
  bool get tap => jab || heavy || power || dodge || take;
}

class EmuFighter {
  EmuFighter(this.item, Category cat, this.side) : id = item.id.split('.').last, c = characterById(item.id.split('.').last)!, kit = emuKits[item.id.split('.').last]!, role = item.role ?? '' {
    var sum = 0.0, w = 0.0;
    for (final k in cat.criteria.where((k) => !k.computed)) {
      sum += (item.scores[k.key] ?? 5) * k.weight;
      w += k.weight;
    }
    overall = w == 0 ? 5 : sum / w;
    double s(String k) => (item.scores[k] ?? 5).toDouble();
    damage = -1.3 + s('power') * .42 + overall;
    speed = 5 + s('speed') * .28;
    maxHp = (-15 + s('defense') * 6 + overall * 16) * 2.8;
    hp = maxHp;
  }

  final Item item;
  final String id, role;
  final EmuCharacter c;
  final EmuKit kit;
  final int side;
  late final double overall, damage, speed, maxHp;
  late double hp;

  /// Karakter oyuncunun kendisinin: kendi kıyafeti ve özel sevinciyle çıkar.
  bool own = false;
  Outfit? outfit;
  EmuCheer get cheer => own ? EmuCheer.of(c) : const EmuCheer('', EmuMove.hop, EmuSpark.confetti);

  // Rolün özelliği
  bool get striker => role == 'Vurucu';
  bool get quick => role == 'Hızlı';
  bool get tough => role == 'Dayanıklı';
  bool get wizard => role == 'Büyücü';
  bool get support => role == 'Destek';

  Offset pos = Offset.zero, vel = Offset.zero, dir = Offset.zero;

  /// Çevrimiçi: öbür telefonun son bildirdiği yer ve yön.
  Offset? net;
  double netFace = 0;
  double z = 0, vz = 0, face = 0, gait = 0, walk = 0;
  double stamina = 1, guard = 1, power = .25, safe = 0, flash = 0, dealt = 0;
  EmuAct act = EmuAct.idle;
  double t = 0, was = 0, len = 0, guardT = 0;

  /// Yerde: kurtulma ölçeri, üstündekinin son yumruğundan beri geçen süre;
  /// joystick'in bir önceki uzaklığı.
  double grip = 0, punchT = 9, _joyWas = 0;

  /// Yorgun dövüşçü yavaşlar, vuruşu hafifler.
  bool get tired => stamina < .18;

  /// Yumruk zinciri (0,1,2), vuruş değdi mi, saklanan tuş.
  int stage = 0;
  bool hit = false, hidden = false;
  EmuInput? next;
  double nextT = 0;

  /// Üst üste yediği darbe ve en son yaptığı kombo.
  int taken = 0, barrier = 0, combo = 0;
  double comboT = 0;
  final fx = <EmuFx, double>{};

  bool has(EmuFx f) => (fx[f] ?? 0) > 0;
  double get q => len <= 0 ? 0 : (t / len).clamp(0.0, 1.0);
  bool get held => has(EmuFx.stun) || has(EmuFx.freeze) || has(EmuFx.bubble) || act == EmuAct.grabbed;
  bool get free => act == EmuAct.idle && !held && z <= 0;
  double get scale => has(EmuFx.giant) ? 1.5 : 1;

  void start(EmuAct a, double seconds) {
    act = a;
    t = was = 0;
    len = seconds;
  }
}

/// Uçan şey: havuç, çekirdek, yumruk, dalga, baloncuk.
class EmuShot {
  EmuShot(this.kind, this.by, this.pos, this.vel, {this.r = .8, this.life = 2, this.dmg = 0, this.push = 3, this.lift = 0, this.homing = 0, this.z = 2, this.pierce = false, this.fx, this.fxT = 0});
  final String kind;
  final EmuFighter by;
  Offset pos, vel;
  final double r, dmg, push, lift, homing, z, fxT;
  final bool pierce;
  final EmuFx? fx;
  double life, age = 0, cd = 0;
  bool back = false, gone = false;
}

/// Yerdeki alan: tuzak, ateş, sis, köpük, düşecek taç…
class EmuZone {
  EmuZone(this.kind, this.by, this.pos, this.r, {this.delay = 0, this.life = .4, this.dmg = 0, this.push = 0, this.lift = 0, this.every = 0, this.fx, this.fxT = 0, this.follow, this.chase = 0, this.spin = 0});
  final String kind;
  final EmuFighter by;
  Offset pos;
  final double r, delay, life, dmg, push, lift, every, fxT, chase, spin;
  final EmuFx? fx;

  /// Peşinden gittiği dövüşçü.
  final EmuFighter? follow;
  double age = 0, cd = 0;
  bool done = false;
  bool get live => age >= delay;
}

/// Adaya düşen ödül.
class EmuGift {
  EmuGift(this.kind, this.pos);
  final String kind; // heart, bolt, star, shield
  final Offset pos;
  double age = 0;
}

class EmuFloat {
  EmuFloat(this.pos, this.z, this.text, this.color, this.big);
  final Offset pos;
  final double z;
  final String text;
  final Color color;
  final bool big;
  double t = 0;
}

class EmuDust {
  EmuDust(this.pos, this.vel, this.z, this.vz, this.r, this.c, this.life);
  Offset pos, vel;
  double z, vz, r, life, age = 0;
  final Color c;
}

class EmuRing {
  EmuRing(this.pos, this.r, this.c);
  final Offset pos;
  final double r;
  final Color c;
  double age = 0;
}

const _gold = Color(0xFFFFE15A), _green = Color(0xFF7CE38B), _blue = Color(0xFF7FD4FF), _red = Color(0xFFFF7A6A);

/// Ada dövüşü: üç raunt, bire bir. Yumruk < kalkan < tekme ve yere alma <
/// yumruk; üçüncü yumruk havaya kaldırır; yerde üstteki vurur, alttaki
/// kurtulmaya çalışır; kenardan düşen canından olur.
class EmuSim implements DuelSim {
  EmuSim(Category c, MatchTeam me, MatchTeam rival, {int? seed}) : rng = Random(seed) {
    EmuFighter f(MatchTeam t, int s) => EmuFighter(t.lead ?? t.items.whereType<Item>().firstWhere((x) => emuKits.containsKey(x.id.split('.').last)), c, s);
    fighters = [f(me, 0), f(rival, 1)];
    _place(0);
    _place(1);
  }

  static const radius = 10.5, center = Offset(20, 30), reach = 4.1;
  final Random rng;
  late final List<EmuFighter> fighters;
  final events = <String>[];
  final shots = <EmuShot>[];
  final zones = <EmuZone>[];
  final gifts = <EmuGift>[];
  final floats = <EmuFloat>[];
  final dust = <EmuDust>[];
  final rings = <EmuRing>[];
  double time = 0, intro = 2.6, left = roundLen, rest = 0, shake = 0, slow = 0, bannerT = 0, _giftT = 9;
  /// Afiş kalıbı: {0} karakter adı (ya da sayı), {1} gücünün adı. Herkes kendi
  /// dilinde okusun diye çizilirken çevrilir.
  String _banner = '';
  int _bSide = 0, _bN = 0;
  String get banner => _banner.isEmpty ? '' : Lf(_banner, {'0': _bN > 0 ? _bN : trUpper(cur(_bSide).c.name), '1': L(cur(_bSide).kit.name)});

  /// İki tarafı da insan oynuyor: iki yumruk da aynı hızda.
  bool duo = false;
  bool over = false, byTime = false, ko = false;
  int round = 1;

  /// Alınan rauntlar ve raunt başındaki hasar.
  final wins = [0, 0], _from = [0.0, 0.0];
  static const rounds = 3, roundLen = 40.0;
  final _think = [0.0, 0.0], _strafe = [1.0, -1.0], _hold = [0.0, 0.0];

  EmuFighter cur(int s) => fighters[s];
  (int, int) get score => (wins[0], wins[1]);

  void _end() {
    over = true;
    _event('end');
  }

  /// Pes ettiren kazanır; üç raunt biterse çok raunt alan. Berabere bitmez.
  (int, int) result() => ko ? (cur(0).hp > 0 ? (1, 0) : (0, 1)) : score;

  // ------------------------------------------------------------- yardımcılar

  void _reset(EmuFighter b) => b
    ..act = EmuAct.idle
    ..fx.clear()
    ..z = 0
    ..vz = 0
    ..vel = Offset.zero
    ..taken = 0
    ..guard = 1
    ..hidden = false
    ..next = null;

  void _place(int s) {
    final b = cur(s);
    final from = Offset(s == 0 ? -1 : 1, 0);
    _reset(b);
    b
      ..pos = center + from * 4
      ..safe = 0
      ..face = (-from).direction;
  }

  void say(String s, {int side = 0, int n = 0}) {
    _banner = s;
    _bSide = side;
    _bN = n;
    bannerT = 1.5;
  }

  void _pop(EmuFighter b, String s, Color c, {bool big = true}) => _float(b.pos, b.z + 4.6, s, c, big);

  void _float(Offset p, double z, String s, Color c, bool big) {
    floats.add(EmuFloat(p, z, s, c, big));
    cues.add(['f', ..._xy(p), net2(z), s, c.toARGB32(), big]);
  }

  void _ring(EmuRing r) {
    rings.add(r);
    cues.add(['r', ..._xy(r.pos), net2(r.r), r.c.toARGB32()]);
  }

  void _event(String e) {
    events.add(e);
    cues.add(['e', e]);
  }

  void puff(Offset p, int n, Color c, {double z = .2, double v = 3}) {
    if (n > 1) cues.add(['p', ..._xy(p), n, c.toARGB32(), net2(z), net2(v)]);
    _dust(p, n, c, z, v);
  }

  void _dust(Offset p, int n, Color c, double z, double v) {
    if (!effects) return;
    for (var i = 0; i < n && dust.length < 110; i++) {
      final a = rng.nextDouble() * 2 * pi, s = 1 + rng.nextDouble() * v;
      dust.add(EmuDust(p + Offset.fromDirection(a, .4), Offset.fromDirection(a, s), z, 1 + rng.nextDouble() * 3, .14 + rng.nextDouble() * .22, c, .4 + rng.nextDouble() * .4));
    }
  }

  /// Ayarlardaki "Efektler" kapalıysa toz çıkmaz.
  bool effects = true;

  void _burst(Offset p, double r, Color c) {
    _ring(EmuRing(p, r, c));
    puff(p, 14, c, v: r);
    shake = max(shake, .4);
  }

  void give(EmuFighter b, EmuFx f, double seconds) {
    if (b.has(EmuFx.giant) && const {EmuFx.stun, EmuFx.bubble, EmuFx.root, EmuFx.slick}.contains(f)) seconds *= .4;
    b.fx[f] = max(b.fx[f] ?? 0, seconds);
    if (const {EmuFx.stun, EmuFx.freeze, EmuFx.bubble}.contains(f) && b.act != EmuAct.fall && b.act != EmuAct.dead) {
      b.act = EmuAct.idle;
      b.hidden = false;
    }
  }

  /// Vuruşun tek kapısı. [by] kalkanı kırar ([heavy]) ya da [special] güçtür.
  bool hurt(EmuFighter b, EmuFighter o, double dmg, {double push = 3, double lift = 0, bool heavy = false, bool special = false, Offset? from}) {
    if (o.hp <= 0 || o.safe > 0 || o.hidden || o.act == EmuAct.fall || o.act == EmuAct.dodge && !special) return false;
    if (b.has(EmuFx.blind) && !special && rng.nextDouble() < .7) {
      _pop(b, 'ISKA!', const Color(0xFFB8C4D6));
      return false;
    }
    final d = o.pos - (from ?? b.pos), n = d.distance < .01 ? Offset.fromDirection(b.face) : d / d.distance;
    // Kalkan: önden gelen darbeyi tutar; tam zamanında açan rakibi sersemletir.
    if (o.act == EmuAct.guard && cos((-n).direction - o.face) > -.2) {
      if (o.guardT < .17 && !special) {
        _pop(o, 'TAM ZAMANINDA!', _gold);
        give(b, EmuFx.stun, .95);
        o.power = min(1, o.power + .22);
        _burst(o.pos, 2.5, _gold);
        _event('parry');
        return false;
      }
      if (heavy && !special) {
        o.guard = 0;
        give(o, EmuFx.stun, 1.05);
        _pop(o, 'KALKAN KIRILDI!', _red);
        _event('heavy');
        shake = .5;
      } else {
        o.guard -= special ? .4 : .16;
        o.vel += n * push * .6;
        _event('block');
        puff(Offset.lerp(o.pos, b.pos, .3)!, 5, _blue, z: 2);
        dmg *= special ? .35 : .08;
        o.hp = max(1, o.hp - dmg);
        b.dealt += dmg;
        if (o.guard <= 0) {
          o.guard = 0;
          give(o, EmuFx.stun, .9);
          _pop(o, 'KALKAN KIRILDI!', _red);
        }
        return false;
      }
    }
    if (o.barrier > 0) {
      o.barrier--;
      _pop(o, 'KORUNDU!', _blue);
      puff(o.pos, 8, _blue, z: 2);
      _event('block');
      return false;
    }
    if (o.has(EmuFx.freeze) && !special) {
      o.fx.remove(EmuFx.freeze);
      dmg *= 2.1;
      push += 5;
      _pop(o, 'BUZ KIRILDI!', _blue);
      puff(o.pos, 22, const Color(0xFFCDF3FF), z: 2);
    }
    if (o.has(EmuFx.bubble) && !special) {
      o.fx.remove(EmuFx.bubble);
      dmg *= 2.1;
      push += 5;
      _pop(o, 'PAT!', _blue);
      puff(o.pos, 18, const Color(0xFFBDEBFF), z: 3);
    }
    if (b.tired && !special) dmg *= .75;
    if (o.has(EmuFx.charm)) dmg *= 1.25;
    if (b.has(EmuFx.rage)) dmg *= 1.3;
    if (b.has(EmuFx.giant)) dmg *= 1.35;
    if (o.has(EmuFx.giant)) dmg *= .7;
    if (o.has(EmuFx.reflect) && !special) {
      final back = dmg * .6;
      dmg *= .4;
      b.hp = max(1, b.hp - back);
      b.flash = .1;
      o.dealt += back;
      _float(b.pos, b.z + 4, '-${back.round()}', const Color(0xFFE7D9FF), false);
      b.vel -= n * 5;
    }
    // Uzayan kombo zayıflar: sonsuza kadar vurulmaz.
    dmg *= max(.45, 1 - o.taken * .08) * (.92 + rng.nextDouble() * .16);
    o.taken++;
    b.combo = b.comboT > 0 ? b.combo + 1 : 1;
    b.comboT = 1.1;
    b.dealt += min(dmg, o.hp);
    o.hp -= dmg;
    o.flash = .1;
    if (o.act == EmuAct.power && !special && o.t < o.len * .4 && !heavy) lift = 0; // güç başlarken hafif darbe bozmaz
    final gain = o.hp < o.maxHp * .3 ? 1.7 : 1.0;
    b.power = min(1, b.power + (special ? 0 : .055) * (b.wizard ? 1.3 : 1));
    o.power = min(1, o.power + .045 * gain);
    final double firm = (o.tough ? .7 : 1.0) * (o.has(EmuFx.giant) ? .15 : 1.0);
    o.vel += n * push * firm;
    _float(o.pos, o.z + 3.4, '-${max(1, dmg.round())}', heavy || special ? const Color(0xFFFFB13A) : Colors.white, heavy || special);
    puff(o.pos, heavy || lift > 0 ? 9 : 4, const Color(0xFFFFF3C4), z: o.z + 1.6);
    _event(heavy || special || lift > 0 ? 'heavy' : 'hit');
    shake = max(shake, heavy || special ? .45 : .14);
    if (o.hp <= 0) {
      o
        ..hp = 0
        ..hidden = false
        ..fx.clear()
        ..start(EmuAct.dead, 1.5);
      slow = .8;
      shake = .8;
      _event(o.side == 1 ? 'ko_them' : 'ko_me');
      say('{0} PES ETTİ!', side: o.side);
      return true;
    }
    if (o.has(EmuFx.freeze) || o.has(EmuFx.bubble) || o.act == EmuAct.grabbed) return true;
    if (o.act == EmuAct.power && !heavy && lift == 0) return true;
    if (o.has(EmuFx.giant)) return true;
    o.hidden = false;
    if (lift > 0 || o.z > 0) {
      o.vz = max(o.vz, (lift > 0 ? lift : 5.2) * max(.3, 1 - o.taken * .09));
      o.z = max(o.z, .1);
      o.start(EmuAct.hurt, 9);
    } else if (heavy) {
      o.start(EmuAct.down, .75);
    } else {
      o.start(EmuAct.hurt, .3);
    }
    if (o.taken >= 9) {
      o.safe = .9; // kombo sınırı
      _pop(b, 'MÜTHİŞ KOMBO!', _gold);
    }
    return true;
  }

  // ------------------------------------------------------------------- akış

  /// Yazı, toz ve sarsıntı: dövüşten bağımsız akar.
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
    for (final r in rings) {
      r.age += dt;
    }
    rings.removeWhere((r) => r.age > .4);
    for (final s in [0, 1]) {
      final b = cur(s);
      b.flash = max(0, b.flash - dt);
      if (b.hp <= 0) b.t += dt;
    }
  }

  /// Girdisi verilmeyen tarafı bilgisayar oynatır.
  void step(double dt, EmuInput? me, {EmuInput? foe}) {
    time += dt;
    _flow(dt);
    if (over) {
      cur(result().$1 > result().$2 ? 0 : 1).walk = 0;
      return;
    }
    if (intro > 0) {
      intro -= dt;
      if (intro <= 0) {
        _event('start');
      }
      return;
    }
    for (final s in [0, 1]) {
      final b = cur(s), o = cur(1 - s);
      if (b.hp > 0) continue;
      ko = true;
      o
        ..walk = 0
        ..z = max(0, o.z - 9 * dt);
      if (o.act != EmuAct.idle && o.hp > 0) {
        o
          ..act = EmuAct.idle
          ..hidden = false;
      }
      if (b.t >= 1.5) _end();
      return;
    }
    if (rest > 0) {
      // Raunt arası: köşelerde soluklanırlar.
      rest -= dt;
      for (final b in fighters) {
        b
          ..stamina = 1
          ..hp = min(b.maxHp, b.hp + b.maxHp * .035 * dt)
          ..walk = 0;
        _turn(b, cur(1 - b.side).pos - b.pos, dt);
      }
      if (rest <= 0) {
        round++;
        left = roundLen;
        say('RAUNT {0}', n: round);
        _event('start');
      }
      return;
    }
    left -= dt;
    if (left <= 0) {
      left = 0;
      final a = cur(0), b = cur(1), x = a.dealt - _from[0], y = b.dealt - _from[1];
      wins[x == y ? (a.hp / a.maxHp >= b.hp / b.maxHp ? 0 : 1) : (x > y ? 0 : 1)]++;
      _from.setAll(0, [a.dealt, b.dealt]);
      _event('end');
      shots.clear();
      zones.clear();
      if (round >= rounds) {
        byTime = true;
        _end();
        return;
      }
      rest = 3;
      say('RAUNT SONU');
      _place(0);
      _place(1);
      return;
    }
    // Destek rolündekiler dövüşürken yavaşça iyileşir.
    for (final b in fighters) {
      if (b.support) b.hp = min(b.maxHp, b.hp + .35 * dt);
    }
    _gifts(dt);
    final a = cur(0), b = cur(1), ia = me ?? _brain(0, dt), ib = foe ?? _brain(1, dt);
    _drive(a, b, ia, dt);
    _drive(b, a, ib, dt);
    _things(dt);
    _separate(a, b);
  }

  void _gifts(double dt) {
    _giftT -= dt;
    if (_giftT <= 0 && gifts.length < 2) {
      _giftT = 11 + rng.nextDouble() * 5;
      gifts.add(EmuGift(const ['heart', 'bolt', 'star', 'shield'][rng.nextInt(4)], center + Offset.fromDirection(rng.nextDouble() * 2 * pi, 2 + rng.nextDouble() * 5)));
    }
    for (final g in gifts) {
      g.age += dt;
    }
    gifts.removeWhere((g) {
      if (g.age > 14) return true;
      if (g.age < .7) return false;
      for (final s in [0, 1]) {
        final f = cur(s);
        if (f.hp <= 0 || f.hidden || f.z > 1 || (f.pos - g.pos).distance > 1.9) continue;
        switch (g.kind) {
          case 'heart':
            f.hp = min(f.maxHp, f.hp + f.maxHp * .16);
            _pop(f, 'CAN!', _green);
          case 'bolt':
            f.power = min(1, f.power + .5);
            _pop(f, 'GÜÇ DOLDU!', _gold);
          case 'star':
            give(f, EmuFx.rage, 6);
            _pop(f, 'ÖFKE!', _red);
          case 'shield':
            f.barrier = 2;
            _pop(f, 'KORUMA!', _blue);
        }
        _event('gift');
        puff(g.pos, 12, _gold, z: 1);
        return true;
      }
      return false;
    });
  }

  void _separate(EmuFighter a, EmuFighter b) {
    if (a.hidden || b.hidden || a.hp <= 0 || b.hp <= 0 || a.act == EmuAct.pinned || b.act == EmuAct.pinned || a.act == EmuAct.fall || b.act == EmuAct.fall || (a.z - b.z).abs() > 2.6) return;
    final d = b.pos - a.pos, m = 1.6 * (a.scale + b.scale);
    if (d.distance >= m) return;
    final n = d.distance < .01 ? const Offset(1, 0) : d / d.distance, k = (m - d.distance) / 2;
    a.pos -= n * k;
    b.pos += n * k;
    _clamp(a);
    _clamp(b);
  }

  /// Yürüyen kenarda durur; savrulan adadan düşer.
  void _clamp(EmuFighter b) {
    final d = b.pos - center;
    if (d.distance <= radius) return;
    final n = d / d.distance, out = b.vel.dx * n.dx + b.vel.dy * n.dy;
    if (out > 3.2 && b.hp > 0 && b.act != EmuAct.fall && b.safe <= 0 && !b.hidden && !b.has(EmuFx.giant)) {
      b
        ..fx.clear()
        ..start(EmuAct.fall, 1.1)
        ..vz = 3
        ..vel = n * 5;
      _pop(b, 'ADADAN DÜŞTÜ!', _red);
      _event('fall');
      return;
    }
    if (b.act != EmuAct.fall) b.pos = center + n * radius;
  }

  void _turn(EmuFighter b, Offset to, double dt, [double k = 12]) {
    if (to.distance < .01) return;
    final d = to.direction - b.face, a = atan2(sin(d), cos(d));
    b.face += a * min(1, dt * k);
  }

  void _drive(EmuFighter b, EmuFighter o, EmuInput inp, double dt) {
    if (b.hp <= 0) return;
    b.was = b.t;
    b.t += dt;
    b.safe = max(0, b.safe - dt);
    b.comboT = max(0, b.comboT - dt);
    if (b.comboT <= 0) b.combo = 0;
    b.stamina = min(1, b.stamina + dt * (b.quick ? .32 : .24));
    if (b.act != EmuAct.guard) b.guard = min(1, b.guard + dt * .16);
    b.power = min(1, b.power + dt * (b.wizard ? .04 : .03) * (b.hp < b.maxHp * .3 ? 1.7 : 1));
    if (b.has(EmuFx.burn)) b.hp = max(1, b.hp - 3 * dt);
    if (b.has(EmuFx.poison)) b.hp = max(1, b.hp - 3 * dt);
    b.fx.updateAll((k, v) => v - dt);
    b.fx.removeWhere((k, v) => v <= 0);
    // Savrulma: köpükte ve buzda daha uzun kayar.
    b.vel *= exp(-(b.z > 0 ? 1.8 : (b.has(EmuFx.slick) ? 1.6 : 5)) * dt);
    b.pos += b.vel * dt;
    if (b.act == EmuAct.fall) {
      b
        ..vz -= 26 * dt
        ..z += b.vz * dt;
      if (b.t >= b.len) {
        final loss = b.maxHp * .16;
        o.dealt += min(loss, b.hp);
        b.hp -= loss;
        final d = center - o.pos;
        b
          ..pos = center + (d.distance < 1 ? const Offset(1, 0) : d / d.distance) * 4.5
          ..z = 0
          ..vz = 0
          ..vel = Offset.zero
          ..safe = 1.3
          ..taken = 0
          ..act = EmuAct.idle;
        _burst(b.pos, 2.5, Colors.white);
        if (b.hp <= 0) {
          b
            ..hp = 0
            ..start(EmuAct.dead, 1.5);
          slow = .6;
          _event(b.side == 1 ? 'ko_them' : 'ko_me');
          say('{0} PES ETTİ!', side: b.side);
        }
      }
      return;
    }
    if (b.act != EmuAct.power && b.act != EmuAct.grabbed && !b.has(EmuFx.bubble) && (b.z > 0 || b.vz > 0)) {
      b
        ..vz -= 19 * dt
        ..z += b.vz * dt;
      if (b.z <= 0) {
        b
          ..z = 0
          ..vz = 0;
        puff(b.pos, 8, const Color(0xFFD8E8B0));
        if (b.act == EmuAct.hurt) b.start(EmuAct.down, .55);
      }
    }
    _clamp(b);
    if (b.act == EmuAct.fall) return;
    final to = o.pos - b.pos;
    if (b.has(EmuFx.bubble)) {
      b
        ..z = min(2.2, b.z + dt * 3)
        ..walk = 0;
      return;
    }
    if (b.has(EmuFx.stun) || b.has(EmuFx.freeze)) {
      b.walk = 0;
      return;
    }
    var joy = inp.joy;
    if (b.has(EmuFx.confuse)) joy = -joy;
    if (b.has(EmuFx.charm)) {
      inp = const EmuInput();
      joy = to.distance > 3.3 ? to / to.distance * .55 : Offset.zero;
    }
    if (b.act != EmuAct.idle && b.act != EmuAct.guard && inp.tap) {
      b
        ..next = inp
        ..nextT = .28;
    }
    b.nextT -= dt;
    if (b.act == EmuAct.idle && b.next != null) {
      final n = b.next!;
      if (b.nextT > 0) inp = EmuInput(joy: inp.joy, jab: n.jab, heavy: n.heavy, power: n.power, dodge: n.dodge, take: n.take, guard: inp.guard);
      b.next = null;
    }
    final m = min(1.0, joy.distance);
    switch (b.act) {
      case EmuAct.idle:
        if (b.z > 0) break;
        b.taken = 0;
        final cost = b.quick ? .18 : .25;
        if (inp.take && b.stamina >= .25 && !b.has(EmuFx.root)) {
          b
            ..stamina -= .25
            ..hit = false
            ..start(EmuAct.shoot, .5);
          _turn(b, to, 1);
        } else if (inp.dodge && b.stamina >= cost && !b.has(EmuFx.root)) {
          b
            ..stamina -= cost
            ..dir = m > .2 ? joy / joy.distance : -to / max(.01, to.distance)
            ..start(EmuAct.dodge, .32);
          puff(b.pos, 6, const Color(0xFFD8E8B0));
          _event('dodge');
        } else if (inp.power && b.power >= 1) {
          b
            ..power = 0
            ..hit = false
            ..stage = 0
            ..dir = Offset.fromDirection(to.direction)
            ..start(EmuAct.power, b.kit.len);
          _turn(b, to, 1);
          say('{0}: {1}!', side: b.side);
          _event('power');
        } else if (inp.heavy && b.stamina >= .3) {
          b
            ..stamina -= .3
            ..hit = false
            ..stage = to.distance < 3.9 ? 1 : 0 // yakında döner tekme, uzakta uçan tekme
            ..start(EmuAct.heavy, .62);
        } else if (inp.jab) {
          b
            ..stage = 0
            ..stamina = max(0, b.stamina - .04)
            ..hit = false
            ..start(EmuAct.jab, .3);
        } else if (inp.guard && b.guard > .12) {
          b
            ..guardT = 0
            ..start(EmuAct.guard, 0);
        } else {
          if (inp.power && b.side == 0) _pop(b, 'Dolmadı', const Color(0xFFB8C4D6), big: false);
          if (m > .08 && !b.has(EmuFx.root)) {
            final n = joy / joy.distance;
            var v = b.speed * m * (b.tired ? .82 : 1);
            if (b.has(EmuFx.slow)) v *= .5;
            if (b.has(EmuFx.haste)) v *= 1.5;
            if (b.has(EmuFx.giant)) v *= .75;
            if (b.has(EmuFx.slick)) {
              b.vel += n * v * 2 * dt; // köpükte fren tutmaz
            } else {
              b.pos += n * v * dt;
            }
            b
              ..gait += v * dt * 1.7
              ..walk = m;
            _turn(b, to.distance < 7 ? to : n, dt);
          } else {
            b.walk = max(0, b.walk - dt * 5);
            _turn(b, to, dt);
          }
        }
      case EmuAct.jab:
        b.walk = 0;
        final last = b.stage == 2, hitAt = b.side == 0 || duo ? .08 : (b.stage == 0 ? .17 : .1);
        _turn(b, to, dt);
        if (b.t < .16 && to.distance > 3.3 * b.scale) b.pos += Offset.fromDirection(b.face) * 8 * dt;
        if (!b.hit && b.t >= hitAt && b.t < hitAt + .12 && _near(b, o, reach)) {
          b.hit = true;
          hurt(b, o, b.damage * (last ? 1.35 * (b.striker ? 1.2 : 1) : .8), push: last ? 6 : 2.4, lift: last && o.z <= 0 ? 8.6 : 0);
        }
        if (b.t >= b.len) {
          if (b.next?.jab == true && b.nextT > 0 && b.stage < 2) {
            b
              ..next = null
              ..stage += 1
              ..stamina = max(0, b.stamina - .04)
              ..hit = false
              ..start(EmuAct.jab, b.stage == 2 ? .42 : .28);
          } else if (b.hit && b.next != null && b.nextT > 0) {
            b.act = EmuAct.idle; // değen yumruktan başka hamleye geçilir
          } else {
            b.start(EmuAct.recover, b.hit ? .1 : .2);
          }
        }
      case EmuAct.heavy:
        b.walk = 0;
        // Hazırlık .24 sn: yumruk yiyen yarıda kalır.
        if (b.t < .24) {
          _turn(b, to, dt);
        } else {
          if (!b.hit) b.pos += Offset.fromDirection(b.face) * (b.stage == 1 ? 5 : 15) * (1 - b.q * .5) * dt;
          if (!b.hit && _near(b, o, 3.8)) {
            b.hit = true;
            hurt(b, o, b.damage * 1.5, push: 13, heavy: true);
          }
        }
        if (b.t >= b.len) b.start(EmuAct.recover, b.hit ? .15 : .42);
      case EmuAct.guard:
        b
          ..guardT += dt
          ..walk = 0
          ..guard = b.guard - dt * .07;
        _turn(b, to, dt);
        // Kalkan basılıyken joystick'i yana çekmek: sıyrılma.
        final slip = inp.dodge || inp.guard && m > .55 && b._joyWas < .3;
        if (slip || !inp.guard && b.guardT > .2 || b.guard <= 0) {
          b.act = EmuAct.idle;
          if (slip) {
            b
              ..next = const EmuInput(dodge: true)
              ..nextT = .1;
          }
        }
      case EmuAct.dodge:
        b
          ..pos += b.dir * (b.speed * 1.8 + 4) * (1 - b.q * .6) * dt
          ..gait += dt * 18;
        if (b.t >= b.len) b.act = EmuAct.idle;
      case EmuAct.power:
        b.walk = 0;
        _power(b, o, joy, dt);
        if (b.act == EmuAct.power && b.t >= b.len) {
          b
            ..hidden = false
            ..z = 0
            ..vz = 0
            ..start(EmuAct.recover, .22);
        }
      case EmuAct.shoot:
        // Bacağa dalar: kalkan tutmaz, tam zamanında açılan kalkan ve yumruk durdurur.
        b.walk = 0;
        if (b.t < .1) _turn(b, to, dt);
        if (b.t > .08 && !b.hit) b.pos += Offset.fromDirection(b.face) * 13 * (1 - b.q * .6) * dt;
        if (!b.hit && b.t > .1 && _near(b, o, 3.7) && o.z <= 0 && o.safe <= 0 && !o.hidden && !o.has(EmuFx.giant) && const {EmuAct.idle, EmuAct.guard, EmuAct.jab, EmuAct.heavy, EmuAct.recover, EmuAct.hurt, EmuAct.shoot}.contains(o.act)) {
          b.hit = true;
          if (o.act == EmuAct.guard && o.guardT < .17) {
            _pop(o, 'SAVUŞTURDU!', _gold);
            give(b, EmuFx.stun, .8);
            _event('parry');
          } else {
            o.fx.clear();
            o.act = EmuAct.idle;
            hurt(b, o, b.damage * .9, push: 0, special: true);
            if (o.hp > 0) {
              _pop(o, 'YERE ALDI!', _gold);
              puff(o.pos, 14, const Color(0xFFD8D2C4));
              shake = .5;
              o
                ..grip = 0
                ..vel = Offset.zero
                ..start(EmuAct.pinned, 9);
              b
                ..punchT = 9
                ..stage = 0
                ..start(EmuAct.mount, 2.8);
            }
          }
        }
        if (b.act == EmuAct.shoot && b.t >= b.len) b.start(EmuAct.recover, .4);
      case EmuAct.mount:
        // Üstte: yumruk tuşu yağdırır, tekme tuşu dirsek indirir.
        b.walk = 0;
        final f = Offset.fromDirection(b.face);
        b
          ..punchT += dt
          ..vel = Offset.zero
          ..pos = Offset.lerp(b.pos, o.pos + f * 1.05, min(1, dt * 14))!;
        if (o.act != EmuAct.pinned) {
          b.start(EmuAct.recover, .2);
          break;
        }
        final elbow = inp.heavy && b.stamina >= .12;
        if ((inp.jab || elbow) && b.punchT > (b.stage > 1 ? .5 : .27)) {
          b
            ..punchT = 0
            ..stage = elbow ? 2 : (b.stage == 0 ? 1 : 0)
            ..stamina = max(0, b.stamina - (elbow ? .12 : .035));
          final at = o.t, g = o.grip;
          hurt(b, o, b.damage * (elbow ? .85 : .45), push: 0, special: true);
          if (o.hp <= 0) break;
          o
            ..act = EmuAct.pinned
            ..t = at
            ..grip = g;
        }
        if (o.grip >= 1 || b.t >= b.len) {
          final free = o.grip >= 1;
          if (free) _pop(o, 'KURTULDU!', _green);
          o
            ..pos += f * 1.6
            ..safe = .5
            ..taken = 0
            ..start(EmuAct.recover, .15);
          b
            ..vel = -f * 13
            ..start(EmuAct.recover, free ? .5 : .3);
        }
      case EmuAct.pinned:
        // Altta: tuşlara art arda basan daha çabuk kurtulur.
        b
          ..walk = 0
          ..grip += dt * .12 + (inp.tap ? .11 + b.speed * .004 : 0);
        if (o.act != EmuAct.mount) b.start(EmuAct.recover, .2);
      case EmuAct.recover:
        b.walk = 0;
        if (b.t >= b.len) b.act = EmuAct.idle;
      case EmuAct.hurt:
        b.walk = 0;
        if (b.z <= 0 && b.t >= b.len) b.act = EmuAct.idle;
      case EmuAct.down:
        b.walk = 0;
        if (b.t >= b.len) {
          b
            ..safe = .45
            ..taken = 0
            ..act = EmuAct.idle;
        }
      case EmuAct.grabbed || EmuAct.fall || EmuAct.dead:
        break;
    }
    b._joyWas = m;
    _clamp(b);
  }

  bool _near(EmuFighter b, EmuFighter o, double r) {
    final d = o.pos - b.pos;
    return d.distance < r * (b.scale + o.scale) / 2 && (o.z - b.z).abs() < 4 && cos(d.direction - b.face) > .2;
  }

  // ------------------------------------------------------------ 30 ayrı güç

  void _power(EmuFighter b, EmuFighter o, Offset joy, double dt) {
    final to = o.pos - b.pos, dist = max(.01, to.distance), n = to / dist, f = Offset.fromDirection(b.face), k = b.damage * b.kit.tune;
    bool at(double x) => b.t >= x && b.was < x;
    bool hit(double d, {double push = 4, double lift = 0, bool heavy = false}) => hurt(b, o, d * k, push: push, lift: lift, heavy: heavy, special: true);
    void fxHit(double d, EmuFx x, double s, {double push = 3}) {
      if (hit(d, push: push)) give(o, x, s);
    }

    switch (b.id) {
      case 'pamuk':
        _turn(b, to, dt);
        for (final (i, x) in [.22, .36, .5].indexed) {
          if (at(x)) shots.add(EmuShot('carrot', b, b.pos + f * 1.6, Offset.fromDirection(b.face + (i - 1) * .7, 11), dmg: 1.15 * k, homing: 5, life: 2.2, push: 4));
        }
      case 'tarcin':
        if (!b.hit) {
          if (b.t < .55) b.pos += f * 9 * dt;
          _turn(b, to, dt, 5);
          if (b.t > .12 && dist < 3.7 && o.safe <= 0 && !o.hidden && o.act != EmuAct.dodge && o.act != EmuAct.fall && !o.has(EmuFx.giant)) {
            b
              ..hit = true
              ..t = .7;
            o
              ..fx.clear()
              ..start(EmuAct.grabbed, 9);
          } else if (b.t > .55) {
            b.start(EmuAct.recover, .4);
          }
        } else {
          o
            ..pos = b.pos + f * 1.6
            ..z = .6;
          b.face += dt * (b.t > 1.1 ? 12 : 0);
          if (at(.85) || at(1.05)) hit(.8, push: 0);
          if (at(1.4) && o.hp > 0) {
            o
              ..act = EmuAct.idle
              ..z = .1;
            hit(1.3, push: 17, lift: 6);
          }
        }
      case 'mirnav':
        _turn(b, to, dt);
        if (dist > 3.3) b.pos += f * 9 * dt;
        for (var i = 0; i < 6; i++) {
          if (at(.15 + i * .14) && dist < 4.3) {
            b.stage = i;
            hit(i == 5 ? 1 : .55, push: i == 5 ? 9 : .6, lift: i == 5 ? 6 : 0);
          }
        }
      case 'vak':
        _turn(b, to, dt);
        if (at(.35)) {
          _burst(b.pos, 7, const Color(0xFFFFE15A));
          if (dist < 7.5) {
            fxHit(1.5, EmuFx.confuse, 3.6, push: 9);
            if (o.has(EmuFx.confuse)) _pop(o, 'YÖNÜNÜ ŞAŞIRDI!', _gold);
          }
        }
      case 'vrak':
        b.hidden = b.t > .2 && b.t < 1.02;
        b.z = b.t < .3 ? b.t * 40 : (b.t < .95 ? 12 : max(0, 12 - (b.t - .95) * 100));
        if (b.t < .9 && b.t > .2) b.pos += n * min(dist, 13 * dt);
        if (at(1.08)) {
          b.z = 0;
          _burst(b.pos, 4.2, _green);
          if (dist < 4.2) hit(2.6, push: 10, lift: 7);
        }
      case 'kizil':
        if (at(.3)) {
          for (final a in [-.9, 0.0, .9]) {
            zones.add(EmuZone('trap', b, b.pos + Offset.fromDirection(to.direction + a, a == 0 ? min(dist, 4.5) : 3.6), 1.4, delay: .35, life: 9, dmg: 1.5 * k, fx: EmuFx.root, fxT: 1.7));
          }
          puff(b.pos, 14, const Color(0xFFEF7B3D));
        }
      case 'zibo':
        _turn(b, to, dt);
        if (at(.3)) {
          if (dist < 9 && o.safe <= 0 && !o.hidden && o.act != EmuAct.fall && o.act != EmuAct.dodge && !o.has(EmuFx.giant)) {
            b.hit = true;
            o
              ..fx.clear()
              ..start(EmuAct.grabbed, 9);
            _event('power');
          } else {
            b.start(EmuAct.recover, .3);
          }
        }
        if (b.hit && b.t > .3) {
          if (b.t < 1.25) {
            o
              ..z = min(6, o.z + dt * 9)
              ..pos += joy * 6 * dt;
          } else {
            o.z = max(0, o.z - dt * 45);
          }
          if (at(1.4)) {
            o
              ..z = 0
              ..act = EmuAct.idle;
            _burst(o.pos, 3, const Color(0xFF8BE0D4));
            hit(2.7, push: 5, heavy: true);
          }
        }
      case 'bip':
        for (var i = 0; i < 4; i++) {
          if (at(.25 + i * .32)) {
            _ring(EmuRing(b.pos, 4.8, _blue));
            _event('hit');
            if (dist < 4.9) fxHit(.85, EmuFx.slow, .8, push: i == 3 ? 9 : -2);
          }
        }
        b.pos += joy * 3.5 * dt;
      case 'roket':
        b.z = b.t < .4 ? sin(b.t / .4 * pi) * .6 : 1.2;
        if (b.t > .4 && !b.hit) {
          _turn(b, to, dt, 3.2);
          b.pos += f * 15 * dt;
          puff(b.pos - f, 1, const Color(0xFFFF8A3A), z: 1.4);
          if (dist < 3.4) {
            b.hit = true;
            _burst(b.pos, 4, const Color(0xFFFF8A3A));
            hit(2.8, push: 13, lift: 5);
            b.t = max(b.t, b.len - .1);
          }
        }
      case 'kral':
        if (at(.3)) {
          for (var i = 0; i < 4; i++) {
            zones.add(EmuZone('crown', b, o.pos, 2, delay: .55 + i * .5, life: .3, dmg: 1.15 * k, push: 4, lift: i == 3 ? 6 : 0, follow: o, chase: 5));
          }
        }
      case 'gece':
        b.hidden = b.q % (1 / 3) < .18;
        for (var i = 0; i < 3; i++) {
          if (at(.24 + i * .5)) {
            puff(b.pos, 10, const Color(0xFF6C66A8), z: 2);
            b
              ..pos = o.pos - Offset.fromDirection(o.face) * 3.2
              ..face = o.face;
            _clamp(b);
            puff(b.pos, 10, const Color(0xFFFFE9A0), z: 2);
          }
          if (at(.4 + i * .5) && dist < 4.3) {
            b.hidden = false;
            hit(1.05, push: i == 2 ? 9 : 1.5, lift: i == 2 ? 5 : 0);
          }
        }
      case 'lokum':
        if (at(.3)) {
          _ring(EmuRing(b.pos, 8, const Color(0xFFFF9AD0)));
          if (dist < 8) {
            fxHit(.7, EmuFx.charm, 2.6, push: 0);
            if (o.has(EmuFx.charm)) _pop(o, 'BÜYÜLENDİ!', const Color(0xFFFF9AD0));
          }
        }
      case 'fistik':
        if (at(.4)) {
          give(b, EmuFx.giant, 4);
          _burst(b.pos, 5, _green);
          if (dist < 5) hit(1.1, push: 10);
        }
      case 'duman':
        if (at(.25)) {
          zones.add(EmuZone('smoke', b, b.pos, 5, life: 5.5, every: .5, dmg: .24 * k, fx: EmuFx.poison, fxT: 1.2));
          puff(b.pos, 20, const Color(0xFF5E6472), v: 5);
        }
      case 'kiraz':
        _turn(b, to, dt, 5);
        for (var i = 0; i < 9; i++) {
          if (at(.2 + i * .11)) shots.add(EmuShot('pit', b, b.pos + f * 1.7, Offset.fromDirection(b.face + (rng.nextDouble() - .5) * .22, 17), r: .55, life: .75, dmg: .5 * k, push: 1.6));
        }
      case 'bulut':
        if (at(.3)) zones.add(EmuZone('cloud', b, o.pos, 2.1, life: 5.5, every: .55, dmg: .42 * k, push: 0, fx: EmuFx.slow, fxT: .7, follow: o, chase: 4.6));
      case 'piril':
        if (at(.35)) {
          _burst(b.pos, 8, Colors.white);
          if (dist < 8.5) {
            fxHit(1.5, EmuFx.blind, 4.2, push: 6);
            if (o.has(EmuFx.blind)) _pop(o, 'GÖZÜ KAMAŞTI!', Colors.white);
          }
        }
      case 'mercan':
        _turn(b, to, dt);
        if (at(.35)) shots.add(EmuShot('bubble', b, b.pos + f * 1.8, f * 8.5, r: 1.5, life: 1.6, dmg: .5 * k, push: 0, homing: 3, fx: EmuFx.bubble, fxT: 2.1));
      case 'dalga':
        _turn(b, to, dt, 5);
        if (at(.35)) shots.add(EmuShot('wave', b, b.pos + f * 1.8, f * 9.5, r: 3, life: 1.5, dmg: 1.9 * k, push: 15, pierce: true, z: 0));
      case 'inci':
        if (at(.3)) {
          give(b, EmuFx.reflect, 4.5);
          b.hp = min(b.maxHp, b.hp + k * 1.7);
          _pop(b, 'CAN!', _green);
          _ring(EmuRing(b.pos, 4, const Color(0xFFE7D9FF)));
          if (dist < 4) hit(.8, push: 8);
        }
      case 'yosun':
        _turn(b, to, dt);
        if (at(.35)) {
          for (var i = 0; i < 5; i++) {
            zones.add(EmuZone('rock', b, b.pos + f * (2.4 + i * 1.9), 1.7, delay: .1 + i * .11, life: .55, dmg: 2.4 * k, push: 5, lift: 8.5));
          }
          shake = .5;
        }
      case 'lacivert':
        b.hidden = b.t > .2 && b.t < 1.22;
        b.z = b.t < .2 ? -b.t * 14 : (b.t < 1.2 ? -3 : max(0, sin((b.t - 1.2) / .4 * pi) * 4));
        if (b.t > .2 && b.t < 1.1) {
          final j = joy.distance > .15 ? joy : n * min(1, dist);
          b.pos += j * 11 * dt;
          _clamp(b);
          puff(b.pos, 1, const Color(0xFF8FA6DA));
        }
        if (at(1.22)) {
          _burst(b.pos, 3.4, const Color(0xFF6FA8FF));
          if (dist < 3.6) hit(2.6, push: 5, lift: 10);
        }
      case 'kopuk':
        if (at(.25)) {
          for (final p in [b.pos, b.pos + n * 4.5]) {
            zones.add(EmuZone('foam', b, p, 3.8, life: 6, every: .5, dmg: .3 * k, fx: EmuFx.slick, fxT: .6));
          }
          if (dist < 7) hit(.7, push: 5);
        }
      case 'kor':
        if (b.t > .2) {
          if (!b.hit) _turn(b, to, dt, 3);
          b.pos += f * 17 * (1 - b.q * .5) * dt;
          if ((b.t * 14).floor() != ((b.t - dt) * 14).floor()) zones.add(EmuZone('fire', b, b.pos, 1.3, life: 3, every: .5, dmg: .3 * k, fx: EmuFx.burn, fxT: 1));
          if (!b.hit && dist < 3.5) {
            b.hit = true;
            if (hit(1.9, push: 9, lift: 5)) give(o, EmuFx.burn, 2.5);
          }
        }
      case 'buzul':
        if (at(.4)) {
          _burst(b.pos, 6, const Color(0xFFCDF3FF));
          zones.add(EmuZone('ice', b, b.pos, 6, life: 3.5));
          if (dist < 6.3) {
            fxHit(.6, EmuFx.freeze, 2, push: 0);
            if (o.has(EmuFx.freeze)) _pop(o, 'DONDU KALDI!', _blue);
          }
        }
      case 'sakura':
        if (at(.25)) zones.add(EmuZone('petal', b, b.pos, 5, life: 4.2, every: .42, dmg: .33 * k, follow: b, chase: 20, spin: 1));
      case 'neon':
        // Işın bir tur atar; kaçarak ya da kalkanla atlatılır.
        if (at(.25)) b.dir = Offset.fromDirection(to.direction - 1.1);
        if (b.t > .25 && b.t < 1.6) {
          final a = b.dir.direction + (b.t - .25) / 1.35 * 2 * pi;
          b.face = a;
          final off = atan2(sin(to.direction - a), cos(to.direction - a));
          if (dist < 10 && off.abs() < .12 + 1.1 / dist && b.stage == 0) {
            b.stage = 1;
            hit(2.7, push: 9, lift: 4);
          }
        }
      case 'altin_bip':
        _turn(b, to, dt);
        if (at(.4)) shots.add(EmuShot('fist', b, b.pos + f * 2, f * 15, r: 1.5, life: 1.7, dmg: 1.7 * k, push: 11, pierce: true));
      case 'zumrut':
        if (at(.35)) zones.add(EmuZone('cage', b, o.pos, 2.9, delay: 1.15, life: .35, dmg: 2.7 * k, push: 9, lift: 7));
      case 'simsek':
        if (at(.25)) {
          give(b, EmuFx.haste, 4.5);
          for (var i = 0; i < 3; i++) {
            zones.add(EmuZone('bolt', b, o.pos, 1.8, delay: .45 + i * .55, life: .25, dmg: 1.15 * k, push: 4, follow: o, chase: 5.5));
          }
        }
    }
    // Yerin altından ve gökten kenarı aşan içeri alınır.
    final d = b.pos - center;
    if (b.act == EmuAct.power && d.distance > radius) b.pos = center + d / d.distance * radius;
  }

  void _things(double dt) {
    for (final s in shots) {
      final o = cur(1 - s.by.side), to = o.pos - s.pos;
      s
        ..age += dt
        ..cd -= dt;
      if (s.kind == 'fist' && s.age > .75) {
        if (!s.back) s.cd = 0;
        s.back = true;
        final h = s.by.pos - s.pos;
        s.vel = h / max(.01, h.distance) * 17;
        if (h.distance < 1.5) s.gone = true;
      } else if (s.homing > 0 && !o.hidden && to.distance > .1) {
        final sp = s.vel.distance, v = s.vel + to / to.distance * s.homing * sp * .35 * dt * 3;
        s.vel = v / v.distance * sp;
      }
      s.pos += s.vel * dt;
      if (s.cd <= 0 && to.distance < s.r + 1.1 && o.z < 4.5 && !o.hidden) {
        final done = hurt(s.by, o, s.dmg, push: s.push, lift: s.lift, special: true, from: s.kind == 'wave' ? s.pos - s.vel : s.pos - s.vel * .1);
        if (done && s.fx != null) give(o, s.fx!, s.fxT);
        s.cd = 9;
        if (!s.pierce && o.act != EmuAct.dodge) s.gone = true;
      }
      if (s.kind == 'wave' && s.cd > 0 && to.distance < s.r + 1 && o.z <= .1 && o.act != EmuAct.fall && o.safe <= 0) o.pos += s.vel * .55 * dt;
    }
    shots.removeWhere((s) => s.gone || s.age > s.life);
    for (final z in zones) {
      final o = cur(1 - z.by.side), was = z.live;
      z.age += dt;
      z.cd -= dt;
      if (z.follow != null && (!z.live || z.every > 0)) {
        final d = z.follow!.pos - z.pos, m = z.chase * dt;
        // Düşecek olan son anda durur: kaçmaya vakit kalır.
        if (z.every > 0 || z.age < z.delay - .32) z.pos += d.distance <= m ? d : d / d.distance * m;
      }
      if (z.kind == 'smoke') {
        if ((z.by.pos - z.pos).distance < z.r) z.by.fx[EmuFx.smoke] = .15;
      }
      if (!z.live) continue;
      final inside = (o.pos - z.pos).distance < z.r + .7 && !o.hidden && o.z < 4;
      if (z.kind == 'trap') {
        if (!z.done && inside && o.z <= 0 && o.act != EmuAct.dodge) {
          z.done = true;
          if (hurt(z.by, o, z.dmg, push: 0, special: true, from: z.pos)) {
            give(o, EmuFx.root, z.fxT);
            _pop(o, 'TUZAĞA DÜŞTÜ!', const Color(0xFFFFB13A));
          }
        }
      } else if (z.every > 0) {
        if (z.spin > 0 && inside && o.act != EmuAct.fall && !o.has(EmuFx.giant)) {
          final d = z.pos - o.pos;
          if (d.distance > 2.4) o.pos += d / d.distance * 3.4 * dt;
        }
        if (inside && z.cd <= 0 && o.safe <= 0 && o.act != EmuAct.dodge && o.act != EmuAct.fall && o.hp > 0) {
          z.cd = z.every;
          // Alan hasarı sersemletmez, yalnız canı azaltır.
          final d = min(z.dmg * (o.act == EmuAct.guard ? .5 : 1), o.hp - 1);
          if (d > 0) {
            o
              ..hp -= d
              ..flash = .05;
            z.by.dealt += d;
            _float(o.pos, o.z + 3.4, '-${max(1, d.round())}', Colors.white, false);
          }
          if (z.spin > 0) z.by.hp = min(z.by.maxHp, z.by.hp + d * .5);
          if (z.fx != null) give(o, z.fx!, z.fxT);
        }
      } else if (!was && z.dmg > 0) {
        final c = switch (z.kind) { 'crown' => _gold, 'bolt' => const Color(0xFFFFF27A), 'cage' => const Color(0xFF4BE0A0), _ => const Color(0xFFB9A27A) };
        if (z.kind != 'rock') _burst(z.pos, z.r + .6, c);
        puff(z.pos, 8, c, z: .5);
        _event('heavy');
        if (inside) hurt(z.by, o, z.dmg, push: z.push, lift: z.lift, special: true, from: z.pos);
      }
    }
    zones.removeWhere((z) => z.done || z.age > z.delay + z.life);
  }

  // --------------------------------------------------------------- çevrimiçi

  final cues = DuelCues();
  static List<double> _xy(Offset p) => [net2(p.dx), net2(p.dy)];

  /// Misafirin arenası yarım tur dönüktür: iki oyuncu da kendini solda görür.
  static Offset _flip(List<dynamic> l, [int i = 0]) => center * 2 - Offset(netD(l[i]), netD(l[i + 1]));
  static Offset _back(List<dynamic> l, [int i = 0]) => -Offset(netD(l[i]), netD(l[i + 1]));

  /// Tuşa boşuna basan misafir uyarıyı kendi telefonunda görür.
  void deny() => _pop(cur(0), 'Dolmadı', const Color(0xFFB8C4D6), big: false);

  @override
  Map<String, dynamic> snapshot() => {
    'f': [
      for (final b in fighters)
        [
          ..._xy(b.pos), ..._xy(b.vel), ..._xy(b.dir), // 0-5
          for (final v in [b.z, b.vz, b.face, b.walk, b.stamina, b.guard, b.power, b.safe, b.flash, b.dealt, b.hp, b.t, b.len, b.guardT, b.grip, b.punchT, b.comboT]) net2(v), // 6-22
          b.act.index, b.stage, b.taken, b.barrier, b.combo, // 23-27
          [b.hit, b.hidden, b.own].indexed.fold(0, (n, x) => n | (x.$2 ? 1 << x.$1 : 0)), // 28
          {for (final e in b.fx.entries) '${e.key.index}': net2(e.value)}, // 29
        ],
    ],
    's': [
      for (final s in shots) [s.kind, s.by.side, ..._xy(s.pos), ..._xy(s.vel), s.r, s.life, net2(s.dmg), s.push, s.lift, s.homing, s.z, s.pierce, s.fx?.index ?? -1, s.fxT, net2(s.age), net2(s.cd), s.back],
    ],
    'z': [
      for (final z in zones) [z.kind, z.by.side, ..._xy(z.pos), z.r, z.delay, z.life, net2(z.dmg), z.push, z.lift, z.every, z.fx?.index ?? -1, z.fxT, z.follow?.side ?? -1, z.chase, z.spin, net2(z.age), net2(z.cd), z.done],
    ],
    'g': [for (final g in gifts) [g.kind, ..._xy(g.pos), net2(g.age)]],
    't': [for (final v in [time, intro, left, rest, shake, slow, bannerT, _giftT, _from[0], _from[1]]) net2(v)],
    'b': [_banner, _bSide, _bN],
    'q': [round, wins[0], wins[1], over, byTime, ko],
    'c': cues.share(),
  };

  @override
  void apply(Map<String, dynamic> m) {
    double d(List<dynamic> l, int i) => netD(l[i]);
    int n(List<dynamic> l, int i) => (l[i] as num).toInt();
    final time0 = (m['t'] as List), r = (m['q'] as List), b0 = (m['b'] as List);
    for (final (i, raw) in (m['f'] as List).indexed) {
      final l = raw as List, b = cur(1 - i), act = EmuAct.values[n(l, 23)], stage = n(l, 24), flags = n(l, 28);
      final at = _flip(l), t = d(l, 17), same = act == b.act && stage == b.stage;
      // Işınlanma (raunt başı, düşüş dönüşü) kaydırılmaz.
      if ((at - b.pos).distance > 4.5 || b.net == null) b.pos = at;
      b
        ..net = at
        ..vel = _back(l, 2)
        ..dir = _back(l, 4)
        ..z = d(l, 6)
        ..vz = d(l, 7)
        ..netFace = d(l, 8) + pi
        ..walk = d(l, 9)
        ..stamina = d(l, 10)
        ..guard = d(l, 11)
        ..power = d(l, 12)
        ..safe = d(l, 13)
        ..flash = d(l, 14)
        ..dealt = d(l, 15)
        ..hp = d(l, 16)
        ..t = same && t > b.t - .12 && t < b.t + .05 ? b.t : t
        ..len = d(l, 18)
        ..guardT = d(l, 19)
        ..grip = d(l, 20)
        ..punchT = d(l, 21)
        ..comboT = d(l, 22)
        ..act = act
        ..stage = stage
        ..taken = n(l, 25)
        ..barrier = n(l, 26)
        ..combo = n(l, 27)
        ..hit = flags & 1 > 0
        ..hidden = flags & 2 > 0;
      if (b.side == 1) b.own = flags & 4 > 0;
      b.fx
        ..clear()
        ..addAll({for (final e in (l[29] as Map).entries) EmuFx.values[int.parse(e.key as String)]: netD(e.value)});
    }
    EmuFx? fx(Object? v) => (v as num) < 0 ? null : EmuFx.values[v.toInt()];
    shots
      ..clear()
      ..addAll([
        for (final l in (m['s'] as List).cast<List<dynamic>>())
          EmuShot(l[0] as String, cur(1 - n(l, 1)), _flip(l, 2), _back(l, 4), r: d(l, 6), life: d(l, 7), dmg: d(l, 8), push: d(l, 9), lift: d(l, 10), homing: d(l, 11), z: d(l, 12), pierce: l[13] as bool, fx: fx(l[14]), fxT: d(l, 15))
            ..age = d(l, 16)
            ..cd = d(l, 17)
            ..back = l[18] as bool,
      ]);
    zones
      ..clear()
      ..addAll([
        for (final l in (m['z'] as List).cast<List<dynamic>>())
          EmuZone(l[0] as String, cur(1 - n(l, 1)), _flip(l, 2), d(l, 4), delay: d(l, 5), life: d(l, 6), dmg: d(l, 7), push: d(l, 8), lift: d(l, 9), every: d(l, 10), fx: fx(l[11]), fxT: d(l, 12), follow: n(l, 13) < 0 ? null : cur(1 - n(l, 13)), chase: d(l, 14), spin: d(l, 15))
            ..age = d(l, 16)
            ..cd = d(l, 17)
            ..done = l[18] as bool,
      ]);
    gifts
      ..clear()
      ..addAll([for (final l in (m['g'] as List).cast<List<dynamic>>()) EmuGift(l[0] as String, _flip(l, 1))..age = d(l, 3)]);
    time = d(time0, 0);
    intro = d(time0, 1);
    left = d(time0, 2);
    rest = d(time0, 3);
    shake = d(time0, 4);
    slow = d(time0, 5);
    bannerT = d(time0, 6);
    _giftT = d(time0, 7);
    _from.setAll(0, [d(time0, 9), d(time0, 8)]);
    _banner = b0[0] as String;
    _bSide = 1 - n(b0, 1);
    _bN = n(b0, 2);
    round = n(r, 0);
    wins.setAll(0, [n(r, 2), n(r, 1)]);
    over = r[3] as bool;
    byTime = r[4] as bool;
    ko = r[5] as bool;
    for (final c in cues.fresh(m['c'])) {
      switch (c[0]) {
        case 'f':
          floats.add(EmuFloat(_flip(c, 1), d(c, 3), c[4] as String, Color(n(c, 5)), c[6] as bool));
        case 'r':
          rings.add(EmuRing(_flip(c, 1), d(c, 3), Color(n(c, 4))));
        case 'p':
          _dust(_flip(c, 1), n(c, 3), Color(n(c, 4)), d(c, 5), d(c, 6));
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
    for (final b in fighters) {
      if (b.hp > 0) b.t += dt;
      b.gait += b.walk * b.speed * dt * 1.7;
      b.punchT += dt;
      final at = b.net;
      if (at == null) continue;
      b.net = at + b.vel * dt;
      b.pos = Offset.lerp(b.pos, b.net, k)!;
      if (b.z > 0 && b.act != EmuAct.power) {
        b
          ..vz -= 19 * dt
          ..z = max(0, b.z + b.vz * dt);
      }
      final d = b.netFace - b.face;
      b.face += atan2(sin(d), cos(d)) * k;
    }
    for (final s in shots) {
      s
        ..age += dt
        ..pos += s.vel * dt;
    }
    for (final z in zones) {
      z.age += dt;
    }
    for (final g in gifts) {
      g.age += dt;
    }
  }

  // -------------------------------------------------------------- bilgisayar

  EmuInput _brain(int s, double dt) {
    final b = cur(s), o = cur(1 - s);
    _think[s] -= dt;
    _hold[s] -= dt;
    final to = o.pos - b.pos, dist = max(.01, to.distance), n = to / dist, side = Offset(-n.dy, n.dx);
    // Sersemin önünde kalkan boşuna durmaz.
    if (_hold[s] > 0 && !o.held) return const EmuInput(guard: true);
    final edge = (b.pos - center).distance / radius, home = (center - b.pos) / max(.01, (center - b.pos).distance);
    if (b.act == EmuAct.pinned) return EmuInput(jab: rng.nextDouble() < dt * 4.2);
    if (b.act == EmuAct.mount) return EmuInput(jab: rng.nextDouble() < dt * 5, heavy: rng.nextDouble() < dt * .7);
    // Değen yumruğun devamı gelir.
    if (b.act == EmuAct.jab && b.hit && b.next == null && b.stage < 2) return rng.nextDouble() < .12 ? const EmuInput(jab: true) : const EmuInput();
    if (_think[s] <= 0) {
      _think[s] = .17 + rng.nextDouble() * .26 - b.overall * .008;
      if (rng.nextDouble() < .25) _strafe[s] = -_strafe[s];
      if (b.free) {
        for (final z in zones) {
          if (z.by == o && z.dmg > 0 && z.age < z.delay && z.age > z.delay - .4 && (z.pos - b.pos).distance < z.r + .8 && rng.nextDouble() < .5) {
            final d = b.pos - z.pos;
            return EmuInput(joy: d.distance < .1 ? side : d / d.distance, dodge: true);
          }
        }
        for (final x in shots) {
          if (x.by == o && (x.pos - b.pos).distance < 4 && rng.nextDouble() < .4) return EmuInput(joy: side * _strafe[s], dodge: true);
        }
        if (o.act == EmuAct.shoot && rng.nextDouble() < .45) return EmuInput(joy: n, jab: true);
        if (o.act == EmuAct.heavy && dist < 6 && rng.nextDouble() < .55) {
          return o.t < .16 && dist < 4 ? EmuInput(joy: n, jab: true) : EmuInput(joy: side * _strafe[s], dodge: true);
        }
        if (o.act == EmuAct.jab && dist < 4.6 && !o.hit && b.guard > .3 && rng.nextDouble() < .42) {
          _hold[s] = .25 + rng.nextDouble() * .3;
          return const EmuInput(guard: true);
        }
        if (b.power >= 1 && dist < b.kit.range && o.safe <= 0 && !o.hidden && o.act != EmuAct.fall && rng.nextDouble() < .6) return EmuInput(joy: n, power: true);
        if (dist < 3.9 && o.act != EmuAct.dodge && !o.hidden) {
          if (o.act == EmuAct.guard) return rng.nextDouble() < .6 ? (rng.nextBool() ? EmuInput(joy: n, heavy: true) : EmuInput(joy: n, take: true)) : EmuInput(joy: side * _strafe[s]);
          final r = rng.nextDouble();
          if (r < .78) return EmuInput(joy: n, jab: true);
          if (r < .87) return EmuInput(joy: n, heavy: true);
          if (r < .93 && b.stamina > .5) return EmuInput(joy: n, take: true);
        } else if (dist > 4 && dist < 7 && b.stamina > .55 && rng.nextDouble() < .12) {
          return EmuInput(joy: n, heavy: true);
        }
      }
    }
    // Ödül yakınsa ona gider; kenarda içeri döner.
    var go = n * (dist > 3.3 ? 1.0 : 0) + side * _strafe[s] * (dist < 4.5 ? .4 : .15);
    for (final g in gifts) {
      final d = g.pos - b.pos;
      if (g.age > .4 && d.distance < 6 && dist > 3.5) go = d / max(.01, d.distance);
    }
    if (b.has(EmuFx.slow) || b.hp < b.maxHp * .2 && o.power >= 1) go = side * _strafe[s] - n * .3;
    if (edge > .75) go += home * (edge - .6) * 3;
    if (b.has(EmuFx.confuse) && rng.nextDouble() < .5) go = -go;
    return EmuInput(joy: go.distance > 1 ? go / go.distance : go);
  }
}
