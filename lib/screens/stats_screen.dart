import 'package:flutter/material.dart';
import '../widgets/sprites.dart';

import '../app/theme.dart';
import '../core/history.dart';

/// Maç geçmişi ve istatistikler (yalnızca bu telefondaki maçlar).
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  late List<MatchRecord> _list = MatchHistory.all();

  static const _kinds = {'bots': 'Botlara karşı', 'local': 'Aynı telefonda', 'online': 'Online'};

  Future<void> _clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Geçmişi sil'),
        content: const Text('Bu telefondaki tüm maç geçmişi ve istatistikler silinir. Geri alınamaz.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sil', style: TextStyle(color: Color(0xFFFF8A8A)))),
        ],
      ),
    );
    if (ok != true) return;
    await MatchHistory.clear();
    setState(() => _list = []);
  }

  @override
  Widget build(BuildContext context) {
    final counted = _list.where((r) => r.counted).toList();
    final wins = counted.where((r) => r.won).length;
    final rate = counted.isEmpty ? 0 : (wins * 100 / counted.length).round();
    final cats = MatchHistory.byCategory(_list);
    final best = (cats.where((c) => c.wins > 0).toList()..sort((a, b) => b.wins.compareTo(a.wins))).firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: const Text('İstatistikler'),
        actions: [
          if (_list.isNotEmpty)
            IconButton(tooltip: 'Geçmişi sil', onPressed: _clear, icon: const PixelIcon(Icons.delete_outline_rounded)),
        ],
      ),
      body: _list.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text('Henüz biten maç yok.\nİlk maçını oyna, istatistiklerin burada görünsün.',
                    textAlign: TextAlign.center, style: TextStyle(color: EmuColors.grey, height: 1.4)),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Row(children: [
                  _Tile(value: '${_list.length}', label: 'Maç'),
                  const SizedBox(width: 10),
                  _Tile(value: '$wins', label: 'Galibiyet'),
                  const SizedBox(width: 10),
                  _Tile(value: '%$rate', label: 'Kazanma'),
                  const SizedBox(width: 10),
                  _Tile(value: '${MatchHistory.currentStreak(_list)}', label: 'Seri'),
                ]),
                if (counted.length < _list.length)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('Aynı telefonda oynanan maçlar galibiyet oranına katılmaz.',
                        style: TextStyle(color: EmuColors.grey, fontSize: 12)),
                  ),
                if (best != null) ...[
                  const SizedBox(height: 14),
                  _Panel(
                    child: Row(children: [
                      const PixelIcon(Icons.emoji_events_rounded, color: EmuColors.gold),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text('En başarılı kategorin: ${best.title} (${best.wins} galibiyet)',
                              style: const TextStyle(fontWeight: FontWeight.w700))),
                    ]),
                  ),
                ],
                const SizedBox(height: 18),
                const Text('Kategoriler', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                const SizedBox(height: 8),
                for (final c in cats.take(8))
                  _Panel(
                    child: Row(children: [
                      Expanded(child: Text(c.title, style: const TextStyle(fontWeight: FontWeight.w700))),
                      Text('${c.played} maç · ${c.wins} galibiyet', style: const TextStyle(color: EmuColors.grey)),
                    ]),
                  ),
                const SizedBox(height: 18),
                const Text('Son maçlar', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                const SizedBox(height: 8),
                for (final r in _list.take(30))
                  _Panel(
                    child: Row(children: [
                      PixelIcon(
                        !r.counted
                            ? Icons.groups_rounded
                            : (r.won ? Icons.emoji_events_rounded : Icons.close_rounded),
                        color: r.won ? EmuColors.gold : EmuColors.grey,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(r.categoryTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(
                            '${_kinds[r.kind] ?? r.kind} · ${r.players} oyuncu · Kazanan: ${r.winners.join(', ')}',
                            style: const TextStyle(color: EmuColors.grey, fontSize: 12.5),
                          ),
                        ]),
                      ),
                      Text(_date(r.at), style: const TextStyle(color: EmuColors.grey, fontSize: 12)),
                    ]),
                  ),
              ],
            ),
    );
  }

  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
}

class _Tile extends StatelessWidget {
  const _Tile({required this.value, required this.label});
  final String value, label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(color: EmuColors.panel, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            FittedBox(
              child: Text(value,
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: EmuColors.gold)),
            ),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(color: EmuColors.grey, fontSize: 12)),
          ]),
        ),
      );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: EmuColors.panel, borderRadius: BorderRadius.circular(14)),
        child: child,
      );
}
