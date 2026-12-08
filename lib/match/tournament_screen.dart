import 'dart:math';

import 'package:flutter/material.dart';

import '../widgets/sprites.dart';
import 'football_match.dart';

/// 3 ya da 4 takımlı turnuva.
///  - 3 takım: sen ve bir rakip oynar, kazanan üçüncü takımla finale çıkar.
///  - 4 takım: iki yarı final, kazananlar finalde.
/// Senin maçlarını sen oynarsın; botlar arasındaki maçlar kadro gücüne göre
/// hesaplanır. Berabere biten maç penaltılarla belirlenir.
Future<void> showTournament(BuildContext context, {required List<MatchTeam> teams, required int human}) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => TournamentScreen(teams: teams, human: human)),
    );

/// Türkçe büyük harf: i → İ, ı → I.
String trUpper(String s) => s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

class Fixture {
  Fixture(this.title, this.a, this.b);
  final String title;
  int? a, b; // takım sırası; henüz belli değilse null
  int? sa, sb; // skor
  int? penA, penB; // beraberlikte penaltılar
  bool get played => sa != null;
  int? get winner {
    if (!played) return null;
    if (sa! != sb!) return sa! > sb! ? a : b;
    return penA! > penB! ? a : b;
  }
}

/// Turnuva eşleşmelerini kurar: senin takımın her zaman ilk maçta.
List<Fixture> buildBracket(int count, int human) {
  final others = [for (var i = 0; i < count; i++) if (i != human) i];
  if (count == 3) {
    return [Fixture('Yarı final', human, others[0]), Fixture('Final', null, others[1])];
  }
  return [
    Fixture('Yarı final 1', human, others[0]),
    Fixture('Yarı final 2', others[1], others[2]),
    Fixture('Final', null, null),
  ];
}

/// Kadro gücü: oyuncuların hücum, savunma, kalite ve formu.
double teamStrength(MatchTeam t) {
  var s = 0.0;
  for (final it in t.items) {
    if (it == null) {
      s += 3;
      continue;
    }
    final sc = it.scores;
    s += ((sc['attack'] ?? 5) + (sc['defense'] ?? 5) + (sc['quality'] ?? 5) * 1.5 + (sc['form'] ?? sc['quality'] ?? 5)) /
        4.5;
  }
  return s;
}

int _poisson(Random r, double lambda) {
  final l = exp(-lambda);
  var k = 0;
  var p = 1.0;
  do {
    k++;
    p *= r.nextDouble();
  } while (p > l);
  return k - 1;
}

/// İki bot takımın maçını hesaplar (güçlü olan daha çok gol bulur).
(int, int) simulateMatch(MatchTeam a, MatchTeam b, Random r) {
  final sa = teamStrength(a), sb = teamStrength(b);
  final ratio = sa / max(1, sb);
  return (_poisson(r, 1.6 * pow(ratio, 1.4)), _poisson(r, 1.6 / pow(ratio, 1.4)));
}

/// Penaltılar: 5'er atış, eşitlikte tek tek. Kaleci gücü şansı biraz etkiler.
(int, int) penalties(MatchTeam a, MatchTeam b, Random r) {
  double keeper(MatchTeam t) => ((t.items.last?.scores['defense'] ?? 5) / 10).clamp(0.1, 1.0);
  final pa = 0.78 - keeper(b) * 0.12, pb = 0.78 - keeper(a) * 0.12;
  var x = 0, y = 0;
  for (var i = 0; i < 5; i++) {
    if (r.nextDouble() < pa) x++;
    if (r.nextDouble() < pb) y++;
  }
  while (x == y) {
    if (r.nextDouble() < pa) x++;
    if (r.nextDouble() < pb) y++;
  }
  return (x, y);
}

class TournamentScreen extends StatefulWidget {
  const TournamentScreen({super.key, required this.teams, required this.human});
  final List<MatchTeam> teams;
  final int human;

  @override
  State<TournamentScreen> createState() => _TournamentScreenState();
}

class _TournamentScreenState extends State<TournamentScreen> {
  late final List<Fixture> _fx = buildBracket(widget.teams.length, widget.human);
  final _rng = Random();
  bool _busy = false;

  Fixture? get _next => _fx.where((f) => !f.played).firstOrNull;
  int? get _champion => _fx.last.winner;

  void _advance() {
    // Final eşleşmesini kazananlarla doldur.
    final fin = _fx.last;
    if (_fx.length == 2) {
      fin.a ??= _fx[0].winner;
    } else {
      fin.a ??= _fx[0].winner;
      fin.b ??= _fx[1].winner;
    }
  }

  Future<void> _playNext() async {
    final f = _next;
    if (f == null || f.a == null || f.b == null || _busy) return;
    final h = widget.human;
    setState(() => _busy = true);
    if (f.a == h || f.b == h) {
      final opp = f.a == h ? f.b! : f.a!;
      final res = await showFootballMatch(context, me: widget.teams[h], rival: widget.teams[opp], tournament: f.title);
      if (!mounted) return;
      // Yarıda bırakılan maç hükmen 0-3 sayılır.
      final (mine, theirs) = res ?? (0, 3);
      if (f.a == h) {
        f.sa = mine;
        f.sb = theirs;
      } else {
        f.sa = theirs;
        f.sb = mine;
      }
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 650)); // kısa "oynanıyor" anı
      if (!mounted) return;
      final (x, y) = simulateMatch(widget.teams[f.a!], widget.teams[f.b!], _rng);
      f.sa = x;
      f.sb = y;
    }
    if (f.sa == f.sb) {
      final (pa, pb) = penalties(widget.teams[f.a!], widget.teams[f.b!], _rng);
      f.penA = pa;
      f.penB = pb;
    }
    _advance();
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final next = _next;
    final champ = _champion;
    final humanIn = next != null && (next.a == widget.human || next.b == widget.human);
    return Scaffold(
      backgroundColor: const Color(0xFF0B0A0E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B0A0E),
        title: const Text('TURNUVA', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(18, 6, 18, 18), children: [
              if (champ != null) _ChampionCard(team: widget.teams[champ], you: champ == widget.human),
              for (final f in _fx) _FixtureCard(f: f, teams: widget.teams, human: widget.human, current: f == next),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                backgroundColor: const Color(0xFFE6B53A),
                foregroundColor: const Color(0xFF15110A),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: _busy ? null : (next == null ? () => Navigator.pop(context) : _playNext),
              child: Text(
                next == null
                    ? 'Kapat'
                    : _busy
                        ? 'Maç oynanıyor…'
                        : humanIn
                            ? '${next.title} · Maçı oyna'
                            : '${next.title} · Sonucu gör',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _FixtureCard extends StatelessWidget {
  const _FixtureCard({required this.f, required this.teams, required this.human, required this.current});
  final Fixture f;
  final List<MatchTeam> teams;
  final int human;
  final bool current;

  Widget _row(int? i, int? score, int? pen, bool win) {
    final t = i == null ? null : teams[i];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: t?.color ?? const Color(0x33FFFFFF), shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            t == null ? 'Kazanan belli olacak' : '${t.name}${i == human ? '  (sen)' : ''}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: win ? FontWeight.w900 : FontWeight.w700,
              color: t == null ? const Color(0x66FFFFFF) : (win ? Colors.white : const Color(0xB3FFFFFF)),
            ),
          ),
        ),
        if (pen != null)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text('($pen)', style: const TextStyle(fontSize: 12, color: Color(0x99FFFFFF))),
          ),
        Container(
          width: 32,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: win ? const Color(0xFFE6B53A) : const Color(0xFF1C1B22),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(score?.toString() ?? '–',
              style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: win ? const Color(0xFF15110A) : Colors.white)),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = f.winner;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: const Color(0xFF15141A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: current ? const Color(0xFFE6B53A) : const Color(0x1FFFFFFF), width: current ? 1.6 : 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(trUpper(f.title),
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, letterSpacing: 2, color: Color(0xFFE6B53A))),
          const Spacer(),
          if (f.penA != null)
            const Text('Penaltılar', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0x99FFFFFF))),
          if (current && !f.played)
            const Text('SIRADAKİ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white)),
        ]),
        const SizedBox(height: 4),
        _row(f.a, f.sa, f.penA, w != null && w == f.a),
        _row(f.b, f.sb, f.penB, w != null && w == f.b),
      ]),
    );
  }
}

class _ChampionCard extends StatelessWidget {
  const _ChampionCard({required this.team, required this.you});
  final MatchTeam team;
  final bool you;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(colors: [Color(0xFF3A2A06), Color(0xFF15110A)]),
          border: Border.all(color: const Color(0xFFE6B53A), width: 1.6),
        ),
        child: Column(children: [
          const Sprite('trophy', size: 64, cells: 20),
          const SizedBox(height: 8),
          Text(you ? 'ŞAMPİYONSUN!' : 'ŞAMPİYON',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 2, color: Color(0xFFFFE9A8))),
          const SizedBox(height: 4),
          Text(team.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
        ]),
      );
}
