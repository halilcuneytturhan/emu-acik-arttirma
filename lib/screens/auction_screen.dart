import 'dart:async';

import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../core/models.dart';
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

class _AuctionScreenState extends State<AuctionScreen> {
  AuctionSession get s => widget.session;
  int _amount = 2;
  int _lastSerial = 0;
  SoldEvent? _banner;
  Timer? _bannerTimer;
  bool _navigatedToResult = false;
  int? _lastTurnKey;

  @override
  void initState() {
    super.initState();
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
      _view = sold.winner;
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

  int _view = -1;

  int get _viewSeat => _view >= 0 && _view < s.seats.length ? _view : (_mySeat ?? 0);

  @override
  Widget build(BuildContext context) {
    final seats = s.seats;
    final theme = GroupTheme.forGroup(s.category.group);
    final short = s.category.coverTitle;
    final v = _viewSeat;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmExit()) nav.pop();
      },
      child: Scaffold(
        backgroundColor: theme.bottom,
        appBar: AppBar(
          backgroundColor: theme.top,
          titleSpacing: 0,
          title: Text(short, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontFamily: 'InterTight', fontWeight: FontWeight.w900, fontSize: 18)),
          actions: [
            if (s.mystery)
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: Tooltip(message: 'Gizemli mod', child: Icon(Icons.help_center_outlined, size: 20)),
              ),
            Container(
              margin: const EdgeInsets.only(right: 14),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(10)),
              child: Text('${(s.lotIndex + 1).clamp(1, s.totalLots)}/${s.totalLots}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            ),
          ],
        ),
        body: Stack(children: [
          TexturedSurface(
            theme: theme,
            child: Column(children: [
              if (!s.connected)
                const _Notice(icon: Icons.wifi_off_rounded, text: 'Bağlantı koptu, yeniden bağlanılıyor…'),
              if (s.lastError != null) _Notice(icon: Icons.info_outline_rounded, text: s.lastError!),
              _PlayersRow(session: s, viewing: v, onView: (i) => setState(() => _view = i)),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: _LotCard(session: s, theme: theme),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: Row(children: [
                  PlayerBadge(seat: seats[v], size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${seats[v].isMe ? 'Senin alanın' : '${seats[v].name} · alanı'} · ${s.picks(v).length}/5',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                    ),
                  ),
                  if (seats.length > 1)
                    const Text('Oyuncuya dokun, alanını gör',
                        style: TextStyle(color: Color(0x99F2F0F7), fontSize: 11)),
                ]),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                  child: ArenaView(
                    category: s.category,
                    items: s.picks(v),
                    color: seatColor(seats[v]),
                    highlightLast: _banner?.winner == v,
                  ),
                ),
              ),
              _BottomBar(session: s, theme: theme, amount: _amount, onAmount: (x) => setState(() => _amount = x)),
            ]),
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
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: const Color(0x8C000000), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(icon, size: 18, color: EmuColors.bandSheen),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ]),
      );
}

/// Kompakt oyuncu satırı: isim, kalan para, seçim sayısı; sırası gelen
/// vurgulu. Dokununca o oyuncunun alanı gösterilir.
class _PlayersRow extends StatelessWidget {
  const _PlayersRow({required this.session, required this.viewing, required this.onView});
  final AuctionSession session;
  final int viewing;
  final ValueChanged<int> onView;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final seats = s.seats;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      child: Row(children: [
        for (var i = 0; i < seats.length; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i == seats.length - 1 ? 0 : 6),
              child: Semantics(
                button: true,
                selected: viewing == i,
                label: '${seats[i].name}, ${s.budget(i)} para, ${s.picks(i).length} seçim'
                    '${s.turn == i ? ', sıra bu oyuncuda' : ''}',
                child: GestureDetector(
                  onTap: () => onView(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
                    decoration: BoxDecoration(
                      color: s.turn == i ? seatColor(seats[i]).withValues(alpha: 0.22) : const Color(0x40000000),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: s.turn == i
                            ? seatColor(seats[i])
                            : viewing == i
                                ? const Color(0x66FFFFFF)
                                : const Color(0x14FFFFFF),
                        width: s.turn == i ? 1.6 : 1,
                      ),
                    ),
                    child: ExcludeSemantics(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          PlayerBadge(seat: seats[i], size: 16),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(seats[i].name, maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                          ),
                        ]),
                        const SizedBox(height: 3),
                        Row(children: [
                          Text('${s.budget(i)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                          const Text(' para', style: TextStyle(color: EmuColors.grey, fontSize: 11)),
                          const Spacer(),
                          Text(s.passedSeats.contains(i) ? 'pas' : '${s.picks(i).length}/5',
                              style: const TextStyle(color: EmuColors.grey, fontSize: 11.5, fontWeight: FontWeight.w600)),
                        ]),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Satıştaki seçenek: sahayı kapatmayan yatay odak kartı.
class _LotCard extends StatelessWidget {
  const _LotCard({required this.session, required this.theme});
  final AuctionSession session;
  final GroupTheme theme;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final item = s.currentItem;
    final seats = s.seats;
    final high = s.highBidder >= 0 && s.highBidder < seats.length ? seats[s.highBidder] : null;
    final img = item?.image;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.surface.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.accent.withValues(alpha: 0.22)),
        boxShadow: const [BoxShadow(color: Color(0x4D000000), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Container(
          width: 64,
          height: 64,
          clipBehavior: Clip.antiAlias,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: theme.top,
            borderRadius: BorderRadius.circular(14),
          ),
          child: s.mystery
              ? Text('?', style: TextStyle(fontSize: 38, fontWeight: FontWeight.w900, color: theme.accent))
              : img != null
                  ? Image.asset(img.asset, fit: BoxFit.cover, width: 64, height: 64)
                  : Text(_initials(item?.name ?? '—'),
                      style: TextStyle(fontFamily: 'InterTight', fontSize: 22, fontWeight: FontWeight.w900, color: theme.accent)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(s.mystery ? 'GİZEMLİ SEÇENEK · İPUCU' : 'SATIŞTA',
                style: TextStyle(color: theme.accent, fontSize: 10.5, letterSpacing: 1.1, fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            if (s.mystery)
              Semantics(
                label: 'İpucu: ${s.currentHint ?? ''}',
                child: ExcludeSemantics(
                  child: Text(s.currentHint ?? '—',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w700)),
                ),
              )
            else ...[
              Text(item?.name ?? '—',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'InterTight', fontSize: 19, fontWeight: FontWeight.w900, height: 1.1)),
              const SizedBox(height: 2),
              Text(
                [if (item?.role != null) roleLabel(item!.role!), if (item != null) item.description].join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xCCF2F0F7), fontSize: 12.5, height: 1.25),
              ),
            ],
          ]),
        ),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
            child: Text('${s.price}',
                key: ValueKey(s.price),
                style: const TextStyle(fontFamily: 'InterTight', fontSize: 30, fontWeight: FontWeight.w900, color: EmuColors.gold, height: 1)),
          ),
          const SizedBox(height: 4),
          if (high != null)
            Row(mainAxisSize: MainAxisSize.min, children: [
              PlayerBadge(seat: high, size: 14),
              const SizedBox(width: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 70),
                child: Text(high.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
              ),
            ]),
        ]),
      ]),
    );
  }

  static String _initials(String n) {
    final parts = n.replaceAll(RegExp(r'\(.*?\)'), '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p.characters.first.toUpperCase()).join();
  }
}

/// Alt sabit alan: sıra kimde, teklif tutarı, artır/azalt, Pas ve Teklif.
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.session, required this.theme, required this.amount, required this.onAmount});
  final AuctionSession session;
  final GroupTheme theme;
  final int amount;
  final ValueChanged<int> onAmount;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final t = s.turn;
    final bottom = MediaQuery.paddingOf(context).bottom;
    int? secs;
    final d = s.deadline;
    if (d != null) secs = d.difference(DateTime.now().add(s.serverOffset)).inSeconds.clamp(0, 99);
    String status;
    if (t == null) {
      status = 'Satış tamamlandı';
    } else if (s.canAct) {
      status = 'Sıra sende';
    } else if (s.seats[t].isBot) {
      status = '${s.seats[t].name} düşünüyor…';
    } else {
      status = 'Sıra ${s.seats[t].name} oyuncusunda';
    }
    final me = t;
    final canAct = s.canAct && me != null;
    final min = s.price + 1;
    final max = canAct ? s.maxBid(me) : 0;
    final canBid = canAct && max >= min;
    final a = canBid ? amount.clamp(min, max) : min;
    return Container(
      padding: EdgeInsets.fromLTRB(14, 10, 14, 10 + bottom),
      decoration: BoxDecoration(
        color: const Color(0xF20E0D12),
        border: Border(top: BorderSide(color: theme.accent.withValues(alpha: 0.2))),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          if (t != null) PlayerBadge(seat: s.seats[t], size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(status, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5))),
          if (canAct)
            Text(canBid ? 'en fazla $max' : 'Bu fiyatı karşılayamazsın',
                style: const TextStyle(color: EmuColors.grey, fontSize: 12.5, fontWeight: FontWeight.w600)),
          if (secs != null) ...[
            const SizedBox(width: 10),
            Semantics(
              label: 'Kalan süre $secs saniye',
              child: Text('$secs sn',
                  style: TextStyle(fontWeight: FontWeight.w900, color: secs <= 5 ? EmuColors.bandSheen : EmuColors.ink)),
            ),
          ],
        ]),
        if (canAct) ...[
          const SizedBox(height: 10),
          Row(children: [
            _Step(icon: Icons.remove_rounded, label: 'Azalt', onTap: canBid && a > min ? () => onAmount(a - 1) : null),
            SizedBox(
              width: 52,
              child: Text(canBid ? '$a' : '—',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontFamily: 'InterTight', fontSize: 26, fontWeight: FontWeight.w900)),
            ),
            _Step(icon: Icons.add_rounded, label: 'Artır', onTap: canBid && a < max ? () => onAmount(a + 1) : null),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  side: const BorderSide(color: Color(0x40FFFFFF)),
                  padding: EdgeInsets.zero,
                ),
                onPressed: () {
                  AppSettings.instance.tap();
                  s.pass();
                },
                child: const Text('Pas'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48), padding: EdgeInsets.zero),
                onPressed: canBid
                    ? () {
                        AppSettings.instance.tap();
                        s.bid(a);
                      }
                    : null,
                child: Text(canBid ? '$a teklif ver' : 'Teklif yok'),
              ),
            ),
          ]),
        ],
      ]),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 44,
        height: 44,
        child: IconButton(
          tooltip: label,
          onPressed: onTap,
          style: IconButton.styleFrom(
            backgroundColor: const Color(0x1FFFFFFF),
            disabledBackgroundColor: const Color(0x0DFFFFFF),
            foregroundColor: EmuColors.ink,
          ),
          icon: Icon(icon, size: 22),
        ),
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
