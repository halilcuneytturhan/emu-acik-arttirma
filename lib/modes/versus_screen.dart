import '../l10n/lang.dart';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app/sfx.dart';
import '../app/theme.dart';
import '../core/catalog.dart';
import '../core/models.dart';
import '../widgets/auction_widgets.dart';
import '../widgets/rating_badge.dart';
import '../onboarding/coach.dart';
import 'mode_scaffold.dart';
import 'share_card.dart';
import '../creator/creator_layout.dart';
import '../creator/draggable_blocks.dart';
import 'rank_screen.dart';
import '../widgets/sprites.dart';
import '../match/player_look.dart' show PixelFaceIcon;

/// Turnuva havuzu: bir grubun ya da tüm kataloğun seçenekleri, aynı isim
/// bir kez sayılır.
List<Item> versusPool(Catalog catalog, String? group) {
  final seen = <String>{};
  return [
    for (final c in catalog.categories)
      if (group == null || c.group == group)
        for (final it in c.items)
          if (seen.add(it.name.toLowerCase())) it,
  ];
}

/// "O mu bu mu" havuzu: yalnızca bir kategorinin kartları (Süper Lig'in en
/// iyileri sadece kendi aralarında kıyaslanır).
List<Item> versusCategoryPool(Category c) {
  final seen = <String>{};
  return [
    for (final it in c.items)
      if (seen.add(it.name.toLowerCase())) it,
  ];
}

const kVersusSizes = [8, 16, 32, 64];

String roundName(int n) => switch (n) {
  2 => L('FİNAL'),
  4 => L('YARI FİNAL'),
  8 => L('ÇEYREK FİNAL'),
  _ => 'SON $n',
};

/// "O mu bu mu": eleme turnuvası. Her ekranda iki seçenek gelir, seçilen
/// bir üst tura çıkar; tek seçenek kalınca şampiyon olur.
class VersusScreen extends StatefulWidget {
  const VersusScreen({
    super.key,
    required this.catalog,
    required this.pool,
    required this.size,
    required this.title,
    this.seed,
  });
  final Catalog catalog;
  final List<Item> pool;
  final int size;
  final String title;
  final int? seed;

  @override
  State<VersusScreen> createState() => _VersusScreenState();
}

class _VersusScreenState extends State<VersusScreen> {
  final _aKey = GlobalKey();
  final _bKey = GlobalKey();
  final _progressKey = GlobalKey();
  late List<Item> _round;
  final _next = <Item>[];
  int _pair = 0;
  int? _picked;
  final _history = <List<Item>>[];

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    final p = [...widget.pool]..shuffle(Random(widget.seed));
    _round = p.take(widget.size).toList();
    _next.clear();
    _pair = 0;
    _picked = null;
    _history.clear();
  }

  Item? get _champion => _round.length == 1 ? _round.first : null;

  Future<void> _choose(int side) async {
    if (_picked != null || _champion != null) return;
    Sfx.instance.toss();
    setState(() => _picked = side);
    await Future<void>.delayed(const Duration(milliseconds: 280));
    if (!mounted) return;
    setState(() {
      _next.add(_round[_pair * 2 + side]);
      _picked = null;
      _pair++;
      if (_pair * 2 >= _round.length) {
        _history.add(_round);
        _round = [..._next];
        _next.clear();
        _pair = 0;
      }
    });
  }

  Category _cat(Item it) => widget.catalog.category(it.categoryId)!;

  void _share() {
    final c = _champion!;
    final runnerUp = _history.isNotEmpty ? _history.last.firstWhere((x) => x != c) : null;
    showShareCard(
      context,
      title: 'O mu bu mu · ${widget.size}',
      subtitle: widget.title,
      caption: Lf('{0}\'lik O mu bu mu turnuvamın şampiyonu: {1} 🏆 Seninki kim? #EmuAcikArtirma', {'0': widget.size, '1': c.name}),
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              PixelIcon(Icons.emoji_events_rounded, color: EmuColors.gold, size: 18),
              SizedBox(width: 6),
              Text(
                L('ŞAMPİYON'),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: EmuColors.gold),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(child: AspectRatio(aspectRatio: 0.8, child: _card(c, gold: true))),
          if (runnerUp != null) ...[
            const SizedBox(height: 8),
            Text(
              Lf('Finalde {0} elendi', {'0': runnerUp.name}),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xCCFFFFFF)),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final champ = _champion;
    final bottom = MediaQuery.paddingOf(context).bottom;
    if (CreatorMode.instance.on) {
      return ModeScaffold(
        title: L('O mu bu mu'),
        subtitle: champ != null ? widget.title : '${roundName(_round.length)} · ${widget.title}',
        child: _camLayout(champ, bottom),
      );
    }
    return ModeScaffold(
      title: L('O mu bu mu'),
      subtitle: champ != null ? widget.title : '${roundName(_round.length)} · ${widget.title}',
      tour: champ != null
          ? null
          : CoachTour(
              id: 'versus',
              title: L('O MU BU MU'),
              steps: [
                CoachStep(_aKey, L('İki seçenek karşı karşıya. Hangisini daha çok seviyorsan ona dokun.')),
                CoachStep(_bKey, L('Seçtiğin bir sonraki tura geçer, diğeri elenir. Doğru ya da yanlış yok, tamamen senin zevkin.')),
                CoachStep(_progressKey, L('Burada kaçıncı eşleşmede olduğun ve kaç seçenek kaldığı yazar. Tur tur ilerleyip şampiyonu bulursun.')),
              ],
            ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 14 + bottom),
        child: champ != null ? _championView(champ) : _duel(),
      ),
    );
  }

  /// Çekim düzeni: orta boş kalır (yüz görünsün); seçenekler altta küçük
  /// kartlar, ilerleme üstte. Bloklar sürüklenebilir.
  Widget _camLayout(Item? champ, double bottom) {
    final w = MediaQuery.sizeOf(context).width;
    final cardW = (w * 0.34).clamp(110.0, 170.0);
    final Widget top;
    final Widget low;
    if (champ != null) {
      top = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const PixelIcon(Icons.emoji_events_rounded, color: EmuColors.gold, size: 20),
          const SizedBox(width: 6),
          modeText(L('ŞAMPİYON'), 18, color: EmuColors.gold, weight: FontWeight.w900),
        ],
      );
      low = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: cardW,
            child: AspectRatio(aspectRatio: 0.8, child: _card(champ, gold: true)),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ModeButton(label: L('TEKRAR'), onTap: () => setState(_start)),
              const SizedBox(width: 10),
              ModeButton(primary: true, icon: Icons.ios_share_rounded, label: L('PAYLAŞ'), onTap: _share),
            ],
          ),
        ],
      );
    } else {
      final a = _round[_pair * 2], b = _round[_pair * 2 + 1];
      final total = _round.length ~/ 2;
      top = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          modeText(Lf('Eşleşme {0} / {1} · {2} kaldı', {'0': _pair + 1, '1': total, '2': _round.length}), 13, weight: FontWeight.w800),
          const SizedBox(height: 6),
          SizedBox(
            width: w * 0.6,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: _pair / total,
                minHeight: 4,
                backgroundColor: const Color(0x55000000),
                color: EmuColors.gold,
              ),
            ),
          ),
        ],
      );
      low = Stack(
        alignment: Alignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: cardW, child: _option(a, 0, fill: false)),
              const SizedBox(width: 16),
              SizedBox(width: cardW, child: _option(b, 1, fill: false)),
            ],
          ),
          IgnorePointer(
            child: Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: appPalette.value.play[3],
                border: Border.all(color: EmuColors.gold, width: 2),
              ),
              child: const Text(
                'VS',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.white),
              ),
            ),
          ),
        ],
      );
    }
    return DraggableBlocks(
      padding: EdgeInsets.fromLTRB(12, 4, 12, 12 + bottom),
      blocks: [
        StageBlock('vs_top', top, initial: const Offset(0.5, 0), anchor: Alignment.topCenter),
        StageBlock('vs_low', low, initial: const Offset(0.5, 1), anchor: Alignment.bottomCenter),
      ],
    );
  }

  Widget _duel() {
    final a = _round[_pair * 2], b = _round[_pair * 2 + 1];
    final total = _round.length ~/ 2;
    return Column(
      children: [
        Row(
          key: _progressKey,
          children: [
            modeText(Lf('Eşleşme {0} / {1}', {'0': _pair + 1, '1': total}), 13, color: const Color(0xCCFFFFFF), weight: FontWeight.w700),
            const Spacer(),
            modeText(Lf('{0} kaldı', {'0': _round.length}), 13, color: EmuColors.gold, weight: FontWeight.w800),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: (_pair) / total,
            minHeight: 5,
            backgroundColor: const Color(0x33000000),
            color: EmuColors.gold,
          ),
        ),
        const SizedBox(height: 10),
        // Kartlar üst üste: ekranın tamamını kullanır, büyük ve kolay dokunulur.
        Expanded(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Column(
                children: [
                  Expanded(child: KeyedSubtree(key: _aKey, child: _option(a, 0))),
                  const SizedBox(height: 14),
                  Expanded(child: KeyedSubtree(key: _bKey, child: _option(b, 1))),
                ],
              ),
              IgnorePointer(
                child: Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: appPalette.value.play[3],
                    border: Border.all(color: EmuColors.gold, width: 2.5),
                    boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 10)],
                  ),
                  child: const Text(
                    'VS',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        modeText(L('Birini seç'), 13, color: const Color(0xB3FFFFFF), align: TextAlign.center),
      ],
    );
  }

  Widget _card(Item it, {required bool gold, double radius = 18}) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: gold ? EmuColors.gold : const Color(0x33FFFFFF), width: gold ? 3 : 1),
      boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 6))],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(radius - 1),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _art(it, radius - 1),
          // Fotoğraflı kartta reytingi LotArt yazar.
          if (it.image == null) Align(alignment: Alignment.topLeft, child: Padding(padding: const EdgeInsets.all(6), child: RatingBadge(it, size: 18))),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00000000), Color(0xE6000000)],
                stops: [0.5, 1],
              ),
            ),
          ),
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  it.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, height: 1.1, fontWeight: FontWeight.w900, color: Colors.white),
                ),
                const SizedBox(height: 2),
                Text(
                  _cat(it).coverTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: EmuColors.gold),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  /// Kart görseli: fotoğrafı varsa o; yoksa sporcularda futbol maçındaki
  /// piksel yüz, diğerlerinde kategori simgesi + büyük baş harfler. Böylece
  /// iki kart hiçbir zaman aynı görünmez.
  Widget _art(Item it, double radius) {
    final cat = _cat(it);
    if (it.image != null) return LotArt(item: it, category: cat, mystery: false, radius: radius);
    final person = cat.group == 'Futbol ve Spor' && !const {'football_clubs', 'national_teams', 'olympic_sports'}.contains(cat.id);
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2C332C), Color(0xFF181C18)],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final side = c.biggest.shortestSide;
          return Padding(
            padding: EdgeInsets.only(bottom: side * 0.22),
            child: Center(
              child: person
                  ? PixelFaceIcon(it.name, size: side * 0.62)
                  // Dar kartta taşmasın: sığmazsa birlikte küçülür.
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Sprite(spriteForCategory(cat.id, cat.arena), size: side * 0.4, cells: 24),
                          SizedBox(width: side * 0.06),
                          Text(
                            LotArt.initialsOf(it.name),
                            style: TextStyle(fontSize: side * 0.3, fontWeight: FontWeight.w900, height: 1, color: EmuColors.gold),
                          ),
                        ],
                      ),
                    ),
            ),
          );
        },
      ),
    );
  }

  Widget _option(Item it, int side, {bool fill = true}) {
    final chosen = _picked == side, lost = _picked != null && _picked != side;
    return GestureDetector(
      onTap: () => _choose(side),
      child: AnimatedScale(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        scale: chosen ? 1.04 : (lost ? 0.94 : 1),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 220),
          opacity: lost ? 0.3 : 1,
          child: fill ? _card(it, gold: chosen) : AspectRatio(aspectRatio: 0.72, child: _card(it, gold: chosen)),
        ),
      ),
    );
  }

  Widget _championView(Item c) {
    final w = MediaQuery.sizeOf(context).width;
    final runnerUp = _history.isNotEmpty ? _history.last.firstWhere((x) => x != c) : null;
    return Column(
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const PixelIcon(Icons.emoji_events_rounded, color: EmuColors.gold, size: 22),
                  const SizedBox(width: 8),
                  modeText(L('ŞAMPİYON'), 18, color: EmuColors.gold, weight: FontWeight.w900),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: w * 0.56,
                child: AspectRatio(aspectRatio: 0.72, child: _card(c, gold: true, radius: 22)),
              ),
              if (runnerUp != null) ...[
                const SizedBox(height: 14),
                modeText(
                  Lf('Finalde {0} elendi', {'0': runnerUp.name}),
                  13,
                  color: const Color(0xB3FFFFFF),
                  align: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
        Row(
          children: [
            Expanded(
              child: ModeButton(label: L('TEKRAR'), onTap: () => setState(_start)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ModeButton(primary: true, icon: Icons.ios_share_rounded, label: L('PAYLAŞ'), onTap: _share),
            ),
          ],
        ),
      ],
    );
  }
}
