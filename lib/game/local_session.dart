import '../l10n/lang.dart';
import 'recipes.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../app/config.dart';
import '../core/catalog.dart';
import '../core/models.dart';
import '../online/backend.dart';
import 'bot.dart';
import 'engine.dart';
import 'evaluator.dart';
import 'lineup.dart';
import 'session.dart';

class LocalPlayer {
  const LocalPlayer({required this.name, this.bot, this.color});
  final String name;

  /// Kurulumda seçilen renk (EmuColors.players indeksi); null ise koltuk sırası.
  final int? color;

  /// null ise insan oyuncu.
  final BotLevel? bot;

  Map<String, dynamic> toJson() => {'name': name, 'bot': bot?.name, if (color != null) 'color': color};
  factory LocalPlayer.fromJson(Map<String, dynamic> j) =>
      LocalPlayer(
        name: j['name'] as String,
        bot: j['bot'] == null ? null : BotLevel.values.byName(j['bot'] as String),
        color: (j['color'] as num?)?.toInt(),
      );
}

/// Cihazda oynanan maç (botlara karşı veya aynı telefonda). İnternet
/// gerekmez; her işlemden sonra kaydedilir, arka plana alınınca kaybolmaz.
class LocalSession extends AuctionSession {
  LocalSession._({
    required this.catalog,
    required Category category,
    required this.players,
    required bool mystery,
    required GameState state,
    required this.seed,
    this.listMode = false,
  }) : _category = category,
       _mystery = mystery,
       _state = state {
    _bots = [
      for (var i = 0; i < players.length; i++) players[i].bot == null ? null : BotBrain(players[i].bot!, seed * 31 + i),
    ];
    _firstHumanTurn();
  }

  static const _saveKey = 'local_match_v1';
  static const _engine = AuctionEngine();

  final Catalog catalog;
  final Category _category;
  final List<LocalPlayer> players;
  final bool _mystery;
  final int seed;

  /// Liste modu: kadro dizilişi ve maç yok; sonuç doğrudan yapay zekâdan.
  @override
  final bool listMode;
  GameState _state;
  late final List<BotBrain?> _bots;
  Timer? _botTimer;
  int? _confirmedSeat;
  SoldEvent? _lastSold;
  int _soldSerial = 0;
  String? _error;
  bool _busy = false;
  Timer? _holdTimer;
  final Map<int, List<int>> _lineups = {};
  final Map<int, String> _formations = {};

  /// Maç bitince kadro hakeme gitmeden önce son kez düzenlenir; bu bayrak
  /// "Kadro hazır" denince kalkar.
  bool _lineupLocked = false;

  JudgeState _judgeState = JudgeState.idle;
  Verdict? _verdict;
  String? _judgeMessage;

  factory LocalSession.start({
    required Catalog catalog,
    required Category category,
    required List<LocalPlayer> players,
    required bool mystery,
    bool list = false,
  }) {
    final seed = DateTime.now().microsecondsSinceEpoch & 0x7fffffff;
    final rng = Random(seed);
    final need = lotsFor(players.length);
    final order = preferredOrder(category, rng);
    final football = recipeLots(category, order, players.length, rng) ?? footballLots(category, order, players.length, rng);
    final state = _engine.start(
      playerCount: players.length,
      pool: order,
      seed: seed,
      lots: football ?? order.take(need).toList(),
      reserveOrder: order,
    );
    markSeen(category.id, state.lots);
    markLastGame(category.id, state.lots);
    final s = LocalSession._(
      catalog: catalog,
      category: category,
      players: players,
      mystery: mystery,
      state: state,
      seed: seed,
      listMode: list,
    );
    s._save();
    s._scheduleBot();
    return s;
  }

  // ---- futbol: mevkiye göre seçim ----

  /// Futbol kategorilerinde açık artırmaya çıkacak oyuncular: her oyuncu başına
  /// 1 kaleci, 1 defans, 2 orta saha/kanat, 1 forvet (1-2-1 elmas dizilişi).
  /// Önce [pool]dan (daha önce çıkmamışlar), yetmezse tüm kategoriden seçilir;
  /// bir mevkide hiç kalmazsa yer rastgele dolar. Futbol değilse null.
  /// Sunucudaki emu_aa._pick_lots ile aynı kural.
  static List<String>? footballLots(Category category, List<String> pool, int players, Random rng) {
    const groups = [
      ({'GK'}, 1),
      ({'CB', 'FB'}, 1),
      ({'DM', 'CM', 'AM', 'W'}, 2),
      ({'FW'}, 1),
    ];
    final need = lotsFor(players);
    final roles = {for (final it in category.items) it.id: it.role};
    final football = roles.values.where((r) => r != null && groups.any((g) => g.$1.contains(r))).length;
    if (football < need) return null;
    final rank = {for (var i = 0; i < pool.length; i++) pool[i]: i};
    int r(String id) => rank[id] ?? pool.length;
    final out = <String>[];
    for (final (set, per) in groups) {
      final cands = category.items.where((it) => set.contains(it.role) && !out.contains(it.id)).map((it) => it.id).toList()..shuffle(rng);
      // Hiç çıkmamışlar öne, pas geçilenler en sona.
      cands.sort((a, b) => r(a).compareTo(r(b)));
      out.addAll(cands.take(per * players));
    }
    final rest = category.items.map((it) => it.id).where((id) => !out.contains(id)).toList()..shuffle(rng);
    rest.sort((a, b) => r(a).compareTo(r(b)));
    out.addAll(rest.take(need - out.length));
    return out..shuffle(rng);
  }

  // ---- çeşitlilik: çıkan seçenekler havuz bitene kadar tekrar gelmez ----

  static String _seenKey(String categoryId) => 'seen_$categoryId';

  static String _passedKey(String categoryId) => 'passed_$categoryId';

  static String _lastKey(String categoryId) => 'last_$categoryId';

  /// Açık artırmaya çıkma sırası: kategorinin tüm havuzundan her oyunda
  /// rastgele seçilir. Bir önceki oyunda çıkanlar sona atılır (başka seçenek
  /// kaldıkça tekrar gelmez). Sıra "en eski önce" gibi sabit bir döngü izlemez; böylece
  /// aynı 10'lu gruplar dönüşümlü gelmez.
  static List<String> preferredOrder(Category category, Random rng) {
    final prefs = AppSettings.instance.prefs;
    final all = category.items.map((i) => i.id).toList();
    final last = {...?prefs.getStringList(_lastKey(category.id))};
    final fresh = all.where((id) => !last.contains(id)).toList()..shuffle(rng);
    final recent = all.where(last.contains).toList()..shuffle(rng);
    return [...fresh, ...recent];
  }

  /// Bu oyunda açık artırmaya çıkanları "son oyun" olarak kaydeder.
  static void markLastGame(String categoryId, List<String> ids) =>
      AppSettings.instance.prefs.setStringList(_lastKey(categoryId), ids);

  /// Görülen seçenekleri en yeni sona gelecek şekilde kaydeder.
  static void markSeen(String categoryId, List<String> ids) {
    final prefs = AppSettings.instance.prefs;
    final fresh = ids.toSet();
    final seen = [...?prefs.getStringList(_seenKey(categoryId))]..removeWhere(fresh.contains);
    prefs.setStringList(_seenKey(categoryId), [...seen, ...ids]);
  }

  /// Kimsenin almadığı seçenekleri kaydeder; satılan bir seçenek listeden çıkar.
  static void markPassed(String categoryId, Iterable<String> passed, Iterable<String> sold) {
    final prefs = AppSettings.instance.prefs;
    final set = {...?prefs.getStringList(_passedKey(categoryId)), ...passed}..removeAll(sold);
    prefs.setStringList(_passedKey(categoryId), set.toList());
  }

  // ---- kayıt / devam ----

  static bool hasSaved() => AppSettings.instance.prefs.containsKey(_saveKey);

  static String? savedTitle(Catalog catalog) {
    final raw = AppSettings.instance.prefs.getString(_saveKey);
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return catalog.category(j['category'] as String)?.title;
    } catch (_) {
      return null;
    }
  }

  static LocalSession? restore(Catalog catalog) {
    final raw = AppSettings.instance.prefs.getString(_saveKey);
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final cat = catalog.category(j['category'] as String);
      if (cat == null) return null;
      final s = LocalSession._(
        catalog: catalog,
        category: cat,
        players: (j['players'] as List).map((e) => LocalPlayer.fromJson(e as Map<String, dynamic>)).toList(),
        mystery: j['mystery'] as bool,
        state: GameState.fromJson(j['state'] as Map<String, dynamic>),
        seed: j['seed'] as int,
        listMode: j['list'] == true,
      );
      final lu = j['lineups'] as Map<String, dynamic>?;
      lu?.forEach((k, v) => s._lineups[int.parse(k)] = (v as List).cast<int>());
      (j['formations'] as Map<String, dynamic>?)?.forEach((k, v) => s._formations[int.parse(k)] = v as String);
      s._lineupLocked = j['locked'] == true;
      if (j['verdict'] != null) {
        s._verdict = Verdict.fromJson(j['verdict'] as Map<String, dynamic>);
        s._judgeState = JudgeState.done;
      }
      s._scheduleBot();
      return s;
    } catch (_) {
      clearSaved();
      return null;
    }
  }

  static void clearSaved() => AppSettings.instance.prefs.remove(_saveKey);

  void _save() {
    AppSettings.instance.prefs.setString(
      _saveKey,
      jsonEncode({
        'category': _category.id,
        'players': players.map((p) => p.toJson()).toList(),
        'mystery': _mystery,
        'list': listMode,
        'state': _state.toJson(),
        'seed': seed,
        'verdict': _verdict?.toJson(),
        'lineups': {for (final e in _lineups.entries) '${e.key}': e.value},
        'formations': {for (final e in _formations.entries) '${e.key}': e.value},
        'locked': _lineupLocked,
      }),
    );
  }

  // ---- AuctionSession ----

  @override
  Category get category => _category;
  @override
  bool get mystery => _mystery;
  @override
  List<Seat> get seats => [
    for (var i = 0; i < players.length; i++)
      Seat(
        name: players[i].name,
        color: players[i].color ?? i,
        isBot: players[i].bot != null,
        isMe: players[i].bot == null && _humanCount == 1,
      ),
  ];

  int get _humanCount => players.where((p) => p.bot == null).length;

  @override
  int budget(int seat) => _state.players[seat].budget;
  @override
  List<Item> picks(int seat) => _state.players[seat].picks.map((id) => catalog.item(id)!).toList();
  @override
  List<int> pickPrices(int seat) => List.unmodifiable(_state.players[seat].prices);
  @override
  int get lotIndex => _state.lotIndex;
  @override
  int get totalLots => _state.lots.length;

  /// Bu oyunda açık artırmaya çıkacak seçenekler (sırasıyla).
  List<String> get lots => List.unmodifiable(_state.lots);
  @override
  int get price => _state.price;
  @override
  int get highBidder => _state.highBidder;
  @override
  int? get turn => _state.turn;
  @override
  Set<int> get passedSeats => _state.passed;
  @override
  bool get finished => _state.finished;

  @override
  Item? get currentItem {
    final id = _state.currentItemId;
    if (id == null || _mystery) return null;
    return catalog.item(id);
  }

  @override
  String? get currentHint {
    final id = _state.currentItemId;
    if (id == null || !_mystery) return null;
    return catalog.item(id)?.hint;
  }

  @override
  String? get secondHint {
    final id = _state.currentItemId;
    if (id == null || !_mystery || _humanCount != 1 || players.length < 2) return null;
    final name = catalog.item(id)?.name.trim() ?? '';
    if (name.isEmpty) return null;
    final words = name.split(RegExp(r'\s+')).length;
    final letters = RegExp(r'[\p{L}\p{N}]', unicode: true).allMatches(name).length;
    return Lf('Baş harfi: {0} · {1} kelime, {2} harf', {'0': String.fromCharCode(name.runes.first), '1': words, '2': letters});
  }

  bool _isHuman(int? seat) => seat != null && players[seat].bot == null;

  int? _firstHumanTurn() => _isHuman(_state.turn) ? _state.turn : null;

  @override
  bool get needsHandoff => _humanCount > 1 && _isHuman(_state.turn) && _confirmedSeat != _state.turn;

  @override
  void confirmHandoff() {
    _confirmedSeat = _state.turn;
    notifyListeners();
  }

  @override
  bool get canAct => !_busy && !finished && _isHuman(_state.turn) && !needsHandoff;

  @override
  String? get lastError => _error;
  @override
  SoldEvent? get lastSold => _lastSold;
  @override
  int get unsoldCount => _state.unsold.length;

  @override
  Future<void> bid(int amount) async =>
      _act(() => _engine.bid(_state, _state.turn!, amount, expectedVersion: _state.version));

  @override
  Future<void> pass() async => _act(() => _engine.pass(_state, _state.turn!, expectedVersion: _state.version));

  void _act(StepResult Function() f) {
    if (!canAct) return;
    _busy = true;
    try {
      _apply(f());
      _error = null;
    } on RuleError catch (e) {
      _error = e.message;
    } finally {
      _busy = false;
    }
    notifyListeners();
    _scheduleBot();
  }

  /// Açılmış seçenekleri görüldü, kimsenin almadıklarını pas geçildi say.
  void _markShown() {
    final st = _state;
    final shown = st.lots.take(min(st.lotIndex + 1, st.lots.length)).toList();
    markSeen(_category.id, shown);
    markPassed(_category.id, [for (final i in st.unsold) if (i < st.lots.length) st.lots[i]], [for (final s in st.sales) s.itemId]);
  }

  void _apply(StepResult r) {
    final before = _state.sales.length;
    _state = r.state;
    // Önce durum kaydedilir; animasyon kaydı beklemez.
    _save();
    if (_state.sales.length > before) {
      final sale = _state.sales[before];
      _lastSold = SoldEvent(
        item: catalog.item(sale.itemId)!,
        winner: sale.winner,
        price: sale.price,
        serial: ++_soldSerial,
      );
      if (_humanCount > 1) _confirmedSeat = null;
      _botReact(sale.winner, sale.price);
    }
    _markShown();
    if (_state.finished && !awaitingLineup) unawaited(requestJudge());
  }

  final List<({int id, int seat, String emoji})> _reactions = [];
  late final _reactRng = Random(seed + 77);

  @override
  List<({int id, int seat, String emoji})> get reactions => _reactions;

  /// Botlar satışlara ara sıra emojiyle tepki verir: alan bot sevinir, pahalıya
  /// giden üründe öteki şaşırır. Yalnız görüntü; oyunu etkilemez.
  void _botReact(int winner, int price) {
    if (_reactRng.nextDouble() > 0.5) return;
    String pick(List<String> l) => l[_reactRng.nextInt(l.length)];
    final others = [for (var i = 0; i < players.length; i++) if (i != winner && players[i].bot != null) i];
    final (int seat, String emoji)? r = players[winner].bot != null
        ? (winner, pick(price >= 8 ? const ['🔥', '🙈'] : const ['😎', '🔥']))
        : others.isEmpty
        ? null
        : (others[_reactRng.nextInt(others.length)], pick(price >= 8 ? const ['😱', '😂'] : const ['👏', '🙈']));
    if (r == null) return;
    _reactions.add((id: _soldSerial, seat: r.$1, emoji: r.$2));
    if (_reactions.length > 6) _reactions.removeAt(0);
  }

  @override
  void holdFor(Duration d) {
    _holdTimer?.cancel();
    _botTimer?.cancel();
    _holdTimer = Timer(d, () {
      _holdTimer = null;
      _scheduleBot();
    });
  }

  void _scheduleBot() {
    _botTimer?.cancel();
    final t = _state.turn;
    if (finished || t == null || players[t].bot == null) return;
    final brain = _bots[t]!;
    // Doğal düşünme süresi; satış animasyonu sırasında biraz daha bekler.
    final extra = _lastSold != null && _lastSold!.serial == _soldSerial ? 600 : 0;
    // Ekran animasyonu sürüyorsa bot onun bitmesini bekler.
    if (_holdTimer != null) return;
    _botTimer = Timer(brain.thinkTime() + Duration(milliseconds: extra), () {
      final itemId = _state.currentItemId;
      if (itemId == null || _state.turn != t) return;
      final item = catalog.item(itemId)!;
      // Bilgi ayrımı: gizemli modda bota yalnızca ipucu verilir.
      final view = TableView(
        category: _category,
        lot: _mystery ? PublicLot.mystery(item.hint) : PublicLot.visible(item),
        price: _state.price,
        me: t,
        budgets: _state.players.map((p) => p.budget).toList(),
        revealedPicks: [for (var i = 0; i < players.length; i++) picks(i)],
        lotsLeft: _state.lots.length - _state.lotIndex,
      );
      final a = brain.decide(view);
      try {
        _apply(switch (a) {
          BotBid(:final amount) => _engine.bid(_state, t, amount),
          BotPass() => _engine.pass(_state, t),
        });
      } on RuleError {
        _apply(_engine.pass(_state, t));
      }
      notifyListeners();
      _scheduleBot();
    });
  }

  // ---- kadro dizilişi ----

  @override
  List<int> lineup(int seat) => resolveLineup(_category, picks(seat), _lineups[seat], formation(seat));

  @override
  Formation formation(int seat) => Formation.byId(_formations[seat]);

  @override
  bool canSetFormation(int seat) => canArrange(seat);

  /// Diziliş değişince oyuncular yeni mevkilere en uygun şekilde yeniden yerleşir.
  @override
  Future<void> setFormation(int seat, Formation f) async {
    if (!canSetFormation(seat)) return;
    _formations[seat] = f.id;
    _lineups.remove(seat);
    _save();
    notifyListeners();
  }

  @override
  bool canArrange(int seat) => _isHuman(seat) && (!finished || awaitingLineup);

  @override
  bool get awaitingLineup => !directResult && finished && !_lineupLocked && _verdict == null && players.any((p) => p.bot == null);

  @override
  Future<void> confirmLineup() async {
    _lineupLocked = true;
    _save();
    notifyListeners();
    await requestJudge();
  }

  @override
  Future<void> setLineup(int seat, List<int> lineup) async {
    if (!canArrange(seat)) return;
    _lineups[seat] = lineup;
    _save();
    notifyListeners();
  }

  // ---- değerlendirme ----

  @override
  JudgeState get judgeState => _judgeState;
  @override
  Verdict? get verdict => _verdict;
  @override
  String? get judgeMessage => _judgeMessage;

  @override
  Future<void> requestJudge() async {
    if (!finished || _judgeState == JudgeState.loading) return;
    _lineupLocked = true;
    if (_verdict?.source == JudgeSource.ai) return;
    if (!AppConfig.aiJudge) {
      if (_verdict == null) useLocalEvaluation();
      return;
    }
    _judgeState = JudgeState.loading;
    _judgeMessage = null;
    notifyListeners();
    try {
      final v = directResult
          ? await Backend.instance.judgeTeams(_category.id, [for (final p in _state.players) p.picks], mode: 'list')
          : await Backend.instance.judgeTeams(
              _category.id,
              [for (final p in _state.players) p.picks],
              lineups: allLineups,
              formations: [for (final f in allFormations) f.id],
            );
      _verdict = v;
      _judgeState = JudgeState.done;
      _save();
    } catch (e) {
      // Sahte AI sonucu yok: kullanıcıya durum söylenir, yerel kural
      // değerlendirmesi ancak açıkça etiketlenerek sunulur.
      // Yapay zekâya ulaşılamazsa sonuç bekletilmez: cihazdaki kural
      // değerlendirmesi açıkça etiketlenerek gösterilir.
      _judgeMessage = e is BackendUnavailable
          ? L('Yapay zekâ hakemi bu sürümde etkin değil.')
          : L('Yapay zekâ hakemine ulaşılamadı; sonuç cihazda hesaplandı.');
      if (_verdict == null) {
        useLocalEvaluation();
        return;
      }
      _judgeState = JudgeState.done;
    }
    notifyListeners();
  }

  @override
  bool get canUseLocalEvaluation => finished && _verdict == null;

  @override
  void useLocalEvaluation() {
    _verdict = directResult
        ? const LocalEvaluator().evaluate(_category, [for (var i = 0; i < players.length; i++) picks(i)], plain: true)
        : const LocalEvaluator().evaluate(
            _category,
            [for (var i = 0; i < players.length; i++) picks(i)],
            lineups: allLineups,
            formations: allFormations,
          );
    _judgeState = JudgeState.done;
    _save();
    notifyListeners();
  }

  @override
  void dispose() {
    _botTimer?.cancel();
    _holdTimer?.cancel();
    super.dispose();
  }

  /// Test ve önizleme için rastgele isimler.
  static List<String> botNames(int n, int seed) {
    const pool = ['Bot Aslı', 'Bot Kerem', 'Bot Deniz', 'Bot Ece', 'Bot Mert', 'Bot Selin'];
    final l = [...pool]..shuffle(Random(seed));
    return l.take(n).toList();
  }
}
