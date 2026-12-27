import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../app/theme.dart';
import '../core/nickname.dart';
import '../core/wallet.dart';
import '../game/bot.dart' show BotLevel, BotLevelTr;
import '../l10n/lang.dart';
import '../match/tournament_screen.dart' show trUpper;
import '../online/backend.dart';
import '../online/match_link.dart';
import '../widgets/character_avatar.dart';
import '../widgets/common.dart';
import '../widgets/game_tutorial.dart' show PixelButton;
import '../widgets/name_sheet.dart';
import '../widgets/sprites.dart';
import '../widgets/toast.dart';
import 'common_player.dart';
import 'common_player_online.dart';
import 'common_player_screen.dart';
import 'mode_scaffold.dart';

enum _Rival { online, bot, local }

enum _Join { quick, create, code }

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
  _Rival _rival = _Rival.bot;
  _Join _join = _Join.quick;
  bool _typed = false;
  BotLevel _level = BotLevel.normal;
  int _target = 3;
  final _code = TextEditingController();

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

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _snack(String t) => ScaffoldMessenger.of(context).showSnackBar(emuSnack(t));

  Future<void> _start() async {
    final data = _data;
    if (data == null) return;
    FocusScope.of(context).unfocus();
    if (_rival == _Rival.online) {
      if (!Backend.instance.available) return _snack(const BackendUnavailable().toString());
      final code = _code.text.trim().toUpperCase();
      if (_join == _Join.code && !RegExp(r'^[A-HJ-NP-Z2-9]{5}$').hasMatch(code)) {
        return _snack(L('Oda kodu 5 karakter olmalı.'));
      }
      if (nicknameProblem(playerDisplayName()) != null) {
        await showNameSheet(context);
        if (!mounted || nicknameProblem(playerDisplayName()) != null) return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CommonLobbyScreen(
            data: data,
            sport: data.sports[_sport]!,
            typed: _typed,
            target: _target,
            quick: _join == _Join.quick,
            code: _join == _Join.code ? code : null,
            create: _join == _Join.create,
          ),
        ),
      );
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CommonPlayerScreen(
            sport: data.sports[_sport]!,
            local: _rival == _Rival.local,
            typed: _typed,
            level: _level,
            target: _target,
          ),
        ),
      );
    }
    if (mounted) setState(() {}); // galibiyet sayıları tazelensin
  }

  String get _go => switch (_rival) {
    _Rival.online => switch (_join) {
      _Join.quick => L('RAKİP BUL'),
      _Join.create => L('ODA KUR'),
      _Join.code => L('ODAYA KATIL'),
    },
    _Rival.bot => Lf('{0} İLE KAPIŞ', {'0': trUpper(commonBots[_level]!.$2)}),
    _Rival.local => L('BAŞLAT'),
  };

  /// Kodla girişte sporu ve kuralları odayı kuran belirler.
  bool get _guest => _rival == _Rival.online && _join == _Join.code;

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
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _tile('globe', 'ONLINE', L('Arkadaş ya da rakip'), const [Color(0xFF3F52D9), Color(0xFF0B1040)],
                            _rival == _Rival.online, () => _rival = _Rival.online),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _tile('robot', 'BOT', L('Üç farklı rakip'), const [Color(0xFF7A3FB8), Color(0xFF260F45)],
                            _rival == _Rival.bot, () => _rival = _Rival.bot),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _tile('phone', L('AYNI TELEFON'), L('Karşılıklı iki kişi'), const [Color(0xFFB8582A), Color(0xFF3D1808)],
                            _rival == _Rival.local, () => _rival = _Rival.local),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    alignment: Alignment.topCenter,
                    child: switch (_rival) {
                      _Rival.online => _onlinePanel(),
                      _Rival.bot => _botPanel(),
                      _Rival.local => _note(L('Telefonu aranıza koyun: üstteki buton rakibin, alttaki senin.')),
                    },
                  ),
                  if (!_guest) ...[
                    const SizedBox(height: 10),
                    _sportRow(),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: cardDecoration(),
                      child: Column(
                        children: [
                          _segments(L('Cevap'), [
                            (L('4 şıklı'), !_typed, () => _typed = false),
                            (L('Yazarak'), _typed, () => _typed = true),
                          ]),
                          const SizedBox(height: 10),
                          _segments(L('Hedef puan'), [
                            for (final n in const [3, 5, 7]) ('$n', _target == n, () => _target = n),
                          ]),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 14 + pad.bottom),
              child: SizedBox(
                width: double.infinity,
                child: ModeButton(primary: true, icon: Icons.play_arrow_rounded, label: _go, onTap: _data == null ? null : _start),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _count(CommonSportInfo s) {
    final n = _data?.sports[s.id]?.teams.length;
    return n == null ? '' : Lf(s.count, {'0': n});
  }

  /// Seçili spor tek satırda durur; 15 spor ayrı pencerede açılır.
  Widget _sportRow() {
    final s = CommonSportInfo.of(_sport);
    return _pressable(
      key: const Key('sportRow'),
      on: false,
      colors: [s.colors.$1, s.colors.$2],
      onTap: _pickSport,
      child: SizedBox(
        height: 70,
        child: Row(
          children: [
            _icon(s.icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(L(s.name), maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 19, height: 1.15, fontWeight: FontWeight.w900, color: Colors.white)),
                  Text(s.note == null ? _count(s) : L(s.note!), maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, height: 1.15, fontWeight: FontWeight.w600, color: Color(0xCCFFFFFF))),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(L('DEĞİŞTİR'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: EmuColors.gold)),
            Icon(Icons.expand_more_rounded, color: EmuColors.gold),
          ],
        ),
      ),
    );
  }

  Future<void> _pickSport() async {
    final id = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF17150F),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.86),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: LayoutBuilder(
              builder: (_, b) {
                final cols = b.maxWidth >= 560 ? 5 : 3;
                final w = (b.maxWidth - 8 * (cols - 1)) / cols - 0.01;
                return Wrap(
                  spacing: 8,
                  runSpacing: 10,
                  children: [
                    for (final s in commonSports)
                      SizedBox(
                        width: w,
                        child: _pressable(
                          on: _sport == s.id,
                          colors: [s.colors.$1, s.colors.$2],
                          onTap: () => Navigator.pop(sheet, s.id),
                          child: SizedBox(
                            height: 78,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Sprite(s.icon, size: 34, cells: 16, shadow: false),
                                const SizedBox(height: 4),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(L(s.name), style: const TextStyle(fontSize: 14.5, height: 1.2, fontWeight: FontWeight.w900, color: Colors.white)),
                                ),
                              ],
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
    if (id != null && mounted) setState(() => _sport = id);
  }

  Widget _note(String t) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Text(t, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xB3FFFFFF))),
  );

  /// Renkli, parlak yüzeyli seçim kutusu; seçiliyken altın çerçeve ve ışık.
  Widget _tile(String sprite, String title, String sub, List<Color> colors, bool on, VoidCallback set) => _pressable(
    on: on,
    colors: colors,
    onTap: () => setState(set),
    child: SizedBox(
      height: 104,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _icon(sprite),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(title, style: const TextStyle(fontSize: 15, height: 1.2, fontWeight: FontWeight.w900, color: Colors.white)),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(sub, style: const TextStyle(fontSize: 12, height: 1.2, fontWeight: FontWeight.w600, color: Color(0xCCFFFFFF))),
          ),
        ],
      ),
    ),
  );

  Widget _icon(String sprite) => Container(
    width: 46,
    height: 46,
    decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x33000000), border: Border.all(color: const Color(0x40FFFFFF), width: 1.4)),
    child: Center(child: Sprite(sprite, size: 32, cells: 16, shadow: false)),
  );

  Widget _pressable({Key? key, required bool on, required List<Color> colors, required VoidCallback onTap, required Widget child}) => Semantics(
    key: key,
    button: true,
    selected: on,
    child: GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
          border: Border.all(color: on ? EmuColors.gold : const Color(0x26FFFFFF), width: on ? 2.6 : 1),
          boxShadow: [
            if (on) BoxShadow(color: EmuColors.gold.withValues(alpha: 0.4), blurRadius: 16),
            BoxShadow(color: Color.lerp(colors.last, Colors.black, 0.4)!, offset: const Offset(0, 4)),
          ],
        ),
        // Üstten vuran ışık: düz boya gibi durmasın.
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x2EFFFFFF), Color(0x0AFFFFFF), Color(0x00FFFFFF)],
            stops: [0, 0.42, 0.43],
          ),
        ),
        child: child,
      ),
    ),
  );

  // ------------------------------------------------------------ bot kartları
  Widget _botPanel() => Row(
    children: [
      for (final (i, l) in BotLevel.values.indexed) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: _botCard(l))],
    ],
  );

  Widget _botCard(BotLevel l) {
    final (id, name, line) = commonBots[l]!;
    final on = _level == l;
    final wins = CommonWins.of(l);
    final c = switch (l) {
      BotLevel.easy => const [Color(0xFF2F7A48), Color(0xFF10291A)],
      BotLevel.normal => const [Color(0xFF3A5C96), Color(0xFF111D36)],
      BotLevel.hard => const [Color(0xFF9A6A16), Color(0xFF33210A)],
    };
    return _pressable(
      on: on,
      colors: c,
      onTap: () => setState(() => _level = l),
      child: SizedBox(
        height: 150,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(height: 54, child: FittedBox(child: CharacterAvatar(characterById(id)!, size: 68, aura: false, animate: on))),
            const SizedBox(height: 2),
            FittedBox(fit: BoxFit.scaleDown, child: Text(name, style: const TextStyle(fontSize: 17, height: 1.15, fontWeight: FontWeight.w900, color: Colors.white))),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var k = 0; k < 3; k++)
                  Icon(Icons.star_rounded, size: 16, color: k <= l.index ? EmuColors.gold : const Color(0x33FFFFFF)),
              ],
            ),
            SizedBox(
              height: 32,
              child: Center(
                child: Text(L(line), maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, height: 1.15, fontWeight: FontWeight.w600, color: Color(0xD9FFFFFF))),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                wins == 0 ? l.label : Lf('{0} galibiyet', {'0': wins}),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: EmuColors.gold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ online
  Widget _onlinePanel() => Container(
    padding: const EdgeInsets.all(14),
    decoration: cardDecoration(),
    child: Column(
      children: [
        _segments(null, [
          (L('Rastgele rakip'), _join == _Join.quick, () => _join = _Join.quick),
          (L('Oda kur'), _join == _Join.create, () => _join = _Join.create),
          (L('Kodla gir'), _join == _Join.code, () => _join = _Join.code),
        ]),
        if (_join == _Join.code) ...[
          const SizedBox(height: 12),
          TextField(
            key: const Key('duelCode'),
            controller: _code,
            textAlign: TextAlign.center,
            maxLength: 5,
            autocorrect: false,
            textCapitalization: TextCapitalization.characters,
            style: const TextStyle(fontSize: 30, letterSpacing: 10, fontWeight: FontWeight.w900, color: Colors.white),
            decoration: InputDecoration(
              counterText: '',
              hintText: 'KOD',
              hintStyle: const TextStyle(color: Color(0x40FFFFFF)),
              filled: true,
              fillColor: const Color(0x80000000),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ],
        _note(switch (_join) {
          _Join.quick => L('Aynı sporu seçen biriyle eşleşirsin.'),
          _Join.create => L('Arkadaşına davet gönderirsin; iki kişi oynanır.'),
          _Join.code => L('Sporu ve kuralları odayı kuran seçer.'),
        }),
      ],
    ),
  );

  Widget _segments(String? label, List<(String, bool, VoidCallback)> items) => Row(
    children: [
      if (label != null)
        SizedBox(width: 92, child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white))),
      Expanded(
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: const Color(0x66000000), borderRadius: BorderRadius.circular(14)),
          child: Row(
            children: [
              for (final (t, on, set) in items)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(set),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      height: 42,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(11),
                        gradient: on ? LinearGradient(colors: [appPalette.value.play[0], appPalette.value.play[1]]) : null,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(t, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: on ? appPalette.value.play[4] : Colors.white70)),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

/// Bekleme salonu: rastgele rakip aranır ya da oda koduyla arkadaş beklenir.
class CommonLobbyScreen extends StatefulWidget {
  const CommonLobbyScreen({
    super.key,
    required this.data,
    required this.sport,
    required this.typed,
    required this.target,
    this.quick = false,
    this.create = false,
    this.code,
    this.makeLink = duelLink,
  });
  final CommonData data;
  final CommonSport sport;
  final bool typed, quick, create;
  final int target;
  final String? code;

  /// Testlerde sahte bağlantı verilir.
  final MatchLink Function(String code, {required bool host}) makeLink;

  @override
  State<CommonLobbyScreen> createState() => _CommonLobbyScreenState();
}

class _CommonLobbyScreenState extends State<CommonLobbyScreen> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);
  late final _card = myDuelCard();
  DuelLobby? _lobby;
  MatchLink? _link;
  String? _code, _error;
  Timer? _timer;
  int _waited = 0, _linkWait = 0;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    widget.quick ? _search() : _connect(widget.code ?? newDuelCode(), host: widget.create);
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) => _tick());
  }

  Future<void> _search() async {
    final l = _lobby = DuelLobby(widget.sport.id, (code, host) {
      if (!mounted || _gone) return;
      unawaited(_lobby?.close());
      _lobby = null;
      _connect(code, host: host);
    });
    try {
      await l.open();
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  Future<void> _connect(String code, {required bool host}) async {
    _code = code;
    _linkWait = 0;
    final l = _link = widget.makeLink(code, host: host);
    if (!host) {
      l.onState = (s) {
        final sport = widget.data.sports[s['sp']];
        if (sport == null || s['tg'] is! num) return;
        _enter(sport, s['ty'] == true, (s['tg'] as num).toInt(), s);
      };
    }
    l.onChange = () {
      if (mounted) setState(() {});
    };
    if (mounted) setState(() {});
    try {
      await l.open();
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  void _tick() {
    if (_gone || !mounted) return;
    _waited++;
    final l = _link;
    if (l != null) {
      if (!l.started) {
        _linkWait++;
        // Eşleştiğimiz kişi bağlanamadı: aramaya dön.
        if (widget.quick && _linkWait > 24) {
          unawaited(l.close());
          _link = null;
          _search();
        }
      } else if (l.host) {
        l.sendState({..._card, 'sp': widget.sport.id, 'ty': widget.typed, 'tg': widget.target});
        if (l.input['nm'] != null) return _enter(widget.sport, widget.typed, widget.target, l.input);
      } else {
        l.sendInput(_card);
      }
    }
    setState(() {});
  }

  void _enter(CommonSport sport, bool typed, int target, Map<String, dynamic> peer) {
    if (_gone || !mounted) return;
    _gone = true;
    _timer?.cancel();
    HapticFeedback.mediumImpact();
    final link = _link!..onChange = null;
    final duel = CommonDuel(link: link, sport: sport, typed: typed, target: target, rival: DuelRival.from(peer), card: _card);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => CommonPlayerScreen(sport: sport, typed: typed, target: target, duel: duel)),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulse.dispose();
    unawaited(_lobby?.close());
    if (!_gone) unawaited(_link?.close());
    super.dispose();
  }

  void _botInstead() => Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(builder: (_) => CommonPlayerScreen(sport: widget.sport, typed: widget.typed, target: widget.target)),
  );

  @override
  Widget build(BuildContext context) {
    final me = characterById(Wallet.instance.selected) ?? characters.first;
    final status = _error ??
        (widget.create
            ? L('Arkadaşın bekleniyor…')
            : widget.code != null && _linkWait > 24 && !(_link?.started ?? false)
            ? L('Oda henüz açık görünmüyor. Kodu kontrol et; arkadaşın oda ekranına dönünce maç kendiliğinden başlar.')
            : widget.code != null || _link != null
            ? L('Bağlanılıyor…')
            : L('Rakip aranıyor…'));
    return Scaffold(
      backgroundColor: homeTheme.bottom,
      body: TexturedSurface(
        theme: homeTheme,
        child: SafeArea(
          child: Column(
            children: [
              ModeHeader(title: L('Ortak Oyuncu'), subtitle: widget.code != null ? null : L(_sportName(widget.sport.id))),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _seat(commonSideColors[0], CharacterAvatar(me, size: 82, aura: false), playerDisplayName()),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              child: Text('VS', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: EmuColors.gold)),
                            ),
                            FadeTransition(
                              opacity: Tween(begin: 0.45, end: 1.0).animate(_pulse),
                              child: _seat(
                                commonSideColors[1],
                                const Text('?', style: TextStyle(fontSize: 58, height: 1, fontWeight: FontWeight.w900, color: Colors.white)),
                                '…',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 26),
                        Text(status, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)),
                        if (widget.create) ...[
                          const SizedBox(height: 18),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 10),
                            decoration: BoxDecoration(
                              color: const Color(0x80000000),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: EmuColors.gold, width: 2),
                              boxShadow: [BoxShadow(color: EmuColors.gold.withValues(alpha: 0.25), blurRadius: 18)],
                            ),
                            child: FittedBox(child: SelectableText('$_code', style: const TextStyle(fontSize: 42, letterSpacing: 8, fontWeight: FontWeight.w900, color: Colors.white))),
                          ),
                          const SizedBox(height: 10),
                          Text(L('Daveti gönderince buraya dön: oda, sen bu ekrandayken açık kalır.'),
                              textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: Color(0xCCFFFFFF))),
                          const SizedBox(height: 10),
                          PixelButton(
                            width: 260,
                            label: L('DAVET GÖNDER'),
                            onTap: () => SharePlus.instance.share(ShareParams(text: duelInviteText('$_code'))),
                          ),
                        ],
                        if ((widget.quick && _waited > 30) || (_error != null && widget.quick)) ...[
                          const SizedBox(height: 18),
                          Text(L('Şu an arayan başka kimse görünmüyor. Beklemeye devam edebilir ya da botla oynayabilirsin.'),
                              textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: Color(0xCCFFFFFF))),
                          const SizedBox(height: 12),
                          PixelButton(width: 260, label: L('BOTLA OYNA'), onTap: _botInstead),
                        ],
                        const SizedBox(height: 12),
                        PixelButton(width: 260, label: L('VAZGEÇ'), ramp: rampViolet, onTap: () => Navigator.of(context).pop()),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _seat(Color c, Widget child, String name) => Column(
    children: [
      Container(
        width: 108,
        height: 108,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [Color.lerp(c, Colors.white, 0.2)!, Color.lerp(c, Colors.black, 0.45)!]),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [BoxShadow(color: c.withValues(alpha: 0.6), blurRadius: 22)],
        ),
        child: Center(child: child),
      ),
      const SizedBox(height: 6),
      SizedBox(
        width: 108,
        child: Text(name, maxLines: 1, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
      ),
    ],
  );
}

String _sportName(String id) => CommonSportInfo.of(id).name;
