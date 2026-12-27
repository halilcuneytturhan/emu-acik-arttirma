import '../widgets/pixel_dialog.dart';
import '../widgets/rating_badge.dart';
import '../game/recipes.dart';
import '../widgets/recipe_view.dart';
import '../l10n/lang.dart';
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import '../app/music.dart';

import '../core/ads.dart';
import '../widgets/ad_offer.dart';
import 'pro_screen.dart';
import '../core/cloud_save.dart';
import '../core/leaderboard.dart';
import '../widgets/game_tutorial.dart';
import '../widgets/name_sheet.dart' show playerDisplayName;
import '../core/missions.dart';
import '../core/notifs.dart';
import '../core/models.dart' show Item, Category;
import '../core/char_level.dart';
import '../core/wallet.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../core/history.dart';
import '../game/evaluator.dart';
import '../game/lineup.dart';
import '../game/local_session.dart';
import '../game/session.dart';
import '../widgets/arena.dart';
import '../widgets/common.dart';
import '../widgets/result_card.dart';
import '../widgets/sprites.dart';
import '../widgets/reward_burst.dart';
import '../modes/play_mode.dart';
import '../online/app_update.dart';
import '../online/backend.dart';
import '../online/match_link.dart';
import '../online/online_session.dart';
import 'game_flow.dart';
import 'auction_screen.dart';
import '../arena/arena_duel.dart';
import '../sports/sport_core.dart' show isSportsCategory;
import '../match/action_match.dart';
import '../match/basketball_match.dart';
import '../match/tennis_match.dart';
import '../match/beast_match.dart';
import '../match/emu_match.dart';
import '../match/athletics_match.dart';
import '../match/combat_match.dart';
import '../match/motor_match.dart';
import '../match/archery_match.dart';
import '../match/quiz_match.dart';
import '../match/swimming_match.dart';
import '../match/club_match.dart';
import '../match/club_rosters.dart';
import '../match/football_match.dart';
import '../match/kit.dart';
import '../match/kit_screen.dart';
import '../match/tournament_screen.dart';
import '../match/match_pause.dart';
import '../online/room_wire.dart';
import '../widgets/ready_call.dart';
import '../widgets/toast.dart';
import '../widgets/character_duel.dart';
import '../widgets/confetti.dart';
import '../core/outfit.dart';
import '../widgets/auction_board.dart' show coins;
import '../widgets/character_avatar.dart';

/// Kazanan karakter: tacıyla iki kez zıplar, sonra durur.
class _Champion extends StatefulWidget {
  const _Champion(this.character, this.outfit);
  final EmuCharacter character;
  final Outfit outfit;

  @override
  State<_Champion> createState() => _ChampionState();
}

class _ChampionState extends State<_Champion> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 8),
    child: SizedBox(
      width: 78,
      height: 84,
      child: AnimatedBuilder(
        animation: _c,
        child: CharacterAvatar(widget.character, size: 76, outfit: widget.outfit),
        builder: (_, child) => Transform.translate(
          offset: Offset(0, 6 - (sin(_c.value * 4 * pi).abs() * 14 * (1 - _c.value))),
          child: child,
        ),
      ),
    ),
  );
}

class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.session, required this.isLocal});
  final AuctionSession session;
  final bool isLocal;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

/// Yapay zekâ hakemi izni (null: henüz sorulmadı).
const aiJudgeConsentKey = 'ai_judge_consent';

class _ResultScreenState extends State<ResultScreen> with MusicScreen<ResultScreen> {
  @override
  MusicTrack get musicTrack => MusicTrack.menu;

  AuctionSession get s => widget.session;
  int _view = 0;

  /// Odadakilerin ortak kanalı: kim maça hazır, turnuvada kim kazandı.
  RoomWire? _wire;
  bool _inCup = false, _starting = false, _cupSeen = false;
  void _onWire() {
    if (mounted) setState(() {});
  }

  /// Rakip hazır verdi (maç ya da tekrar oyna): karşısında kutu çıkar.
  Widget _readyCall() {
    final o = s as OnlineSession, w = _wire;
    String name(int i) => s.seats[i].name;
    final busy = _starting || _inCup || (w?.inMatch ?? false);
    final cup = [for (var i = 0; i < s.seats.length; i++) if (s.picks(i).isNotEmpty) i].length >= 3;
    final mine = o.mySeat;
    if (w != null && !busy && _count == null && mine != null && s.picks(mine).isNotEmpty) {
      final who = cup && _cupSeen ? const <int>[] : cup ? [for (final k in const ['t0', 't1', 't2']) ...w.waitingIn(k)] : w.waitingIn('m');
      if (who.isNotEmpty) {
        return ReadyCall(
          key: const ValueKey('match'),
          call: 'm',
          names: [for (final i in who) name(i)],
          note: L('Maça girdi, seni bekliyor. Sen de hazır ver!'),
          label: L('HAZIRIM'),
          onReady: _playMatch,
        );
      }
    }
    final votes = [for (final i in o.rematchSeats) if (i != mine) i];
    final again = !busy && !o.isPublic && !_voted && !_voteBusy && _count == null && votes.isNotEmpty;
    return ReadyCall(
      key: const ValueKey('again'),
      call: again ? 'again' : null,
      names: [for (final i in votes) name(i)],
      note: L('Tekrar oynamak istiyor. Sen de hazır ver!'),
      label: L('TEKRAR OYNA'),
      onReady: _playAgain,
    );
  }

  @override
  void initState() {
    super.initState();
    // Çevrimiçi odada ilk açılışta kendi takımını göster.
    final s0 = s;
    if (s0 is OnlineSession) _view = s0.mySeat ?? 0;
    if (s0 is OnlineSession && s0.mySeat != null && !s.directResult) {
      _wire = RoomWire(matchId: s0.matchId, seat: s0.mySeat!)..addListener(_onWire);
      _wire!.open().catchError((_) {});
    }
    s.addListener(_on);
    if (s.verdict == null) WidgetsBinding.instance.addPostFrameCallback((_) => _judge());
    _record();
  }

  static const _aiConsentKey = aiJudgeConsentKey;

  /// Kadrolar üçüncü taraf yapay zekâ hizmetine gitmeden önce bir kez izin
  /// istenir (App Store 5.1.2). Reddedilirse sonuç cihazda hesaplanır.
  Future<void> _judge() async {
    if (!AppConfig.aiJudge) return s.requestJudge();
    final prefs = AppSettings.instance.prefs;
    var ok = prefs.getBool(_aiConsentKey);
    if (ok == null && mounted) {
      ok = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (c) => PixelAlertDialog(
          title: Text(L('Yapay zekâ hakemi'), style: TextStyle(fontWeight: FontWeight.w900)),
          content: Text(
            'Kazananı belirlemek için kategori ve seçtiğiniz kadrolar (isimler, dizilişler) '
            'Google Gemini ve Groq yapay zekâ hizmetlerine gönderilir. Ad, e-posta veya '
            'başka kişisel bilgi gönderilmez.\n\nİzin vermezsen sonuç, ilan edilen ölçütlerle '
            'cihazında hesaplanır. Bu tercihi Hakkında bölümünden değiştirebilirsin.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(L('Cihazda hesapla'))),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(L('İzin ver'))),
          ],
        ),
      );
      ok ??= false;
      await prefs.setBool(_aiConsentKey, ok);
    }
    if (!mounted) return;
    if (ok == true) {
      await s.requestJudge();
    } else {
      s.useLocalEvaluation();
    }
  }

  void _on() {
    _record();
    // Oda sahibi kategoriyi değiştirince sunucu oyları sıfırlar: yeniden onay.
    final s0 = s;
    if (_voted && s0 is OnlineSession && s0.nextMatchId == null && s0.mySeat != null && !s0.rematchSeats.contains(s0.mySeat)) {
      _voted = false;
    }
    _maybeCountdown();
    if (mounted) setState(() {});
  }

  /// Sonuç belli olunca maç bir kez geçmişe yazılır (yalnızca bu telefonda).
  bool _recorded = false;

  /// Bu maçta kazanılan elmas; reklamla 2 katına çıkarıldıysa [_doubled].
  int _gems = 0;
  bool _doubled = false, _doubling = false;

  Future<void> _double() async {
    if (_doubling) return;
    setState(() => _doubling = true);
    final ok = await Ads.instance.watchForDouble(_gems);
    if (!mounted) return;
    setState(() {
      _doubling = false;
      if (ok) _doubled = true;
    });
    if (ok) {
      showRewardBurst(context, sprite: 'gem', text: '+${AdConfig.doubleBonus(_gems)}', title: L('REKLAM ÖDÜLÜ!'));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(emuSnack(L('Reklam şu an hazır değil. Biraz sonra tekrar dene.')));
    }
  }

  /// Kısa ekran: alttaki düğmeler sıkışır, sonuç kartına yer kalır.
  bool get _short => MediaQuery.sizeOf(context).height < 640;

  Widget _gemReward() {
    final bonus = AdConfig.doubleBonus(_gems);
    final canDouble = !_doubled && !Wallet.instance.pro && Ads.instance.doubleLeft > 0;
    return Container(
      padding: EdgeInsets.all(_short ? 5 : 8),
      decoration: BoxDecoration(
        color: const Color(0x33000000),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: EmuColors.gold.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Sprite('gem', size: 22, cells: 16, shadow: false),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  Lf('+{0} elmas kazandın', {'0': _doubled ? _gems + bonus : _gems}),
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                ),
              ),
            ],
          ),
          if (canDouble) ...[
            SizedBox(height: _short ? 4 : 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: Size.fromHeight(_short ? 40 : 50),
                backgroundColor: EmuColors.gold,
                foregroundColor: const Color(0xFF2A1C00),
                textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 17, fontWeight: FontWeight.w900),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              // Geri sayımda kapalı: reklam yeni maçın üstüne açılmasın.
              onPressed: _doubling || _count != null ? null : _double,
              icon: const Icon(Icons.play_circle_fill, size: 24),
              label: FittedBox(child: Text(Lf('REKLAM İZLE, +{0} ELMAS KAP', {'0': bonus}))),
            ),
          ],
        ],
      ),
    );
  }

  void _record() {
    final v = s.verdict;
    if (_recorded || v == null) return;
    _recorded = true;
    final kind = !widget.isLocal ? 'online' : (s.seats.any((x) => x.isBot) ? 'bots' : 'local');
    final rec = MatchRecord.from(s, v, kind: kind);
    MatchHistory.add(rec);
    if (rec.counted) {
      _iWon = rec.won && !v.isDraw;
      _streak = MatchHistory.currentStreak(MatchHistory.all());
      CharLevel.addMatch(won: rec.won);
      Missions.instance.onMatch(won: rec.won, sport: isSportsCategory(s.category), kind: kind);
      CloudSave.instance.scheduleBackup();
      Notifs.instance.askOnce();
      final s0 = s;
      if (s0 is OnlineSession) Leaderboard.reportOnline(matchId: s0.matchId, name: playerDisplayName());
      // Maç ödülü: herkese açık maç galibiyeti 5, galibiyet 3, katılım 1 elmas.
      final pub = s0 is OnlineSession && s0.isPublic;
      _gems = Wallet.instance.grantMatchGems(
        rec.won ? (pub ? 5 : 3) : 1,
        matchId: s0 is OnlineSession ? s0.matchId : null,
      );
    }
    // Ücretsiz oyuncuya 2 maçta bir, sonuç açılmadan önce geçiş reklamı (Pro'da yok).
    WidgetsBinding.instance.addPostFrameCallback((_) => Ads.instance.matchFinished());
  }

  @override
  void dispose() {
    s.removeListener(_on);
    _wire?.dispose();
    _countTimer?.cancel();
    // Karakter denemesi bu maçla biter (ekran kapanırken dinleyiciler çizilemez).
    if (_recorded) {
      Future.microtask(() {
        if (Wallet.instance.trialCharacter == _trial) Wallet.instance.endTrial();
      });
    }
    s.dispose();
    if (widget.isLocal && s.verdict != null) LocalSession.clearSaved();
    super.dispose();
  }

  // ---------------------------------------------------------------- tekrar oyna

  bool _voted = false;
  bool _voteBusy = false;
  int? _count; // 5 → 1 geri sayım; null ise yok
  Timer? _countTimer;

  /// Tekrar oyna: yerelde hemen, online'da odadaki herkes basınca 5 sn geri
  /// sayımla yeni maç başlar.
  Future<void> _playAgain() async {
    if (s is OnlineSession) {
      final online = s as OnlineSession;
      setState(() => _voteBusy = true);
      try {
        await online.voteRematch();
        _voted = true;
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(emuSnack(friendlyError(e)));
      } finally {
        if (mounted) setState(() => _voteBusy = false);
      }
      _maybeCountdown();
    } else {
      _beginCountdown();
    }
  }

  void _maybeCountdown() {
    if (_voted && _count == null && s.nextMatchId != null) _beginCountdown();
  }

  void _beginCountdown() {
    if (_count != null) return;
    setState(() => _count = 5);
    _countTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      if (_count! <= 1) {
        t.cancel();
        _launch();
        return;
      }
      setState(() => _count = _count! - 1);
    });
  }

  void _cancelCountdown() {
    _countTimer?.cancel();
    setState(() => _count = null);
  }

  Future<void> _launch() async {
    final nav = Navigator.of(context);
    if (Wallet.instance.trialCharacter == _trial) Wallet.instance.endTrial();
    if (s is OnlineSession) {
      final online = s as OnlineSession;
      final next = OnlineSession(catalog: online.catalog, matchId: s.nextMatchId!);
      await next.connect();
      if (next.needsUpdate) {
        next.dispose();
        if (mounted) await AppUpdate.required(context);
        return;
      }
      nav.pushReplacement(MaterialPageRoute(builder: (_) => AuctionScreen(session: next, isLocal: false)));
      return;
    }
    final catalog = (s as LocalSession).catalog;
    final category = s.category;
    popToCategories(nav);
    startWithCategory(nav.context, catalog, category);
  }

  /// Arkadaş odası (herkese açık eşleşme değil): odadan çıkmadan kategori değişir.
  bool get _inRoom => s is OnlineSession && !(s as OnlineSession).isPublic;

  Widget _roomCategoryInfo() {
    final o = s as OnlineSession;
    final next = o.roomCategory;
    if (next == null) return const SizedBox.shrink();
    final changed = next.id != s.category.id || o.roomMystery != s.mystery || o.roomBuild == s.listMode;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: const Color(0x22FFFFFF), borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          const PixelIcon(Icons.category_rounded, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              Lf('Sıradaki maç: {0}{1}', {'0': next.title, '1': ' · ${_roomMode(o.roomBuild, o.roomMystery).label}'}),
              style: TextStyle(fontWeight: changed ? FontWeight.w900 : FontWeight.w600, color: changed ? EmuColors.gold : null),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _changeRoomCategory() async {
    final o = s as OnlineSession;
    final picked = await pickRoomCategory(context, o.catalog.categories, o.roomCategory?.id ?? s.category.id, o.roomMystery, build: o.roomBuild);
    if (picked == null || !mounted) return;
    try {
      await o.changeRoomCategory(picked.id, mystery: picked.mystery, build: picked.build);
      if (mounted) setState(() => _voted = false);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(emuSnack(friendlyError(e)));
    }
  }

  void _home() {
    s.leave();
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final page = _page(context);
    return s is OnlineSession ? Stack(children: [Positioned.fill(child: page), Positioned.fill(child: _readyCall())]) : page;
  }

  Widget _page(BuildContext context) {
    final v = s.verdict;
    final seats = s.seats;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(s.category.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      // Tekrar oyna / kategori / anasayfa hep ekranın altında: kaydırınca da görünür.
      bottomNavigationBar: _actionBar(),
      body: TexturedSurface(
        theme: GroupTheme.forGroup(s.category.group),
        child: Stack(children: [SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              if (v == null) _pending() else _winner(v),
              const SizedBox(height: 16),
              if (v != null) TrialBuyCard(onPro: () => showPro(context)),
              if (v != null) ...[
                _scores(v),
                _notes(),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => showResultCard(context, s, v),
                  icon: const PixelIcon(Icons.ios_share_rounded, size: 18),
                  label: Text(L('Sonucu paylaş')),
                ),
                const SizedBox(height: 16),
              ],
              // Liste modu: kadro ve maç yok; her oyuncunun listesi ve yapay zekânın
              // ayrıntılı yorumu alt alta.
              if (s.directResult) ...[
                if (v != null)
                  for (final t in [...v.teams]..sort((a, b) => b.total.compareTo(a.total))) ...[
                    _teamNotes(t, header: true),
                    const SizedBox(height: 10),
                  ]
                else
                  for (var i = 0; i < seats.length; i++) ...[
                    _listCard(i),
                    const SizedBox(height: 10),
                  ],
              ] else ...[
              SegmentedButton<int>(
                segments: [
                  for (var i = 0; i < seats.length; i++)
                    ButtonSegment(
                      value: i,
                      label: FittedBox(fit: BoxFit.scaleDown, child: Text(_tagged(seats[i]), maxLines: 1)),
                    ),
                ],
                selected: {_view},
                showSelectedIcon: false,
                onSelectionChanged: (x) => setState(() => _view = x.first),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: isPositional(s.category) ? 420 : 250,
                child: ArenaView(
                  category: s.category,
                  items: s.picks(_view),
                  color: seatColor(seats[_view]),
                  lineup: s.lineup(_view),
                  formation: s.formation(_view),
                ),
              ),
              if (v != null) ...[
                const SizedBox(height: 10),
                _teamNotes(v.teams.firstWhere((t) => t.team == _view, orElse: () => v.teams.first)),
              ],
              ],
            ],
          ),
        ), if (_iWon) const Positioned.fill(child: ConfettiRain())]),
      ),
    );
  }

  /// Rakiplerin hiçbiri kart almadıysa maç kurulamaz: basınca hiçbir şey yapmayan tuş çıkmasın.
  bool get _canPlayMatch =>
      !s.directResult && s.picks(_view).isNotEmpty && [for (var i = 0; i < s.seats.length; i++) if (i != _view) i].any((i) => s.picks(i).isNotEmpty);

  String get _matchLabel => [
            for (var i = 0; i < s.seats.length; i++)
              if (s.picks(i).isNotEmpty) i,
          ].length >=
          3
      ? L('Turnuvayı oyna')
      : _playLook().$2;

  Widget _actionBar() {
    final big = FilledButton.styleFrom(
      minimumSize: Size.fromHeight(_short ? 48 : 60),
      textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.w900),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    );
    final side = OutlinedButton.styleFrom(
      minimumSize: Size.fromHeight(_short ? 40 : 52),
      textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w800),
      side: const BorderSide(color: Color(0x99FFFFFF), width: 1.4),
      backgroundColor: const Color(0x33000000),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );
    final hostOnly = _inRoom && !(s as OnlineSession).amRoomHost;
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xF2102A1C),
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [BoxShadow(color: Color(0x88000000), blurRadius: 16, offset: Offset(0, -4))],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: _short ? const EdgeInsets.fromLTRB(16, 8, 16, 6) : const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_gems > 0) ...[
                _gemReward(),
                SizedBox(height: _short ? 6 : 8),
              ],
              if (_inRoom) ...[
                _roomCategoryInfo(),
                SizedBox(height: _short ? 6 : 8),
              ],
              // KADRO: maça çık (ve forma) en üstte, büyük; tekrar oyna ikincil.
              if (_canPlayMatch) ...[
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: big,
                        onPressed: _playMatch,
                        icon: Sprite(_playLook().$1, size: 26, shadow: false),
                        label: FittedBox(child: Text(_matchLabel)),
                      ),
                    ),
                    if (isPositional(s.category)) ...[
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 64,
                        height: _short ? 48 : 60,
                        child: OutlinedButton(
                          style: side.copyWith(padding: const WidgetStatePropertyAll(EdgeInsets.zero), minimumSize: WidgetStatePropertyAll(Size(64, _short ? 48 : 60))),
                          onPressed: () => showKitDesigner(context),
                          child: const KitBadge(size: 30),
                        ),
                      ),
                    ],
                  ],
                ),
                SizedBox(height: _short ? 6 : 8),
              ],
              FilledButtonTheme(
                data: FilledButtonThemeData(
                  style: _canPlayMatch
                      ? big.copyWith(
                          minimumSize: WidgetStatePropertyAll(Size.fromHeight(_short ? 40 : 48)),
                          backgroundColor: const WidgetStatePropertyAll(Color(0x33FFFFFF)),
                          foregroundColor: const WidgetStatePropertyAll(Colors.white),
                        )
                      : big,
                ),
                child: _playAgainButton(),
              ),
              SizedBox(height: _short ? 6 : 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: side,
                      onPressed: _inRoom
                          ? ((s as OnlineSession).amRoomHost && _count == null ? _changeRoomCategory : null)
                          : () {
                              s.leave();
                              popToCategories(Navigator.of(context));
                            },
                      icon: const PixelIcon(Icons.category_rounded, size: 20),
                      label: FittedBox(child: Text(hostOnly ? L('Oda sahibi seçer') : L('Kategori'))),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: side,
                      onPressed: _home,
                      icon: const PixelIcon(Icons.home_rounded, size: 20),
                      label: FittedBox(child: Text(L('Anasayfa'))),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// "Sahaya çık" düğmesinin simgesi ve yazısı: açılacak oyuna göre.
  (String, String) _playLook() {
    final c = s.category;
    if (isPositional(c) || isClubCategory(c)) return ('ball', L('Maça çık'));
    final o = sportCategoryGame[c.id] ??
        (c.id == 'olympic_sports' ? olympicGame([for (var i = 0; i < s.seats.length; i++) ...s.picks(i)]) : null);
    if (ActSport.of(o) case final a?) {
      return switch (a) {
        ActSport.surf || ActSport.sail => ('fish', L('Suya gir')),
        ActSport.skate || ActSport.climb || ActSport.skijump => ('medal', L('Sahneye çık')),
        _ => ('flag', L('Yarışa başla')),
      };
    }
    if (isBasketballCategory(c) || o == 'basket') return ('basket', L('Parkeye çık'));
    if (o == 'volley') return ('volley', L('Fileye geç'));
    if (o == 'pingpong') return ('tennis', L('Masaya geç'));
    if (isTennisCategory(c) || o == 'tennis') return ('tennis', L('Korta çık'));
    if (isEmuCategory(c)) return ('paw', L('Adaya çık'));
    if (isMotorCategory(c)) return ('car', L('Piste çık'));
    if (c.id == 'fencing_stars') return ('sword', L('Piste çık'));
    if (c.id == 'wrestling_stars') return ('glove', L('Mindere çık'));
    if (c.id == 'judo_stars' || c.id == 'taekwondo_stars') return ('glove', L('Tatamiye çık'));
    if (c.id == 'combat_stars' || o == 'combat') return ('glove', L('Dövüşe çık'));
    if (isCombatCategory(c)) return ('glove', L('Ringe çık'));
    if (o == 'football' || o == 'hockey' || o == 'handball' || o == 'waterpolo') return ('ball', L('Maça çık'));
    if (o == 'archery' || o == 'curling' || o == 'weights' || o == 'gym') return ('medal', L('Sahneye çık'));
    if (isAthleticsCategory(c) || o == 'athletics' || o == 'cycling' || o == 'ski' || o == 'skating') return ('flag', L('Yarışa başla'));
    if (isSwimmingCategory(c) || o == 'swimming' || o == 'rowing') return ('fish', L('Suya gir'));
    if (isMillionaireCategory(c)) return ('trophy', L('Yarışmaya başla'));
    if (isQuizCategory(c)) return ('mystery', L('Yarışmaya başla'));
    return ('sword', L('Arenaya çık'));
  }

  Future<void> _playMatch() async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      await _openMatch();
    } finally {
      _wire?.leave();
      _inCup = false;
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _openMatch() async {
    _cancelCountdown();
    final seats = s.seats;
    // Çevrimiçide maçta her zaman kendi koltuğunla oynarsın; sekmede hangi
    // takıma baktığın önemli değil (yoksa iki telefon da kurucunun takımıyla oynar).
    final s0 = s;
    final _view = (s0 is OnlineSession ? s0.mySeat : null) ?? this._view;
    if (s.picks(_view).isEmpty) return;
    double power(int i) => s.picks(i).fold(0.0, (a, x) => a + x.scores.values.fold(0, (p, v) => p + v));
    final others = [
      for (var i = 0; i < seats.length; i++)
        if (i != _view && s.picks(i).isNotEmpty) i,
    ];
    if (others.isEmpty) return;
    others.sort((a, b) => power(b).compareTo(power(a)));
    final r = others.first;
    final arena = !isPositional(s.category);
    MatchTeam team(int i) => MatchTeam(
      name: seats[i].name,
      color: seatColor(seats[i]),
      items: slotItems(s.picks(i), s.lineup(i)),
      formation: s.formation(i),
      arena: arena,
      kit: i == _view && !arena ? KitStore.instance.active : null,
    );
    final category = s.category;
    final clubs = isClubCategory(category);
    // Olimpik sporlar: kartlar spor dalının kendisi; en güçlü kartın dalına göre
    // hazır oyunlardan biri açılır (oyunu olmayan dallar düelloda kalır).
    final olympic = sportCategoryGame[category.id] ??
        (category.id == 'olympic_sports' ? olympicGame([for (var i = 0; i < seats.length; i++) ...s.picks(i)]) : null);
    final act = ActSport.of(olympic);
    final basket = isBasketballCategory(category) || olympic == 'basket';
    final tennis = isTennisCategory(category) || olympic == 'tennis' || olympic == 'volley' || olympic == 'pingpong';
    final table = olympic == 'pingpong';
    final volley = olympic == 'volley';
    final motor = isMotorCategory(category);
    final combat = isCombatCategory(category) || olympic == 'combat';
    final athletics = isAthleticsCategory(category) || olympic == 'athletics' || olympic == 'cycling' || olympic == 'ski' || olympic == 'skating';
    final swimming = isSwimmingCategory(category) || olympic == 'swimming' || olympic == 'rowing';
    final archery = olympic == 'archery' || olympic == 'curling' || olympic == 'weights' || olympic == 'gym';
    final aim = switch (olympic) { 'curling' => AimSport.curling, 'weights' => AimSport.weights, 'gym' => AimSport.gym, _ => AimSport.archery };
    final cycle = switch (olympic) { 'cycling' => RaceTheme.cycling, 'ski' => RaceTheme.ski, 'skating' => RaceTheme.skating, _ => null };
    final row = olympic == 'rowing';
    final quiz = !motor && isQuizCategory(category);
    final pitchSport = switch (olympic) {
      'football' => PitchStyle.grass,
      'hockey' => PitchStyle.ice,
      'handball' => PitchStyle.court,
      'waterpolo' => PitchStyle.water,
      _ => null,
    };
    Future<(int, int)?> ballGame(BuildContext c, MatchTeam me, MatchTeam rival, String? title, {MatchLink? link}) => Navigator.of(c).push<(int, int)?>(
      MaterialPageRoute(builder: (_) => PausableMatch(link: link, child: FootballMatchScreen(me: me, rival: distinctRival(me, rival), tournament: title, pitch: pitchSport!, link: link))),
    );
    Future<(int, int)?> duel(BuildContext c, MatchTeam me, MatchTeam rival, String title, MatchLink? link) => pitchSport != null
        ? ballGame(c, me, rival, title, link: link)
        : act != null
        ? showActionMatch(c, sport: act, me: me, rival: rival, tournament: title, link: link)
        : clubs
        ? showClubMatch(c, category: category, me: me, rival: rival, tournament: title, link: link)
        : basket
        ? showBasketballMatch(c, category: category, me: me, rival: rival, tournament: title, link: link)
        : tennis
        ? showTennisMatch(c, category: category, me: me, rival: rival, tournament: title, link: link, volley: volley, table: table)
        : motor
        ? showMotorMatch(c, category: category, me: me, rival: rival, tournament: title, link: link)
        : combat
        ? showCombatMatch(c, category: category, me: me, rival: rival, tournament: title, link: link)
        : archery
        ? showArcheryMatch(c, category: category, me: me, rival: rival, tournament: title, link: link, sport: aim)
        : athletics
        ? showAthleticsMatch(c, category: category, me: me, rival: rival, tournament: title, link: link, theme: cycle)
        : swimming
        ? showSwimmingMatch(c, category: category, me: me, rival: rival, tournament: title, link: link, rowing: row)
        : quiz
        ? showQuizMatch(c, category: category, me: me, rival: rival, tournament: title, link: link)
        : isEmuCategory(category)
        ? showEmuMatch(c, category: category, me: me, rival: rival, tournament: title, link: link)
        : isBeastCategory(category) || isHeroCategory(category)
        ? showBeastMatch(c, category: category, me: me, rival: rival, tournament: title, link: link)
        : showArenaDuel(c, category: category, me: me, rival: rival, tournament: title, link: link);
    // İlk kez açılan oyunda kontrolleri anlat.
    final tut = !arena
        ? 'football'
        : pitchSport != null
        ? olympic!
        : clubs
        ? 'football'
        : act != null
        ? act.name
        : basket
        ? 'basket'
        : volley
        ? 'volley'
        : table
        ? 'pingpong'
        : tennis
        ? 'tennis'
        : motor
        ? 'motor'
        : combat
        ? 'combat'
        : archery
        ? 'archery'
        : athletics
        ? 'athletics'
        : swimming
        ? 'swimming'
        : quiz
        ? (isMillionaireCategory(category) ? 'millionaire' : 'quiz')
        : isEmuCategory(category)
        ? 'emu'
        : isHeroCategory(category)
        ? 'hero'
        : isBeastCategory(category)
        ? 'beast'
        : 'arena';
    await showGameTutorialOnce(context, tut);
    if (!mounted) return;
    // 3-4 kişi: turnuva (ilk maç sen ve bir rakip, kazanan devam eder).
    final playing = [
      for (var i = 0; i < seats.length; i++)
        if (s.picks(i).isNotEmpty) i,
    ];
    if (playing.length >= 3 && playing.contains(_view)) {
      final list = playing.take(4).toList();
      if (!list.contains(_view)) list[3] = _view;
      final wire = _wire;
      _inCup = _cupSeen = true;
      await showTournament(
        context,
        teams: [for (final i in list) team(i)],
        human: list.indexOf(_view),
        play: arena ? duel : null,
        tiebreak: arena && !clubs ? L('Uzatma') : L('Penaltılar'),
        net: wire == null ? null : CupNet(wire: wire, seats: list, bots: [for (final i in list) seats[i].isBot]),
      );
      _inCup = false;
      return;
    }
    // Çevrimiçide rakip gerçek oyuncu: iki telefon aynı maçı oynar.
    final link = s0 is OnlineSession && !seats[r].isBot ? MatchLink(matchId: s0.matchId, host: _view < r) : null;
    Future<(int, int)?> play() {
      if (arena) {
        if (pitchSport != null) {
          return ballGame(context, team(_view), team(r), null, link: link);
        } else if (act != null) {
          return showActionMatch(context, sport: act, me: team(_view), rival: team(r), link: link);
        } else if (clubs) {
          return showClubMatch(context, category: category, me: team(_view), rival: team(r), link: link, twoPlayer: widget.isLocal && !seats[_view].isBot && !seats[r].isBot);
        } else if (basket) {
          return showBasketballMatch(context, category: category, me: team(_view), rival: team(r), link: link);
        } else if (tennis) {
          return showTennisMatch(context, category: category, me: team(_view), rival: team(r), volley: volley, table: table, link: link);
        } else if (motor) {
          return showMotorMatch(context, category: category, me: team(_view), rival: team(r), link: link);
        } else if (combat) {
          return showCombatMatch(context, category: category, me: team(_view), rival: team(r), link: link);
        } else if (archery) {
          return showArcheryMatch(context, category: category, me: team(_view), rival: team(r), sport: aim, link: link);
        } else if (athletics) {
          return showAthleticsMatch(context, category: category, me: team(_view), rival: team(r), theme: cycle, link: link);
        } else if (swimming) {
          return showSwimmingMatch(context, category: category, me: team(_view), rival: team(r), rowing: row, link: link);
        } else if (quiz) {
          // Çevrimiçide rakip gerçek oyuncuysa iki telefon aynı soruları cevaplar.
          return showQuizMatch(context, category: category, me: team(_view), rival: team(r), link: link);
        } else if (isEmuCategory(category)) {
          return showEmuMatch(context, category: category, me: team(_view), rival: team(r), link: link);
        } else {
          return isBeastCategory(category) || isHeroCategory(category)
              ? showBeastMatch(context, category: category, me: team(_view), rival: team(r), link: link)
              : showArenaDuel(context, category: category, me: team(_view), rival: team(r), link: link);
        }
      } else {
        // Çevrimiçide rakip gerçek bir oyuncuysa maç canlı oynanır: iki telefon
        // aynı maçı görür, rakip takımı arkadaşın yönetir.
        // Aynı telefonda iki gerçek oyuncu: karşılıklı iki kişilik maç.
        final twoPlayer = widget.isLocal && !seats[_view].isBot && !seats[r].isBot;
        return showFootballMatch(context, me: team(_view), rival: team(r), link: link, twoPlayer: twoPlayer);
      }
    }

    // Karakterler sahnede: maçtan önce karşı karşıya, sayıda ve sonda sevinç.
    Duelist side(int i) => Duelist(seats[i].name, _seatChar(i), seatColor(seats[i]), outfit: seats[i].isMe ? Outfit.mine : const Outfit());
    final me = side(_view), rival = side(r);
    _wire?.enter('m', link);
    await showDuelIntro(context, me, rival);
    if (!mounted) return;
    MatchCheer.set(me, rival);
    final score = await play();
    _wire?.leave();
    final star = MatchCheer.star;
    MatchCheer.set(null, null);
    if (score == null || !mounted) return;
    await showDuelOutro(context, me: me, rival: rival, score: score, star: star, onPro: () => showPro(context));
  }

  Widget _playAgainButton() {
    if (_count != null) {
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        decoration: BoxDecoration(
          color: EmuColors.panel,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: EmuColors.gold, width: 1.4),
        ),
        child: Row(
          children: [
            TweenAnimationBuilder<double>(
              key: ValueKey(_count),
              tween: Tween(begin: 1.4, end: 1),
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutBack,
              builder: (_, v, ch) => Transform.scale(scale: v, child: ch),
              child: CircleAvatar(
                radius: 22,
                backgroundColor: EmuColors.gold,
                child: Text(
                  '$_count',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: EmuColors.onGold),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(L('Yeni maç başlıyor…'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            if (s is! OnlineSession) TextButton(onPressed: _cancelCountdown, child: Text(L('Vazgeç'))),
          ],
        ),
      );
    }
    if (s is! OnlineSession) {
      return FilledButton.icon(
        onPressed: _playAgain,
        icon: const PixelIcon(Icons.replay_rounded, size: 20),
        label: Text(L('Tekrar oyna')),
      );
    }
    if ((s as OnlineSession).isPublic) {
      return FilledButton.icon(
        onPressed: () {
          final catalog = (s as OnlineSession).catalog;
          final nav = Navigator.of(context);
          s.leave();
          nav.popUntil((r) => r.isFirst);
          quickMatch(nav.context, catalog);
        },
        icon: const PixelIcon(Icons.public_rounded, size: 20),
        label: Text(L('Yeni rakip bul')),
      );
    }
    final present = s.seats.length - s.leftSeats.length;
    final votes = s.rematchSeats.length;
    final alone = present < 2;
    final label = alone
        ? L('Rakiplerin ayrıldı')
        : _voted
        ? Lf('Diğerleri bekleniyor ({0}/{1})', {'0': votes, '1': present})
        : votes > 0
        ? 'Tekrar oyna ($votes)'
        : L('Tekrar oyna');
    return FilledButton.icon(
      onPressed: alone || _voted || _voteBusy ? null : _playAgain,
      icon: PixelIcon(_voted ? Icons.hourglass_top_rounded : Icons.replay_rounded, size: 20),
      label: Text(label),
    );
  }

  Widget _pending() {
    final loading = s.judgeState == JudgeState.loading || s.judgeState == JudgeState.idle;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: EmuColors.bordoGradient, borderRadius: BorderRadius.circular(22)),
      child: Column(
        children: [
          if (loading) ...[
            const CircularProgressIndicator(color: EmuColors.gold),
            const SizedBox(height: 14),
            Text(
              AppConfig.aiJudge ? L('Yapay zekâ hakemi kadroları değerlendiriyor…') : L('Puanlar hesaplanıyor…'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ] else ...[
            const Sprite('cloud', size: 44, cells: 20),
            const SizedBox(height: 10),
            Text(s.judgeMessage ?? L('AI değerlendirmesi alınamadı.'), textAlign: TextAlign.center),
            const SizedBox(height: 14),
            FilledButton(onPressed: s.requestJudge, child: Text(L('Tekrar dene'))),
            if (s.canUseLocalEvaluation) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: s.useLocalEvaluation,
                child: Text(L('Yerel kural değerlendirmesini göster')),
              ),
              const SizedBox(height: 6),
              Text(
                L('Yerel değerlendirme yapay zekâ değildir; ilan edilen ölçütlerle cihazda hesaplanır.'),
                textAlign: TextAlign.center,
                style: TextStyle(color: EmuColors.bordoSheen, fontSize: 12),
              ),
            ],
          ],
        ],
      ),
    );
  }

  /// Bu maça girerken denenen karakter; sonuç ekranında yeni başlayan deneme
  /// sıradaki maça kalır.
  final String? _trial = Wallet.instance.trialCharacter;

  bool _iWon = false;
  int _streak = 0;

  EmuCharacter _seatChar(int seat) =>
      seatCharacters([for (final st in s.seats) (name: st.userId ?? st.name, me: st.isMe)])[seat];

  /// Maçtan notlar: en pahalı alım ve en ucuza kapılan iyi seçenek.
  Widget _notes() {
    final all = [
      for (var i = 0; i < s.seats.length; i++)
        for (var k = 0; k < min(s.picks(i).length, s.pickPrices(i).length); k++)
          (seat: i, item: s.picks(i)[k], price: s.pickPrices(i)[k]),
    ];
    if (all.length < 4) return const SizedBox.shrink();
    double power(Item x) => x.scores.isEmpty ? 0 : x.scores.values.reduce((a, b) => a + b) / x.scores.length;
    final top = all.reduce((a, b) => b.price > a.price ? b : a);
    final deal = all.where((x) => x != top).reduce((a, b) => power(b.item) / (b.price + 1) > power(a.item) / (a.price + 1) ? b : a);
    if (top.price <= deal.price) return const SizedBox.shrink();
    Widget row(String sprite, String label, ({int seat, Item item, int price}) x) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Sprite(sprite, size: 26, cells: 16, shadow: false),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xB3FFFFFF))),
                Text(x.item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          PlayerBadge(seat: s.seats[x.seat], size: 22),
          const SizedBox(width: 8),
          Text(coins(x.price), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: EmuColors.gold)),
        ],
      ),
    );
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      decoration: BoxDecoration(color: EmuColors.panel, borderRadius: BorderRadius.circular(18)),
      child: Column(children: [row('gem', L('Maçın en pahalısı'), top), row('star', L('Maçın kelepiri'), deal)]),
    );
  }

  Widget _winner(Verdict v) {
    final seats = s.seats;
    final names = v.winners.map((i) => seats[i].name).join(L(' ve '));
    final ai = v.source == JudgeSource.ai;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: EmuColors.bordoGradient, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ai ? L('YAPAY ZEKÂ HAKEMİ') : L('HAKEMİN KARARI'),
            style: TextStyle(
              color: EmuColors.bordoSheen,
              fontSize: 12,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      v.isDraw ? Lf('{0} berabere! 🤝', {'0': names}) : Lf('Kazanan {0}! 🏆', {'0': names}),
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, height: 1.2),
                    ),
                    if (_iWon && _streak >= 2)
                      Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.fromLTRB(8, 3, 10, 3),
                        decoration: BoxDecoration(color: const Color(0x55000000), borderRadius: BorderRadius.circular(20)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Sprite('flame', size: 18, cells: 16, shadow: false),
                            const SizedBox(width: 5),
                            Flexible(child: Text(Lf('{0} maçlık seri!', {'0': _streak}), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: EmuColors.bordoSheen))),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              // Kazananın karakteri zıplayarak sevinir.
              if (!v.isDraw) _Champion(_seatChar(v.winners.first), seats[v.winners.first].isMe ? Outfit.mine : const Outfit()),
            ],
          ),
          if (s.directResult && v.teams.length > 1) ...[
            const SizedBox(height: 12),
            _shareBar(v),
          ],
          if (v.tieBrokenBy != null)
            Text(
              v.isDraw ? Lf('"{0}" ölçütünde de eşit.', {'0': v.tieBrokenBy}) : Lf('Eşitliği "{0}" bozdu.', {'0': v.tieBrokenBy}),
              style: TextStyle(color: EmuColors.bordoSheen, fontSize: 13),
            ),
          if (v.summary.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            if (s.directResult)
              Text(v.summary, style: const TextStyle(height: 1.45, fontSize: 14.5, color: Color(0xF2F2F0F7)))
            else
              _ShortSummary(v.summary),
          ],
          if (!ai && AppConfig.aiJudge && s.canUseLocalEvaluation == false && s.judgeState != JudgeState.loading)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: s.requestJudge, child: Text(L('AI değerlendirmesini dene'))),
            ),
        ],
      ),
    );
  }

  /// NORMAL modda kazanma payı: renkli tek çubuk, toplam %100.
  Widget _shareBar(Verdict v) {
    final seats = s.seats;
    final shares = winShares(v.teams);
    final order = [...v.teams]..sort((a, b) => b.total.compareTo(a.total));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            height: 30,
            child: Row(
              children: [
                for (final t in order)
                  Expanded(
                    flex: max(1, shares[t.team] ?? 0),
                    child: Container(
                      color: seatColor(seats[t.team]),
                      alignment: Alignment.center,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('%${shares[t.team]}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Colors.white, shadows: [Shadow(blurRadius: 3)])),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final t in order)
              Text(
                '${seats[t.team].name}: %${shares[t.team]}',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Color.lerp(seatColor(seats[t.team]), Colors.white, 0.35)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _scores(Verdict v) {
    final seats = s.seats;
    final teams = [...v.teams]..sort((a, b) => b.total.compareTo(a.total));
    // Her modda (kadro kur ve oyna dahil) tek ölçü kazanma payı: toplam %100.
    final shares = teams.length > 1 ? winShares(v.teams) : null;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: EmuColors.panel, borderRadius: BorderRadius.circular(18)),
      child: Column(
        children: [
          for (final t in teams)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  PlayerBadge(seat: seats[t.team], size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${seats[t.team].name}${s.leftSeats.contains(t.team) ? L('  · ayrıldı') : ''}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: shares != null ? (shares[t.team] ?? 0) / 100 : (t.total / 100).clamp(0, 1),
                            minHeight: 8,
                            backgroundColor: EmuColors.line,
                            color: seatColor(seats[t.team]),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Sabit genişlik: tüm çubuklar aynı uzunlukta, puan 100 üzerinden okunur.
                  SizedBox(
                    width: 78,
                    child: Text.rich(
                      shares != null
                          ? TextSpan(text: '%${shares[t.team]}')
                          : TextSpan(
                              text: t.total.clamp(0, 100).toStringAsFixed(1),
                              children: const [
                                TextSpan(text: '/100', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0x99FFFFFF))),
                              ],
                            ),
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Seçili oyuncunun performans kartı: her ölçüt bir satır (ad, çubuk, puan).
  /// Liste modunda bir oyuncunun aldıkları (sonuç gelmeden önce).
  Widget _listCard(int seat) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    decoration: BoxDecoration(color: EmuColors.panel, borderRadius: BorderRadius.circular(18)),
    child: _listHeader(seat),
  );

  Widget _listHeader(int seat) {
    final st = s.seats[seat];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            PlayerBadge(seat: st, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(_tagged(st), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: seatColor(st))),
            ),
          ],
        ),
        if (recipeOf(s.category) case final spec?) ...[
          const SizedBox(height: 6),
          RecipeView(items: s.picks(seat), spec: spec),
        ],
        const SizedBox(height: 8),
        for (final (k, it) in _ordered(seat).indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Flexible(child: Text(isRecipe(s.category) ? '${L(it.role ?? '')}: ${it.name}' : '${k + 1}. ${it.name}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
                const SizedBox(width: 6),
                RatingBadge(it),
              ],
            ),
          ),
      ],
    );
  }

  /// Tarifte malzemeler yuva sırasıyla (ekmek, köfte, peynir…) listelenir.
  List<Item> _ordered(int seat) {
    final spec = recipeOf(s.category);
    final picks = s.picks(seat);
    if (spec == null) return picks;
    int rank(Item i) => spec.slots.indexWhere((x) => x.role == i.role);
    return [...picks]..sort((a, b) => rank(a).compareTo(rank(b)));
  }

  Widget _teamNotes(TeamScore t, {bool header = false}) {
    final color = seatColor(s.seats[t.team]);
    final fit = lineupFit(s.category, s.picks(t.team), s.lineup(t.team), s.formation(t.team));
    final positional = isPositional(s.category);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(color: EmuColors.panel, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (header) ...[_listHeader(t.team), Divider(height: 22, color: EmuColors.line)],
          Row(
            children: [
              Text(
                L('PERFORMANS'),
                style: TextStyle(color: EmuColors.grey, fontSize: 12, letterSpacing: 1.2, fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              if (s.directResult && (s.verdict?.teams.length ?? 0) > 1)
                Text(
                  Lf('Kazanma payı %{0}', {'0': winShares(s.verdict!.teams)[t.team] ?? 0}),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: EmuColors.gold),
                )
              else ...[
                Text(
                  t.total.toStringAsFixed(1),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: EmuColors.gold),
                ),
                Text(' / 100', style: TextStyle(color: EmuColors.grey, fontSize: 12.5)),
              ],
            ],
          ),
          const SizedBox(height: 12),
          for (final cr in s.category.criteria) _criterionRow(cr.label, t.criteria[cr.key] ?? 0, color),
          if (!s.directResult) _criterionRow(positional ? L('Mevki uyumu') : L('Yuva uyumu'), fit * 10, color),
          if (!positional && !s.directResult)
            _criterionRow(
              isPack(s.category) ? L('Ekosistem') : L('Uyum'),
              ecosystem(s.category, s.picks(t.team), s.lineup(t.team)),
              color,
            ),
          Divider(height: 22, color: EmuColors.line),
          if (t.strength.isNotEmpty) _noteRow(Icons.trending_up_rounded, const Color(0xFF5FD39A), t.strength),
          if (t.weakness.isNotEmpty) ...[
            const SizedBox(height: 6),
            _noteRow(Icons.trending_down_rounded, const Color(0xFFFF9B9B), t.weakness),
          ],
        ],
      ),
    );
  }

  Widget _criterionRow(String label, double value, Color color) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        SizedBox(
          width: 118,
          child: Text(
            label,
            maxLines: 2,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.15),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (value / 10).clamp(0, 1),
              minHeight: 8,
              backgroundColor: EmuColors.line,
              color: Color.lerp(color, Colors.white, 0.15),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 34,
          child: Text(
            value.toStringAsFixed(1),
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _noteRow(IconData icon, Color color, String text) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      PixelIcon(icon, size: 18, color: color),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: const TextStyle(fontSize: 13.5, height: 1.3))),
    ],
  );
}

/// Olimpik kategoride kartın dalına uygun oyun ('basket', 'tennis', 'combat',
/// 'athletics', 'swimming'); kartlar güç sırasıyla denenir, hiçbiri uymazsa null.
/// Ayrı dal kategorilerinin oyunları.
const sportCategoryGame = <String, String>{
  'volleyball_stars': 'volley',
  'fencing_stars': 'combat',
  'weightlifting_stars': 'weights',
  'gymnastics_stars': 'gym',
  'hockey_stars': 'hockey',
  'handball_stars': 'handball',
  'waterpolo_stars': 'waterpolo',
  'ski_stars': 'ski',
  'skating_stars': 'skating',
  'archery_stars': 'archery',
  'cycling_stars': 'cycling',
  'rowing_stars': 'rowing',
  'curling_stars': 'curling',
  // Futbolun mevkisiz kategorileri de futbol maçında oynanır.
  'top_scorers': 'football',
  'goalkeepers': 'football',
  'coaches': 'football',
};

String? olympicGame(List<Item> cards) {
  final sorted = [...cards]..sort((a, b) => b.scores.values.fold<int>(0, (p, q) => p + q).compareTo(a.scores.values.fold<int>(0, (p, q) => p + q)));
  for (final c in sorted) {
    final n = c.name.toLowerCase();
    if (n.contains('atletizm')) return 'athletics';
    if (n.startsWith('yüzme')) return 'swimming';
    if (n.contains('basketbol')) return 'basket';
    if (n.contains('voleybol')) return 'volley';
    if (n.contains('buz hokeyi')) return 'hockey';
    if (n.contains('hentbol')) return 'handball';
    if (n.contains('su topu')) return 'waterpolo';
    if (n == 'futbol') return 'football';
    if (n.contains('masa tenisi')) return 'pingpong';
    if (n.contains('tenis')) return 'tennis';
    if (n.contains('boks') || n.contains('güreş') || n.contains('taekwondo') || n.contains('eskrim') || n.contains('judo')) return 'combat';
    if (n.contains('okçu')) return 'archery';
    if (n.contains('curling')) return 'curling';
    if (n.contains('halter')) return 'weights';
    if (n.contains('jimnastik')) return 'gym';
    if (n.contains('sörf')) return 'surf';
    if (n.contains('kaykay')) return 'skate';
    if (n.contains('binicilik')) return 'horse';
    if (n.contains('yelken')) return 'sail';
    if (n.contains('pentatlon')) return 'pentathlon';
    if (n.contains('tırmanış')) return 'climb';
    if (n.contains('triatlon')) return 'triathlon';
    if (n.contains('snowboard')) return 'snowboard';
    if (n.contains('kayak') && n.contains('atlama')) return 'skijump';
    if (n.contains('bisiklet')) return 'cycling';
    // 'Kano ve kayak' su sporudur: karda kayaktan önce bakılır.
    if (n.contains('kürek') || n.contains('kano')) return 'rowing';
    if (n.contains('kayak')) return 'ski';
    if (n.contains('pateni') || n.contains('patinaj')) return 'skating';
  }
  return null;
}


/// Hakem yorumunun ilk iki satırı; dokununca tamamı açılır/kapanır.
class _ShortSummary extends StatefulWidget {
  const _ShortSummary(this.text);
  final String text;
  @override
  State<_ShortSummary> createState() => _ShortSummaryState();
}

class _ShortSummaryState extends State<_ShortSummary> {
  bool _open = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => _open = !_open),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.text,
          maxLines: _open ? null : 2,
          overflow: _open ? null : TextOverflow.ellipsis,
          style: const TextStyle(height: 1.35, color: Color(0xE6F2F0F7)),
        ),
        if (widget.text.length > 90)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              _open ? L('Daha az') : L('Devamını oku'),
              style: TextStyle(color: EmuColors.bordoSheen, fontSize: 12.5, fontWeight: FontWeight.w800),
            ),
          ),
      ],
    ),
  );
}

/// Oda kategorisi ve modu seçimi (lobide ve maç sonunda aynı pencere).
PlayMode _roomMode(bool build, bool mystery) =>
    build ? (mystery ? PlayMode.mystery : PlayMode.normal) : (mystery ? PlayMode.tableMystery : PlayMode.table);

Future<({String id, bool mystery, bool build})?> pickRoomCategory(BuildContext context, List<Category> categories, String current, bool mystery, {bool build = false}) {
  var cat = current;
  var mode = _roomMode(build, mystery);
  return showPixelSheet<({String id, bool mystery, bool build})>(
    context: context,
    isScrollControlled: true,
    backgroundColor: EmuColors.page,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.75,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final m in const [PlayMode.table, PlayMode.tableMystery, PlayMode.normal, PlayMode.mystery])
                      ChoiceChip(label: Text(m.label), selected: mode == m, onSelected: (_) => set(() => mode = m)),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  children: [
                    for (final c in categories)
                      RadioListTile<String>(
                        value: c.id,
                        groupValue: cat,
                        title: Text(c.title),
                        subtitle: Text(L(c.group), style: TextStyle(color: EmuColors.grey, fontSize: 12)),
                        onChanged: (v) => set(() => cat = v!),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: PxFilledButton(onPressed: () => Navigator.pop(ctx, (id: cat, mystery: mode.isMystery, build: !mode.isList)), child: Text(L('Kaydet'))),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Maç sonunda botlar açıkça belirtilir (oyuncu gerçek kişiyle oynadığını sanmasın).
String _tagged(Seat s) => s.isBot && !s.name.toLowerCase().startsWith('bot') ? '${s.name} · BOT' : s.name;
