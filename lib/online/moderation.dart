import '../widgets/pixel_dialog.dart';
import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import '../widgets/sprites.dart';

import '../app/config.dart';
import '../app/theme.dart';
import 'backend.dart';
import '../social/friend_net.dart';
import '../widgets/toast.dart';

/// Engellenen oyuncular yalnızca bu cihazda tutulur (anonim kullanıcı kimliği).
abstract final class Blocklist {
  static const _key = 'blocked.users';
  static String get hiddenName => L('Engellenen oyuncu');

  static Set<String> get _ids => (AppSettings.instance.prefs.getStringList(_key) ?? const []).toSet();

  static bool isBlocked(String? user) => user != null && _ids.contains(user);

  static Future<void> block(String user) => AppSettings.instance.prefs.setStringList(_key, (_ids..add(user)).toList());

  static Future<void> unblock(String user) =>
      AppSettings.instance.prefs.setStringList(_key, (_ids..remove(user)).toList());

  /// Engellenen oyuncunun takma adı hiçbir ekranda gösterilmez.
  static String display(String? user, String nickname) => isBlocked(user) ? hiddenName : nickname;
}

final _reasons = {'nickname': L('Uygunsuz takma ad'), 'cheating': L('Hile veya oyunu bozma'), 'other': L('Başka bir sebep')};

/// Bir oyuncu için şikâyet / engelle / (oda sahibine) odadan çıkar menüsü.
/// [onChanged] engelleme ya da çıkarma sonrası ekranı yenilemek içindir.
Future<void> showPlayerActions(
  BuildContext context, {
  String? roomId,
  required String user,
  required String nickname,
  bool canKick = false,
  VoidCallback? onChanged,
  VoidCallback? onKick,
}) async {
  final blocked = Blocklist.isBlocked(user);
  final action = await showPixelSheet<String>(
    context: context,
    backgroundColor: EmuColors.page,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
            child: Text(
              Blocklist.display(user, nickname),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
          ),
          if (roomId != null && !FriendNet.instance.friends.any((f) => f.user == user))
            ListTile(
              leading: const PixelIcon(Icons.person_add_alt_1_rounded, color: Color(0xFF6BE38C)),
              title: Text(L('Arkadaş ekle')),
              subtitle: Text(L('Arkadaşlık isteği gönder')),
              onTap: () => Navigator.pop(ctx, 'friend'),
            ),
          ListTile(
            leading: const PixelIcon(Icons.flag_outlined, color: Color(0xFFFF8A8A)),
            title: Text(L('Şikâyet et')),
            subtitle: Text(L('Uygunsuz takma ad veya davranışı bildir')),
            onTap: () => Navigator.pop(ctx, 'report'),
          ),
          ListTile(
            leading: PixelIcon(blocked ? Icons.lock_open_rounded : Icons.block_rounded, color: EmuColors.gold),
            title: Text(blocked ? L('Engeli kaldır') : L('Engelle')),
            subtitle: Text(
              blocked
                  ? L('Takma adı yeniden görünür')
                  : Lf('Takma adı bu telefonda "{0}" olarak gizlenir', {'0': Blocklist.hiddenName}),
            ),
            onTap: () => Navigator.pop(ctx, blocked ? 'unblock' : 'block'),
          ),
          if (canKick)
            ListTile(
              leading: const PixelIcon(Icons.person_remove_outlined, color: Color(0xFFFF8A8A)),
              title: Text(roomId == null ? L('Klandan çıkar') : L('Odadan çıkar')),
              subtitle: Text(roomId == null ? L('Klan üyeliği silinir') : L('Bu odaya tekrar katılamaz')),
              onTap: () => Navigator.pop(ctx, 'kick'),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (action == null || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  void say(String t) => messenger.showSnackBar(emuSnack(t));
  switch (action) {
    case 'friend':
      final (_, msg) = await FriendNet.instance.requestUser(user, roomId!, nickname);
      say(msg);
    case 'report':
      final reason = await showDialog<String>(
        context: context,
        builder: (ctx) => PixelSimpleDialog(
          title: Text(L('Şikâyet sebebi')),
          children: [
            for (final e in _reasons.entries)
              SimpleDialogOption(onPressed: () => Navigator.pop(ctx, e.key), child: Text(e.value)),
          ],
        ),
      );
      if (reason == null) return;
      try {
        if (roomId == null) {
          await Backend.instance.rpc('clan_report', {'p_user': user, 'p_reason': reason});
        } else {
          await Backend.instance.rpc('report_player', {'p_room': roomId, 'p_user': user, 'p_reason': reason});
        }
        say(L('Şikâyetin alındı. 24 saat içinde incelenecek.'));
      } catch (e) {
        say(friendlyError(e));
      }
      if (!context.mounted || Blocklist.isBlocked(user)) return;
      final alsoBlock = await showDialog<bool>(
        context: context,
        builder: (ctx) => PixelAlertDialog(
          content: Text(L('Bu oyuncuyu engellemek ister misin? Takma adı bu telefonda gizlenir.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(L('Hayır'))),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(L('Engelle'))),
          ],
        ),
      );
      if (alsoBlock == true) {
        await Blocklist.block(user);
        say(L('Oyuncu engellendi.'));
      }
    case 'block':
      await Blocklist.block(user);
      say(L('Oyuncu engellendi.'));
    case 'unblock':
      await Blocklist.unblock(user);
      say(L('Engel kaldırıldı.'));
    case 'kick':
      if (roomId == null) {
        onKick?.call();
        return;
      }
      try {
        await Backend.instance.rpc('kick_player', {'p_room': roomId, 'p_user': user});
        say(L('Oyuncu odadan çıkarıldı.'));
      } catch (e) {
        say(friendlyError(e));
      }
  }
  onChanged?.call();
}
