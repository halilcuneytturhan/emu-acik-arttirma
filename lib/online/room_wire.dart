import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'backend.dart';
import 'match_link.dart';

/// Maç sonu ekranındaki herkesin birbirini duyduğu ortak kanal: kim burada,
/// kim maça hazır bekliyor, turnuvada hangi maç nasıl bitti. Her telefon
/// bildiğini saniyede bir yineler; bir haber kaybolsa da sonraki tamamlar.
class RoomWire extends ChangeNotifier {
  RoomWire({required this.matchId, required this.seat, this.realtime});
  final String matchId;
  final int seat;
  final RealtimeClient? realtime;
  RealtimeClient get _rt => realtime ?? Backend.instance.client.realtime;

  RealtimeChannel? _ch;
  Timer? _beat, _reopen;
  bool _closed = false;
  final _seen = <int, DateTime>{};
  final _ready = <int, String>{};

  /// Turnuva sonuçları: maç sırası → [skor a, skor b, penaltı a, penaltı b].
  final results = <int, List<int>>{};

  /// Şu an girdiğim maç; rakip gelene kadar "hazırım" denir.
  String? _tag;
  MatchLink? _link;

  void enter(String tag, MatchLink? link) {
    _tag = tag;
    _link = link;
    _say();
  }

  void leave() {
    _tag = _link = null;
    _say();
  }

  bool get inMatch => _tag != null;

  bool present(int s) => s == seat || (_seen[s]?.isAfter(DateTime.now().subtract(const Duration(seconds: 15))) ?? false);

  /// [tag] maçına hazır olup bekleyen başkaları.
  List<int> waitingIn(String tag) => [
    for (final e in _ready.entries)
      if (e.value == tag && (_seen[e.key]?.isAfter(DateTime.now().subtract(const Duration(seconds: 4))) ?? false)) e.key,
  ];

  void setResult(int k, List<int> r) {
    if (_closed || results.containsKey(k)) return;
    results[k] = r;
    _say();
    notifyListeners();
  }

  Future<void> open() async {
    if (realtime == null) await Backend.instance.ensureSession();
    _subscribe();
    _beat = Timer.periodic(const Duration(seconds: 1), (_) {
      _say();
      notifyListeners();
    });
  }

  void _subscribe() {
    if (_closed) return;
    final ch = _rt.channel('fb:$matchId:oda', const RealtimeChannelConfig(self: false));
    _ch = ch;
    ch.onBroadcast(event: 'here', callback: _hear).subscribe((status, _) {
      if (!identical(_ch, ch) || _closed) return;
      if (status == RealtimeSubscribeStatus.subscribed) return _say();
      if (_reopen?.isActive ?? false) return;
      _reopen = Timer(const Duration(seconds: 2), () async {
        final old = _ch;
        _ch = null;
        try {
          if (old != null) await _rt.removeChannel(old);
        } catch (e) {
          debugPrint('room_wire: $e');
        }
        _subscribe();
      });
    });
  }

  void _hear(Map<String, dynamic> p) {
    final s = (p['s'] as num?)?.toInt();
    if (s == null || s == seat || _closed) return;
    _seen[s] = DateTime.now();
    final go = p['go'];
    go is String ? _ready[s] = go : _ready.remove(s);
    (p['res'] as Map?)?.forEach((k, v) {
      final i = int.tryParse('$k');
      if (i != null && v is List) results.putIfAbsent(i, () => [for (final x in v) (x as num).toInt()]);
    });
    notifyListeners();
  }

  void _say() {
    final ch = _ch;
    if (ch == null || _closed) return;
    final l = _link;
    unawaited(
      ch
          .sendBroadcastMessage(
            event: 'here',
            payload: {
              's': seat,
              if (_tag != null && l != null && !l.started) 'go': _tag,
              'res': {for (final e in results.entries) '${e.key}': e.value},
            },
          )
          .catchError((_) => ChannelResponse.error),
    );
  }

  @override
  void dispose() {
    _closed = true;
    _beat?.cancel();
    _reopen?.cancel();
    final ch = _ch;
    _ch = null;
    if (ch != null) unawaited(_rt.removeChannel(ch).then((_) {}, onError: (_) {}));
    super.dispose();
  }
}
