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

  @override
  Widget build(BuildContext context) {
    final saved = LocalSession.savedTitle(widget.catalog);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: _theme.bottom,
      body: TexturedSurface(
        theme: _theme,
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            Expanded(
              child: ListView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  Row(children: [
                    const EmuLogo(size: 52),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Nasıl oynanır?',
                      onPressed: _rules,
                      icon: const Sprite('mystery', size: 26, cells: 18),
                    ),
                    IconButton(
                      tooltip: 'İstatistikler',
                      onPressed: () =>
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StatsScreen())),
                      icon: const Icon(Icons.bar_chart_rounded, color: EmuColors.gold, size: 28),
                    ),
                    IconButton(
                      tooltip: 'Hakkında',
                      onPressed: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => AboutScreen(catalog: widget.catalog))),
                      icon: const Icon(Icons.info_outline_rounded, color: EmuColors.gold, size: 28),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  _CategoriesCard(
                    catalog: widget.catalog,
                    onOpenAll: _openCategories,
                    onPick: _pick,
                  ),
                  const SizedBox(height: 22),
                  const Text('Nasıl oynayalım?',
                      style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, height: 1.05)),
                  const SizedBox(height: 6),
                  const Text('Rakiplerini seç, kategoriyi sonra belirle.',
                      style: TextStyle(color: Color(0xCCF2F0F7), fontSize: 15)),
                  if (saved != null) ...[
                    const SizedBox(height: 16),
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
                  ],
                  const SizedBox(height: 24),
                  const SectionLabel('Oynama şekli'),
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
                  const SizedBox(height: 8),
                  ChoiceTile(
                    icon: 'globe',
                    title: 'Online',
                    subtitle: 'Oda kur ya da arkadaşının odasına katıl.',
                    selected: g.type == PlayType.online,
                    onTap: () => g.type = PlayType.online,
                  ),
                  const SizedBox(height: 26),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: KeyedSubtree(key: ValueKey('${g.type}-${g.onlineAction}'), child: _players()),
                  ),
                  if (!_joining) ...[
                    const SizedBox(height: 26),
                    const SectionLabel('Açık artırma modu'),
                    Row(children: [
                      Expanded(child: _ModeCard(
                        icon: 'eye',
                        title: 'Normal',
                        text: 'Seçeneği gör, teklif ver.',
                        selected: !g.mystery,
                        onTap: () => g.mystery = false,
                      )),
                      const SizedBox(width: 10),
                      Expanded(child: _ModeCard(
                        icon: 'mystery',
                        title: 'Gizemli',
                        text: 'İpucunu gör, sürprize teklif ver.',
                        selected: g.mystery,
                        onTap: () => g.mystery = true,
                      )),
                    ]),
                  ],
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + bottom),
              decoration: BoxDecoration(
                color: _theme.bottom.withValues(alpha: 0.92),
                border: const Border(top: BorderSide(color: Color(0x1FFFFFFF))),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(_joining ? 'Oda ayarları sunucudan gelir' : g.summary,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xCCF2F0F7), fontSize: 13)),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _busy ? null : _continue,
                  iconAlignment: IconAlignment.end,
                  icon: Icon(_joining ? Icons.login_rounded : Icons.arrow_forward_rounded, size: 20),
                  label: Text(_joining ? 'Odaya katıl' : 'Kategorilere geç'),
                ),
              ]),
            ),
          ]),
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

  @override
  Widget build(BuildContext context) {
    final picks = <Category>[];
    for (final gr in catalog.groupInfo) {
      for (final c in catalog.featured(gr)) {
        if (picks.length < 3 && !picks.contains(c)) picks.add(c);
      }
    }
    for (final c in catalog.categories) {
      if (picks.length < 3 && !picks.contains(c)) picks.add(c);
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
        Row(children: [
          for (var i = 0; i < 4; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: AspectRatio(
                aspectRatio: 0.8,
                child: i < picks.length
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
                          decoration: BoxDecoration(
                            color: const Color(0x26FFFFFF),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0x1FFFFFFF)),
                          ),
                          padding: const EdgeInsets.all(4),
                          child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Text('+$rest',
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: EmuColors.gold)),
                            const SizedBox(height: 2),
                            const Text('HEPSİ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 1)),
                          ])),
                        ),
                      ),
              ),
            ),
          ],
        ]),
      ]),
    );
  }
}
