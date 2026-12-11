import '../l10n/lang.dart';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app/sfx.dart';
import '../app/theme.dart';
import '../core/models.dart';
import '../creator/creator_hud.dart';
import '../creator/creator_layout.dart';
import '../creator/draggable_blocks.dart';
import '../widgets/auction_widgets.dart';
import '../onboarding/coach.dart';
import 'mode_scaffold.dart';
import 'share_card.dart';

/// Çekim modunda dış çizgili video yazısı, normalde sade metin.
Widget modeText(
  String text,
  double size, {
  Color color = Colors.white,
  FontWeight weight = FontWeight.w800,
  TextAlign align = TextAlign.left,
}) {
  if (CreatorMode.instance.on) return OutlinedLabel(text, size: size, color: color, align: align);
  return Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textAlign: align,
    style: TextStyle(fontSize: size, fontWeight: weight, color: color, height: 1.15),
  );
}

/// Sahne kartı: çekimde saydam, normalde ana ekran kartı.
BoxDecoration? stageDecoration({double radius = 22}) => CreatorMode.instance.on ? null : cardDecoration(radius: radius);

/// "1'den 10'a sırala": kategoriden rastgele 10 seçenek tek tek gelir,
/// oyuncu sıradakileri bilmeden her birini 1-10 arası bir yere koyar.
/// Yer seçildikten sonra değiştirilemez.
class RankScreen extends StatefulWidget {
  const RankScreen({super.key, required this.category, this.seed});
  final Category category;
  final int? seed;

  static const slots = 10;

  @override
  State<RankScreen> createState() => _RankScreenState();
}

class _RankScreenState extends State<RankScreen> {
  final _stageKey = GlobalKey();
  final _listKey = GlobalKey();
  late List<Item> _queue;
  final _placed = List<Item?>.filled(RankScreen.slots, null);
  int _index = 0;
  int? _flash;

  @override
  void initState() {
    super.initState();
    _deal();
  }

  void _deal() {
    final items = [...widget.category.items]..shuffle(Random(widget.seed));
    _queue = items.take(RankScreen.slots).toList();
    _placed.fillRange(0, RankScreen.slots, null);
    _index = 0;
    _flash = null;
  }

  bool get _done => _index >= _queue.length;
  Item? get _current => _done ? null : _queue[_index];

  void _place(int slot) {
    final it = _current;
    if (it == null || _placed[slot] != null) return;
    Sfx.instance.toss();
    setState(() {
      _placed[slot] = it;
      _flash = slot;
      _index++;
    });
  }

  void _share() => showShareCard(
    context,
    title: L('1\'den 10\'a'),
    subtitle: widget.category.title,
    caption: Lf('{0}: benim 1\'den 10\'a sıralamam. Sen olsan nasıl sıralardın? #EmuAcikArtirma', {'0': widget.category.title}),
    body: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < RankScreen.slots; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: EmuColors.gold),
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF1A1400)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _placed[i]?.name ?? '-',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final cur = _current;
    final w = MediaQuery.sizeOf(context).width;
    final art = (w * 0.26).clamp(84.0, 120.0);
    final bottom = MediaQuery.paddingOf(context).bottom;
    if (CreatorMode.instance.on) {
      return ModeScaffold(title: L('1\'den 10\'a'), subtitle: widget.category.title, child: _camLayout(bottom));
    }
    return ModeScaffold(
      title: L('1\'den 10\'a'),
      subtitle: widget.category.title,
      tour: CoachTour(
        id: 'rank',
        title: L('1\'DEN 10\'A'),
        steps: [
          CoachStep(_stageKey, L('Seçenekler sırayla tek tek gelir. Sıradakini burada görürsün; sonrakileri bilemezsin.')),
          CoachStep(_listKey, L('Gelen seçeneği 1\'den 10\'a kadar bir sıraya dokunup yerleştir. Bir kez koydun mu yeri değişmez!')),
          CoachStep(null, L('10 seçeneğin hepsi yerleşince sıralaman hazır. Paylaşıp arkadaşlarınla karşılaştırabilirsin.')),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 12 + bottom),
        child: Column(
          children: [
            // Sıradaki seçenek
            Container(
              key: _stageKey,
              height: art + 24,
              padding: const EdgeInsets.all(12),
              decoration: stageDecoration(),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                transitionBuilder: (c, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0.08, 0), end: Offset.zero).animate(a),
                    child: c,
                  ),
                ),
                child: cur == null
                    ? Row(
                        key: const ValueKey('done'),
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                modeText(L('Sıralama tamam'), 20, weight: FontWeight.w900),
                                const SizedBox(height: 4),
                                modeText(
                                  L('Paylaş ya da yeniden dene'),
                                  13,
                                  color: EmuColors.gold,
                                  weight: FontWeight.w700,
                                ),
                              ],
                            ),
                          ),
                          ModeButton(label: L('TEKRAR'), onTap: () => setState(_deal)),
                        ],
                      )
                    : Row(
                        key: ValueKey(cur.id),
                        children: [
                          SizedBox(
                            width: art,
                            height: art,
                            child: LotArt(item: cur, category: widget.category, mystery: false, radius: 14),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                modeText(
                                  '${_index + 1} / ${_queue.length}',
                                  12.5,
                                  color: EmuColors.gold,
                                  weight: FontWeight.w800,
                                ),
                                const SizedBox(height: 4),
                                modeText(cur.name, 19, weight: FontWeight.w900),
                                const SizedBox(height: 6),
                                modeText(L('Bir sıraya yerleştir'), 12.5, color: const Color(0xB3FFFFFF)),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 12),
            // 1..10
            Expanded(
              child: Container(
                key: _listKey,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: stageDecoration(),
                child: LayoutBuilder(
                  builder: (context, c) {
                    final h = (c.maxHeight / RankScreen.slots).clamp(28.0, 52.0);
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < RankScreen.slots; i++)
                          _RankRow(
                            height: h,
                            rank: i + 1,
                            item: _placed[i],
                            open: cur != null && _placed[i] == null,
                            flash: _flash == i,
                            last: i == RankScreen.slots - 1,
                            onTap: () => _place(i),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
            if (cur == null) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ModeButton(primary: true, icon: Icons.ios_share_rounded, label: L('PAYLAŞ'), onTap: _share),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Çekim düzeni: orta boş kalır (yüz görünsün). Üstte gelen seçenek,
  /// altta iki sütunlu 1-10 listesi; ikisi de sürüklenebilir.
  Widget _camLayout(double bottom) {
    final cur = _current;
    final w = MediaQuery.sizeOf(context).width;
    final top = cur == null
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [modeText(L('Sıralama tamam'), 18, weight: FontWeight.w900)],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white, width: 1.6),
                  ),
                  child: LotArt(item: cur, category: widget.category, mystery: false, radius: 9),
                ),
              ),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: w * 0.55),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    modeText('${_index + 1} / ${_queue.length}', 12, color: EmuColors.gold),
                    modeText(cur.name, 17, weight: FontWeight.w900),
                  ],
                ),
              ),
            ],
          );
    Widget col(int from) => Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = from; i < from + 5; i++)
            _RankRow(
              height: 30,
              rank: i + 1,
              item: _placed[i],
              open: cur != null && _placed[i] == null,
              flash: _flash == i,
              last: true,
              onTap: () => _place(i),
            ),
        ],
      ),
    );
    final list = SizedBox(
      width: w - 24,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [col(0), col(5)]),
          if (cur == null) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ModeButton(label: L('TEKRAR'), onTap: () => setState(_deal)),
                const SizedBox(width: 10),
                ModeButton(primary: true, icon: Icons.ios_share_rounded, label: L('PAYLAŞ'), onTap: _share),
              ],
            ),
          ],
        ],
      ),
    );
    return DraggableBlocks(
      padding: EdgeInsets.fromLTRB(12, 4, 12, 10 + bottom),
      blocks: [
        StageBlock('rank_top', top, initial: const Offset(0.5, 0), anchor: Alignment.topCenter),
        StageBlock('rank_list', list, initial: const Offset(0.5, 1), anchor: Alignment.bottomCenter),
      ],
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({
    required this.height,
    required this.rank,
    required this.item,
    required this.open,
    required this.flash,
    required this.last,
    required this.onTap,
  });
  final double height;
  final int rank;
  final Item? item;
  final bool open, flash, last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final size = (height * 0.4).clamp(13.0, 18.0);
    final cam = CreatorMode.instance.on;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: open ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        height: height,
        margin: const EdgeInsets.symmetric(horizontal: 8),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: flash ? EmuColors.gold.withValues(alpha: 0.2) : const Color(0x00000000),
          borderRadius: BorderRadius.circular(12),
          border: cam || last ? null : const Border(bottom: BorderSide(color: Color(0x14FFFFFF))),
        ),
        child: Row(
          children: [
            Container(
              width: size * 1.9,
              height: size * 1.9,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: item != null ? EmuColors.gold : const Color(0x33000000),
                border: Border.all(color: open ? EmuColors.gold : const Color(0x33FFFFFF), width: open ? 1.6 : 1),
              ),
              child: Text(
                '$rank',
                style: TextStyle(
                  fontSize: size * 0.82,
                  fontWeight: FontWeight.w900,
                  color: item != null ? const Color(0xFF1A1400) : Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: item != null
                  ? modeText(item!.name, size, weight: FontWeight.w800)
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: _Dashes(dim: !open),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Dashes extends StatelessWidget {
  const _Dashes({this.dim = false});
  final bool dim;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < 4; i++)
        Container(
          width: 10,
          height: 3,
          margin: const EdgeInsets.only(right: 5),
          decoration: BoxDecoration(
            color: dim ? const Color(0x40FFFFFF) : const Color(0x99FFFFFF),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
    ],
  );
}
