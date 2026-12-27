import '../widgets/character_duel.dart' show MatchCheer;
import '../widgets/joy_settings.dart';
import '../widgets/auction_board.dart' show paintMatte;
import 'dart:math';
import '../match/game_ticker.dart';

import 'package:flutter/material.dart';
import '../l10n/lang.dart';

import '../widgets/pixel_text.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../app/fonts.dart';
import '../core/models.dart';
import '../core/wallet.dart';
import '../game/lineup.dart';
import '../match/football_match.dart' show MatchTeam, matchAds;
import '../match/landscape.dart';
import '../match/match_audio.dart';
import '../match/tournament_screen.dart' show trUpper, PixelFramePainter, PixelVs;
import '../widgets/character_avatar.dart';
import '../widgets/sprites.dart';
import '../widgets/game_joystick.dart';
import '../widgets/game_tutorial.dart' show PixelCard, PixelButton, PixelCloseButton;
import 'pixel_fighter.dart';
import '../sports/sport_core.dart';
import '../sports/sport_view.dart';
import '../match/tv_score.dart';
import '../match/match_pause.dart';
import '../online/duel_net.dart';
import '../online/match_link.dart';

/// Futbol dışı kategoriler için ortak, elle oynanan arena düellosu.
///
/// Her takım seçtiği (en çok 5) kartla çıkar. Aktif kartlar karşı karşıya
/// dövüşür; nakavt olan kartın yerine sıradaki gelir. Kart gücü kategorinin
/// ölçütlerinden gelir: 1. ölçüt saldırı, 2. ölçüt hız, 3. ölçüt dayanıklılık.
///  - SALDIR: kayan ibre altın bölgedeyken basarsan KRİTİK vurursun.
///  - ÖZEL: dolunca büyük vuruş.
///  - SAVUN: basılı tuttukça gelen hasar azalır.
///  - Yedek karta dokunarak oyuna sokarsın (yalnızca kendi kartların).
/// Arena görünümü kategorinin alanına göre değişir (orman, okyanus, gökyüzü…).
Future<(int, int)?> showArenaDuel(
  BuildContext context, {
  required Category category,
  required MatchTeam me,
  required MatchTeam rival,
  String? tournament,
  MatchLink? link,
}) => Navigator.of(context).push<(int, int)?>(
  MaterialPageRoute(
    builder: (_) => PausableMatch(link: link, child: ArenaDuelScreen(category: category, me: me, rival: rival, tournament: tournament, link: link)),
  ),
);

// ---------------------------------------------------------------- tema

enum ArenaDeco {
  savanna,
  ocean,
  sky,
  realm,
  city,
  power,
  stage,
  haunted,
  camp,
  space,
  kingdom,
  garage,
  room,
  map,
  stadium,
  generic,
}

class ArenaTheme {
  const ArenaTheme({
    required this.title,
    required this.top,
    required this.bottom,
    required this.ground,
    required this.groundDark,
    required this.accent,
    required this.deco,
    this.attack = 'SALDIR',
    this.special = 'ÖZEL',
    this.block = 'SAVUN',
    this.ko = 'NAKAVT!',
  });
  final String title, attack, special, block, ko;
  final Color top, bottom, ground, groundDark, accent;
  final ArenaDeco deco;
}

ArenaTheme arenaThemeFor(Category c) => switch (c.arena) {
  'wild' => const ArenaTheme(
    title: 'Vahşi Arena',
    top: Color(0xFFF2A65A),
    bottom: Color(0xFFFFD98A),
    ground: Color(0xFFC8A15A),
    groundDark: Color(0xFF8C6A33),
    accent: Color(0xFFE6B53A),
    deco: ArenaDeco.savanna,
    attack: 'SALDIR',
    special: 'KÜKRE',
    block: 'SAVUN',
  ),
  'ocean' => const ArenaTheme(
    title: 'Okyanus Arenası',
    top: Color(0xFF0E5A8A),
    bottom: Color(0xFF06243D),
    ground: Color(0xFFD9C08A),
    groundDark: Color(0xFF9C8556),
    accent: Color(0xFF3FA9F5),
    deco: ArenaDeco.ocean,
    special: 'DALGA',
  ),
  'sky' => const ArenaTheme(
    title: 'Gökyüzü Arenası',
    top: Color(0xFF3FA9F5),
    bottom: Color(0xFFBFE6FF),
    ground: Color(0xFFF4F4F6),
    groundDark: Color(0xFFB8C4D6),
    accent: Color(0xFF1F4FD1),
    deco: ArenaDeco.sky,
    attack: 'PİKE',
    special: 'FIRTINA',
  ),
  'realm' => const ArenaTheme(
    title: 'Efsaneler Diyarı',
    top: Color(0xFF1B0F3A),
    bottom: Color(0xFF4A1F7A),
    ground: Color(0xFF2E2350),
    groundDark: Color(0xFF181230),
    accent: Color(0xFFB57BFF),
    deco: ArenaDeco.realm,
    special: 'BÜYÜ',
  ),
  'city' => const ArenaTheme(
    title: 'Gece Şehri',
    top: Color(0xFF0B1030),
    bottom: Color(0xFF2A1F5A),
    ground: Color(0xFF2A2C33),
    groundDark: Color(0xFF16171C),
    accent: Color(0xFF3FA9F5),
    deco: ArenaDeco.city,
    attack: 'YUMRUK',
    special: 'SÜPER GÜÇ',
  ),
  'power' => const ArenaTheme(
    title: 'Güç Boyutu',
    top: Color(0xFF12082A),
    bottom: Color(0xFF3A0F5A),
    ground: Color(0xFF241238),
    groundDark: Color(0xFF120820),
    accent: Color(0xFFE85AA0),
    deco: ArenaDeco.power,
    attack: 'ENERJİ',
    special: 'PATLAMA',
    block: 'KALKAN',
  ),
  'team' || 'board' => const ArenaTheme(
    title: 'Büyük Sahne',
    top: Color(0xFF1A0A14),
    bottom: Color(0xFF4A1028),
    ground: Color(0xFF3A2418),
    groundDark: Color(0xFF22140C),
    accent: Color(0xFFE6B53A),
    deco: ArenaDeco.stage,
    special: 'FİNAL',
  ),
  'stage' => const ArenaTheme(
    title: 'Konser Sahnesi',
    top: Color(0xFF0A0A1A),
    bottom: Color(0xFF2A0A3A),
    ground: Color(0xFF1C1B22),
    groundDark: Color(0xFF0B0A0E),
    accent: Color(0xFFE85AA0),
    deco: ArenaDeco.stage,
    attack: 'NOTA',
    special: 'SOLO',
  ),
  'haunted' => const ArenaTheme(
    title: 'Perili Konak',
    top: Color(0xFF0A0F14),
    bottom: Color(0xFF1E2A2A),
    ground: Color(0xFF1C2420),
    groundDark: Color(0xFF0C1210),
    accent: Color(0xFF8CF08C),
    deco: ArenaDeco.haunted,
    attack: 'KORKUT',
    special: 'LANET',
  ),
  'camp' => const ArenaTheme(
    title: 'Hayatta Kalma Kampı',
    top: Color(0xFF0A1420),
    bottom: Color(0xFF1E3A2A),
    ground: Color(0xFF3A2E1C),
    groundDark: Color(0xFF221A0E),
    accent: Color(0xFFF08A24),
    deco: ArenaDeco.camp,
    special: 'ATEŞ',
  ),
  'space' => const ArenaTheme(
    title: 'Uzay Üssü',
    top: Color(0xFF02030A),
    bottom: Color(0xFF0E1430),
    ground: Color(0xFF5A5E6B),
    groundDark: Color(0xFF34363F),
    accent: Color(0xFF7BD8FF),
    deco: ArenaDeco.space,
    attack: 'LAZER',
    special: 'ROKET',
  ),
  'kingdom' => const ArenaTheme(
    title: 'Krallık Meydanı',
    top: Color(0xFF6FA8DC),
    bottom: Color(0xFFCFE6F5),
    ground: Color(0xFF7A7468),
    groundDark: Color(0xFF4E4A42),
    accent: Color(0xFFE6B53A),
    deco: ArenaDeco.kingdom,
    attack: 'KILIÇ',
    special: 'HÜCUM',
  ),
  'garage' => const ArenaTheme(
    title: 'Yarış Pisti',
    top: Color(0xFF1A1C24),
    bottom: Color(0xFF3A2A2A),
    ground: Color(0xFF34363F),
    groundDark: Color(0xFF1C1D22),
    accent: Color(0xFFD7262E),
    deco: ArenaDeco.garage,
    attack: 'ÇARP',
    special: 'NİTRO',
    block: 'FREN',
  ),
  'house' || 'gameroom' => const ArenaTheme(
    title: 'Oturma Odası',
    top: Color(0xFF3A2E4A),
    bottom: Color(0xFF5A4A6A),
    ground: Color(0xFF8C5A33),
    groundDark: Color(0xFF5A3A20),
    accent: Color(0xFF3FA9F5),
    deco: ArenaDeco.room,
    attack: 'BİP',
    special: 'TURBO',
  ),
  'map' => const ArenaTheme(
    title: 'Dünya Haritası',
    top: Color(0xFF3FA9F5),
    bottom: Color(0xFF9ED8FF),
    ground: Color(0xFFE8D2A0),
    groundDark: Color(0xFFB89A60),
    accent: Color(0xFF13A86B),
    deco: ArenaDeco.map,
    attack: 'ŞÖHRET',
    special: 'TURİST',
  ),
  'tournament' => const ArenaTheme(
    title: 'Dev Stadyum',
    top: Color(0xFF0B0F1A),
    bottom: Color(0xFF1C2A3A),
    ground: Color(0xFF2E8B3E),
    groundDark: Color(0xFF1F6B2C),
    accent: Color(0xFFE6B53A),
    deco: ArenaDeco.stadium,
    attack: 'ŞUT',
    special: 'GOL',
  ),
  'ocean_ship' => const ArenaTheme(
    title: 'Arena',
    top: Color(0xFF0E5A8A),
    bottom: Color(0xFF06243D),
    ground: Color(0xFF6B4A2B),
    groundDark: Color(0xFF3E2A18),
    accent: Color(0xFFE6B53A),
    deco: ArenaDeco.generic,
  ),
  _ => ArenaTheme(
    title: '${c.coverTitle} Arenası',
    top: const Color(0xFF1C1B2A),
    bottom: const Color(0xFF3A2A4A),
    ground: const Color(0xFF2A2C33),
    groundDark: const Color(0xFF16171C),
    accent: const Color(0xFFE6B53A),
    deco: ArenaDeco.generic,
  ),
};

// ---------------------------------------------------------------- simülasyon

/// Hayvan arenalarında her kartın özel hareketi kendine göre; diğer
/// arenalarda arenanın genel özel hareketi kullanılır.
String specialMoveFor(Item item, Category c) {
  final theme = arenaThemeFor(c);
  if (c.arena != 'wild' && c.arena != 'ocean' && c.arena != 'sky') return theme.special;
  if (c.id == 'pirate_crew') return theme.special;
  final id = item.id.split('.').last;
  bool has(List<String> keys) => keys.any(id.contains);
  if (c.id == 'cute_animals') return L('TATLI BAKIŞ');
  if (has(['kaplan_bocegi', 'kaplan_kopek', 'leopar_foku', 'leopar_geko'])) {
    // adı yırtıcıya benzeyen ama kükremeyenler aşağıdaki kurallara düşer
  } else if (has([
    'aslan',
    'kaplan',
    'jaguar',
    'leopar',
    'tyrannosaurus',
    'giganotosaurus',
    'allosaurus',
    'spinosaurus',
    'carnotaurus',
  ])) {
    return L('KÜKRE');
  }
  if (has(['kobra', 'mamba', 'taipan', 'kurbaga', 'akrep', 'orumcek', 'denizanasi', 'halkali_ahtapot', 'tas_baligi']))
    return L('ZEHİR');
  if (has(['arisi', 'karinca', 'sivrisinek', 'kaplan_bocegi', 'yusufcuk'])) return L('İĞNE');
  if (has(['anakonda'])) return L('SIKIŞTIR');
  if (has(['bok_bocegi'])) return 'YUVARLA';
  if (has([
    'timsah',
    'kopek_baligi',
    'orka',
    'komodo',
    'barakuda',
    'kurt',
    'raptor',
    'kangal',
    'fok',
    'leopar_foku',
    'piranha',
  ]))
    return 'ISIR';
  if (has([
    'fil',
    'gergedan',
    'su_aygiri',
    'bizon',
    'manda',
    'gaur',
    'yaban_domuzu',
    'triceratops',
    'styracosaurus',
    'pachycephalosaurus',
    'mors',
    'okuz',
  ]))
    return 'TOSLA';
  if (has(['ayi'])) return L('PENÇE');
  if (has(['goril'])) return L('GÖĞÜS DÖV');
  if (has(['kartal', 'dogan', 'atmaca', 'sahin', 'kondor', 'akbaba', 'firkateyn', 'baykus', 'puhu'])) return L('PİKE');
  if (has(['balina'])) return 'DEV DALGA';
  if (has(['yunus'])) return 'SONAR';
  if (has(['ahtapot', 'murekkep', 'sepya'])) return L('MÜREKKEP');
  if (has(['kilic_baligi', 'marlin', 'yelken_baligi', 'narval'])) return 'MIZRAK';
  if (has(['cita', 'antilop', 'springbok', '_ati', 'tazi', 'devekusu', 'tavsan', 'orkinos', 'ebabil', 'sumru']))
    return L('SPRİNT');
  if (has(['ankylosaurus', 'stegosaurus'])) return 'KUYRUK';
  if (has(['brachiosaurus', 'argentinosaurus', 'diplodocus', 'edmontosaurus', 'iguanodon', 'parasaurolophus']))
    return 'EZ';
  if (has(['kedi', 'tilki', 'gelincik'])) return 'TIRMALA';
  if (has(['kopek', 'retriever', 'labrador', 'pug', 'pomeranian'])) return 'HAV!';
  if (has(['kus', 'papagan', 'kanarya', 'marti', 'karga', 'leylek', 'pelikan', 'flamingo', 'yarasa', 'albatros']))
    return 'GAGALA';
  if (has(['kaplumbaga'])) return 'KABUK';
  return switch (c.arena) {
    'ocean' => 'DALGA',
    'sky' => 'FIRTINA',
    _ => 'HAMLE',
  };
}

class _Fighter {
  _Fighter(this.item, Category c, {this.bond = 0.6}) : move = L(specialMoveFor(item, c)) {
    final keys = [
      for (final k in c.criteria)
        if (!k.computed) k.key,
    ];
    double s(int i) => (i < keys.length ? (item.scores[keys[i]] ?? 5) : 5).toDouble();
    atk = s(0);
    spd = s(1);
    def = s(2);
    // Genel güç: kategorinin ölçüt ağırlıklarıyla (kim kazanır sorusunun cevabı).
    var sum = 0.0, wsum = 0.0;
    for (final k in c.criteria) {
      if (k.computed) continue;
      sum += (item.scores[k.key] ?? 5) * k.weight;
      wsum += k.weight;
    }
    power = wsum == 0 ? 5 : sum / wsum;
    maxHp = (60 + def * 5 + power * 4) * synergy;
    hp = maxHp;
  }
  final Item item;

  /// Kartın kendi özel hareketi (aslan KÜKRE, yılan ZEHİR, fil TOSLA…).
  final String move;
  late final double atk, spd, def, maxHp, power;

  /// Takım arkadaşlarıyla uyum (0..1): futboldaki kimya gibi. Dizilişte yan
  /// yana duran kartların bağlarından gelir (farklı türler, farklı güçlü yanlar
  /// birbirini tamamlar). Can ve hasarı %-12 … %+12 etkiler.
  final double bond;
  double get synergy => 0.88 + 0.24 * bond.clamp(0.0, 1.0);
  int get synergyPct => ((synergy - 1) * 100).round();

  /// Tek vuruş hasarı (çarpansız).
  double get damage => (4 + atk * 1.3 + power * 0.8) * synergy;
  late double hp;
  double atkCd = 0, special = 0; // special 0..1
  double shake = 0, flash = 0;
  bool get ko => hp <= 0;
  double get atkCooldown => 1.0 - spd * 0.04;
}

class _Float {
  _Float(this.text, this.color, this.mine, this.big);
  final String text;
  final Color color;
  final bool mine; // benim kartımın üstünde mi
  final bool big;
  double t = 0;
}

/// Bir oyuncunun o anki tuşları. [aim]: bastığı anda ibrenin yeri.
class ArenaInput {
  const ArenaInput({this.attack = false, this.special = false, this.block = false, this.dir = 0, this.dirZ = 0, this.aim});
  final bool attack, special, block;
  final double dir, dirZ;
  final double? aim;
}

enum ArenaPhase { intro, pick, reveal, fight, roundEnd, over }

/// 5 roundluk düello: her round iki taraf da kartlarından birini gizlice seçer,
/// seçimler aynı anda açılır ve iki kart bire bir dövüşür. Her kart bir kez
/// kullanılır. En çok round kazanan maçı alır.
class ArenaSim implements DuelSim {
  ArenaSim(Category c, MatchTeam me, MatchTeam rival, {int? seed, this.duo = false})
    : rng = Random(seed),
      teams = [_squad(c, me), _squad(c, rival)],
      sports = isSportsCategory(c) {
    rounds = min(5, min(teams[0].length, teams[1].length));
  }

  final Random rng;
  final List<List<_Fighter>> teams;

  /// Çevrimiçi: rakibin kartını ve tuşlarını arkadaşın yönetir, bilgisayar değil.
  final bool duo;
  final _cues = DuelCues();
  void _ev(String e) {
    events.add(e);
    if (duo) _cues.add(['e', e]);
  }

  void _fl(_Float f) {
    floats.add(f);
    if (duo) _cues.add(['f', f.text, f.color.toARGB32(), f.mine, f.big]);
  }

  /// Bu round için gizli seçimler (çevrimiçi) ve seçmek için kalan süre.
  final offer = <int?>[null, null];
  final offered = [false, false];
  static const pickLimit = 30.0;
  double pickT = pickLimit;
  bool _foeBlock = false;
  double foeNeedle = 0;

  /// Spor kategorisi: round dövüşle değil, branşın mini oyunuyla oynanır.
  final bool sports;

  /// Bu roundun mini oyunu, branş adı ve ev sahibi (null: iki kart aynı oyunda).
  SportKind? sportKind;
  String sportBranch = '';
  int? sportHome;

  /// Mini oyundaki güç: kartın genel gücü × uyum; rakibin branşında %15 eksik.
  SportAthlete athlete(int side, {required String name, required Color color}) {
    final f = cur(side);
    final away = sportHome != null && sportHome != side;
    return SportAthlete(
      name: name,
      power: (f.power * f.synergy * (away ? 0.85 : 1)).clamp(0.0, 10.0),
      color: color,
      branch: branchOf(f.item),
    );
  }

  /// Mini oyun bitti: kazananı rounda işle.
  void finishSport(int winner) {
    if (phase == ArenaPhase.fight) _endRound(winner);
  }

  late final int rounds;

  /// Kadrodaki kartlar, dizilişteki bağlarına göre uyum puanıyla.
  static List<_Fighter> _squad(Category c, MatchTeam t) {
    final items = t.items;
    final pairs = fieldLayout(c, t.formation).pairs;
    final sum = List.filled(items.length, 0.0), n = List.filled(items.length, 0);
    for (final (a, b) in pairs) {
      if (a >= items.length || b >= items.length || items[a] == null || items[b] == null) continue;
      final fa = slotFit(c, items[a]!, a, t.formation), fb = slotFit(c, items[b]!, b, t.formation);
      final place = 0.65 * min(fa, fb) + 0.35 * (fa + fb) / 2;
      // Uyum aranmayan kategorilerde her bağ eşit: yalnız kartların gücü konuşur.
      final s = hasChemistry(c) ? (0.5 * place + 0.5 * packBond(c, items[a]!, items[b]!)).clamp(0.0, 1.0) : 1.0;
      sum[a] += s;
      sum[b] += s;
      n[a]++;
      n[b]++;
    }
    return [
      for (var i = 0; i < items.length; i++)
        if (items[i] != null) _Fighter(items[i]!, c, bond: n[i] == 0 ? 0.6 : sum[i] / n[i]),
    ];
  }

  /// Takım uyumu 0..10 (skorbordda).
  double chem(int side) {
    final t = teams[side];
    if (t.isEmpty) return 0;
    return t.fold(0.0, (a, f) => a + f.bond) / t.length * 10;
  }

  final active = [0, 0];
  final wins = [0, 0];
  final used = [<int>{}, <int>{}];

  /// Kart sırası → o kartın oynadığı roundu kim kazandı (0 ben, 1 rakip).
  final result0 = [<int, int>{}, <int, int>{}];
  final history = <int>[];
  final floats = <_Float>[];
  final events = <String>[];
  static const roundLength = 30.0;
  ArenaPhase phase = ArenaPhase.intro;
  double phaseT = 1.6, roundClock = 0, needle = 0;
  int round = 0; // 0'dan başlar
  int? roundWinner;
  double _botAtk = 1.2, _botBlock = 0;

  /// Sahadaki konumlar (0 sol … 1 sağ). Oyuncu ◀ ▶ ile yürür; vuruşlar
  /// yalnız menzildeyken tutar. Rakip vurmadan önce kısa bir hazırlık yapar
  /// (kırmızı !): geri çekilerek kaçabilir ya da savunabilirsin.
  double myX = 0.3, foeX = 0.7;

  /// Uçabilen kartlar: yükseklik (0 yerde .. 1 en yüksek). Joystick yukarı-aşağı yüksekliği değiştirir.
  bool Function(Item)? canFly;
  double myAlt = 0.45, foeAlt = 0.45;
  bool get myFly => canFly?.call(cur(0).item) ?? false;
  bool get foeFly => canFly?.call(cur(1).item) ?? false;

  /// Derinlik (0 arka … 1 ön): joystick'le yukarı-aşağı da yürünür.
  double myZ = 0.5, foeZ = 0.5;
  double foeWind = 0, _botRetreat = 0;
  static const reach = 0.3;

  /// Dövüşün akış hızı: gerçek zamanın %75'i (daha okunur, oynanır tempo).
  static const pace = 0.75;
  double get gap => foeX - myX;
  double get dist => sqrt(gap * gap + pow((foeZ - myZ) * 0.6, 2));
  bool get inRange => dist <= reach;
  bool _blocking = false;
  String? banner;
  double bannerT = 0;

  bool get over => phase == ArenaPhase.over;
  bool get fighting => phase == ArenaPhase.fight;
  _Fighter cur(int side) => teams[side][active[side]];
  bool get botBlocking => duo ? _foeBlock : _botBlock > 0;
  double get timeLeft => max(0, roundLength - roundClock);
  double get needlePos => (sin(needle) + 1) / 2;
  (int, int) get score => (wins[0], wins[1]);

  /// Oyuncu bu roundun kartını seçer; rakip de gizlice seçer, ikisi açılır.
  bool choose(int i) {
    if (phase != ArenaPhase.pick || i < 0 || i >= teams[0].length || used[0].contains(i)) return false;
    if (duo) return propose(0, i);
    active[0] = i;
    // Bot: güçlü kartlarını biraz daha sık öne sürer ama ne zaman çıkacağı belli olmaz.
    final left = [
      for (var k = 0; k < teams[1].length; k++)
        if (!used[1].contains(k)) k,
    ];
    final wsum = left.fold(0.0, (a, k) => a + teams[1][k].power);
    var r = rng.nextDouble() * wsum;
    var pick = left.last;
    for (final k in left) {
      r -= teams[1][k].power;
      if (r <= 0) {
        pick = k;
        break;
      }
    }
    _open(i, pick);
    return true;
  }

  /// Çevrimiçi gizli seçim: iki taraf da seçince kartlar birlikte açılır.
  bool propose(int side, int i) {
    if (phase != ArenaPhase.pick || offered[side] || i < 0 || i >= teams[side].length || used[side].contains(i)) return false;
    offer[side] = i;
    offered[side] = true;
    if (offer[0] != null && offer[1] != null) _open(offer[0]!, offer[1]!);
    return true;
  }

  void _open(int i, int pick) {
    active[0] = i;
    active[1] = pick;
    offer[0] = offer[1] = null;
    offered[0] = offered[1] = false;
    used[0].add(i);
    used[1].add(pick);
    if (sports) {
      final (k, b, h) = roundSport(round, teams[0][i].item, teams[1][pick].item);
      sportKind = k;
      sportBranch = b;
      sportHome = h;
    }
    for (final f in [cur(0), cur(1)]) {
      f.hp = f.maxHp;
      f.atkCd = 0.4;
      f.special = 0;
    }
    phase = ArenaPhase.reveal;
    myX = 0.3;
    foeX = 0.7;
    myZ = 0.5;
    foeZ = 0.5;
    myAlt = foeAlt = 0.45;
    foeWind = 0;
    _botRetreat = 0;
    phaseT = 3.0; // kart seçilince 3'ten geri sayım
    _ev('reveal');
  }

  void _say(String s) {
    if (duo) _cues.add(['b', s]);
    banner = s;
    bannerT = 1.3;
  }

  void _endRound(int winner) {
    roundWinner = winner;
    wins[winner]++;
    result0[0][active[0]] = winner;
    result0[1][active[1]] = winner;
    history.add(winner);
    phase = ArenaPhase.roundEnd;
    phaseT = 1.8;
    _ev(winner == 0 ? 'ko_them' : 'ko_me');
  }

  void _hit(int from, double dmg, {required String label, required bool crit}) {
    final to = 1 - from;
    final f = cur(to);
    final blocking = to == 0 ? _blocking : botBlocking;
    if (blocking) dmg *= (0.45 - f.def * 0.02).clamp(0.2, 0.45);
    dmg = max(1, dmg.roundToDouble());
    f.hp -= dmg;
    f.shake = 0.3;
    f.flash = 0.15;
    _fl(
      _Float(
        blocking ? '-${dmg.toInt()} SAVUNDU' : '-${dmg.toInt()}',
        crit ? const Color(0xFFFFE15A) : Colors.white,
        to == 0,
        crit,
      ),
    );
    if (label.isNotEmpty)
      _fl(_Float(label, crit ? const Color(0xFFFFE15A) : const Color(0xFFB8C4D6), to == 0, false));
    _ev(crit ? 'crit' : 'hit');
    cur(from).special = min(1, cur(from).special + (crit ? 0.3 : 0.14));
    f.special = min(1, f.special + 0.08);
    if (f.ko) {
      f.hp = 0;
      _endRound(from);
    }
  }

  void step(
    double dt, {
    bool attack = false,
    bool special = false,
    bool block = false,
    double dir = 0,
    double dirZ = 0,
    ArenaInput foe0 = const ArenaInput(),
  }) {
    if (over) return;
    _cues.tick(dt);
    for (final t in teams) {
      for (final f in t) {
        f.shake = max(0, f.shake - dt);
        f.flash = max(0, f.flash - dt);
      }
    }
    for (final fl in floats) {
      fl.t += dt;
    }
    floats.removeWhere((f) => f.t > 1.1);
    bannerT = max(0, bannerT - dt);
    switch (phase) {
      case ArenaPhase.intro:
        phaseT -= dt;
        if (phaseT <= 0) phase = ArenaPhase.pick;
        return;
      case ArenaPhase.pick:
        if (!duo) return;
        // Süre dolarsa sıradaki kart çıkar; maç bir kişi yüzünden kilitlenmez.
        pickT = max(0, pickT - dt);
        if (pickT <= 0) {
          for (final s in [0, 1]) {
            if (phase == ArenaPhase.pick && !offered[s]) propose(s, [for (var k = 0; k < teams[s].length; k++) if (!used[s].contains(k)) k].first);
          }
        }
        return;
      case ArenaPhase.reveal:
        phaseT -= dt;
        if (phaseT <= 0) {
          phase = ArenaPhase.fight;
          roundClock = 0;
          _ev('start');
        }
        return;
      case ArenaPhase.roundEnd:
        phaseT -= dt;
        if (phaseT <= 0) {
          round++;
          roundWinner = null;
          if (round >= rounds) {
            phase = ArenaPhase.over;
            _ev('end');
          } else {
            phase = ArenaPhase.pick;
            pickT = pickLimit;
          }
        }
        return;
      case ArenaPhase.over:
        return;
      case ArenaPhase.fight:
        break;
    }
    if (sports) return; // round mini oyunda oynanır (bkz. finishSport)
    roundClock += dt;
    dt *= pace; // süre gerçek saniyeyle akar, hareketler daha sakin
    if (duo) {
      _duoStep(dt, [ArenaInput(attack: attack, special: special, block: block, dir: dir, dirZ: dirZ), foe0]);
      return;
    }
    final me = cur(0), foe = cur(1);
    // Yürüme: savunurken yavaş.
    final walk = (0.2 + me.spd * 0.012) * (block ? 0.4 : 1);
    myX = (myX + dir * walk * dt).clamp(0.08, foeX - 0.27);
    if (myFly) {
      myAlt = (myAlt - dirZ * walk * 2.2 * dt).clamp(0.0, 1.0);
    } else {
      myZ = (myZ + dirZ * walk * 1.4 * dt).clamp(0.0, 1.0);
    }
    if (foeFly) foeAlt = 0.45 + 0.3 * sin(roundClock * 0.9);
    if (roundClock >= roundLength) {
      // Süre bitti: kalan canı (oran olarak) fazla olan kazanır.
      _endRound(me.hp / me.maxHp >= foe.hp / foe.maxHp ? 0 : 1);
      return;
    }
    _blocking = block;
    needle += dt * (5.2 - me.spd * 0.18);
    me.atkCd = max(0, me.atkCd - dt);
    foe.atkCd = max(0, foe.atkCd - dt);
    if (!block) me.special = min(1, me.special + dt * 0.03);
    foe.special = min(1, foe.special + dt * 0.03);

    // Oyuncu: zamanlama hasarı biraz değiştirir ama asıl farkı kartın gücü yapar.
    if (attack && me.atkCd <= 0 && !block && !inRange) {
      me.atkCd = 0.35;
      _fl(_Float('Uzak!', const Color(0xFFB8C4D6), false, false));
      attack = false;
    }
    if (attack && me.atkCd <= 0 && !block) {
      final d = (needlePos - 0.5).abs();
      final (mult, label, crit) = d < 0.1
          ? (1.3, 'KRİTİK!', true)
          : d < 0.28
          ? (1.0, '', false)
          : (0.75, 'Sıyırdı', false);
      me.atkCd = me.atkCooldown;
      _hit(0, me.damage * mult * (0.92 + rng.nextDouble() * 0.16), label: label, crit: crit);
      if (!fighting) return;
    }
    if (special && me.special >= 1 && !block && inRange) {
      me.special = 0;
      _say('@0');
      _ev('special');
      _hit(0, me.damage * 2.0, label: '', crit: true);
      if (!fighting) return;
    }

    // Bot: kendi hızında vurur (iyi bir oyuncu gibi), bazen savunur.
    _botBlock = max(0, _botBlock - dt);
    _botAtk -= dt;
    if (_botBlock <= 0 && me.atkCd < 0.15 && rng.nextDouble() < dt * (0.2 + foe.def * 0.02)) {
      _botBlock = 0.4 + rng.nextDouble() * 0.3;
    }
    // Bot yürür: menzil dışındaysa yaklaşır, vurduktan sonra bazen geri çekilir.
    _botRetreat = max(0, _botRetreat - dt);
    final fWalk = 0.2 + foe.spd * 0.012;
    final want = _botRetreat > 0 ? 1.0 : (gap > reach * 0.8 ? -1.0 : 0.0);
    if (foeWind <= 0) {
      foeX = (foeX + want * fWalk * dt).clamp(myX + 0.27, 0.92);
      // Derinlikte de seni takip eder (kaçarken bırakır).
      final dz = myZ - foeZ;
      if (_botRetreat <= 0 && dz.abs() > 0.05) foeZ += dz.sign * fWalk * 1.2 * dt;
      foeZ = foeZ.clamp(0.0, 1.0);
    }
    // Vuruş hazırlığı: menzildeyken başlar, bitince hâlâ menzildeysen tutar.
    if (foeWind > 0) {
      foeWind -= dt;
      if (foeWind <= 0) {
        if (inRange) {
          _botStrike(foe);
          if (!fighting) return;
        } else {
          _fl(_Float('KAÇTIN!', const Color(0xFF7CE38B), true, false));
        }
        if (rng.nextDouble() < 0.35) _botRetreat = 0.5 + rng.nextDouble() * 0.5;
      }
    } else if (_botAtk <= 0 && _botBlock <= 0 && inRange) {
      _botAtk = foe.atkCooldown * (1.0 + rng.nextDouble() * 0.25);
      foeWind = 0.45;
    }
    if (foe.special >= 1 && inRange && foeWind <= 0 && rng.nextDouble() < dt * 0.8) {
      foe.special = 0;
      _ev('special');
      _hit(1, foe.damage * 2.0, label: '@1', crit: true);
    }
  }

  /// İki gerçek oyuncu: iki taraf da aynı kurallarla oynar.
  void _duoStep(double dt, List<ArenaInput> ins) {
    _blocking = ins[0].block;
    _foeBlock = ins[1].block;
    needle += dt * (5.2 - cur(0).spd * 0.18);
    foeNeedle += dt * (5.2 - cur(1).spd * 0.18);
    for (final s in [0, 1]) {
      final f = cur(s), i = ins[s];
      final walk = (0.2 + f.spd * 0.012) * (i.block ? 0.4 : 1);
      if (s == 0) {
        myX = (myX + i.dir * walk * dt).clamp(0.08, max(0.08, foeX - 0.27));
        myFly ? myAlt = (myAlt - i.dirZ * walk * 2.2 * dt).clamp(0.0, 1.0) : myZ = (myZ + i.dirZ * walk * 1.4 * dt).clamp(0.0, 1.0);
      } else {
        foeX = (foeX + i.dir * walk * dt).clamp(min(0.92, myX + 0.27), 0.92);
        foeFly ? foeAlt = (foeAlt - i.dirZ * walk * 2.2 * dt).clamp(0.0, 1.0) : foeZ = (foeZ + i.dirZ * walk * 1.4 * dt).clamp(0.0, 1.0);
      }
      f.atkCd = max(0, f.atkCd - dt);
      if (!i.block) f.special = min(1, f.special + dt * 0.03);
    }
    if (roundClock >= roundLength) return _endRound(cur(0).hp / cur(0).maxHp >= cur(1).hp / cur(1).maxHp ? 0 : 1);
    // Aynı anda basılırsa kimin önce vuracağı kuraya kalır.
    final first = rng.nextInt(2);
    for (final s in [first, 1 - first]) {
      final f = cur(s), i = ins[s];
      if (i.block) continue;
      if (i.attack && f.atkCd <= 0) {
        if (!inRange) {
          f.atkCd = 0.35;
          _fl(_Float('Uzak!', const Color(0xFFB8C4D6), s == 1, false));
        } else {
          final d = ((i.aim ?? (s == 0 ? needlePos : (sin(foeNeedle) + 1) / 2)) - 0.5).abs();
          final (mult, label, crit) = d < 0.1
              ? (1.3, 'KRİTİK!', true)
              : d < 0.28
              ? (1.0, '', false)
              : (0.75, 'Sıyırdı', false);
          f.atkCd = f.atkCooldown;
          _hit(s, f.damage * mult * (0.92 + rng.nextDouble() * 0.16), label: label, crit: crit);
          if (!fighting) return;
        }
      }
      if (i.special && f.special >= 1 && inRange) {
        f.special = 0;
        _say('@$s');
        _ev('special');
        _hit(s, f.damage * 2.0, label: '', crit: true);
        if (!fighting) return;
      }
    }
  }

  /// Ekrandaki yazı: "@0" / "@1" o taraftaki kartın özel hareketinin adıdır.
  String words(String s) {
    if (s == '@0' || s == '@1') return '${cur(s == '@0' ? 0 : 1).move}!';
    if (s.endsWith(' SAVUNDU')) return '${s.split(' ').first} ${L('SAVUNDU')}';
    return L(s);
  }

  // ---- çevrimiçi

  @override
  (int, int) result() => score;

  @override
  Map<String, dynamic> snapshot() => {
    'p': phase.index,
    't': net2(phaseT),
    'c': net2(roundClock),
    'd': round,
    'w': wins,
    'a': active,
    'u': [for (final u in used) [...u]],
    'h': history,
    'm': [for (final x in result0) [for (final e in x.entries) [e.key, e.value]]],
    'v': roundWinner,
    'x': [for (final v in [myX, foeX, myZ, foeZ, myAlt, foeAlt]) (v * 1000).round() / 1000],
    'f': [for (final s in [0, 1]) [net2(cur(s).hp), net2(cur(s).atkCd), net2(cur(s).special), net2(cur(s).shake), net2(cur(s).flash)]],
    'b': [_blocking, _foeBlock],
    // Seçtiği belli olur, neyi seçtiği belli olmaz.
    'o': offered,
    'l': net2(pickT),
    'q': _cues.share(),
  };

  @override
  void apply(Map<String, dynamic> m) {
    List<dynamic> two(String k) => (m[k] as List).reversed.toList();
    int n(Object? v) => (v as num).toInt();
    phase = ArenaPhase.values[n(m['p'])];
    phaseT = netD(m['t']);
    roundClock = netD(m['c']);
    round = n(m['d']);
    final w = two('w'), a = two('a'), u = two('u'), x = [for (final v in m['x'] as List) netD(v)], f = two('f'), b = two('b'), o = two('o'), res = two('m');
    for (final s in [0, 1]) {
      wins[s] = n(w[s]);
      active[s] = n(a[s]);
      used[s]
        ..clear()
        ..addAll([for (final v in u[s] as List) n(v)]);
      result0[s]
        ..clear()
        ..addAll({for (final e in res[s] as List) n((e as List)[0]): 1 - n(e[1])});
      offered[s] = o[s] == true;
      final c = cur(s), v = [for (final q in f[s] as List) netD(q)];
      c.hp = v[0];
      c.atkCd = v[1];
      c.special = v[2];
      c.shake = v[3];
      c.flash = v[4];
    }
    history
      ..clear()
      ..addAll([for (final v in m['h'] as List) 1 - n(v)]);
    roundWinner = m['v'] == null ? null : 1 - n(m['v']);
    myX = 1 - x[1];
    foeX = 1 - x[0];
    myZ = x[3];
    foeZ = x[2];
    myAlt = x[5];
    foeAlt = x[4];
    _blocking = b[0] == true;
    _foeBlock = b[1] == true;
    pickT = netD(m['l']);
    for (final c in _cues.fresh(m['q'])) {
      switch (c[0]) {
        case 'e':
          events.add(switch (c[1]) { 'ko_me' => 'ko_them', 'ko_them' => 'ko_me', final e => e as String });
        case 'f':
          floats.add(_Float(_turn(c[1] as String), Color(n(c[2])), c[3] != true, c[4] == true));
        case 'b':
          banner = _turn(c[1] as String);
          bannerT = 1.3;
      }
    }
  }

  static String _turn(String s) => switch (s) { '@0' => '@1', '@1' => '@0', _ => s };

  @override
  void glide(double dt) {
    for (final f in [cur(0), cur(1)]) {
      f.shake = max(0, f.shake - dt);
      f.flash = max(0, f.flash - dt);
      f.atkCd = max(0, f.atkCd - dt * pace);
    }
    for (final fl in floats) {
      fl.t += dt;
    }
    floats.removeWhere((f) => f.t > 1.1);
    bannerT = max(0, bannerT - dt);
    if (phase == ArenaPhase.pick) {
      pickT = max(0, pickT - dt);
    } else {
      phaseT = max(0, phaseT - dt);
    }
    if (fighting) {
      roundClock += dt;
      needle += dt * pace * (5.2 - cur(0).spd * 0.18);
    }
  }

  void _botStrike(_Fighter foe) {
    // Yüksekte uçan kuşa yerdeki hayvan zor yetişir.
    if (myFly && !foeFly && myAlt > 0.7 && rng.nextDouble() < 0.6) {
      _fl(_Float('HAVADA!', const Color(0xFF7CE38B), true, false));
      return;
    }
    {
      final r = rng.nextDouble();
      final (mult, label, crit) = r < 0.3
          ? (1.3, 'KRİTİK!', true)
          : r < 0.85
          ? (1.0, '', false)
          : (0.75, 'Sıyırdı', false);
      _hit(1, foe.damage * mult * (0.92 + rng.nextDouble() * 0.16), label: label, crit: crit);
    }
  }
}

// ---------------------------------------------------------------- ekran

class ArenaDuelScreen extends StatefulWidget {
  const ArenaDuelScreen({super.key, required this.category, required this.me, required this.rival, this.tournament, this.link});

  /// Çevrimiçi: rakibi kendi telefonundan arkadaşın oynar.
  final MatchLink? link;
  final Category category;
  final MatchTeam me, rival;
  final String? tournament;

  @override
  State<ArenaDuelScreen> createState() => _ArenaDuelScreenState();
}

class _ArenaDuelScreenState extends State<ArenaDuelScreen> with SingleTickerProviderStateMixin, DuelNet<ArenaDuelScreen> {
  @override
  MatchLink? get link => widget.link;
  @override
  DuelSim get duel => sim;

  /// Misafirin seçtiği kart (round, sıra) ve son vuruşundaki ibre.
  List<int>? _mine;
  double _aim = 0.5;

  @override
  Map<String, dynamic> pad() => {'j': [net2(-_walk.dx), net2(JoySettings.fine(_walk.dy))], 'b': _block, 'i': net2(_aim), if (_mine != null) 'c': _mine};

  void _choose(int i) {
    if (waiting || sim.phase != ArenaPhase.pick) return;
    if (guest) {
      if (sim.offered[0] || _mine?.first == sim.round || sim.used[0].contains(i)) return;
      setState(() => _mine = [sim.round, i]);
      HapticFeedback.mediumImpact();
    } else if (sim.choose(i)) {
      _mine = [sim.round, i];
      HapticFeedback.mediumImpact();
    }
  }

  bool get _picked => link != null && sim.phase == ArenaPhase.pick && _mine?.first == sim.round;

  /// Sahnenin zemini: arka plandaki ufuk çizgisi dövüşçülerin ayağına oturur.
  final _stageKey = GlobalKey();
  double? _horizonPx;

  /// Kanatlı ya da süzülen kartlar havada durur.
  bool _flies(Item it) {
    final b = bodyFor(it, widget.category);
    return b == Body.bird || b == Body.dragon || b == Body.bug || b == Body.orb || b == Body.planet;
  }

  late ArenaSim sim = ArenaSim(widget.category, widget.me, widget.rival, duo: widget.link != null)..canFly = _flies;
  late final ArenaTheme theme = arenaThemeFor(widget.category);
  late final GameTicker _ticker = GameTicker(_tick);
  final _audio = MatchAudio();
  Duration _last = Duration.zero;
  bool _attack = false, _special = false, _block = false;
  Offset _joy = Offset.zero, _walk = Offset.zero;
  double _time = 0;

  late final EmuCharacter? _myChar = () {
    try {
      return characterById(Wallet.instance.selected) ?? characters.first;
    } catch (_) {
      return null;
    }
  }();

  @override
  void initState() {
    super.initState();
    allowLandscape(this);
    openDuel();
    _ticker.start();
    _audio.start();
    ItemColors.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    portraitOnly(this);
    closeDuel();
    _ticker.dispose();
    _audio.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 20);
    _last = now;
    _time += dt;
    _walk = JoySettings.ease(_walk, _joy, dt);
    // Düz yürürken parmağın hafif kayması derinliğe/yüksekliğe geçmez.
    if (waiting) return;
    if (guest) {
      sim.glide(dt);
      if (sim.fighting) {
        if (_attack) {
          _aim = sim.needlePos;
          tap('a');
        }
        if (_special) tap('s');
      }
    } else {
      var foe = const ArenaInput();
      if (live) {
        final p = link!.input, c = p['c'], j = peerStick;
        if (c is List && c.length == 2 && (c[0] as num).toInt() == sim.round) sim.propose(1, (c[1] as num).toInt());
        foe = ArenaInput(attack: tapped('a'), special: tapped('s'), block: p['b'] == true, dir: j.dx, dirZ: j.dy, aim: (p['i'] as num?)?.toDouble());
      }
      sim.step(dt, attack: _attack, special: _special, block: _block, dir: _walk.dx, dirZ: JoySettings.fine(_walk.dy), foe0: foe);
    }
    _attack = false;
    _special = false;
    for (final e in sim.events) {
      switch (e) {
        case 'hit':
          _audio.play('kick', volume: 0.8);
        case 'crit':
          _audio.play('kick');
          _audio.play('ooh', volume: 0.7);
          HapticFeedback.lightImpact();
        case 'special':
          _audio.play('ooh');
          HapticFeedback.mediumImpact();
        case 'ko_them':
          _audio.play('goal');
          MatchCheer.score(true);
          HapticFeedback.heavyImpact();
        case 'ko_me':
          _audio.play('groan');
          MatchCheer.score(false);
        case 'start':
          _audio.play('whistle');
        case 'end':
          _audio.play('whistle_end');
      }
    }
    sim.events.clear();
    final danger = 1 - min(sim.cur(0).hp / sim.cur(0).maxHp, sim.cur(1).hp / sim.cur(1).maxHp);
    _audio.intensity(danger.toDouble());
    setState(() {});
  }

  SportGame? _game;
  int _gameRound = -1;

  /// Spor kategorisinde roundun mini oyunu (her round yeni oyun).
  Widget _sportGame() {
    if (_gameRound != sim.round || _game == null) {
      _gameRound = sim.round;
      _game = makeSportGame(
        sim.sportKind ?? SportKind.race,
        sim.athlete(0, name: sim.cur(0).item.name, color: widget.me.color),
        sim.athlete(1, name: sim.cur(1).item.name, color: widget.rival.color),
        branch: sim.sportBranch,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: SportGameView(
        key: ValueKey('sport${sim.round}'),
        game: _game!,
        audio: _audio,
        title: sim.sportBranch,
        onDone: (w) => setState(() => sim.finishSport(w)),
      ),
    );
  }

  /// Açılışta hangi branşta oynanacağı.
  String get _sportLine {
    final home = sim.sportHome;
    final b = trUpper(sim.sportBranch);
    if (home == null) return b;
    return home == 0 ? Lf('{0} · SENİN SAHAN', {'0': b}) : Lf('{0} · RAKİBİN SAHASI', {'0': b});
  }

  void _restart() => setState(() {
    sim = ArenaSim(widget.category, widget.me, widget.rival)..canFly = _flies;
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: const Color(0xFF07080A),
      body: DefaultTextStyle(
        style: TextStyle(fontFamily: AppFonts.family, color: Colors.white),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _ArenaPainter(theme, _time, horizon: _horizonPx)),
            ),
            SafeArea(
              child: Column(
                children: [
                  _scoreboard(),
                  if (sim.sports && sim.phase == ArenaPhase.fight)
                    Expanded(child: _sportGame())
                  else if (isLand(context)) ...[
                    // Yatay: dövüş oyunu gibi tam ekran sahne; joystick solda, tuşlar sağda.
                    // Kartlar yalnızca seçim anında açılır, dövüşte sıradakiler küçük görünür.
                    Expanded(
                      child: Stack(
                        children: [
                          Positioned.fill(child: _stage()),
                          if (!sim.sports && sim.phase != ArenaPhase.pick) ...[
                            Positioned(
                              left: 12,
                              bottom: 8,
                              child: GameJoystick(size: 120, onChanged: (v) => _joy = v),
                            ),
                            Positioned(
                              right: 0,
                              bottom: 8,
                              width: 330,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [_needleBar(), const SizedBox(height: 6), _controls(joy: false)],
                              ),
                            ),
                            // Joystick ile tuşların arasında kalır; sığmazsa küçülür.
                            Positioned(left: 144, right: 336, bottom: 10, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: _nextCards()))),
                          ],
                          if (sim.phase == ArenaPhase.pick)
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 4,
                              child: Center(child: SizedBox(width: 520, child: _bench())),
                            ),
                        ],
                      ),
                    ),
                  ] else ...[
                    Expanded(child: _stage()),
                    if (!sim.sports) _needleBar(),
                    const SizedBox(height: 10),
                    _bench(),
                    const SizedBox(height: 10),
                    if (!sim.sports) _controls(),
                    SizedBox(height: 10 + bottomInset * 0),
                  ],
                ],
              ),
            ),
            if (sim.phase == ArenaPhase.intro) _intro(),
            if (sim.over && link == null) HidePause(child: _endView()),
            ...duelLayers(sim.over),
          ],
        ),
      ),
    );
  }

  // -------- skorbord: emote tarzı küçük piksel panel, ortada
  Widget _scoreboard() {
    final t = sim.timeLeft.ceil();
    // Her raunt bir kare: kazananın renginde dolar.
    Widget side(int s) {
      final team = s == 0 ? widget.me : widget.rival;
      final color = Tv.team(team.color);
      final info = Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: s == 0 ? CrossAxisAlignment.start : CrossAxisAlignment.end,
            children: [
              Text(s == 0 ? L('SEN') : trUpper(team.name).replaceFirst('BOT ', ''), maxLines: 1, overflow: TextOverflow.ellipsis, style: Tv.text(14)),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var r = 0; r < sim.rounds; r++)
                      Container(width: 11, height: 4, margin: const EdgeInsets.only(right: 2), color: r < sim.history.length && sim.history[r] == s ? color : Tv.line),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              FittedBox(fit: BoxFit.scaleDown, child: Text('${synergyName(widget.category)} ${sim.chem(s).toStringAsFixed(1)}', style: Tv.text(9.5, color: Tv.soft, weight: FontWeight.w600))),
            ],
          ),
        ),
      );
      final bar = Container(width: 5, height: 48, color: color);
      return Expanded(child: Container(height: 48, color: Tv.plum, child: Row(children: s == 0 ? [bar, if (_myChar != null) ...[const SizedBox(width: 6), CharacterAvatar(_myChar, size: 30, aura: false)], info] : [info, bar])));
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 0),
      child: Row(
        children: [
          PixelCloseButton(onTap: () => Navigator.maybePop(context)),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Row(
                  children: [
                    side(0),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(width: 72, height: 30, color: Tv.paper, alignment: Alignment.center, child: Text('${sim.wins[0]}  ${sim.wins[1]}', style: Tv.text(20, color: Tv.plum, weight: FontWeight.w900))),
                        Container(
                          width: 72,
                          height: 18,
                          color: Tv.deep,
                          alignment: Alignment.center,
                          child: Text(sim.fighting ? 'R${sim.round + 1}/${sim.rounds}  ${tvClock(t)}' : 'R${min(sim.round + 1, sim.rounds)}/${sim.rounds}', maxLines: 1, style: Tv.text(10, weight: FontWeight.w700)),
                        ),
                      ],
                    ),
                    side(1),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 48), // sağdaki duraklatma tuşuna yer: tabela tam ortada
        ],
      ),
    );
  }

  // -------- sahne: iki kart, can barları, uçan sayılar
  Widget _stage() => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      // Yatayda dövüş oyunu gibi: dövüşçüler büyük, zemin altta, derinlik az.
      final land = isLand(context);
      final fwBase = land ? min(w * 0.24, h * 0.55) : min(w * 0.24, h * 0.32);
      final fhBase = fwBase * 0.72;
      final fw = fwBase, fh = fhBase;
      double zY(double z) => (z - 0.5) * h * (land ? 0.08 : 0.22);
      final groundY = h * (land ? 0.6 : 0.8); // yatayda tuşlar zeminin önünde kalır
      final frame = (_time * 4).floor();
      final showFighters =
          sim.phase == ArenaPhase.reveal || sim.phase == ArenaPhase.fight || sim.phase == ArenaPhase.roundEnd;
      Widget fighter(int side) {
        final z = side == 0 ? sim.myZ : sim.foeZ;
        final sc = 0.86 + 0.28 * z; // önde büyük, arkada küçük
        final fw = fwBase * sc, fh = fhBase * sc;
        final koing = sim.phase == ArenaPhase.roundEnd && sim.roundWinner != side;
        final f = sim.cur(side);
        final shake = f.shake > 0 ? sin(f.shake * 70) * 5 : 0.0;
        final lunge = _lunge(f) * w * (land ? 0.07 : 0.2);
        final knock = f.shake * 40;
        final bob = (frame.isOdd ? -1.5 : 0.0);
        final dx = side == 0 ? lunge - knock : -lunge + knock;
        final koK = koing ? ((1.8 - sim.phaseT) / 0.5).clamp(0.0, 1.0) : 0.0;
        // Uçabilenler (kuş, ejderha, böcek…) havada süzülür, diğerleri yerde durur.
        final air = _flies(f.item) && koK == 0;
        final body = bodyFor(f.item, widget.category);
        final l = _lunge(f); // 0..1 saldırı anı
        final alt = side == 0 ? sim.myAlt : sim.foeAlt;
        // Türüne göre saldırı: uçan dalış yapar, kedi/at/dinozor atılıp sıçrar,
        // yılan/ahtapot uzanıp sıkar, iri hayvanlar yeri sarsar.
        var lift = air ? fh * (0.25 + 0.75 * alt) * (1 - l * 0.85) + sin(_time * 3 + side * 1.7) * fh * 0.08 : 0.0;
        var sx = 1.0, sy = 1.0;
        switch (body) {
          case Body.cat || Body.quad || Body.horse || Body.ape || Body.rex || Body.lizard || Body.human:
            lift += sin(l * pi) * fh * 0.35;
          case Body.serpent || Body.octo || Body.fish || Body.shark:
            sx = 1 + 0.3 * l;
            sy = 1 - 0.15 * l;
          case Body.elephant || Body.big || Body.sauropod || Body.stego || Body.bear:
            sy = 1 + 0.08 * sin(l * pi);
          default:
        }
        return Positioned(
          left: ((side == 0 ? sim.myX : sim.foeX) * w - fw / 2 + dx + shake).clamp(-fw * 0.1, w - fw * 0.9),
          // Derinlik: arkadaki biraz yukarıda ve küçük görünür.
          top: groundY - fh + bob + zY(z) - lift,
          child: Opacity(
            opacity: 1 - koK * 0.6,
            child: Transform(
              alignment: side == 0 ? Alignment.bottomLeft : Alignment.bottomRight,
              transform: Matrix4.diagonal3Values(sx, sy, 1),
              child: SizedBox(
                width: fw,
                height: fh,
                child: CustomPaint(
                  painter: PixelFighterPainter.forItem(
                    f.item,
                    widget.category,
                    fallback: side == 0 ? widget.me.color : widget.rival.color,
                    facingLeft: side == 1,
                    flash: f.flash,
                    frame: frame,
                    ko: koK,
                    shield: side == 0 ? _block : sim.botBlocking,
                    airborne: air,
                  ),
                ),
              ),
            ),
          ),
        );
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        final box = _stageKey.currentContext?.findRenderObject() as RenderBox?;
        if (box == null || !box.attached) return;
        final y = box.localToGlobal(Offset(0, groundY + zY(0) - fhBase * 0.2)).dy;
        if (_horizonPx == null || (_horizonPx! - y).abs() > 0.5) _horizonPx = y;
      });
      Widget airShadow(int side) {
        final f = sim.cur(side);
        if (!_flies(f.item)) return const Positioned(left: 0, top: 0, child: SizedBox.shrink());
        final z = side == 0 ? sim.myZ : sim.foeZ;
        final sw = fwBase * (0.86 + 0.28 * z) * 0.55;
        return Positioned(
          left: (side == 0 ? sim.myX : sim.foeX) * w - sw / 2,
          top: groundY + zY(z) - fhBase * 0.1,
          child: Container(
            width: sw,
            height: sw * 0.16,
            decoration: BoxDecoration(color: const Color(0x44000000), borderRadius: BorderRadius.circular(sw)),
          ),
        );
      }

      return Stack(
        key: _stageKey,
        clipBehavior: Clip.none,
        children: [
          if (showFighters) ...[airShadow(0), airShadow(1)],
          // Üstte dövüş oyunu tarzı can barları
          if (sim.phase == ArenaPhase.pick || sim.phase == ArenaPhase.intro) Positioned.fill(
              // Yatayda alttaki kartlara (yaklaşık 92) binmesin.
              child: land
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: 96, top: 4),
                      child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: w, child: _pickPrompt())),
                    )
                  : _pickPrompt(),
            ),
          if (showFighters)
            Positioned(
              left: 14,
              top: 8,
              width: w * 0.43,
              child: _HpBar(f: sim.cur(0), color: widget.me.color, width: w * 0.43),
            ),
          if (showFighters)
            Positioned(
              right: 14,
              top: 8,
              width: w * 0.43,
              child: _HpBar(f: sim.cur(1), color: widget.rival.color, width: w * 0.43, right: true),
            ),
          // Arkadaki önce çizilir (derinlik).
          if (showFighters) ...(sim.myZ <= sim.foeZ ? [fighter(0), fighter(1)] : [fighter(1), fighter(0)]),
          // Rakip vurmaya hazırlanıyor: geri çekil ya da savun.
          if (sim.fighting && sim.foeWind > 0)
            Positioned(
              left: sim.foeX * w - 12,
              top: groundY - fh - 30 + zY(sim.foeZ),
              child: Text(
                '!',
                style: TextStyle(fontFamily: pixelFont, fontSize: 23, color: Color(0xFFFF4A4A)),
              ),
            ),
          if (sim.phase == ArenaPhase.reveal)
            Positioned(
              left: 0,
              right: 0,
              top: groundY - fh - 70,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.scale(
                      scale: Curves.elasticOut.transform(((3.0 - sim.phaseT) / 0.6).clamp(0.0, 1.0)),
                      child: const PixelVs(size: 76),
                    ),
                    Text(
                      '${sim.phaseT.ceil().clamp(1, 3)}',
                      style: TextStyle(fontFamily: pixelFont, 
                        fontSize: 37,
                        color: Color(0xFFFFE9A8),
                        shadows: [Shadow(color: Colors.black87, offset: Offset(2, 2))],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (sim.phase == ArenaPhase.reveal && sim.sports)
            Positioned(
              left: 0,
              right: 0,
              top: groundY + 6,
              child: Text(
                _sportLine,
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: theme.accent,
                  shadows: const [Shadow(color: Colors.black, offset: Offset(2, 2))],
                ),
              ),
            ),
          for (final (fl, y) in _floatRows(groundY - fh - 10))
            Positioned(
              left: fl.mine ? w * 0.12 : null,
              right: fl.mine ? null : w * 0.12,
              width: fw,
              top: y,
              child: Opacity(
                opacity: (1.1 - fl.t).clamp(0.0, 1.0),
                child: Text(
                  sim.words(fl.text),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                    fontSize: fl.big ? 30 : 16,
                    fontWeight: FontWeight.w900,
                    color: fl.color,
                    shadows: const [Shadow(color: Colors.black, offset: Offset(2, 2))],
                  ),
                ),
              ),
            ),
          if (sim.bannerT > 0)
            Center(
              child: Text(
                sim.words(sim.banner ?? ''),
                style: TextStyle(fontFamily: pixelFont, 
                  fontSize: 31,
                  color: theme.accent,
                  shadows: const [Shadow(color: Colors.black, offset: Offset(3, 3))],
                ),
              ),
            ),
          if (sim.phase == ArenaPhase.roundEnd)
            Center(
              child: Text(
                sim.roundWinner == 0 ? L('ROUND SENİN!') : L('ROUND RAKİBİN'),
                style: TextStyle(fontFamily: pixelFont, 
                  fontSize: 34,
                  color: Color(0xFFFFE15A),
                  shadows: [Shadow(color: Colors.black, offset: Offset(3, 3))],
                ),
              ),
            ),
        ],
      );
    },
  );

  double _lunge(_Fighter f) {
    final cd = f.atkCooldown;
    final k = f.atkCd / cd; // 1 → 0 vurduktan sonra
    return k > 0.75 ? (1 - k) * 4 : (k > 0.5 ? (k - 0.5) * 4 : 0);
  }

  // -------- zamanlama ibresi
  /// Uçan sayılar: aynı taraftakiler alt alta dizilir, üst üste binmez ve
  /// can barının üstüne çıkmaz.
  List<(_Float, double)> _floatRows(double base) {
    final free = [62.0, 62.0];
    final rows = <(_Float, double)>[];
    for (final fl in sim.floats) {
      final s = fl.mine ? 0 : 1;
      final y = max(free[s], base - fl.t * 55 + (fl.big ? 0 : 30));
      free[s] = y + (fl.big ? 40 : 22);
      rows.add((fl, y));
    }
    return rows;
  }

  Widget _needleBar() {
    final ready = sim.cur(0).atkCd <= 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: SizedBox(
        height: 26,
        child: CustomPaint(painter: _NeedlePainter(sim.needlePos, ready), size: Size.infinite),
      ),
    );
  }

  // -------- yedekler: dokunarak oyuna sok
  Widget _pickPrompt() {
    final picking = sim.phase == ArenaPhase.pick;
    return Column(
      mainAxisSize: isLand(context) ? MainAxisSize.min : MainAxisSize.max,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'ROUND ${sim.round + 1}/${sim.rounds}',
          style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 2.4, color: theme.accent),
        ),
        const SizedBox(height: 6),
        Text(
          _picked ? L('Rakibin seçiyor…') : L('Bu round kimi gönderiyorsun?'),
          style: TextStyle(fontFamily: pixelFont, 
            fontSize: 22,
            shadows: [Shadow(color: Colors.black, offset: Offset(2, 2))],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          link == null
              ? L('Rakip de gizlice seçiyor. Seçimler aynı anda açılır.')
              : sim.offered[1] && !_picked
              ? Lf('Rakibin hazır, seni bekliyor! {0} sn', {'0': sim.pickT.ceil()})
              : Lf('Seçimler aynı anda açılır · {0} sn', {'0': sim.pickT.ceil()}),
          style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 12.5, color: Colors.white.withValues(alpha: 0.8)),
        ),
        const SizedBox(height: 18),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CustomPaint(
                painter: PixelFramePainter(edge: widget.rival.color, fill: const Color(0xFF15141A), u: 3),
                child: SizedBox(
                  width: 74,
                  height: 74,
                  child: Center(
                    child: Opacity(
                      opacity: picking ? 0.6 + 0.4 * sin(_time * 5).abs() : 1,
                      child: const Sprite('question', size: 40, cells: 12, shadow: false),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          Lf('{0} · kalan {1} kart', {'0': widget.rival.name, '1': sim.rounds - sim.used[1].length}),
          style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white70),
        ),
      ],
    );
  }

  /// Yatay dövüşte: sıradaki (henüz oynamamış) kartların küçük yüzleri.
  Widget _nextCards() {
    final team = sim.teams[0];
    final left = [for (var i = 0; i < team.length; i++) if (!sim.used[0].contains(i) && sim.cur(0) != team[i]) team[i]];
    if (left.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      color: const Color(0xAA0B0A0E),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(L('SIRADA'), style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white54)),
          const SizedBox(width: 6),
          for (final f in left) Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: PixelPortrait(item: f.item, size: 26, edge: widget.me.color, u: 2)),
        ],
      ),
    );
  }

  /// Senin 5 kartın: round başında birine dokunup gönderirsin. Kullanılan
  /// kartın üstünde o roundun sonucu (kazandı/kaybetti) görünür.
  Widget _bench() {
    final team = sim.teams[0];
    final picking = sim.phase == ArenaPhase.pick;
    return SizedBox(
      height: 84,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 5; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: i >= team.length ? _emptySlot() : _benchCard(i, team[i], picking),
              ),
            ),
        ],
      ),
    );
  }

  static Color _bondColor(double b) =>
      b >= 0.7 ? const Color(0xFF13D17B) : (b >= 0.45 ? const Color(0xFFFFD34A) : const Color(0xFFFF5A5A));

  Widget _emptySlot() => CustomPaint(
    painter: PixelFramePainter(edge: const Color(0xFF2A2C33), fill: const Color(0x8815141A), u: 2.5),
    child: const SizedBox.expand(),
  );

  Widget _benchCard(int i, _Fighter f, bool picking) {
    final used = sim.used[0].contains(i);
    final res = sim.result0[0][i];
    final isActive = !picking && used && sim.active[0] == i && sim.phase != ArenaPhase.over;
    final chosen = _picked && _mine![1] == i;
    final canPick = picking && !used && !_picked;
    final edge = isActive || chosen
        ? const Color(0xFFE6B53A)
        : canPick
        ? Color.lerp(widget.me.color, Colors.white, 0.25 + 0.25 * sin(_time * 5).abs())!
        : const Color(0xFF3A3944);
    return GestureDetector(
      onTap: () {
        _choose(i);
      },
      child: Opacity(
        opacity: (used && !isActive) || (_picked && !chosen) ? 0.45 : 1,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(
                    painter: PixelFramePainter(edge: edge, fill: const Color(0xFF15141A), u: 2.5, glow: canPick),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: CustomPaint(
                        painter: PixelFighterPainter.forItem(
                          f.item,
                          widget.category,
                          fallback: widget.me.color,
                          facingLeft: false,
                        ),
                      ),
                    ),
                  ),
                  if (res != null)
                    Positioned(
                      right: 3,
                      top: 3,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        color: res == 0 ? const Color(0xFF13A86B) : const Color(0xFFD7262E),
                        child: Text(
                          res == 0 ? 'G' : 'M',
                          style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 10, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 3),
            SizedBox(
              height: 14,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  f.item.name,
                  maxLines: 1,
                  style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 10.5, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${Lf('GÜÇ {0}', {'0': f.power.toStringAsFixed(1)})} ',
                    style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, color: Color(0xFFE6B53A)),
                  ),
                  TextSpan(
                    text: '${f.synergyPct >= 0 ? '+' : ''}${f.synergyPct}%',
                    style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, color: _bondColor(f.bond)),
                  ),
                ],
              ),
              style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 9.5, fontWeight: FontWeight.w900),
            ),
          ],
        ),
      ),
    );
  }

  // -------- tuşlar
  Widget _controls({bool joy = true}) {
    final me = sim.cur(0);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          // Futboldaki gibi joystick: her yöne yürü, yaklaş, kaç.
          if (joy) ...[GameJoystick(size: 112, onChanged: (v) => _joy = v), const SizedBox(width: 8)],
          Expanded(
            child: _PixelButton(
              label: L(theme.block),
              color: const Color(0xFF1F4FD1),
              icon: 'shield',
              onDown: () => _block = true,
              onUp: () => _block = false,
              active: _block,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: _PixelButton(
              label: L(theme.attack),
              color: const Color(0xFFD7262E),
              icon: 'sword',
              height: 84,
              fill: me.atkCd <= 0 ? 1 : 1 - me.atkCd / me.atkCooldown,
              onDown: () => _attack = true,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Tooltip(
              message: Lf('{0}: vurdukça dolar, dolunca 2 kat hasar', {'0': me.move}),
              child: _PixelButton(
                label: me.special >= 1 ? me.move : '${me.move} %${(me.special * 100).floor()}',
                color: const Color(0xFFE6B53A),
                icon: 'flame',
                fill: me.special,
                dim: me.special < 1,
                active: me.special >= 1, // dolunca parlar
                onDown: () => _special = true,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _intro() {
    final n = sim.phaseT.ceil();
    return Positioned.fill(
      child: Container(
        color: Colors.black54,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.tournament != null)
              Text(
                trUpper(widget.tournament!),
                style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 2.4, color: theme.accent),
              ),
            Text(
              trUpper(isEnglish && theme.title.endsWith(' Arenası') ? '${theme.title.substring(0, theme.title.length - 8)} Arena' : L(theme.title)),
              style: TextStyle(fontFamily: pixelFont, fontSize: 22, letterSpacing: 2),
            ),
            const SizedBox(height: 10),
            const PixelVs(size: 70),
            Text(
              '$n',
              style: TextStyle(fontFamily: pixelFont, fontSize: 50, color: Color(0xFFFFE9A8)),
            ),
            const SizedBox(height: 6),
            Text(
              L('İbre altın bölgedeyken vur · Yedeğe dokunup oyuna sok'),
              style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 12, color: Colors.white70),
            ),
            const SizedBox(height: 4),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 28),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              color: Colors.black54,
              child: Text(
                Lf('Altın düğme ({0}) vurdukça dolar; dolunca bas, 2 kat hasar!', {'0': sim.cur(0).move}),
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 12, color: Color(0xFFFFD45A), fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _endView() {
    final (a, b) = sim.score;
    final win = a > b;
    final draw = a == b;
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.72),
        alignment: Alignment.center,
        child: PixelCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                draw ? L('BERABERE') : (win ? L('KAZANDIN!') : L('KAYBETTİN')),
                style: TextStyle(
                  fontFamily: pixelFont,
                  fontSize: 27,
                  letterSpacing: 2,
                  color: win ? rampGold[4] : Colors.white,
                  shadows: [Shadow(color: win ? rampGold[0] : const Color(0xFF2A1A04), offset: const Offset(3, 3))],
                ),
              ),
              const SizedBox(height: 6),
              Text('$a - $b ROUND', style: TextStyle(fontFamily: pixelFont, fontSize: 16, color: Colors.white70)),
              const SizedBox(height: 18),
              if (widget.tournament != null)
                _endButton('Devam', () => Navigator.pop(context, (a, b)))
              else ...[
                _endButton('Rövanş', _restart),
                const SizedBox(height: 10),
                _endButton('Kapat', () => Navigator.pop(context, (a, b)), primary: false),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _endButton(String text, VoidCallback onTap, {bool primary = true}) =>
      PixelButton(width: 240, label: trUpper(text), onTap: onTap, ramp: primary ? rampGold : rampViolet, height: primary ? 54 : 46, fontSize: primary ? 18 : 15);
}

// ---------------------------------------------------------------- parçalar

/// Kartın fotoğrafı düşük çözünürlükte, keskin piksellerle (emote tarzı).
class PixelPortrait extends StatelessWidget {
  const PixelPortrait({
    super.key,
    required this.item,
    required this.size,
    required this.edge,
    this.shield = false,
    this.u = 4,
  });
  final Item item;
  final double size, u;
  final Color edge;
  final bool shield;

  @override
  Widget build(BuildContext context) {
    final asset = item.image?.asset;
    final inner = asset == null
        ? Container(
            color: edge.withValues(alpha: 0.35),
            alignment: Alignment.center,
            child: Text(
              item.name.characters.first.toUpperCase(),
              style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: size * 0.4, fontWeight: FontWeight.w900),
            ),
          )
        : Image.asset(
            asset,
            fit: BoxFit.cover,
            cacheWidth: 28,
            filterQuality: FilterQuality.none,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => Container(color: edge.withValues(alpha: 0.35)),
          );
    return CustomPaint(
      foregroundPainter: shield ? _ShieldPainter() : null,
      painter: PixelFramePainter(edge: edge, u: u),
      child: SizedBox(
        width: size,
        height: size,
        child: Padding(
          padding: EdgeInsets.all(u * 1.5),
          child: ClipRect(child: inner),
        ),
      ),
    );
  }
}

class _ShieldPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).inflate(6);
    canvas.drawRect(r, Paint()..color = const Color(0x333FA9F5));
    canvas.drawRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0xCC3FA9F5),
    );
  }

  @override
  bool shouldRepaint(_ShieldPainter o) => false;
}

class _HpBar extends StatelessWidget {
  const _HpBar({required this.f, required this.color, required this.width, this.right = false});
  final _Fighter f;
  final bool right;
  final Color color;
  final double width;

  @override
  Widget build(BuildContext context) {
    final k = (f.hp / f.maxHp).clamp(0.0, 1.0);
    final c = k > 0.5 ? const Color(0xFF13A86B) : (k > 0.25 ? const Color(0xFFF08A24) : const Color(0xFFD7262E));
    const segs = 10;
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: right ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: width,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: right ? Alignment.centerRight : Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                textDirection: right ? TextDirection.rtl : TextDirection.ltr,
                children: [
                  PixelPortrait(item: f.item, size: 30, edge: color, u: 2),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: Text(
                      f.item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        shadows: [Shadow(color: Colors.black, offset: Offset(1, 1))],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${f.synergyPct >= 0 ? '+' : ''}${f.synergyPct}%',
                    style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: _ArenaDuelScreenState._bondColor(f.bond),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 3),
          Container(
            height: 12,
            padding: const EdgeInsets.all(2),
            color: const Color(0xFF0B0A0E),
            child: Row(
              textDirection: right ? TextDirection.rtl : TextDirection.ltr,
              children: [
                for (var i = 0; i < segs; i++)
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.only(right: 1.5),
                      color: (i + 1) / segs <= k + 0.05 ? c : const Color(0xFF2A2C33),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          // Özel gücü
          Container(
            height: 4,
            color: const Color(0xFF0B0A0E),
            alignment: right ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: f.special,
              child: Container(color: const Color(0xFFE6B53A)),
            ),
          ),
        ],
      ),
    );
  }
}

class _NeedlePainter extends CustomPainter {
  _NeedlePainter(this.pos, this.ready);
  final double pos;
  final bool ready;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final r = Rect.fromLTWH(0, 4, w, h - 8);
    canvas.drawRect(r.inflate(3), Paint()..color = const Color(0xFF0B0A0E));
    canvas.drawRect(r, Paint()..color = const Color(0xFF3A2A2A));
    canvas.drawRect(Rect.fromLTRB(w * 0.22, r.top, w * 0.78, r.bottom), Paint()..color = const Color(0xFF13A86B));
    canvas.drawRect(Rect.fromLTRB(w * 0.4, r.top, w * 0.6, r.bottom), Paint()..color = const Color(0xFFE6B53A));
    canvas.drawRect(Rect.fromLTRB(w * 0.4, r.top, w * 0.6, r.top + 3), Paint()..color = const Color(0xFFFFE9A8));
    final x = pos * w;
    canvas.drawRect(Rect.fromLTWH(x - 4, 0, 8, h), Paint()..color = const Color(0xFF0B0A0E));
    canvas.drawRect(Rect.fromLTWH(x - 2, 1, 4, h - 2), Paint()..color = ready ? Colors.white : const Color(0xFF6B6B78));
  }

  @override
  bool shouldRepaint(_NeedlePainter o) => o.pos != pos || o.ready != ready;
}

class _PixelButton extends StatefulWidget {
  const _PixelButton({
    required this.label,
    required this.color,
    required this.icon,
    required this.onDown,
    this.onUp,
    this.fill = 1,
    this.dim = false,
    this.active = false,
    this.height = 72,
  });
  final String label;
  final Color color;
  final String icon;
  final VoidCallback onDown;
  final VoidCallback? onUp;
  final double fill, height;
  final bool dim, active;

  @override
  State<_PixelButton> createState() => _PixelButtonState();
}

class _PixelButtonState extends State<_PixelButton> {
  bool _down = false;

  void _set(bool v) {
    setState(() => _down = v);
    if (v) {
      widget.onDown();
    } else {
      widget.onUp?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.dim ? Color.lerp(widget.color, const Color(0xFF2A2C33), 0.55)! : widget.color;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: Transform.translate(
        offset: Offset(0, _down ? 3 : 0),
        child: CustomPaint(
          painter: PixelFramePainter(edge: Color.lerp(c, Colors.black, 0.45)!, fill: c, u: 4, glow: widget.active),
          child: SizedBox(
            height: widget.height,
            child: Stack(
              children: [
                if (widget.fill < 1)
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 7,
                    child: Container(
                      height: 5,
                      color: Colors.black45,
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: widget.fill.clamp(0.0, 1.0),
                        child: Container(color: Colors.white),
                      ),
                    ),
                  ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.icon.isNotEmpty)
                        Sprite(widget.icon, size: widget.height * 0.4, cells: 16, shadow: false),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.2,
                              shadows: [Shadow(color: Colors.black54, offset: Offset(1, 1))],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Arena arka planı: alan türüne göre piksel manzara.
class _ArenaPainter extends CustomPainter {
  _ArenaPainter(this.t, this.time, {this.horizon});
  final ArenaTheme t;
  final double time;
  final double? horizon;

  @override
  void paint(Canvas canvas, Size size) =>
      paintMatte(canvas, size, () => _paintRaw(canvas, size));

  void _paintRaw(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final u = max(2.0, (min(w, h * 0.5) / 96).floorToDouble());
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [t.top, t.bottom],
        ).createShader(Offset.zero & size),
    );
    final horizon = this.horizon ?? h * 0.64;
    void px(double x, double y, Color c, [double s = 1]) =>
        canvas.drawRect(Rect.fromLTWH((x / u).floor() * u, (y / u).floor() * u, u * s, u * s), Paint()..color = c);

    // Futbol stadındaki gibi: arkada seyirci dolu tribün ve EMU reklam panoları.
    final standTop = horizon - u * 22;
    canvas.drawRect(Rect.fromLTWH(0, standTop, w, horizon - standTop), Paint()..color = const Color(0xFF1A1C22));
    const fans = [
      Color(0xFFD7262E),
      Color(0xFFF4F4F6),
      Color(0xFF1F4FD1),
      Color(0xFFE6B53A),
      Color(0xFF2EA84E),
      Color(0xFFFF8A1C),
    ];
    const skins = [Color(0xFFF1C9A5), Color(0xFFC68C5A), Color(0xFF8A5A3A)];
    final fr = Random(21);
    for (var row = 0; row < 4; row++) {
      final y = standTop + u * 2 + row * u * 4;
      canvas.drawRect(Rect.fromLTWH(0, y + u * 3, w, u), Paint()..color = const Color(0xFF2A2C33));
      for (var x = (row.isOdd ? u * 2 : 0.0); x < w; x += u * 4) {
        if (fr.nextDouble() < 0.12) continue;
        final i = (x / u).floor() + row * 31;
        final jump = sin(time * 5 + i * 0.7) > 0.85 ? -u : 0.0;
        px(x, y + u + jump, fans[fr.nextInt(fans.length)], 2);
        px(x + u * 0.5, y + jump, skins[fr.nextInt(skins.length)]);
        if (jump < 0) px(x - u * 0.5, y - u * 0.5, skins[0]);
      }
    }
    final boardH = u * 5;
    final bw = w / 3;
    final shift = (time * 30) % bw;
    for (var k = -1; k < 4; k++) {
      final ad = matchAds[((k + (time * 30 / bw).floor()) % matchAds.length + matchAds.length) % matchAds.length];
      final r = Rect.fromLTWH(k * bw - shift, horizon - boardH, bw - u, boardH);
      canvas.drawRect(r, Paint()..color = ad.bg);
      final tp = TextPainter(
        text: TextSpan(
          text: ad.text,
          style: TextStyle(
            fontFamily: AppFonts.family,
            fontSize: boardH * 0.6,
            fontWeight: FontWeight.w900,
            color: ad.fg,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, r.center - Offset(tp.width / 2, tp.height / 2));
    }

    switch (t.deco) {
      case ArenaDeco.savanna:
        // Güneş
        final sun = Offset(w * 0.78, h * 0.18);
        for (var y = -6; y <= 6; y++) {
          for (var x = -6; x <= 6; x++) {
            if (x * x + y * y <= 36) px(sun.dx + x * u, sun.dy + y * u, const Color(0xFFFFF1B8));
          }
        }
        // Uzak akasya ağaçları
        for (final ax in [0.12, 0.42, 0.88]) {
          final bx = w * ax, by = horizon;
          for (var i = 0; i < 9; i++) {
            px(bx, by - i * u, const Color(0xFF5A3A1E));
          }
          for (var x = -6; x <= 6; x++) {
            for (var y = 0; y < 2; y++) {
              px(bx + x * u, by - 9 * u - y * u, const Color(0xFF3E5A1E));
            }
          }
          for (var x = -4; x <= 4; x++) {
            px(bx + x * u, by - 11 * u, const Color(0xFF4E6E26));
          }
        }
      case ArenaDeco.ocean:
        // Işık hüzmeleri ve yükselen kabarcıklar
        for (var i = 0; i < 5; i++) {
          final x = w * (0.1 + i * 0.2) + sin(time * 0.5 + i) * 10;
          canvas.drawPath(
            Path()
              ..moveTo(x, 0)
              ..lineTo(x + 30, 0)
              ..lineTo(x + 80, horizon)
              ..lineTo(x + 20, horizon)
              ..close(),
            Paint()..color = const Color(0x143FA9F5),
          );
        }
        for (var i = 0; i < 18; i++) {
          final y = (h - ((time * (20 + i * 3) + i * 97) % h));
          final x = (i * 53.0) % w + sin(time * 2 + i) * 6;
          px(x, y, const Color(0x88BFE6FF));
        }
        for (var i = 0; i < 7; i++) {
          final bx = w * (0.05 + i * 0.15);
          for (var k = 0; k < 8; k++) {
            px(bx + sin(time * 1.5 + k * 0.6 + i) * u, horizon + h * 0.05 - k * u * 1.2, const Color(0xFF1E7A4A));
          }
        }
      case ArenaDeco.sky:
        for (var i = 0; i < 6; i++) {
          final cx = ((i * 0.37 + time * 0.012 * (1 + i % 3)) % 1.2 - 0.1) * w;
          final cy = h * (0.08 + (i % 3) * 0.14);
          for (var x = -5; x <= 5; x++) {
            for (var y = -1; y <= 1; y++) {
              if ((x.abs() + y.abs() * 3) <= 6) px(cx + x * u * 1.5, cy + y * u * 1.5, Colors.white, 1.5);
            }
          }
        }
      case ArenaDeco.realm:
        final rng = Random(7);
        for (var i = 0; i < 40; i++) {
          final x = rng.nextDouble() * w, y = rng.nextDouble() * horizon;
          final tw = (sin(time * 2 + i) + 1) / 2;
          px(x, y, Color.fromRGBO(255, 240, 200, 0.3 + tw * 0.7));
        }
        // Ay
        final moon = Offset(w * 0.2, h * 0.14);
        for (var y = -5; y <= 5; y++) {
          for (var x = -5; x <= 5; x++) {
            if (x * x + y * y <= 25 && (x - 2) * (x - 2) + y * y > 16)
              px(moon.dx + x * u, moon.dy + y * u, const Color(0xFFFFF1B8));
          }
        }
      case ArenaDeco.city:
        // Gökdelen siluetleri ve yanan pencereler
        final rng = Random(3);
        var x = 0.0;
        while (x < w) {
          final bw = (6 + rng.nextInt(8)) * u, bh = (14 + rng.nextInt(26)) * u;
          canvas.drawRect(Rect.fromLTWH(x, horizon - bh, bw, bh), Paint()..color = const Color(0xFF151A3A));
          for (var yy = horizon - bh + u * 2; yy < horizon - u * 2; yy += u * 3) {
            for (var xx = x + u; xx < x + bw - u; xx += u * 2) {
              if (rng.nextDouble() < 0.4) px(xx, yy, const Color(0xFFFFE15A).withValues(alpha: 0.8));
            }
          }
          x += bw + u;
        }
        for (var i = 0; i < 20; i++) {
          px(
            (i * 61.0) % w,
            (i * 29.0) % (horizon * 0.4),
            Colors.white.withValues(alpha: 0.5 + 0.5 * sin(time * 2 + i)),
          );
        }
      case ArenaDeco.power:
        for (var r = 0; r < 6; r++) {
          final rad = (r * 30 + time * 40) % 180 + 20;
          canvas.drawCircle(
            Offset(w / 2, horizon * 0.55),
            rad,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = u
              ..color = t.accent.withValues(alpha: (1 - rad / 200) * 0.5),
          );
        }
        for (var i = 0; i < 30; i++) {
          final a = i * 0.7 + time * 0.8;
          final rr = 40 + (i * 13) % 140;
          px(w / 2 + cos(a) * rr, horizon * 0.55 + sin(a) * rr * 0.6, const Color(0xFFFFE9A8));
        }
      case ArenaDeco.stage:
        // Spot ışıkları ve perde
        for (final sx in [0.2, 0.5, 0.8]) {
          final sway = sin(time * 0.8 + sx * 5) * w * 0.05;
          canvas.drawPath(
            Path()
              ..moveTo(w * sx - 6, 0)
              ..lineTo(w * sx + 6, 0)
              ..lineTo(w * sx + sway + 70, horizon)
              ..lineTo(w * sx + sway - 70, horizon)
              ..close(),
            Paint()..color = t.accent.withValues(alpha: 0.13),
          );
        }
        for (var y = 0.0; y < horizon; y += u * 2) {
          px(0, y, const Color(0xFF8E1B2B), 3);
          px(w - u * 3, y, const Color(0xFF8E1B2B), 3);
        }
        canvas.drawRect(Rect.fromLTWH(0, 0, w, u * 4), Paint()..color = const Color(0xFF8E1B2B));
      case ArenaDeco.haunted:
        // Ay, mezar taşları, yerde sis
        final moon = Offset(w * 0.75, h * 0.14);
        for (var y = -6; y <= 6; y++) {
          for (var x = -6; x <= 6; x++) {
            if (x * x + y * y <= 36) px(moon.dx + x * u, moon.dy + y * u, const Color(0xFFE8F0D8));
          }
        }
        for (final gx in [0.1, 0.32, 0.7, 0.9]) {
          final bx = w * gx;
          for (var y = 0; y < 6; y++) {
            for (var x = 0; x < 4; x++) {
              if (!(y == 0 && (x == 0 || x == 3))) px(bx + x * u, horizon - (6 - y) * u, const Color(0xFF5A6066));
            }
          }
        }
        for (var i = 0; i < 12; i++) {
          final fx = ((i * 0.13 + time * 0.03) % 1.2 - 0.1) * w;
          canvas.drawOval(
            Rect.fromCenter(center: Offset(fx, horizon - u), width: 90, height: 18),
            Paint()..color = const Color(0x22B8FFB8),
          );
        }
      case ArenaDeco.camp:
        final rng = Random(5);
        for (var i = 0; i < 30; i++) {
          px(rng.nextDouble() * w, rng.nextDouble() * horizon * 0.5, const Color(0xCCFFF1B8));
        }
        // Çam ağaçları
        for (final tx in [0.06, 0.2, 0.8, 0.94]) {
          final bx = w * tx;
          for (var y = 0; y < 12; y++) {
            final half = (y ~/ 2) + 1;
            for (var x = -half; x <= half; x++) {
              px(bx + x * u, horizon - 14 * u + y * u, const Color(0xFF14361E));
            }
          }
          for (var y = 0; y < 3; y++) {
            px(bx, horizon - 2 * u + y * u, const Color(0xFF4A2E18));
          }
        }
        // Kamp ateşi
        final fx = w * 0.5;
        for (var i = 0; i < 6; i++) {
          final fl = sin(time * 10 + i) * u;
          px(
            fx + (i - 3) * u,
            horizon - u * (2 + (i % 3)) + fl,
            i.isEven ? const Color(0xFFF08A24) : const Color(0xFFFFE15A),
          );
        }
      case ArenaDeco.space:
        final rng = Random(9);
        for (var i = 0; i < 60; i++) {
          final tw = (sin(time * 3 + i) + 1) / 2;
          px(rng.nextDouble() * w, rng.nextDouble() * horizon, Color.fromRGBO(255, 255, 255, 0.3 + tw * 0.7));
        }
        // Halkalı gezegen
        final pc = Offset(w * 0.78, h * 0.2);
        for (var y = -7; y <= 7; y++) {
          for (var x = -7; x <= 7; x++) {
            if (x * x + y * y <= 49)
              px(pc.dx + x * u, pc.dy + y * u, y < 0 ? const Color(0xFFF08A24) : const Color(0xFFB85A1A));
          }
        }
        for (var x = -12; x <= 12; x++) {
          px(pc.dx + x * u, pc.dy + (x * 0.15).round() * u, const Color(0xFFFFE9A8));
        }
      case ArenaDeco.kingdom:
        // Kale burçları
        final cx = w * 0.5;
        for (var y = 0; y < 18; y++) {
          for (var x = -14; x <= 14; x++) {
            final tower = x.abs() >= 10;
            final top = tower ? 0 : 6;
            if (y < top) continue;
            if ((y == top) && x.isOdd) continue;
            px(cx + x * u, horizon - 18 * u + y * u, tower ? const Color(0xFF8C8478) : const Color(0xFFA49C8E));
          }
        }
        for (var y = 0; y < 5; y++) {
          for (var x = -2; x <= 2; x++) {
            px(cx + x * u, horizon - 5 * u + y * u, const Color(0xFF3A2A1A));
          }
        }
        // Bayraklar
        for (final s in [-12, 12]) {
          for (var y = 0; y < 4; y++) {
            px(cx + s * u, horizon - 22 * u + y * u, const Color(0xFF4A3A2A));
          }
          final wave = sin(time * 4 + s) > 0 ? u : 0.0;
          canvas.drawRect(
            Rect.fromLTWH(cx + s * u + u, horizon - 22 * u + wave * 0.3, u * 3, u * 2),
            Paint()..color = const Color(0xFFD7262E),
          );
        }
      case ArenaDeco.garage:
        // Tribün ışıkları ve damalı bayrak
        for (var i = 0; i < 10; i++) {
          final on = ((time * 3).floor() + i).isEven;
          px(w * (0.05 + i * 0.1), horizon * 0.3, on ? const Color(0xFFFFE15A) : const Color(0xFF5A5040), 2);
        }
        for (var y = 0; y < 4; y++) {
          for (var x = 0; x < 6; x++) {
            px(w * 0.42 + x * u * 2, horizon * 0.5 + y * u * 2, (x + y).isEven ? Colors.white : Colors.black, 2);
          }
        }
      case ArenaDeco.room:
        // Pencere ve raf
        final win = Rect.fromLTWH(w * 0.62, horizon * 0.25, w * 0.26, horizon * 0.35);
        canvas.drawRect(win.inflate(u), Paint()..color = const Color(0xFF2A1F14));
        canvas.drawRect(win, Paint()..color = const Color(0xFF9ED8FF));
        canvas.drawRect(
          Rect.fromLTWH(win.center.dx - u / 2, win.top, u, win.height),
          Paint()..color = const Color(0xFF2A1F14),
        );
        canvas.drawRect(
          Rect.fromLTWH(win.left, win.center.dy - u / 2, win.width, u),
          Paint()..color = const Color(0xFF2A1F14),
        );
        canvas.drawRect(
          Rect.fromLTWH(w * 0.08, horizon * 0.45, w * 0.32, u * 2),
          Paint()..color = const Color(0xFF5A3A20),
        );
        for (var i = 0; i < 5; i++) {
          canvas.drawRect(
            Rect.fromLTWH(w * 0.1 + i * u * 4, horizon * 0.45 - u * (4 + i % 3), u * 3, u * (4 + i % 3)),
            Paint()..color = [const Color(0xFFD7262E), const Color(0xFF1F4FD1), const Color(0xFFE6B53A)][i % 3],
          );
        }
      case ArenaDeco.map:
        // Kıta lekeleri ve uçak
        final rng = Random(11);
        for (var k = 0; k < 6; k++) {
          final cx = rng.nextDouble() * w, cy = rng.nextDouble() * horizon * 0.8;
          for (var i = 0; i < 40; i++) {
            px(cx + (rng.nextDouble() - 0.5) * 80, cy + (rng.nextDouble() - 0.5) * 40, const Color(0xFF6BBF59));
          }
        }
        final plane = Offset((time * 40) % (w + 60) - 30, horizon * 0.2);
        for (var x = 0; x < 6; x++) {
          px(plane.dx + x * u, plane.dy, Colors.white);
        }
        px(plane.dx + 2 * u, plane.dy - u, Colors.white);
        px(plane.dx + 2 * u, plane.dy + u, Colors.white);
      case ArenaDeco.stadium:
        // Tribünde kalabalık ve ışıklar
        final rng = Random(13);
        for (var y = horizon * 0.4; y < horizon; y += u * 2) {
          for (var x = 0.0; x < w; x += u * 2) {
            if (rng.nextDouble() < 0.7) {
              px(
                x,
                y + (sin(time * 6 + x) > 0.8 ? -u : 0),
                [
                  const Color(0xFFD7262E),
                  const Color(0xFFF4F4F6),
                  const Color(0xFF1F4FD1),
                  const Color(0xFFE6B53A),
                ][rng.nextInt(4)].withValues(alpha: 0.7),
              );
            }
          }
        }
        for (final lx in [0.1, 0.9]) {
          px(w * lx, horizon * 0.15, const Color(0xFFFFF1B8), 3);
        }
      case ArenaDeco.generic:
        for (var i = 0; i < 24; i++) {
          final x = (i * 41.0) % w, y = (i * 67.0) % horizon;
          px(x, y, t.accent.withValues(alpha: 0.18 + 0.12 * sin(time + i)));
        }
    }
    // Zemin: piksel karolar
    final ground = Rect.fromLTWH(0, horizon, w, h - horizon);
    canvas.drawRect(ground, Paint()..color = t.ground);
    for (var y = horizon; y < h; y += u * 4) {
      for (var x = ((y / u / 4).floor().isOdd ? u * 4 : 0.0); x < w; x += u * 8) {
        canvas.drawRect(Rect.fromLTWH(x, y, u * 4, u * 4), Paint()..color = t.groundDark.withValues(alpha: 0.35));
      }
    }
    canvas.drawRect(Rect.fromLTWH(0, horizon, w, u), Paint()..color = t.groundDark);
    // Çakıl, çatlak ve ot kümeleri: yakına geldikçe büyür
    final light = Color.lerp(t.ground, Colors.white, 0.28)!, dark = Color.lerp(t.groundDark, Colors.black, 0.35)!;
    for (var i = 0; i < 54; i++) {
      final f = i * 0.75488 % 1, x = (i * 0.61803 % 1) * w, y = horizon + u * 3 + f * (h - horizon - u * 4), z = f < 0.3 ? 1.0 : (f < 0.7 ? 1.5 : 2.0);
      void bit(double dx, double dy, double bw, double bh, Color c) => canvas.drawRect(Rect.fromLTWH(((x / u).floor() + dx * z) * u, ((y / u).floor() + dy * z) * u, bw * z * u, bh * z * u), Paint()..color = c);
      switch (i % 3) {
        case 0: // taş
          bit(0, 1, 3, 1, dark.withValues(alpha: 0.5));
          bit(0, 0, 2, 1, light.withValues(alpha: 0.8));
        case 1: // ot
          final c = t.accent.withValues(alpha: 0.55);
          bit(0, -1, 0.6, 2, c);
          bit(1, -2, 0.6, 3, c);
          bit(2, -1, 0.6, 2, c);
        default: // çatlak
          bit(0, 0, 3, 0.5, dark.withValues(alpha: 0.45));
          bit(2.5, 0.5, 2, 0.5, dark.withValues(alpha: 0.45));
      }
    }
    // Arena halkası ve kenardaki meşaleler
    final ring = Rect.fromCenter(center: Offset(w / 2, horizon + (h - horizon) * 0.3), width: w * 0.86, height: (h - horizon) * 0.34);
    canvas.drawOval(ring, Paint()..color = light.withValues(alpha: 0.35)..style = PaintingStyle.stroke..strokeWidth = u * 1.2);
    canvas.drawOval(ring.deflate(u * 2.4), Paint()..color = dark.withValues(alpha: 0.3)..style = PaintingStyle.stroke..strokeWidth = u * 0.6);
    for (final x in [w * 0.05, w * 0.95]) {
      final y = horizon + u * 5, k = sin(time * 11 + x) * u * 0.8;
      canvas.drawRect(Rect.fromCenter(center: Offset(x, y), width: u * 1.6, height: u * 11), Paint()..color = const Color(0xFF3A2A1C));
      canvas.drawRect(Rect.fromCenter(center: Offset(x, y - u * 6), width: u * 3.6, height: u * 1.6), Paint()..color = const Color(0xFF6B6F7A));
      canvas.drawCircle(Offset(x, y - u * 9), u * 7, Paint()..color = const Color(0x22FFB13A));
      canvas.drawRect(Rect.fromLTRB(x - u * 1.6, y - u * 10 - k, x + u * 1.6, y - u * 6.8), Paint()..color = const Color(0xFFFF7A1A));
      canvas.drawRect(Rect.fromLTRB(x - u * 0.8, y - u * 9 - k * 0.5, x + u * 0.8, y - u * 6.8), Paint()..color = const Color(0xFFFFE15A));
    }
    // Hafif kararma (yazılar okunsun)
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0x33000000));
  }

  @override
  bool shouldRepaint(_ArenaPainter o) => true;
}

/// Testler için: tüm roundları oynatır. [play] true ise oyuncu ibre altın
/// bölgedeyken vurur; false ise hiç vurmaz.
@visibleForTesting
(int, int) debugArenaRun(Category c, MatchTeam a, MatchTeam b, {required bool play, int seed = 1}) {
  final s = ArenaSim(c, a, b, seed: seed);
  var t = 0.0;
  while (!s.over && t < 400) {
    if (s.phase == ArenaPhase.pick) {
      s.choose(
        [
          for (var i = 0; i < s.teams[0].length; i++)
            if (!s.used[0].contains(i)) i,
        ].first,
      );
    }
    final hit = play && (s.needlePos - 0.5).abs() < 0.08;
    s.step(1 / 60, attack: hit, special: play, dir: play && s.gap > ArenaSim.reach * 0.8 ? 1 : 0);
    t += 1 / 60;
  }
  return s.score;
}
