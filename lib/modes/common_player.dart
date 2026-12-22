import 'dart:convert';
import 'dart:math';
import 'dart:ui' show Color;

import 'package:flutter/services.dart' show rootBundle;

/// Ortak Oyuncu modunun verisi ve kuralları (ekrandan bağımsız).
///
/// Veri `tool/build_common_players.py` ile üretilir: her sporcu, listedeki
/// takımlardan hangilerinde oynadığıyla birlikte tutulur. Teniste "takım"
/// yerine kazanılan büyük turnuvalar vardır.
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
