import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import 'combat_match.dart';
import 'football_match.dart';
import 'player_look.dart';
import 'tournament_screen.dart' show trUpper, PixelFramePainter, PixelVs;
import 'match_pause.dart';

/// Karışık "Dövüş Sporları" kategorisi: futbol takımlarındaki gibi maça
/// hangi dövüşçünle çıkacağını sen seçersin, rakip de gizlice seçer; seçimler
/// aynı anda açılır ve maç seçtiğin dövüşçünün branşında (ring, kafes,
/// minder, tatami) oynanır.
class CombatPickScreen extends StatefulWidget {
  const CombatPickScreen({super.key, required this.me, required this.rival, this.tournament});
  final MatchTeam me, rival;
  final String? tournament;

  @override
  State<CombatPickScreen> createState() => _CombatPickScreenState();
}

double fighterPower(Item it) => it.scores.isEmpty ? 0 : it.scores.values.fold<double>(0, (a, b) => a + b) / it.scores.length;

class _CombatPickScreenState extends State<CombatPickScreen> with SingleTickerProviderStateMixin {
  late final List<Item> _mine = [for (final i in widget.me.items) ?i];
  late final List<Item> _theirs = [for (final i in widget.rival.items) ?i];
  Item? _myPick, _theirPick;
  late final AnimationController _reveal = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  final _rng = Random();

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  void _choose(Item f) {
    if (_myPick != null || _theirs.isEmpty) return;
    HapticFeedback.mediumImpact();
    // Rakip güçlülerini biraz daha sık seçer ama tahmin edilemez.
    final wsum = _theirs.fold(0.0, (a, x) => a + pow(fighterPower(x), 3));
    var r = _rng.nextDouble() * wsum;
    var pick = _theirs.last;
    for (final x in _theirs) {
      r -= pow(fighterPower(x), 3);
      if (r <= 0) {
        pick = x;
        break;
      }
    }
    setState(() {
      _myPick = f;
      _theirPick = pick;
    });
    _reveal.forward();
  }

  MatchTeam _solo(MatchTeam t, Item f) =>
      MatchTeam(name: t.name, color: t.color, items: [f], formation: t.formation, kit: t.kit, arena: true);

  Future<void> _play() async {
    final res = await Navigator.of(context).push<(int, int)?>(
      MaterialPageRoute(
        builder: (_) => PausableMatch(
          child: CombatMatchScreen(
            me: _solo(widget.me, _myPick!),
            rival: _solo(widget.rival, _theirPick!),
            tournament: widget.tournament,
          ),
        ),
      ),
    );
    if (!mounted) return;
    Navigator.pop(context, res);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0B0A0E),
    appBar: AppBar(
      backgroundColor: const Color(0xFF0B0A0E),
      centerTitle: true,
      title: Text(
        widget.tournament == null ? 'DÖVÜŞÇÜNÜ SEÇ' : trUpper(widget.tournament!),
        style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3),
      ),
    ),
    body: SafeArea(child: _myPick == null ? _pickView() : _revealView()),
  );

  Widget _pickView() {
    if (_mine.isEmpty || _theirs.isEmpty) return const Center(child: Text('Dövüşçü yok.'));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      children: [
        const Text(
          'Bu maça hangi dövüşçünle çıkıyorsun?',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 4),
        Text(
          '${widget.rival.name} de gizlice seçiyor. Maç senin dövüşçünün branşında oynanır.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.7)),
        ),
        const SizedBox(height: 16),
        for (final f in _mine) _FighterCard(fighter: f, color: widget.me.color, onTap: () => _choose(f)),
      ],
    );
  }

  Widget _revealView() => AnimatedBuilder(
    animation: _reveal,
    builder: (context, _) {
      final k = _reveal.value;
      final vs = ((k - 0.45) / 0.35).clamp(0.0, 1.0);
      final shown = k > 0.4;
      // Gizli seçim dönerken rakibin dövüşçüleri sırayla yanıp söner.
      final spin = _theirs[(k * 14).floor() % _theirs.length];
      return Column(
        children: [
          Expanded(
            child: Center(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: _Big(fighter: _myPick!, color: widget.me.color, team: widget.me.name, you: true)),
                  SizedBox(
                    width: 70,
                    child: Transform.scale(
                      scale: vs == 0 ? 0 : Curves.elasticOut.transform(vs),
                      child: const PixelVs(size: 66),
                    ),
                  ),
                  Expanded(
                    child: Opacity(
                      opacity: shown ? 1 : 0.45,
                      child: _Big(fighter: shown ? _theirPick! : spin, color: widget.rival.color, team: widget.rival.name, you: false),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_reveal.isCompleted)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '${Discipline.of(_myPick).title} • ${_arenaName(Discipline.of(_myPick))}',
                style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFE6B53A), letterSpacing: 1.5),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
            child: AnimatedOpacity(
              opacity: _reveal.isCompleted ? 1 : 0,
              duration: const Duration(milliseconds: 250),
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  backgroundColor: const Color(0xFFE6B53A),
                  foregroundColor: const Color(0xFF15110A),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: _reveal.isCompleted ? _play : null,
                child: const Text('Maça çık', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              ),
            ),
          ),
        ],
      );
    },
  );
}

String _arenaName(Discipline d) => switch (d) {
  Discipline.boxing => 'RİNG',
  Discipline.mma => 'KAFES',
  Discipline.wrestling => 'MİNDER',
  Discipline.fencing => 'PİST',
  _ => 'TATAMİ',
};

class _FighterCard extends StatelessWidget {
  const _FighterCard({required this.fighter, required this.color, required this.onTap});
  final Item fighter;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Discipline.of(fighter);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GestureDetector(
        onTap: onTap,
        child: CustomPaint(
          painter: PixelFramePainter(edge: color, u: 3),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                PixelFaceIcon(fighter.name, size: 50),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(fighter.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 2),
                      Text(
                        '${d.title} • ${_arenaName(d)}   GÜÇ ${fighterPower(fighter).toStringAsFixed(1)}',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFFE6B53A)),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tuşlar: ${d.light} / ${d.heavy}',
                        style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.6)),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.white54),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Big extends StatelessWidget {
  const _Big({required this.fighter, required this.color, required this.team, required this.you});
  final Item fighter;
  final Color color;
  final String team;
  final bool you;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        you ? 'SEN' : trUpper(team),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: color, letterSpacing: 2),
      ),
      const SizedBox(height: 10),
      PixelFaceIcon(fighter.name, size: 96),
      const SizedBox(height: 10),
      Text(
        fighter.name,
        textAlign: TextAlign.center,
        maxLines: 2,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
      ),
      const SizedBox(height: 4),
      Text(
        Discipline.of(fighter).title,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white.withValues(alpha: 0.7)),
      ),
    ],
  );
}
