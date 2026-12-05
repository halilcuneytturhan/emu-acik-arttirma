import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../core/catalog.dart';
import '../core/models.dart';
import '../game/bot.dart';
import '../game/local_session.dart';
import '../online/backend.dart';
import '../widgets/common.dart';
import 'auction_screen.dart';
import 'online_screens.dart';

enum PlayType { bots, sameDevice, online }

/// Kategori ve oyun kurulumu tek ekranda: amaç, "Nasıl kazanılır?",
/// Normal/Gizemli, oynama şekli, oyuncu/bot sayısı, isimler, başlat.
Future<void> showSetupSheet(BuildContext context, Catalog catalog, Category c) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: EmuColors.page,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SetupSheet(catalog: catalog, category: c),
    );

class SetupSheet extends StatefulWidget {
  const SetupSheet({super.key, required this.catalog, required this.category});
  final Catalog catalog;
  final Category category;

  @override
  State<SetupSheet> createState() => _SetupSheetState();
}

class _SetupSheetState extends State<SetupSheet> {
  bool _mystery = false;
  PlayType _type = PlayType.bots;
  int _bots = 2;
  int _humans = 2;
  BotLevel _level = BotLevel.normal;
  final _names = List.generate(4, (i) => TextEditingController());
  late final _nick = TextEditingController(text: AppSettings.instance.nickname);
  bool _busy = false;

  @override
  void dispose() {
    for (final c in _names) {
      c.dispose();
    }
    _nick.dispose();
    super.dispose();
  }

  int get _playerCount => switch (_type) {
        PlayType.bots => 1 + _bots,
        PlayType.sameDevice => _humans,
        PlayType.online => 4,
      };

  Future<void> _start() async {
    final nav = Navigator.of(context);
    if (_type == PlayType.online) {
      final nick = _nick.text.trim();
      if (nick.isEmpty) {
        _snack('Takma adını yaz.');
        return;
      }
      AppSettings.instance.nickname = nick;
      setState(() => _busy = true);
      try {
        final room = await Backend.instance.rpc('create_room', {
          'p_nickname': nick,
          'p_category': widget.category.id,
          'p_mode': _mystery ? 'mystery' : 'normal',
        });
        nav.pop();
        await nav.push(MaterialPageRoute(builder: (_) => LobbyScreen(catalog: widget.catalog, roomId: room['id'] as String)));
      } catch (e) {
        _snack(friendlyError(e));
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    if (LocalSession.hasSaved()) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Yarım kalan maç var'),
          content: const Text('Yeni maç başlatırsan yarım kalan maç silinir.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Yeni maç')),
          ],
        ),
      );
      if (ok != true) return;
    }
    final players = <LocalPlayer>[];
    if (_type == PlayType.bots) {
      final me = _names[0].text.trim();
      players.add(LocalPlayer(name: me.isEmpty ? 'Sen' : me));
      for (final n in LocalSession.botNames(_bots, DateTime.now().millisecond)) {
        players.add(LocalPlayer(name: n, bot: _level));
      }
    } else {
      final used = <String>{};
      for (var i = 0; i < _humans; i++) {
        var n = _names[i].text.trim();
        if (n.isEmpty) n = '${i + 1}. Oyuncu';
        if (used.contains(n)) n = '$n (${i + 1})';
        used.add(n);
        players.add(LocalPlayer(name: n));
      }
    }
    final s = LocalSession.start(
        catalog: widget.catalog, category: widget.category, players: players, mystery: _mystery);
    nav.pop();
    await nav.push(MaterialPageRoute(builder: (_) => AuctionScreen(session: s, isLocal: true)));
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final c = widget.category;
    final online = Backend.instance.available;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.92,
        maxChildSize: 0.96,
        minChildSize: 0.5,
        builder: (_, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Center(
              child: Container(width: 40, height: 4, decoration: BoxDecoration(color: EmuColors.line, borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 16),
            Text(c.title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(c.goal, style: const TextStyle(color: EmuColors.grey, fontSize: 15, height: 1.35)),
            if (c.season != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Veri: ${c.season} sezonu (güncelleme: ${c.dataUpdated ?? '-'})',
                    style: const TextStyle(color: EmuColors.greyLight, fontSize: 12)),
              ),
            const SizedBox(height: 12),
            _HowToWin(category: c, playerCount: _type == PlayType.online ? 2 : _playerCount),
            const SizedBox(height: 18),
            _label('Mod'),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Normal'), icon: Icon(Icons.visibility_outlined)),
                ButtonSegment(value: true, label: Text('Gizemli'), icon: Icon(Icons.help_outline_rounded)),
              ],
              selected: {_mystery},
              onSelectionChanged: (v) => setState(() => _mystery = v.first),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _mystery
                    ? 'Seçeneğin adı gizlenir, herkes aynı ipucunu görür. Satış bitince kim olduğu açıklanır.'
                    : 'Satıştaki seçeneğin adı ve açıklaması görünür.',
                style: const TextStyle(color: EmuColors.grey, fontSize: 13),
              ),
            ),
            const SizedBox(height: 18),
            _label('Nasıl oynanacak?'),
            SegmentedButton<PlayType>(
              segments: const [
                ButtonSegment(value: PlayType.bots, label: Text('Botlara karşı')),
                ButtonSegment(value: PlayType.sameDevice, label: Text('Aynı telefon')),
                ButtonSegment(value: PlayType.online, label: Text('Online')),
              ],
              selected: {_type},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _type = v.first),
            ),
            const SizedBox(height: 14),
            ..._typeFields(online),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: _busy || (_type == PlayType.online && !online) ? null : _start,
              child: _busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : Text(_type == PlayType.online ? 'Oda oluştur' : 'Başlat'),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _typeFields(bool online) {
    switch (_type) {
      case PlayType.bots:
        return [
          _counter('Bot sayısı', _bots, 1, 3, (v) => setState(() => _bots = v)),
          const SizedBox(height: 10),
          _label('Zorluk'),
          SegmentedButton<BotLevel>(
            segments: [for (final l in BotLevel.values) ButtonSegment(value: l, label: Text(l.label))],
            selected: {_level},
            showSelectedIcon: false,
            onSelectionChanged: (v) => setState(() => _level = v.first),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _names[0],
            maxLength: 16,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'Adın (isteğe bağlı)', counterText: ''),
          ),
        ];
      case PlayType.sameDevice:
        return [
          _counter('Oyuncu sayısı', _humans, 2, 4, (v) => setState(() => _humans = v)),
          const SizedBox(height: 8),
          for (var i = 0; i < _humans; i++)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextField(
                controller: _names[i],
                maxLength: 16,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  hintText: '${i + 1}. oyuncunun adı',
                  counterText: '',
                  prefixIcon: Padding(
                    padding: const EdgeInsets.all(10),
                    child: CircleAvatar(radius: 10, backgroundColor: EmuColors.players[i]),
                  ),
                ),
              ),
            ),
        ];
      case PlayType.online:
        if (!online) {
          return const [
            Text('Online oyun bu sürümde henüz etkin değil (sunucu bağlantısı yapılandırılmamış).',
                style: TextStyle(color: EmuColors.bordoSheen)),
          ];
        }
        return [
          TextField(
            controller: _nick,
            maxLength: 16,
            decoration: const InputDecoration(hintText: 'Takma adın', counterText: ''),
          ),
          const SizedBox(height: 6),
          const Text('Oda kodunu arkadaşlarınla paylaş; 2-4 kişi kendi telefonundan katılır. Herkes hazır olunca başlatırsın.',
              style: TextStyle(color: EmuColors.grey, fontSize: 13)),
        ];
    }
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
      );

  Widget _counter(String label, int v, int min, int max, ValueChanged<int> on) => Row(children: [
        Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
        IconButton.filledTonal(onPressed: v > min ? () => on(v - 1) : null, icon: const Icon(Icons.remove)),
        SizedBox(width: 40, child: Text('$v', textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
        IconButton.filledTonal(onPressed: v < max ? () => on(v + 1) : null, icon: const Icon(Icons.add)),
      ]);
}

class _HowToWin extends StatelessWidget {
  const _HowToWin({required this.category, required this.playerCount});
  final Category category;
  final int playerCount;

  @override
  Widget build(BuildContext context) => Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: Material(
          color: EmuColors.panel,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(16),
          child: ExpansionTile(
            title: const Text('Nasıl kazanılır?', style: TextStyle(fontWeight: FontWeight.w800)),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Herkes 5 seçimini tamamlayınca yapay zekâ hakemi kadroları şu ölçütlere göre puanlar:',
                  style: TextStyle(color: EmuColors.grey)),
              const SizedBox(height: 8),
              for (final cr in category.criteria)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: '${cr.label} (%${(cr.weight * 100).round()}): ', style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: cr.description, style: const TextStyle(color: EmuColors.grey)),
                  ])),
                ),
              Text('Eşitlikte önce "${category.criterion(category.primary).label}" ölçütüne bakılır; o da eşitse berabere biter.',
                  style: const TextStyle(color: EmuColors.grey, fontSize: 13)),
              const SizedBox(height: 6),
              Text(category.assumptions, style: const TextStyle(color: EmuColors.greyLight, fontSize: 12.5)),
              const Text('Ödenen fiyat veya kalan para puanı etkilemez. Puanlar eğlence amaçlıdır.',
                  style: TextStyle(color: EmuColors.greyLight, fontSize: 12.5)),
              const SizedBox(height: 12),
              const Text('Kurallar', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              RulesSummary(playerCount: playerCount),
            ],
          ),
        ),
      );
}
