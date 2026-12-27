import '../l10n/lang.dart';
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../widgets/pixel_text.dart';

import '../widgets/sprites.dart';
import '../arena/arena_duel.dart' show PixelPortrait;
import '../core/ads.dart';
import '../widgets/ad_offer.dart';
import '../core/models.dart';
import '../core/wallet.dart' show Wallet;
import '../game/lineup.dart';
import '../online/match_link.dart';
import '../online/room_wire.dart';
import '../widgets/ready_call.dart';
import 'football_match.dart';
import 'tv_score.dart';
import 'kit.dart';

/// 3 ya da 4 takımlı turnuva.
///  - 3 takım: sen ve bir rakip oynar, kazanan üçüncü takımla finale çıkar.
///  - 4 takım: iki yarı final, kazananlar finalde.
/// Senin maçlarını sen oynarsın; botlar arasındaki maçlar kadro gücüne göre
/// hesaplanır. Berabere biten maç penaltılarla belirlenir.
Future<void> showTournament(
  BuildContext context, {
  required List<MatchTeam> teams,
  required int human,
  Future<(int, int)?> Function(BuildContext context, MatchTeam me, MatchTeam rival, String title, MatchLink? link)? play,
  String tiebreak = 'Penaltılar',
  void Function(int place)? onFinished,
  bool secondChance = false,
  CupNet? net,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => TournamentScreen(teams: teams, human: human, play: play, tiebreak: tiebreak, onFinished: onFinished, secondChance: secondChance, net: net),
  ),
);

/// Çevrimiçi turnuva: her maçı iki gerçek oyuncu kendi telefonundan oynar,
/// herkes aynı kurayı ve aynı sonuçları görür.
class CupNet {
  CupNet({required this.wire, required this.seats, required this.bots});
  final RoomWire wire;

  /// Takım sırası → odadaki koltuk; [bots]: sunucunun eski botlu koltukları.
  final List<int> seats;
  final List<bool> bots;

  /// Bütün telefonlarda aynı sayı (kura ve penaltılar aynı çıksın).
  int seed(int k) {
    var h = 0x811c9dc5 + k * 7919;
    for (final c in wire.matchId.codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0x7fffffff;
    }
    return h;
  }

  MatchLink link(int k, int me, int rival) => MatchLink(matchId: wire.matchId, host: seats[me] < seats[rival], realtime: wire.realtime, lane: ':t$k', base: 100 * (k + 1));
  bool here(int team) => wire.present(seats[team]);
}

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
    return [Fixture(L('Yarı final'), order[0], order[1]), Fixture(L('Final'), null, order[2])];
  }
  return [
    Fixture(L('Yarı final 1'), order[0], order[1]),
    Fixture(L('Yarı final 2'), order[2], order[3]),
    Fixture(L('Final'), null, null),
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
    if (!sc.containsKey('quality')) {
      // Futbol dışı kart: ölçütlerin ortalaması.
      s += sc.isEmpty ? 5 : sc.values.fold(0, (a, b) => a + b) / sc.length;
      continue;
    }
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
  TournamentScreen({
    super.key,
    required this.teams,
    required this.human,
    this.order,
    this.play,
    this.tiebreak = 'Penaltılar',
    this.onFinished,
    this.secondChance = false,
    this.net,
  });

  /// Doluysa rakipler gerçek oyuncular; boşsa turnuva bu telefonda, botlarla.
  final CupNet? net;

  /// Kaybedilen maç, reklam izlenerek bir kez tekrar oynanabilir (haftalık kupa).
  final bool secondChance;

  /// Turnuva bitince senin yerin: 0 şampiyon, 1 finalist, 2 elendin.
  final void Function(int place)? onFinished;

  /// Senin maçını oynatan ekran (varsayılan: futbol maçı).
  final Future<(int, int)?> Function(BuildContext context, MatchTeam me, MatchTeam rival, String title, MatchLink? link)? play;

  /// Beraberlik bozma adı (futbolda penaltılar, arenada uzatma).
  final String tiebreak;
  final List<MatchTeam> teams;
  final int human;

  /// Kura sonucu (testler için sabitlenebilir); verilmezse rastgele çekilir.
  final List<int>? order;

  @override
  State<TournamentScreen> createState() => _TournamentScreenState();
}

class _TournamentScreenState extends State<TournamentScreen> {
  final _rng = Random();
  late final List<int> _order = widget.order ?? ([for (var i = 0; i < widget.teams.length; i++) i]..shuffle(widget.net == null ? _rng : Random(widget.net!.seed(99))));
  late final List<Fixture> _fx = buildBracket(_order);
  bool _busy = false;
  bool _drawn = false; // kura bitti, fikstür gösteriliyor

  // ---- çevrimiçi
  late final CupNet? _net = widget.net;
  Timer? _clock;
  final _open = Stopwatch()..start();

  /// Maçım belli olunca geri sayar; basmayan oyuncu öbürünü bekletmesin.
  static const autoStart = 25;
  int? _mineSince;
  int get _autoLeft => _mineSince == null ? autoStart : max(0, autoStart - (_open.elapsed.inSeconds - _mineSince!));

  bool _isMine(Fixture f) => f.a == widget.human || f.b == widget.human;

  /// Oynayacağım sıradaki maç (rakibi belli olan).
  Fixture? get _myNext => _fx.where((f) => !f.played && f.a != null && f.b != null && _isMine(f)).firstOrNull;

  /// Elendim ya da turnuva bitti.
  bool get _iAmOut => _fx.any((f) => f.played && _isMine(f) && f.winner != widget.human);

  @override
  void initState() {
    super.initState();
    final n = _net;
    if (n == null) return;
    n.wire.addListener(_hear);
    _clock = Timer.periodic(const Duration(milliseconds: 500), (_) => _hear());
  }

  @override
  void dispose() {
    _clock?.cancel();
    _net?.wire.removeListener(_hear);
    super.dispose();
  }

  void _hear() {
    final n = _net;
    if (n == null || !mounted) return;
    for (var k = 0; k < _fx.length; k++) {
      final f = _fx[k], r = n.wire.results[k];
      if (f.played || r == null || r.length < 2) continue;
      f.sa = r[0];
      f.sb = r[1];
      if (r.length > 3 && r[0] == r[1]) {
        f.penA = r[2];
        f.penB = r[3];
      }
      _advance();
    }
    for (var k = 0; k < _fx.length; k++) {
      final f = _fx[k];
      if (f.played || f.a == null || f.b == null || _isMine(f) || _settling.contains(k)) continue;
      if (n.bots[f.a!] && n.bots[f.b!]) {
        final (x, y) = simulateMatch(widget.teams[f.a!], widget.teams[f.b!], Random(n.seed(k)));
        _finish(k, x, y);
      } else if (_open.elapsed.inSeconds > 45 && !n.here(f.a!) && !n.here(f.b!)) {
        // İkisi de odadan gitmiş: üst sıradaki hükmen geçer, final kilitlenmez.
        _settling.add(k);
        final aHost = n.seats[f.a!] < n.seats[f.b!];
        MatchLink(matchId: n.wire.matchId, host: aHost, base: 100 * (k + 1)).settle(1, 0, 'noshow').then((r) {
          if (mounted && !f.played) _finish(k, r?.$1 ?? 1, r?.$2 ?? 0);
        });
      }
    }
    _report();
    final mine = _myNext;
    if (!_drawn || _busy || mine == null) {
      _mineSince = null;
    } else {
      _mineSince ??= _open.elapsed.inSeconds;
      if (_autoLeft == 0) unawaited(_playMine());
    }
    setState(() {});
  }

  final _settling = <int>{};

  /// Sonucu herkese duyurur; berabereyse penaltılar her telefonda aynı çıkar.
  void _finish(int k, int a, int b) {
    final f = _fx[k];
    final (pa, pb) = a == b ? penalties(widget.teams[f.a!], widget.teams[f.b!], Random(_net!.seed(k + 50))) : (0, 0);
    _net!.wire.setResult(k, [a, b, if (a == b) ...[pa, pb]]);
  }

  Future<void> _playMine() async {
    final f = _myNext, n = _net!;
    if (f == null || _busy) return;
    final k = _fx.indexOf(f), h = widget.human, opp = f.a == h ? f.b! : f.a!;
    final link = n.bots[opp] ? null : n.link(k, h, opp);
    setState(() => _busy = true);
    n.wire.enter('t$k', link);
    var res = widget.play != null
        ? await widget.play!(context, widget.teams[h], widget.teams[opp], f.title, link)
        : await showFootballMatch(context, me: widget.teams[h], rival: widget.teams[opp], tournament: f.title, link: link);
    // Yarıda bırakan hükmen kaybeder; sunucuda sonuç varsa o geçer.
    if (res == null) {
      final s = await link?.settle(0, 3, 'disconnect');
      res = s == null ? (0, 3) : (s.$1, s.$2);
    }
    n.wire.leave();
    if (!f.played) f.a == h ? _finish(k, res.$1, res.$2) : _finish(k, res.$2, res.$1);
    if (!mounted) return;
    _busy = false;
    _hear();
  }

  Widget _netButton() {
    final mine = _myNext, champ = _champion;
    final done = champ != null || _iAmOut;
    return FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        backgroundColor: const Color(0xFFE6B53A),
        foregroundColor: const Color(0xFF15110A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      onPressed: _busy ? null : (mine != null ? _playMine : (done ? () => Navigator.pop(context) : null)),
      child: Text(
        mine != null
            ? '${Lf('{0} · Maçı oyna', {'0': mine.title})} ($_autoLeft)'
            : done
            ? L('Kapat')
            : L('Öbür maçın bitmesi bekleniyor…'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
      ),
    );
  }

  /// Rakibim maça girdi, beni bekliyor.
  Widget _netCall() {
    final f = _myNext, n = _net!;
    final k = f == null ? -1 : _fx.indexOf(f);
    final who = f == null || _busy ? const <int>[] : n.wire.waitingIn('t$k');
    return Positioned.fill(
      child: ReadyCall(
        call: who.isEmpty ? null : 't$k',
        names: [for (final s in who) if (n.seats.contains(s)) widget.teams[n.seats.indexOf(s)].name],
        note: L('Maça girdi, seni bekliyor. Sen de hazır ver!'),
        label: L('HAZIRIM'),
        onReady: _playMine,
      ),
    );
  }

  Fixture? get _next => _fx.where((f) => !f.played).firstOrNull;
  bool _reported = false;

  /// Senin turnuvan bitti mi (elendin ya da final oynandı): yerini bir kez bildirir.
  void _report() {
    if (_reported || widget.onFinished == null) return;
    final h = widget.human;
    final lostEarly = _fx.take(_fx.length - 1).any((f) => f.played && (f.a == h || f.b == h) && f.winner != h);
    final fin = _fx.last;
    if (lostEarly) {
      _reported = true;
      widget.onFinished!(2);
    } else if (fin.played) {
      _reported = true;
      widget.onFinished!(fin.winner == h ? 0 : 1);
    }
  }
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

  bool _retried = false;

  /// Maçı kaybettin: reklam izlersen sonuç silinir, aynı maç yeniden oynanır.
  Future<bool> _retry(Fixture f) async {
    final h = widget.human;
    final lost = (f.a == h || f.b == h) && f.winner != h;
    if (!lost || !widget.secondChance || _retried || !Ads.instance.canOffer(AdSlot.cup)) return false;
    final pro = Wallet.instance.pro;
    final ok = await offerAd(
      context,
      title: L('İKİNCİ ŞANS'),
      text: pro
          ? L('Bu maçı kaybettin. Pro ile bir kez ücretsiz tekrar oynayabilirsin.')
          : L('Bu maçı kaybettin. Kısa bir reklam izlersen maçı bir kez daha oynarsın.'),
      label: pro ? L('TEKRAR OYNA') : L('REKLAM İZLE, TEKRAR OYNA'),
      skip: L('Sonucu kabul et'),
      dismissible: false,
    );
    if (ok != true || !mounted) return false;
    final got = await Ads.instance.watchFor(AdSlot.cup, () => _retried = true);
    if (!mounted) return false;
    if (!got) {
      showNoAd(context);
      return _retry(f); // reklam gelmedi: yeniden dene ya da sonucu kabul et
    }
    setState(() {
      f.sa = f.sb = f.penA = f.penB = null;
      _busy = false;
    });
    return true;
  }

  Future<void> _playNext() async {
    final f = _next;
    if (f == null || f.a == null || f.b == null || _busy) return;
    final h = widget.human;
    setState(() => _busy = true);
    if (f.a == h || f.b == h) {
      final opp = f.a == h ? f.b! : f.a!;
      final res = widget.play != null
          ? await widget.play!(context, widget.teams[h], widget.teams[opp], f.title, null)
          : await showFootballMatch(context, me: widget.teams[h], rival: widget.teams[opp], tournament: f.title);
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
    if (await _retry(f)) return;
    if (!mounted) return;
    _advance();
    _report();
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
    final next = _net == null ? _next : _myNext;
    final champ = _champion;
    final humanIn = next != null && (next.a == widget.human || next.b == widget.human);
    final page = Scaffold(
      backgroundColor: const Color(0xFF0B0A0E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B0A0E),
        title: Text(L('TURNUVA'), style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3)),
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
                  for (final f in _fx)
                    _FixtureCard(
                      f: f,
                      teams: widget.teams,
                      human: widget.human,
                      current: f == next,
                      tiebreak: widget.tiebreak,
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
              child: _net != null ? _netButton() : FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  backgroundColor: const Color(0xFFE6B53A),
                  foregroundColor: const Color(0xFF15110A),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: _busy ? null : (next == null ? () => Navigator.pop(context) : _playNext),
                child: Text(
                  next == null
                      ? L('Kapat')
                      : _busy
                      ? L('Maç oynanıyor…')
                      : humanIn
                      ? Lf('{0} · Maçı oyna', {'0': next.title})
                      : Lf('{0} · Sonucu gör', {'0': next.title}),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return _net == null ? page : Stack(children: [Positioned.fill(child: page), _netCall()]);
  }
}

class _FixtureCard extends StatelessWidget {
  const _FixtureCard({
    required this.f,
    required this.teams,
    required this.human,
    required this.current,
    required this.tiebreak,
  });
  final String tiebreak;
  final Fixture f;
  final List<MatchTeam> teams;
  final int human;
  final bool current;

  Widget _row(int? i, int? score, int? pen, bool win) {
    final t = i == null ? null : teams[i];
    return Container(
      height: 38,
      margin: const EdgeInsets.only(top: 1),
      color: Tv.plum,
      child: Row(
        children: [
          Container(width: 5, color: t == null ? Tv.line : Tv.team(t.color)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              t == null ? L('Kazanan belli olacak') : '${t.name}${i == human ? L('  (sen)') : ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Tv.text(14.5, color: t == null ? Tv.soft : Colors.white, weight: win ? FontWeight.w900 : FontWeight.w600),
            ),
          ),
          if (pen != null) Padding(padding: const EdgeInsets.only(right: 8), child: Text('($pen)', style: Tv.text(12, color: Tv.soft, weight: FontWeight.w600))),
          Container(
            width: 40,
            height: 38,
            alignment: Alignment.center,
            color: win ? Tv.paper : Tv.deep,
            child: Text(score?.toString() ?? '–', style: Tv.text(17, color: win ? Tv.plum : Colors.white, weight: FontWeight.w900)),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 28,
            color: current ? Tv.mint : Tv.deep,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(child: Text(trUpper(f.title), maxLines: 1, overflow: TextOverflow.ellipsis, style: Tv.text(12, color: current ? Tv.deep : Colors.white))),
                if (f.penA != null) Text(tiebreak, style: Tv.text(11, color: current ? Tv.deep : Tv.soft, weight: FontWeight.w600)),
                if (current && !f.played) Text(L('SIRADAKİ'), style: Tv.text(11, color: Tv.deep)),
              ],
            ),
          ),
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
          you ? L('ŞAMPİYONSUN!') : L('ŞAMPİYON'),
          style: TextStyle(fontFamily: pixelFont, fontSize: 22, letterSpacing: 2, color: Color(0xFFFFE9A8)),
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
                          child: Text(
                            L('FİNALDE\nBEKLİYOR'),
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
      title: Text(L('KURA'), style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3)),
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
                          ? [_pair(L('Yarı final'), 0, 1, t), _pair(L('Final'), 2, null, t)]
                          : [_pair(L('Yarı final 1'), 0, 1, t), _pair(L('Yarı final 2'), 2, 3, t)],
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
                    child: Text(L('Turnuvaya başla'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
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
    return CustomPaint(
      painter: PixelFramePainter(
        edge: stopped ? (target == human ? const Color(0xFFE6B53A) : cur.color) : const Color(0xFF3A3944),
        glow: stopped,
      ),
      child: SizedBox(
        width: w,
        height: h,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: ClipRect(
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
          ),
        ),
      ),
    );
  }
}

MatchTeam _solo(Item i) => MatchTeam(name: '', color: Colors.black, items: [i], formation: Formation.all.first);

class _TeamFace extends StatelessWidget {
  const _TeamFace({required this.team, required this.you, this.dim = false});
  final MatchTeam team;
  final bool you, dim;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: dim ? 0.7 : 1,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
      child: Column(
        children: [
          if (team.arena && team.items.any((i) => i != null))
            PixelPortrait(
              item: team.items.whereType<Item>().reduce(
                (a, b) => teamStrength(_solo(a)) >= teamStrength(_solo(b)) ? a : b,
              ),
              size: 72,
              edge: team.color,
              u: 3,
            )
          else
            SizedBox(
              width: 84,
              height: 72,
              child: CustomPaint(painter: PixelShirtPainter(team.kit ?? Kit.plain(team.color))),
            ),
          const Spacer(),
          CustomPaint(
            painter: PixelFramePainter(
              edge: you ? const Color(0xFFE6B53A) : team.color,
              fill: const Color(0xFF0B0A0E),
              u: 2.5,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              child: Text(
                you ? L('SEN') : trUpper(team.name),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4,
                  color: you ? const Color(0xFFFFE9A8) : Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Piksel çerçeve: basamaklı köşeler, kalın kenar, altta gölge.
class PixelFramePainter extends CustomPainter {
  PixelFramePainter({required this.edge, this.fill = const Color(0xFF15141A), this.glow = false, this.u = 4});
  final Color edge, fill;
  final bool glow;
  final double u;

  Path _stepped(Rect r, double s) => Path()
    ..moveTo(r.left + 2 * s, r.top)
    ..lineTo(r.right - 2 * s, r.top)
    ..lineTo(r.right - 2 * s, r.top + s)
    ..lineTo(r.right - s, r.top + s)
    ..lineTo(r.right - s, r.top + 2 * s)
    ..lineTo(r.right, r.top + 2 * s)
    ..lineTo(r.right, r.bottom - 2 * s)
    ..lineTo(r.right - s, r.bottom - 2 * s)
    ..lineTo(r.right - s, r.bottom - s)
    ..lineTo(r.right - 2 * s, r.bottom - s)
    ..lineTo(r.right - 2 * s, r.bottom)
    ..lineTo(r.left + 2 * s, r.bottom)
    ..lineTo(r.left + 2 * s, r.bottom - s)
    ..lineTo(r.left + s, r.bottom - s)
    ..lineTo(r.left + s, r.bottom - 2 * s)
    ..lineTo(r.left, r.bottom - 2 * s)
    ..lineTo(r.left, r.top + 2 * s)
    ..lineTo(r.left + s, r.top + 2 * s)
    ..lineTo(r.left + s, r.top + s)
    ..lineTo(r.left + 2 * s, r.top + s)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    if (glow) canvas.drawPath(_stepped(r.inflate(u), u), Paint()..color = edge.withValues(alpha: 0.28));
    canvas.drawPath(_stepped(r.translate(0, u), u), Paint()..color = const Color(0xFF050507));
    canvas.drawPath(_stepped(r, u), Paint()..color = edge);
    canvas.drawPath(_stepped(r.deflate(u), u), Paint()..color = fill);
    canvas.drawRect(
      Rect.fromLTWH(r.left + 2 * u, r.top, r.width - 4 * u, u * 0.5),
      Paint()..color = Colors.white.withValues(alpha: 0.35),
    );
  }

  @override
  bool shouldRepaint(PixelFramePainter o) => o.edge != edge || o.glow != glow || o.fill != fill;
}

/// Emote paketi tarzında piksel forma: koyu dış hat, desen, yaka, kol uçları.
class PixelShirtPainter extends CustomPainter {
  PixelShirtPainter(this.kit);
  final Kit kit;

  static const _shape = [
    '...##..##...',
    '.####..####.',
    '############',
    '############',
    '##.######.##',
    '...######...',
    '...######...',
    '...######...',
    '...######...',
    '...######...',
  ];

  bool _sec(int x, int y) => switch (kit.pattern) {
    KitPattern.plain => false,
    KitPattern.stripes || KitPattern.pinstripe => x.isEven,
    KitPattern.hoops => y.isOdd,
    KitPattern.halves => x >= 6,
    KitPattern.sash => (x - y).abs() <= 1,
    KitPattern.checker => (x + y).isOdd,
  };

  @override
  void paint(Canvas canvas, Size size) {
    const cols = 14, rows = 12; // 1 hücre dış hat payı
    final u = min(size.width / cols, size.height / rows).floorToDouble();
    final ox = ((size.width - cols * u) / 2).roundToDouble(), oy = ((size.height - rows * u) / 2).roundToDouble();
    Rect cell(int x, int y) => Rect.fromLTWH(ox + (x + 1) * u, oy + (y + 1) * u, u, u);
    bool on(int x, int y) => y >= 0 && y < _shape.length && x >= 0 && x < 12 && _shape[y][x] == '#';
    final outline = Paint()..color = const Color(0xFF0B0A0E);
    for (var y = 0; y < _shape.length; y++) {
      for (var x = 0; x < 12; x++) {
        if (!on(x, y)) continue;
        for (var dx = -1; dx <= 1; dx++) {
          for (var dy = -1; dy <= 1; dy++) {
            canvas.drawRect(cell(x + dx, y + dy), outline);
          }
        }
      }
    }
    final light = Color.lerp(kit.primary, Colors.white, 0.3)!;
    final dark = Color.lerp(kit.primary, Colors.black, 0.3)!;
    for (var y = 0; y < _shape.length; y++) {
      for (var x = 0; x < 12; x++) {
        if (!on(x, y)) continue;
        var c = _sec(x, y) ? kit.secondary : kit.primary;
        if ((y == 4 && (x <= 1 || x >= 10)) || (y <= 1 && (x == 4 || x == 7))) c = kit.secondary;
        if (c == kit.primary) {
          if (!on(x - 1, y) || !on(x, y - 1)) c = light;
          if (!on(x + 1, y) || !on(x, y + 1)) c = dark;
        }
        canvas.drawRect(cell(x, y), Paint()..color = c);
      }
    }
    canvas.drawRect(cell(7, 3), Paint()..color = kit.number); // göğüste piksel arma
  }

  @override
  bool shouldRepaint(PixelShirtPainter o) => o.kit != kit;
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
