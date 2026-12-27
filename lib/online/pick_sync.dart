import 'dart:async';

import 'match_link.dart';

/// Çevrimiçi maçtan önceki gizli seçim: iki telefon da kendi seçtiğini yollar,
/// ikisi de karşısındakini alınca seçimler açılır. Maçın kendi bağlantısına
/// karışmasın diye ayrı bir kanalda ("…:pick") çalışır.
class PickSync {
  PickSync(this.match) : link = MatchLink(matchId: '${match.matchId}${match.lane}:pick', host: match.host, realtime: match.realtime);
  final MatchLink match, link;

  String? mine, theirs;
  void Function()? onChange;
  bool _peerHas = false;
  Timer? _beat;
  int _both = 0;
  final _open = Stopwatch();

  /// Seçmek için süre; dolunca ekran en güçlüyü seçer.
  static const limit = 30;
  int get left => (limit - _open.elapsed.inSeconds).clamp(0, limit);

  /// Rakip hiç gelmedi ya da koptu.
  bool get alone => theirs == null && (link.waitedTooLong || link.peerGone);

  /// Seçimler iki telefonda da tamam. Karşının "aldım" haberi kaybolursa
  /// birkaç saniye sonra yine açılır.
  bool get ready => mine != null && theirs != null && (_peerHas || _both > 8);

  Future<void> open() async {
    _open.start();
    link.onState = _read;
    _beat = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (link.host) _read(link.input);
      if (link.started && mine != null) {
        final p = {'pick': mine, 'ok': theirs != null};
        link.host ? link.sendState(p) : link.sendInput(p);
      }
      if (mine != null && theirs != null) _both++;
      onChange?.call();
    });
    await link.open();
  }

  void _read(Map<String, dynamic> m) {
    if (m['pick'] is String) theirs = m['pick'] as String;
    if (m['ok'] == true) _peerHas = true;
  }

  Future<void> close() async {
    _beat?.cancel();
    onChange = null;
    await link.close();
  }
}
