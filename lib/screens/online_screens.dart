import '../widgets/pixel_dialog.dart';
import '../l10n/lang.dart';
import '../onboarding/coach.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import '../widgets/game_tutorial.dart' show PixelCloseButton;
import '../app/music.dart';

import '../widgets/common.dart';
import '../widgets/character_avatar.dart';
import '../widgets/match_start_scene.dart';
import '../widgets/pearl.dart';
import '../widgets/sprites.dart';

import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/theme.dart';
import '../core/wallet.dart';
import '../core/history.dart';
import '../core/catalog.dart';
import '../modes/play_mode.dart';
import '../online/app_update.dart';
import '../online/backend.dart';
import '../online/invite_links.dart';
import '../online/moderation.dart';
import '../social/friend_net.dart';
import '../online/online_session.dart';
import 'auction_screen.dart';
import 'friends_screen.dart';
import '../widgets/toast.dart';

/// Kısa oda koduyla katılma.
/// Oda: kod, oyuncular, hazır durumu, kategori ve mod.
class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key, required this.catalog, required this.roomId});
  final Catalog catalog;
  final String roomId;

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> with MusicScreen<LobbyScreen> {
  @override
  MusicTrack get musicTrack => MusicTrack.lobby;

  final _b = Backend.instance;
  Map<String, dynamic>? _room;
  RealtimeChannel? _ch;
  Timer? _poll;
  bool _busy = false;
  bool _entered = false;
  String? _error;
  final _scroll = ScrollController();
  final _codeKey = GlobalKey();
  final _catKey = GlobalKey();
  final _playersKey = GlobalKey();
  final _readyKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // Kendi karakterini bildir: odadakiler seni seçtiğin karakterle görsün.
    OnlineSession.pushCosmetics();
    _refresh();
    _ch = _b.client
        .channel('room:${widget.roomId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'emu_aa',
          table: 'rooms',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'id', value: widget.roomId),
          callback: (_) => _refresh(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'emu_aa',
          table: 'room_players',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'room_id', value: widget.roomId),
          callback: (_) => _refresh(),
        )
        .subscribe();
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => _refresh());
  }

  String? _charIds;
  DateTime _charAt = DateTime(2000);

  Future<void> _refresh() async {
    try {
      final r = await _b.rpc('get_room', {'p_room': widget.roomId});
      if (!mounted) return;
      if (_wasKicked(r)) return;
      final before = (_room?['players'] as List?)?.length;
      final now = (r['players'] as List?)?.length ?? 0;
      setState(() {
        _room = r;
        _error = null;
      });
      // Oyuncular değişince herkesin seçtiği karakter sunucudan alınır.
      final users = [for (final p in (r['players'] as List? ?? const [])) '${(p as Map)['user']}'];
      final ids = users.join(',');
      // Karakteri henüz gelmeyen (yeni giren) oyuncu varsa tekrar sorulur.
      final missing = users.any((u) => u != _b.userId && !remoteCharacters.containsKey(u));
      final now0 = DateTime.now();
      if (ids != _charIds || missing && now0.difference(_charAt) > const Duration(seconds: 8)) {
        _charIds = ids;
        _charAt = now0;
        if (await OnlineSession.fetchRoomCharacters(r['id'] as String? ?? widget.roomId) && mounted) setState(() {});
      }
      // Odaya biri girince oda sahibi fark etsin: ekran aşağı (oyuncular ve
      // başlat düğmesine) kayar ve kısa bir bildirim çıkar.
      if (before != null && now > before) {
        final players = (r['players'] as List).cast<Map>();
        final name = players.last['nickname']?.toString() ?? L('Bir oyuncu');
        ScaffoldMessenger.maybeOf(context)
          ?..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(Lf('{0} odaya katıldı!', {'0': name})), duration: const Duration(seconds: 3)));
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) {
            _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 600), curve: Curves.easeOutCubic);
          }
        });
      }
      if (r['status'] == 'playing' && r['matchId'] != null) _enterMatch(r['matchId'] as String);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  /// Oda sahibi bu oyuncuyu çıkardıysa lobiden çıkılır.
  bool _seenSelf = false;
  bool _wasKicked(Map<String, dynamic> r) {
    final inRoom = (r['players'] as List? ?? const []).any((p) => (p as Map)['user'] == _b.userId);
    if (inRoom) _seenSelf = true;
    if (!_seenSelf || inRoom || r['status'] != 'lobby' || _entered) return false;
    _entered = true; // ayrılma çağrısı yapılmasın
    ScaffoldMessenger.of(context).showSnackBar(emuSnack(L('Oda sahibi seni odadan çıkardı.')));
    Navigator.of(context).pop();
    return true;
  }

  Future<void> _enterMatch(String id) async {
    if (_entered) return;
    _entered = true;
    final session = OnlineSession(catalog: widget.catalog, matchId: id);
    final players = [for (final p in (_room?['players'] as List? ?? const [])) (p as Map).cast<String, dynamic>()];
    final me = _b.userId;
    final chars = seatCharacters([for (final p in players) (name: '${p['user'] ?? p['nickname']}', me: p['user'] == me)]);
    // Bağlanırken "MAÇ BAŞLIYOR" sahnesi: herkes gökyüzünde süzülür.
    await showMatchStart(
      context,
      [
        for (var i = 0; i < players.length; i++)
          (
            character: chars[i],
            name: players[i]['user'] == me ? L('Sen') : Blocklist.display(players[i]['user'] as String?, players[i]['nickname'] as String),
            color: EmuColors.players[i % EmuColors.players.length],
          ),
      ],
      wait: session.connect(),
    );
    if (!mounted) return;
    if (session.needsUpdate) {
      session.dispose();
      await AppUpdate.required(context);
      if (mounted) Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => AuctionScreen(session: session, isLocal: false)));
  }

  Future<void> _call(String fn, Map<String, dynamic> p) async {
    setState(() => _busy = true);
    try {
      final r = await _b.rpc(fn, p);
      if (fn == 'start_match') {
        await _enterMatch(r['id'] as String);
      } else {
        if (r.isNotEmpty) setState(() => _room = r);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(emuSnack(friendlyError(e)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _ch?.unsubscribe();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = _room;
    if (r == null) {
      return Scaffold(
        appBar: AppBar(title: Text(L('Oda'))),
        body: Center(child: _error == null ? const CircularProgressIndicator() : Text(_error!)),
      );
    }
    final me = _b.userId;
    final isHost = r['host'] == me;
    final players = (r['players'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final mine = players.firstWhere((p) => p['user'] == me, orElse: () => {});
    final cat = widget.catalog.category(r['categoryId'] as String);
    final allReady = players.where((p) => p['user'] != r['host']).every((p) => p['ready'] == true);
    final canStart = isHost && players.length >= 2 && allReady;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !_entered) _b.rpc('leave_room', {'p_room': widget.roomId}).catchError((_) => <String, dynamic>{});
      },
      child: Stack(
        children: [
          Positioned.fill(
            child: Scaffold(
              appBar: AppBar(title: Text(L('Oda'))),
              // Hazır ol / Başlat her zaman ekranın altında, büyük ve görünür.
              bottomNavigationBar: _ReadyBar(
                key: _readyKey,
                isHost: isHost,
                ready: mine['ready'] == true,
                busy: _busy,
                label: isHost
                    ? (players.length < 2 ? L('En az 2 oyuncu gerekli') : (allReady ? L('MAÇI BAŞLAT') : L('Herkesin hazır olması bekleniyor')))
                    : (mine['ready'] == true ? L('HAZIRSIN ✓  (geri al)') : L('HAZIR OL')),
                onTap: isHost ? (canStart ? () => _call('start_match', {'p_room': widget.roomId}) : null) : () => _call('set_ready', {'p_room': widget.roomId, 'p_ready': mine['ready'] != true}),
              ),
              body: Stack(
                children: [
                  Positioned.fill(
                    child: TexturedSurface(
                      theme: GroupTheme.forGroup(cat?.group ?? ''),
                      child: SafeArea(
                        top: false,
                        child: ListView(
                          controller: _scroll,
                          padding: const EdgeInsets.all(16),
                          children: [
                            // Lobi: önce odadakiler yan yana; kod yalnız oda boşken görünür.
                            _RoomHeader(
                              key: _catKey,
                              title: cat?.title ?? '—',
                              sprite: cat == null ? 'star' : spriteForCategory(cat.id, cat.arena),
                              mystery: r['mode'] == 'mystery',
                              buildStyle: r['style'] == 'build',
                              onEdit: isHost ? () => _editSettings(r) : null,
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Text(
                                  L('LOBİ'),
                                  style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, color: EmuColors.gold),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${players.length}/${r['maxPlayers'] ?? 4}',
                                  style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xB3FFFFFF)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            _LobbySeats(
                              key: _playersKey,
                              players: players,
                              max: (r['maxPlayers'] as num?)?.toInt() ?? 4,
                              host: r['host'] as String?,
                              me: me,
                              onInvite: () => _invite(r['code'] as String),
                              onTap: (i) => showLobbyPlayer(
                                context,
                                roomId: widget.roomId,
                                user: players[i]['user'] as String?,
                                nickname: players[i]['nickname'] as String,
                                color: EmuColors.players[i],
                                me: players[i]['user'] == me,
                                canKick: isHost,
                                onChanged: _refresh,
                              ),
                              onReport: (i) => showPlayerActions(
                                context,
                                roomId: widget.roomId,
                                user: players[i]['user'] as String,
                                nickname: players[i]['nickname'] as String,
                                canKick: isHost,
                                onChanged: _refresh,
                              ),
                            ),
                            const SizedBox(height: 16),
                            if (players.length < 2)
                              Container(
                                key: _codeKey,
                                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                                decoration: BoxDecoration(
                                  gradient: EmuColors.bordoGradient,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: const Color(0x55FFD86B)),
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      L('ODA KODU'),
                                      style: TextStyle(color: EmuColors.bordoSheen, letterSpacing: 1.2, fontWeight: FontWeight.w800, fontSize: 12),
                                    ),
                                    const SizedBox(height: 4),
                                    GestureDetector(
                                      onTap: () {
                                        Clipboard.setData(ClipboardData(text: r['code'] as String));
                                        ScaffoldMessenger.of(context).showSnackBar(emuSnack(L('Oda kodu kopyalandı')));
                                      },
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            r['code'] as String,
                                            style: const TextStyle(fontSize: 34, letterSpacing: 7, fontWeight: FontWeight.w900, color: EmuColors.gold),
                                          ),
                                          const SizedBox(width: 8),
                                          PixelIcon(Icons.copy_rounded, size: 20, color: EmuColors.grey),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: FilledButton.icon(
                                            onPressed: () => _invite(r['code'] as String),
                                            icon: const PixelIcon(Icons.ios_share_rounded, size: 18),
                                            label: FittedBox(child: Text(L('Davet et'))),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: FilledButton.icon(
                                            onPressed: () => showFriends(context, roomCode: r['code'] as String),
                                            icon: const PixelIcon(Icons.group_add_rounded, size: 18),
                                            label: FittedBox(child: Text(L('Arkadaşlarım'))),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              )
                            else
                              SizedBox(key: _codeKey),
                            if (isHost && r['fillAt'] == null) ...[
                              const SizedBox(height: 8),
                              Card(
                                color: EmuColors.panel,
                                child: SwitchListTile(
                                  value: r['isPublic'] == true,
                                  onChanged: _busy ? null : (v) => _call('set_room_public', {'p_room': widget.roomId, 'p_public': v}),
                                  title: Text(L('Herkese açık oda')),
                                  subtitle: Text(L('Açıksa "Rastgele rakip bul" diyenler de bu odaya katılabilir.')),
                                ),
                              ),
                            ],
                            const SizedBox(height: 90),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Oda tanıtımı: her kutu ilgili bölgeyi gösterir (kod, kategori, oyuncular, hazır düğmesi).
          Positioned.fill(
            child: CoachTour(
              id: 'lobby_tour',
              title: L('NASIL OYNANIR?'),
              steps: [
                CoachStep(_codeKey, L('Arkadaşlarını bu kodla odaya çağır ya da davet et. En az 2 kişi olunca maç başlayabilir.')),
                CoachStep(_catKey, L('Maçta bu kategoriden ürünler sırayla açık artırmaya çıkar. Herkes 20 EMU ile başlar ve 5 ürün toplar; yalnız kazanan öder.')),
                CoachStep(_playersKey, L('Odadakiler burada. Birine dokun: profilini gör ya da arkadaş olarak ekle.')),
                CoachStep(_readyKey, L('Hazır olunca buna bas. Kadrolar dolunca yapay zekâ hakem puanlar, sonra kadronla maça çıkarsın.')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _invite(String code) => SharePlus.instance.share(ShareParams(text: InviteLinks.shareText(code), subject: L('Emu Açık Artırma daveti')));

  Future<void> _editSettings(Map<String, dynamic> r) async {
    String cat = r['categoryId'] as String;
    final build0 = r['style'] == 'build';
    final mystery0 = r['mode'] == 'mystery';
    var mode = build0 ? (mystery0 ? PlayMode.mystery : PlayMode.normal) : (mystery0 ? PlayMode.tableMystery : PlayMode.table);
    var query = '';
    final ok = await showPixelSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFF14111C),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          final q = query.trim().toLowerCase();
          final list = [
            for (final c in widget.catalog.categories)
              if (q.isEmpty || c.title.toLowerCase().contains(q) || L(c.group).toLowerCase().contains(q)) c,
          ];
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(ctx).height * 0.85,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    L('ODA AYARLARI'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 2, color: EmuColors.gold),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        for (final row in const [
                          [PlayMode.table, PlayMode.tableMystery],
                          [PlayMode.normal, PlayMode.mystery],
                        ]) ...[
                          if (row.first == PlayMode.normal) const SizedBox(height: 8),
                          Row(
                            children: [
                              for (final m in row) ...[
                                if (m != row.first) const SizedBox(width: 8),
                                Expanded(
                                  child: _ModeChoice(mode: m, selected: mode == m, onTap: () => set(() => mode = m)),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      onChanged: (v) => set(() => query = v),
                      decoration: InputDecoration(
                        hintText: L('Kategori ara'),
                        prefixIcon: const Icon(Icons.search_rounded),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      itemCount: list.length,
                      itemBuilder: (_, k) {
                        final c = list[k];
                        final on = c.id == cat;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => set(() => cat = c.id),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                color: on ? const Color(0xFF3A2D62) : const Color(0xFF221C33),
                                border: Border.all(color: on ? EmuColors.gold : const Color(0x22FFFFFF), width: on ? 2 : 1),
                              ),
                              child: Row(
                                children: [
                                  Sprite(spriteForCategory(c.id, c.arena), size: 34, cells: 20, shadow: false),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          c.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                                        ),
                                        Text(
                                          L(c.group),
                                          style: TextStyle(color: EmuColors.grey, fontSize: 12, fontWeight: FontWeight.w700),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (on) const PixelIcon(Icons.check_circle_rounded, color: EmuColors.gold),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: SizedBox(
                      height: 52,
                      child: PxFilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: EmuColors.gold,
                          foregroundColor: const Color(0xFF2A1E08),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(L('KAYDET'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, letterSpacing: 1)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (ok == true) {
      await _call('update_room', {'p_room': widget.roomId, 'p_category': cat, 'p_mode': mode.isMystery ? 'mystery' : 'normal'});
      final build = !mode.isList;
      if (build != build0) await _call('set_room_style', {'p_room': widget.roomId, 'p_style': build ? 'build' : 'list'});
    }
  }
}

/// Oda ayarlarında mod kartı (NORMAL / GİZEMLİ / KUR VE OYNA / GİZEMLİ KUR VE OYNA).
class _ModeChoice extends StatelessWidget {
  const _ModeChoice({required this.mode, required this.selected, required this.onTap});
  final PlayMode mode;
  final bool selected;
  bool get mystery => mode.isMystery;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      height: 84,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: mystery ? const [Color(0xFF5B3A9A), Color(0xFF241446)] : const [Color(0xFF2E6B3A), Color(0xFF12301A)]),
        border: Border.all(color: selected ? EmuColors.gold : const Color(0x22FFFFFF), width: selected ? 2.4 : 1),
        boxShadow: selected ? [BoxShadow(color: EmuColors.gold.withValues(alpha: 0.3), blurRadius: 12)] : null,
      ),
      child: Row(
        children: [
          Sprite(mystery ? 'mystery' : (mode.isList ? 'eye' : 'grid'), size: 34, cells: 20, shadow: false),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(mode.label, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
                ),
                Text(
                  mode.isList ? (mystery ? L('Yalnız ipucu görünür') : L('Seçenekler açık')) : (mystery ? L('Kadro kur · yalnız ipucu') : L('Kadro kur ve maça çık')),
                  maxLines: 2,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xCCFFFFFF)),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Lobi koltukları: odadakiler karakterleriyle yan yana; boş koltuğa dokununca davet.
class _LobbySeats extends StatelessWidget {
  const _LobbySeats({super.key, required this.players, required this.max, required this.host, required this.me, required this.onInvite, required this.onTap, required this.onReport});
  final List<Map<String, dynamic>> players;
  final int max;
  final String? host, me;
  final VoidCallback onInvite;
  final void Function(int) onTap, onReport;

  @override
  Widget build(BuildContext context) {
    final chars = seatCharacters([for (final p in players) (name: '${p['user'] ?? p['nickname']}', me: p['user'] == me)]);
    final n = max.clamp(players.length, 6);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < n; i++) ...[if (i > 0) const SizedBox(width: 6), Expanded(child: i < players.length ? _seat(i, chars[i]) : _empty())],
      ],
    );
  }

  Widget _seat(int i, EmuCharacter ch) {
    final p = players[i];
    final isHost = p['user'] == host;
    final ready = isHost || p['ready'] == true;
    final color = EmuColors.players[i % EmuColors.players.length];
    final name = Blocklist.display(p['user'] as String?, p['nickname'] as String);
    return GestureDetector(
      onTap: () => onTap(i),
      onLongPress: p['user'] != me && p['user'] != null ? () => onReport(i) : null,
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color.withValues(alpha: 0.45), const Color(0xFF1A1526)]),
          border: Border.all(color: ready ? EmuColors.gold : color.withValues(alpha: 0.6), width: ready ? 2 : 1.2),
        ),
        child: Column(
          children: [
            SizedBox(height: 18, child: isHost ? const Sprite('crown', size: 18, cells: 16, shadow: false) : null),
            // Hazır olan oyuncu havada süzülür (kollar açık, uçuş pozu).
            CharacterAvatar(ch, size: 58, aura: false, fly: ready),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(p['user'] == me ? L('Sen') : name, maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: ready ? EmuColors.gold : const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(10)),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  isHost ? L('Oda sahibi') : (ready ? L('Hazır') : L('Bekliyor')),
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: ready ? const Color(0xFF2A1E08) : Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty() => GestureDetector(
    onTap: onInvite,
    child: Container(
      height: 138,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: const Color(0x22000000),
        border: Border.all(color: const Color(0x33FFFFFF), width: 1.2),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0x55FFFFFF), width: 2),
            ),
            child: const Icon(Icons.add_rounded, color: Color(0x88FFFFFF)),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              L('Davet et'),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0x88FFFFFF)),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Odanın kategorisi ve modu: büyük, ortalı, görselli. Mod rozeti kurulumdaki
/// Normal/Gizemli kartlarıyla aynı görünümdedir.
class _RoomHeader extends StatelessWidget {
  const _RoomHeader({super.key, required this.title, required this.sprite, required this.mystery, this.buildStyle = false, this.onEdit});
  final String title;
  final String sprite;
  final bool mystery, buildStyle;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(20),
    onTap: onEdit,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          SizedBox.square(
            dimension: 76,
            child: Pearl(
              pal: Pal.goldBand,
              radius: 22,
              shadowAlpha: 0.45,
              shadowBlur: 14,
              shadowY: 6,
              child: Center(child: Sprite(sprite, size: 50, cells: 20, shadow: false)),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, height: 1.1),
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
                  decoration: BoxDecoration(
                    color: const Color(0x33FFFFFF),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: EmuColors.bordoSheen.withValues(alpha: 0.9), width: 1.4),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox.square(
                        dimension: 36,
                        child: Pearl(
                          pal: Pal.redBand,
                          radius: 11,
                          shadowAlpha: 0.45,
                          shadowBlur: 8,
                          shadowY: 3,
                          child: Center(child: Sprite(mystery ? 'mystery' : 'eye', size: 24, cells: 20, shadow: false)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(buildStyle ? (mystery ? L('Gizemli kur ve oyna') : L('Kur ve oyna')) : (mystery ? L('Gizemli mod') : L('Normal mod')), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          Text(buildStyle ? L('Kadronu kur, uyum ve maç sayılır.') : (mystery ? L('İpucunu gör, sürprize teklif ver.') : L('Seçeneği gör, teklif ver.')), style: const TextStyle(color: Color(0xB8F2F0F7), fontSize: 12)),
                        ],
                      ),
                    ],
                  ),
                ),
                if (onEdit != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(color: EmuColors.gold, borderRadius: BorderRadius.circular(12)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const PixelIcon(Icons.tune_rounded, size: 16, color: Color(0xFF2A1E08)),
                        const SizedBox(width: 4),
                        Text(
                          L('DEĞİŞTİR'),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF2A1E08)),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// "Rastgele rakip bul": sunucu oyuncuyu bekleyen bir herkese açık odaya
/// koyar ya da yenisini açar. Süre dolunca boş koltuklar botlarla dolar.
class QuickMatchScreen extends StatefulWidget {
  const QuickMatchScreen({super.key, required this.catalog, required this.nickname, required this.mystery, this.size});
  final Catalog catalog;
  final String nickname;
  final bool mystery;

  /// Oda boyutu (2-4); null: rastgele, yeri olan herhangi bir oda.
  final int? size;

  @override
  State<QuickMatchScreen> createState() => _QuickMatchScreenState();
}

class _QuickMatchScreenState extends State<QuickMatchScreen> with MusicScreen<QuickMatchScreen> {
  @override
  MusicTrack get musicTrack => MusicTrack.lobby;

  final _b = Backend.instance;
  Map<String, dynamic>? _room;
  Timer? _poll;
  Timer? _clock;
  bool _entered = false;
  Timer? _retry;
  final _since = DateTime.now();
  Duration _offset = Duration.zero;

  @override
  void initState() {
    super.initState();
    _start();
    _clock = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _start() async {
    try {
      await _b.ensureSession();
      await OnlineSession.pushCosmetics();
      final args = {'p_nickname': widget.nickname, 'p_mode': widget.mystery ? 'mystery' : 'normal'};
      Map<String, dynamic> r;
      try {
        r = await _b.rpc('quick_match', {...args, 'p_size': widget.size});
      } catch (_) {
        // Sunucu henüz oda boyutunu tanımıyorsa eski (rastgele) eşleşme.
        r = await _b.rpc('quick_match', args);
      }
      _accept(r);
      _poll = Timer.periodic(const Duration(seconds: 2), (_) => _tick());
    } catch (_) {
      // Hata gösterilmez: arama sürer, birkaç saniye sonra yeniden denenir.
      if (mounted) _retry = Timer(const Duration(seconds: 3), _start);
    }
  }

  Future<void> _tick() async {
    final id = _room?['id'];
    if (id == null || _entered) return;
    try {
      _accept(await _b.rpc('poll_quick', {'p_room': id}));
    } catch (e) {
      debugPrint('online_screens: $e');
    }
  }

  void _accept(Map<String, dynamic> r) {
    if (!mounted) return;
    final now = r['serverNow'] as String?;
    if (now != null) _offset = DateTime.parse(now).difference(DateTime.now());
    setState(() => _room = r);
    // Gelen rakiplerin gerçek karakterleri (eksik olan varsa sorulur).
    final missing = (r['players'] as List? ?? const []).any((p) {
      final u = (p as Map)['user'] as String?;
      return u != null && u != _b.userId && p['bot'] != true && !remoteCharacters.containsKey(u);
    });
    if (missing && DateTime.now().difference(_charAt) > const Duration(seconds: 4)) {
      _charAt = DateTime.now();
      OnlineSession.fetchRoomCharacters(r['id'] as String?).then((ch) {
        if (ch && mounted) setState(() {});
      });
    }
    final m = r['matchId'] as String?;
    if (r['status'] == 'playing' && m != null) _enter(m);
  }

  DateTime _charAt = DateTime(2000);

  Future<void> _enter(String id) async {
    if (_entered) return;
    _entered = true;
    _poll?.cancel();
    _retry?.cancel();
    Wallet.instance.spendToken(); // jeton yalnızca eşleşince harcanır
    final session = OnlineSession(catalog: widget.catalog, matchId: id);
    final me = _b.userId;
    final ps = [for (final p in (_room?['players'] as List? ?? const [])) (p as Map).cast<String, dynamic>()];
    final chars = seatCharacters([for (final p in ps) (name: '${p['user'] ?? p['nickname']}', me: p['user'] == me)]);
    await showMatchStart(
      context,
      [
        for (var i = 0; i < ps.length; i++)
          (
            character: chars[i],
            name: ps[i]['user'] == me ? L('Sen') : Blocklist.display(ps[i]['user'] as String?, ps[i]['nickname'] as String),
            color: EmuColors.players[i % EmuColors.players.length],
          ),
      ],
      wait: session.connect(),
    );
    if (!mounted) return;
    if (session.needsUpdate) {
      session.dispose();
      await AppUpdate.required(context);
      if (mounted) Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => AuctionScreen(session: session, isLocal: false)));
  }

  /// Oyuncu kartı: ad, rütbe (ünvan), seviye ve Pro.
  Future<void> _showCard(int i, Map<String, dynamic> p) async {
    final user = p['user'] as String?;
    final name = Blocklist.display(user, p['nickname'] as String);
    final me = user != null && user == _b.userId;
    final cards = _b.rpc('room_cards', {'p_room': _room?['id']}).then((r) {
      for (final c in (r['cards'] as List? ?? const [])) {
        if ((c as Map)['user'] == user) return Map<String, dynamic>.from(c);
      }
      return <String, dynamic>{};
    });
    await showPixelSheet<void>(
      context: context,
      backgroundColor: EmuColors.panel,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: FutureBuilder<Map<String, dynamic>>(
            future: cards,
            builder: (ctx, snap) {
              final c = snap.data;
              // Kendi kartın cihazdaki geçmişten anında hesaplanır.
              final level = me ? PlayerRank.level() : (c?['rank'] as num?)?.toInt();
              final pro = me ? Wallet.instance.pro : c?['pro'] == true;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Baş harf yerine oyuncunun seçtiği karakter.
                  CharacterAvatar(user == null ? characterForUser(name) : characterForUser(user, me: me), size: 76, aura: false),
                  const SizedBox(height: 10),
                  Text('$name${me ? L(' (sen)') : ''}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                  if (pro) ...[
                    const SizedBox(height: 4),
                    Text(
                      L('EMU PRO'),
                      style: TextStyle(color: EmuColors.gold, fontWeight: FontWeight.w900, letterSpacing: 2),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (level == null && snap.connectionState != ConnectionState.done)
                    const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(color: EmuColors.gold, strokeWidth: 3))
                  else
                    Row(
                      children: [
                        Expanded(
                          child: _CardStat(label: L('Rütbe'), value: PlayerRank.titleOf(level ?? 0)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _CardStat(label: L('Seviye'), value: '${level ?? 0}'),
                        ),
                      ],
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _poll?.cancel();
    _clock?.cancel();
    _retry?.cancel();
    final id = _room?['id'];
    if (!_entered && id != null) _b.rpc('leave_room', {'p_room': id}).catchError((_) => <String, dynamic>{});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = _room;
    final players = (r?['players'] as List? ?? const []);
    final max = (r?['maxPlayers'] as int?) ?? 4;
    final fill = r?['fillAt'] as String?;
    int? left;
    if (fill != null) {
      left = DateTime.parse(fill).difference(DateTime.now().add(_offset)).inSeconds.clamp(0, 99);
    }
    final cat = r == null ? null : widget.catalog.category(r['categoryId'] as String);
    final me = _b.userId;
    final ps = [for (final p in players) (p as Map).cast<String, dynamic>()];
    final chars = seatCharacters([for (final p in ps) (name: '${p['user'] ?? p['nickname']}', me: p['user'] == me)]);
    const sub = TextStyle(color: Colors.white, fontWeight: FontWeight.w800, shadows: [Shadow(color: Color(0x553A6AB0), offset: Offset(0, 2))]);
    // Beklerken de herkes gökyüzünde süzülür; gelen oyuncu aşağıdan uçarak girer.
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: MatchStartScene(
              lockBack: false,
              slots: max,
              onTapPlayer: (i) => _showCard(i, ps[i]),
              title: L('RAKİP ARANIYOR'),
              subtitle: r == null ? L('Bağlanılıyor…') : '${players.length}/$max${cat == null ? '' : '  ·  ${cat.title}${widget.mystery ? L(' · Gizemli') : ''}'}',
              players: [
                for (var i = 0; i < ps.length; i++)
                  (
                    character: chars[i],
                    name: ps[i]['user'] == me ? L('Sen') : Blocklist.display(ps[i]['user'] as String?, ps[i]['nickname'] as String),
                    color: EmuColors.players[i % EmuColors.players.length],
                  ),
              ],
              footer: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (left != null && left <= 0) Text(L('Maç başlıyor…'), textAlign: TextAlign.center, style: sub),
                  if (DateTime.now().difference(_since).inSeconds >= 15 && (left == null || left > 0))
                    Text(L('Daha geniş kapsamlı rakipler aranıyor'), textAlign: TextAlign.center, style: sub),
                  const SizedBox(height: 10),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF2A6AB0)),
                    onPressed: () => Navigator.pop(context),
                    child: Text(L('Vazgeç'), style: const TextStyle(fontWeight: FontWeight.w900)),
                  ),
                ],
              ),
            ),
          ),
          // Sol üst köşe; başlıkla aynı satırda.
          Positioned(
            left: 8,
            // Köşeye yakın: saat/çentik satırının hemen altı.
            top: (MediaQuery.paddingOf(context).top - 10).clamp(8.0, double.infinity),
            child: PixelCloseButton(onTap: () => Navigator.pop(context)),
          ),
        ],
      ),
    );
  }
}

class _CardStat extends StatelessWidget {
  const _CardStat({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 14),
    decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(16)),
    child: Column(
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(fontSize: 11, letterSpacing: 2, fontWeight: FontWeight.w800, color: Color(0x99FFFFFF)),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: EmuColors.gold),
        ),
      ],
    ),
  );
}

/// Odanın altındaki büyük düğme: misafirde HAZIR OL, oda sahibinde MAÇI BAŞLAT.
class _ReadyBar extends StatelessWidget {
  const _ReadyBar({super.key, required this.isHost, required this.ready, required this.busy, required this.label, required this.onTap});
  final bool isHost, ready, busy;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !busy;
    // Hazır olmayan misafir: parlak yeşil, dikkat çeker. Hazırsa sakin koyu yeşil.
    final colors = !enabled
        ? const [Color(0xFF3A3842), Color(0xFF2A2830)]
        : isHost
        ? const [Color(0xFFFFE08A), Color(0xFFD9A21F)]
        : ready
        ? const [Color(0xFF1F6B43), Color(0xFF15502F)]
        : const [Color(0xFF4BEA8F), Color(0xFF1FA85A)];
    final fg = !enabled ? const Color(0x99FFFFFF) : (isHost ? const Color(0xFF241703) : Colors.white);
    return Container(
      color: const Color(0xE60B0A0F),
      padding: EdgeInsets.fromLTRB(16, 10, 16, 12 + MediaQuery.paddingOf(context).bottom),
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 64,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
            border: Border(bottom: BorderSide(color: Colors.black.withValues(alpha: 0.35), width: 5)),
            boxShadow: enabled && !ready ? [BoxShadow(color: colors.first.withValues(alpha: 0.45), blurRadius: 22, spreadRadius: 1)] : null,
          ),
          child: busy
              ? const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3))
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      label,
                      style: TextStyle(color: fg, fontSize: 21, fontWeight: FontWeight.w900, letterSpacing: 1.5),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// Lobide oyuncuya dokununca: profil kartı (rütbe, seviye, Pro), arkadaş ekle,
/// şikâyet / engelle.
Future<void> showLobbyPlayer(
  BuildContext context, {
  required String roomId,
  required String? user,
  required String nickname,
  required Color color,
  required bool me,
  bool canKick = false,
  VoidCallback? onChanged,
}) {
  final b = Backend.instance;
  final name = Blocklist.display(user, nickname);
  final card = b
      .rpc('room_cards', {'p_room': roomId})
      .then((r) {
        for (final c in (r['cards'] as List? ?? const [])) {
          if ((c as Map)['user'] == user) return Map<String, dynamic>.from(c);
        }
        return <String, dynamic>{};
      })
      .catchError((_) => <String, dynamic>{});
  final net = FriendNet.instance;
  bool friend() => net.friends.any((f) => f.user == user) || net.outgoing.any((f) => f.user == user);
  String? note;
  var busy = false;
  return showPixelSheet<void>(
    context: context,
    backgroundColor: EmuColors.panel,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: FutureBuilder<Map<String, dynamic>>(
            future: card,
            builder: (ctx, snap) {
              final c = snap.data;
              final level = me ? PlayerRank.level() : (c?['rank'] as num?)?.toInt();
              final pro = me ? Wallet.instance.pro : c?['pro'] == true;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: CharacterAvatar(user == null ? characterForUser(name) : characterForUser(user, me: me), size: 80, aura: false),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '$name${me ? L(' (sen)') : ''}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                  ),
                  if (pro)
                    Text(
                      L('EMU PRO'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: EmuColors.gold, fontWeight: FontWeight.w900, letterSpacing: 2),
                    ),
                  const SizedBox(height: 14),
                  if (level == null && snap.connectionState != ConnectionState.done)
                    const Center(
                      child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(color: EmuColors.gold, strokeWidth: 3)),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: _CardStat(label: L('Rütbe'), value: PlayerRank.titleOf(level ?? 0)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _CardStat(label: L('Seviye'), value: '${level ?? 0}'),
                        ),
                      ],
                    ),
                  if (!me && user != null) ...[
                    const SizedBox(height: 16),
                    PxFilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: EmuColors.gold, foregroundColor: EmuColors.onGold, minimumSize: const Size.fromHeight(50)),
                      onPressed: busy || friend()
                          ? null
                          : () async {
                              set(() => busy = true);
                              final (_, msg) = await net.requestUser(user, roomId, nickname);
                              set(() {
                                busy = false;
                                note = msg;
                              });
                            },
                      icon: Icon(friend() ? Icons.check_rounded : Icons.person_add_alt_1_rounded),
                      label: Text(friend() ? L('Arkadaş listende') : (busy ? L('Gönderiliyor…') : L('Arkadaş ekle')), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                    ),
                    if (note != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          note!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    const SizedBox(height: 8),
                    PxTextButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        showPlayerActions(context, roomId: roomId, user: user, nickname: nickname, canKick: canKick, onChanged: onChanged);
                      },
                      icon: PixelIcon(Icons.flag_outlined, color: EmuColors.grey),
                      label: Text(canKick ? L('Şikâyet et / engelle / odadan çıkar') : L('Şikâyet et / engelle'), style: TextStyle(color: EmuColors.grey)),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
