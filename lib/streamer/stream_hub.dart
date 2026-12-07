import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/config.dart';
import '../core/wallet.dart';
import '../online/backend.dart';

/// Yayındaki maçın izleyiciye giden anlık durumu.
class StreamState {
  const StreamState({
    required this.category,
    required this.lot,
    required this.total,
    required this.item,
    required this.seats,
    this.finished = false,
  });
  final String category;
  final int lot, total;
  final String item;

  /// Oyuncu adı ve renk sırası.
  final List<({String name, int color})> seats;
  final bool finished;

  Map<String, dynamic> toJson() => {
        'category': category,
        'lot': lot,
        'total': total,
        'item': item,
        'seats': [for (final s in seats) {'name': s.name, 'color': s.color}],
        'finished': finished,
      };
  factory StreamState.fromJson(Map<String, dynamic> j) => StreamState(
        category: j['category'] as String? ?? '',
        lot: (j['lot'] as num?)?.toInt() ?? 0,
        total: (j['total'] as num?)?.toInt() ?? 0,
        item: j['item'] as String? ?? '',
        seats: [
          for (final s in (j['seats'] as List? ?? const []))
            (name: (s as Map)['name'] as String? ?? '', color: (s['color'] as num?)?.toInt() ?? 0),
        ],
        finished: j['finished'] as bool? ?? false,
      );
}

/// Ekranda uçuşan izleyici emojisi.
class Reaction {
  Reaction(this.emoji) : id = _seq++;
  static int _seq = 0;
  final int id;
  final String emoji;
}

/// Yayın kodu: 5 karakter, oda kodlarıyla aynı alfabe.
String newStreamCode([Random? r]) {
  const a = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final rnd = r ?? Random.secure();
  return String.fromCharCodes(List.generate(5, (_) => a.codeUnitAt(rnd.nextInt(a.length))));
}

/// İzleyici tahmini: doğru bilene günde en fazla [kDailyPredictionGems] elmas.
const kDailyPredictionGems = 10;
const kReactions = ['🔥', '😂', '😱', '👏', '💸', '🤯'];

/// Yayıncı ve izleyici arasındaki canlı bağlantı (Supabase Realtime yayını).
/// Sunucuda tablo gerekmez: durum, tahminler ve tepkiler kanal mesajlarıdır.
class StreamHub extends ChangeNotifier {
  StreamHub._();
  static final instance = StreamHub._();

  RealtimeChannel? _ch;
  String? code;
  bool hosting = false;
  bool get live => code != null;

  int viewers = 0;
  StreamState? state;

  /// Bu ürün için izleyici tahminleri: oyuncu → sayı (yayıncı tarafı).
  final predictions = <int, int>{};

  /// İzleyicinin bu üründeki tahmini (izleyici tarafı).
  int? myPick;
  int? myPickLot;

  /// Son satış sonucu (izleyici tarafı): doğru bildi mi?
  bool? lastCorrect;

  final reactions = StreamController<Reaction>.broadcast();
  String? error;

  bool get available => Backend.instance.available;

  Future<String?> host() async {
    if (!available) return 'Canlı izleyici için internet ve sunucu bağlantısı gerekli.';
    await leave();
    code = newStreamCode();
    hosting = true;
    predictions.clear();
    _subscribe();
    notifyListeners();
    return null;
  }

  Future<String?> watch(String c) async {
    if (!available) return 'İzlemek için internet ve sunucu bağlantısı gerekli.';
    await leave();
    code = c.trim().toUpperCase();
    hosting = false;
    _subscribe();
    notifyListeners();
    return null;
  }

  void _subscribe() {
    final ch = Backend.instance.client.channel('stream:$code',
        opts: const RealtimeChannelConfig(self: false));
    ch
        .onBroadcast(event: 'state', callback: (p) {
          final s = StreamState.fromJson(Map<String, dynamic>.from(p['state'] as Map));
          if (state?.lot != s.lot) {
            predictions.clear();
            lastCorrect = null;
          }
          state = s;
          notifyListeners();
        })
        .onBroadcast(event: 'sold', callback: (p) {
          final lot = (p['lot'] as num).toInt(), winner = (p['winner'] as num).toInt();
          if (!hosting && myPickLot == lot && myPick != null) {
            lastCorrect = myPick == winner;
            if (lastCorrect!) _rewardPrediction();
          }
          notifyListeners();
        })
        .onBroadcast(event: 'predict', callback: (p) {
          if (!hosting) return;
          final lot = (p['lot'] as num).toInt(), seat = (p['seat'] as num).toInt();
          if (lot != state?.lot) return;
          predictions[seat] = (predictions[seat] ?? 0) + 1;
          notifyListeners();
        })
        .onBroadcast(event: 'react', callback: (p) {
          final e = p['emoji'] as String? ?? '';
          if (kReactions.contains(e)) reactions.add(Reaction(e));
        })
        .onBroadcast(event: 'hello', callback: (_) {
          // Yeni izleyici: güncel durumu hemen gönder.
          if (hosting && state != null) _send('state', {'state': state!.toJson()});
        })
        .onPresenceSync((_) {
          viewers = max(0, ch.presenceState().length - (hosting ? 1 : 0));
          notifyListeners();
        })
        .subscribe((status, _) async {
          if (status == RealtimeSubscribeStatus.subscribed) {
            await ch.track({'role': hosting ? 'host' : 'viewer'});
            if (!hosting) _send('hello', {});
          }
        });
    _ch = ch;
  }

  void _send(String event, Map<String, dynamic> payload) =>
      _ch?.sendBroadcastMessage(event: event, payload: payload);

  // ---- yayıncı ----
  void publish(StreamState s) {
    if (!hosting) return;
    if (state?.lot != s.lot) predictions.clear();
    state = s;
    _send('state', {'state': s.toJson()});
    notifyListeners();
  }

  void publishSold(int lot, int winner) {
    if (hosting) _send('sold', {'lot': lot, 'winner': winner});
  }

  // ---- izleyici ----
  void predict(int seat) {
    final s = state;
    if (hosting || s == null || s.finished || myPickLot == s.lot) return;
    myPick = seat;
    myPickLot = s.lot;
    _send('predict', {'lot': s.lot, 'seat': seat});
    notifyListeners();
  }

  void react(String emoji) {
    if (!kReactions.contains(emoji)) return;
    _send('react', {'emoji': emoji});
    reactions.add(Reaction(emoji)); // kendi ekranında da görünsün
  }

  void _rewardPrediction() {
    final prefs = AppSettings.instance.prefs;
    final day = DateTime.now().toIso8601String().substring(0, 10);
    final key = 'pred_gems_$day';
    final got = prefs.getInt(key) ?? 0;
    if (got >= kDailyPredictionGems) return;
    prefs.setInt(key, got + 1);
    Wallet.instance.addGems(1);
  }

  Future<void> leave() async {
    final ch = _ch;
    _ch = null;
    code = null;
    hosting = false;
    state = null;
    viewers = 0;
    myPick = null;
    myPickLot = null;
    lastCorrect = null;
    predictions.clear();
    if (ch != null) {
      try {
        await Backend.instance.client.removeChannel(ch);
      } catch (_) {}
    }
    notifyListeners();
  }
}
