import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';
import '../game/bot.dart' show BotLevel, BotLevelTr;
import '../l10n/lang.dart';
import '../match/landscape.dart';
import '../match/match_audio.dart';
import '../widgets/common.dart';
import '../widgets/game_tutorial.dart' show PixelButton, PixelCard;
import '../widgets/sprites.dart';
import 'common_player.dart';
import 'mode_scaffold.dart';

const _sideColors = [Color(0xFF2F6FD6), Color(0xFFC8323C)];

/// Ortak Oyuncu kurulumu: spor, rakip, cevap biçimi ve hedef puan.
class CommonPlayerSetup extends StatefulWidget {
  const CommonPlayerSetup({super.key, this.data});

  /// Testler için hazır veri; yoksa uygulama paketinden okunur.
  final CommonData? data;

  @override
  State<CommonPlayerSetup> createState() => _CommonPlayerSetupState();
}

class _CommonPlayerSetupState extends State<CommonPlayerSetup> {
  CommonData? _data;
  String _sport = 'football';
  bool _local = false, _typed = false;
  BotLevel _level = BotLevel.normal;
  int _target = 3;

  @override
  void initState() {
    super.initState();
    _data = widget.data;
    if (_data == null) {
      CommonData.load().then((d) {
        if (mounted) setState(() => _data = d);
      });
    }
  }

  void _start() {
    final sport = _data?.sports[_sport];
    if (sport == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CommonPlayerScreen(sport: sport, local: _local, typed: _typed, level: _level, target: _target),
      ),
    );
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
            ModeHeader(title: L('Ortak Oyuncu'), subtitle: L('İkiniz birer takım seçin, ortak ismi ilk bulan kazanır')),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  _row(L('SPOR'), [
                    _chip(L('Futbol'), _sport == 'football', () => _sport = 'football'),
                    _chip(L('Basketbol'), _sport == 'basketball', () => _sport = 'basketball'),
                    _chip(L('Tenis'), _sport == 'tennis', () => _sport = 'tennis'),
                  ], note: _sport == 'tennis' ? L('Teniste takım yerine turnuva seçilir: ikisini de kazanan kim?') : null),
                  _row(L('RAKİP'), [
                    _chip(L('Bot'), !_local, () => _local = false),
                    _chip(L('Aynı telefon'), _local, () => _local = true),
                  ], note: _local ? L('Telefonu aranıza koyun: üstteki buton rakibin, alttaki senin.') : null),
                  if (!_local)
                    _row(L('ZORLUK'), [for (final l in BotLevel.values) _chip(l.label, _level == l, () => _level = l)]),
                  _row(L('CEVAP'), [
                    _chip(L('4 şıklı'), !_typed, () => _typed = false),
                    _chip(L('Yazarak'), _typed, () => _typed = true),
                  ], note: _typed ? L('Klavyendeki mikrofonla söyleyerek de cevap verebilirsin.') : L('Şıklar butona basınca açılır.')),
                  _row(L('KAÇ PUANDA BİTSİN'), [
                    for (final n in const [3, 5, 7]) _chip('$n', _target == n, () => _target = n),
                  ]),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 14 + pad.bottom),
              child: SizedBox(
                width: double.infinity,
                child: ModeButton(
                  primary: true,
                  icon: Icons.play_arrow_rounded,
                  label: L('BAŞLAT'),
                  onTap: _data == null ? null : _start,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String title, List<Widget> chips, {String? note}) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
    decoration: cardDecoration(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 1.2, color: EmuColors.gold)),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final (i, c) in chips.indexed) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: c)],
          ],
        ),
        if (note != null) ...[
          const SizedBox(height: 8),
          Text(note, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xB3FFFFFF))),
        ],
      ],
    ),
  );

  Widget _chip(String label, bool on, VoidCallback set) => GestureDetector(
    onTap: () => setState(set),
    child: Container(
      height: 48,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: on ? EmuColors.gold.withValues(alpha: 0.22) : const Color(0x40000000),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: on ? EmuColors.gold : const Color(0x22FFFFFF), width: on ? 2 : 1),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: on ? Colors.white : Colors.white70)),
      ),
    ),
  );
}

class CommonPlayerScreen extends StatefulWidget {
  const CommonPlayerScreen({
    super.key,
    required this.sport,
    this.local = false,
    this.typed = false,
    this.level = BotLevel.normal,
    this.target = 3,
    this.seed,
  });
  final CommonSport sport;

  /// Aynı telefonda iki kişi (yoksa rakip bot).
  final bool local;
  final bool typed;
  final BotLevel level;
  final int target;
  final int? seed;

  @override
  State<CommonPlayerScreen> createState() => _CommonPlayerScreenState();
}

class _CommonPlayerScreenState extends State<CommonPlayerScreen> with WidgetsBindingObserver {
  late final Random _rng = Random(widget.seed);
  late CommonMatch m = _fresh();
  final _audio = MatchAudio();
  final _text = TextEditingController();
  final _scroll = ScrollController();
  Timer? _timer;
  bool _showAll = false, _active = true;

  /// Botun sıradaki işine kalan süre (seçim, basma, cevap).
  double _botIn = 0;
  CommonPhase? _seen;
  int _seenTurn = -1, _seenSecond = 0;

  bool get _tennis => widget.sport.id == 'tennis';

  CommonMatch _fresh() => CommonMatch(sport: widget.sport, typed: widget.typed, target: widget.target, rng: _rng);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // İki kişi telefonu karşılıklı kullanır: yön sabit kalır.
    if (!widget.local) allowLandscape();
    _audio.start();
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) => _tick());
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    portraitOnly();
    _audio.dispose();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _active = state == AppLifecycleState.resumed;

  void _tick() {
    if (!_active || !mounted) return;
    m.tick(0.05);
    if (!widget.local && _botIn > 0) {
      _botIn -= 0.05;
      if (_botIn <= 0) _botAct();
    }
    _sync();
    if (m.phase == CommonPhase.ready || m.phase == CommonPhase.buzz || m.phase == CommonPhase.answer) setState(() {});
  }

  /// Aşama değiştiyse sesi çalar, botu kurar ve ekranı tazeler.
  void _sync() {
    final second = m.left.ceil();
    if (m.phase == CommonPhase.ready && second != _seenSecond) _audio.play('beep');
    _seenSecond = second;
    if (m.phase == _seen && m.turn == _seenTurn) return;
    final stolen = _seen == CommonPhase.answer && m.phase == CommonPhase.answer;
    _seen = m.phase;
    _seenTurn = m.turn;
    _text.clear();
    _showAll = false;
    _botIn = 0;
    switch (m.phase) {
      case CommonPhase.pickFirst || CommonPhase.pickSecond:
        if (m.picker == 1) _botIn = 1.4 + _rng.nextDouble();
      case CommonPhase.buzz:
        _audio.play('beep_go');
        // Cevap ne kadar ünlüyse bot o kadar çabuk basar.
        final fame = m.sport.common(m.teamA!, m.teamB!).first.fame;
        final ease = (1.35 - fame / 200).clamp(0.8, 1.35);
        final (from, span) = switch (widget.level) {
          BotLevel.easy => (8.0, 9.0),
          BotLevel.normal => (5.0, 6.5),
          BotLevel.hard => (2.6, 4.0),
        };
        _botIn = (from + _rng.nextDouble() * span) * ease;
      case CommonPhase.answer:
        _audio.play(stolen ? 'groan' : 'buzzer', volume: 0.8);
        if (m.turn == 1) _botIn = widget.typed ? 2.4 + _rng.nextDouble() * 2 : 1.3 + _rng.nextDouble();
      case CommonPhase.reveal:
        _audio.play(m.winner == null || (!widget.local && m.winner == 1) ? 'groan' : 'applause', volume: 0.8);
        if (m.winner == 0) HapticFeedback.mediumImpact();
      case CommonPhase.over:
        _audio.play('whistle_end');
      case CommonPhase.ready:
        break;
    }
    if (mounted) setState(() {});
  }

  void _botAct() {
    switch (m.phase) {
      case CommonPhase.pickFirst || CommonPhase.pickSecond:
        if (m.picker == 1) m.pick(m.offer[_rng.nextInt(m.offer.length)]);
      case CommonPhase.buzz:
        m.buzz(1);
      case CommonPhase.answer when m.turn == 1:
        final sure = switch (widget.level) { BotLevel.easy => 0.5, BotLevel.normal => 0.7, BotLevel.hard => 0.88 };
        final knows = _rng.nextDouble() < sure;
        if (widget.typed) {
          m.type(knows ? m.sport.common(m.teamA!, m.teamB!).first.name : '');
        } else {
          final right = m.sport.common(m.teamA!, m.teamB!);
          final open = m.options.where((o) => !m.crossed.contains(o) && right.contains(o) == knows).toList();
          m.choose(open[_rng.nextInt(open.length)]);
        }
      default:
        break;
    }
  }

  void _do(VoidCallback f) {
    f();
    _sync();
    setState(() {});
  }

  void _press(int side) {
    if (m.phase != CommonPhase.buzz) return;
    HapticFeedback.heavyImpact();
    _do(() => m.buzz(side));
  }

  String _name(int side) => side == 0 ? (widget.local ? L('1. OYUNCU') : L('SEN')) : (widget.local ? L('2. OYUNCU') : L('BOT'));

  /// Bu taraf bu telefonda dokunabilir mi?
  bool _human(int side) => side == 0 || widget.local;

  /// Karşılıklı oyunda üstteki oyuncunun ekranı ona dönük çizilir.
  Widget _facing(int side, Widget child) =>
      widget.local && side == 1 ? RotatedBox(quarterTurns: 2, child: child) : child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: homeTheme.bottom,
    body: TexturedSurface(
      theme: homeTheme,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            // Klavye açılınca alan kısalır; yön ekranın kendisinden okunur.
            final land = isLand(context);
            return Column(
              children: [
                _scoreBar(),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
                    child: switch (m.phase) {
                      CommonPhase.pickFirst || CommonPhase.pickSecond => _facing(m.picker, _pickView(land)),
                      CommonPhase.ready || CommonPhase.buzz => _buzzView(land),
                      CommonPhase.answer => widget.typed ? _typeView(land) : _facing(m.turn, _choiceView(land)),
                      CommonPhase.reveal => _revealView(land),
                      CommonPhase.over => _overView(),
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );

  Widget _scoreBar() {
    Widget side(int s) => Expanded(
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: _sideColors[s].withValues(alpha: 0.75), borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(_name(s), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white)),
              ),
            ),
            Text('${m.score[s]}', key: Key('score$s'), style: const TextStyle(fontSize: 24, height: 1.1, fontWeight: FontWeight.w900, color: Colors.white)),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 14, 2),
      child: Row(
        children: [
          IconButton(
            tooltip: L('Kapat'),
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const PixelIcon(Icons.close_rounded, size: 22, color: Colors.white),
          ),
          side(0),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(Lf('TUR {0}', {'0': m.round}), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: EmuColors.gold)),
          ),
          side(1),
        ],
      ),
    );
  }

  Widget _title(String t, {double size = 21, Color? color}) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(t, textAlign: TextAlign.center, style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, color: color ?? Colors.white)),
  );

  // ------------------------------------------------------------ takım seçimi
  Widget _pickView(bool land) {
    final mine = _human(m.picker);
    final first = m.teamA == null ? null : m.sport.teams[m.teamA!];
    final list = _showAll ? m.all : m.offer;
    return Column(
      children: [
        _title(
          mine
              ? Lf(_tennis ? '{0}: TURNUVANI SEÇ' : '{0}: TAKIMINI SEÇ', {'0': _name(m.picker)})
              : Lf('{0} seçiyor…', {'0': _name(m.picker)}),
          color: EmuColors.gold,
        ),
        if (first != null) ...[
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(L('Rakibin seçimi:'), style: const TextStyle(fontSize: 14, color: Color(0xCCFFFFFF))),
              const SizedBox(width: 8),
              TeamCrest(first, size: 34),
              const SizedBox(width: 6),
              Flexible(
                child: Text(L(first.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        Expanded(
          child: LayoutBuilder(
            builder: (_, b) {
              final cols = _showAll ? (land ? 6 : 3) : (land ? 4 : 2);
              final rows = (4 / cols).ceil();
              final h = _showAll ? 112.0 : (b.maxHeight - (rows - 1) * 10) / rows;
              return GridView.builder(
                key: ValueKey('${m.phase} $_showAll'),
                padding: EdgeInsets.zero,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  mainAxisExtent: h,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                itemCount: list.length,
                itemBuilder: (_, i) => _teamCard(list[i], mine),
              );
            },
          ),
        ),
        if (mine) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: PixelButton(
                  label: L('BAŞKA 4'),
                  height: 48,
                  fontSize: 16,
                  ramp: rampViolet,
                  onTap: () => _do(() {
                    _showAll = false;
                    m.redeal();
                  }),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PixelButton(
                  label: _showAll ? L('GERİ') : L('HEPSİ'),
                  height: 48,
                  fontSize: 16,
                  ramp: rampBlue,
                  onTap: () => setState(() => _showAll = !_showAll),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _teamCard(CommonTeam t, bool mine) => GestureDetector(
    key: Key('team${t.index}'),
    onTap: mine
        ? () {
            HapticFeedback.selectionClick();
            _do(() => m.pick(t));
          }
        : null,
    child: Container(
      padding: const EdgeInsets.all(8),
      decoration: cardDecoration(radius: 16),
      child: Column(
        children: [
          Expanded(child: LayoutBuilder(builder: (_, b) => Center(child: TeamCrest(t, size: min(b.maxHeight, b.maxWidth))))),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(L(t.name), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900))),
        ],
      ),
    ),
  );

  // ------------------------------------------------------------ buton
  Widget _pair({double size = 84}) {
    Widget one(int i) {
      final t = m.sport.teams[i];
      return Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TeamCrest(t, size: size),
            const SizedBox(height: 2),
            FittedBox(fit: BoxFit.scaleDown, child: Text(L(t.name), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900))),
          ],
        ),
      );
    }

    return Row(
      children: [
        one(m.teamA!),
        Text('+', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: EmuColors.gold)),
        one(m.teamB!),
      ],
    );
  }

  String get _question => _tennis
      ? L('İkisini de teklerde kazanan tenisçi kim?')
      : L(widget.sport.id == 'basketball' ? 'İki takımda da oynayan basketbolcu kim?' : 'İki takımda da oynayan futbolcu kim?');

  Widget _bar(double total) => ClipRRect(
    borderRadius: BorderRadius.circular(6),
    child: LinearProgressIndicator(
      value: (m.left / total).clamp(0, 1),
      minHeight: 8,
      backgroundColor: const Color(0x22FFFFFF),
      color: m.left > 3 ? EmuColors.gold : const Color(0xFFE5484D),
    ),
  );

  Widget _questionCard() {
    final ready = m.phase == CommonPhase.ready;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _pair(),
            const SizedBox(height: 6),
            Text(_question, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, height: 1.2, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            if (ready)
              Text('${m.left.ceil()}', style: TextStyle(fontSize: 40, height: 1, fontWeight: FontWeight.w900, color: EmuColors.gold))
            else
              SizedBox(height: 40, child: Center(child: _bar(CommonMatch.buzzSeconds))),
          ],
        ),
      ),
    );
  }

  Widget _buzzer(int side) => _BuzzButton(
    key: Key('buzz$side'),
    color: _sideColors[side],
    live: m.phase == CommonPhase.buzz,
    label: m.phase == CommonPhase.buzz ? L('BAS!') : L('HAZIR OL'),
    onPress: () => _press(side),
  );

  Widget _buzzView(bool land) {
    if (widget.local) {
      return Column(
        children: [
          Expanded(flex: 3, child: RotatedBox(quarterTurns: 2, child: _buzzer(1))),
          Expanded(flex: 4, child: Center(child: _questionCard())),
          Expanded(flex: 3, child: _buzzer(0)),
        ],
      );
    }
    if (land) {
      return Row(
        children: [
          Expanded(child: Center(child: _questionCard())),
          const SizedBox(width: 12),
          Expanded(child: _buzzer(0)),
        ],
      );
    }
    return Column(
      children: [
        Expanded(flex: 4, child: Center(child: _questionCard())),
        Expanded(flex: 5, child: _buzzer(0)),
      ],
    );
  }

  // ------------------------------------------------------------ cevap
  Widget _turnTitle() => _title(
    m.missed != null
        ? Lf('{0} bilemedi, hak {1} tarafında!', {'0': _name(m.missed!), '1': _name(m.turn)})
        : (_human(m.turn) ? Lf('{0} ÖNCE BASTI!', {'0': _name(m.turn)}) : Lf('{0} önce bastı, cevaplıyor…', {'0': _name(m.turn)})),
    color: EmuColors.gold,
  );

  Widget _choiceView(bool land) {
    final head = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _turnTitle(),
        const SizedBox(height: 8),
        _bar(CommonMatch.choiceSeconds),
        const SizedBox(height: 10),
        Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: 340, child: _pair()))),
      ],
    );
    final opts = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final (i, o) in m.options.indexed)
          Flexible(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: GestureDetector(
                key: Key('option$i'),
                onTap: _human(m.turn) && !m.crossed.contains(o) ? () => _do(() => m.choose(o)) : null,
                child: Opacity(
                  opacity: m.crossed.contains(o) ? 0.35 : 1,
                  child: Container(
                    constraints: const BoxConstraints(maxHeight: 64),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: m.crossed.contains(o) ? const Color(0xFF6E2229) : const Color(0x99000000),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _sideColors[m.turn], width: 2),
                    ),
                    child: _title(o.name, size: 20),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
    return land
        ? Row(children: [Expanded(child: Center(child: head)), const SizedBox(width: 14), Expanded(child: opts)])
        : Column(children: [Expanded(flex: 4, child: Center(child: head)), Expanded(flex: 6, child: opts)]);
  }

  Widget _typeView(bool land) {
    final sug = m.sport.suggest(_text.text);
    void send(String s) {
      if (foldName(s).length < 3) return;
      _do(() => m.type(s));
    }

    // Klavye açıkken kısa ekrana sığsın diye kayar.
    return SingleChildScrollView(
      controller: _scroll,
      child: Column(
        children: [
          _turnTitle(),
          const SizedBox(height: 6),
          _bar(CommonMatch.typeSeconds),
          const SizedBox(height: 8),
          if (!land) SizedBox(width: 320, child: _pair(size: 52)),
          if (_human(m.turn)) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: ValueKey('answer${m.round}-${m.turn}'),
                    controller: _text,
                    autofocus: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white),
                    decoration: InputDecoration(
                      hintText: L('Adını ya da soyadını yaz'),
                      hintStyle: const TextStyle(fontSize: 16, color: Color(0x80FFFFFF)),
                      filled: true,
                      fillColor: const Color(0x99000000),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onChanged: (_) => setState(() {}),
                    // Klavye kapanmadan önce boş gönderim hakkı yakmasın.
                    onEditingComplete: () {},
                    onSubmitted: send,
                  ),
                ),
                const SizedBox(width: 8),
                PixelButton(width: 84, height: 54, fontSize: 16, label: L('TAMAM'), onTap: () => send(_text.text)),
              ],
            ),
            for (final p in sug)
              GestureDetector(
                onTap: () => send(p.name),
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: cardDecoration(radius: 12),
                  child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                ),
              ),
          ],
        ],
      ),
    );
  }

  // ------------------------------------------------------------ sonuç
  Widget _revealView(bool land) {
    final all = m.sport.common(m.teamA!, m.teamB!);
    final others = all.where((p) => p != m.found).take(8).toList();
    final w = m.winner;
    final last = m.score.any((s) => s >= m.target);
    return Column(
      children: [
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              child: PixelCard(
                maxWidth: land ? 560 : 360,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _title(
                      w == null ? L('KİMSE BİLEMEDİ') : Lf('PUAN: {0}', {'0': _name(w)}),
                      size: 23,
                      color: w == null ? Colors.white : EmuColors.gold,
                    ),
                    if (m.found != null) ...[const SizedBox(height: 4), _title(m.found!.name, size: 26)],
                    const SizedBox(height: 10),
                    _pair(size: 48),
                    if (others.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        w == null ? L('Doğru cevaplar') : L('Diğer doğru cevaplar'),
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: EmuColors.gold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          for (final p in others) p.name,
                          if (all.length > others.length + (w == null ? 0 : 1))
                            Lf('+{0} isim daha', {'0': all.length - others.length - (w == null ? 0 : 1)}),
                        ].join(' · '),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 15, height: 1.35, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        PixelButton(width: 260, label: last ? L('SONUÇ') : L('SONRAKİ TUR'), onTap: () => _do(m.next)),
      ],
    );
  }

  Widget _overView() {
    final w = m.score[0] > m.score[1] ? 0 : 1;
    final good = widget.local || w == 0;
    return Center(
      child: SingleChildScrollView(
        child: PixelCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Sprite(good ? 'trophy' : 'medal', size: 72, shadow: false),
              const SizedBox(height: 8),
              _title(
                widget.local ? Lf('{0} KAZANDI!', {'0': _name(w)}) : (good ? L('KAZANDIN!') : L('KAYBETTİN')),
                size: 25,
                color: good ? EmuColors.gold : Colors.white,
              ),
              Text('${m.score[0]} – ${m.score[1]}', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              PixelButton(width: 240, label: L('TEKRAR OYNA'), onTap: () => _do(() => m = _fresh())),
              const SizedBox(height: 8),
              PixelButton(width: 240, label: L('ÇIK'), ramp: rampViolet, onTap: () => Navigator.of(context).pop()),
            ],
          ),
        ),
      ),
    );
  }
}

/// Yarışma butonu. Parmak değdiği an basılmış sayılır (kaldırmayı beklemez).
class _BuzzButton extends StatelessWidget {
  const _BuzzButton({super.key, required this.color, required this.live, required this.label, required this.onPress});
  final Color color;
  final bool live;
  final String label;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: Center(
      child: AspectRatio(
        aspectRatio: 1,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) => onPress(),
          child: Opacity(
            opacity: live ? 1 : 0.45,
            child: Container(
              margin: const EdgeInsets.all(6),
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 18),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFF1A1522),
                boxShadow: [BoxShadow(color: Color(0x88000000), blurRadius: 14, offset: Offset(0, 6))],
              ),
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 4),
                  gradient: RadialGradient(
                    center: const Alignment(-0.3, -0.5),
                    colors: [Color.lerp(color, Colors.white, 0.35)!, color, Color.lerp(color, Colors.black, 0.35)!],
                  ),
                ),
                child: FittedBox(child: Text(label, style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: Colors.white))),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Özgün piksel arma: yalnız takımın renkleri ve kısaltması (gerçek logo değil).
class TeamCrest extends StatelessWidget {
  const TeamCrest(this.team, {super.key, required this.size});
  final CommonTeam team;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _CrestPainter(team),
      child: Align(
        alignment: const Alignment(0, -0.12),
        child: Container(
          width: size * 0.66,
          height: size * 0.3,
          color: const Color(0xE6151515),
          padding: EdgeInsets.symmetric(horizontal: size * 0.03),
          child: FittedBox(
            child: Text(team.short, style: const TextStyle(fontSize: 30, height: 1.15, fontWeight: FontWeight.w900, color: Colors.white)),
          ),
        ),
      ),
    ),
  );
}

class _CrestPainter extends CustomPainter {
  _CrestPainter(this.t);
  final CommonTeam t;
  static const _n = 24;

  static bool _inside(int x, int y) {
    if (y < 1 || y > 22 || x < 2 || x > 21) return false;
    if (y > 13) return (x - 11.5).abs() <= 10 - (y - 13) * 1.05;
    return true;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / _n;
    final p = Paint()..isAntiAlias = false;
    for (var y = 0; y < _n; y++) {
      for (var x = 0; x < _n; x++) {
        if (!_inside(x, y)) continue;
        final edge = !_inside(x - 1, y) || !_inside(x + 1, y) || !_inside(x, y - 1) || !_inside(x, y + 1);
        final second = switch (t.pattern) {
          1 => x > 11,
          2 => ((x - 2) ~/ 4).isOdd,
          3 => y >= 5 && y <= 14,
          _ => false,
        };
        p.color = edge ? const Color(0xFFC9A227) : (second ? t.b : t.a);
        canvas.drawRect(Rect.fromLTWH(x * u, y * u, u + 0.4, u + 0.4), p);
      }
    }
  }

  @override
  bool shouldRepaint(_CrestPainter old) => old.t != t;
}
