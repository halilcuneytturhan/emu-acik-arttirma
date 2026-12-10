import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../core/wallet.dart';
import '../social/clan.dart';
import '../widgets/game_tutorial.dart' show PixelPanelPainter, PixelButton;
import '../widgets/pixel_text.dart';
import '../widgets/sprites.dart';

void _snack(BuildContext context, String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

Future<void> showClan(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ClanScreen()));

/// Klan rozeti: klan renginde piksel kalkan, içinde seçilen simge.
class ClanBadge extends StatelessWidget {
  const ClanBadge({super.key, required this.color, required this.sprite, this.size = 56});
  final Color color;
  final String sprite;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(
      painter: PixelPanelPainter(size / 20, Color.lerp(color, Colors.black, 0.55)!, _ramp(color), thin: true),
      child: Center(child: Sprite(sprite, size: size * 0.6, shadow: false)),
    ),
  );
}

List<Color> _ramp(Color c) => [
  Color.lerp(c, Colors.black, 0.6)!,
  Color.lerp(c, Colors.black, 0.35)!,
  c,
  Color.lerp(c, Colors.white, 0.25)!,
  Color.lerp(c, Colors.white, 0.5)!,
  Color.lerp(c, Colors.white, 0.85)!,
];

class ClanScreen extends StatefulWidget {
  const ClanScreen({super.key});
  @override
  State<ClanScreen> createState() => _ClanScreenState();
}

class _ClanScreenState extends State<ClanScreen> {
  @override
  void initState() {
    super.initState();
    // Üye listesi ve rütbeler sunucudan tazelenir.
    Clan.instance.refresh();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([Clan.instance, Wallet.instance]),
    builder: (context, _) {
      final c = Clan.instance;
      return Scaffold(
        backgroundColor: const Color(0xFF0B0A0F),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0B0A0F),
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          title: const Text('KLAN', style: TextStyle(fontFamily: pixelFont, fontSize: 22, letterSpacing: 3)),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Center(
                child: Text('${Wallet.instance.gems} ◆', style: const TextStyle(fontFamily: pixelFont, fontSize: 16, color: Color(0xFF7FD3FF))),
              ),
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: c.refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
            children: [
              if (c.busy) const LinearProgressIndicator(minHeight: 3, color: Color(0xFFE6B53A), backgroundColor: Colors.transparent),
              ...(!c.unlocked ? [_Locked(played: c.gamesPlayed)] : (c.inClan ? _inClan(context, c) : _noClan(context))),
            ],
          ),
        ),
      );
    },
  );

  List<Widget> _noClan(BuildContext context) => [
    _Panel(
      child: Column(
        children: [
          const ClanBadge(color: Color(0xFFE6B53A), sprite: 'crown', size: 72),
          const SizedBox(height: 12),
          const Text('KENDİ KLANINI KUR', style: TextStyle(fontFamily: pixelFont, fontSize: 20, color: Colors.white)),
          const SizedBox(height: 6),
          const Text(
            'Ad, kısaltma, renk ve rozet seç. Kodunu arkadaşlarına gönder: katılan herkes klan listesinde görünür. Maç oynadıkça rütben yükselir.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Color(0xAAFFFFFF), height: 1.35),
          ),
          const SizedBox(height: 14),
          PixelButton(label: 'KLAN KUR · ${Clan.createPrice} ◆', onTap: () => _create(context)),
          const SizedBox(height: 10),
          PixelButton(label: 'KODA KATIL', onTap: () => _join(context), ramp: rampViolet, height: 46, fontSize: 15),
        ],
      ),
    ),
    const SizedBox(height: 16),
    _rankTable(null),
  ];

  List<Widget> _inClan(BuildContext context, Clan c) {
    final next = c.nextRank;
    final k = next == null ? 1.0 : ((c.xp - c.rank.xp) / (next.xp - c.rank.xp)).clamp(0.0, 1.0);
    return [
      _Panel(
        child: Column(
          children: [
            Row(
              children: [
                ClanBadge(color: c.color, sprite: c.badge, size: 70),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('[${c.tag}]', style: TextStyle(fontFamily: pixelFont, fontSize: 14, color: c.color)),
                      Text(c.name.toUpperCase(), style: const TextStyle(fontFamily: pixelFont, fontSize: 22, color: Colors.white, height: 1.1)),
                      const SizedBox(height: 4),
                      Text('Klan kodu: ${c.code}', style: const TextStyle(fontSize: 12.5, color: Color(0xAAFFFFFF), fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Sprite(c.rank.sprite, size: 26, shadow: false),
                const SizedBox(width: 8),
                Text(c.rank.title.toUpperCase(), style: const TextStyle(fontFamily: pixelFont, fontSize: 16, color: Color(0xFFFFE15A))),
                const Spacer(),
                Text(next == null ? 'EN YÜKSEK RÜTBE' : '${c.xp}/${next.xp} XP', style: const TextStyle(fontFamily: pixelFont, fontSize: 12, color: Colors.white70)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (var i = 0; i < 20; i++)
                  Expanded(
                    child: Container(
                      height: 9,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      color: i < (k * 20).round() ? const Color(0xFFE6B53A) : const Color(0x22FFFFFF),
                    ),
                  ),
              ],
            ),
            if (next != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Sonraki rütbe: ${next.title}. Her maç 10, her galibiyet +15 XP.',
                    style: const TextStyle(fontSize: 12, color: Color(0x99FFFFFF))),
              ),
            const SizedBox(height: 14),
            PixelButton(
              label: 'ARKADAŞINI KLANA ÇAĞIR',
              onTap: () => SharePlus.instance.share(ShareParams(text: c.inviteText, subject: 'Klan daveti')),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      _membersPanel(context, c),
      const SizedBox(height: 18),
      const Text('KLAN EMOTLARI', style: TextStyle(fontFamily: pixelFont, fontSize: 16, color: Color(0xFFE6B53A), letterSpacing: 2)),
      const SizedBox(height: 4),
      Text(c.founder ? 'Açtığın emota dokun: klan rozeti olur.' : 'Emotlar senin; klan rozetini kurucu seçer.', style: TextStyle(fontSize: 12, color: Color(0x99FFFFFF))),
      const SizedBox(height: 10),
      GridView.count(
        crossAxisCount: 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.72,
        children: [for (final e in ClanEmote.all) _EmoteTile(e: e)],
      ),
      const SizedBox(height: 18),
      _rankTable(c.rank),
      const SizedBox(height: 16),
      TextButton(
        onPressed: () async {
          final ok = await showDialog<bool>(
            context: context,
            builder: (d) => AlertDialog(
              title: const Text('Klandan ayrıl?'),
              content: Text(c.founder ? 'Kurucusu olduğun klandan ayrılırsın; kurucu en yüksek rütbeli üye olur. Ödediğin elmas geri gelmez.' : 'Klandan ayrılırsın, klan rütben sıfırlanır. Emotların sende kalır.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
                TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Ayrıl')),
              ],
            ),
          );
          if (ok == true) {
            final e = await Clan.instance.leave();
            if (e != null && context.mounted) _snack(context, e);
          }
        },
        child: const Text('Klandan ayrıl', style: TextStyle(color: Color(0x88FFFFFF))),
      ),
    ];
  }

  /// Üyeler: rütbe ve XP'ye göre; kurucu üyeyi çıkarabilir.
  Widget _membersPanel(BuildContext context, Clan c) {
    final ms = c.members;
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('ÜYELER', style: TextStyle(fontFamily: pixelFont, fontSize: 15, color: Color(0xFFE6B53A), letterSpacing: 2)),
              const Spacer(),
              Text('${ms.length}/30', style: const TextStyle(fontFamily: pixelFont, fontSize: 13, color: Colors.white70)),
            ],
          ),
          const SizedBox(height: 8),
          if (ms.isEmpty)
            const Text('Üye listesi yükleniyor…', style: TextStyle(fontSize: 12.5, color: Color(0x99FFFFFF))),
          for (var i = 0; i < ms.length; i++)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: ms[i].me ? const Color(0x22E6B53A) : const Color(0x0FFFFFFF),
                border: Border.all(color: ms[i].me ? const Color(0x88E6B53A) : const Color(0x1FFFFFFF), width: 2),
              ),
              child: Row(
                children: [
                  SizedBox(width: 22, child: Text('${i + 1}', style: const TextStyle(fontFamily: pixelFont, fontSize: 14, color: Colors.white54))),
                  Sprite(ms[i].rank.sprite, size: 20, shadow: false),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${ms[i].nickname}${ms[i].me ? ' (sen)' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontFamily: pixelFont, fontSize: 14, color: Colors.white),
                        ),
                        Text('${ms[i].rank.title} · ${ms[i].xp} XP', style: const TextStyle(fontSize: 11, color: Color(0x99FFFFFF))),
                      ],
                    ),
                  ),
                  if (ms[i].owner) const Sprite('crown', size: 18, shadow: false),
                  if (c.founder && !ms[i].me)
                    GestureDetector(
                      onTap: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (d) => AlertDialog(
                            title: Text('${ms[i].nickname} çıkarılsın mı?'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
                              TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Çıkar')),
                            ],
                          ),
                        );
                        if (ok != true) return;
                        final e = await c.kick(ms[i]);
                        if (e != null && context.mounted) _snack(context, e);
                      },
                      child: const Padding(padding: EdgeInsets.only(left: 8), child: Sprite('block', size: 18, shadow: false)),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _rankTable(ClanRank? cur) => _Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('RÜTBELER', style: TextStyle(fontFamily: pixelFont, fontSize: 15, color: Color(0xFFE6B53A), letterSpacing: 2)),
        const SizedBox(height: 8),
        for (final r in ClanRank.all)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Sprite(r.sprite, size: 20, shadow: false),
                const SizedBox(width: 10),
                Text(r.title, style: TextStyle(fontFamily: pixelFont, fontSize: 14, color: r == cur ? const Color(0xFFFFE15A) : Colors.white)),
                const Spacer(),
                Text('${r.xp} XP', style: const TextStyle(fontFamily: pixelFont, fontSize: 12, color: Colors.white54)),
              ],
            ),
          ),
      ],
    ),
  );

  Future<void> _create(BuildContext context) async {
    final name = TextEditingController(), tag = TextEditingController();
    var color = 0;
    var badge = 'shield';
    String? err;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF14121A),
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: ClanBadge(color: Clan.colors[color], sprite: badge, size: 70)),
              const SizedBox(height: 12),
              TextField(controller: name, maxLength: 18, decoration: const InputDecoration(hintText: 'Klan adı', counterText: '')),
              const SizedBox(height: 8),
              TextField(
                controller: tag,
                maxLength: 4,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(hintText: 'Kısaltma (2-4 harf, ör. EMU)', counterText: ''),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < Clan.colors.length; i++)
                    GestureDetector(
                      onTap: () => set(() => color = i),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(color: Clan.colors[i], border: Border.all(color: i == color ? Colors.white : Colors.transparent, width: 3)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in const ['shield', 'sword', 'crown', 'flame', 'skull', 'bolt', 'star', 'paw'])
                    GestureDetector(
                      onTap: () => set(() => badge = s),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(border: Border.all(color: s == badge ? const Color(0xFFE6B53A) : const Color(0x33FFFFFF), width: 2)),
                        child: Sprite(s, size: 28, shadow: false),
                      ),
                    ),
                ],
              ),
              if (err != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(err!, style: const TextStyle(color: Color(0xFFFF8A8A), fontWeight: FontWeight.w700))),
              const SizedBox(height: 16),
              PixelButton(
                label: 'KUR · ${Clan.createPrice} ◆',
                onTap: () async {
                  if (Clan.instance.busy) return;
                  set(() => err = 'Kuruluyor…');
                  final e = await Clan.instance.create(name.text, tag.text, color, badge);
                  if (e != null) return set(() => err = e);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _join(BuildContext context) async {
    final code = TextEditingController();
    String? err;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF14121A),
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('KODA KATIL', textAlign: TextAlign.center, style: TextStyle(fontFamily: pixelFont, fontSize: 20)),
              const SizedBox(height: 12),
              TextField(controller: code, maxLength: 6, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(hintText: 'Klan kodu (6 karakter)', counterText: '')),
              if (err != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(err!, style: const TextStyle(color: Color(0xFFFF8A8A), fontWeight: FontWeight.w700))),
              const SizedBox(height: 16),
              PixelButton(
                label: 'KATIL',
                onTap: () async {
                  if (Clan.instance.busy) return;
                  set(() => err = 'Aranıyor…');
                  final e = await Clan.instance.join(code.text);
                  if (e != null) return set(() => err = e);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Locked extends StatelessWidget {
  const _Locked({required this.played});
  final int played;

  @override
  Widget build(BuildContext context) => _Panel(
    child: Column(
      children: [
        const Sprite('lock', size: 54, shadow: false),
        const SizedBox(height: 10),
        const Text('KLAN KİLİTLİ', style: TextStyle(fontFamily: pixelFont, fontSize: 22, color: Colors.white)),
        const SizedBox(height: 6),
        Text('Klan özelliği ${Clan.unlockGames} maç oynadıktan sonra açılır.', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xAAFFFFFF))),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < Clan.unlockGames; i++)
              Container(width: 40, height: 12, margin: const EdgeInsets.all(3), color: i < played ? const Color(0xFFE6B53A) : const Color(0x22FFFFFF)),
          ],
        ),
        const SizedBox(height: 6),
        Text('$played/${Clan.unlockGames} maç', style: const TextStyle(fontFamily: pixelFont, fontSize: 14, color: Color(0xFFE6B53A))),
      ],
    ),
  );
}

class _EmoteTile extends StatelessWidget {
  const _EmoteTile({required this.e});
  final ClanEmote e;

  @override
  Widget build(BuildContext context) {
    final c = Clan.instance;
    final owned = c.owns(e);
    return GestureDetector(
      onTap: () async {
        if (c.busy) return;
        if (owned) {
          final err = await c.setBadge(e.sprite);
          if (context.mounted) _snack(context, err ?? '${e.name} klan rozetin oldu.');
          return;
        }
        final err = await c.buyEmote(e);
        if (context.mounted) _snack(context, err ?? '${e.name} açıldı!');
      },
      child: Column(
        children: [
          Opacity(opacity: owned ? 1 : 0.55, child: ClanBadge(color: e.color, sprite: e.sprite, size: 58)),
          const SizedBox(height: 4),
          Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
          Text(owned ? (c.badge == e.sprite ? 'ROZET' : 'AÇIK') : '${e.price} ◆',
              style: TextStyle(fontFamily: pixelFont, fontSize: 12, color: owned ? const Color(0xFF7FE08A) : const Color(0xFF7FD3FF))),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: PixelPanelPainter(3, const Color(0xFF1A1522), rampGold),
    child: Padding(padding: const EdgeInsets.fromLTRB(18, 16, 18, 18), child: child),
  );
}
