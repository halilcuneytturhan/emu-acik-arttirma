import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import '../l10n/lang.dart';

import '../widgets/pixel_text.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import '../game/lineup.dart';
import '../online/match_link.dart';
import '../online/pick_sync.dart';
import 'club_rosters.dart';
import 'football_match.dart';
import 'landscape.dart';
import 'player_look.dart';
import 'tournament_screen.dart' show trUpper, PixelFramePainter, PixelShirtPainter, PixelVs;

/// Futbol takımları / millî takımlar: açık artırmada aldığın 5 takımdan
/// birini seçersin, rakip de gizlice birini seçer; seçimler açılır ve iki
/// takımın gerçek en iyi beşiyle halısaha maçı oynanır.
Future<(int, int)?> showClubMatch(
  BuildContext context, {
  required Category category,
  required MatchTeam me,
  required MatchTeam rival,
  String? tournament,
  MatchLink? link,
  bool twoPlayer = false,
}) => Navigator.of(context).push<(int, int)?>(
  MaterialPageRoute(
    builder: (_) => ClubPickScreen(category: category, me: me, rival: rival, tournament: tournament, link: link, twoPlayer: twoPlayer),
  ),
);

class ClubPickScreen extends StatefulWidget {
  const ClubPickScreen({super.key, required this.category, required this.me, required this.rival, this.tournament, this.link, this.twoPlayer = false});
  final Category category;
  final MatchTeam me, rival;
  final String? tournament;

  /// Çevrimiçi maç: rakibin takımını kendi telefonunda arkadaşın seçer.
  final MatchLink? link;

  /// Aynı telefonda iki kişi: ikinci oyuncu da takımını kendi seçer.
  final bool twoPlayer;

  @override
  State<ClubPickScreen> createState() => _ClubPickScreenState();
}

class _ClubPickScreenState extends State<ClubPickScreen> with SingleTickerProviderStateMixin {
  late final List<Item> _mine = [
    for (final i in widget.me.items)
      if (i != null && clubSquad(i) != null) i,
  ];
  late final List<Item> _theirs = [
    for (final i in widget.rival.items)
      if (i != null && clubSquad(i) != null) i,
  ];
  Item? _myPick, _theirPick;
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  final _rng = Random();

  @override
  void initState() {
    super.initState();
    // Maç gibi seçim ekranı da isteğe bağlı yan çevrilir.
    allowLandscape(this);
    final l = widget.link;
    if (l != null && _mine.isNotEmpty && _theirs.isNotEmpty) {
      final s = _sync = PickSync(l)..onChange = _onSync;
      unawaited(s.open().catchError((_) {}));
    }
  }

  PickSync? _sync;

  Item _best(List<Item> l) => l.reduce((a, b) => clubPower(a) >= clubPower(b) ? a : b);

  void _onSync() {
    final s = _sync!;
    if (!mounted || _theirPick != null) return;
    if (_myPick == null && s.left == 0) return _choose(_best(_mine));
    if (_myPick != null && (s.ready || s.alone)) {
      // Rakip gelmediyse maç ekranı onu bekler ve sonucu kendisi bağlar.
      return _open(_theirs.firstWhere((x) => x.id == s.theirs, orElse: () => _best(_theirs)));
    }
    setState(() {});
  }

  void _open(Item theirs) {
    setState(() => _theirPick = theirs);
    _reveal.forward();
  }

  @override
  void dispose() {
    portraitOnly(this);
    unawaited(_sync?.close());
    _reveal.dispose();
    super.dispose();
  }

  void _choose(Item t) {
    if (_myPick != null || _theirs.isEmpty) return;
    HapticFeedback.mediumImpact();
    if (_sync != null || widget.twoPlayer) {
      _sync?.mine = t.id;
      return setState(() => _myPick = t);
    }
    // Rakip: güçlü takımlarını biraz daha sık seçer ama tahmin edilemez.
    final wsum = _theirs.fold(0.0, (a, x) => a + pow(clubPower(x), 2));
    var r = _rng.nextDouble() * wsum;
    var pick = _theirs.last;
    for (final x in _theirs) {
      r -= pow(clubPower(x), 2);
      if (r <= 0) {
        pick = x;
        break;
      }
    }
    _myPick = t;
    _open(pick);
  }

  MatchTeam _team(Item club) {
    final kit = clubKit(club, Colors.amber);
    return MatchTeam(
      name: club.name,
      color: kit.primary,
      items: clubSquad(club)!,
      formation: Formation.diamond,
      kit: kit,
    );
  }

  Future<void> _play() async {
    unawaited(_sync?.close());
    final res = await showFootballMatch(
      context,
      me: _team(_myPick!),
      rival: _team(_theirPick!),
      tournament: widget.tournament,
      link: widget.link,
      twoPlayer: widget.twoPlayer,
    );
    if (!mounted) return;
    Navigator.pop(context, res);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0A0E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B0A0E),
        centerTitle: true,
        toolbarHeight: isLand(context) ? 44 : null,
        title: Text(
          widget.tournament == null ? L('TAKIMINI SEÇ') : trUpper(widget.tournament!),
          style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3),
        ),
      ),
      body: SafeArea(
        child: _theirPick != null
            ? _revealView()
            : _myPick == null
            ? _pickView()
            : widget.twoPlayer
            ? _secondPick()
            : _waitView(),
      ),
    );
  }

  /// Seçtin, arkadaşın hâlâ seçiyor.
  Widget _waitView() => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: 190, child: _SquadColumn(team: _myPick!, you: true)),
          const SizedBox(height: 18),
          const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFFE6B53A))),
          const SizedBox(height: 12),
          Text(
            _sync!.link.started ? Lf('{0} seçiyor…', {'0': widget.rival.name}) : Lf('Rakip bekleniyor… {0} sn', {'0': _sync!.link.waitLeft}),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white),
          ),
        ],
      ),
    ),
  );

  /// Aynı telefonda ikinci oyuncunun seçimi.
  Widget _secondPick() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
    children: [
      Text(
        Lf('Telefonu {0} alsın', {'0': widget.rival.name}),
        textAlign: TextAlign.center,
        style: TextStyle(fontFamily: pixelFont, fontSize: 20),
      ),
      const SizedBox(height: 4),
      Text(
        L('Sen de takımını seç. Seçimler aynı anda açılır.'),
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.7)),
      ),
      const SizedBox(height: 16),
      ...pickCards(context, [for (final t in _theirs) _ClubCard(team: t, onTap: () => _open(t))]),
    ],
  );

  Widget _pickView() {
    if (_mine.isEmpty || _theirs.isEmpty) {
      return Center(child: Text(L('Bu takımların maç kadrosu henüz yok.')));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      children: [
        Text(
          L('Bu maça hangi takımınla çıkıyorsun?'),
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: pixelFont, fontSize: 20, ),
        ),
        const SizedBox(height: 4),
        Text(
          Lf('{0} de gizlice seçiyor. Seçimler aynı anda açılır.', {'0': widget.rival.name}),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.7)),
        ),
        if (_sync != null) ...[
          const SizedBox(height: 4),
          Text(
            Lf('Kalan süre: {0} sn. Seçmezsen en güçlün çıkar.', {'0': _sync!.left}),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFFE6B53A)),
          ),
        ],
        const SizedBox(height: 16),
        ...pickCards(context, [for (final t in _mine) _ClubCard(team: t, onTap: () => _choose(t))]),
      ],
    );
  }

  Widget _revealView() => AnimatedBuilder(
    animation: _reveal,
    builder: (context, _) {
      final k = _reveal.value;
      final vs = ((k - 0.45) / 0.35).clamp(0.0, 1.0);
      final shown = k > 0.4;
      final land = isLand(context);
      return Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: land ? 6 : 16),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _SquadColumn(team: _myPick!, you: true)),
                        SizedBox(
                          width: 74,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 40),
                            child: Transform.scale(
                              scale: vs == 0 ? 0 : Curves.elasticOut.transform(vs),
                              child: const PixelVs(size: 70),
                            ),
                          ),
                        ),
                        Expanded(
                          child: shown
                              ? _SquadColumn(team: _theirPick!, you: false)
                              : _Mystery(spin: k, teams: _theirs),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(18, 0, 18, land ? 8 : 14),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: land ? 340 : double.infinity),
              child: AnimatedOpacity(
                opacity: _reveal.isCompleted ? 1 : 0,
                duration: const Duration(milliseconds: 250),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: Size.fromHeight(land ? 46 : 54),
                    backgroundColor: const Color(0xFFE6B53A),
                    foregroundColor: const Color(0xFF15110A),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: _reveal.isCompleted ? _play : null,
                  child: Text(L('Maça çık'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _ClubCard extends StatelessWidget {
  const _ClubCard({required this.team, required this.onTap});
  final Item team;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final kit = clubKit(team, Colors.amber);
    final squad = clubSquad(team)!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GestureDetector(
        onTap: onTap,
        child: CustomPaint(
          painter: PixelFramePainter(edge: kit.primary, u: 3),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                SizedBox(width: 56, height: 50, child: CustomPaint(painter: PixelShirtPainter(kit))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(team.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 2),
                      Text(
                        Lf('GÜÇ {0}', {'0': clubPower(team).toStringAsFixed(1)}),
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFFE6B53A)),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          for (final p in squad)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Tooltip(message: p.name, child: PixelFaceIcon(p.name, size: 24)),
                            ),
                        ],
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

class _SquadColumn extends StatelessWidget {
  const _SquadColumn({required this.team, required this.you});
  final Item team;
  final bool you;

  static const _pos = ['FV', 'SL', 'SĞ', 'DF', 'KL'];

  @override
  Widget build(BuildContext context) {
    final kit = clubKit(team, Colors.amber);
    final squad = clubSquad(team)!;
    final head = <Widget>[
      SizedBox(width: 72, height: 62, child: CustomPaint(painter: PixelShirtPainter(kit))),
      const SizedBox(height: 6),
      if (isLand(context))
        FittedBox(fit: BoxFit.scaleDown, child: Text(team.name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900)))
      else
        Text(
          team.name,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900),
        ),
      Text(
        you ? L('SEN') : L('RAKİP'),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w900,
          letterSpacing: 2,
          color: you ? const Color(0xFFE6B53A) : Colors.white54,
        ),
      ),
    ];
    final list = <Widget>[
      for (var i = 0; i < squad.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              SizedBox(
                width: 20,
                child: Text(
                  _pos[i],
                  style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Colors.white54),
                ),
              ),
              PixelFaceIcon(squad[i].name, size: 18),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  squad[i].name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
    ];
    return CustomPaint(
      painter: PixelFramePainter(edge: you ? const Color(0xFFE6B53A) : kit.primary, u: 3, glow: true),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
        // Yatayda ekran alçak: forma solda, kadro sağda.
        child: isLand(context)
            ? Row(
                children: [
                  Expanded(flex: 2, child: Column(children: head)),
                  const SizedBox(width: 8),
                  Expanded(flex: 3, child: Column(children: list)),
                ],
              )
            : Column(children: [...head, const SizedBox(height: 8), ...list]),
      ),
    );
  }
}

/// Rakip seçimi açılmadan önce dönen kutu.
class _Mystery extends StatelessWidget {
  const _Mystery({required this.spin, required this.teams});
  final double spin;
  final List<Item> teams;

  @override
  Widget build(BuildContext context) {
    final t = teams[(spin * 14).floor() % teams.length];
    return CustomPaint(
      painter: PixelFramePainter(edge: const Color(0xFF3A3944), u: 3),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
        child: Column(
          children: [
            Opacity(
              opacity: 0.6,
              child: SizedBox(
                width: 72,
                height: 62,
                child: CustomPaint(painter: PixelShirtPainter(clubKit(t, Colors.grey))),
              ),
            ),
            const SizedBox(height: 6),
            Text('?', style: TextStyle(fontFamily: pixelFont, fontSize: 22, )),
          ],
        ),
      ),
    );
  }
}
