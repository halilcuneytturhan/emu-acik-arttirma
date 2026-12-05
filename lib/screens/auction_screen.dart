import 'dart:async';

import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../game/session.dart';
import '../widgets/arena.dart';
import '../widgets/common.dart';
import 'result_screen.dart';

class AuctionScreen extends StatefulWidget {
  const AuctionScreen({super.key, required this.session, required this.isLocal});
  final AuctionSession session;
  final bool isLocal;

  @override
  State<AuctionScreen> createState() => _AuctionScreenState();
}

class _AuctionScreenState extends State<AuctionScreen> with TickerProviderStateMixin {
  AuctionSession get s => widget.session;
  late TabController _tabs;
  int _amount = 2;
  int _lastSerial = 0;
  SoldEvent? _banner;
  Timer? _bannerTimer;
  bool _navigatedToResult = false;
  int? _lastTurnKey;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: s.seats.length, vsync: this, initialIndex: _mySeat ?? 0);
    _lastSerial = s.lastSold?.serial ?? 0;
    s.addListener(_onChange);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onChange());
  }

  int? get _mySeat {
    for (var i = 0; i < s.seats.length; i++) {
      if (s.seats[i].isMe) return i;
    }
    return null;
  }

  void _onChange() {
    if (!mounted) return;
    final sold = s.lastSold;
    if (sold != null && sold.serial != _lastSerial) {
      _lastSerial = sold.serial;
      AppSettings.instance.success();
      _bannerTimer?.cancel();
      setState(() => _banner = sold);
      _tabs.animateTo(sold.winner);
      _bannerTimer = Timer(const Duration(milliseconds: 1800), () {
        if (mounted) setState(() => _banner = null);
      });
    }
    // Sıra değişince teklif tutarı en düşük geçerli değere döner.
    final key = s.turn == null ? null : s.lotIndex * 100 + s.price * 10 + (s.turn ?? 0);
    if (key != _lastTurnKey) {
      _lastTurnKey = key;
      _amount = s.price + 1;
    }
    if (s.finished && !_navigatedToResult) {
      _navigatedToResult = true;
      Future.delayed(Duration(milliseconds: _banner != null ? 1900 : 300), () {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) => ResultScreen(session: s, isLocal: widget.isLocal)));
      });
    }
    setState(() {});
  }

  @override
  void dispose() {
    s.removeListener(_onChange);
    _bannerTimer?.cancel();
    _tabs.dispose();
    if (!_navigatedToResult) s.dispose();
    super.dispose();
  }

  Future<bool> _confirmExit() async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Maçtan çık?'),
        content: Text(widget.isLocal
            ? 'Maç kaydedildi. Ana menüden "Devam et" ile kaldığın yerden sürdürebilirsin.'
            : 'Maç sen yokken de sürer; sıran gelince süre dolarsa pas geçmiş sayılırsın. Aynı oda koduyla geri dönebilirsin.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Kal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Çık')),
        ],
      ),
    );
    return r == true;
  }

  @override
  Widget build(BuildContext context) {
    final seats = s.seats;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmExit()) nav.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.category.title, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          actions: [
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text('Satış ${(s.lotIndex + 1).clamp(1, s.totalLots)}/${s.totalLots}',
                    style: const TextStyle(color: EmuColors.grey, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
        body: Stack(children: [
          DecoratedBox(
            decoration: const BoxDecoration(gradient: EmuColors.pageGradient),
            child: SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                children: [
                  if (!s.connected)
                    const _Notice(icon: Icons.wifi_off_rounded, text: 'Bağlantı koptu, yeniden bağlanılıyor…'),
                  if (s.lastError != null) _Notice(icon: Icons.info_outline_rounded, text: s.lastError!),
                  _LotCard(session: s),
                  const SizedBox(height: 10),
                  _TurnBanner(session: s),
                  const SizedBox(height: 10),
                  _PlayersStrip(session: s),
                  const SizedBox(height: 12),
                  if (s.canAct) _BidControls(session: s, amount: _amount, onAmount: (v) => setState(() => _amount = v)),
                  const SizedBox(height: 14),
                  TabBar(
                    controller: _tabs,
                    isScrollable: seats.length > 3,
                    tabAlignment: seats.length > 3 ? TabAlignment.start : TabAlignment.fill,
                    indicatorColor: EmuColors.gold,
                    labelColor: EmuColors.ink,
                    unselectedLabelColor: EmuColors.grey,
                    dividerColor: Colors.transparent,
                    tabs: [
                      for (final st in seats)
                        Tab(
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            PlayerBadge(seat: st, size: 18),
                            const SizedBox(width: 6),
                            Flexible(child: Text(st.isMe ? '${st.name} (sen)' : st.name, overflow: TextOverflow.ellipsis)),
                          ]),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AnimatedBuilder(
                    animation: _tabs,
                    builder: (_, _) {
                      final i = _tabs.index;
                      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6, left: 2),
                          child: Text('${seats[i].name} · ${arenaFor(s.category.arena).title}',
                              style: const TextStyle(color: EmuColors.grey, fontSize: 13)),
                        ),
                        SizedBox(
                          height: 250,
                          child: ArenaView(
                            category: s.category,
                            items: s.picks(i),
                            color: seatColor(seats[i]),
                            highlightLast: _banner?.winner == i,
                          ),
                        ),
                      ]);
                    },
                  ),
                ],
              ),
            ),
          ),
          if (_banner != null) _SoldBanner(event: _banner!, seats: seats, mystery: s.mystery),
          if (s.needsHandoff) _Handoff(session: s),
        ]),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: EmuColors.bandDark, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(icon, size: 18, color: EmuColors.bandSheen),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ]),
      );
}

class _LotCard extends StatelessWidget {
  const _LotCard({required this.session});
  final AuctionSession session;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final item = s.currentItem;
    final seats = s.seats;
    final high = s.highBidder >= 0 && s.highBidder < seats.length ? seats[s.highBidder] : null;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: EmuColors.bordoGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: EmuColors.bordoDark.withValues(alpha: 0.6), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.mystery ? 'GİZEMLİ SEÇENEK' : 'SATIŞTA',
            style: const TextStyle(color: EmuColors.bordoSheen, fontSize: 12, letterSpacing: 1.2, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (s.mystery)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(16)),
              child: const Text('?', style: TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: EmuColors.gold)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Semantics(
                label: 'İpucu: ${s.currentHint ?? ''}',
                child: ExcludeSemantics(
                  child: Text(s.currentHint ?? '—',
                      style: const TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w700, color: EmuColors.ink)),
                ),
              ),
            ),
          ])
        else ...[
          Text(item?.name ?? '—',
              maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: EmuColors.ink, height: 1.15)),
          if (item?.role != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(item!.role!, style: const TextStyle(color: EmuColors.gold, fontWeight: FontWeight.w700)),
            ),
          const SizedBox(height: 6),
          Text(item?.description ?? '', style: const TextStyle(color: Color(0xE6FFFFFF), height: 1.35)),
        ],
        const SizedBox(height: 14),
        Row(children: [
          const Text('En yüksek teklif', style: TextStyle(color: EmuColors.bordoSheen, fontSize: 13)),
          const Spacer(),
          if (high != null) ...[
            PlayerBadge(seat: high, size: 20),
            const SizedBox(width: 6),
            Flexible(child: Text(high.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
            const SizedBox(width: 10),
          ],
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
            child: Text('${s.price}',
                key: ValueKey(s.price),
                style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: EmuColors.gold)),
          ),
        ]),
      ]),
    );
  }
}

class _TurnBanner extends StatelessWidget {
  const _TurnBanner({required this.session});
  final AuctionSession session;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final t = s.turn;
    if (t == null) return const SizedBox.shrink();
    final seat = s.seats[t];
    final mine = s.canAct || (seat.isMe);
    String text;
    if (seat.isBot) {
      text = '${seat.name} düşünüyor…';
    } else if (seat.isMe) {
      text = 'Sıra sende';
    } else {
      text = 'Sıra ${seat.name} oyuncusunda';
    }
    int? secs;
    final d = s.deadline;
    if (d != null) {
      secs = d.difference(DateTime.now().add(s.serverOffset)).inSeconds.clamp(0, 99);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: mine ? EmuColors.gold.withValues(alpha: 0.15) : EmuColors.panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: seatColor(seat), width: 1.4),
      ),
      child: Row(children: [
        PlayerBadge(seat: seat, size: 24),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
        if (secs != null)
          Semantics(
            label: 'Kalan süre $secs saniye',
            child: Text('$secs sn',
                style: TextStyle(fontWeight: FontWeight.w900, color: secs <= 5 ? EmuColors.bandSheen : EmuColors.ink)),
          ),
      ]),
    );
  }
}

class _PlayersStrip extends StatelessWidget {
  const _PlayersStrip({required this.session});
  final AuctionSession session;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final seats = s.seats;
    return Row(children: [
      for (var i = 0; i < seats.length; i++)
        Expanded(
          child: Container(
            margin: EdgeInsets.only(right: i == seats.length - 1 ? 0 : 6),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: EmuColors.panel,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: s.turn == i ? seatColor(seats[i]) : Colors.transparent, width: 1.5),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                PlayerBadge(seat: seats[i], size: 18),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(seats[i].name, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                ),
              ]),
              const SizedBox(height: 4),
              Text('${s.budget(i)} para', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
              Text('${s.picks(i).length}/5'
                  '${s.passedSeats.contains(i) ? ' · pas' : ''}'
                  '${s.highBidder == i ? ' · önde' : ''}',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: EmuColors.grey, fontSize: 11.5)),
            ]),
          ),
        ),
    ]);
  }
}

class _BidControls extends StatelessWidget {
  const _BidControls({required this.session, required this.amount, required this.onAmount});
  final AuctionSession session;
  final int amount;
  final ValueChanged<int> onAmount;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final me = s.turn!;
    final min = s.price + 1;
    final max = s.maxBid(me);
    final canBid = max >= min;
    final a = amount.clamp(min, canBid ? max : min);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: EmuColors.panel, borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        Wrap(spacing: 14, runSpacing: 4, alignment: WrapAlignment.center, children: [
          Text('Kalan para: ${s.budget(me)}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text('Seçimlerin: ${s.picks(me).length}/5', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text('Bu tur en fazla: $max', style: const TextStyle(fontWeight: FontWeight.w700, color: EmuColors.gold)),
        ]),
        const SizedBox(height: 12),
        if (canBid)
          Row(children: [
            _round(Icons.remove, a > min ? () => onAmount(a - 1) : null, 'Azalt'),
            Expanded(
              child: Text('$a', textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
            ),
            _round(Icons.add, a < max ? () => onAmount(a + 1) : null, 'Artır'),
          ])
        else
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('Bu fiyatı karşılayamazsın; pas geçebilirsin.', style: TextStyle(color: EmuColors.grey)),
          ),
        if (canBid)
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Wrap(spacing: 8, children: [
              for (final k in [1, 2, 5])
                ActionChip(
                  label: Text('+$k'),
                  onPressed: s.price + k <= max ? () => onAmount(s.price + k) : null,
                ),
            ]),
          ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () {
                AppSettings.instance.tap();
                s.pass();
              },
              child: const Text('Pas'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: FilledButton(
              onPressed: canBid
                  ? () {
                      AppSettings.instance.tap();
                      s.bid(a);
                    }
                  : null,
              child: Text(canBid ? '$a teklif ver' : 'Teklif veremezsin'),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _round(IconData icon, VoidCallback? on, String label) => IconButton.filledTonal(
        tooltip: label,
        iconSize: 28,
        constraints: const BoxConstraints.tightFor(width: 56, height: 56),
        onPressed: on,
        icon: Icon(icon),
      );
}

class _SoldBanner extends StatelessWidget {
  const _SoldBanner({required this.event, required this.seats, required this.mystery});
  final SoldEvent event;
  final List<Seat> seats;
  final bool mystery;

  @override
  Widget build(BuildContext context) {
    final w = seats[event.winner];
    return Positioned(
      left: 20,
      right: 20,
      top: 80,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutBack,
          builder: (_, v, child) => Transform.scale(scale: 0.8 + 0.2 * v, child: Opacity(opacity: v.clamp(0, 1), child: child)),
          child: Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: EmuColors.page.withValues(alpha: 0.96),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: EmuColors.gold, width: 2),
                boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 24)],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('SATILDI', style: TextStyle(color: EmuColors.gold, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 16)),
                const SizedBox(height: 6),
                if (mystery) const Text('Gizemli seçenek:', style: TextStyle(color: EmuColors.grey)),
                Text(event.item.name, textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, height: 1.1)),
                const SizedBox(height: 8),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  PlayerBadge(seat: w, size: 22),
                  const SizedBox(width: 8),
                  Flexible(child: Text('${w.name} · ${event.price} para', overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700))),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Aynı telefonda sıra başka oyuncuya geçince cihaz el değiştirir; aynı kişi
/// yanlışlıkla peş peşe iki oyuncu adına işlem yapamaz.
class _Handoff extends StatelessWidget {
  const _Handoff({required this.session});
  final AuctionSession session;

  @override
  Widget build(BuildContext context) {
    final seat = session.seats[session.turn!];
    return Positioned.fill(
      child: ColoredBox(
        color: EmuColors.page.withValues(alpha: 0.97),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                PlayerBadge(seat: seat, size: 72),
                const SizedBox(height: 18),
                Text('Sıra ${seat.name} oyuncusunda', textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                const Text('Telefonu ona ver.', style: TextStyle(color: EmuColors.grey, fontSize: 16)),
                const SizedBox(height: 26),
                FilledButton(
                  onPressed: session.confirmHandoff,
                  child: Text('Ben ${seat.name}, devam'),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
