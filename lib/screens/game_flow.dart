import '../widgets/pixel_dialog.dart';
import '../l10n/lang.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../app/game_setup.dart';
import '../core/catalog.dart';
import '../core/models.dart';
import '../core/wallet.dart';
import '../game/local_session.dart';
import '../online/app_update.dart';
import '../modes/common_player.dart';
import '../modes/common_player_online.dart' show isDuelCode;
import '../modes/common_player_setup.dart' show CommonLobbyScreen;
import '../online/backend.dart';
import '../online/online_session.dart';
import 'auction_screen.dart';
import 'online_screens.dart';
import 'profile_screen.dart';
import '../widgets/toast.dart';

/// Kategori ekranının rota adı: "Kategori değiştir" ve "Tekrar oyna" buraya döner.
const categoriesRoute = '/categories';

void popToCategories(NavigatorState nav) {
  var found = false;
  nav.popUntil((r) {
    if (r.settings.name == categoriesRoute) found = true;
    return found || r.isFirst;
  });
}

void _snack(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(emuSnack(text));

/// Kurulumdaki tercihlerle seçilen kategoride oyunu başlatır. Kurulum bir
/// kez yapılır; burada yeniden sorulmaz.
/// Maç 1 jeton ister; jeton yoksa jeton penceresi açılır.
Future<bool> _needToken(BuildContext context) async {
  Wallet.instance.refresh();
  if (Wallet.instance.canPlay) return true;
  await showTokenSheet(context, empty: true);
  return Wallet.instance.canPlay;
}

Future<void> startWithCategory(BuildContext context, Catalog catalog, Category category) async {
  final setup = GameSetup.instance;
  final nav = Navigator.of(context);
  if (!await _needToken(context)) return;
  if (!context.mounted) return;
  if (setup.type == PlayType.online) {
    if (!Backend.instance.available) {
      _snack(context, L('Online oyun bu sürümde henüz etkin değil (sunucu bağlantısı yapılandırılmamış).'));
      return;
    }
    try {
      final room = await Backend.instance.rpc('create_room', {
        'p_nickname': setup.nickname,
        'p_category': category.id,
        'p_mode': setup.mystery ? 'mystery' : 'normal',
        'p_max_players': setup.onlinePlayers,
      });
      // KUR VE OYNA seçiliyse oda o biçimde açılır.
      if (!setup.listStyle) {
        await Backend.instance.rpc('set_room_style', {'p_room': room['id'], 'p_style': 'build'});
      }
      Wallet.instance.spendToken();
      await nav.push(
        MaterialPageRoute(
          builder: (_) => LobbyScreen(catalog: catalog, roomId: room['id'] as String),
        ),
      );
    } catch (e) {
      if (context.mounted) _snack(context, friendlyError(e));
    }
    return;
  }
  if (LocalSession.hasSaved()) {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => PixelAlertDialog(
        title: Text(L('Yarım kalan maç var')),
        content: Text(L('Yeni maç başlatırsan yarım kalan maç silinir.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(L('Vazgeç'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(L('Yeni maç'))),
        ],
      ),
    );
    if (ok != true) return;
  }
  final players = <LocalPlayer>[];
  if (setup.type == PlayType.bots) {
    final me = setup.myName.trim();
    players.add(LocalPlayer(name: me.isEmpty ? L('Sen') : me, color: setup.colorOf(0)));
    for (final n in LocalSession.botNames(setup.bots, DateTime.now().millisecond)) {
      players.add(LocalPlayer(name: n, bot: setup.level, color: setup.colorOf(players.length)));
    }
  } else {
    for (final n in setup.resolvedHumanNames()) {
      players.add(LocalPlayer(name: n, color: setup.colorOf(players.length)));
    }
  }
  Wallet.instance.spendToken();
  final s = LocalSession.start(catalog: catalog, category: category, players: players, mystery: setup.mystery, list: setup.listStyle);
  await nav.push(MaterialPageRoute(builder: (_) => AuctionScreen(session: s, isLocal: true)));
}

/// Kurulumdaki "Odaya katıl": kod + takma ad. Oda ayarları (kategori, mod,
/// kişi sayısı) sunucudan gelir; katılan kişiye yeniden sorulmaz.
Future<void> joinRoom(BuildContext context, Catalog catalog, String code, String nick) async {
  final nav = Navigator.of(context);
  // Ortak Oyuncu jeton harcamaz; kodu odalarda yoksa oraya gidilir.
  final duel = isDuelCode(code);
  if (!duel && !await _needToken(context)) return;
  if (!context.mounted) return;
  if (!Backend.instance.available) {
    _snack(context, L('Online oyun bu sürümde henüz etkin değil (sunucu bağlantısı yapılandırılmamış).'));
    return;
  }
  try {
    final room = await Backend.instance.rpc('join_room', {'p_code': code, 'p_nickname': nick});
    if (room['status'] != 'playing') Wallet.instance.spendToken();
    if (room['status'] == 'playing' && room['matchId'] != null) {
      // Yeniden bağlanma: maç sürüyorsa doğrudan maça dön.
      final session = OnlineSession(catalog: catalog, matchId: room['matchId'] as String);
      await session.connect();
      if (session.needsUpdate) {
        session.dispose();
        if (context.mounted) await AppUpdate.required(context);
        return;
      }
      await nav.push(MaterialPageRoute(builder: (_) => AuctionScreen(session: session, isLocal: false)));
      return;
    }
    await nav.push(
      MaterialPageRoute(
        builder: (_) => LobbyScreen(catalog: catalog, roomId: room['id'] as String),
      ),
    );
  } catch (e) {
    if (duel && e is PostgrestException && e.message.contains('Oda bulunamadı')) {
      final data = await CommonData.load();
      await nav.push(
        MaterialPageRoute<void>(
          // Sporu ve kuralları odayı kuran belirler; buradakiler yalnız başlangıç.
          builder: (_) => CommonLobbyScreen(data: data, sport: data.sports['football']!, typed: false, target: 3, code: code),
        ),
      );
      return;
    }
    if (context.mounted) _snack(context, friendlyError(e));
  }
}

Future<void> resumeSaved(BuildContext context, Catalog catalog) async {
  final s = LocalSession.restore(catalog);
  if (s == null) return;
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AuctionScreen(session: s, isLocal: true)));
}

/// Yabancılarla hızlı eşleşme (1 jeton).
Future<void> quickMatch(BuildContext context, Catalog catalog) async {
  final setup = GameSetup.instance;
  if (!Backend.instance.available) {
    _snack(context, L('Online oyun bu sürümde henüz etkin değil (sunucu bağlantısı yapılandırılmamış).'));
    return;
  }
  // Oda boyutu: 2, 3, 4 kişilik ya da rastgele (yeri olan herhangi bir oda).
  final size = await showPixelSheet<int>(
    context: context,
    backgroundColor: const Color(0xFF17151B),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              L('Kaç kişilik oda?'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (final n in const [2, 3, 4]) ...[
                  if (n > 2) const SizedBox(width: 10),
                  Expanded(
                    child: PxFilledButton(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        backgroundColor: const Color(0xFF2A2730),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.pop(ctx, n),
                      child: Text(Lf('{0} kişi', {'0': n}), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            PxFilledButton(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 18),
                backgroundColor: const Color(0xFFE6B53A),
                foregroundColor: const Color(0xFF1A1408),
              ),
              onPressed: () => Navigator.pop(ctx, 0),
              child: Text(L('Rastgele · en hızlı oda'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
            ),
          ],
        ),
      ),
    ),
  );
  if (size == null || !context.mounted) return;
  if (!await _needToken(context)) return;
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => QuickMatchScreen(catalog: catalog, nickname: setup.nickname, mystery: setup.mystery, size: size == 0 ? null : size),
    ),
  );
}
