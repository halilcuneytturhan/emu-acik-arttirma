import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/char_level.dart';
import '../core/history.dart';
import '../core/wallet.dart';
import '../l10n/lang.dart';
import '../online/moderation.dart';
import '../online/player_card.dart';
import '../social/friend_net.dart';
import 'character_avatar.dart';
import 'game_tutorial.dart' show PixelPanelPainter;
import 'pixel_dialog.dart';
import 'pixel_text.dart';
import 'sprites.dart';

/// Oyuncu kartı: karakteri, kademesi, seviyesi ve bu haftaki sırası. Arkadaş
/// listesi, oda, maç, klan ve sıralamadan aynı pencere açılır.
Future<void> showPlayerCard(
  BuildContext context, {
  required String? user,
  required String nickname,
  bool me = false,
  String? roomId,
  bool canKick = false,
  VoidCallback? onChanged,
  VoidCallback? onKick,
  EmuCharacter? character,
  @visibleForTesting Future<PlayerCardData?>? data,
}) {
  final load = data ?? (me ? PlayerCardData.fetchMine() : (user == null ? Future.value() : PlayerCardData.fetch(user, roomId: roomId)));
  return showPixelSheet<void>(
    context: context,
    backgroundColor: EmuColors.panel,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: FutureBuilder<PlayerCardData?>(
          future: load,
          builder: (ctx, snap) => PlayerCardView(
            name: Blocklist.display(user, nickname),
            user: user,
            me: me,
            // Bot ya da karakteri bilinen rakip kendi karakteriyle görünür.
            character: me || user != null && remoteCharacters.containsKey(user) ? characterForUser(user ?? nickname, me: me) : character ?? characterForUser(user ?? nickname),
            data: snap.data ?? (me ? PlayerCardData.mine() : null),
            loading: snap.connectionState != ConnectionState.done,
            footer: me || user == null
                ? null
                : _Actions(
                    user: user,
                    nickname: nickname,
                    roomId: roomId,
                    canKick: canKick,
                    onMore: () {
                      Navigator.pop(ctx);
                      showPlayerActions(context, roomId: roomId, user: user, nickname: nickname, canKick: canKick, onChanged: onChanged, onKick: onKick);
                    },
                  ),
          ),
        ),
      ),
    ),
  );
}

class PlayerCardView extends StatelessWidget {
  const PlayerCardView({super.key, required this.name, required this.user, required this.me, required this.character, required this.data, required this.loading, this.footer});
  final String name;
  final String? user;
  final bool me, loading;
  final EmuCharacter character;
  final PlayerCardData? data;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final d = data;
    final tier = d?.charTier;
    final w = d?.week;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Karakter sahnesi: karakterin kendi renginde ışık ve yer gölgesi.
        CustomPaint(
          painter: PixelPanelPainter(3, Color.lerp(Color(character.body), const Color(0xFF15131C), 0.78)!, rampGold),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            child: Column(
              children: [
                TierGlow(tier: tier ?? 0, size: 128, child: CharacterAvatar(character, size: 128, aura: false)),
                const SizedBox(height: 6),
                Text(
                  '$name${me ? L(' (sen)') : ''}',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: pixelFont, fontSize: 22, color: Colors.white),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(character.custom ? L('Kendi karakteri') : character.name, style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 13.5, fontWeight: FontWeight.w700)),
                    if (tier != null) TierChip(tier),
                    if (d?.pro ?? false) Text(L('EMU PRO'), style: const TextStyle(color: EmuColors.gold, fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (loading && d == null)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: SizedBox.square(dimension: 26, child: CircularProgressIndicator(color: EmuColors.gold, strokeWidth: 3))),
          )
        else if (user == null && !me)
          Text(L('Bu oyuncu bir bot.'), textAlign: TextAlign.center, style: const TextStyle(color: Color(0xCCFFFFFF), fontWeight: FontWeight.w700))
        else ...[
          Row(
            children: [
              Expanded(child: _Stat('star', L('SEVİYE'), d?.level == null ? '—' : '${d!.level}', d?.level == null ? '' : PlayerRank.titleOf(d!.level!))),
              const SizedBox(width: 10),
              Expanded(
                child: _Stat(
                  'trophy',
                  L('BU HAFTA'),
                  w == null ? '—' : Lf('{0}. sıra', {'0': w.rank}),
                  w == null ? (d?.weekKnown ?? false ? L('henüz oynamadı') : '') : Lf('{0} puan', {'0': w.points}),
                ),
              ),
            ],
          ),
          if (w != null) ...[
            const SizedBox(height: 10),
            Text(
              Lf('Bu hafta {0} çevrimiçi maç, {1} galibiyet', {'0': w.matches, '1': w.wins}),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
          ],
          if (d == null) ...[
            const SizedBox(height: 10),
            Text(L('Bilgileri şu an alınamadı. Biraz sonra tekrar dene.'), textAlign: TextAlign.center, style: const TextStyle(color: Color(0xAAFFFFFF), fontSize: 13)),
          ],
        ],
        ?footer,
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.label, this.value, this.sub);
  final String icon, label, value, sub;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: PixelPanelPainter(2.5, const Color(0xFF1B1826), rampSteel, thin: true),
    child: SizedBox(
      height: 96,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  Sprite(icon, size: 18, cells: 16, shadow: false),
                  const SizedBox(width: 6),
                  Text(label, style: const TextStyle(fontSize: 12, letterSpacing: 1, fontWeight: FontWeight.w900, color: Color(0xAAFFFFFF))),
                ],
              ),
            ),
            FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: TextStyle(fontFamily: pixelFont, fontSize: 24, height: 1.25, color: EmuColors.gold))),
            if (sub.isNotEmpty) FittedBox(fit: BoxFit.scaleDown, child: Text(sub, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white))),
          ],
        ),
      ),
    ),
  );
}

/// Arkadaş ekle ve şikâyet / engelle.
class _Actions extends StatefulWidget {
  const _Actions({required this.user, required this.nickname, required this.roomId, required this.canKick, required this.onMore});
  final String user, nickname;
  final String? roomId;
  final bool canKick;
  final VoidCallback onMore;

  @override
  State<_Actions> createState() => _ActionsState();
}

class _ActionsState extends State<_Actions> {
  bool _busy = false;
  String? _note;

  Future<void> _add() async {
    final net = FriendNet.instance;
    setState(() => _busy = true);
    final (_, msg) = widget.roomId == null ? await net.request(widget.nickname) : await net.requestUser(widget.user, widget.roomId!, widget.nickname);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _note = msg;
    });
  }

  @override
  Widget build(BuildContext context) {
    final net = FriendNet.instance;
    final friend = net.friends.any((f) => f.user == widget.user) || net.outgoing.any((f) => f.user == widget.user);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        PxFilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: EmuColors.gold, foregroundColor: EmuColors.onGold, minimumSize: const Size.fromHeight(50)),
          onPressed: _busy || friend ? null : _add,
          icon: Icon(friend ? Icons.check_rounded : Icons.person_add_alt_1_rounded),
          label: Text(friend ? L('Arkadaş listende') : (_busy ? L('Gönderiliyor…') : L('Arkadaş ekle')), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        ),
        if (_note != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_note!, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        const SizedBox(height: 8),
        PxTextButton.icon(
          onPressed: widget.onMore,
          icon: PixelIcon(Icons.flag_outlined, color: EmuColors.grey),
          label: Text(widget.canKick ? L('Şikâyet et / engelle / odadan çıkar') : L('Şikâyet et / engelle'), style: TextStyle(color: EmuColors.grey)),
        ),
      ],
    );
  }
}
