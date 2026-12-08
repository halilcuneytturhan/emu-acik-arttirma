import 'dart:math';

import 'package:flutter/material.dart';

import '../widgets/sprites.dart';
import 'football_match.dart';
import 'kit.dart';

/// 3 ya da 4 takımlı turnuva.
///  - 3 takım: sen ve bir rakip oynar, kazanan üçüncü takımla finale çıkar.
///  - 4 takım: iki yarı final, kazananlar finalde.
/// Senin maçlarını sen oynarsın; botlar arasındaki maçlar kadro gücüne göre
/// hesaplanır. Berabere biten maç penaltılarla belirlenir.
Future<void> showTournament(BuildContext context, {required List<MatchTeam> teams, required int human}) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TournamentScreen(teams: teams, human: human),
      ),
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

/// Turnuva eşleşmelerini kura sırasına ([order]) göre kurar.
///  - 3 takım: ilk ikisi oynar, kazanan kuradan son çıkan takımla finalde.
///  - 4 takım: (1-2) ve (3-4) yarı finaller, kazananlar finalde.
List<Fixture> buildBracket(List<int> order) {
  if (order.length == 3) {
    return [Fixture('Yarı final', order[0], order[1]), Fixture('Final', null, order[2])];
  }
  return [
    Fixture('Yarı final 1', order[0], order[1]),
    Fixture('Yarı final 2', order[2], order[3]),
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
    s +=
        ((sc['attack'] ?? 5) + (sc['defense'] ?? 5) + (sc['quality'] ?? 5) * 1.5 + (sc['form'] ?? sc['quality'] ?? 5)) /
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
  const TournamentScreen({super.key, required this.teams, required this.human, this.order});
  final List<MatchTeam> teams;
  final int human;

  /// Kura sonucu (testler için sabitlenebilir); verilmezse rastgele çekilir.
  final List<int>? order;

  @override
  State<TournamentScreen> createState() => _TournamentScreenState();
}

class _TournamentScreenState extends State<TournamentScreen> {
  final _rng = Random();
  late final List<int> _order = widget.order ?? ([for (var i = 0; i < widget.teams.length; i++) i]..shuffle(_rng));
  late final List<Fixture> _fx = buildBracket(_order);
  bool _busy = false;
  bool _drawn = false; // kura bitti, fikstür gösteriliyor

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
    if (!_drawn) {
      return TournamentDraw(
        teams: widget.teams,
        order: _order,
        human: widget.human,
        onDone: () => setState(() => _drawn = true),
      );
    }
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
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
                children: [
                  if (champ != null) _ChampionCard(team: widget.teams[champ], you: champ == widget.human),
                  for (final f in _fx) _FixtureCard(f: f, teams: widget.teams, human: widget.human, current: f == next),
                ],
              ),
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
          ],
        ),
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
      child: Row(
        children: [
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
            child: Text(
              score?.toString() ?? '–',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 16,
                color: win ? const Color(0xFF15110A) : Colors.white,
              ),
            ),
          ),
        ],
      ),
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
        border: Border.all(
          color: current ? const Color(0xFFE6B53A) : const Color(0x1FFFFFFF),
          width: current ? 1.6 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                trUpper(f.title),
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                  color: Color(0xFFE6B53A),
                ),
              ),
              const Spacer(),
              if (f.penA != null)
                const Text(
                  'Penaltılar',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0x99FFFFFF)),
                ),
              if (current && !f.played)
                const Text(
                  'SIRADAKİ',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white),
                ),
            ],
          ),
          const SizedBox(height: 4),
          _row(f.a, f.sa, f.penA, w != null && w == f.a),
          _row(f.b, f.sb, f.penB, w != null && w == f.b),
        ],
      ),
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
    child: Column(
      children: [
        const Sprite('trophy', size: 64, cells: 20),
        const SizedBox(height: 8),
        Text(
          you ? 'ŞAMPİYONSUN!' : 'ŞAMPİYON',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 2, color: Color(0xFFFFE9A8)),
        ),
        const SizedBox(height: 4),
        Text(
          team.name,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
        ),
      ],
    ),
  );
}

/// Kura ekranı: her eşleşme için iki kutu slot makinesi gibi takımlar arasında
/// döner, sırayla durur; ikinci kutu durunca piksel "VS" patlar.
class TournamentDraw extends StatefulWidget {
  const TournamentDraw({
    super.key,
    required this.teams,
    required this.order,
    required this.human,
    required this.onDone,
  });
  final List<MatchTeam> teams;
  final List<int> order;
  final int human;
  final VoidCallback onDone;

  static const spin = Duration(milliseconds: 1500), gap = Duration(milliseconds: 650);

  @override
  State<TournamentDraw> createState() => _TournamentDrawState();
}

class _TournamentDrawState extends State<TournamentDraw> with SingleTickerProviderStateMixin {
  late final int n = widget.order.length;
  // Kutu i'nin durma anı (sn).
  double stopAt(int i) => (TournamentDraw.spin.inMilliseconds + i * TournamentDraw.gap.inMilliseconds) / 1000;
  late final double total = stopAt(n - 1) + 0.6;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (total * 1000).round()),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _pair(String title, int i, int? j, double t) {
    // j null ise: 3 kişide finalde bekleyen takım (tek kutu).
    final lastStopped = t >= stopAt(j ?? i);
    final vsK = ((t - stopAt(j ?? i)) / 0.35).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        children: [
          Text(
            trUpper(title),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 2.4,
              color: Color(0xFFE6B53A),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _DrawReel(
                teams: widget.teams,
                target: widget.order[i],
                human: widget.human,
                t: t,
                stop: stopAt(i),
                seed: i,
              ),
              SizedBox(
                width: 92,
                height: 70,
                child: j == null
                    ? Center(
                        child: Opacity(
                          opacity: lastStopped ? 1 : 0.25,
                          child: const Text(
                            'FİNALDE\nBEKLİYOR',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.2,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      )
                    : Center(
                        child: Transform.scale(
                          scale: vsK == 0 ? 0.0 : Curves.elasticOut.transform(vsK),
                          child: const PixelVs(size: 80),
                        ),
                      ),
              ),
              if (j != null)
                _DrawReel(
                  teams: widget.teams,
                  target: widget.order[j],
                  human: widget.human,
                  t: t,
                  stop: stopAt(j),
                  seed: j,
                )
              else
                const SizedBox(width: 120),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0B0A0E),
    appBar: AppBar(
      backgroundColor: const Color(0xFF0B0A0E),
      title: const Text('KURA', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3)),
      centerTitle: true,
    ),
    body: SafeArea(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value * total;
          final done = _c.isCompleted;
          return Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      children: n == 3
                          ? [_pair('Yarı final', 0, 1, t), _pair('Final', 2, null, t)]
                          : [_pair('Yarı final 1', 0, 1, t), _pair('Yarı final 2', 2, 3, t)],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
                child: AnimatedOpacity(
                  opacity: done ? 1 : 0,
                  duration: const Duration(milliseconds: 250),
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      backgroundColor: const Color(0xFFE6B53A),
                      foregroundColor: const Color(0xFF15110A),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: done ? widget.onDone : null,
                    child: const Text('Turnuvaya başla', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// Takımlar arasında dönüp [stop] anında [target] takımda duran kutu.
class _DrawReel extends StatelessWidget {
  const _DrawReel({
    required this.teams,
    required this.target,
    required this.human,
    required this.t,
    required this.stop,
    required this.seed,
  });
  final List<MatchTeam> teams;
  final int target, human, seed;
  final double t, stop;

  static const w = 120.0, h = 132.0;

  @override
  Widget build(BuildContext context) {
    final n = teams.length;
    final k = (t / stop).clamp(0.0, 1.0);
    // Yavaşlayarak durur: toplam adım sayısı hedefe denk gelir.
    final steps = (3 + seed) * n + ((target - seed) % n + n) % n;
    final pos = steps * (1 - pow(1 - k, 3));
    final idx = (seed + pos.floor()) % n;
    final frac = pos - pos.floor();
    final stopped = k >= 1;
    final bounce = stopped ? sin(((t - stop) / 0.25).clamp(0.0, 1.0) * pi) * 6 : 0.0;
    final cur = teams[stopped ? target : idx];
    final nxt = teams[(idx + 1) % n];
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: const Color(0xFF15141A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: stopped ? (target == human ? const Color(0xFFE6B53A) : cur.color) : const Color(0x33FFFFFF),
          width: stopped ? 2.2 : 1.2,
        ),
        boxShadow: stopped ? [BoxShadow(color: cur.color.withValues(alpha: 0.35), blurRadius: 18)] : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: stopped
          ? Transform.translate(
              offset: Offset(0, -bounce),
              child: _TeamFace(team: cur, you: target == human),
            )
          : Stack(
              children: [
                // Dikey kayan şerit (slot makinesi hissi)
                Positioned(
                  left: 0,
                  right: 0,
                  top: -frac * h,
                  height: h,
                  child: _TeamFace(team: cur, you: false, dim: true),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: (1 - frac) * h,
                  height: h,
                  child: _TeamFace(team: nxt, you: false, dim: true),
                ),
              ],
            ),
    );
  }
}

class _TeamFace extends StatelessWidget {
  const _TeamFace({required this.team, required this.you, this.dim = false});
  final MatchTeam team;
  final bool you, dim;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: dim ? 0.75 : 1,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
      child: Column(
        children: [
          SizedBox(width: 62, height: 62, child: CustomPaint(painter: _ShirtPainter(team))),
          const SizedBox(height: 8),
          Text(
            team.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white),
          ),
          if (you)
            const Text(
              'SEN',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 2, color: Color(0xFFE6B53A)),
            ),
        ],
      ),
    ),
  );
}

class _ShirtPainter extends CustomPainter {
  _ShirtPainter(this.team);
  final MatchTeam team;
  @override
  void paint(Canvas canvas, Size size) =>
      (team.kit ?? Kit.plain(team.color)).paintShirt(canvas, Offset.zero & size, numberText: '10');
  @override
  bool shouldRepaint(_ShirtPainter o) => o.team != team;
}

/// Emote paketine uygun piksel "VS": koyu dış hat, altın dolgu, açık üst ışık.
class PixelVs extends StatelessWidget {
  const PixelVs({super.key, this.size = 64});
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size * 0.75,
    child: CustomPaint(painter: _VsPainter()),
  );
}

class _VsPainter extends CustomPainter {
  static const _v = ['10001', '10001', '10001', '10001', '01010', '01010', '00100'];
  static const _s = ['01111', '10000', '10000', '01110', '00001', '00001', '11110'];

  @override
  void paint(Canvas canvas, Size size) {
    // 5 + 1 boşluk + 5 sütun, 7 satır; 1 hücre dış hat payı.
    const cols = 13, rows = 9;
    final u = min(size.width / cols, size.height / rows);
    final ox = (size.width - cols * u) / 2, oy = (size.height - rows * u) / 2;
    final cells = <(int, int)>[];
    void glyph(List<String> g, int x0) {
      for (var y = 0; y < 7; y++) {
        for (var x = 0; x < 5; x++) {
          if (g[y][x] == '1') cells.add((x0 + x, y + 1));
        }
      }
    }

    glyph(_v, 1);
    glyph(_s, 7);
    Rect cell(int x, int y) => Rect.fromLTWH(ox + x * u, oy + y * u, u + 0.5, u + 0.5);
    final outline = Paint()..color = const Color(0xFF15110A);
    final shadow = Paint()..color = const Color(0xFF8A5A10);
    for (final (x, y) in cells) {
      for (var dx = -1; dx <= 1; dx++) {
        for (var dy = -1; dy <= 2; dy++) {
          canvas.drawRect(cell(x + dx, y + dy), outline);
        }
      }
    }
    for (final (x, y) in cells) {
      canvas.drawRect(cell(x, y + 1), shadow);
    }
    final set = cells.toSet();
    for (final (x, y) in cells) {
      final top = y <= 2 && !set.contains((x, y - 1));
      canvas.drawRect(cell(x, y), Paint()..color = top ? const Color(0xFFFFE9A8) : const Color(0xFFE6B53A));
    }
  }

  @override
  bool shouldRepaint(_VsPainter o) => false;
}
