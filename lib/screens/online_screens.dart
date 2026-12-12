import '../l10n/lang.dart';
import '../onboarding/coach.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../widgets/common.dart';
import '../widgets/pearl.dart';
import '../widgets/sprites.dart';

import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/theme.dart';
import '../core/wallet.dart';
import '../core/history.dart';
import '../core/catalog.dart';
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

class _LobbyScreenState extends State<LobbyScreen> {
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
    await session.connect();
    if (!mounted) return;
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute(builder: (_) => AuctionScreen(session: session, isLocal: false)));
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
          Positioned.fill(child: Scaffold(
        appBar: AppBar(title: Text(L('Oda'))),
        // Hazır ol / Başlat her zaman ekranın altında, büyük ve görünür.
        bottomNavigationBar: _ReadyBar(
          key: _readyKey,
          isHost: isHost,
          ready: mine['ready'] == true,
          busy: _busy,
          label: isHost
              ? (players.length < 2
                    ? L('En az 2 oyuncu gerekli')
                    : (allReady ? L('MAÇI BAŞLAT') : L('Herkesin hazır olması bekleniyor')))
              : (mine['ready'] == true ? L('HAZIRSIN ✓  (geri al)') : L('HAZIR OL')),
          onTap: isHost
              ? (canStart ? () => _call('start_match', {'p_room': widget.roomId}) : null)
              : () => _call('set_ready', {'p_room': widget.roomId, 'p_ready': mine['ready'] != true}),
        ),
        body: Stack(
          children: [
            Positioned.fill(child: TexturedSurface(
          theme: GroupTheme.forGroup(cat?.group ?? ''),
          child: SafeArea(
            top: false,
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  key: _codeKey,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(gradient: EmuColors.bordoGradient, borderRadius: BorderRadius.circular(22)),
                  child: Column(
                    children: [
                      Text(
                        L('ODA KODU'),
                        style: TextStyle(
                          color: EmuColors.bordoSheen,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SelectableText(
                        r['code'] as String,
                        style: const TextStyle(
                          fontSize: 40,
                          letterSpacing: 8,
                          fontWeight: FontWeight.w900,
                          color: EmuColors.gold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          FilledButton.icon(
                            onPressed: () => SharePlus.instance.share(
                              ShareParams(
                                text: InviteLinks.shareText(r['code'] as String),
                                subject: L('Emu Açık Artırma daveti'),
                              ),
                            ),
                            icon: const PixelIcon(Icons.ios_share_rounded, size: 18),
                            label: Text(L('Arkadaşını davet et')),
                          ),
                          FilledButton.icon(
                            onPressed: () => showFriends(context, roomCode: r['code'] as String),
                            icon: const PixelIcon(Icons.group_add_rounded, size: 18),
                            label: Text(L('Arkadaşlarım')),
                          ),
                          OutlinedButton.icon(
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: r['code'] as String));
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(emuSnack(L('Oda kodu kopyalandı')));
                            },
                            icon: const PixelIcon(Icons.copy_rounded, size: 18),
                            label: Text(L('Kodu kopyala')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _RoomHeader(
                  key: _catKey,
                  title: cat?.title ?? '—',
                  sprite: cat == null ? 'star' : spriteForCategory(cat.id, cat.arena),
                  mystery: r['mode'] == 'mystery',
                  onEdit: isHost ? () => _editSettings(r) : null,
                ),
                const SizedBox(height: 14),
                Text(
                  'Oyuncular (${players.length}/${r['maxPlayers'] ?? 4})',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Column(
                  key: _playersKey,
                  children: [
                for (var i = 0; i < players.length; i++)
                  // Hazır olan oyuncu hafif soluk: "ben tamamım" hissi.
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 250),
                    opacity: players[i]['user'] != r['host'] && players[i]['ready'] == true ? 0.55 : 1,
                    child: Card(
                      color: EmuColors.panel,
                      child: ListTile(
                        onTap: () => showLobbyPlayer(
                          context,
                          roomId: widget.roomId,
                          user: players[i]['user'] as String?,
                          nickname: players[i]['nickname'] as String,
                          color: EmuColors.players[i],
                          me: players[i]['user'] == me,
                          canKick: isHost,
                          onChanged: _refresh,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: EmuColors.players[i],
                          child: Text(
                            Blocklist.display(
                              players[i]['user'] as String?,
                              players[i]['nickname'] as String,
                            ).characters.first.toUpperCase(),
                            style: TextStyle(
                              color: EmuColors.onColor(EmuColors.players[i]),
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        title: Text(
                          '${Blocklist.display(players[i]['user'] as String?, players[i]['nickname'] as String)}'
                          '${players[i]['user'] == me ? ' (sen)' : ''}',
                        ),
                        subtitle: Text(
                          players[i]['user'] == r['host']
                              ? L('Oda sahibi')
                              : (players[i]['ready'] == true ? L('Hazır') : L('Bekliyor')),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PixelIcon(
                              players[i]['user'] == r['host'] || players[i]['ready'] == true
                                  ? Icons.check_circle_rounded
                                  : Icons.hourglass_empty_rounded,
                              color: players[i]['user'] == r['host'] || players[i]['ready'] == true
                                  ? EmuColors.gold
                                  : EmuColors.grey,
                            ),
                            if (players[i]['user'] != me)
                              IconButton(
                                tooltip: L('Şikâyet et / engelle'),
                                icon: PixelIcon(Icons.flag_outlined, color: EmuColors.grey),
                                onPressed: () => showPlayerActions(
                                  context,
                                  roomId: widget.roomId,
                                  user: players[i]['user'] as String,
                                  nickname: players[i]['nickname'] as String,
                                  canKick: isHost,
                                  onChanged: _refresh,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  ],
                ),
                if (isHost && r['fillAt'] == null) ...[
                  const SizedBox(height: 8),
                  Card(
                    color: EmuColors.panel,
                    child: SwitchListTile(
                      value: r['isPublic'] == true,
                      onChanged: _busy
                          ? null
                          : (v) => _call('set_room_public', {'p_room': widget.roomId, 'p_public': v}),
                      title: Text(L('Herkese açık oda')),
                      subtitle: Text(L('Açıksa "Rastgele rakip bul" diyenler de bu odaya katılabilir.')),
                    ),
                  ),
                ],
                const SizedBox(height: 90),
              ],
            ),
          ),
        )),
          ],
        ))),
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

  Future<void> _editSettings(Map<String, dynamic> r) async {
    String cat = r['categoryId'] as String;
    bool mystery = r['mode'] == 'mystery';
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EmuColors.page,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(ctx).height * 0.75,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(value: false, label: Text(L('Normal'))),
                      ButtonSegment(value: true, label: Text(L('Gizemli'))),
                    ],
                    selected: {mystery},
                    onSelectionChanged: (v) => set(() => mystery = v.first),
                  ),
                ),
                Expanded(
                  child: ListView(
                    children: [
                      for (final c in widget.catalog.categories)
                        RadioListTile<String>(
                          value: c.id,
                          groupValue: cat,
                          title: Text(c.title),
                          subtitle: Text(L(c.group), style: TextStyle(color: EmuColors.grey, fontSize: 12)),
                          onChanged: (v) => set(() => cat = v!),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(L('Kaydet'))),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (ok == true) {
      await _call('update_room', {
        'p_room': widget.roomId,
        'p_category': cat,
        'p_mode': mystery ? 'mystery' : 'normal',
      });
    }
  }
}

/// Odanın kategorisi ve modu: büyük, ortalı, görselli. Mod rozeti kurulumdaki
/// Normal/Gizemli kartlarıyla aynı görünümdedir.
class _RoomHeader extends StatelessWidget {
  const _RoomHeader({super.key, required this.title, required this.sprite, required this.mystery, this.onEdit});
  final String title;
  final String sprite;
  final bool mystery;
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
          Row(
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
                        Text(
                          mystery ? L('Gizemli mod') : L('Normal mod'),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                        ),
                        Text(
                          mystery ? L('İpucunu gör, sürprize teklif ver.') : L('Seçeneği gör, teklif ver.'),
                          style: const TextStyle(color: Color(0xB8F2F0F7), fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (onEdit != null) ...[
                const SizedBox(width: 8),
                PixelIcon(Icons.edit_rounded, color: EmuColors.grey, size: 20),
              ],
            ],
          ),
        ],
      ),
    ),
  );
}

/// "Rastgele rakip bul": sunucu oyuncuyu bekleyen bir herkese açık odaya
/// koyar ya da yenisini açar. Süre dolunca boş koltuklar botlarla dolar.
class QuickMatchScreen extends StatefulWidget {
  const QuickMatchScreen({super.key, required this.catalog, required this.nickname, required this.mystery});
  final Catalog catalog;
  final String nickname;
  final bool mystery;

  @override
  State<QuickMatchScreen> createState() => _QuickMatchScreenState();
}

class _QuickMatchScreenState extends State<QuickMatchScreen> {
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
      final r = await _b.rpc('quick_match', {
        'p_nickname': widget.nickname,
        'p_mode': widget.mystery ? 'mystery' : 'normal',
      });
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
    final m = r['matchId'] as String?;
    if (r['status'] == 'playing' && m != null) _enter(m);
  }

  Future<void> _enter(String id) async {
    if (_entered) return;
    _entered = true;
    _poll?.cancel();
    _retry?.cancel();
    Wallet.instance.spendToken(); // jeton yalnızca eşleşince harcanır
    final session = OnlineSession(catalog: widget.catalog, matchId: id);
    await session.connect();
    if (!mounted) return;
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute(builder: (_) => AuctionScreen(session: session, isLocal: false)));
  }

  /// Oyuncu kartı: ad, rütbe (ünvan), seviye ve Pro.
  Future<void> _showCard(int i, Map<String, dynamic> p) async {
    final user = p['user'] as String?;
    final name = Blocklist.display(user, p['nickname'] as String);
    final me = user != null && user == _b.userId;
    final color = EmuColors.players[i];
    final cards = _b.rpc('room_cards', {'p_room': _room?['id']}).then((r) {
      for (final c in (r['cards'] as List? ?? const [])) {
        if ((c as Map)['user'] == user) return Map<String, dynamic>.from(c);
      }
      return <String, dynamic>{};
    });
    await showModalBottomSheet<void>(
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
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: color,
                    child: Text(
                      name.characters.first.toUpperCase(),
                      style: TextStyle(fontSize: 28, color: EmuColors.onColor(color), fontWeight: FontWeight.w900),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text('$name${me ? ' (sen)' : ''}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                  if (pro) ...[
                    const SizedBox(height: 4),
                    Text(
                      L('EMU PRO'),
                      style: TextStyle(color: EmuColors.gold, fontWeight: FontWeight.w900, letterSpacing: 2),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (level == null && snap.connectionState != ConnectionState.done)
                    const SizedBox(
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(color: EmuColors.gold, strokeWidth: 3),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: _CardStat(
                            label: L('Rütbe'),
                            value: PlayerRank.titles[PlayerRank.tierOfLevel(level ?? 0)],
                          ),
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
    return Scaffold(
      backgroundColor: EmuColors.bordoDark,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned(
              left: 8,
              top: 8,
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 30),
              ),
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 64,
                      height: 64,
                      child: CircularProgressIndicator(color: EmuColors.gold, strokeWidth: 5),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      r == null ? L('Rakip aranıyor…') : Lf('Rakip aranıyor… {0}/{1}', {'0': players.length, '1': max}),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 8),
                    if (cat != null)
                      Text(
                        '${cat.title}${widget.mystery ? ' · Gizemli' : ''}',
                        style: const TextStyle(color: EmuColors.gold, fontWeight: FontWeight.w800),
                      ),
                    const SizedBox(height: 18),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < max; i++)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: GestureDetector(
                                onTap: i < players.length
                                    ? () => _showCard(i, Map<String, dynamic>.from(players[i] as Map))
                                    : null,
                                child: CircleAvatar(
                                  radius: 22,
                                  backgroundColor: i < players.length ? EmuColors.players[i] : const Color(0x33FFFFFF),
                                  child: i < players.length
                                      ? Text(
                                          Blocklist.display(
                                            (players[i] as Map)['user'] as String?,
                                            players[i]['nickname'] as String,
                                          ).characters.first.toUpperCase(),
                                          style: TextStyle(
                                            color: EmuColors.onColor(EmuColors.players[i]),
                                            fontWeight: FontWeight.w900,
                                          ),
                                        )
                                      : const PixelIcon(Icons.person_outline_rounded, color: Color(0x88FFFFFF)),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (left != null)
                      Text(
                        left > 0 ? Lf('Boş koltuklar {0} sn sonra botlarla dolacak', {'0': left}) : L('Maç başlıyor…'),
                        style: const TextStyle(color: Color(0xB3FFFFFF)),
                      ),
                    if (DateTime.now().difference(_since).inSeconds >= 15 && left == null) ...[
                      const SizedBox(height: 14),
                      Text.rich(
                        TextSpan(
                          children: [
                            WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Padding(
                                padding: EdgeInsets.only(right: 8),
                                child: PixelIcon(Icons.search_rounded, color: EmuColors.gold, size: 20),
                              ),
                            ),
                            TextSpan(text: L('Daha geniş kapsamlı rakipler aranıyor')),
                          ],
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xD9FFFFFF), fontWeight: FontWeight.w700),
                      ),
                    ],
                    const SizedBox(height: 26),
                    OutlinedButton(onPressed: () => Navigator.pop(context), child: Text(L('Vazgeç'))),
                  ],
                ),
              ),
            ),
          ],
        ),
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
  const _ReadyBar({
    super.key,
    required this.isHost,
    required this.ready,
    required this.busy,
    required this.label,
    required this.onTap,
  });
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
            boxShadow: enabled && !ready
                ? [BoxShadow(color: colors.first.withValues(alpha: 0.45), blurRadius: 22, spreadRadius: 1)]
                : null,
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
  final card = b.rpc('room_cards', {'p_room': roomId}).then((r) {
    for (final c in (r['cards'] as List? ?? const [])) {
      if ((c as Map)['user'] == user) return Map<String, dynamic>.from(c);
    }
    return <String, dynamic>{};
  }).catchError((_) => <String, dynamic>{});
  final net = FriendNet.instance;
  bool friend() => net.friends.any((f) => f.user == user) || net.outgoing.any((f) => f.user == user);
  String? note;
  var busy = false;
  return showModalBottomSheet<void>(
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
                    child: CircleAvatar(
                      radius: 36,
                      backgroundColor: color,
                      child: Text(name.characters.first.toUpperCase(), style: TextStyle(fontSize: 30, color: EmuColors.onColor(color), fontWeight: FontWeight.w900)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text('$name${me ? L(' (sen)') : ''}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                  if (pro) Text(L('EMU PRO'), textAlign: TextAlign.center, style: TextStyle(color: EmuColors.gold, fontWeight: FontWeight.w900, letterSpacing: 2)),
                  const SizedBox(height: 14),
                  if (level == null && snap.connectionState != ConnectionState.done)
                    const Center(child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(color: EmuColors.gold, strokeWidth: 3)))
                  else
                    Row(
                      children: [
                        Expanded(child: _CardStat(label: L('Rütbe'), value: PlayerRank.titles[PlayerRank.tierOfLevel(level ?? 0)])),
                        const SizedBox(width: 10),
                        Expanded(child: _CardStat(label: L('Seviye'), value: '${level ?? 0}')),
                      ],
                    ),
                  if (!me && user != null) ...[
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: EmuColors.gold, foregroundColor: EmuColors.bordoDark, minimumSize: const Size.fromHeight(50)),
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
                      label: Text(
                        friend() ? L('Arkadaş listende') : (busy ? L('Gönderiliyor…') : L('Arkadaş ekle')),
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                      ),
                    ),
                    if (note != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(note!, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700))),
                    const SizedBox(height: 8),
                    TextButton.icon(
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
