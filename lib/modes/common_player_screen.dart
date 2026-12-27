import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../core/wallet.dart';
import '../game/bot.dart' show BotLevel;
import '../l10n/lang.dart';
import '../match/landscape.dart';
import '../match/match_audio.dart';
import '../online/moderation.dart';
import '../widgets/character_avatar.dart';
import '../widgets/common.dart';
import '../widgets/confetti.dart';
import '../widgets/emu_coin.dart';
import '../widgets/game_tutorial.dart' show PixelButton, PixelCard;
import '../widgets/name_sheet.dart' show playerDisplayName;
import '../widgets/pixel_dialog.dart';
import '../widgets/slow_loop.dart';
import '../widgets/sprites.dart';
import 'common_player.dart';
import 'common_player_online.dart';
import 'mode_scaffold.dart';

const commonSideColors = [Color(0xFF2F6FD6), Color(0xFFC8323C)];

/// Bot rakipler: karakter, ad ve huyu.
const commonBots = <BotLevel, (String, String, String)>{
  BotLevel.easy: ('vrak', 'Vrak', 'Yavaş basar, sık yanılır'),
  BotLevel.normal: ('bip', 'Bip', 'Çoğunu bilir, eli hızlı'),
  BotLevel.hard: ('kral', 'Kral Emu', 'Anında basar, zor yanılır'),
};

/// Bot başına galibiyet sayısı (bu telefonda).
abstract final class CommonWins {
  static String _key(BotLevel l) => 'common_wins_${l.name}';
  static int of(BotLevel l) => AppSettings.instance.prefs.getInt(_key(l)) ?? 0;
  static void add(BotLevel l) => AppSettings.instance.prefs.setInt(_key(l), of(l) + 1);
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
    this.duel,
    this.intro = true,
  });
  final CommonSport sport;

  /// Aynı telefonda iki kişi (yoksa rakip bot).
  final bool local;
  final bool typed;
  final BotLevel level;
  final int target;
  final int? seed;

  /// Çevrimiçi maç; bağlantıyı bu ekran kapatır.
  final CommonDuel? duel;

  /// Karşılaşma sahnesi gösterilsin mi.
  final bool intro;

  @override
  State<CommonPlayerScreen> createState() => _CommonPlayerScreenState();
}

class _CommonPlayerScreenState extends State<CommonPlayerScreen> with WidgetsBindingObserver {
  late final Random _rng = Random(widget.seed);
  late CommonMatch _own = _fresh();
  CommonDuel? get _duel => widget.duel;
  bool get _bot => _duel == null && !widget.local;
  CommonMatch get m => _duel?.m ?? _own;
  late double _introLeft = widget.intro ? 2.6 : 0;
  late final _me = characterById(Wallet.instance.selected) ?? characters.first;
  final _audio = MatchAudio();
  final _text = TextEditingController();
  final _scroll = ScrollController();
  Timer? _timer;
  bool _showAll = false, _active = true;

  /// Son dokunulan takım rakibin gizli seçimiyle eşleşmedi.
  bool _refused = false;

  /// Çevrimiçi: hamle yollandı, karşılığı bekleniyor.
  bool _sent = false;

  /// Botun sıradaki işine kalan süre (seçim, basma, cevap).
  double _botIn = 0;
  CommonPhase? _seen;
  int _seenTurn = -1, _seenSecond = 0;

  late final _info = CommonSportInfo.of(widget.sport.id);

  CommonMatch _fresh() => CommonMatch(sport: widget.sport, typed: widget.typed, target: widget.target, rng: _rng);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // İki kişi telefonu karşılıklı kullanır: yön sabit kalır.
    if (!widget.local) allowLandscape();
    _duel?.onRestart = () => _seen = null;
    _audio.start();
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) => _tick());
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _duel?.close();
    portraitOnly();
    _audio.dispose();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _active = state == AppLifecycleState.resumed;

  void _tick() {
    if (!mounted) return;
    final d = _duel;
    if (d == null && !_active) return;
    if (_introLeft > 0) {
      _introLeft -= 0.05;
      if (_introLeft <= 0) setState(() {});
      // Çevrimiçide sahne sürerken de mesajlar akar; ilk seçim süresi uzundur.
      if (d == null) return;
    }
    if (d != null) {
      d.tick(0.05);
      _sync();
      return setState(() {});
    }
    m.tick(0.05);
    if (_bot && _botIn > 0) {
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
    _sent = false;
    _showAll = false;
    _refused = false;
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
        if (_bot && m.score[0] > m.score[1]) CommonWins.add(widget.level);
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
    if (!mounted) return;
    _sync();
    setState(() {});
  }

  void _press(int side) {
    if (m.phase != CommonPhase.buzz) return;
    HapticFeedback.heavyImpact();
    if (_sent) return;
    _do(() {
      if (_duel == null) {
        m.buzz(side);
      } else {
        _sent = true;
        _duel!.buzz();
      }
    });
  }

  void _choose(CommonPlayer p) {
    if (_sent) return;
    _do(() {
      _sent = _duel != null;
      _duel != null ? _duel!.choose(p) : m.choose(p);
    });
  }

  String _name(int side) {
    if (widget.local) return L(side == 0 ? '1. OYUNCU' : '2. OYUNCU');
    if (side == 0) return L('SEN');
    return _duel?.rival.name ?? commonBots[widget.level]!.$2;
  }

  EmuCharacter? _char(int side) {
    if (side == 0) return _me;
    if (widget.local) return null;
    return _duel?.rival.character ?? characterById(commonBots[widget.level]!.$1);
  }

  /// Karşı tarafın takma adını gizleme (yalnız çevrimiçi).
  Future<void> _blockSheet() async {
    final user = _duel?.rival.user ?? '';
    if (user.isEmpty) return;
    final off = Blocklist.isBlocked(user);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => PixelAlertDialog(
        title: Text(_duel!.rival.name),
        content: Text(off ? L('Engeli kaldırmak ister misin?') : L('Bu oyuncuyu engellemek ister misin? Adı gizlenir ve rastgele eşleşmede karşına çıkmaz.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(L('Hayır'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(off ? L('Engeli kaldır') : L('Engelle'))),
        ],
      ),
    );
    if (ok != true) return;
    off ? await Blocklist.unblock(user) : await Blocklist.block(user);
    if (mounted) setState(() {});
  }

  /// Bu taraf bu telefonda dokunabilir mi?
  bool _human(int side) => side == 0 || widget.local;

  /// Karşılıklı oyunda üstteki oyuncunun ekranı ona dönük çizilir.
  Widget _facing(int side, Widget child) =>
      widget.local && side == 1 ? RotatedBox(quarterTurns: 2, child: child) : child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: homeTheme.bottom,
    body: Stack(
      children: [
        Positioned.fill(child: _body()),
        if (m.phase == CommonPhase.over && (widget.local || m.score[0] > m.score[1]))
          const Positioned.fill(child: IgnorePointer(child: ConfettiRain())),
        if (_introLeft > 0)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _introLeft = 0),
              child: _VsScene(
                names: [widget.local ? _name(0) : playerDisplayName(), _name(1)],
                chars: [_char(0), _char(1)],
                note: '${L(widget.typed ? 'Yazarak' : '4 şıklı')} · ${Lf('{0} puanda biter', {'0': widget.target})}',
              ),
            ),
          ),
        ..._netLayer(),
      ],
    ),
  );

  /// Çevrimiçi durum: kopukluk şeridi ya da rakibin ayrılması.
  List<Widget> _netLayer() {
    final d = _duel;
    if (d == null) return const [];
    final gone = d.peerLeft || d.link.peerGone;
    if (gone && m.phase != CommonPhase.over) {
      return [
        Positioned.fill(
          child: ColoredBox(
            color: const Color(0xCC000000),
            child: Center(
              child: PixelCard(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Sprite('trophy', size: 64, shadow: false),
                    const SizedBox(height: 8),
                    _title(L('KAZANDIN!'), size: 25, color: EmuColors.gold),
                    Text(L('Rakip maçtan ayrıldı.'), style: const TextStyle(fontSize: 16)),
                    const SizedBox(height: 14),
                    PixelButton(width: 220, label: L('ÇIK'), onTap: () => Navigator.of(context).pop()),
                  ],
                ),
              ),
            ),
          ),
        ),
      ];
    }
    if (!gone && (d.link.peerLost || !d.link.connected || !d.synced)) {
      return [
        Positioned(
          left: 40,
          right: 40,
          bottom: MediaQuery.paddingOf(context).bottom + 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(color: const Color(0xF0301018), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE5484D))),
            child: Text(
              !d.link.connected ? L('Bağlantın koptu, yeniden bağlanılıyor…') : (d.synced ? L('Rakip bekleniyor…') : L('Bağlanılıyor…')),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ];
    }
    return const [];
  }

  Widget _body() => TexturedSurface(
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
  );

  Widget _scoreBar() {
    Widget side(int s) {
      final c = commonSideColors[s];
      final ch = _char(s);
      final active = switch (m.phase) {
        CommonPhase.pickFirst || CommonPhase.pickSecond => m.picker == s,
        CommonPhase.answer => m.turn == s,
        CommonPhase.reveal => m.winner == s,
        _ => false,
      };
      final info = Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: s == 0 ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(_name(s), style: const TextStyle(fontSize: 14, height: 1.1, fontWeight: FontWeight.w900, color: Colors.white)),
            ),
            const SizedBox(height: 4),
            // Hedefe kalan yol: dolan noktalar.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  for (var k = 0; k < widget.target; k++)
                    Container(
                      width: 10,
                      height: 10,
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: k < m.score[s] ? EmuColors.gold : const Color(0x40000000),
                        border: Border.all(color: Colors.white70),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
      final face = ch == null ? null : SizedBox(width: 38, height: 44, child: FittedBox(child: CharacterAvatar(ch, size: 44, aura: false, animate: false, arms: false)));
      return Expanded(
        child: GestureDetector(
          onTap: s == 1 && _duel != null ? _blockSheet : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: s == 0 ? [c, Color.lerp(c, Colors.black, 0.55)!] : [Color.lerp(c, Colors.black, 0.55)!, c]),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: active ? EmuColors.gold : const Color(0x33FFFFFF), width: active ? 2.4 : 1),
              boxShadow: active ? [BoxShadow(color: EmuColors.gold.withValues(alpha: 0.4), blurRadius: 12)] : null,
            ),
            child: Row(children: s == 0 ? [?face, const SizedBox(width: 5), info] : [info, const SizedBox(width: 5), ?face]),
          ),
        ),
      );
    }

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
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${m.score[0]}–${m.score[1]}', style: const TextStyle(fontSize: 22, height: 1.05, fontWeight: FontWeight.w900, color: Colors.white)),
                Text(Lf('TUR {0}', {'0': m.round}), style: TextStyle(fontSize: 11, height: 1.1, fontWeight: FontWeight.w900, color: EmuColors.gold)),
              ],
            ),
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
    final list = _showAll ? m.listed : m.offer;
    return Column(
      children: [
        _title(
          mine
              ? Lf(_info.pick, {'0': _name(m.picker)})
              : Lf('{0} seçiyor…', {'0': _name(m.picker)}),
          color: EmuColors.gold,
        ),
        if (first != null) ...[
          const SizedBox(height: 4),
          // Rakibin seçimi, ikisi de seçene kadar gizli kalır.
          if (_refused)
            SizedBox(
              height: 34,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(L('Bu eşleşme olmuyor, başkasını seç'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFFFF9A8A))),
                ),
              ),
            )
          else Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(L(mine ? 'Rakibin seçimi:' : 'Senin seçimin:'), style: const TextStyle(fontSize: 14, color: Color(0xCCFFFFFF))),
              const SizedBox(width: 8),
              if (mine) const HiddenCrest(size: 34) else TeamCrest(first, size: 34),
              const SizedBox(width: 6),
              Flexible(
                child: Text(mine ? L('Gizli') : L(first.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              ),
            ],
          ),
        ],
        if (_duel != null) ...[const SizedBox(height: 6), _bar(CommonMatch.pickSeconds)],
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
                    _showAll = _refused = false;
                    _duel != null ? _duel!.redeal() : m.redeal();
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
                  onTap: () => setState(() {
                    _showAll = !_showAll;
                    _refused = false;
                  }),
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
            if (_sent) return;
            if (!m.all.contains(t)) return setState(() => _refused = true);
            _do(() {
              _sent = _duel != null;
              _duel != null ? _duel!.pick(t) : m.pick(t);
            });
          }
        : null,
    child: Container(
      padding: const EdgeInsets.all(8),
      decoration: cardDecoration(radius: 16),
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (_, b) {
                final size = min(b.maxHeight, b.maxWidth);
                // Rakip seçerken önündeki takımlar da kapalı durur.
                return Center(child: mine ? TeamCrest(t, size: size) : HiddenCrest(size: size));
              },
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(mine ? L(t.name) : '?', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900))),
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

  String get _question => L(_info.question);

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
            SizedBox(
              height: 92,
              child: Center(child: ready ? _PixelCount(m.left.ceil().clamp(1, 3)) : _bar(CommonMatch.buzzSeconds)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buzzer(int side) => _BuzzButton(
    key: Key('buzz$side'),
    color: commonSideColors[side],
    live: m.phase == CommonPhase.buzz,
    label: m.phase == CommonPhase.buzz ? (_sent ? L('BASTIN!') : L('BAS!')) : L('HAZIR OL'),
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
        Expanded(flex: 3, child: _rivalThinking()),
        Expanded(flex: 5, child: Center(child: _questionCard())),
        Expanded(flex: 6, child: _buzzer(0)),
      ],
    );
  }

  /// Rakip, sahnenin üstünde canlı durur ve düşünür.
  Widget _rivalThinking() {
    final c = _char(1)!;
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CharacterAvatar(c, size: 78, aura: false),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                  bottomRight: Radius.circular(16),
                  bottomLeft: Radius.circular(3),
                ),
              ),
              child: Text(
                m.phase == CommonPhase.ready ? L('Hazırım!') : L('Düşünüyorum…'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF1A1522)),
              ),
            ),
          ],
        ),
      ),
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
                onTap: _human(m.turn) && !m.crossed.contains(o) ? () => _choose(o) : null,
                child: Opacity(
                  opacity: m.crossed.contains(o) ? 0.35 : 1,
                  child: Container(
                    constraints: const BoxConstraints(maxHeight: 64),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: m.crossed.contains(o) ? const Color(0xFF6E2229) : const Color(0x99000000),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: commonSideColors[m.turn], width: 2),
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
      if (_sent) return;
      _do(() {
        _sent = _duel != null;
        _duel != null ? _duel!.type(s) : m.type(s);
      });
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
    final others = all.where((p) => p.key != m.found?.key).take(8).toList();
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
        if (_duel == null)
          PixelButton(width: 260, label: last ? L('SONUÇ') : L('SONRAKİ TUR'), onTap: () => _do(m.next))
        else
          Text(
            Lf(last ? 'Sonuç: {0}' : 'Sonraki tur: {0}', {'0': m.left.ceil()}),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: EmuColors.gold),
          ),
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
              if (_duel == null)
                PixelButton(width: 240, label: L('TEKRAR OYNA'), onTap: () => _do(() => _own = _fresh()))
              else if (_duel!.peerLeft || _duel!.link.peerGone)
                Text(L('Rakip ayrıldı.'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))
              else if (_duel!.link.myRematch)
                Text(L('Rakibin cevabı bekleniyor…'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))
              else ...[
                if (_duel!.link.peerRematch)
                  Text(L('Rakip rövanş istiyor!'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: EmuColors.gold)),
                PixelButton(width: 240, label: L('RÖVANŞ'), onTap: () => _do(_duel!.link.requestRematch)),
              ],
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
/// Açılınca çevresinden halkalar yayılır; basınca kaidesine gömülür.
class _BuzzButton extends StatefulWidget {
  const _BuzzButton({super.key, required this.color, required this.live, required this.label, required this.onPress});
  final Color color;
  final bool live;
  final String label;
  final VoidCallback onPress;

  @override
  State<_BuzzButton> createState() => _BuzzButtonState();
}

class _BuzzButtonState extends State<_BuzzButton> with SingleTickerProviderStateMixin {
  late final _wave = SlowLoop(vsync: this, duration: const Duration(milliseconds: 1200), fps: 12);
  bool _down = false;

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ramp = !widget.live ? rampSteel : (widget.color == commonSideColors[0] ? rampBlue : rampRed);
    return Semantics(
      button: true,
      label: widget.label,
      child: Center(
        child: AspectRatio(
          aspectRatio: 1,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (_) {
              setState(() => _down = true);
              widget.onPress();
            },
            onPointerUp: (_) => setState(() => _down = false),
            onPointerCancel: (_) => setState(() => _down = false),
            child: LayoutBuilder(
              builder: (_, b) {
                final d = b.maxWidth, u = d / _BuzzPainter.n;
                return Stack(
                  children: [
                    if (widget.live) Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _WavePainter(_wave, ramp[3])))),
                    Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _BuzzPainter(ramp, _down)))),
                    Positioned(
                      left: u * 13,
                      right: u * 13,
                      top: u * (_down ? 19 : 16),
                      height: u * 10,
                      child: FittedBox(
                        child: Text(
                          widget.label,
                          style: TextStyle(
                            fontFamily: 'Baloo2',
                            fontSize: 44,
                            height: 1.1,
                            letterSpacing: 2,
                            fontWeight: FontWeight.w900,
                            color: widget.live ? Colors.white : ramp[0],
                            shadows: [Shadow(color: widget.live ? ramp[0] : ramp[5], offset: const Offset(2, 2))],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Emote tarzı piksel buton: altın çerçeveli kaide, kademeli ışıklı kubbe.
/// Basınca kubbe kaidesine gömülür.
class _BuzzPainter extends CustomPainter {
  _BuzzPainter(this.ramp, this.down);
  final List<Color> ramp;
  final bool down;
  static const n = 48;

  @override
  void paint(Canvas canvas, Size s) {
    final u = s.width / n;
    final p = Paint()..isAntiAlias = false;
    void cell(int x, int y, Color c) => canvas.drawRect(Rect.fromLTWH(x * u, y * u, u + 0.4, u + 0.4), p..color = c);
    bool disc(int x, int y, double cy, double r) => pow(x - 23.5, 2) + pow(y - cy, 2) <= r * r;
    final cy = down ? 24.0 : 21.0;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        // Kubbe
        if (disc(x, y, cy, 15.5)) {
          if (!disc(x, y, cy, 14.5)) {
            cell(x, y, const Color(0xFF0B0A0E));
            continue;
          }
          final light = 1 - sqrt(pow(x - 18, 2) + pow(y - (cy - 7), 2)) / 25;
          final dither = (x + y).isEven ? 0.06 : -0.06;
          cell(x, y, ramp[(light + dither) > 0.78 ? 4 : (light + dither) > 0.38 ? 3 : (light + dither) > 0.12 ? 2 : 1]);
          continue;
        }
        // Kubbenin yan yüzü
        if (y > cy && disc(x, y, 26, 15.5)) {
          cell(x, y, disc(x, y, 26, 14.5) ? ramp[0] : const Color(0xFF0B0A0E));
          continue;
        }
        // Kaide: koyu kontur, altın halka, koyu yüz
        if (disc(x, y, 25, 20.5)) {
          final gold = !disc(x, y, 25, 17.5);
          final c = !disc(x, y, 25, 19.5)
              ? const Color(0xFF0B0A0E)
              : gold
              ? rampGold[x + y < 40 ? 4 : (x + y < 56 ? 3 : 2)]
              : const Color(0xFF241F2E);
          cell(x, y, c);
          continue;
        }
        // Yere düşen gölge
        if (disc(x, y, 27, 20.5)) cell(x, y, const Color(0x80000000));
      }
    }
  }

  @override
  bool shouldRepaint(_BuzzPainter old) => old.down != down || old.ramp != ramp;
}

/// 3-2-1: açık artırmadaki geri sayımla aynı para ve piksel rakam.
class _PixelCount extends StatelessWidget {
  const _PixelCount(this.value);
  final int value;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ValueKey(value),
    tween: Tween(begin: 0.5, end: 1),
    duration: const Duration(milliseconds: 320),
    curve: Curves.easeOutBack,
    builder: (_, v, child) => Transform.scale(scale: v, child: child),
    child: Semantics(
      label: '$value',
      child: SizedBox.square(
        dimension: 90,
        child: Stack(
          alignment: Alignment.center,
          children: [
            EmuCoin(color: EmuColors.gold, size: 90, label: false, glyph: false),
            PixelText('$value', height: 44, ramp: rampCream),
          ],
        ),
      ),
    ),
  );
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.t, this.color) : super(repaint: t);
  final Animation<double> t;
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    // Dışa yayılan piksel halka.
    final u = s.width / _BuzzPainter.n;
    final k = t.value, r = 20.5 + 3.5 * k;
    final p = Paint()
      ..isAntiAlias = false
      ..color = color.withValues(alpha: 0.85 * (1 - k));
    for (var y = 0; y < _BuzzPainter.n; y++) {
      for (var x = 0; x < _BuzzPainter.n; x++) {
        final d = sqrt(pow(x - 23.5, 2) + pow(y - 24, 2));
        if ((d - r).abs() <= 0.6) canvas.drawRect(Rect.fromLTWH(x * u, y * u, u, u), p);
      }
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.color != color;
}

/// Maç öncesi karşılaşma sahnesi: iki renk çapraz bölünür, oyuncular yanlardan girer.
class _VsScene extends StatelessWidget {
  const _VsScene({required this.names, required this.chars, required this.note});
  final List<String> names;
  final List<EmuCharacter?> chars;
  final String note;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 700),
    curve: Curves.easeOutBack,
    builder: (_, t, _) => LayoutBuilder(
      builder: (_, b) {
        final land = b.maxWidth > b.maxHeight;
        final size = (b.biggest.shortestSide * 0.38).clamp(90.0, 190.0);
        Widget one(int s) => Transform.translate(
          offset: Offset((s == 0 ? -1 : 1) * (1 - t) * b.maxWidth, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (chars[s] != null) CharacterAvatar(chars[s]!, size: size, aura: false) else Sprite('person', size: size * 0.8),
              const SizedBox(height: 8),
              SizedBox(
                width: size * 1.35,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(names[s].isEmpty ? L('SEN') : names[s], style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white)),
                ),
              ),
            ],
          ),
        );
        return CustomPaint(
          painter: const _SplitPainter(),
          child: Material(
            type: MaterialType.transparency,
            child: Stack(
              children: [
                Align(alignment: land ? const Alignment(-0.7, 0) : const Alignment(-0.75, -0.55), child: one(0)),
                Align(alignment: land ? const Alignment(0.7, 0) : const Alignment(0.75, 0.55), child: one(1)),
                Center(
                  child: Transform.scale(
                    scale: t.clamp(0.0, 1.2),
                    child: const Text(
                      'VS',
                      style: TextStyle(fontSize: 84, height: 1, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Colors.black, offset: Offset(0, 5), blurRadius: 10)]),
                    ),
                  ),
                ),
                Align(
                  alignment: const Alignment(0, 0.94),
                  child: Text(note, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _SplitPainter extends CustomPainter {
  const _SplitPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final land = s.width > s.height;
    final a = land ? Offset(s.width * 0.58, 0) : Offset(s.width, s.height * 0.4);
    final b = land ? Offset(s.width * 0.42, s.height) : Offset(0, s.height * 0.6);
    Paint fill(Color c, Alignment from) => Paint()
      ..shader = LinearGradient(begin: from, end: -from, colors: [Color.lerp(c, Colors.black, 0.55)!, c]).createShader(Offset.zero & s);
    canvas.drawRect(Offset.zero & s, fill(commonSideColors[1], Alignment.bottomRight));
    final p = Path()..moveTo(0, 0);
    if (!land) p.lineTo(s.width, 0);
    p
      ..lineTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy);
    if (land) p.lineTo(0, s.height);
    p.close();
    canvas.drawPath(p, fill(commonSideColors[0], Alignment.topLeft));
    canvas.drawLine(a, b, Paint()..color = EmuColors.gold..strokeWidth = 7);
  }

  @override
  bool shouldRepaint(_SplitPainter old) => false;
}

/// Henüz açılmamış seçim: soru işaretli gri arma.
class HiddenCrest extends StatelessWidget {
  const HiddenCrest({super.key, required this.size});
  final double size;

  static const _blank = CommonTeam(-1, '?', '?', Color(0xFF4A4654), Color(0xFF3A3646), 1);

  @override
  Widget build(BuildContext context) => TeamCrest(_blank, size: size);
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
