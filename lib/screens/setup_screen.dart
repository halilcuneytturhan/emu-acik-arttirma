import '../widgets/pixel_dialog.dart';
import '../l10n/lang.dart';
import '../app/config.dart';
import '../onboarding/onboarding.dart';
import 'dart:async';
import 'dart:math' show max;
import '../social/friend_net.dart';

import 'package:flutter/material.dart';
import '../app/music.dart';
import '../app/sfx.dart';
import 'package:flutter/services.dart';

import '../app/game_setup.dart';
import '../app/theme.dart';
import '../modes/play_mode.dart';
import 'rules_screen.dart';
import '../modes/rank_screen.dart';
import '../modes/common_player_screen.dart';
import '../modes/solo_modes_screen.dart';
import '../core/history.dart';
import '../core/season.dart';
import '../screens/season_screen.dart' show showSeason;
import '../core/catalog.dart';
import '../core/models.dart';
import '../core/wallet.dart';
import '../core/outfit.dart';
import '../widgets/palette_sheet.dart';
import '../widgets/character_avatar.dart';
import 'profile_screen.dart';
import 'shop_screen.dart';
import 'friends_screen.dart';
import 'wheel_screen.dart';
import '../core/nickname.dart';
import '../online/app_update.dart';
import '../online/invite_links.dart';
import 'stats_screen.dart';
import '../game/bot.dart';
import '../game/local_session.dart';
import '../widgets/common.dart';
import '../widgets/snowfall.dart';
import '../widgets/sprites.dart';
import '../widgets/white_flag.dart';
import '../widgets/name_sheet.dart';
import '../dev/dev_shortcuts.dart';
import 'categories_screen.dart';
import 'game_flow.dart';
import '../widgets/toast.dart';
import '../widgets/joy_settings.dart' show showJoySettings;

/// Oyuna giriş: önce nasıl ve kaç kişi oynanacağı, sonra açık artırma modu.
/// Üyelik ekranı değildir; yalnızca tercihler.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.catalog, this.firstCategory});
  final Catalog catalog;

  /// Öğreticide seçilen kategori: ilk maç bununla botlara karşı başlar.
  final Category? firstCategory;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> with MusicScreen<SetupScreen> {
  @override
  MusicTrack get musicTrack => MusicTrack.menu;

  final g = GameSetup.instance;
  late final _me = TextEditingController(text: g.myName);
  late final _humans = List.generate(4, (i) => TextEditingController(text: g.humanName(i)));
  late final _nick = TextEditingController(text: g.nickname);
  late final _code = TextEditingController(text: g.joinCode);
  bool _busy = false;

  /// Ana ekran zemini seçili renk paletinden gelir.
  static GroupTheme get _theme {
    final p = appPalette.value;
    return GroupTheme(p.homeTop, p.homeBottom, p.bordoSheen, p.bordoDark);
  }

  @override
  void initState() {
    super.initState();
    g.addListener(_rebuild);
    Wallet.instance
      ..refresh()
      ..addListener(_rebuild);
    InviteLinks.pendingCode.addListener(_onInvite);
    FriendNet.instance.newInvite.addListener(_onFriendInvite);
    FriendNet.instance.addListener(_rebuild);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _onInvite();
      final first = widget.firstCategory;
      if (first != null) {
        _startGuided(first);
      } else {
        unawaited(AppUpdate.check(context));
      }
      maybeOpenDevArena(context, widget.catalog); // yalnız yerel deneme derlemesi
    });
  }

  /// Öğreticiden seçilen kategoriyle ilk maç: kolay botla, ipuçlarıyla.
  void _startGuided(Category first) {
    {
      {
        g
          ..type = PlayType.bots
          ..bots = 1
          ..level = BotLevel.easy
          ..mystery = false
          ..listStyle = true
          ..tableStyle = true;
        SoloModeSetting.value = null;
        Onboarding.guiding = true;
        unawaited(startWithCategory(context, widget.catalog, first));
      }
    }
  }

  /// İki ve üstü galibiyet serisi HEMEN OYNA'nın altında görünür.
  String get _streak {
    final n = MatchHistory.currentStreak(MatchHistory.all());
    return n < 2 ? '' : ' · ${Lf('{0} maçlık seri!', {'0': n})}';
  }

  /// Ayarlardan öğreticiyi yeniden aç: adımları anlatır, kategori seçtirir, oynatır.
  Future<void> _replayTutorial() async {
    final nav = Navigator.of(context);
    nav.pop(); // ayarlar penceresi
    final picked = await nav.push<Category>(MaterialPageRoute(
      builder: (c) => OnboardingScreen(
        catalog: widget.catalog,
        onPick: (cat) => Navigator.of(c).pop(cat),
        onSkip: () => Navigator.of(c).pop(),
      ),
    ));
    if (picked != null && mounted) _startGuided(picked);
  }

  /// Davet bağlantısıyla açıldı: "Odaya katıl" kodu dolu gelir. Takma ad
  /// daha önce yazılmışsa doğrudan katılınır.
  Future<void> _onInvite() async {
    final code = InviteLinks.pendingCode.value;
    if (code == null || !mounted) return;
    InviteLinks.pendingCode.value = null;
    Navigator.of(context).popUntil((r) => r.isFirst);
    g.type = PlayType.online;
    g.onlineAction = OnlineAction.join;
    g.joinCode = code;
    _code.text = code;
    if (nicknameProblem(_nick.text.trim()) == null && !_busy) {
      await _continue();
    } else {
      _snack(Lf('Davet: oda {0}. Takma adını yazıp "Odaya katıl"a bas.', {'0': code}));
    }
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  /// Arkadaştan oda daveti geldi: maçta değilsek sorulur.
  Future<void> _onFriendInvite() async {
    final inv = FriendNet.instance.newInvite.value;
    if (inv == null || !mounted) return;
    FriendNet.instance.newInvite.value = null;
    // Başka ekrandayken de (maç dışında) kart üstten iner.
    final join = await showFriendInviteDialog(Navigator.of(context, rootNavigator: true).context, inv, catalog: widget.catalog);
    if (!mounted) return;
    if (join == true) Navigator.of(context).popUntil((r) => r.isFirst);
    if (join == true) {
      unawaited(FriendNet.instance.dismiss(inv));
      InviteLinks.pendingCode.value = inv.room;
    } else if (join == false) {
      unawaited(FriendNet.instance.dismiss(inv));
    }
  }

  String get _myName => playerDisplayName();

  Future<void> _editName() async {
    await showNameSheet(context);
    if (mounted) _syncNames();
  }

  /// Profilde ad değişmiş olabilir: kurulum kutularını eşitle.
  void _syncNames() {
    _nick.text = g.nickname;
    _me.text = g.myName;
    _humans[0].text = g.humanName(0);
    setState(() {});
  }

  @override
  void dispose() {
    g.removeListener(_rebuild);
    Wallet.instance.removeListener(_rebuild);
    InviteLinks.pendingCode.removeListener(_onInvite);
    FriendNet.instance.newInvite.removeListener(_onFriendInvite);
    FriendNet.instance.removeListener(_rebuild);
    _me.dispose();
    for (final c in _humans) {
      c.dispose();
    }
    _nick.dispose();
    _code.dispose();
    super.dispose();
  }

  bool get _joining => g.type == PlayType.online && g.onlineAction == OnlineAction.join;

  void _snack(String t) => ScaffoldMessenger.of(context).showSnackBar(emuSnack(t));

  Future<void> _continue() async {
    FocusScope.of(context).unfocus();
    if (g.type == PlayType.online) {
      final nick = _nick.text.trim();
      final problem = nicknameProblem(nick);
      if (problem != null) {
        _snack(problem);
        return;
      }
      g.nickname = nick;
      if (_joining) {
        final code = _code.text.trim().toUpperCase();
        if (code.length != 5) {
          _snack(L('Oda kodu 5 karakter olmalı.'));
          return;
        }
        setState(() => _busy = true);
        await joinRoom(context, widget.catalog, code, nick);
        if (mounted) setState(() => _busy = false);
        return;
      }
    }
    await _openCategories();
  }

  PlayMode get _mode =>
      SoloModeSetting.value ??
      (g.listStyle
          ? (g.mystery ? PlayMode.tableMystery : PlayMode.table)
          : (g.mystery ? PlayMode.mystery : PlayMode.normal));

  void _setMode(PlayMode m) {
    SoloModeSetting.value = m;
    if (!m.solo) {
      g.mystery = m.isMystery;
      // Tablo/liste görünüm tercihi (tableStyle) korunur; maç içinde değişir.
      g.listStyle = m.isList;
    }
    setState(() {});
  }

  Future<void> _chooseMode() => showPixelSheet<void>(
    context: context,
    backgroundColor: const Color(0xFF14111C),
    showDragHandle: true,
    isScrollControlled: true,
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
    builder: (ctx) {
      void pick(PlayMode m) {
        _setMode(m);
        Navigator.of(ctx).pop();
      }

      Widget grid(List<PlayMode> modes) => LayoutBuilder(
        builder: (context, box) {
          final w = (box.maxWidth - 10) / 2;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final m in modes)
                SizedBox(width: w, child: _ModeTile(mode: m, selected: m == _mode, onTap: () => pick(m))),
            ],
          );
        },
      );

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                L('OYUN MODU'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 3, color: EmuColors.gold),
              ),
              const SizedBox(height: 4),
              Text(
                L('Nasıl oynamak istersin?'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Color(0xB3FFFFFF)),
              ),
              const SizedBox(height: 16),
              _ModeSection(icon: Icons.gavel_rounded, title: L('AÇIK ARTIRMA'), note: L('Arkadaşlarınla ya da botlarla')),
              const SizedBox(height: 10),
              grid([PlayMode.table, PlayMode.tableMystery, PlayMode.normal, PlayMode.mystery]),
              const SizedBox(height: 20),
              _ModeSection(icon: Icons.person_outline_rounded, title: L('TEK KİŞİLİK'), note: L('Tek başına, kendi sıralaman')),
              const SizedBox(height: 10),
              grid([PlayMode.rank, PlayMode.versus]),
              const SizedBox(height: 20),
              _ModeSection(icon: Icons.sports_soccer_rounded, title: L('DÜELLO'), note: L('Butona ilk basan cevaplar')),
              const SizedBox(height: 10),
              _ModeTile(mode: PlayMode.common, selected: _mode == PlayMode.common, onTap: () => pick(PlayMode.common)),
            ],
          ),
        ),
      );
    },
  );

  /// Tek kişilik mod seçiliyse kategori o modla açılır.
  bool _openSolo(Category? c) {
    switch (_mode) {
      case PlayMode.rank:
        final cat = c ?? (widget.catalog.categories.toList()..shuffle()).first;
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RankScreen(category: cat)));
        return true;
      case PlayMode.versus:
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => VersusSetupScreen(catalog: widget.catalog, initialGroup: c?.group),
          ),
        );
        return true;
      case PlayMode.common:
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CommonPlayerSetup()));
        return true;
      default:
        return false;
    }
  }

  /// Ana ekrandaki kategori kartından doğrudan bir kategori seçildi.
  Future<void> _pick(Category c) async {
    FocusScope.of(context).unfocus();
    if (_openSolo(c)) return;
    if (_joining) return _continue();
    if (g.type == PlayType.online) {
      final nick = _nick.text.trim();
      final problem = nicknameProblem(nick);
      if (problem != null) {
        _snack(problem);
        return;
      }
      g.nickname = nick;
    }
    await startWithCategory(context, widget.catalog, c);
    if (mounted) setState(() {});
  }

  Future<void> _openCategories() async {
    if (_mode == PlayMode.versus || _mode == PlayMode.common) {
      _openSolo(null);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: categoriesRoute),
        builder: (_) => _mode == PlayMode.rank
            ? CategoriesScreen(
                catalog: widget.catalog,
                title: L('1\'den 10\'a'),
                subtitle: L('Bir kategori seç: 10 seçenek tek tek gelecek.'),
                onPick: _pick,
              )
            : CategoriesScreen(catalog: widget.catalog),
      ),
    );
    if (mounted) setState(() {});
  }

  /// Hemen oyna: önce rakipler (kaç bot, zorluk ya da aynı telefon) ve
  /// kategori seçilir; rastgele kategoriyle de hemen başlanabilir.
  Future<void> _quickPlay() async {
    if (_openSolo(null)) return;
    if (g.type == PlayType.online) g.type = PlayType.bots;
    // Sekme: botlar, aynı telefon ya da online (rakip bul / oda).
    final online = ValueNotifier<bool>(false);
    final choice = await showPixelSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF14111C),
      // Tutamaç yerine çarpı; pencere kaydırmadan sığsın diye aralar dar.
      showClose: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 2, 16, 8 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: ListenableBuilder(
          listenable: Listenable.merge([g, online]),
          builder: (_, _) => SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  L('HEMEN OYNA'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 3, color: EmuColors.gold),
                ),
                const SizedBox(height: 4),
                Text(
                  L('Kiminle oynamak istersin?'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Color(0xB3FFFFFF)),
                ),
                const SizedBox(height: 10),
                _TypeTile(
                  sprite: 'world_tour',
                  title: L('ONLINE OYNA'),
                  subtitle: L('Gerçek rakiplerle hemen eşleş ya da oda kur'),
                  colors: const (Color(0xFF3442B8), Color(0xFF0B1040)),
                  selected: online.value,
                  big: true,
                  onTap: () => online.value = true,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _TypeTile(
                        sprite: 'robot',
                        title: L('BOTLAR'),
                        subtitle: L('Botlara karşı'),
                        colors: const (Color(0xFF2E6B3A), Color(0xFF12301A)),
                        selected: !online.value && g.type == PlayType.bots,
                        onTap: () {
                          online.value = false;
                          g.type = PlayType.bots;
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _TypeTile(
                        sprite: 'gamepad',
                        title: L('AYNI TELEFON'),
                        subtitle: L('Arkadaşınla sırayla'),
                        colors: const (Color(0xFF8A5A1C), Color(0xFF3A250B)),
                        selected: !online.value && g.type == PlayType.sameDevice,
                        onTap: () {
                          online.value = false;
                          g.type = PlayType.sameDevice;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (online.value) ...[
                  _SheetButton(
                    sprite: 'world_tour',
                    title: L('RAKİP BUL'),
                    subtitle: L('Rastgele bir oyuncuyla hemen eşleş'),
                    primary: true,
                    onTap: () => Navigator.pop(ctx, 'strangers'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _SheetButton(sprite: 'house', title: L('ODA KUR'), subtitle: L('Arkadaşını davet et'), onTap: () => Navigator.pop(ctx, 'room')),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SheetButton(sprite: 'search', title: L('KODLA KATIL'), subtitle: L('Odaya gir'), onTap: () => Navigator.pop(ctx, 'join')),
                      ),
                    ],
                  ),
                ] else ...[
                  _players(),
                  const SizedBox(height: 12),
                  _SheetButton(
                    sprite: 'board',
                    title: L('KATEGORİ SEÇ'),
                    subtitle: L('Oynayacağın konuyu seç'),
                    primary: true,
                    onTap: () => Navigator.pop(ctx, 'pick'),
                  ),
                  const SizedBox(height: 10),
                  _SheetButton(
                    sprite: 'wheel',
                    title: L('RASTGELE BAŞLA'),
                    subtitle: L('Kategoriyi şansa bırak'),
                    onTap: () => Navigator.pop(ctx, 'random'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    online.dispose();
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'strangers':
        return _strangers();
      case 'room':
        return _createRoom();
      case 'join':
        return _joinWithCode();
    }
    if (choice == 'pick') {
      await _openCategories();
      return;
    }
    final cats = widget.catalog.categories;
    final c = cats[DateTime.now().microsecond % cats.length];
    await _pick(c);
  }

  /// Yabancılarla oyna: hızlı eşleşme (takma ad gerekir).
  Future<void> _strangers() async {
    FocusScope.of(context).unfocus();
    // Ad yoksa önce ad penceresi; kaydedilince arama doğrudan başlar.
    if (nicknameProblem(playerDisplayName()) != null) {
      final name = await showNameSheet(context);
      if (name == null || !mounted) return;
      _syncNames();
    }
    g.nickname = playerDisplayName();
    await quickMatch(context, widget.catalog);
    if (mounted) setState(() {});
  }

  /// Oda kur / Kodla katıl / Rakipler: ilgili ayarlar alttan açılan pencerede.
  Future<void> _sheet({
    required String title,
    required Widget Function() body,
    String? action,
    VoidCallback? onAction,
  }) => showPixelSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: EmuColors.panel,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
      child: ListenableBuilder(
        listenable: g,
        builder: (_, _) => SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 16),
              body(),
              if (action != null) ...[
                const SizedBox(height: 18),
                PxFilledButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    onAction?.call();
                  },
                  child: Text(action),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  void _createRoom() {
    g.type = PlayType.online;
    g.onlineAction = OnlineAction.create;
    _sheet(title: L('Oda kur'), body: _players, action: L('Kategori seç'), onAction: _continue);
  }

  void _joinWithCode() {
    g.type = PlayType.online;
    g.onlineAction = OnlineAction.join;
    _sheet(title: L('Kodla katıl'), body: _players, action: L('Odaya katıl'), onAction: _continue);
  }

  /// Ayarlar: yalnızca uygulama ayarları (oyun kurulumu oyna penceresinde).
  void _opponents() {
    _sheet(
      title: L('Ayarlar'),
      body: () => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ChoiceTile(
            icon: 'gamepad',
            title: L('Kontrol ayarları'),
            subtitle: L('Joystick hassasiyeti, tepki, ölü bölge ve tuş boyutu.'),
            selected: false,
            onTap: () => showJoySettings(context),
          ),
          const SizedBox(height: 8),
          // Dil seçimi: iki dilde de okunabilsin diye başlık iki dilli.
          ChoiceTile(
            icon: 'globe',
            title: 'Dil / Language',
            subtitle: isEnglish ? 'English · Türkçe\'ye geçmek için dokun' : 'Türkçe · Tap to switch to English',
            selected: false,
            onTap: () => AppSettings.instance.setLang(isEnglish ? 'tr' : 'en'),
          ),
          const SizedBox(height: 8),
          _VolumeSlider(icon: Icons.music_note_rounded, title: L('Müzik'), level: Music.instance.level),
          const SizedBox(height: 8),
          _VolumeSlider(icon: Icons.volume_up_rounded, title: L('Efektler'), level: Sfx.level),
          const SizedBox(height: 8),
          ChoiceTile(
            icon: 'book',
            title: L('Öğreticiyi izle'),
            subtitle: L('Oyunu adım adım anlatır, bir kategori seçtirip botla oynatır.'),
            selected: false,
            onTap: _replayTutorial,
          ),
        ],
      ),
      action: L('Tamam'),
    );
  }

  Future<void> _openProfile() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProfileScreen(catalog: widget.catalog)));
    if (mounted) _syncNames();
  }

  String get _opponentLabel =>
      g.type == PlayType.sameDevice ? Lf('{0} kişi · aynı telefon', {'0': g.humans}) : Lf('{0} bot · {1}', {'0': g.bots, '1': g.level.label});

  @override
  Widget build(BuildContext context) {
    final saved = LocalSession.savedTitle(widget.catalog);
    return Scaffold(
      backgroundColor: _theme.bottom,
      extendBody: true,
      bottomNavigationBar: _BottomBar(
        onStats: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StatsScreen())),
        onRules: _rules,
        onShop: () => showShop(context),
        onProfile: _openProfile,
      ),
      body: TexturedSurface(
        theme: _theme,
        child: Stack(
          children: [
            const Positioned.fill(child: IgnorePointer(child: _PremiumBackdrop())),
            const Positioned.fill(child: Snowfall()),
            SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: _TopBar(
                  onProfile: _openProfile,
                  onTokens: () => showTokenSheet(context),
                  onGems: () => showShop(context),
                  onWheel: () => showWheel(context),
                  onSettings: _opponents,
                ),
              ),
              // Ekran uzunsa içerik dikeyde ortalanır; kısaysa kaydırılır.
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.paddingOf(context).bottom),
                    // Kaydırırken içerik yeniden çizilmesin: tek katman olarak kayar.
                    child: RepaintBoundary(child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight - 32 - MediaQuery.paddingOf(context).bottom),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (saved != null) ...[
                            _ResumeCard(
                              title: saved,
                              onTap: () async {
                                await resumeSaved(context, widget.catalog);
                                if (mounted) setState(() {});
                              },
                              onSurrender: () async {
                                LocalSession.clearSaved();
                                setState(() {});
                                await showWhiteFlag(context);
                              },
                            ),
                            const SizedBox(height: 12),
                          ],
                          _CategoriesCard(catalog: widget.catalog, onOpenAll: _openCategories, onPick: _pick),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Expanded(
                                child: _BigTile(
                                  icon: Icons.add_rounded,
                                  title: L('ODA KUR'),
                                  subtitle: L('Arkadaşlarını davet et'),
                                  top: appPalette.value.tileA[0],
                                  bottom: appPalette.value.tileA[1],
                                  edge: appPalette.value.tileA[2],
                                  onTap: _createRoom,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _BigTile(
                                  icon: Icons.tag_rounded,
                                  title: L('KODLA KATIL'),
                                  subtitle: L('Arkadaşının odasına gir'),
                                  top: appPalette.value.tileB[0],
                                  bottom: appPalette.value.tileB[1],
                                  edge: appPalette.value.tileB[2],
                                  onTap: _joinWithCode,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),
                          // Oyun modu büyük kartta: kullanıcı modları görsün ve değiştirsin.
                          SizedBox(
                            height: 88,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(child: _ModeCard(mode: _mode, onTap: _chooseMode)),
                                const SizedBox(width: 8),
                                SizedBox(width: 88, child: _PaletteTile(onTap: () => showPaletteSheet(context))),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          _PlayButton(
                            busy: _busy,
                            subtitle: '${_mode == PlayMode.common ? _mode.label : _mode.solo ? Lf('Tek kişilik · {0}', {'0': _mode.label}) : Lf('Rakipler: {0}', {'0': _opponentLabel})}$_streak',
                            onTap: _quickPlay,
                          ),
                          const SizedBox(height: 12),
                          // Sezon kartı (battle pass) hep görünür: seviye, ilerleme, kalan gün.
                          _SeasonBanner(onTap: () async {
                            await showSeason(context);
                            if (mounted) setState(() {});
                          }),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _Pressable(
                                  edge: const Color(0x55000000),
                                  radius: 22,
                                  depth: 3,
                                  onTap: _strangers,
                                  child: _PillBox(icon: Icons.public_rounded, text: L('Rakip bul')),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _Pressable(
                                  edge: const Color(0x55000000),
                                  radius: 22,
                                  depth: 3,
                                  onTap: _editName,
                                  child: _PillBox(
                                    icon: Icons.person_rounded,
                                    text: _myName.isEmpty ? L('Adını yaz') : _myName,
                                    highlight: _myName.isEmpty,
                                    trailing: Icons.edit_rounded,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              _LinkText(icon: Icons.grid_view_rounded, text: L('Kategori seç'), onTap: _openCategories),
                              const SizedBox(width: 10),
                              _LinkText(icon: Icons.storefront_rounded, text: L('Mağaza'), onTap: () => showShop(context)),
                              const SizedBox(width: 10),
                              _LinkText(
                                icon: Icons.group_add_rounded,
                                text: FriendNet.instance.incomingCount + FriendNet.instance.invites.length > 0
                                    ? Lf('Arkadaşlar ({0})', {'0': FriendNet.instance.incomingCount + FriendNet.instance.invites.length})
                                    : L('Arkadaşlar'),
                                onTap: () => showFriends(context),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )),
                  ),
                ),
              ),
            ],
          ),
        ),
          ],
        ),
      ),
    );
  }

  Widget _players() {
    switch (g.type) {
      case PlayType.bots:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionLabel(Lf('Kaç bot olsun? · toplam {0} kişi', {'0': g.playerCount})),
            _TileChoice<int>(
              values: const [1, 2, 3],
              labelOf: (v) => Lf('{0} bot', {'0': v}),
              selected: g.bots,
              onChanged: (v) => g.bots = v,
            ),
            const SizedBox(height: 14),
            SectionLabel(L('Zorluk')),
            _TileChoice<BotLevel>(
              values: BotLevel.values,
              labelOf: (v) => v.label,
              selected: g.level,
              onChanged: (v) => g.level = v,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _me,
              maxLength: 16,
              onChanged: (v) => g.myName = v,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                hintText: L('Adın (isteğe bağlı)'),
                counterText: '',
                prefixIcon: PixelIcon(Icons.person_outline_rounded),
              ),
            ),
            const SizedBox(height: 10),
            SectionLabel(Lf('Rengin · {0}', {'0': EmuColors.playerColorNames[g.colorOf(0)]})),
            _ColorPicker(seat: 0, seats: g.playerCount),
          ],
        );
      case PlayType.sameDevice:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionLabel(L('Kaç kişisiniz?')),
            _TileChoice<int>(
              values: const [2, 3, 4],
              labelOf: (v) => Lf('{0} kişi', {'0': v}),
              selected: g.humans,
              onChanged: (v) => g.humans = v,
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < g.humans; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                TextField(
                  controller: _humans[i],
                  maxLength: 16,
                  onChanged: (v) => g.setHumanName(i, v),
                  textInputAction: i == g.humans - 1 ? TextInputAction.done : TextInputAction.next,
                  decoration: InputDecoration(
                    hintText: Lf('{0}. Oyuncu', {'0': i + 1}),
                    counterText: '',
                    prefixIcon: Padding(
                      padding: const EdgeInsets.all(12),
                      child: CircleAvatar(
                        radius: 11,
                        backgroundColor: EmuColors.players[g.colorOf(i)],
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            fontSize: 11,
                            color: EmuColors.onColor(EmuColors.players[g.colorOf(i)]),
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Padding(padding: const EdgeInsets.only(left: 12), child: _ColorPicker(seat: i, seats: g.humans)),
                  ],
                ),
              ),
          ],
        );
      case PlayType.online:
        final join = g.onlineAction == OnlineAction.join;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionLabel(L('Online')),
            _TileChoice<OnlineAction>(
              values: OnlineAction.values,
              labelOf: (v) => v == OnlineAction.create ? L('Oda oluştur') : L('Odaya katıl'),
              selected: g.onlineAction,
              onChanged: (v) => g.onlineAction = v,
            ),
            const SizedBox(height: 14),
            if (join)
              TextField(
                controller: _code,
                maxLength: 5,
                onChanged: (v) => g.joinCode = v,
                textCapitalization: TextCapitalization.characters,
                // Küçük harf yazılsa da kod hep BÜYÜK harfle görünür.
                inputFormatters: [_UpperCase()],
                textAlign: TextAlign.center,
                style: const TextStyle(letterSpacing: 8, fontWeight: FontWeight.w900, fontSize: 22),
                decoration: InputDecoration(hintText: L('ODA KODU'), counterText: ''),
              )
            else ...[
              SectionLabel(L('Oda modu')),
              _TileChoice<bool>(
                values: const [false, true],
                labelOf: (v) => v ? L('GİZEMLİ') : L('NORMAL'),
                selected: g.mystery,
                onChanged: (v) => g.mystery = v,
              ),
              const SizedBox(height: 14),
              SectionLabel(L('Toplam oyuncu')),
              _TileChoice<int>(
                values: const [2, 3, 4],
                labelOf: (v) => Lf('{0} kişi', {'0': v}),
                selected: g.onlinePlayers,
                onChanged: (v) => g.onlinePlayers = v,
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _nick,
              maxLength: 16,
              onChanged: (v) => g.nickname = v.trim(),
              decoration: InputDecoration(
                hintText: L('Takma adın'),
                counterText: '',
                prefixIcon: PixelIcon(Icons.alternate_email_rounded),
              ),
            ),
          ],
        );
    }
  }

  Future<void> _rules() =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RulesScreen(playerCount: g.playerCount)));
}

class _UpperCase extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toUpperCase());
}

class _ResumeCard extends StatelessWidget {
  const _ResumeCard({required this.title, required this.onTap, required this.onSurrender});
  final String title;
  final VoidCallback onTap;
  final VoidCallback onSurrender;
  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0x26000000),
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            const PixelIcon(Icons.play_circle_fill_rounded, color: EmuColors.gold, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(L('Yarım kalan maç'), style: TextStyle(fontWeight: FontWeight.w800)),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: EmuColors.grey, fontSize: 13),
                  ),
                ],
              ),
            ),
            Text(
              L('Devam et'),
              style: TextStyle(color: EmuColors.gold, fontWeight: FontWeight.w800),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: L('Tamamen ayrıl'),
              onPressed: onSurrender,
              icon: const PixelIcon(Icons.flag_rounded, color: Colors.white, size: 24),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Ana ekranın üstündeki kategori kartı: başlığa basınca tüm kategoriler
/// açılır; dörtlü sıradaki kapaklara basınca o kategoriyle maç başlar.
class _CategoriesCard extends StatelessWidget {
  const _CategoriesCard({required this.catalog, required this.onOpenAll, required this.onPick});
  final Catalog catalog;
  final VoidCallback onOpenAll;
  final ValueChanged<Category> onPick;

  void _openGroup(BuildContext context, CategoryGroup g) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => GroupScreen(catalog: catalog, group: g, onOpen: onPick),
    ),
  );

  Widget _groupTile(BuildContext context, CategoryGroup g) {
    final theme = GroupTheme.of(g.palette);
    final cats = catalog.inGroup(g.name);
    final lead = catalog.featured(g).isNotEmpty ? catalog.featured(g).first : (cats.isNotEmpty ? cats.first : null);
    return Semantics(
      button: true,
      label: '${L(g.name)}, ${cats.length} ${L('kategori')}',
      child: Material(
        color: theme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0x33FFFFFF)),
        ),
        clipBehavior: Clip.antiAlias,
        elevation: 4,
        child: InkWell(
          onTap: () => _openGroup(context, g),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0x22000000), Color(0xDD000000)],
                    stops: [0, 0.45, 1],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
                child: LayoutBuilder(
                  builder: (_, box) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Ana ekranda hepsi aynı piksel ikon tarzında (fotoğraf kapağı yok).
                    // İkon kalan üst alana sığar; yazıyla asla üst üste binmez.
                    Expanded(
                      child: lead == null
                          ? const SizedBox.shrink()
                          : LayoutBuilder(
                              builder: (_, c) => Center(
                                child: Sprite(
                                  groupSprite(catalog, g),
                                  size: (c.maxWidth * 0.55).clamp(0.0, c.maxHeight * 0.95),
                                  cells: 24,
                                ),
                              ),
                            ),
                    ),
                    // Yazı bloğu çok dar ekranlarda bütün olarak küçülür, kutudan taşmaz.
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: box.maxHeight * 0.62),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.bottomLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                          // Kelime ortasından bölünmesin: her kelime grubu kendi satırında, sığmazsa küçülür.
                          for (final line in _short(g.name).replaceAll(' & ', '\u00A0&\n').split(RegExp(r'\n| ')))
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                line,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  height: 1.1,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          const SizedBox(height: 2),
                          Text(
                            Lf('{0} kategori', {'0': cats.length}),
                            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: theme.accent),
                          ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Grup adının kısa, kutuya sığan hâli: "Futbol ve Spor" -> "FUTBOL VE SPOR".
  static String _short(String n) => isEnglish ? groupShortEn(n) : switch (n) {
    'Hayvanlar ve Yaratıklar' => 'HAYVANLAR',
    'Kahramanlar ve Güçler' => 'KAHRAMANLAR',
    'Dizi, Film ve Oyun Karakterleri' => L('DİZİ & FİLM'),
    'Hayatta Kalma ve Ekip Kurma' => 'HAYATTA KALMA',
    'Araçlar ve Yaşam' => L('ARAÇLAR'),
    'Gezi ve Diğer' => L('GEZİ & DİĞER'),
    _ => n.replaceAll(' ve ', ' & ').toUpperCase(),
  };

  @override
  Widget build(BuildContext context) {
    final groups = catalog.groupInfo.take(8).toList();
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(appPalette.value.card, Colors.white, 0.06)!, appPalette.value.card],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: EmuColors.gold.withValues(alpha: 0.35), width: 1.2),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            label: L('Tüm kategoriler'),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onOpenAll,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    const PixelIcon(Icons.grid_view_rounded, color: EmuColors.gold, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          Lf('KATEGORİLER · {0}', {'0': catalog.categories.length}),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1.2),
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: EmuColors.gold, size: 26),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          for (var row = 0; row < (groups.length / 4).ceil(); row++) ...[
            if (row > 0) const SizedBox(height: 10),
            Row(
              children: [
                for (var col = 0; col < 4; col++) ...[
                  if (col > 0) const SizedBox(width: 8),
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 0.78,
                      child: row * 4 + col < groups.length
                          ? _groupTile(context, groups[row * 4 + col])
                          : const SizedBox(),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.sprite, required this.tooltip, required this.onTap});
  final String sprite;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0x33000000),
          border: Border.all(color: const Color(0x33FFFFFF)),
        ),
        child: Center(child: Sprite(sprite, size: 28, cells: 16)),
      ),
    ),
  );
}

/// Üstten açık, alttan koyu kenarlı "basılabilir" oyun düğmesi.
class _Pressable extends StatefulWidget {
  const _Pressable({required this.child, required this.edge, required this.radius, this.onTap, this.depth = 5});
  final Widget child;
  final Color edge;
  final double radius;
  final double depth;
  final VoidCallback? onTap;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final d = _down ? 1.0 : widget.depth;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 70),
        margin: EdgeInsets.only(top: widget.depth - d),
        decoration: BoxDecoration(
          color: widget.edge,
          borderRadius: BorderRadius.circular(widget.radius),
          boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 10, offset: Offset(0, 6))],
        ),
        padding: EdgeInsets.only(bottom: d),
        child: widget.child,
      ),
    );
  }
}

class _BigTile extends StatelessWidget {
  const _BigTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.top,
    required this.bottom,
    required this.edge,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Color top, bottom, edge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Pressable(
    edge: edge,
    radius: 20,
    onTap: onTap,
    child: Container(
      height: 116,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, bottom]),
        border: Border.all(color: const Color(0x55FFFFFF), width: 1.2),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x40FFFFFF), Color(0x08FFFFFF), Color(0x00FFFFFF)],
          stops: [0, 0.45, 0.5],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0x33FFFFFF),
              border: Border.all(color: EmuColors.gold.withValues(alpha: 0.7), width: 1.5),
              boxShadow: [BoxShadow(color: EmuColors.gold.withValues(alpha: 0.35), blurRadius: 10)],
            ),
            child: PixelIcon(icon, color: EmuColors.gold, size: 22),
          ),
          const SizedBox(height: 8),
          FittedBox(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
                color: EmuColors.onColor(top),
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            child: Text(
              subtitle,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: EmuColors.onColor(top).withValues(alpha: 0.8),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Renk paleti kutusu: mod kartıyla aynı yükseklik ve çerçevede.
class _PaletteTile extends StatelessWidget {
  const _PaletteTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: L('Renk paleti'),
    child: _Pressable(
      edge: const Color(0xFF6B5220),
      radius: 20,
      depth: 4,
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF3A2E14), Color(0xFF1A140A)],
          ),
          border: Border.all(color: EmuColors.gold, width: 1.8),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PaletteDots(appPalette.value, size: 34),
            const SizedBox(height: 6),
            Text(L('RENK'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 1.5, color: EmuColors.gold)),
          ],
        ),
      ),
    ),
  );
}

/// Mod simgesi: açık artırma modları piksel çizim, tek kişilikler ikon.
Widget modeSprite(PlayMode m, double size) => Sprite(
  switch (m) {
    PlayMode.rank => 'chart',
    PlayMode.versus => 'trophy',
    PlayMode.common => 'medal',
    _ => m.isMystery ? 'mystery' : (m.isTable ? 'eye' : 'grid'),
  },
  size: size,
  cells: 16,
  shadow: false,
);

/// Mod seçim ekranında bölüm başlığı.
class _ModeSection extends StatelessWidget {
  const _ModeSection({required this.icon, required this.title, required this.note});
  final IconData icon;
  final String title, note;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      PixelIcon(icon, size: 18, color: EmuColors.gold),
      const SizedBox(width: 8),
      Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 2)),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          note,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0x80FFFFFF)),
        ),
      ),
    ],
  );
}

/// Mod seçim ekranındaki renkli mod kartı.
class _ModeTile extends StatelessWidget {
  const _ModeTile({required this.mode, required this.selected, required this.onTap});
  final PlayMode mode;
  final bool selected;
  final VoidCallback onTap;

  /// Her mod ailesinin kendi rengi (üst, alt).
  (Color, Color) get _colors => mode.solo
      ? (const Color(0xFF1F6B63), const Color(0xFF0E2F2C))
      : mode.isTable
      ? (const Color(0xFF2E6B3A), const Color(0xFF12301A)) // yeni NORMAL: yeşil, en üstte
      : (const Color(0xFF26338A), const Color(0xFF0B1040)); // KADRO (uyumlu): lacivert

  @override
  Widget build(BuildContext context) {
    final (top, bottom) = _colors;
    final myst = mode.isMystery;
    return _Pressable(
      edge: Color.lerp(bottom, Colors.black, 0.4)!,
      radius: 18,
      depth: 4,
      onTap: onTap,
      child: Container(
        height: 132,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            // Gizemli modlar daha koyu ve morumsu.
            colors: myst ? [Color.lerp(top, const Color(0xFF5B2A86), 0.55)!, Color.lerp(bottom, const Color(0xFF1E0B33), 0.6)!] : [top, bottom],
          ),
          border: Border.all(color: selected ? EmuColors.gold : const Color(0x26FFFFFF), width: selected ? 2.4 : 1),
          boxShadow: selected ? [BoxShadow(color: EmuColors.gold.withValues(alpha: 0.35), blurRadius: 16)] : null,
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x33000000), border: Border.all(color: const Color(0x33FFFFFF))),
                  child: Center(child: modeSprite(mode, 32)),
                ),
                const Spacer(),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(mode.label, maxLines: 1, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: 0.4, height: 1.1)),
                ),
                const SizedBox(height: 3),
                Text(
                  mode.desc,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, height: 1.25, fontWeight: FontWeight.w600, color: Color(0xCCFFFFFF)),
                ),
              ],
            ),
            if (selected)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: EmuColors.gold, borderRadius: BorderRadius.circular(10)),
                  child: Text(L('SEÇİLİ'), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1, color: Color(0xFF2A1E08))),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Ana sayfadaki oyun modu kartı: simge, mod adı, kısa açıklama ve
/// DEĞİŞTİR düğmesi. Dokununca mod listesi açılır.
class _ModeCard extends StatelessWidget {
  const _ModeCard({required this.mode, required this.onTap});
  final PlayMode mode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: L('Modu değiştir'),
    child: _Pressable(
      edge: const Color(0xFF6B5220),
      radius: 20,
      depth: 4,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF3A2E14), Color(0xFF1A140A)],
          ),
          border: Border.all(color: EmuColors.gold, width: 1.8),
          boxShadow: [BoxShadow(color: EmuColors.gold.withValues(alpha: 0.25), blurRadius: 14)],
        ),
        child: LayoutBuilder(
          builder: (context, box) => Row(
            children: [
              // Dar ekranda simge gizlenir; yazılar sığsın.
              if (box.maxWidth >= 200) ...[
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0x33FFFFFF),
                    border: Border.all(color: EmuColors.gold.withValues(alpha: 0.7), width: 1.4),
                  ),
                  child: Center(
                    child: modeSprite(mode, 34),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        L('OYUN MODU'),
                        maxLines: 1,
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, letterSpacing: 2, color: EmuColors.gold),
                      ),
                    ),
                    const SizedBox(height: 1),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(mode.label, maxLines: 1, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 0.5, height: 1.1)),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        mode.desc,
                        maxLines: 1,
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xB3FFFFFF)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(color: EmuColors.gold, borderRadius: BorderRadius.circular(12)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const PixelIcon(Icons.swap_horiz_rounded, color: Color(0xFF2A1E08), size: 20),
                    Text(L('DEĞİŞTİR'), style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 0.6, color: Color(0xFF2A1E08))),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _PlayButton extends StatefulWidget {
  const _PlayButton({required this.busy, required this.subtitle, required this.onTap});
  final bool busy;
  final String subtitle;
  final VoidCallback onTap;

  @override
  State<_PlayButton> createState() => _PlayButtonState();
}

/// Düğmenin üstünden ara ara geçen ışık. Yalnızca geçiş sırasında kare
/// çizilir (aralarda ekran durur; iPhone'da ısınma ve takılma olmasın).
class _PlayButtonState extends State<_PlayButton> with SingleTickerProviderStateMixin {
  late final AnimationController _shine = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  Timer? _next;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  void _schedule() {
    _next = Timer(const Duration(seconds: 4), () async {
      if (!mounted) return;
      await _shine.forward(from: 0);
      if (mounted) _schedule();
    });
  }

  @override
  void dispose() {
    _next?.cancel();
    _shine.dispose();
    super.dispose();
  }

  bool get busy => widget.busy;
  String get subtitle => widget.subtitle;
  VoidCallback get onTap => widget.onTap;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      _button(),
      Positioned.fill(
        child: IgnorePointer(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: AnimatedBuilder(
              animation: _shine,
              builder: (_, _) => _shine.value == 0 || _shine.value == 1
                  ? const SizedBox()
                  : FractionalTranslation(
                      translation: Offset(-1 + _shine.value * 2.2, 0),
                      child: Transform(
                        transform: Matrix4.skewX(-0.35),
                        child: FractionallySizedBox(
                          widthFactor: 0.35,
                          alignment: Alignment.centerLeft,
                          child: const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [Color(0x00FFFFFF), Color(0x66FFFFFF), Color(0x00FFFFFF)]),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _button() => _Pressable(
    edge: appPalette.value.play[2],
    radius: 26,
    depth: 7,
    onTap: busy ? null : onTap,
    child: Container(
      height: 104,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [appPalette.value.play[0], appPalette.value.play[1]],
        ),
        border: Border.all(color: const Color(0xCCFFF4C8), width: 1.6),
        boxShadow: [BoxShadow(color: appPalette.value.play[0].withValues(alpha: 0.45), blurRadius: 22, spreadRadius: 1)],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        // Cam parlaklığı: üst yarıda yumuşak beyaz
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x55FFFFFF), Color(0x10FFFFFF), Color(0x00FFFFFF), Color(0x14000000)],
          stops: [0, 0.42, 0.5, 1],
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: const Alignment(-0.35, -0.45),
                colors: [Color.lerp(appPalette.value.play[3], Colors.white, 0.18)!, appPalette.value.play[3]],
              ),
              border: Border.all(color: Colors.white, width: 4),
              boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 8, offset: Offset(0, 3))],
            ),
            child: const Center(
              child: Padding(padding: EdgeInsets.only(left: 5), child: Sprite('tri', size: 40, cells: 16)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  child: Text(
                    L('HEMEN OYNA'),
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                      color: appPalette.value.play[4],
                      height: 1,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  child: Text(
                    subtitle,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: appPalette.value.play[5]),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Ana ekrandaki küçük hap kutu (Rastgele rakip bul, takma ad).
class _PillBox extends StatelessWidget {
  const _PillBox({required this.icon, required this.text, this.highlight = false, this.trailing});
  final IconData icon;
  final String text;
  final bool highlight;
  final IconData? trailing;

  @override
  Widget build(BuildContext context) => Container(
    height: 40,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: highlight ? const Color(0x33E6B53A) : const Color(0x26FFFFFF),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: highlight ? EmuColors.gold : const Color(0x66E6B53A), width: highlight ? 1.6 : 1.2),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        PixelIcon(icon, color: EmuColors.gold, size: 18),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13.5),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 6), Icon(trailing, size: 15, color: EmuColors.gold)],
      ],
    ),
  );
}

class _LinkText extends StatelessWidget {
  const _LinkText({required this.icon, required this.text, required this.onTap});
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Material(
      color: const Color(0x33000000),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: EmuColors.gold.withValues(alpha: 0.35)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            // Simge ve yazı birlikte küçülür; dar ekranda kutudan taşmaz.
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PixelIcon(icon, color: EmuColors.gold, size: 18),
                    const SizedBox(width: 6),
                    Text(text, maxLines: 1, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// EmuFit tarzı yüzen alt bar: yalnızca simgeler. Ortadaki ev hep büyük ve
/// geniştir; dolgu dokunulan sekmeye kayar.
class _BottomBar extends StatefulWidget {
  const _BottomBar({required this.onStats, required this.onRules, required this.onShop, required this.onProfile});
  final Future<void> Function() onStats, onRules, onShop, onProfile;

  @override
  State<_BottomBar> createState() => _BottomBarState();
}

class _BottomBarState extends State<_BottomBar> {
  static const _home = 2;

  /// Dolu sekme: dokununca dolgu oraya kayar, sayfadan dönünce ana sayfaya gelir.
  int _on = _home;

  Future<void> _tap(int i, Future<void> Function() open) async {
    if (_on != _home) return; // sayfa açılırken ikinci dokunuş
    AppSettings.instance.tap();
    setState(() => _on = i);
    // Dolgunun kayışı görünsün, sonra sayfa açılsın.
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (!mounted) return;
    try {
      await open();
    } finally {
      if (mounted) setState(() => _on = _home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final items = <(String, String, Future<void> Function()?)>[
      ('chart', L('İstatistik'), widget.onStats),
      ('book', L('Kurallar'), widget.onRules),
      ('house', L('Ana sayfa'), null),
      ('chest', L('Mağaza'), widget.onShop),
      ('person', L('Profil'), widget.onProfile),
    ];
    final page = EmuColors.homeBottom;
    return Stack(
      children: [
        // Sayfa barın arkasında kesik kesik görünmesin: yumuşakça kararır.
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, 0.45, 1],
                  colors: [page.withValues(alpha: 0), page.withValues(alpha: 0.88), page],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 24, 16, bottom > 0 ? bottom : 12),
          child: _bar(items),
        ),
      ],
    );
  }

  /// Evin genişliği, öteki sekmelere göre (dolgusu yuvarlak kalsın diye).
  static const _homeW = 1.5;

  Widget _bar(List<(String, String, Future<void> Function()?)> items) {
    // Bulanıklaştırma filtresi (BackdropFilter) yok: menüde bir şey her
    // kıpırdadığında arkadaki bütün ekranı yeniden bulanıklaştırıp takılmaya
    // ve ısınmaya yol açıyordu. Yerine opak, koyu bir zemin.
    // Oyna düğmesinin renginin sakin hâli: neon paletlerde de göz almaz.
    final hsl = HSLColor.fromColor(appPalette.value.play[1]);
    final gold = hsl.withSaturation(hsl.saturation * 0.55).withLightness(hsl.lightness.clamp(0.0, 0.52)).toColor();
    Color deep(double t) => Color.lerp(const Color(0xFF0E0A0B), gold, t)!;
    return Container(
      height: 80,
      padding: const EdgeInsets.all(4), // dolgu barın içinde kalır
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [deep(0.14), deep(0.05)]),
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: deep(0.4), width: 1.2),
        boxShadow: const [BoxShadow(color: Color(0x99000000), offset: Offset(0, 5))],
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final unit = box.maxWidth / (items.length - 1 + _homeW);
          return Stack(
            children: [
              // Dolgu barın içini üstten alta doldurur, kenarından taşmaz.
              TweenAnimationBuilder<Offset>(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                tween: Tween(end: Offset(_on > _home ? _on - 1 + _homeW : _on * 1.0, _on == _home ? _homeW : 1)),
                builder: (context, v, child) => Padding(
                  padding: EdgeInsets.only(left: max(0, unit * v.dx)),
                  child: SizedBox(width: unit * v.dy, height: double.infinity, child: child),
                ),
                child: Container(
                  key: const ValueKey('altbar_dolgu'),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [deep(0.62), deep(0.42)]),
                    borderRadius: BorderRadius.circular(36),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, (sprite, tip, open)) in items.indexed)
                    SizedBox(
                      width: i == _home ? unit * _homeW : unit,
                      child: Semantics(
                        selected: i == _on,
                        button: true,
                        label: tip,
                        child: Tooltip(
                          message: tip,
                          excludeFromSemantics: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: open == null ? null : () => _tap(i, open),
                            child: Center(
                              child: AnimatedScale(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutBack,
                                scale: i == _on && i != _home ? 1.18 : 1,
                                child: Sprite(sprite, size: i == _home ? 46 : 32, cells: 16),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Üst bar: karakter (profil), jeton, elmas, günlük çark, ayarlar.
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.onProfile,
    required this.onTokens,
    required this.onGems,
    required this.onWheel,
    required this.onSettings,
  });
  final VoidCallback onProfile, onTokens, onGems, onWheel, onSettings;

  Widget _counter(String sprite, String text, VoidCallback onTap) => Expanded(
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        height: 38,
        padding: const EdgeInsets.only(left: 2, right: 3),
        decoration: BoxDecoration(
          color: const Color(0x66000000),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0x22FFFFFF)),
        ),
        // Dar ekranda artı gizlenir ki sayı görünsün (kutunun tamamı zaten düğme).
        child: LayoutBuilder(builder: (_, box) => Row(
          children: [
            Padding(padding: const EdgeInsets.only(left: 3), child: Sprite(sprite, size: 26, cells: 16)),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              ),
            ),
            if (box.maxWidth >= 84) const Padding(padding: EdgeInsets.only(right: 4), child: Sprite('plus', size: 20, cells: 16)) else const SizedBox(width: 6),
          ],
        )),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final w = Wallet.instance;
    final me = characterById(w.selected) ?? characters.first;
    return Row(
      children: [
        GestureDetector(
          onTap: onProfile,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0x33000000),
                  border: Border.all(color: EmuColors.gold.withValues(alpha: 0.7), width: 2),
                ),
                child: Center(child: CharacterAvatar(me, size: 40, fps: 8, outfit: Outfit.mine)),
              ),
              // Ad yazılmamışsa profilde yazması için küçük uyarı noktası.
              if (playerDisplayName().isEmpty)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: EmuColors.gold,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.black, width: 2),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _counter('bolt', w.pro ? '∞' : '${w.tokens}/${Wallet.dailyTokens}', onTokens),
        const SizedBox(width: 6),
        _counter('gem', '${w.gems}', onGems),
        const SizedBox(width: 8),
        Tooltip(
          message: L('Günlük çark'),
          child: GestureDetector(
            onTap: onWheel,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0x33000000),
                    border: Border.all(color: const Color(0x33FFFFFF)),
                  ),
                  child: const Center(child: Sprite('wheel', size: 34, cells: 20)),
                ),
                if (w.canSpin)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFE5484D),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  )
                // Ücretsiz hak bitti ama reklamla bir çevirme daha var.
                else if (w.canAdSpin)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: EmuColors.gold,
                        border: Border.all(color: Colors.black, width: 2),
                      ),
                      child: const Icon(Icons.play_arrow_rounded, size: 15, color: Colors.black),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        _RoundIcon(sprite: 'gear', tooltip: L('Ayarlar'), onTap: onSettings),
      ],
    );
  }
}


/// Oyuncu rengi seçici: yuvarlak renk düğmeleri. Seçili renk beyaz
/// halkayla işaretlenir; başka oyuncunun rengi soluk görünür ve üzerinde o
/// oyuncunun numarası yazar, seçilemez. Aynı renk iki kişide olmaz.
class _ColorPicker extends StatelessWidget {
  const _ColorPicker({required this.seat, required this.seats});
  final int seat;
  final int seats;

  @override
  Widget build(BuildContext context) {
    final g = GameSetup.instance;
    return ListenableBuilder(
      listenable: g,
      builder: (context, _) {
        final mine = g.colorOf(seat);
        final owner = <int, int>{for (var i = 0; i < seats; i++) if (i != seat) g.colorOf(i): i};
        return LayoutBuilder(
          builder: (context, box) {
            const n = 8;
            final d = ((box.maxWidth - 6 * (n - 1)) / n).clamp(22.0, 32.0);
            return Row(
              children: [
                for (var c = 0; c < n; c++) ...[
                  if (c > 0) const SizedBox(width: 6),
                  Semantics(
                    button: true,
                    selected: c == mine,
                    enabled: !owner.containsKey(c),
                    label: EmuColors.playerColorNames[c].toLowerCase(),
                    child: GestureDetector(
                      onTap: owner.containsKey(c) || c == mine ? null : () => g.setColor(seat, c),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOut,
                        width: d,
                        height: d,
                        padding: EdgeInsets.all(c == mine ? 3 : 0),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: c == mine ? Colors.white : Colors.transparent,
                            width: 2,
                          ),
                          boxShadow: c == mine
                              ? [BoxShadow(color: EmuColors.players[c].withValues(alpha: 0.6), blurRadius: 10)]
                              : null,
                        ),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: owner.containsKey(c)
                                ? EmuColors.players[c].withValues(alpha: 0.22)
                                : EmuColors.players[c],
                            border: owner.containsKey(c)
                                ? Border.all(color: EmuColors.players[c].withValues(alpha: 0.55), width: 1.5)
                                : null,
                            gradient: owner.containsKey(c)
                                ? null
                                : RadialGradient(
                                    center: const Alignment(-0.35, -0.4),
                                    colors: [Color.lerp(EmuColors.players[c], Colors.white, 0.28)!, EmuColors.players[c]],
                                  ),
                          ),
                          child: owner.containsKey(c)
                              ? Text(
                                  '${owner[c]! + 1}',
                                  style: TextStyle(
                                    fontSize: d * 0.42,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white.withValues(alpha: 0.75),
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }
}

/// Hemen oyna penceresinde rakip türü kartı (mod kartlarıyla aynı tarz).
class _TypeTile extends StatelessWidget {
  const _TypeTile({required this.sprite, required this.title, required this.subtitle, required this.colors, required this.selected, required this.onTap, this.big = false});
  final String sprite, title, subtitle;
  final (Color, Color) colors;
  final bool selected, big;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (top, bottom) = colors;
    return _Pressable(
      edge: Color.lerp(bottom, Colors.black, 0.4)!,
      radius: 16,
      depth: 4,
      onTap: onTap,
      child: big ? _bigBody(top, bottom) : Container(
        height: 102,
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [top, bottom]),
          border: Border.all(color: selected ? EmuColors.gold : const Color(0x26FFFFFF), width: selected ? 2.4 : 1),
          boxShadow: selected ? [BoxShadow(color: EmuColors.gold.withValues(alpha: 0.35), blurRadius: 14)] : null,
        ),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x33000000), border: Border.all(color: const Color(0x33FFFFFF))),
              child: Center(child: Sprite(sprite, size: 28, cells: 16, shadow: false)),
            ),
            const Spacer(),
            FittedBox(fit: BoxFit.scaleDown, child: Text(title, maxLines: 1, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 0.4))),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(subtitle, maxLines: 1, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xCCFFFFFF))),
            ),
          ],
        ),
      ),
    );
  }
}

extension on _TypeTile {
  Widget _bigBody(Color top, Color bottom) => Container(
    height: 84,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [top, bottom]),
      border: Border.all(color: selected ? EmuColors.gold : const Color(0x26FFFFFF), width: selected ? 2.4 : 1),
      boxShadow: selected ? [BoxShadow(color: EmuColors.gold.withValues(alpha: 0.35), blurRadius: 14)] : null,
    ),
    child: Row(
      children: [
        Container(
          width: 62,
          height: 62,
          decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x33000000), border: Border.all(color: const Color(0x55FFFFFF), width: 1.5)),
          child: Center(child: Sprite(sprite, size: 44, cells: 16, shadow: false)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(title, maxLines: 1, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 1))),
              const SizedBox(height: 3),
              Text(subtitle, maxLines: 2, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xCCFFFFFF))),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Hemen oyna penceresindeki büyük basılabilir düğme (simge, başlık, açıklama).
class _SheetButton extends StatelessWidget {
  const _SheetButton({required this.sprite, required this.title, required this.subtitle, required this.onTap, this.primary = false});
  final String sprite, title, subtitle;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final p = appPalette.value.play;
    final top = primary ? p[0] : const Color(0xFF3A3150);
    final bottom = primary ? p[1] : const Color(0xFF221C33);
    final fg = primary ? p[4] : Colors.white;
    return _Pressable(
      edge: primary ? p[2] : const Color(0xFF120E1C),
      radius: 18,
      depth: 5,
      onTap: onTap,
      child: Container(
        height: primary ? 74 : 64,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, bottom]),
          border: Border.all(color: primary ? const Color(0x88FFF4C8) : const Color(0x33FFFFFF), width: 1.3),
        ),
        child: Row(
          children: [
            Container(
              width: primary ? 48 : 40,
              height: primary ? 48 : 40,
              decoration: BoxDecoration(shape: BoxShape.circle, color: primary ? p[3] : const Color(0x33000000), border: Border.all(color: Colors.white.withValues(alpha: primary ? 1 : 0.3), width: primary ? 3 : 1)),
              child: Center(child: Sprite(sprite, size: primary ? 28 : 24, cells: 16, shadow: false)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(title, maxLines: 1, style: TextStyle(fontSize: primary ? 20 : 15, fontWeight: FontWeight.w900, letterSpacing: 0.4, color: fg, height: 1.05)),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: primary ? p[5] : const Color(0xB3FFFFFF))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Seçenek kutuları (kaç bot, zorluk…): mod kartları tarzında basılabilir.
class _TileChoice<T> extends StatelessWidget {
  const _TileChoice({super.key, required this.values, required this.labelOf, required this.selected, required this.onChanged});
  final List<T> values;
  final String Function(T) labelOf;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < values.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: _Pressable(
            edge: const Color(0xFF120E1C),
            radius: 14,
            depth: 3,
            onTap: () => onChanged(values[i]),
            child: Container(
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: values[i] == selected ? const [Color(0xFF5A4A86), Color(0xFF3A2D62)] : const [Color(0xFF2C2540), Color(0xFF1E1930)],
                ),
                border: Border.all(color: values[i] == selected ? EmuColors.gold : const Color(0x22FFFFFF), width: values[i] == selected ? 2 : 1),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  labelOf(values[i]),
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: values[i] == selected ? Colors.white : const Color(0xB3FFFFFF)),
                ),
              ),
            ),
          ),
        ),
      ],
    ],
  );
}

/// Ana sayfadaki sezon kartı şeridi: seviye, sonraki seviyeye ilerleme, kalan gün.
class _SeasonBanner extends StatelessWidget {
  const _SeasonBanner({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lv = Season.level();
    final xp = Season.xp() + Season.adLevels * Season.xpPerLevel;
    final maxed = lv >= Season.levels;
    final frac = maxed ? 1.0 : (xp % Season.xpPerLevel) / Season.xpPerLevel;
    final days = Season.timeLeft().inDays;
    return _Pressable(
      edge: const Color(0xFF3B2604),
      radius: 18,
      depth: 4,
      onTap: onTap,
      child: Container(
        height: 62,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF6B3FA0), Color(0xFF2A1450)]),
          border: Border.all(color: const Color(0xFFE6B53A), width: 1.6),
        ),
        child: Row(
          children: [
            const Sprite('chest', size: 38, cells: 16, shadow: false),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(L('SEZON KARTI'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: 1, color: Color(0xFFFFD86B))),
                        const SizedBox(width: 8),
                        Text(Lf('Seviye {0}/{1}', {'0': lv, '1': Season.levels}), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(value: frac, minHeight: 8, backgroundColor: const Color(0x55000000), color: const Color(0xFFFFC83D)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(Lf('{0} gün', {'0': days}), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xCCFFFFFF))),
                const PixelIcon(Icons.chevron_right_rounded, size: 22),
              ],
            ),
          ],
        ),
      ),
    );
  }
}


/// Ayarlardaki ses kaydırıcısı (müzik / efektler). En sola çekmek sesi kapatır.
class _VolumeSlider extends StatelessWidget {
  const _VolumeSlider({required this.icon, required this.title, required this.level});
  final IconData icon;
  final String title;
  final ValueNotifier<double> level;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 10, 8, 6),
    decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(16)),
    child: ValueListenableBuilder<double>(
      valueListenable: level,
      builder: (context, v, _) => Row(
        children: [
          Icon(v == 0 ? Icons.volume_off_rounded : icon, color: const Color(0xFFD9D5E0)),
          const SizedBox(width: 10),
          SizedBox(
            width: 74,
            child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFFD9D5E0))),
          ),
          Expanded(
            child: Slider(
              value: v,
              onChanged: (x) => level.value = x,
              semanticFormatterCallback: (x) => '%${(x * 100).round()}',
            ),
          ),
          SizedBox(
            width: 40,
            child: Text(
              v == 0 ? L('Kapalı') : '%${(v * 100).round()}',
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFD9D5E0)),
            ),
          ),
        ],
      ),
    ),
  );
}


/// Ana ekranın arka planı: üstte altın bir ışık ve kenarlarda koyulaşma.
/// Sabit çizilir (animasyon yok).
class _PremiumBackdrop extends StatelessWidget {
  const _PremiumBackdrop();

  @override
  Widget build(BuildContext context) => const Stack(
    fit: StackFit.expand,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(center: Alignment(0, -1.05), radius: 0.9, colors: [Color(0x33F2C14E), Color(0x00F2C14E)]),
        ),
      ),
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(radius: 1.15, colors: [Color(0x00000000), Color(0x00000000), Color(0x66000000)], stops: [0, 0.65, 1]),
        ),
      ),
    ],
  );
}
