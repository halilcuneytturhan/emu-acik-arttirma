import '../l10n/lang.dart';
import 'package:flutter/foundation.dart';

import '../game/bot.dart';
import 'config.dart';

enum PlayType { bots, sameDevice, online }

enum OnlineAction { create, join }

/// Oyuna giriş tercihleri. Kurulum ekranı ile kategori ekranı arasında
/// tek kaynak: geri dönünce isimler silinmez, kategori değişince oyuncu
/// sayısı yeniden sorulmaz. İsimler cihazda saklanır.
class GameSetup extends ChangeNotifier {
  GameSetup._();
  static final GameSetup instance = GameSetup._();

  PlayType _type = PlayType.bots;
  int _bots = 2;
  BotLevel _level = BotLevel.normal;
  int _humans = 2;
  bool _mystery = false;
  OnlineAction _onlineAction = OnlineAction.create;
  int _onlinePlayers = 4;
  String joinCode = '';

  PlayType get type => _type;
  int get bots => _bots;
  BotLevel get level => _level;
  int get humans => _humans;
  bool get mystery => _mystery;
  OnlineAction get onlineAction => _onlineAction;
  int get onlinePlayers => _onlinePlayers;

  set type(PlayType v) => _set(() => _type = v);
  set bots(int v) => _set(() => _bots = v.clamp(1, 3));
  set level(BotLevel v) => _set(() => _level = v);
  set humans(int v) => _set(() => _humans = v.clamp(2, 4));
  set mystery(bool v) => _set(() => _mystery = v);
  set onlineAction(OnlineAction v) => _set(() => _onlineAction = v);
  set onlinePlayers(int v) => _set(() => _onlinePlayers = v.clamp(2, 4));

  void _set(VoidCallback f) {
    f();
    notifyListeners();
  }

  // ---- isimler (kalıcı) ----
  String get myName => AppSettings.instance.prefs.getString('setup_my_name') ?? '';
  set myName(String v) => AppSettings.instance.prefs.setString('setup_my_name', v);

  String humanName(int i) => AppSettings.instance.prefs.getString('setup_human_$i') ?? '';
  void setHumanName(int i, String v) => AppSettings.instance.prefs.setString('setup_human_$i', v);

  // ---- oyuncu renkleri (kalıcı) ----
  /// Koltuk → renk sırası (EmuColors.players içindeki indeks). Botlara karşı
  /// modda 0 sensin, botlar sıradakileri alır. İki koltuk aynı rengi almaz.
  List<int> get seatColors {
    final raw = AppSettings.instance.prefs.getStringList('setup_colors');
    final l = <int>[];
    for (final e in raw ?? const <String>[]) {
      final v = int.tryParse(e);
      if (v != null && v >= 0 && v < 8 && !l.contains(v)) l.add(v);
    }
    for (var c = 0; l.length < 4; c++) {
      if (!l.contains(c)) l.add(c);
    }
    return l.take(4).toList();
  }

  int colorOf(int seat) => seatColors[seat.clamp(0, 3)];

  /// Koltuğun rengini değiştirir; renk başka koltuktaysa ikisi yer değiştirir.
  void setColor(int seat, int color) {
    final l = seatColors;
    final j = l.indexOf(color);
    if (j >= 0 && j != seat) l[j] = l[seat];
    l[seat] = color;
    AppSettings.instance.prefs.setStringList('setup_colors', [for (final v in l) '$v']);
    notifyListeners();
  }

  /// Liste modu: açık artırma masası yerine isim/bütçe/çizgili satır görünümü.
  bool get listStyle => AppSettings.instance.prefs.getBool('list_style') ?? true;
  set listStyle(bool v) {
    AppSettings.instance.prefs.setBool('list_style', v);
    notifyListeners();
  }

  /// Tablo modu: liste modunun yayın tabelası görünümü (lacivert kutular).
  bool get tableStyle => AppSettings.instance.prefs.getBool('table_style') ?? true;
  set tableStyle(bool v) {
    AppSettings.instance.prefs.setBool('table_style', v);
    notifyListeners();
  }

  String get nickname => AppSettings.instance.nickname;
  set nickname(String v) => AppSettings.instance.nickname = v;

  int get playerCount => switch (_type) {
    PlayType.bots => 1 + _bots,
    PlayType.sameDevice => _humans,
    PlayType.online => _onlinePlayers,
  };

  String get typeLabel => switch (_type) {
    PlayType.bots => L('Botlara karşı'),
    PlayType.sameDevice => L('Aynı telefon'),
    PlayType.online => L('Online oda'),
  };

  /// Kategori ekranındaki küçük özet: "3 kişi · Aynı telefon · Gizemli".
  String get summary => '${Lf('{0} kişi', {'0': playerCount})} · $typeLabel · ${_mystery ? L('Gizemli') : L('Normal')}';

  /// Aynı telefonda boş isimlere verilen varsayılanlar.
  List<String> resolvedHumanNames() {
    final used = <String>{};
    return [
      for (var i = 0; i < _humans; i++)
        () {
          var n = humanName(i).trim();
          if (n.isEmpty) n = Lf('{0}. Oyuncu', {'0': i + 1});
          if (used.contains(n)) n = '$n (${i + 1})';
          used.add(n);
          return n;
        }(),
    ];
  }
}
