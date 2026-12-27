import '../widgets/player_card_sheet.dart';
import '../widgets/game_tutorial.dart';
import '../widgets/pixel_dialog.dart';
import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/wallet.dart';
import '../online/online_session.dart';
import '../widgets/character_avatar.dart';
import '../core/catalog.dart';
import '../widgets/sprites.dart';
import '../online/invite_links.dart';
import '../social/clan.dart';
import '../social/friend_net.dart';
import '../social/friends.dart';
import '../social/referral.dart';
import '../widgets/name_sheet.dart';
import '../widgets/pixel_text.dart';
import '../widgets/reward_burst.dart';
import '../widgets/toast.dart';
import 'clan_screen.dart';

Future<void> showFriends(BuildContext context, {String? roomCode}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FriendsScreen(roomCode: roomCode)));

/// Arkadaştan gelen oda daveti: Katıl (true), Reddet (false), Sonra (null).
/// Gelen oda daveti: ekranın üstünden kayan oyun tarzı kart. "Kabul et" true,
/// "Reddet" false, dışarı dokunmak null (sonra) döner.
Future<bool?> showFriendInviteDialog(BuildContext context, RoomInvite inv, {Catalog? catalog}) {
  final cat = inv.categoryId == null ? null : catalog?.category(inv.categoryId!);
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'invite',
    barrierColor: const Color(0x99000000),
    transitionDuration: const Duration(milliseconds: 320),
    transitionBuilder: (_, a, _, child) => SlideTransition(
      position: Tween(begin: const Offset(0, -1), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
      child: child,
    ),
    pageBuilder: (ctx, _, _) => SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Material(
            type: MaterialType.transparency,
            child: CustomPaint(painter: PixelPanelPainter(3, const Color(0xF2221A3A), rampGold), child: Container(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
              
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x33000000), border: Border.all(color: const Color(0x66FFFFFF))),
                        child: Center(child: Sprite(cat == null ? 'gamepad' : spriteForCategory(cat.id, cat.arena), size: 34, cells: 20, shadow: false)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(L('ODA DAVETİ'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.6, color: Color(0xFFFFD86B))),
                            const SizedBox(height: 2),
                            Text(
                              Lf('{0} seni odasına davet etti', {'0': inv.nickname}),
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, height: 1.15),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (cat != null) _InviteChip(cat.title),
                      _InviteChip(inv.mystery ? L('GİZEMLİ') : L('NORMAL'), gold: true),
                      _InviteChip(Lf('Oda {0}', {'0': inv.room})),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50), side: const BorderSide(color: Color(0x88FFFFFF))),
                          onPressed: () => Navigator.pop(ctx, false),
                          child: Text(L('Reddet')),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                          onPressed: () => Navigator.pop(ctx, true),
                          icon: const Sprite('play', size: 20, cells: 16, shadow: false),
                          label: Text(L('Kabul et')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )),
          ),
        ),
      ),
    ),
  );
}

class _InviteChip extends StatelessWidget {
  const _InviteChip(this.text, {this.gold = false});
  final String text;
  final bool gold;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: gold ? const Color(0xFFE6B53A) : const Color(0x26FFFFFF),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(text, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: gold ? EmuColors.onGold : Colors.white)),
  );
}

const _card = Color(0xFF16151C);
const _online = Color(0xFF3DDC84);

/// Arkadaşlar: adla istek gönder, gelen istekleri onayla, çevrimiçi
/// arkadaşları odaya çağır, klan kur. [roomCode] verilirse davetler o odaya.
class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key, this.roomCode});
  final String? roomCode;

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final net = FriendNet.instance;
  String? get roomCode => widget.roomCode;
  String get _text => Friends.inviteText(roomCode: roomCode);

  @override
  void initState() {
    super.initState();
    net.activate();
    if (roomCode == null) _loadReferral();
  }

  /// Davet kodunu getirir; katılan arkadaş varsa ödülünü gösterir.
  Future<void> _loadReferral() async {
    final gems = await Referral.instance.load();
    if (gems > 0 && mounted) showRewardBurst(context, sprite: 'gem', text: '+$gems', title: L('ARKADAŞIN KATILDI!'));
  }

  Future<void> _add() async {
    final name = TextEditingController();
    String? err;
    var busy = false;
    await showPixelSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EmuColors.panel,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(L('Arkadaş ekle'), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 6),
              Text(
                net.available
                    ? L('Arkadaşının oyundaki adını yaz. İsteği onaylayınca listende görünür.')
                    : L('Çevrimiçi bağlantı yok; ad yalnız bu telefona kaydedilir.'),
                style: const TextStyle(color: Color(0x99FFFFFF), fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: name,
                autofocus: true,
                maxLength: 18,
                textInputAction: TextInputAction.send,
                decoration: InputDecoration(
                  hintText: L('Oyundaki adı'),
                  counterText: '',
                  prefixIcon: Icon(Icons.person_search_rounded),
                ),
              ),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(err!, style: const TextStyle(color: Color(0xFFFF8A8A), fontWeight: FontWeight.w700)),
              ],
              const SizedBox(height: 16),
              PxFilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (!net.available) {
                          final e = Friends.instance.add(name.text, '');
                          if (e != null) return set(() => err = e);
                          Navigator.pop(ctx);
                          return;
                        }
                        set(() => busy = true);
                        final (ok, msg) = await net.request(name.text);
                        if (!ctx.mounted) return;
                        set(() => busy = false);
                        if (!ok) return set(() => err = msg);
                        Navigator.pop(ctx);
                        if (mounted) showEmuSnack(context, msg);
                      },
                child: Text(busy ? L('Gönderiliyor…') : (net.available ? L('İstek gönder') : L('Ekle'))),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _invite(NetFriend f) async {
    final room = roomCode;
    if (room == null) {
      await showPixelSheet<void>(
        context: context,
        backgroundColor: EmuColors.panel,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(Lf('{0} ile oyna', {'0': f.nickname}), textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                Text(
                  L('Önce "Online" ile bir oda kur. Odada "Davet et"e basınca çevrimiçi arkadaşlarını tek dokunuşla çağırabilirsin.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xB3FFFFFF), height: 1.45),
                ),
                const SizedBox(height: 14),
                _InviteButton(
                  icon: Icons.ios_share_rounded,
                  color: const Color(0xFF6E6B78),
                  label: L('Davet bağlantısını paylaş'),
                  onTap: () {
                    Navigator.pop(ctx);
                    Friends.shareOther(_text);
                  },
                ),
              ],
            ),
          ),
        ),
      );
      return;
    }
    final err = await net.invite(f, room);
    if (!mounted) return;
    showEmuSnack(context, err ?? Lf('{0} odana çağrıldı.', {'0': f.nickname}), error: err != null);
  }

  Future<void> _confirmRemove(NetFriend f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => PixelAlertDialog(
        backgroundColor: EmuColors.panel,
        title: Text(Lf('{0} silinsin mi?', {'0': f.nickname})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(L('Vazgeç'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(L('Sil'))),
        ],
      ),
    );
    if (ok == true) await net.remove(f);
  }

  Widget _label(String t) => Padding(
    padding: const EdgeInsets.only(left: 2, bottom: 10, top: 18),
    child: Text(t, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 3, color: EmuColors.gold)),
  );

  Widget _row({
    required String name,
    String? user,
    String? sub,
    bool? online,
    required List<Widget> actions,
  }) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    // Arkadaşa dokununca kartı: karakteri, seviyesi, haftalık sırası.
    onTap: user == null ? null : () => showPlayerCard(context, user: user, nickname: name),
    child: Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: online == true ? _online.withValues(alpha: 0.35) : const Color(0x1FFFFFFF)),
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              // Arkadaşın kendi seçtiği karakter (bilinmiyorsa baş harfi).
              if (user != null)
                SizedBox(width: 44, height: 44, child: CharacterAvatar(characterForUser(user), size: 44, animate: false, aura: false))
              else
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [Color(0xFFFFE08A), Color(0xFFC98E1F)]),
                  ),
                  child: Text(
                    name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                    style: const TextStyle(color: Color(0xFF1A1206), fontWeight: FontWeight.w900, fontSize: 18),
                  ),
                ),
              if (online != null)
                Positioned(
                  right: -1,
                  bottom: -1,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: online ? _online : const Color(0xFF6E6B78),
                      border: Border.all(color: _card, width: 2.5),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                if (sub != null || online != null)
                  Text(
                    sub ?? (online! ? L('Çevrimiçi · profiline bak') : L('Çevrimdışı · profiline bak')),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: online == true ? _online : const Color(0x80FFFFFF),
                    ),
                  ),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    ),
  );

  Widget _empty() => Container(
    padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 24),
    decoration: BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0x1FFFFFFF)),
    ),
    child: Column(
      children: [
        Icon(Icons.group_rounded, size: 34, color: EmuColors.gold),
        SizedBox(height: 10),
        Text(L('Listen henüz boş'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
        SizedBox(height: 6),
        Text(
          L('Arkadaşının oyundaki adıyla istek gönder.\nOnaylayınca çevrimiçi olup olmadığını görürsün.'),
          textAlign: TextAlign.center,
          style: TextStyle(color: Color(0x8CFFFFFF), height: 1.45, fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );

  List<Widget> _netList() {
    final me = net.myName;
    return [
      Container(
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: net.nameTaken ? const Color(0xFFFF6B6B) : const Color(0x1FFFFFFF)),
        ),
        child: Row(
          children: [
            const Icon(Icons.badge_rounded, color: EmuColors.gold, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                me.length < 2
                    ? L('Arkadaşların seni bulsun diye adını yaz.')
                    : net.nameTaken
                    ? Lf('"{0}" adını başka bir oyuncu kullanıyor. Arkadaşların seni bulsun diye başka bir ad seç.', {'0': me})
                    : Lf('Arkadaşların seni "{0}" adıyla bulur.', {'0': me}),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, height: 1.35),
              ),
            ),
            TextButton(
              onPressed: () async {
                await showNameSheet(context);
                await net.refresh();
              },
              child: Text(me.length < 2 ? L('Yaz') : L('Değiştir')),
            ),
          ],
        ),
      ),
      if (net.invites.isNotEmpty) ...[
        _label(L('ODA DAVETLERİ')),
        for (final i in net.invites)
          _row(
            name: i.nickname,
            sub: Lf('Seni {0} odasına çağırıyor', {'0': i.room}),
            actions: [
              _SmallGold(
                label: L('Katıl'),
                onTap: () {
                  net.dismiss(i);
                  InviteLinks.pendingCode.value = i.room;
                },
              ),
              IconButton(
                tooltip: L('Reddet'),
                onPressed: () => net.dismiss(i),
                icon: const Icon(Icons.close_rounded, size: 20, color: Color(0x66FFFFFF)),
              ),
            ],
          ),
      ],
      // Arkadaşların seçtiği karakterler sunucudan alınır.
      if (net.friends.any((f) => !remoteCharacters.containsKey(f.user)))
        ...(() {
          OnlineSession.fetchCharacters([for (final f in net.friends) f.user]).then((ch) {
            if (ch && mounted) setState(() {});
          });
          return const <Widget>[];
        })(),
      if (net.incoming.isNotEmpty) ...[
        _label(Lf('GELEN İSTEKLER · {0}', {'0': net.incoming.length})),
        for (final f in net.incoming)
          _row(
            name: f.nickname,
            sub: L('Arkadaşın olmak istiyor'),
            actions: [
              _SmallGold(label: L('Onayla'), onTap: () => net.respond(f, true)),
              IconButton(
                tooltip: L('Reddet'),
                onPressed: () => net.respond(f, false),
                icon: const Icon(Icons.close_rounded, size: 20, color: Color(0x66FFFFFF)),
              ),
            ],
          ),
      ],
      _label(net.friends.isEmpty
          ? L('ARKADAŞ LİSTEN')
          : Lf('ARKADAŞ LİSTEN · {0}/{1} ÇEVRİMİÇİ', {'0': net.friends.where((f) => f.online).length, '1': net.friends.length})),
      if (net.friends.isEmpty && !net.loading) _empty(),
      for (final f in net.friends)
        _row(
          name: f.nickname,
          user: f.user,
          online: f.online,
          actions: [
            Opacity(
              opacity: f.online ? 1 : 0.35,
              child: _SmallGold(
                label: L('Davet et'),
                onTap: () => f.online
                    ? _invite(f)
                    : showEmuSnack(context, Lf('{0} şu an çevrimdışı. Çevrimiçi olunca davet edebilirsin.', {'0': f.nickname})),
              ),
            ),
            IconButton(
              tooltip: L('Sil'),
              onPressed: () => _confirmRemove(f),
              icon: const Icon(Icons.close_rounded, size: 20, color: Color(0x66FFFFFF)),
            ),
          ],
        ),
      if (net.outgoing.isNotEmpty) ...[
        _label(L('BEKLEYEN İSTEKLERİN')),
        for (final f in net.outgoing)
          _row(
            name: f.nickname,
            sub: L('Onay bekleniyor'),
            actions: [
              TextButton(onPressed: () => net.remove(f), child: Text(L('İptal'))),
            ],
          ),
      ],
      if (net.error != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(net.error!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFF8A8A))),
        ),
    ];
  }

  List<Widget> _localList() {
    final list = Friends.instance.all;
    return [
      _label(list.isEmpty ? L('ARKADAŞ LİSTEN') : Lf('ARKADAŞ LİSTEN · {0}', {'0': list.length})),
      if (list.isEmpty) _empty(),
      for (final f in list)
        _row(
          name: f.name,
          actions: [
            _SmallGold(label: L('Davet et'), onTap: () => Friends.shareOther(_text)),
            IconButton(
              tooltip: L('Sil'),
              onPressed: () => Friends.instance.remove(f),
              icon: const Icon(Icons.close_rounded, size: 20, color: Color(0x66FFFFFF)),
            ),
          ],
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([Friends.instance, net]),
    builder: (context, _) {
      final bottom = MediaQuery.paddingOf(context).bottom;
      return Scaffold(
        backgroundColor: const Color(0xFF0B0A0F),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0B0A0F),
          surfaceTintColor: Colors.transparent,
          title: Text(
            roomCode == null ? L('ARKADAŞLAR') : L('ODAYA DAVET ET'),
            style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3, fontSize: 18),
          ),
          centerTitle: true,
          actions: [
            if (net.available)
              IconButton(tooltip: L('Yenile'), onPressed: net.refresh, icon: const Icon(Icons.refresh_rounded)),
          ],
        ),
        bottomNavigationBar: Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + bottom),
          child: _GoldButton(icon: Icons.person_add_alt_1_rounded, label: L('Arkadaş ekle'), onTap: _add),
        ),
        body: RefreshIndicator(
          onRefresh: net.refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
            children: [
              _InviteHero(roomCode: roomCode, onShare: () => Friends.shareOther(_text)),
              if (roomCode == null) const _ReferralCard(),
              const SizedBox(height: 14),
              const _ClanCard(),
              ...(net.available ? _netList() : _localList()),
            ],
          ),
        ),
      );
    },
  );
}

/// Üstteki davet kartı: kısa başlık ve paylaş düğmesi.
class _InviteHero extends StatelessWidget {
  const _InviteHero({required this.roomCode, required this.onShare});
  final String? roomCode;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF2B2140), Color(0xFF16121F)],
      ),
      border: Border.all(color: const Color(0x337F6BFF)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: const Color(0x337F6BFF), borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.sports_esports_rounded, color: Color(0xFFB9AEFF)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    roomCode == null ? L('Arkadaşlarını oyuna çağır') : L('Odana arkadaş çağır'),
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    roomCode == null ? L('Davet linki tek dokunuşla gider') : 'Oda kodu: $roomCode',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: roomCode == null ? const Color(0x99FFFFFF) : EmuColors.gold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _InviteButton(
          icon: Icons.ios_share_rounded,
          color: const Color(0x26FFFFFF),
          label: L('Davet bağlantısını paylaş'),
          onTap: onShare,
        ),
      ],
    ),
  );
}

/// Davet ödülü: kendi kodun ve arkadaşının kodunu girme düğmesi.
/// Kod sunucudan gelmediyse hiç görünmez.
class _ReferralCard extends StatelessWidget {
  const _ReferralCard();

  Future<void> _enter(BuildContext context) async {
    var text = '';
    final code = await showDialog<String>(
      context: context,
      builder: (c) => PixelAlertDialog(
        title: Text(L('Davet kodu'), style: const TextStyle(fontWeight: FontWeight.w900)),
        content: TextField(
          autofocus: true,
          maxLength: 7,
          textCapitalization: TextCapitalization.characters,
          style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3, fontSize: 20),
          decoration: InputDecoration(hintText: L('Arkadaşının kodu'), counterText: ''),
          onChanged: (v) => text = v,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(L('Vazgeç'))),
          FilledButton(onPressed: () => Navigator.pop(c, text), child: Text(L('Kullan'))),
        ],
      ),
    );
    if (code == null || code.trim().isEmpty) return;
    final err = await Referral.instance.use(code);
    if (!context.mounted) return;
    if (err != null) return showEmuSnack(context, err);
    showRewardBurst(context, sprite: 'gem', text: '+${Referral.gems}', title: L('HOŞ GELDİN!'));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Referral.instance,
    builder: (context, _) {
      final r = Referral.instance;
      final code = r.code;
      if (code == null) return const SizedBox.shrink();
      return Container(
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0x33000000),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: EmuColors.gold.withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Sprite('gem', size: 28, cells: 16, shadow: false),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    Lf('Arkadaşın kodunu girsin, ikiniz de {0} elmas alın', {'0': Referral.gems}),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SelectableText(
              code,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 5, color: EmuColors.gold),
            ),
            if (r.joined > 0)
              Text(
                Lf('{0} arkadaşın katıldı', {'0': r.joined}),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0x99FFFFFF)),
              ),
            if (!r.used) TextButton(onPressed: () => _enter(context), child: Text(L('Davet kodun mu var? Gir'))),
          ],
        ),
      );
    },
  );
}

class _GoldButton extends StatelessWidget {
  const _GoldButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: Ink(
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(colors: [Color(0xFFFFE08A), Color(0xFFE6B53A), Color(0xFFC98E1F)]),
        boxShadow: const [BoxShadow(color: Color(0x55E6B53A), blurRadius: 18, spreadRadius: -6, offset: Offset(0, 6))],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: const Color(0xFF1A1206)),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF1A1206))),
          ],
        ),
      ),
    ),
  );
}

class _SmallGold extends StatelessWidget {
  const _SmallGold({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(colors: [Color(0xFFFFE08A), Color(0xFFC98E1F)]),
      ),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: Color(0xFF1A1206))),
    ),
  );
}

class _InviteButton extends StatelessWidget {
  const _InviteButton({required this.icon, required this.color, required this.label, required this.onTap});
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: color,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Klan girişi: kilitliyse kaç maç kaldığını, klandaysa rütbeyi gösterir.
class _ClanCard extends StatelessWidget {
  const _ClanCard();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([Clan.instance, Wallet.instance]),
    builder: (context, _) {
      final c = Clan.instance;
      final sub = !c.unlocked
          ? Lf('{0} maç sonra açılır', {'0': Clan.unlockGames - c.gamesPlayed})
          : c.inClan
          ? '[${c.tag}] ${c.name} · ${c.rank.title}'
          : Lf('Klan kur ({0} ◆) ya da koda katıl', {'0': Clan.createPrice});
      return GestureDetector(
        onTap: () => showClan(context),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          decoration: BoxDecoration(
            color: const Color(0xFF16151C),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0x55E6B53A)),
          ),
          child: Row(
            children: [
              ClanBadge(color: c.inClan ? c.color : const Color(0xFFE6B53A), sprite: c.unlocked ? (c.inClan ? c.badge : 'crown') : 'lock', size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(L('KLAN'), style: TextStyle(fontFamily: pixelFont, fontSize: 18, color: EmuColors.gold, letterSpacing: 2)),
                    Text(sub, style: const TextStyle(fontSize: 12.5, color: Color(0xAAFFFFFF), fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white54),
            ],
          ),
        ),
      );
    },
  );
}
