import '../l10n/lang.dart';
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import '../online/match_link.dart';
import '../online/pick_sync.dart';
import 'combat_match.dart';
import 'football_match.dart';
import 'landscape.dart';
import 'player_look.dart';
import '../widgets/rating_badge.dart';
import '../widgets/game_tutorial.dart';
import 'ratings.dart';
import 'tournament_screen.dart' show trUpper, PixelFramePainter, PixelVs;
import 'match_pause.dart';

/// Bireysel sporlarda maç öncesi seçim: maça hangi sporcunla çıkacağını sen
/// seçersin, rakip de gizlice seçer; seçimler aynı anda açılır.
class AthletePickScreen extends StatefulWidget {
  AthletePickScreen({
    super.key,
    required this.me,
    required this.rival,
    required this.play,
    this.tournament,
    this.title = 'SPORCUNU SEÇ',
    this.question = 'Bu maça hangi sporcunla çıkıyorsun?',
    this.hint,
    this.info,
    this.footer,
    this.portrait,
    this.link,
  });

  /// Çevrimiçi: rakip kendi telefonunda seçer.
  final MatchLink? link;
  final MatchTeam me, rival;
  final String? tournament;
  final String title, question;
  final String? hint;

  /// Kartta adın altındaki satır (branş, güç…).
  final String Function(Item it)? info;

  /// Seçimler açılınca altta görünen satır.
  final String Function(Item mine)? footer;

  /// Sporcu yerine başka bir şey seçiliyorsa resmi (EMU karakterleri).
  final Widget Function(Item it, double size)? portrait;

  /// Seçilen sporcularla maçı kurar.
  final Widget Function(MatchTeam me, MatchTeam rival) play;

  @override
  State<AthletePickScreen> createState() => _CombatPickScreenState();
}

/// Bireysel sporda takımında birden çok sporcu varsa seçim ekranı, yoksa maç.
Widget pickOrPlay({
  required MatchTeam me,
  required MatchTeam rival,
  required Widget Function(MatchTeam me, MatchTeam rival) play,
  String? tournament,
  String title = 'SPORCUNU SEÇ',
  String question = 'Bu maça hangi sporcunla çıkıyorsun?',
  String Function(Item it)? info,
  Widget Function(Item it, double size)? portrait,
  MatchLink? link,
}) {
  final mine = me.items.whereType<Item>().toList(), theirs = rival.items.whereType<Item>().toList();
  // Çevrimiçide ikisi de aynı ekrandan geçer: biri maçta öbürünü beklemesin.
  final single = link == null ? mine.length < 2 : mine.length < 2 && theirs.length < 2;
  if (single || mine.isEmpty || theirs.isEmpty) return play(me, rival);
  return AthletePickScreen(me: me, rival: rival, play: play, tournament: tournament, title: title, question: question, info: info, portrait: portrait, link: link);
}

/// Karışık "Dövüş Sporları" ve branş kategorileri: dövüşçünü seçersin; karışık
/// kategoride maç seçtiğin dövüşçünün branşında (ring, kafes, minder, tatami) oynanır.
class CombatPickScreen extends StatelessWidget {
  const CombatPickScreen({super.key, required this.me, required this.rival, this.tournament});
  final MatchTeam me, rival;
  final String? tournament;

  MatchTeam _solo(MatchTeam t, Item f) =>
      MatchTeam(name: t.name, color: t.color, items: [f], formation: t.formation, kit: t.kit, arena: true);

  @override
  Widget build(BuildContext context) => AthletePickScreen(
    me: me,
    rival: rival,
    tournament: tournament,
    title: L('DÖVÜŞÇÜNÜ SEÇ'),
    question: L('Bu maça hangi dövüşçünle çıkıyorsun?'),
    hint: Lf('{0} de gizlice seçiyor. Maç senin dövüşçünün branşında oynanır.', {'0': rival.name}),
    info: _fighterInfo,
    footer: (f) => '${Discipline.of(f).title} • ${_arenaName(Discipline.of(f))}',
    play: (a, b) => PausableMatch(
      child: CombatMatchScreen(me: _solo(a, a.lead!), rival: _solo(b, b.lead!), tournament: tournament),
    ),
  );
}

String _fighterInfo(Item f) {
  final d = Discipline.of(f);
  return '${d == Discipline.fencing ? L(d.title) : fighterClass(f)} • ${L(_arenaName(d))}${Rating.of(f) != null ? '' : '   ${L('GÜÇ')} ${fighterPower(f).toStringAsFixed(1)}'}\n${L('Tuşlar')}: ${L(d.light)} / ${L(d.heavy)}${d.takedown ? ' / ${L('YERE AL')}' : ''}';
}

/// Çevrimiçi dövüşten önce maç ekranının üstünde açılan seçim: iki telefon da
/// kendi dövüşçüsünü seçer, seçen arkadaşını bekler.
class OnlineFighterPick extends StatelessWidget {
  const OnlineFighterPick({super.key, required this.me, required this.rival, required this.host, required this.left, required this.picked, required this.onPick});
  final MatchTeam me, rival;
  final bool host;

  /// Kalan saniye; dolunca en güçlü dövüşçü çıkar.
  final int left;
  final Item? picked;
  final ValueChanged<Item> onPick;

  @override
  Widget build(BuildContext context) {
    final p = picked;
    return ColoredBox(
      color: const Color(0xFF0B0A0E),
      child: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: p != null
                  ? Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _Big(fighter: p, color: me.color, team: me.name, you: true, sub: L(Discipline.of(p).title)),
                            const SizedBox(height: 22),
                            const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFFE6B53A))),
                            const SizedBox(height: 12),
                            Text(Lf('{0} seçiyor…', {'0': rival.name}), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)),
                          ],
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 44),
                          child: Text(
                            L('Bu maça hangi dövüşçünle çıkıyorsun?'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          Lf(host ? '{0} de gizlice seçiyor. Maç senin dövüşçünün branşında oynanır.' : '{0} de gizlice seçiyor. Maç onun dövüşçüsünün branşında oynanır.', {'0': rival.name}),
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.7)),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          Lf('Kalan süre: {0} sn. Seçmezsen en güçlün çıkar.', {'0': left}),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFFE6B53A)),
                        ),
                        const SizedBox(height: 16),
                        ...pickCards(context, [
                          for (final f in me.items.whereType<Item>()) _FighterCard(fighter: f, color: me.color, info: _fighterInfo(f), onTap: () => onPick(f)),
                        ]),
                      ],
                    ),
            ),
            Positioned(top: 12, left: 12, child: PixelCloseButton(onTap: () => Navigator.pop(context))),
          ],
        ),
      ),
    );
  }
}

double fighterPower(Item it) => it.scores.isEmpty ? 0 : it.scores.values.fold<double>(0, (a, b) => a + b) / it.scores.length;

class _CombatPickScreenState extends State<AthletePickScreen> with SingleTickerProviderStateMixin {
  late final List<Item> _mine = [for (final i in widget.me.items) ?i];
  late final List<Item> _theirs = [for (final i in widget.rival.items) ?i];
  Item? _myPick, _theirPick;
  late final AnimationController _reveal = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  final _rng = Random();

  @override
  void initState() {
    super.initState();
    // Maç gibi seçim ekranı da isteğe bağlı yan çevrilir.
    allowLandscape(this);
    final l = widget.link;
    if (l != null) {
      final s = _sync = PickSync(l)..onChange = _onSync;
      unawaited(s.open().catchError((_) {}));
    }
  }

  PickSync? _sync;
  Timer? _auto;

  Item _best(List<Item> l) => l.reduce((a, b) => fighterPower(a) >= fighterPower(b) ? a : b);

  void _onSync() {
    final s = _sync!;
    if (!mounted || _theirPick != null) return;
    if (_myPick == null && s.left == 0) return _choose(_best(_mine));
    if (_myPick != null && (s.ready || s.alone)) {
      return _open(_theirs.firstWhere((x) => x.id == s.theirs, orElse: () => _best(_theirs)));
    }
    setState(() {});
  }

  void _open(Item theirs) {
    setState(() => _theirPick = theirs);
    _reveal.forward();
    // Biri "Maça çık"a basmayı unutursa öbürü maçta beklemesin.
    if (_sync != null) _auto = Timer(const Duration(seconds: 6), _play);
  }

  @override
  void dispose() {
    portraitOnly(this);
    _auto?.cancel();
    unawaited(_sync?.close());
    _reveal.dispose();
    super.dispose();
  }

  void _choose(Item f) {
    if (_myPick != null || _theirs.isEmpty) return;
    HapticFeedback.mediumImpact();
    if (_sync != null) {
      _sync!.mine = f.id;
      return setState(() => _myPick = f);
    }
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
    _myPick = f;
    _open(pick);
  }

  bool _gone = false;

  Future<void> _play() async {
    if (_gone || !mounted) return;
    _gone = true;
    _auto?.cancel();
    unawaited(_sync?.close());
    final res = await Navigator.of(context).push<(int, int)?>(
      MaterialPageRoute(builder: (_) => widget.play(widget.me.withLead(_myPick!), widget.rival.withLead(_theirPick!))),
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
      toolbarHeight: isLand(context) ? 44 : null,
      title: Text(
        widget.tournament == null ? widget.title : trUpper(widget.tournament!),
        style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3),
      ),
    ),
    body: SafeArea(child: _myPick == null ? _pickView() : (_theirPick == null ? _waitView() : _revealView())),
  );

  /// Seçtin, arkadaşın hâlâ seçiyor.
  Widget _waitView() => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Big(portrait: widget.portrait, fighter: _myPick!, color: widget.me.color, team: widget.me.name, you: true, sub: _sub(_myPick!)),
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

  Widget _pickView() {
    if (_mine.isEmpty || _theirs.isEmpty) return Center(child: Text(L('Sporcu yok.')));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      children: [
        Text(
          widget.question,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 4),
        Text(
          widget.hint ?? Lf('{0} de gizlice seçiyor.', {'0': widget.rival.name}),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.7)),
        ),
        if (_sync != null)
          Text(
            Lf('Kalan süre: {0} sn. Seçmezsen en güçlün çıkar.', {'0': _sync!.left}),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFFE6B53A)),
          ),
        const SizedBox(height: 16),
        ...pickCards(context, [
          for (final f in _mine)
            _FighterCard(
              portrait: widget.portrait,
              fighter: f,
              color: widget.me.color,
              info: widget.info?.call(f) ?? (Rating.of(f) != null ? '' : Lf('GÜÇ {0}', {'0': fighterPower(f).toStringAsFixed(1)})),
              onTap: () => _choose(f),
            ),
        ]),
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
      // Gizli seçim dönerken rakibin dövüşçüleri sırayla yanıp söner.
      final spin = _theirs[(k * 14).floor() % _theirs.length];
      return Column(
        children: [
          Expanded(
            child: Center(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: _fit(land, _Big(portrait: widget.portrait, fighter: _myPick!, color: widget.me.color, team: widget.me.name, you: true, sub: _sub(_myPick!)))),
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
                      child: _fit(land, _Big(portrait: widget.portrait, fighter: shown ? _theirPick! : spin, color: widget.rival.color, team: widget.rival.name, you: false, sub: _sub(shown ? _theirPick! : spin))),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_reveal.isCompleted && widget.footer != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                widget.footer!(_myPick!),
                style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFE6B53A), letterSpacing: 1.5),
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

extension on _CombatPickScreenState {
  /// Yatayda ekran alçak: sporcu bloğu taşmak yerine sığacak kadar küçülür.
  Widget _fit(bool land, Widget big) => land ? FittedBox(fit: BoxFit.scaleDown, child: big) : big;

  String _sub(Item f) => widget.footer?.call(f).split(' • ').first ?? Lf('GÜÇ {0}', {'0': fighterPower(f).toStringAsFixed(1)});
}

String _arenaName(Discipline d) => switch (d) {
  Discipline.boxing => L('RİNG'),
  Discipline.mma => L('KAFES'),
  Discipline.wrestling => L('MİNDER'),
  Discipline.fencing => L('PİST'),
  _ => L('TATAMİ'),
};

class _FighterCard extends StatelessWidget {
  const _FighterCard({this.portrait, required this.fighter, required this.color, required this.onTap, required this.info});
  final Item fighter;
  final Widget Function(Item it, double size)? portrait;
  final String info;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lines = info.split('\n');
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
                portrait?.call(fighter, 76) ?? PixelFaceIcon(fighter.name, size: 50),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(fighter.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 2),
                      if (Rating.of(fighter) != null) Padding(padding: const EdgeInsets.only(bottom: 2), child: FittedBox(fit: BoxFit.scaleDown, child: RatingLine(fighter))),
                      if (lines.first.isNotEmpty) Text(
                        lines.first,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFFE6B53A)),
                      ),
                      if (lines.length > 1) ...[
                        const SizedBox(height: 4),
                        Text(
                          lines[1],
                          style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.6)),
                        ),
                      ],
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
  const _Big({this.portrait, required this.fighter, required this.color, required this.team, required this.you, required this.sub});
  final Item fighter;
  final Widget Function(Item it, double size)? portrait;
  final String sub;
  final Color color;
  final String team;
  final bool you;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        you ? L('SEN') : trUpper(team),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: color, letterSpacing: 2),
      ),
      const SizedBox(height: 10),
      portrait?.call(fighter, 130) ?? PixelFaceIcon(fighter.name, size: 96),
      const SizedBox(height: 10),
      Text(
        fighter.name,
        textAlign: TextAlign.center,
        maxLines: 2,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
      ),
      const SizedBox(height: 4),
      Text(
        sub,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white.withValues(alpha: 0.7)),
      ),
    ],
  );
}
