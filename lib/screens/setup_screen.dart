import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/game_setup.dart';
import '../app/theme.dart';
import '../core/catalog.dart';
import '../core/models.dart';
import '../core/nickname.dart';
import '../online/invite_links.dart';
import 'stats_screen.dart';
import '../game/bot.dart';
import '../game/local_session.dart';
import '../widgets/common.dart';
import '../widgets/pearl.dart';
import '../widgets/sprites.dart';
import '../widgets/white_flag.dart';
import 'categories_screen.dart';
import '../legal/legal_screens.dart';
import 'game_flow.dart';

/// Oyuna giriş: önce nasıl ve kaç kişi oynanacağı, sonra açık artırma modu.
/// Üyelik ekranı değildir; yalnızca tercihler.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.catalog});
  final Catalog catalog;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final g = GameSetup.instance;
  late final _me = TextEditingController(text: g.myName);
  late final _humans = List.generate(4, (i) => TextEditingController(text: g.humanName(i)));
  late final _nick = TextEditingController(text: g.nickname);
  late final _code = TextEditingController(text: g.joinCode);
  bool _busy = false;

  static const _theme = GroupTheme(Color(0xFF6B1424), Color(0xFF1A0408), Color(0xFFE3A0AA), Color(0xFF2A050C));

  @override
  void initState() {
    super.initState();
    g.addListener(_rebuild);
    InviteLinks.pendingCode.addListener(_onInvite);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onInvite());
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
      _snack('Davet: oda $code. Takma adını yazıp "Odaya katıl"a bas.');
    }
  }

  void _rebuild() => setState(() {});

  @override
  void dispose() {
    g.removeListener(_rebuild);
    InviteLinks.pendingCode.removeListener(_onInvite);
    _me.dispose();
    for (final c in _humans) {
      c.dispose();
    }
    _nick.dispose();
    _code.dispose();
    super.dispose();
  }

  bool get _joining => g.type == PlayType.online && g.onlineAction == OnlineAction.join;

  void _snack(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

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
          _snack('Oda kodu 5 karakter olmalı.');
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

  /// Ana ekrandaki kategori kartından doğrudan bir kategori seçildi.
  Future<void> _pick(Category c) async {
    FocusScope.of(context).unfocus();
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
    await Navigator.of(context).push(MaterialPageRoute(
      settings: const RouteSettings(name: categoriesRoute),
      builder: (_) => CategoriesScreen(catalog: widget.catalog),
    ));
    if (mounted) setState(() {});
  }

  /// Hemen oyna: rastgele bir kategoriyle, seçili rakiplerle maç hemen başlar.
  Future<void> _quickPlay() async {
    if (g.type == PlayType.online) g.type = PlayType.bots;
    final cats = widget.catalog.categories;
    final c = cats[DateTime.now().microsecond % cats.length];
    await _pick(c);
  }

  /// Oda kur / Kodla katıl / Rakipler: ilgili ayarlar alttan açılan pencerede.
  Future<void> _sheet({required String title, required Widget Function() body, String? action, VoidCallback? onAction}) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: EmuColors.panel,
        showDragHandle: true,
        builder: (ctx) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: ListenableBuilder(
            listenable: g,
            builder: (_, _) => SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                const SizedBox(height: 16),
                body(),
                if (action != null) ...[
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      onAction?.call();
                    },
                    child: Text(action),
                  ),
                ],
              ]),
            ),
          ),
        ),
      );

  void _createRoom() {
    g.type = PlayType.online;
    g.onlineAction = OnlineAction.create;
    _sheet(title: 'Oda kur', body: _players, action: 'Kategori seç', onAction: _continue);
  }

  void _joinWithCode() {
    g.type = PlayType.online;
    g.onlineAction = OnlineAction.join;
    _sheet(title: 'Kodla katıl', body: _players, action: 'Odaya katıl', onAction: _continue);
  }

  void _opponents() {
    if (g.type == PlayType.online) g.type = PlayType.bots;
    _sheet(
      title: 'Rakipler',
      body: () => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ChoiceTile(
          icon: 'robot',
          title: 'Botlara karşı',
          subtitle: 'Tek başına, bilgisayar rakiplerle.',
          selected: g.type == PlayType.bots,
          onTap: () => g.type = PlayType.bots,
        ),
        const SizedBox(height: 8),
        ChoiceTile(
          icon: 'people',
          title: 'Aynı telefonda',
          subtitle: 'Telefonu sırayla elden ele verin.',
          selected: g.type == PlayType.sameDevice,
          onTap: () => g.type = PlayType.sameDevice,
        ),
        const SizedBox(height: 18),
        _players(),
      ]),
      action: 'Tamam',
    );
  }

  String get _opponentLabel => g.type == PlayType.sameDevice
      ? '${g.humans} kişi · aynı telefon'
      : '${g.bots} bot · ${g.level.label}';

  @override
  Widget build(BuildContext context) {
    final saved = LocalSession.savedTitle(widget.catalog);
    return Scaffold(
      backgroundColor: _theme.bottom,
      bottomNavigationBar: _BottomBar(
        onStats: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StatsScreen())),
        onRules: _rules,
        onCategories: _openCategories,
        onAbout: () =>
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => AboutScreen(catalog: widget.catalog))),
      ),
      body: TexturedSurface(
        theme: _theme,
        child: SafeArea(
          bottom: false,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            children: [
              Row(children: [
                const EmuLogo(size: 46),
                const Spacer(),
                _RoundIcon(icon: Icons.tune_rounded, tooltip: 'Rakipler', onTap: _opponents),
              ]),
              const SizedBox(height: 12),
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
              Row(children: [
                Expanded(
                  child: _BigTile(
                    icon: Icons.add_rounded,
                    title: 'ODA KUR',
                    subtitle: 'Arkadaşlarını davet et',
                    top: const Color(0xFFB8344B),
                    bottom: const Color(0xFF7A1628),
                    edge: const Color(0xFF4A0B17),
                    onTap: _createRoom,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _BigTile(
                    icon: Icons.tag_rounded,
                    title: 'KODLA KATIL',
                    subtitle: 'Arkadaşının odasına gir',
                    top: const Color(0xFF3A3742),
                    bottom: const Color(0xFF26242D),
                    edge: const Color(0xFF121116),
                    onTap: _joinWithCode,
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              Center(
                child: _ModePill(mystery: g.mystery, onTap: () => g.mystery = !g.mystery),
              ),
              const SizedBox(height: 14),
              _PlayButton(busy: _busy, subtitle: 'Rakipler: $_opponentLabel', onTap: _quickPlay),
              const SizedBox(height: 14),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _LinkText(icon: Icons.grid_view_rounded, text: 'Kategori seçerek oyna', onTap: _openCategories),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text('•', style: TextStyle(color: Color(0x88FFFFFF))),
                ),
                _LinkText(icon: Icons.help_outline_rounded, text: 'Nasıl oynanır?', onTap: _rules),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _players() {
    switch (g.type) {
      case PlayType.bots:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionLabel('Kaç bot olsun? · toplam ${g.playerCount} kişi'),
          PillChoice<int>(values: const [1, 2, 3], labelOf: (v) => '$v bot', selected: g.bots, onChanged: (v) => g.bots = v),
          const SizedBox(height: 14),
          const SectionLabel('Zorluk'),
          PillChoice<BotLevel>(values: BotLevel.values, labelOf: (v) => v.label, selected: g.level, onChanged: (v) => g.level = v),
          const SizedBox(height: 14),
          TextField(
            controller: _me,
            maxLength: 16,
            onChanged: (v) => g.myName = v,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
                hintText: 'Adın (isteğe bağlı)', counterText: '', prefixIcon: Icon(Icons.person_outline_rounded)),
          ),
        ]);
      case PlayType.sameDevice:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SectionLabel('Kaç kişisiniz?'),
          PillChoice<int>(values: const [2, 3, 4], labelOf: (v) => '$v kişi', selected: g.humans, onChanged: (v) => g.humans = v),
          const SizedBox(height: 14),
          for (var i = 0; i < g.humans; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TextField(
                controller: _humans[i],
                maxLength: 16,
                onChanged: (v) => g.setHumanName(i, v),
                textInputAction: i == g.humans - 1 ? TextInputAction.done : TextInputAction.next,
                decoration: InputDecoration(
                  hintText: '${i + 1}. Oyuncu',
                  counterText: '',
                  prefixIcon: Padding(
                    padding: const EdgeInsets.all(12),
                    child: CircleAvatar(
                      radius: 11,
                      backgroundColor: EmuColors.players[i],
                      child: Text('${i + 1}',
                          style: TextStyle(fontSize: 11, color: EmuColors.onColor(EmuColors.players[i]), fontWeight: FontWeight.w900)),
                    ),
                  ),
                ),
              ),
            ),
        ]);
      case PlayType.online:
        final join = g.onlineAction == OnlineAction.join;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SectionLabel('Online'),
          PillChoice<OnlineAction>(
            values: OnlineAction.values,
            labelOf: (v) => v == OnlineAction.create ? 'Oda oluştur' : 'Odaya katıl',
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
              decoration: const InputDecoration(hintText: 'ODA KODU', counterText: ''),
            )
          else ...[
            const SectionLabel('Toplam oyuncu'),
            PillChoice<int>(
                values: const [2, 3, 4], labelOf: (v) => '$v kişi', selected: g.onlinePlayers, onChanged: (v) => g.onlinePlayers = v),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _nick,
            maxLength: 16,
            onChanged: (v) => g.nickname = v.trim(),
            decoration: const InputDecoration(
                hintText: 'Takma adın', counterText: '', prefixIcon: Icon(Icons.alternate_email_rounded)),
          ),
        ]);
    }
  }

  void _rules() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: EmuColors.panel,
        showDragHandle: true,
        builder: (ctx) => SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.85,
          child: SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              children: [
                const Text('Nasıl oynanır?', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                const Text("Açık artırmayla en güçlü 5'liyi kur.",
                    style: TextStyle(color: EmuColors.grey, fontSize: 14)),
                const SizedBox(height: 18),
                RulesSummary(playerCount: g.playerCount),
              ],
            ),
          ),
        ),
      );
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({required this.icon, required this.title, required this.text, required this.selected, required this.onTap});
  final String icon;
  final String title;
  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        button: true,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            constraints: const BoxConstraints(minHeight: 112),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: selected ? const Color(0x33FFFFFF) : const Color(0x14FFFFFF),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: selected ? EmuColors.bordoSheen.withValues(alpha: 0.9) : const Color(0x1FFFFFFF),
                  width: selected ? 1.4 : 1),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                SizedBox.square(
                  dimension: 44,
                  child: Pearl(
                    pal: selected ? Pal.redBand : Pal.onyx,
                    radius: 13,
                    shadowAlpha: selected ? 0.45 : 0.2,
                    shadowBlur: 10,
                    shadowY: 4,
                    child: Center(child: Sprite(icon, size: 30, cells: 20, shadow: false)),
                  ),
                ),
                const Spacer(),
                if (selected)
                  const Sprite('check', size: 22, cells: 16, shadow: false),
              ]),
              const SizedBox(height: 10),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 2),
              Text(text, style: const TextStyle(color: Color(0xB8F2F0F7), fontSize: 12.5, height: 1.25)),
            ]),
          ),
        ),
      );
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
            child: Row(children: [
              const Icon(Icons.play_circle_fill_rounded, color: EmuColors.gold, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Yarım kalan maç', style: TextStyle(fontWeight: FontWeight.w800)),
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: EmuColors.grey, fontSize: 13)),
                ]),
              ),
              const Text('Devam et', style: TextStyle(color: EmuColors.gold, fontWeight: FontWeight.w800)),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Tamamen ayrıl',
                onPressed: onSurrender,
                icon: const Icon(Icons.flag_rounded, color: Colors.white, size: 24),
              ),
            ]),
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

  Widget _tile(int i, List<Category> picks, int rest) => i < picks.length && i < 7
      ? CategoryCover(
          category: picks[i],
          theme: GroupTheme.of(catalog.groupOf(picks[i].group)?.palette ?? 'bordo'),
          titleSize: 11,
          onTap: () => onPick(picks[i]),
        )
      : GestureDetector(
          onTap: onOpenAll,
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0x26FFFFFF),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0x1FFFFFFF)),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('+$rest', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: EmuColors.gold)),
                const SizedBox(height: 2),
                const Text('HEPSİ', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 1)),
              ]),
            ),
          ),
        );

  @override
  Widget build(BuildContext context) {
    final picks = <Category>[];
    for (final gr in catalog.groupInfo) {
      for (final c in catalog.featured(gr)) {
        if (picks.length < 7 && !picks.contains(c)) picks.add(c);
      }
    }
    for (final c in catalog.categories) {
      if (picks.length < 7 && !picks.contains(c)) picks.add(c);
    }
    final rest = catalog.categories.length - picks.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: const Color(0x33000000),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0x1FFFFFFF)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          button: true,
          label: 'Tüm kategoriler',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpenAll,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                const Icon(Icons.grid_view_rounded, color: EmuColors.gold, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text('KATEGORİLER · ${catalog.categories.length}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: EmuColors.gold, size: 26),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 10),
        for (var row = 0; row < 2; row++) ...[
          if (row > 0) const SizedBox(height: 10),
          Row(children: [
            for (var col = 0; col < 4; col++) ...[
              if (col > 0) const SizedBox(width: 8),
              Expanded(child: AspectRatio(aspectRatio: 0.78, child: _tile(row * 4 + col, picks, rest))),
            ],
          ]),
        ],
      ]),
    );
  }
}


class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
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
            child: Icon(icon, color: EmuColors.gold, size: 24),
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
            border: Border.all(color: const Color(0x33FFFFFF)),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x33FFFFFF)),
              child: Icon(icon, color: EmuColors.gold, size: 24),
            ),
            const SizedBox(height: 8),
            FittedBox(
              child: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: 0.6)),
            ),
            const SizedBox(height: 2),
            FittedBox(
              child: Text(subtitle, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xCCF2F0F7))),
            ),
          ]),
        ),
      );
}

class _ModePill extends StatelessWidget {
  const _ModePill({required this.mystery, required this.onTap});
  final bool mystery;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Modu değiştir',
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
            decoration: BoxDecoration(
              color: const Color(0x55000000),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: EmuColors.gold.withValues(alpha: 0.6), width: 1.4),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 30,
                height: 30,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x33FFFFFF)),
                child: Center(child: Sprite(mystery ? 'mystery' : 'eye', size: 22, cells: 16, shadow: false)),
              ),
              const SizedBox(width: 10),
              const Text('Mod: ', style: TextStyle(fontSize: 14, color: Color(0xCCF2F0F7), fontWeight: FontWeight.w600)),
              Text(mystery ? 'GİZEMLİ' : 'NORMAL', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 0.8)),
              const SizedBox(width: 10),
              const Icon(Icons.swap_horiz_rounded, color: EmuColors.gold, size: 22),
            ]),
          ),
        ),
      );
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.busy, required this.subtitle, required this.onTap});
  final bool busy;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Pressable(
        edge: const Color(0xFF8A6210),
        radius: 26,
        depth: 7,
        onTap: busy ? null : onTap,
        child: Container(
          height: 104,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFDA6B), Color(0xFFE6B53A)],
            ),
            border: Border.all(color: const Color(0x88FFF4C8), width: 1.4),
          ),
          child: Row(children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF6B1424),
                border: Border.all(color: Colors.white, width: 4),
              ),
              child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 46),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                const FittedBox(
                  child: Text('HEMEN OYNA',
                      style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 0.5, color: Color(0xFF3A0710), height: 1)),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  child: Text(subtitle,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF5A300F))),
                ),
              ]),
            ),
          ]),
        ),
      );
}

class _LinkText extends StatelessWidget {
  const _LinkText({required this.icon, required this.text, required this.onTap});
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Flexible(
        child: GestureDetector(
          onTap: onTap,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: EmuColors.gold, size: 18),
            const SizedBox(width: 6),
            Flexible(
              child: Text(text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
      );
}

/// Alt menü: ortadaki "Oyna" bu ekran.
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.onStats, required this.onRules, required this.onCategories, required this.onAbout});
  final VoidCallback onStats, onRules, onCategories, onAbout;

  Widget _item(IconData icon, String label, VoidCallback? onTap, {bool active = false}) => Expanded(
        child: InkWell(
          onTap: onTap,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            active
                ? Container(
                    width: 52,
                    height: 40,
                    decoration: BoxDecoration(
                      color: EmuColors.gold,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [BoxShadow(color: Color(0xFF8A6210), offset: Offset(0, 3))],
                    ),
                    child: Icon(icon, color: const Color(0xFF3A0710), size: 30),
                  )
                : Icon(icon, color: const Color(0x99F2F0F7), size: 26),
            const SizedBox(height: 4),
            FittedBox(child: Text(label,
                maxLines: 1,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w900 : FontWeight.w600,
                    color: active ? Colors.white : const Color(0x99F2F0F7)))),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.fromLTRB(4, 10, 4, 8 + MediaQuery.paddingOf(context).bottom),
        decoration: const BoxDecoration(
          color: Color(0xFF1A0408),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: Color(0x22FFFFFF))),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          _item(Icons.bar_chart_rounded, 'İstatistik', onStats),
          _item(Icons.menu_book_rounded, 'Kurallar', onRules),
          _item(Icons.play_arrow_rounded, 'Oyna', null, active: true),
          _item(Icons.grid_view_rounded, 'Kategoriler', onCategories),
          _item(Icons.info_outline_rounded, 'Hakkında', onAbout),
        ]),
      );
}
