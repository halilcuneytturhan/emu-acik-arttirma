import '../l10n/lang.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'dart:async';
import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/config.dart';
import 'moderation.dart';
import '../core/catalog.dart';
import '../core/currency.dart';
import '../core/char_level.dart';
import '../core/history.dart';
import '../core/wallet.dart';
import '../core/models.dart';
import '../game/evaluator.dart';
import '../game/lineup.dart';
import '../game/session.dart';
import 'backend.dart';

/// Online maç istemcisi. Tek yetkili durum sunucudadır: bu sınıf yalnızca
/// sunucunun döndürdüğü herkese açık snapshot'ı gösterir ve işlem isteği
/// gönderir. Her istek açık artırma kimliği, durum sürümü ve benzersiz işlem
/// kimliği taşır; eski ekran durumuyla teklif sunucuda reddedilir.
class OnlineSession extends AuctionSession {
  OnlineSession({required this.catalog, required this.matchId});

  final Catalog catalog;
  final String matchId;
  final _b = Backend.instance;

  Map<String, dynamic>? _s;
  RealtimeChannel? _channel;
  Timer? _ticker;
  Timer? _poll;
  Timer? _beat;
  List<int>? _myLineup; // gönderilen ama sunucudan henüz dönmemiş diziliş
  String? _myFormation; // gönderilen ama henüz dönmemiş halısaha dizilişi
  bool _left = false;
  bool _connected = false;
  bool _sending = false;
  String? _error;
  SoldEvent? _lastSold;
  int _seenSales = -1;
  Duration _offset = Duration.zero;

  JudgeState _judgeState = JudgeState.idle;
  Verdict? _verdict;
  String? _judgeMessage;

  bool get loaded => _s != null;

  /// Maçın kategorisi bu sürümde yok: maç ekranı açılmaz, güncelleme istenir.
  bool needsUpdate = false;

  /// Yeniden bağlanma sırası: önce snapshot, sonra olay dinleme.
  Future<void> connect() async {
    await _b.ensureSession();
    await pushCosmetics();
    await _refresh();
    if (needsUpdate) return;
    // Rakiplerin gerçek karakterleri (eşleşmeyle gelen maçta lobi görülmedi).
    if (await fetchRoomCharacters(_s?['roomId'] as String?)) notifyListeners();
    _channel?.unsubscribe();
    _channel = _b.client
        .channel('match:$matchId')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'emu_aa',
          table: 'matches',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'id', value: matchId),
          callback: (_) => _refresh(),
        )
        .subscribe((status, _) {
          final ok = status == RealtimeSubscribeStatus.subscribed;
          if (ok && !_connected) _refresh(); // kopukluktan dönüşte kaçırılanlar
          _connected = ok;
          notifyListeners();
        });
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) => _onTick());
    // Realtime gecikirse veya koparsa güvenlik ağı.
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 4), (_) => _refresh());
    // Varlık sinyali: kesilirse diğer oyuncular "ayrıldı" görür.
    _beat?.cancel();
    _heartbeat();
    _beat = Timer.periodic(const Duration(seconds: 6), (_) => _heartbeat());
  }

  void _heartbeat() {
    final r = roomId;
    if (r == null || _left) return;
    _b.rpc('heartbeat', {'p_room': r}).catchError((_) => <String, dynamic>{});
  }

  Future<void> _refresh() async {
    try {
      final s = await _b.rpc('get_match', {'p_match': matchId});
      _accept(s);
      _error = null;
    } catch (e) {
      _error = friendlyError(e);
      notifyListeners();
    }
  }

  void _accept(Map<String, dynamic> s) {
    if (catalog.category('${s['categoryId']}') == null) {
      needsUpdate = true;
      return;
    }
    final cur = _s;
    // Gecikmiş/eski yanıt yeni durumu ezmez.
    if (cur != null && (s['version'] as int) < (cur['version'] as int)) return;
    final now = DateTime.now();
    final server = DateTime.parse(s['serverNow'] as String);
    _offset = server.difference(now);
    final sales = (s['sales'] as List);
    if (_seenSales >= 0 && sales.length > _seenSales) {
      final last = Map<String, dynamic>.from(sales[_seenSales] as Map);
      final item = catalog.item(last['item'] as String);
      if (item != null) {
        _lastSold = SoldEvent(
          item: item,
          winner: last['winner'] as int,
          price: last['price'] as int,
          serial: _seenSales + 1,
        );
      }
    }
    _seenSales = sales.length;
    _s = s;
    _applyCosmetics();
    if (finished && _judgeState == JudgeState.idle) unawaited(requestJudge());
    notifyListeners();
  }

  void _onTick() {
    final d = deadline;
    if (d == null || finished) return;
    final serverNow = DateTime.now().add(_offset);
    if (serverNow.isAfter(d.add(const Duration(milliseconds: 800)))) {
      // Süreyi sunucu yönetir: tick yalnızca sunucuya "kontrol et" der.
      _b.rpc('tick', {'p_match': matchId}).then(_accept).catchError((_) {});
    } else if (_botTurn(d, serverNow)) {
      // Sunucu botu sırası gelince ~1,5 sn düşünüp oynar; bunu tick tetikler.
      _lastBotTick = DateTime.now();
      _b.rpc('tick', {'p_match': matchId}).then(_accept).catchError((_) {});
    }
    notifyListeners(); // geri sayım
  }

  DateTime? _lastBotTick;

  bool _botTurn(DateTime d, DateTime serverNow) {
    final t = turn;
    if (t == null || t >= _players.length || _players[t]['bot'] != true) return false;
    final secs = (_st['turnSeconds'] as num?)?.toInt() ?? 10;
    final started = d.subtract(Duration(seconds: secs));
    if (serverNow.difference(started) < const Duration(milliseconds: 1500)) return false;
    final last = _lastBotTick;
    return last == null || DateTime.now().difference(last) > const Duration(milliseconds: 900);
  }

  /// Herkese açık (yabancılarla) maç mı.
  /// Kendi para seçimini ve rütbeni sunucuya bildirir (hata önemsiz).
  static Future<void> pushCosmetics() async {
    try {
      await Backend.instance.rpc('set_cosmetics', {
        'p_currency': Currency.instance.own.toJson(),
        'p_rank': PlayerRank.level(),
        'p_pro': Wallet.instance.pro,
      });
    } catch (e) {
      debugPrint('online_session: $e');
    }
    // Seçili karakter: odadakiler seni kendi telefonlarında aynı karakterle görsün.
    try {
      await Backend.instance.rpc('set_character', {'p_character': Wallet.instance.selected});
    } catch (e) {
      debugPrint('online_session: $e');
    }
    // Karakterin kademesi oyuncu kartında görünür.
    try {
      await Backend.instance.rpc('set_char_xp', {'p_xp': CharLevel.xp(Wallet.instance.selected)});
    } catch (e) {
      debugPrint('online_session: $e');
    }
  }

  /// Verilen oyuncuların (klan, arkadaşlar) karakterlerini sunucudan alır.
  /// Kısa sürede aynı liste için tekrar sorulmaz.
  static final _askedAt = <String, DateTime>{};
  static Future<bool> fetchCharacters(Iterable<String> users) async {
    final now = DateTime.now();
    final ask = [
      for (final u in users.toSet())
        if (now.difference(_askedAt[u] ?? DateTime(2000)) > const Duration(seconds: 30)) u,
    ].take(60).toList();
    if (ask.isEmpty) return false;
    for (final u in ask) {
      _askedAt[u] = now;
    }
    try {
      final r = await Backend.instance.rpc('player_characters', {'p_users': ask});
      var changed = false;
      r.forEach((u, ch) {
        if (ch is String && remoteCharacters[u] != ch) {
          remoteCharacters[u] = ch;
          changed = true;
        }
      });
      return changed;
    } catch (e) {
      debugPrint('online_session: $e');
      return false;
    }
  }

  /// Odadaki oyuncuların gerçek karakterlerini sunucudan alır (hata önemsiz).
  static Future<bool> fetchRoomCharacters(String? roomId) async {
    if (roomId == null) return false;
    try {
      final r = await Backend.instance.rpc('room_cards', {'p_room': roomId});
      var changed = false;
      for (final c in (r['cards'] as List? ?? const [])) {
        final m = c as Map;
        final u = m['user'] as String?, ch = m['character'] as String?;
        if (u != null && ch != null && remoteCharacters[u] != ch) {
          remoteCharacters[u] = ch;
          changed = true;
        }
      }
      return changed;
    } catch (e) {
      debugPrint('online_session: $e');
      return false;
    }
  }

  /// Maçın parası: en yüksek rütbeli oyuncunun (eşitlikte Pro, sonra koltuk).
  /// Engellenen oyuncunun seçimi gösterilmez.
  void _applyCosmetics() {
    final list = [for (final c in (_st['cosmetics'] as List? ?? const [])) Map<String, dynamic>.from(c as Map)];
    final users = {for (final p in _players) p['seat'] as int: p};
    list.removeWhere((c) => Blocklist.isBlocked(users[c['seat']]?['user'] as String?));
    if (list.isEmpty) return Currency.instance.setMatch(null, null);
    list.sort((a, b) {
      final r = ((b['rank'] as num?) ?? 0).compareTo((a['rank'] as num?) ?? 0);
      if (r != 0) return r;
      final p = (b['pro'] == true ? 1 : 0) - (a['pro'] == true ? 1 : 0);
      if (p != 0) return p;
      return (a['seat'] as int).compareTo(b['seat'] as int);
    });
    final top = list.first;
    final style = CurrencyStyle.fromJson(top['currency']) ?? const CurrencyStyle(CurrencyKind.emu);
    final seat = top['seat'] as int;
    final owner = seat == mySeat ? null : users[seat]?['nickname'] as String?;
    Currency.instance.setMatch(style, owner);
  }

  bool get isPublic => _s?['isPublic'] == true;

  /// Oda biçimi: NORMAL/GİZEMLİ (liste) ya da KUR VE OYNA (kadro, uyum, maç).
  /// Eski sunucu biçim göndermez: liste sayılır.
  @override
  bool get listMode => _s?['style'] != 'build';

  static const reactionEmojis = ['👏', '😂', '😱', '🔥', '😎', '🙈'];

  /// Son tepkiler: koltuk, emoji ve sunucu zamanı.
  @override
  List<({int id, int seat, String emoji})> get reactions => [
    for (final r in ((_s?['reactions'] as List?) ?? const []))
      (id: (r as Map)['id'] as int, seat: r['seat'] as int, emoji: r['emoji'] as String),
  ];

  /// Tepki gönderir; hata olursa kullanıcıya gösterilecek metni döner.
  Future<String?> react(String emoji) async {
    try {
      final s = await _b.rpc('react', {'p_match': matchId, 'p_emoji': emoji});
      _s = {...?_s, 'reactions': s['reactions']};
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint('online_session: $e');
      return friendlyError(e);
    }
  }

  Map<String, dynamic> get _st => _s!;
  List<Map<String, dynamic>> get _players =>
      (_st['players'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  int? get mySeat {
    final me = _b.userId;
    for (final p in _players) {
      if (p['user'] == me) return p['seat'] as int;
    }
    return null;
  }

  @override
  Category get category => catalog.category(_st['categoryId'] as String)!;
  @override
  bool get mystery => _st['mode'] == 'mystery';
  @override
  List<Seat> get seats => [
    for (final p in _players)
      Seat(
        name: Blocklist.display(p['user'] as String?, p['nickname'] as String),
        color: p['seat'] as int,
        isBot: p['bot'] == true,
        isMe: p['seat'] == mySeat,
        userId: p['bot'] == true ? null : p['user'] as String?,
      ),
  ];

  /// Şikâyet/engelleme menüsü için odanın kimliği ve diğer oyuncular.
  String? get roomId => _s == null ? null : _st['roomId'] as String?;
  List<({String user, String nickname})> get otherPlayers => _s == null
      ? const []
      : [
          for (final p in _players)
            if (p['user'] != null && p['user'] != _b.userId)
              (user: p['user'] as String, nickname: p['nickname'] as String),
        ];
  @override
  Set<int> get leftSeats => ((_s?['left'] as List?) ?? const []).cast<int>().toSet();
  @override
  Set<int> get rematchSeats => ((_s?['rematch'] as List?) ?? const []).cast<int>().toSet();
  @override
  String? get nextMatchId => _s?['nextMatch'] as String?;

  @override
  void leave() {
    final r = roomId;
    if (r == null || _left) return;
    _left = true;
    _b.rpc('leave_match', {'p_room': r}).catchError((_) => <String, dynamic>{});
  }

  /// Odanın sahibi bu cihaz mı (arkadaş odasında kategori değiştirebilir).
  bool get amRoomHost => _s?['roomHost'] != null && _s?['roomHost'] == _b.userId;

  /// Sıradaki maçın kategorisi: oda sahibi sonuç ekranında değiştirdiyse yenisi.
  Category? get roomCategory => catalog.category((_s?['roomCategory'] as String?) ?? (_s?['categoryId'] as String? ?? ''));
  bool get roomMystery => ((_s?['roomMode'] as String?) ?? _s?['mode']) == 'mystery';
  bool get roomBuild => ((_s?['roomStyle'] as String?) ?? _s?['style']) == 'build';

  /// Maç bitince odadan çıkmadan kategori/mod değiştirme (yalnız oda sahibi).
  /// Tekrar oyna oyları sıfırlanır; herkes yeniden onaylayınca yeni maç açılır.
  Future<void> changeRoomCategory(String categoryId, {required bool mystery, required bool build}) async {
    final r = roomId;
    if (r == null) return;
    await _b.rpc('update_room', {'p_room': r, 'p_category': categoryId, 'p_mode': mystery ? 'mystery' : 'normal'});
    if (build != roomBuild) await _b.rpc('set_room_style', {'p_room': r, 'p_style': build ? 'build' : 'list'});
    await _refresh();
  }

  /// Maç sonu "Tekrar oyna" oyu; herkes basınca sunucu yeni maçı açar.
  Future<void> voteRematch() async {
    final r = roomId;
    if (r == null) return;
    _left = false;
    await _b.rpc('vote_rematch', {'p_room': r});
    await _refresh();
  }

  @override
  List<int> lineup(int seat) {
    final mine = seat == mySeat && _myLineup != null && !finished;
    final raw = mine ? _myLineup : (_players[seat]['lineup'] as List?)?.cast<int>();
    return resolveLineup(category, picks(seat), raw, formation(seat));
  }

  @override
  bool canArrange(int seat) => loaded && !finished && seat == mySeat;

  @override
  Formation formation(int seat) {
    if (_s == null || seat >= _players.length) return Formation.diamond;
    final mine = seat == mySeat && _myFormation != null && !finished;
    return Formation.byId(mine ? _myFormation : _players[seat]['formation'] as String?);
  }

  @override
  bool canSetFormation(int seat) => canArrange(seat);

  @override
  Future<void> setFormation(int seat, Formation f) async {
    if (!canSetFormation(seat)) return;
    _myFormation = f.id;
    _myLineup = null; // yeni dizilişte oyuncular kendiliğinden yerleşir
    notifyListeners();
    try {
      await _b.rpc('set_formation', {'p_match': matchId, 'p_formation': f.id});
    } catch (e) {
      _myFormation = null;
      _error = friendlyError(e);
      notifyListeners();
    }
  }

  @override
  Future<void> setLineup(int seat, List<int> lineup) async {
    if (!canArrange(seat)) return;
    _myLineup = lineup;
    notifyListeners();
    try {
      await _b.rpc('set_lineup', {'p_match': matchId, 'p_lineup': lineup});
    } catch (e) {
      _error = friendlyError(e);
      notifyListeners();
    }
  }

  @override
  int budget(int seat) => _players[seat]['budget'] as int;
  @override
  List<Item> picks(int seat) =>
      (_players[seat]['picks'] as List).map((id) => catalog.item(id as String)).whereType<Item>().toList();
  @override
  List<int> pickPrices(int seat) => ((_players[seat]['prices'] as List?) ?? const []).cast<int>();
  @override
  int get lotIndex => _st['lotIndex'] as int;
  @override
  int get totalLots => _st['totalLots'] as int;
  @override
  int get price => _st['price'] as int;
  @override
  int get highBidder => _st['highBidder'] as int;
  @override
  int? get turn => _st['turn'] as int?;
  @override
  Set<int> get passedSeats => (_st['passed'] as List).cast<int>().toSet();
  @override
  Item? get currentItem {
    final id = _st['currentItem'] as String?;
    return id == null ? null : catalog.item(id);
  }

  @override
  String? get currentHint => _st['currentHint'] as String?;
  @override
  bool get finished => _st['status'] == 'finished';
  @override
  DateTime? get deadline {
    final d = _st['deadline'] as String?;
    return d == null ? null : DateTime.parse(d);
  }

  @override
  Duration get serverOffset => _offset;
  @override
  bool get connected => _connected;
  @override
  bool get canAct => !_sending && !finished && turn != null && turn == mySeat;
  @override
  String? get lastError => _error;
  @override
  SoldEvent? get lastSold => _lastSold;
  @override
  int get unsoldCount => (_s?['unsold'] as List?)?.length ?? 0;

  Future<void> _send(String fn, Map<String, dynamic> extra) async {
    if (!canAct) return;
    _sending = true;
    notifyListeners();
    final action = _uuid();
    final params = {
      'p_match': matchId,
      'p_action': action,
      'p_lot': _st['lotId'],
      'p_version': _st['version'],
      ...extra,
    };
    try {
      _accept(await _b.rpc(fn, params));
      _error = null;
    } catch (e) {
      // Ağ kesintisinde aynı işlem kimliğiyle bir kez daha denenir: sunucu
      // aynı işlemi iki kez uygulamaz.
      try {
        _accept(await _b.rpc(fn, params));
        _error = null;
      } catch (e2) {
        _error = friendlyError(e2);
        await _refresh();
      }
    } finally {
      _sending = false;
      notifyListeners();
    }
  }

  @override
  Future<void> bid(int amount) => _send('place_bid', {'p_amount': amount});
  @override
  Future<void> pass() => _send('pass_bid', {});

  @override
  JudgeState get judgeState => _judgeState;
  @override
  Verdict? get verdict => _verdict;
  @override
  String? get judgeMessage => _judgeMessage;

  @override
  Future<void> requestJudge() async {
    if (!loaded || !finished || _judgeState == JudgeState.loading) return;
    if (_verdict?.source == JudgeSource.ai) return;
    if (!AppConfig.aiJudge) {
      if (_verdict == null) useLocalEvaluation();
      return;
    }
    _judgeState = JudgeState.loading;
    _judgeMessage = null;
    notifyListeners();
    try {
      // Tüm cihazlara sunucudaki tek kesin sonuç döner.
      _verdict = await _b.judgeMatch(matchId, list: listMode);
      _judgeState = JudgeState.done;
    } catch (e) {
      // Yerel değerlendirme deterministiktir: herkes aynı kadrolarla aynı sonucu görür.
      _judgeMessage = L('Yapay zekâ hakemine ulaşılamadı; sonuç cihazda hesaplandı.');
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
    // Maç bitince herkes sunucudaki dizilişlerle aynı sonucu hesaplar.
    _myLineup = null;
    _myFormation = null;
    _verdict = const LocalEvaluator().evaluate(
      category,
      [for (var i = 0; i < seats.length; i++) picks(i)],
      lineups: allLineups,
      formations: allFormations,
    );
    _judgeState = JudgeState.done;
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _poll?.cancel();
    _beat?.cancel();
    _channel?.unsubscribe();
    Currency.instance.setMatch(null, null);
    super.dispose();
  }
}

final _rng = Random.secure();

/// Rastgele (v4) işlem kimliği.
String _uuid() {
  final b = List<int>.generate(16, (_) => _rng.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final s = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}-${s.substring(16, 20)}-${s.substring(20)}';
}
