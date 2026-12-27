import 'dart:convert';
import 'dart:math';
import 'dart:ui' show Color;

import 'package:flutter/services.dart' show rootBundle;

/// Ortak Oyuncu modunun verisi ve kuralları (ekrandan bağımsız).
///
/// Veri `tool/build_common_players.py` ile üretilir: her sporcu, listedeki
/// takımlardan hangilerinde oynadığıyla birlikte tutulur. Takımı olmayan
/// sporlarda yerini turnuva, sıklet ya da branş alır ([CommonSportInfo]).
class CommonTeam {
  const CommonTeam(this.index, this.name, this.short, this.a, this.b, this.pattern);
  final int index;
  final String name, short;
  final Color a, b;

  /// Arma deseni: 0 düz, 1 yarım, 2 çubuklu, 3 kuşak.
  final int pattern;
}

class CommonPlayer {
  CommonPlayer(this.name, this.teams, this.fame);
  final String name;
  final Set<int> teams;

  /// Bilinirlik (kaç dilde Vikipedi maddesi var); şıklar ünlülerden seçilir.
  final int fame;
  late final String key = foldName(name);
}

const _fold = {
  'ç': 'c', 'ğ': 'g', 'ı': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u', 'â': 'a', 'î': 'i', 'û': 'u',
  'á': 'a', 'à': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ă': 'a', 'ą': 'a', 'ā': 'a',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'ě': 'e', 'ę': 'e', 'ė': 'e', 'ē': 'e',
  'í': 'i', 'ì': 'i', 'ï': 'i', 'ī': 'i', 'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ø': 'o', 'ő': 'o', 'ō': 'o',
  'ú': 'u', 'ù': 'u', 'ů': 'u', 'ű': 'u', 'ū': 'u', 'ý': 'y', 'ñ': 'n', 'ń': 'n', 'ň': 'n', 'ņ': 'n',
  'ć': 'c', 'č': 'c', 'ś': 's', 'š': 's', 'ș': 's', 'ź': 'z', 'ż': 'z', 'ž': 'z', 'ł': 'l', 'ļ': 'l', 'ľ': 'l',
  'ř': 'r', 'ť': 't', 'ț': 't', 'ţ': 't', 'đ': 'd', 'ď': 'd', 'ð': 'd', 'þ': 'th', 'ß': 'ss', 'æ': 'ae', 'œ': 'oe',
  'ģ': 'g', 'ķ': 'k',
};

/// Yazılan ismi karşılaştırılabilir hâle getirir: küçük harf, aksansız,
/// noktalama yerine boşluk.
String foldName(String s) {
  final b = StringBuffer();
  for (final r in s.replaceAll('İ', 'i').toLowerCase().runes) {
    final ch = String.fromCharCode(r);
    if (r == 0x307 || ch == "'" || ch == '’') continue;
    final f = _fold[ch] ?? ch;
    b.write(RegExp(r'^[a-z0-9]+$').hasMatch(f) ? f : ' ');
  }
  return b.toString().trim().replaceAll(RegExp(r'\s+'), ' ');
}

/// İki metin en çok [limit] harf farkla aynı mı (yazım hatası payı)?
bool nearlySame(String a, String b, int limit) {
  if (a == b) return true;
  if ((a.length - b.length).abs() > limit) return false;
  var prev = List.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List.filled(b.length + 1, i);
    for (var j = 1; j <= b.length; j++) {
      cur[j] = min(min(cur[j - 1], prev[j]) + 1, prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1));
    }
    prev = cur;
  }
  return prev[b.length] <= limit;
}

const _suffixes = {'junior', 'jr', 'sr', 'ii', 'iii'};

/// Tam ad ya da soyadı kabul edilir; uzun yazımlarda ufak hata bağışlanır.
bool nameMatches(String typed, CommonPlayer p) {
  final t = foldName(typed);
  if (t.length < 3) return false;
  var words = p.key.split(' ');
  final limit = t.length >= 9 ? 2 : (t.length >= 5 ? 1 : 0);
  if (nearlySame(t, p.key, limit)) return true;
  while (words.length > 1 && _suffixes.contains(words.last)) {
    words = words.sublist(0, words.length - 1);
  }
  for (var i = 0; i < words.length; i++) {
    if (nearlySame(t, words.sublist(i).join(' '), limit)) return true;
  }
  return false;
}

/// Bir sporun ekranda görünen yüzü. Metinler Türkçedir, gösterirken `L()`den geçer.
class CommonSportInfo {
  const CommonSportInfo(this.id, this.icon, this.name, this.count, this.pick, this.question, this.colors, [this.note]);
  final String id, icon, name;

  /// '{0} takım' gibi sayı metni ve '{0}: TAKIMINI SEÇ' gibi seçim çağrısı.
  final String count, pick, question;
  final (Color, Color) colors;

  /// Takım yerine başka bir şey seçiliyorsa kısa açıklama.
  final String? note;

  static CommonSportInfo of(String id) => commonSports.firstWhere((s) => s.id == id, orElse: () => commonSports.first);
}

const _team = '{0} takım', _pickTeam = '{0}: TAKIMINI SEÇ';
const _cup = '{0} turnuva', _pickCup = '{0}: TURNUVANI SEÇ';

const commonSports = [
  CommonSportInfo('football', 'ball', 'Futbol', _team, _pickTeam, 'İki takımda da oynayan futbolcu kim?', (Color(0xFF2E8B4A), Color(0xFF0D2E18))),
  CommonSportInfo('basketball', 'basket', 'Basketbol', _team, _pickTeam, 'İki takımda da oynayan basketbolcu kim?', (Color(0xFFD9742B), Color(0xFF45200A))),
  CommonSportInfo('volleyball', 'volley', 'Voleybol', _team, _pickTeam, 'İki takımda da oynayan voleybolcu kim?', (Color(0xFF3B7DD8), Color(0xFF0D2447)), 'Kadın ve erkek voleybolu bir arada.'),
  CommonSportInfo('tennis', 'tennis', 'Tenis', _cup, _pickCup, 'İkisini de teklerde kazanan tenisçi kim?', (Color(0xFF7F9E2B), Color(0xFF27330A)), 'Teniste takım yerine turnuva seçilir: ikisini de kazanan kim?'),
  CommonSportInfo('f1', 'c_helmet', 'Formula 1', _team, _pickTeam, 'İki takımda da yarışan pilot kim?', (Color(0xFFC62828), Color(0xFF3A0A0A))),
  CommonSportInfo('motogp', 'c_speed', 'MotoGP', '{0} marka', '{0}: MARKANI SEÇ', 'İki markayla da yarışan motosikletçi kim?', (Color(0xFF7A3FB8), Color(0xFF230F3B)), 'Takım yerine motosiklet markası seçilir.'),
  CommonSportInfo('boxing', 'c_bglove', 'Boks', '{0} sıklet', '{0}: SIKLETİNİ SEÇ', 'İki sıklette de dünya şampiyonu olan boksör kim?', (Color(0xFFB23A48), Color(0xFF330C14)), 'Takım yerine sıklet seçilir: ikisinde de dünya şampiyonu olan kim?'),
  CommonSportInfo('handball', 'c_hand', 'Hentbol', _team, _pickTeam, 'İki takımda da oynayan hentbolcu kim?', (Color(0xFF2A8F8A), Color(0xFF082E2C)), 'Kadın ve erkek hentbolu bir arada.'),
  CommonSportInfo('athletics', 'c_shoe', 'Koşu ve atlama', '{0} branş', '{0}: BRANŞINI SEÇ', 'İki branşta da olimpiyat altını olan atlet kim?', (Color(0xFFC9862B), Color(0xFF3D2608)), 'Takım yerine branş seçilir: ikisinde de olimpiyat altını olan kim?'),
  CommonSportInfo('swimming', 'c_goggles', 'Yüzme', '{0} stil', '{0}: STİLİNİ SEÇ', 'İki stilde de olimpiyat altını olan yüzücü kim?', (Color(0xFF2196B8), Color(0xFF07303D)), 'Takım yerine stil seçilir: ikisinde de olimpiyat altını olan kim?'),
  CommonSportInfo('cycling', 'c_bike', 'Bisiklet', '{0} yarış', '{0}: YARIŞINI SEÇ', 'İki yarışı da kazanan bisikletçi kim?', (Color(0xFFB9A02A), Color(0xFF383008)), 'Takım yerine yarış seçilir: ikisini de kazanan kim?'),
  CommonSportInfo('nfl', 'trophy', 'NFL', _team, _pickTeam, 'İki takımda da oynayan Amerikan futbolcusu kim?', (Color(0xFF35539B), Color(0xFF0D1836))),
  CommonSportInfo('hockey', 'c_puck', 'Buz hokeyi', _team, _pickTeam, 'İki takımda da oynayan hokeyci kim?', (Color(0xFF5B7C99), Color(0xFF15222E))),
  CommonSportInfo('baseball', 'glove', 'Beyzbol', _team, _pickTeam, 'İki takımda da oynayan beyzbolcu kim?', (Color(0xFF9C5A33), Color(0xFF301809))),
  CommonSportInfo('golf', 'flag', 'Golf', _cup, _pickCup, 'İkisini de kazanan golfçü kim?', (Color(0xFF3F8F5B), Color(0xFF0E2F1B)), 'Takım yerine turnuva seçilir: ikisini de kazanan kim?'),
];

class CommonSport {
  CommonSport(this.id, this.teams, this.players, this.floor);
  final String id;
  final List<CommonTeam> teams;

  /// En bilinenden en az bilinene.
  final List<CommonPlayer> players;

  /// Bir eşleşmenin sorulabilmesi için en az bir cevabın bilinirliği.
  final int floor;

  final Map<int, List<CommonPlayer>> _cache = {};

  int pairKey(int a, int b) => min(a, b) * 1000 + max(a, b);

  List<CommonPlayer> common(int a, int b) => a == b
      ? const []
      : _cache[pairKey(a, b)] ??= [
          for (final p in players)
            if (p.teams.contains(a) && p.teams.contains(b)) p,
        ];

  bool askable(int a, int b) {
    final c = common(a, b);
    return c.isNotEmpty && c.first.fame >= floor;
  }

  /// [first] seçilmişken (yoksa ilk seçimde) alınabilecek takımlar.
  /// Daha önce sorulan eşleşmeler, başka seçenek kaldıkça gelmez.
  List<CommonTeam> choices(int? first, Set<int> used) {
    List<CommonTeam> partners(int a, bool fresh) => [
      for (final t in teams)
        if (askable(a, t.index) && (!fresh || !used.contains(pairKey(a, t.index)))) t,
    ];
    if (first != null) {
      final f = partners(first, true);
      return f.isNotEmpty ? f : partners(first, false);
    }
    final f = [for (final t in teams) if (partners(t.index, true).isNotEmpty) t];
    return f.isNotEmpty ? f : [for (final t in teams) if (partners(t.index, false).isNotEmpty) t];
  }

  /// Dört şık: bir doğru, üç yanlış. Yanlışlar iki takımdan yalnız birinde
  /// oynamış ünlülerdir; yetmezse diğer ünlülerden tamamlanır.
  List<CommonPlayer> options(int a, int b, Random rng) {
    final right = common(a, b).where((p) => p.fame >= floor).take(6).toList();
    final answer = right[rng.nextInt(right.length)];
    bool both(CommonPlayer p) => p.teams.contains(a) && p.teams.contains(b);
    List<CommonPlayer> pick(int t) =>
        (players.where((p) => p.teams.contains(t) && !both(p)).take(14).toList()..shuffle(rng));
    final out = <CommonPlayer>[answer];
    final wrong = <CommonPlayer>[];
    final x = pick(a), y = pick(b);
    for (var i = 0; i < 3; i++) {
      if (i < x.length) wrong.add(x[i]);
      if (i < y.length) wrong.add(y[i]);
    }
    wrong.addAll(players.where((p) => !both(p)).take(40).toList()..shuffle(rng));
    for (final p in wrong) {
      if (out.length == 4) break;
      if (!out.any((o) => o.key == p.key)) out.add(p);
    }
    return out..shuffle(rng);
  }

  CommonPlayer? judge(String typed, int a, int b) {
    for (final p in common(a, b)) {
      if (nameMatches(typed, p)) return p;
    }
    return null;
  }

  /// Yazarken çıkan öneriler: bütün sporculardan, doğru cevaba bakılmaz.
  List<CommonPlayer> suggest(String typed) {
    final t = foldName(typed);
    if (t.length < 3) return const [];
    return players.where((p) => p.key.startsWith(t) || p.key.contains(' $t')).take(3).toList();
  }
}

class CommonData {
  CommonData(this.sports);
  final Map<String, CommonSport> sports;

  static const asset = 'assets/data/common_players.json';
  static Future<CommonData>? _loading;
  static Future<CommonData> load() => _loading ??= rootBundle.loadString(asset).then(parse);

  static CommonData parse(String raw) {
    Color hex(String s) => Color(0xFF000000 | int.parse(s, radix: 16));
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return CommonData({
      for (final e in (j['sports'] as Map<String, dynamic>).entries)
        e.key: CommonSport(
          e.key,
          [
            for (final (i, t) in (e.value['teams'] as List).cast<List>().indexed)
              CommonTeam(i, t[0] as String, t[1] as String, hex(t[2] as String), hex(t[3] as String), t[4] as int),
          ],
          [
            for (final p in (e.value['players'] as List).cast<List>())
              CommonPlayer(p[0] as String, (p[1] as List).cast<int>().toSet(), p[2] as int),
          ]..sort((a, b) => b.fame.compareTo(a.fame)),
          e.value['floor'] as int,
        ),
    });
  }
}

enum CommonPhase { pickFirst, pickSecond, ready, buzz, answer, reveal, over }

/// Maçın akışı. Zaman [tick] ile ilerler; 0 = ben, 1 = rakip.
class CommonMatch {
  CommonMatch({required this.sport, required this.typed, required this.target, this.timed = false, Random? rng}) : rng = rng ?? Random() {
    left = pickSeconds;
    _deal();
  }

  static const readySeconds = 3.0, buzzSeconds = 25.0, choiceSeconds = 8.0, typeSeconds = 20.0;
  static const pickSeconds = 15.0, revealSeconds = 7.0;

  final CommonSport sport;

  /// Cevap yazılarak mı veriliyor (yoksa dört şık).
  final bool typed;
  final int target;

  /// Çevrimiçi: seçim ve sonuç ekranı da sürelidir, kimse rakibini bekletemez.
  final bool timed;
  final Random rng;

  /// Her aşama değişiminde artar; geciken eski hamleler böyle elenir.
  int step = 0;

  CommonPhase _phase = CommonPhase.pickFirst;
  CommonPhase get phase => _phase;
  set phase(CommonPhase p) {
    _phase = p;
    step++;
  }

  int round = 1;
  final List<int> score = [0, 0];
  final Set<int> used = {};

  /// İlk seçen taraf her tur değişir.
  int get firstPicker => _flipped ? round % 2 : (round - 1) % 2;
  int get picker => phase == CommonPhase.pickSecond ? 1 - firstPicker : firstPicker;

  int? teamA, teamB;
  List<CommonTeam> offer = const [];
  List<CommonTeam> get all => sport.choices(teamA, used);

  /// 'HEPSİ' listesi: ikinci seçene de ilk seçimdeki tam liste gösterilir;
  /// [all] gösterilseydi eksik takımlardan rakibin seçimi anlaşılırdı.
  List<CommonTeam> get listed => sport.choices(null, used);

  double left = 0;

  /// Cevap hakkı kimde; butona basıp yanılan taraf.
  int turn = 0;
  int? missed;
  List<CommonPlayer> options = const [];
  final Set<CommonPlayer> crossed = {};

  /// Turu kazanan (yoksa null) ve bulduğu isim.
  int? winner;
  CommonPlayer? found;

  void _deal() => offer = (all..shuffle(rng)).take(4).toList();
  void redeal() => _deal();

  void pick(CommonTeam t) {
    if (phase == CommonPhase.pickFirst) {
      teamA = t.index;
      phase = CommonPhase.pickSecond;
      left = pickSeconds;
      _deal();
    } else if (phase == CommonPhase.pickSecond && all.contains(t)) {
      teamB = t.index;
      used.add(sport.pairKey(teamA!, teamB!));
      if (!typed) options = sport.options(teamA!, teamB!, rng);
      phase = CommonPhase.ready;
      left = readySeconds;
    }
  }

  /// İlk basan cevap hakkını alır; sonraki basışlar sayılmaz.
  bool buzz(int side) {
    if (phase != CommonPhase.buzz) return false;
    _giveTurn(side);
    return true;
  }

  void _giveTurn(int side) {
    turn = side;
    phase = CommonPhase.answer;
    left = typed ? typeSeconds : choiceSeconds;
  }

  void choose(CommonPlayer p) {
    if (phase != CommonPhase.answer || crossed.contains(p)) return;
    if (p.teams.contains(teamA) && p.teams.contains(teamB)) {
      _win(p);
    } else {
      crossed.add(p);
      _miss();
    }
  }

  void type(String s) {
    if (phase != CommonPhase.answer) return;
    final p = sport.judge(s, teamA!, teamB!);
    p != null ? _win(p) : _miss();
  }

  void _win(CommonPlayer p) {
    winner = turn;
    found = p;
    score[turn]++;
    _reveal();
  }

  void _reveal() {
    phase = CommonPhase.reveal;
    left = revealSeconds;
  }

  /// Yanlış ya da süre bitti: hak bir kez rakibe geçer.
  void _miss() {
    if (missed != null) {
      _reveal();
      return;
    }
    missed = turn;
    _giveTurn(1 - turn);
  }

  void tick(double dt) {
    if (phase == CommonPhase.over) return;
    if (!timed && phase != CommonPhase.ready && phase != CommonPhase.buzz && phase != CommonPhase.answer) return;
    left = max(0, left - dt);
    if (left > 0) return;
    switch (phase) {
      case CommonPhase.ready:
        phase = CommonPhase.buzz;
        left = buzzSeconds;
      case CommonPhase.buzz:
        _reveal();
      case CommonPhase.pickFirst || CommonPhase.pickSecond:
        pick(offer[rng.nextInt(offer.length)]);
      case CommonPhase.reveal:
        next();
      default:
        _miss();
    }
  }

  void next() {
    if (phase != CommonPhase.reveal) return;
    if (score[0] >= target || score[1] >= target) {
      phase = CommonPhase.over;
      return;
    }
    round++;
    teamA = teamB = winner = missed = null;
    found = null;
    options = const [];
    crossed.clear();
    phase = CommonPhase.pickFirst;
    left = pickSeconds;
    _deal();
  }

  // ---- çevrimiçi: host durumu yollar, misafir kendi bakışına çevirir ----
  static List<Object> _pack(CommonPlayer p) => [p.name, [...p.teams], p.fame];
  static CommonPlayer _unpack(Object? o) {
    final l = o as List;
    return CommonPlayer(l[0] as String, (l[1] as List).cast<num>().map((n) => n.toInt()).toSet(), (l[2] as num).toInt());
  }

  Map<String, dynamic> toState() => {
    'st': step, 'ph': phase.index, 'rd': round, 'sc': [...score], 'us': [...used],
    'a': teamA, 'b': teamB, 'of': [for (final t in offer) t.index], 'lf': left,
    'tn': turn, 'ms': missed, 'wn': winner, 'fd': found == null ? null : _pack(found!),
    // Şıklar yalnız cevap anında gider; önceden görülemez.
    'op': [if (phase == CommonPhase.answer) for (final p in options) _pack(p)],
    'cr': [for (final (i, p) in options.indexed) if (crossed.contains(p)) i],
  };

  /// Misafir: hostun durumu (0 = host) ters çevrilip yazılır (0 = ben).
  void applyFlipped(Map<String, dynamic> s) {
    int? flip(Object? v) => v == null ? null : 1 - (v as num).toInt();
    int? n(Object? v) => (v as num?)?.toInt();
    final fresh = n(s['st'])! != step;
    _phase = CommonPhase.values[n(s['ph'])!];
    step = n(s['st'])!;
    round = n(s['rd'])!;
    final sc = (s['sc'] as List).cast<num>();
    score[0] = sc[1].toInt();
    score[1] = sc[0].toInt();
    used
      ..clear()
      ..addAll((s['us'] as List).cast<num>().map((v) => v.toInt()));
    teamA = n(s['a']);
    teamB = n(s['b']);
    offer = [for (final i in s['of'] as List) sport.teams[n(i)!]];
    left = (s['lf'] as num).toDouble();
    turn = flip(s['tn'])!;
    missed = flip(s['ms']);
    winner = flip(s['wn']);
    found = s['fd'] == null ? null : _unpack(s['fd']);
    if (fresh) options = [for (final p in s['op'] as List) _unpack(p)];
    crossed.clear();
    for (final i in s['cr'] as List) {
      if (n(i)! < options.length) crossed.add(options[n(i)!]);
    }
    _flipped = true;
  }

  bool _flipped = false;
}
