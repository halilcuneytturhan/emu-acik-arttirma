import '../core/wallet.dart';
import '../l10n/lang.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../app/config.dart';
import '../online/backend.dart';
import '../widgets/name_sheet.dart';

/// Sunucudaki arkadaş.
class NetFriend {
  const NetFriend(this.user, this.nickname, {this.online = false});
  final String user;
  final String nickname;
  final bool online;
  static NetFriend fromJson(Map j) =>
      NetFriend('${j['user']}', '${j['nickname']}', online: j['online'] == true);
}

/// Arkadaştan gelen oda daveti.
class RoomInvite {
  const RoomInvite(this.id, this.user, this.nickname, this.room, {this.categoryId, this.mystery = false});
  final int id;
  final String user;
  final String nickname;
  final String room;

  /// Odanın kategorisi ve modu (sunucu eskiyse boş).
  final String? categoryId;
  final bool mystery;
  static RoomInvite fromJson(Map j) => RoomInvite(
    (j['id'] as num).toInt(),
    '${j['user']}',
    '${j['nickname']}',
    '${j['room']}',
    categoryId: j['categoryId'] as String?,
    mystery: j['mode'] == 'mystery',
  );
}

/// Çevrimiçi arkadaşlar: adla istek, onay, çevrimiçi durumu ve oda davetleri.
/// Oyuncu arkadaş sistemini bir kez kullanınca açılır; uygulama öndeyken
/// 45 saniyede bir "buradayım" sinyali gönderir.
class FriendNet extends ChangeNotifier with WidgetsBindingObserver {
  FriendNet._();
  static final instance = FriendNet._();

  static const _enabledKey = 'friend_net';
  static const _seenInvitesKey = 'friend_net_seen_invites';

  /// Testlerde ekranı sunucusuz göstermek için.
  @visibleForTesting
  bool? debugAvailable;

  bool get available => debugAvailable ?? Backend.instance.available;
  bool get enabled => AppSettings.instance.prefs.getBool(_enabledKey) ?? false;

  List<NetFriend> friends = const [];
  List<NetFriend> incoming = const [];
  List<NetFriend> outgoing = const [];
  List<RoomInvite> invites = const [];
  int incomingCount = 0;
  bool nameTaken = false;
  bool loading = false;
  String? error;

  /// Yeni gelen (henüz gösterilmemiş) davet. Ana ekran dinler.
  final ValueNotifier<RoomInvite?> newInvite = ValueNotifier(null);

  Timer? _timer;
  bool _booted = false;

  String get myName => playerDisplayName();

  /// Uygulama açılışında çağrılır.
  void boot() {
    if (_booted) return;
    _booted = true;
    WidgetsBinding.instance.addObserver(this);
    if (enabled && available) _start();
  }

  /// Arkadaş ekranı açılınca: sistemi açar ve durumu yeniler.
  Future<void> activate() async {
    if (!available || debugAvailable != null) return;
    if (!enabled) await AppSettings.instance.prefs.setBool(_enabledKey, true);
    _start();
    await refresh();
  }

  void _start() {
    _timer?.cancel();
    unawaited(ping());
    _timer = Timer.periodic(const Duration(seconds: 45), (_) => ping());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!enabled || !available) return;
    if (state == AppLifecycleState.resumed) {
      _start();
    } else if (state == AppLifecycleState.paused) {
      _timer?.cancel();
      _timer = null;
    }
  }

  String? _pushedChar;

  /// "Buradayım" sinyali: adı kaydeder, istek sayısını ve davetleri alır.
  Future<void> ping() async {
    final name = myName.trim();
    if (name.length < 2) return;
    try {
      final r = await Backend.instance.rpc('presence_ping', {'p_nickname': name});
      nameTaken = r['taken'] == true;
      incomingCount = (r['incoming'] as num?)?.toInt() ?? 0;
      _setInvites([for (final e in (r['invites'] as List? ?? const [])) RoomInvite.fromJson(e as Map)]);
      notifyListeners();
      // Seçili karakter değiştiyse bildirilir: arkadaşlar ve klan seni doğru karakterle görsün.
      final ch = Wallet.instance.selected;
      if (ch != _pushedChar) {
        await Backend.instance.rpc('set_character', {'p_character': ch});
        _pushedChar = ch;
      }
    } catch (_) {
      // Bağlantı yoksa bir sonraki sinyalde tekrar denenir.
    }
  }

  void _setInvites(List<RoomInvite> l) {
    invites = l;
    final seen = AppSettings.instance.prefs.getStringList(_seenInvitesKey) ?? const [];
    final fresh = l.where((i) => !seen.contains('${i.id}')).toList();
    if (fresh.isNotEmpty) {
      AppSettings.instance.prefs.setStringList(_seenInvitesKey, [
        ...seen.skip(seen.length > 40 ? seen.length - 40 : 0),
        for (final i in fresh) '${i.id}',
      ]);
      newInvite.value = fresh.first;
    }
  }

  Future<void> refresh() async {
    if (!available) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      await ping();
      final r = await Backend.instance.rpc('friends_state', {});
      List<NetFriend> list(String k) => [for (final e in (r[k] as List? ?? const [])) NetFriend.fromJson(e as Map)];
      friends = list('friends');
      incoming = list('incoming');
      outgoing = list('outgoing');
      incomingCount = incoming.length;
      _setInvites([for (final e in (r['invites'] as List? ?? const [])) RoomInvite.fromJson(e as Map)]);
    } catch (e) {
      error = friendlyError(e);
    }
    loading = false;
    notifyListeners();
  }

  /// Ada göre istek gönderir. Başarılıysa kullanıcıya gösterilecek mesaj,
  /// hata ise `(false, mesaj)` döner.
  Future<(bool, String)> request(String name) async {
    final n = name.trim();
    if (n.isEmpty) return (false, L('Arkadaşının oyundaki adını yaz.'));
    if (n.toLowerCase() == myName.trim().toLowerCase()) return (false, L('Bu senin adın.'));
    try {
      await ping();
      final r = await Backend.instance.rpc('friend_request', {'p_name': n});
      await refresh();
      return switch (r['status']) {
        'accepted' => (true, Lf('{0} ile artık arkadaşsınız!', {'0': n})),
        'already' => (true, Lf('{0} zaten listende ya da isteğin bekliyor.', {'0': n})),
        _ => (true, Lf('{0} adlı oyuncuya istek gönderildi. Onaylayınca listende görünecek.', {'0': n})),
      };
    } catch (e) {
      final m = friendlyError(e);
      return (false, switch (m) {
        final s when s.contains('not_found') => L('Bu adla bir oyuncu bulunamadı. Adı oyunda göründüğü gibi yaz.'),
        final s when s.contains('no_profile') => L('Önce adını kaydetmen gerekiyor.'),
        final s when s.contains('self') => L('Bu senin adın.'),
        final s when s.contains('too_many') => L('Çok fazla bekleyen isteğin var. Biraz sonra tekrar dene.'),
        _ => m,
      });
    }
  }

  /// Lobideki oyuncuya kimliğiyle istek gönderir (aynı adlı başkası eklenmez).
  /// Sunucuda fonksiyon yoksa adla gönderir.
  Future<(bool, String)> requestUser(String user, String roomId, String nickname) async {
    try {
      await ping();
      final r = await Backend.instance.rpc('friend_request_user', {'p_user': user, 'p_room': roomId});
      await refresh();
      return switch (r['status']) {
        'accepted' => (true, Lf('{0} ile artık arkadaşsınız!', {'0': nickname})),
        'already' => (true, Lf('{0} zaten listende ya da isteğin bekliyor.', {'0': nickname})),
        _ => (true, Lf('{0} adlı oyuncuya istek gönderildi. Onaylayınca listende görünecek.', {'0': nickname})),
      };
    } catch (e) {
      final m = '$e';
      if (m.contains('PGRST202')) return request(nickname);
      final f = friendlyError(e);
      return (false, switch (f) {
        final s when s.contains('too_many') => L('Çok fazla bekleyen isteğin var. Biraz sonra tekrar dene.'),
        final s when s.contains('not_in_room') => L('Bu oyuncu artık odada değil.'),
        _ => f,
      });
    }
  }

  Future<String?> respond(NetFriend f, bool accept) => _call('friend_respond', {'p_user': f.user, 'p_accept': accept});

  Future<String?> remove(NetFriend f) => _call('friend_remove', {'p_user': f.user});

  /// Çevrimiçi arkadaşı odaya çağırır. Hata yoksa null döner.
  Future<String?> invite(NetFriend f, String room) async {
    try {
      await Backend.instance.rpc('friend_invite', {'p_user': f.user, 'p_room': room});
      return null;
    } catch (e) {
      final m = friendlyError(e);
      if (m.contains('room_not_found')) return L('Oda artık açık değil.');
      if (m.contains('not_friends')) return L('Bu oyuncu artık arkadaş listende değil.');
      if (m.contains('too_many')) return L('Çok hızlı davet gönderiyorsun, biraz bekle.');
      return m;
    }
  }

  Future<void> dismiss(RoomInvite i) async {
    invites = invites.where((x) => x.id != i.id).toList();
    notifyListeners();
    try {
      await Backend.instance.rpc('invite_dismiss', {'p_id': i.id});
    } catch (_) {}
  }

  Future<String?> _call(String fn, Map<String, dynamic> p) async {
    try {
      await Backend.instance.rpc(fn, p);
      await refresh();
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }

  /// Veriler silinince yerel durumu sıfırlar.
  void forgetLocal() {
    _timer?.cancel();
    _timer = null;
    AppSettings.instance.prefs.remove(_enabledKey);
    friends = incoming = outgoing = const [];
    invites = const [];
    incomingCount = 0;
    notifyListeners();
  }
}
