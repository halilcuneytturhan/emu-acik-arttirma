import '../widgets/pixel_dialog.dart';
import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/history.dart';
import '../modes/mode_scaffold.dart';
import '../widgets/common.dart';
import '../widgets/sprites.dart';

/// Maç geçmişi ve istatistikler (yalnızca bu telefondaki maçlar).
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  late List<MatchRecord> _list = MatchHistory.all();

  static Map<String, String> get _kinds => {'bots': L('Botlara karşı'), 'local': L('Aynı telefonda'), 'online': L('Online')};

  Future<void> _clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => PixelAlertDialog(
        title: Text(L('Geçmişi sil')),
        content: Text(L('Bu telefondaki tüm maç geçmişi ve istatistikler silinir. Geri alınamaz.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(L('Vazgeç'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(L('Sil'), style: TextStyle(color: Color(0xFFFF8A8A))),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await MatchHistory.clear();
    setState(() => _list = []);
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: homeTheme.bottom,
      body: TexturedSurface(
        theme: homeTheme,
        child: Column(
          children: [
            SizedBox(height: pad.top + 4),
            Row(
              children: [
                Expanded(
                  child: ModeHeader(title: L('İstatistikler'), subtitle: L('Bu telefondaki maçlar')),
                ),
                if (_list.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: IconButton(
                      tooltip: L('Geçmişi sil'),
                      onPressed: _clear,
                      icon: const PixelIcon(Icons.delete_outline_rounded, color: Color(0xCCFFFFFF), size: 22),
                    ),
                  ),
              ],
            ),
            Expanded(child: _list.isEmpty ? _empty() : _content(pad.bottom)),
          ],
        ),
      ),
    );
  }

  Widget _empty() => Center(
    child: Container(
      margin: const EdgeInsets.all(24),
      padding: const EdgeInsets.all(24),
      decoration: cardDecoration(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PixelIcon(Icons.bar_chart_rounded, color: EmuColors.gold, size: 40),
          SizedBox(height: 12),
          Text(L('Henüz biten maç yok'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          SizedBox(height: 4),
          Text(
            L('İlk maçını oyna, istatistiklerin burada görünsün.'),
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xCCFFFFFF), height: 1.35),
          ),
        ],
      ),
    ),
  );

  Widget _content(double bottom) {
    final counted = _list.where((r) => r.counted).toList();
    final wins = counted.where((r) => r.won).length;
    final rate = counted.isEmpty ? 0.0 : wins / counted.length;
    final cats = MatchHistory.byCategory(_list);
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 20 + bottom),
      children: [
        // Özet
        Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          decoration: cardDecoration(),
          child: Column(
            children: [
              Row(
                children: [
                  _metric('${_list.length}', L('Maç')),
                  _divider(),
                  _metric('$wins', L('Galibiyet')),
                  _divider(),
                  _metric('${MatchHistory.currentStreak(_list)}', L('Seri')),
                  _divider(),
                  _metric('${MatchHistory.bestStreak(_list)}', L('En iyi seri')),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(L('Kazanma oranı'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Text(
                    '%${(rate * 100).round()}',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: EmuColors.gold),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _bar(rate, 8),
              if (counted.isNotEmpty) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text(L('Son maçlar'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    // Soldan sağa eskiden yeniye; en yenisi çerçeveli.
                    for (final (i, r) in counted.take(10).toList().reversed.indexed)
                      Container(
                        width: 15,
                        height: 15,
                        margin: const EdgeInsets.only(left: 3),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: r.won ? const Color(0xFF2FA96B) : const Color(0xFFB23A48),
                          borderRadius: BorderRadius.circular(5),
                          border: i == counted.take(10).length - 1 ? Border.all(color: Colors.white, width: 1.5) : null,
                        ),
                        child: Icon(r.won ? Icons.check_rounded : Icons.close_rounded, size: 11, color: Colors.white),
                      ),
                  ],
                ),
              ],
              if (counted.length < _list.length)
                Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    L('Aynı telefonda oynanan maçlar orana katılmaz.'),
                    style: TextStyle(color: Color(0x99FFFFFF), fontSize: 11.5),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _card(Icons.grid_view_rounded, L('KATEGORİLER'), [
          for (final c in cats.take(8))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          c.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                        ),
                      ),
                      Text(
                        '${c.wins}/${c.played}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xCCFFFFFF)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  _bar(c.played == 0 ? 0 : c.wins / c.played, 5),
                ],
              ),
            ),
        ]),
        const SizedBox(height: 12),
        _card(Icons.history_rounded, L('SON MAÇLAR'), [
          for (final (i, r) in _list.take(30).indexed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                border: i == 0 ? null : const Border(top: BorderSide(color: Color(0x14FFFFFF))),
              ),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: !r.counted ? const Color(0x33FFFFFF) : (r.won ? EmuColors.gold : const Color(0x33000000)),
                      border: Border.all(color: const Color(0x33FFFFFF)),
                    ),
                    child: Text(
                      !r.counted ? '–' : (r.won ? 'G' : 'M'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: r.won ? const Color(0xFF1A1400) : Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.categoryTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          Lf('{0} · {1} oyuncu', {'0': _kinds[r.kind] ?? r.kind, '1': r.players}),
                          style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Text(_date(r.at), style: const TextStyle(color: Color(0x99FFFFFF), fontSize: 11.5)),
                ],
              ),
            ),
        ]),
      ],
    );
  }

  Widget _metric(String v, String label) => Expanded(
    child: Column(
      children: [
        FittedBox(
          child: Text(
            v,
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: EmuColors.gold),
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xCCFFFFFF)),
          ),
        ),
      ],
    ),
  );

  Widget _divider() => Container(width: 1, height: 36, color: const Color(0x1FFFFFFF));

  Widget _bar(double v, double h) => ClipRRect(
    borderRadius: BorderRadius.circular(h),
    child: LinearProgressIndicator(
      value: v.clamp(0.0, 1.0),
      minHeight: h,
      backgroundColor: const Color(0x33000000),
      color: EmuColors.gold,
    ),
  );

  Widget _card(IconData icon, String title, List<Widget> children) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
    decoration: cardDecoration(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            PixelIcon(icon, color: EmuColors.gold, size: 20),
            const SizedBox(width: 8),
            Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
          ],
        ),
        const SizedBox(height: 6),
        ...children,
      ],
    ),
  );

  static String _date(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';
}
