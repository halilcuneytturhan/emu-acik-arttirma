import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../game/lineup.dart';
import '../game/session.dart';
import '../widgets/arena.dart';
import '../widgets/common.dart';
import 'result_screen.dart';

/// Son oyuncu da geldikten sonra, hakem puanlamadan önce kadronun son hâli:
/// diziliş değiştirilir, oyuncular sürüklenip yer değiştirir. "Kadro hazır"
/// denince sonuç ekranına geçilir.
class LineupEditScreen extends StatefulWidget {
  const LineupEditScreen({super.key, required this.session, required this.isLocal});
  final AuctionSession session;
  final bool isLocal;

  @override
  State<LineupEditScreen> createState() => _LineupEditScreenState();
}

class _LineupEditScreenState extends State<LineupEditScreen> {
  AuctionSession get s => widget.session;
  late final List<int> _seats = [
    for (var i = 0; i < s.seats.length; i++)
      if (s.canArrange(i) && s.picks(i).isNotEmpty) i,
  ];
  int _tab = 0;
  bool _going = false;

  @override
  void initState() {
    super.initState();
    s.addListener(_on);
    // Düzenlenecek kadro yoksa doğrudan sonuca geçilir.
    if (_seats.isEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => _done());
  }

  void _on() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    s.removeListener(_on);
    super.dispose();
  }

  void _done() {
    if (_going || !mounted) return;
    _going = true;
    s.confirmLineup();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ResultScreen(session: s, isLocal: widget.isLocal),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_seats.isEmpty) return const Scaffold(backgroundColor: Board.background);
    final seat = _seats[_tab.clamp(0, _seats.length - 1)];
    final c = s.category;
    final picks = s.picks(seat);
    final lineup = s.lineup(seat);
    final f = s.formation(seat);
    final football = isPositional(c);
    final color = Board.accentOf(seatColor(s.seats[seat]));
    return Scaffold(
      backgroundColor: Board.background,
      appBar: AppBar(
        backgroundColor: Board.background,
        automaticallyImplyLeading: false,
        title: Text(
          L('KADRONU DÜZENLE'),
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 17),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                football
                    ? L('Hakem puanlamadan önce dizilişi seç; oyuncuyu basılı tutup başka mevkiye sürükle.')
                    : L('Hakem puanlamadan önce seçimini basılı tutup başka yuvaya sürükleyerek yerleştir.'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Board.mute, fontWeight: FontWeight.w600),
              ),
              if (_seats.length > 1) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (var k = 0; k < _seats.length; k++)
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _tab = k),
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: k == _tab
                                  ? Board.accentOf(seatColor(s.seats[_seats[k]]))
                                  : const Color(0x14FFFFFF),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              s.seats[_seats[k]].name,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              if (football) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final x in Formation.all)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text('${x.id} ${x.name}', style: const TextStyle(fontWeight: FontWeight.w800)),
                            selected: x.id == f.id,
                            selectedColor: Board.gold.withValues(alpha: 0.35),
                            onSelected: (_) => s.setFormation(seat, x),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                hasChemistry(c)
                    ? '${synergyName(c)} ${chemistry(c, picks, lineup, f).toStringAsFixed(1)}  ·  ' +
                          Lf('Mevki uyumu %{0}', {'0': (lineupFit(c, picks, lineup, f) * 100).round()})
                    : L('Dizilişi dilediğin gibi yap'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Board.goldLight),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ArenaView(
                  category: c,
                  items: picks,
                  color: color,
                  lineup: lineup,
                  formation: f,
                  onSwap: s.canArrange(seat) ? (a, b) => s.setLineup(seat, swapSlots(s.lineup(seat), a, b)) : null,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                onPressed: _done,
                child: Text(
                  L('Kadro hazır · Sonucu gör'),
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
