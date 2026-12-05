import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../core/catalog.dart';
import '../online/backend.dart';
import '../online/online_session.dart';
import 'auction_screen.dart';

/// Kısa oda koduyla katılma.
Future<void> showJoinDialog(BuildContext context, Catalog catalog) async {
  if (!Backend.instance.available) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Online oyun bu sürümde henüz etkin değil (sunucu bağlantısı yapılandırılmamış).')));
    return;
  }
  final code = TextEditingController();
  final nick = TextEditingController(text: AppSettings.instance.nickname);
  final nav = Navigator.of(context);
  final res = await showDialog<(String, String)>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Odaya katıl'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
          controller: code,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          maxLength: 5,
          decoration: const InputDecoration(hintText: 'Oda kodu', counterText: ''),
          style: const TextStyle(letterSpacing: 4, fontWeight: FontWeight.w900, fontSize: 22),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: nick,
          maxLength: 16,
          decoration: const InputDecoration(hintText: 'Takma adın', counterText: ''),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, (code.text.trim(), nick.text.trim())),
          child: const Text('Katıl'),
        ),
      ],
    ),
  );
  if (res == null || res.$1.length != 5 || res.$2.isEmpty) return;
  AppSettings.instance.nickname = res.$2;
  try {
    final room = await Backend.instance.rpc('join_room', {'p_code': res.$1, 'p_nickname': res.$2});
    if (room['status'] == 'playing' && room['matchId'] != null) {
      // Yeniden bağlanma: maç sürüyorsa doğrudan maça dön.
      final session = OnlineSession(catalog: catalog, matchId: room['matchId'] as String);
      await session.connect();
      await nav.push(MaterialPageRoute(builder: (_) => AuctionScreen(session: session, isLocal: false)));
      return;
    }
    await nav.push(MaterialPageRoute(builder: (_) => LobbyScreen(catalog: catalog, roomId: room['id'] as String)));
  } catch (e) {
    if (nav.context.mounted) {
      ScaffoldMessenger.of(nav.context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }
}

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

  @override
  void initState() {
    super.initState();
    _refresh();
    _ch = _b.client
        .channel('room:${widget.roomId}')
        .onPostgresChanges(
            event: PostgresChangeEvent.all, schema: 'emu_aa', table: 'rooms',
            filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'id', value: widget.roomId),
            callback: (_) => _refresh())
        .onPostgresChanges(
            event: PostgresChangeEvent.all, schema: 'emu_aa', table: 'room_players',
            filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'room_id', value: widget.roomId),
            callback: (_) => _refresh())
        .subscribe();
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => _refresh());
  }

  Future<void> _refresh() async {
    try {
      final r = await _b.rpc('get_room', {'p_room': widget.roomId});
      if (!mounted) return;
      setState(() {
        _room = r;
        _error = null;
      });
      if (r['status'] == 'playing' && r['matchId'] != null) _enterMatch(r['matchId'] as String);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  Future<void> _enterMatch(String id) async {
    if (_entered) return;
    _entered = true;
    final session = OnlineSession(catalog: widget.catalog, matchId: id);
    await session.connect();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => AuctionScreen(session: session, isLocal: false)));
  }

  Future<void> _call(String fn, Map<String, dynamic> p) async {
    setState(() => _busy = true);
    try {
      final r = await _b.rpc(fn, p);
      if (fn == 'start_match') {
        await _enterMatch(r['id'] as String);
      } else {
        setState(() => _room = r);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _ch?.unsubscribe();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = _room;
    if (r == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Oda')),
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
      child: Scaffold(
        appBar: AppBar(title: const Text('Oda')),
        body: DecoratedBox(
          decoration: const BoxDecoration(gradient: EmuColors.pageGradient),
          child: SafeArea(
            top: false,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(gradient: EmuColors.bordoGradient, borderRadius: BorderRadius.circular(22)),
                child: Column(children: [
                  const Text('ODA KODU', style: TextStyle(color: EmuColors.bordoSheen, letterSpacing: 1.2, fontWeight: FontWeight.w800, fontSize: 12)),
                  const SizedBox(height: 6),
                  SelectableText(r['code'] as String,
                      style: const TextStyle(fontSize: 40, letterSpacing: 8, fontWeight: FontWeight.w900, color: EmuColors.gold)),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: r['code'] as String));
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Oda kodu kopyalandı')));
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('Kodu kopyala'),
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              ListTile(
                tileColor: EmuColors.panel,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                title: Text(cat?.title ?? '—', style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(r['mode'] == 'mystery' ? 'Gizemli mod' : 'Normal mod'),
                trailing: isHost ? const Icon(Icons.edit_rounded) : null,
                onTap: isHost ? () => _editSettings(r) : null,
              ),
              const SizedBox(height: 14),
              Text('Oyuncular (${players.length}/4)', style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              for (var i = 0; i < players.length; i++)
                Card(
                  color: EmuColors.panel,
                  child: ListTile(
                    leading: CircleAvatar(backgroundColor: EmuColors.players[i], child: Text(
                        (players[i]['nickname'] as String).characters.first.toUpperCase(),
                        style: const TextStyle(color: EmuColors.bordoDark, fontWeight: FontWeight.w900))),
                    title: Text('${players[i]['nickname']}${players[i]['user'] == me ? ' (sen)' : ''}'),
                    subtitle: Text(players[i]['user'] == r['host'] ? 'Oda sahibi' : (players[i]['ready'] == true ? 'Hazır' : 'Bekliyor')),
                    trailing: Icon(
                      players[i]['user'] == r['host'] || players[i]['ready'] == true ? Icons.check_circle_rounded : Icons.hourglass_empty_rounded,
                      color: players[i]['user'] == r['host'] || players[i]['ready'] == true ? EmuColors.gold : EmuColors.grey,
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              if (isHost)
                FilledButton(
                  onPressed: canStart && !_busy ? () => _call('start_match', {'p_room': widget.roomId}) : null,
                  child: Text(players.length < 2 ? 'En az 2 oyuncu gerekli' : (allReady ? 'Başlat' : 'Herkesin hazır olması bekleniyor')),
                )
              else
                FilledButton(
                  onPressed: _busy ? null : () => _call('set_ready', {'p_room': widget.roomId, 'p_ready': mine['ready'] != true}),
                  child: Text(mine['ready'] == true ? 'Hazır değilim' : 'Hazırım'),
                ),
            ]),
          ),
        ),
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
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Normal')),
                    ButtonSegment(value: true, label: Text('Gizemli')),
                  ],
                  selected: {mystery},
                  onSelectionChanged: (v) => set(() => mystery = v.first),
                ),
              ),
              Expanded(
                child: ListView(children: [
                  for (final c in widget.catalog.categories)
                    RadioListTile<String>(
                      value: c.id,
                      groupValue: cat,
                      title: Text(c.title),
                      subtitle: Text(c.group, style: const TextStyle(color: EmuColors.grey, fontSize: 12)),
                      onChanged: (v) => set(() => cat = v!),
                    ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Kaydet')),
              ),
            ]),
          ),
        ),
      ),
    );
    if (ok == true) {
      await _call('update_room', {'p_room': widget.roomId, 'p_category': cat, 'p_mode': mystery ? 'mystery' : 'normal'});
    }
  }
}
