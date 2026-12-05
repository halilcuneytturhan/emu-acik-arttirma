import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app/sfx.dart';
import '../app/theme.dart';
import '../core/models.dart';
import '../game/bid_table.dart';
import '../game/session.dart';
import '../widgets/arena.dart';
import '../widgets/auction_widgets.dart';
import '../widgets/bid_hourglass.dart';
import '../widgets/coin_layer.dart';
import '../widgets/common.dart';
import '../widgets/emu_coin.dart';
import '../widgets/pearl.dart';
import '../widgets/sprites.dart';
import 'result_screen.dart';

/// Açık artırma oyun ekranı.
///
/// Yukarıdan aşağıya: başlık ve tur, ürün görseli, ürün adı, en yüksek teklif,
/// oyuncu alanları, paraların toplandığı masa, kum saati, büyük artı butonu,
/// en altta sade PAS. Teklif dokunarak verilir; 3 saniye dokunulmazsa
/// kesinleşir (bkz. [BidTable]). Oyun kuralları motor/sunucudadır.
class AuctionScreen extends StatefulWidget {
  const AuctionScreen({super.key, required this.session, required this.isLocal});
  final AuctionSession session;
  final bool isLocal;

  @override
  State<AuctionScreen> createState() => _AuctionScreenState();
}

class _Toast {
  const _Toast(this.text, this.color, {this.seat});
  final String text;
  final Color color;
  final int? seat;
}

class _ProductFlight {
  const _ProductFlight({required this.item, required this.from, required this.to, required this.color});
  final Item? item;
  final Rect from;
  final Rect to;
  final Color color;
}

class _AuctionScreenState extends State<AuctionScreen> with TickerProviderStateMixin {
  AuctionSession get s => widget.session;
  late final BidTable table = BidTable(s);
  final CoinFx fx = CoinFx(coinSize: 34);

  final _layerKey = GlobalKey();
  final _pileKey = GlobalKey();
  final _plusKey = GlobalKey();
  final _bankKey = GlobalKey();
  final _heroKey = GlobalKey();
  final List<GlobalKey> _panelKeys = [];

  late final AnimationController _flashC =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final AnimationController _flightC =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 780));
  Color _flashColor = Emerald.glow;
  _ProductFlight? _flight;
  _Toast? _toast;
  Timer? _toastTimer;
  Timer? _secondTicker;
  bool _navigatedToResult = false;

  /// Kazanma animasyonu bitmeden el değiştirme ekranı açılmasın.
  bool _holdHandoff = false;
  Timer? _holdTimer;
  bool _reconcileQueued = false;
  double _lastLandSound = 0;
  late Random _pileRng = Random(s.lotIndex * 7919 + 1);

  @override
  void initState() {
    super.initState();
    table.onLotClosed = _onLotClosed;
    table.onTimerDone = Sfx.instance.timerDone;
    table.addListener(_onTable);
    s.addListener(_onSession);
    fx.onLand = () {
      if (fx.now - _lastLandSound > 0.05) {
        _lastLandSound = fx.now;
        Sfx.instance.land();
      }
    };
    unawaited(Sfx.instance.warmUp());
    // Online tur süresi göstergesi saniyede bir yenilenir.
    _secondTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && s.deadline != null) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reconcile();
      _onSession();
    });
  }

  @override
  void dispose() {
    table.removeListener(_onTable);
    s.removeListener(_onSession);
    table.dispose();
    fx.dispose();
    _flashC.dispose();
    _flightC.dispose();
    _toastTimer?.cancel();
    _holdTimer?.cancel();
    _secondTicker?.cancel();
    if (!_navigatedToResult) s.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- olaylar

  void _onTable() {
    if (!mounted) return;
    setState(() {});
    if (!_reconcileQueued) {
      _reconcileQueued = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _reconcileQueued = false;
        if (mounted) _reconcile();
      });
    }
  }

  void _onSession() {
    if (!mounted) return;
    if (s.finished && !_navigatedToResult) {
      _navigatedToResult = true;
      Future.delayed(const Duration(milliseconds: 2100), () {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) => ResultScreen(session: s, isLocal: widget.isLocal)));
      });
    }
    setState(() {});
  }

  /// Açık artırma kapandı: kazananın paraları kasaya, diğerlerininki
  /// sahiplerine döner; ürün kazananın alanına uçar.
  void _onLotClosed(LotClosed e) {
    final sold = e.sold;
    // Son teklif ekranda hiç atılmadıysa (ör. rakibin son hamlesi satışı
    // hemen kesinleştirdiyse) önce masaya fırlat.
    var extra = false;
    e.offers.forEach((seat, n) {
      final missing = n - fx.pileCount(seat);
      final from = _center(_panelKey(seat));
      if (missing > 0 && from != null) {
        extra = true;
        for (var k = 0; k < missing; k++) {
          fx.launch(seat: seat, color: _color(seat), from: from, to: _slot(), delay: k * 0.05, duration: 0.4);
        }
      }
    });
    final delay = extra ? 0.55 : 0.25;
    _holdHandoff = true;
    _holdTimer?.cancel();
    _holdTimer = Timer(Duration(milliseconds: sold != null ? 1700 : 1100), () {
      if (mounted) setState(() => _holdHandoff = false);
    });
    final bank = _center(_bankKey);
    fx.sweep((c) {
      if (sold != null && c.seat == sold.winner && bank != null) return bank;
      return _center(_panelKey(c.seat)) ?? c.to;
    }, delay: delay);
    _pileRng = Random(s.lotIndex * 7919 + 1);

    if (sold != null) {
      final color = _color(sold.winner);
      final from = _rect(_heroKey);
      final to = _rect(_panelKey(sold.winner));
      setState(() {
        _flashColor = color;
        if (from != null && to != null) {
          _flight = _ProductFlight(item: sold.item, from: from, to: to, color: color);
        }
      });
      _flashC.forward(from: 0);
      _flightC.forward(from: 0).whenComplete(() {
        if (mounted) setState(() => _flight = null);
      });
      Sfx.instance.win();
      _showToast(_Toast('${s.seats[sold.winner].name} kazandı · ${sold.price} EMU', color, seat: sold.winner));
    } else {
      _showToast(const _Toast('Satılmadı · sıradaki ürün', Emerald.mute));
    }
  }

  void _showToast(_Toast t) {
    _toastTimer?.cancel();
    setState(() => _toast = t);
    _toastTimer = Timer(const Duration(milliseconds: 1700), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  void _onPlus() {
    final seat = table.actingSeat;
    if (seat == null) return;
    if (table.tap()) {
      final from = _center(_plusKey);
      if (from != null) fx.launch(seat: seat, color: _color(seat), from: from, to: _slot());
      Sfx.instance.toss();
    } else {
      Sfx.instance.deny();
    }
  }

  Future<void> _onPass() async {
    if (table.actingSeat == null) return;
    Sfx.instance.deny();
    await table.pass();
  }

  // ---------------------------------------------------------------- paralar

  GlobalKey _panelKey(int seat) {
    while (_panelKeys.length <= seat) {
      _panelKeys.add(GlobalKey());
    }
    return _panelKeys[seat];
  }

  Color _color(int seat) => seatColor(s.seats[seat]);

  RenderBox? _box(GlobalKey k) {
    final r = k.currentContext?.findRenderObject();
    return r is RenderBox && r.attached && r.hasSize ? r : null;
  }

  Rect? _rect(GlobalKey k) {
    final b = _box(k), l = _box(_layerKey);
    if (b == null || l == null) return null;
    final tl = l.globalToLocal(b.localToGlobal(Offset.zero));
    return tl & b.size;
  }

  Offset? _center(GlobalKey k) => _rect(k)?.center;

  /// Masada doğal dağılımlı bir düşüş noktası.
  Offset _slot() {
    final r = _rect(_pileKey) ?? Rect.fromCenter(center: const Offset(200, 400), width: 200, height: 80);
    final a = _pileRng.nextDouble() * 2 * pi;
    final d = sqrt(_pileRng.nextDouble());
    final rx = max(10.0, r.width / 2 - fx.coinSize * 0.8);
    final ry = max(6.0, r.height / 2 - fx.coinSize * 0.7);
    return r.center + Offset(cos(a) * rx * d, sin(a) * ry * d);
  }

  /// Masadaki para sayısını teklif tutarlarıyla eşitler: rakip teklifleri
  /// alanlarından masaya uçar, pas geçenlerin paraları geri döner.
  void _reconcile() {
    for (var i = 0; i < s.seats.length; i++) {
      final want = table.offer(i);
      final have = fx.pileCount(i);
      final home = _center(_panelKey(i));
      if (home == null) continue;
      if (want > have) {
        for (var k = 0; k < want - have; k++) {
          fx.launch(seat: i, color: _color(i), from: home, to: _slot(), delay: k * 0.07, duration: 0.5);
        }
      } else if (want < have) {
        fx.recall(i, have - want, home);
      }
    }
  }

  // ---------------------------------------------------------------- çıkış

  Future<bool> _confirmExit() async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Emerald.card,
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

  Future<void> _tryExit() async {
    final nav = Navigator.of(context);
    if (await _confirmExit()) nav.pop();
  }

  void _showCollection(int seat) {
    final st = s.seats[seat];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Emerald.card,
      showDragHandle: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.55,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              PlayerBadge(seat: st, size: 22),
              const SizedBox(width: 8),
              Text('${st.isMe ? 'Senin koleksiyonun' : st.name} · ${s.picks(seat).length}/5',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            ]),
            const SizedBox(height: 10),
            Expanded(child: ArenaView(category: s.category, items: s.picks(seat), color: seatColor(st))),
          ]),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- arayüz

  @override
  Widget build(BuildContext context) {
    final seats = s.seats;
    final turn = s.turn;
    final acting = table.actingSeat;
    final activeColor = turn != null ? _color(turn) : Emerald.glow;
    final mq = MediaQuery.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _tryExit();
      },
      child: Scaffold(
        backgroundColor: Emerald.deep,
        body: DecoratedBox(
          decoration: const BoxDecoration(gradient: Emerald.background),
          child: Stack(key: _layerKey, children: [
            const Positioned.fill(child: GrainOverlay(opacity: 0.85)),
            SafeArea(
              bottom: false,
              child: LayoutBuilder(builder: (context, box) {
                final h = box.maxHeight;
                final compact = h < 700;
                final plusSize = compact ? 76.0 : 88.0;
                final rows = (seats.length + 1) ~/ 2;
                final showPicks = h >= 620 || seats.length <= 2;
                final panelsH = rows * (showPicks ? 91.0 : 62.0) + (rows - 1) * 8;
                final fixed = 48 + 52 + 46 + panelsH + 16 + 40 + plusSize * 1.35 + 40 + mq.padding.bottom;
                final double heroH = (h - fixed - 90).clamp(64.0, max(64.0, h * 0.3)).toDouble();
                return Column(children: [
                  _header(),
                  if (!s.connected) const _Notice(icon: Icons.wifi_off_rounded, text: 'Bağlantı koptu, yeniden bağlanılıyor…'),
                  if (s.lastError != null && table.notice == null)
                    _Notice(icon: Icons.info_outline_rounded, text: s.lastError!),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                    child: KeyedSubtree(
                      key: _heroKey,
                      child: LotHero(
                        item: s.currentItem,
                        category: s.category,
                        mystery: s.mystery,
                        hint: s.currentHint,
                        lotKey: s.lotIndex,
                        height: heroH,
                      ),
                    ),
                  ),
                  _lotName(),
                  _priceRow(acting),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
                    child: _panels(box.maxWidth - 28, showPicks),
                  ),
                  Expanded(child: _pile()),
                  _controls(acting, activeColor, plusSize),
                  SizedBox(height: mq.padding.bottom + 4),
                ]);
              }),
            ),
            Positioned.fill(child: CoinLayer(fx: fx)),
            Positioned.fill(child: IgnorePointer(child: _flashOverlay())),
            if (_flight != null) Positioned.fill(child: IgnorePointer(child: _productFlight())),
            if (_toast != null) _toastView(),
            if (s.needsHandoff && !_holdHandoff) _Handoff(session: s),
          ]),
        ),
      ),
    );
  }

  Widget _header() {
    final d = s.deadline;
    int? secs;
    if (d != null) secs = d.difference(DateTime.now().add(s.serverOffset)).inSeconds.clamp(0, 99);
    return SizedBox(
      height: 48,
      child: Row(children: [
        IconButton(
          tooltip: 'Çık',
          onPressed: _tryExit,
          icon: const Icon(Icons.close_rounded, color: EmuColors.ink),
        ),
        Expanded(
          child: Text(s.category.coverTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontFamily: 'InterTight', fontWeight: FontWeight.w900, fontSize: 17, color: EmuColors.ink)),
        ),
        if (s.mystery)
          const Padding(
            padding: EdgeInsets.only(right: 6),
            child: Tooltip(message: 'Gizemli mod', child: Sprite('mystery', size: 22, cells: 14, shadow: false)),
          ),
        if (secs != null)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Semantics(
              label: 'Tur süresi $secs saniye',
              child: Text('$secs sn',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 12.5, color: secs <= 5 ? const Color(0xFFFCA5A5) : Emerald.mute)),
            ),
          ),
        Container(
          margin: const EdgeInsets.only(right: 14),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0x2234D399),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Emerald.line),
          ),
          child: Text('Tur ${s.lotIndex + 1}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: Emerald.sheen)),
        ),
      ]),
    );
  }

  Widget _lotName() {
    final item = s.currentItem;
    final name = s.mystery ? 'Gizemli ürün' : (item?.name ?? '—');
    final sub = s.mystery ? null : (item?.role != null ? roleLabel(item!.role!) : null);
    return SizedBox(
      height: 52,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: Column(key: ValueKey('${s.lotIndex}-$name'), children: [
            Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontFamily: 'InterTight', fontSize: 21, fontWeight: FontWeight.w900, height: 1.1, color: EmuColors.ink)),
            if (sub != null)
              Text(sub, style: const TextStyle(fontSize: 11.5, color: Emerald.mute, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }

  Widget _priceRow(int? acting) {
    final hb = s.highBidder;
    final has = hb >= 0 && hb < s.seats.length && s.price > 0;
    final color = has ? _color(hb) : Emerald.sheen;
    return SizedBox(
      height: 46,
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        KeyedSubtree(key: _bankKey, child: EmuCoin(color: has ? color : Emerald.bright, size: 24, label: false)),
        const SizedBox(width: 8),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
          child: Text(has ? '${s.price}' : '—',
              key: ValueKey('${s.lotIndex}-${s.price}'),
              style: const TextStyle(fontFamily: 'InterTight', fontSize: 30, fontWeight: FontWeight.w900, height: 1, color: Colors.white)),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            has ? 'en yüksek · ${s.seats[hb].name}' : 'henüz teklif yok',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: has ? color : Emerald.mute),
          ),
        ),
        if (acting != null) ...[
          const SizedBox(width: 10),
          _MinPill(min: table.minBid, warn: table.notice == BidNotice.belowMin),
        ],
      ]),
    );
  }

  Widget _panels(double width, bool showPicks) {
    final seats = s.seats;
    final w = seats.length == 1 ? width : (width - 8) / 2;
    return Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
      for (var i = 0; i < seats.length; i++)
        SizedBox(
          width: w,
          child: KeyedSubtree(
            key: _panelKey(i),
            child: PlayerPanel(
              name: seats[i].name,
              color: _color(i),
              available: table.available(i),
              offer: table.offer(i),
              blocks: s.budget(i),
              picks: s.picks(i).length,
              active: s.turn == i,
              leading: s.highBidder == i && s.price > 0,
              passed: s.passedSeats.contains(i),
              items: s.picks(i),
              showPicks: showPicks,
              onTap: () => _showCollection(i),
            ),
          ),
        ),
    ]);
  }

  Widget _pile() => Padding(
        padding: const EdgeInsets.fromLTRB(28, 10, 28, 0),
        child: DecoratedBox(
          key: _pileKey,
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.all(Radius.elliptical(400, 120)),
            gradient: RadialGradient(
              colors: [Color(0x2234D399), Color(0x0834D399), Color(0x00000000)],
              stops: [0, 0.6, 1],
            ),
          ),
          child: const SizedBox.expand(),
        ),
      );

  Widget _controls(int? acting, Color color, double plusSize) {
    final t = s.turn;
    String status;
    Color statusColor = Emerald.mute;
    if (t == null) {
      status = s.finished ? 'Maç bitti' : '';
    } else if (acting != null) {
      switch (table.notice) {
        case BidNotice.belowMin:
          status = 'En az ${table.minBid} EMU olmalı · artır ya da pas geç';
          statusColor = const Color(0xFFFCA5A5);
        case BidNotice.budgetCap:
          status = 'Bütçe sınırı: en fazla ${s.maxBid(acting)} EMU';
          statusColor = const Color(0xFFFCD34D);
        case null:
          status = table.draft == 0 ? 'Sıra sende' : (table.sending ? 'Teklif veriliyor…' : '');
          statusColor = color;
      }
    } else if (table.sending) {
      status = 'Teklif veriliyor…';
    } else if (s.seats[t].isBot) {
      status = '${s.seats[t].name} düşünüyor…';
    } else {
      status = 'Sıra: ${s.seats[t].name}';
      statusColor = color;
    }
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        height: 18,
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 200),
          style: TextStyle(fontFamily: 'Figtree', fontSize: 12.5, fontWeight: FontWeight.w700, color: statusColor),
          child: Text(status, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
      const SizedBox(height: 2),
      BidHourglass(
        epoch: table.epoch,
        running: table.timing,
        duration: table.window,
        color: color,
        size: 38,
      ),
      KeyedSubtree(
        key: _plusKey,
        child: PlusButton(
          color: color,
          enabled: acting != null && !table.atCap,
          onPress: _onPlus,
          size: plusSize,
        ),
      ),
      SizedBox(
        height: 40,
        child: TextButton(
          onPressed: acting != null ? _onPass : null,
          style: TextButton.styleFrom(
            foregroundColor: EmuColors.ink,
            backgroundColor: Colors.transparent,
            disabledForegroundColor: const Color(0x44FFFFFF),
            disabledBackgroundColor: Colors.transparent,
            minimumSize: const Size(96, 36),
            textStyle: const TextStyle(fontFamily: 'InterTight', fontWeight: FontWeight.w800, letterSpacing: 2, fontSize: 13),
          ),
          child: const Text('PAS'),
        ),
      ),
    ]);
  }

  Widget _flashOverlay() => AnimatedBuilder(
        animation: _flashC,
        builder: (_, _) {
          final v = _flashC.value;
          if (v == 0 || v == 1) return const SizedBox.shrink();
          final a = v < 0.25 ? v / 0.25 : (1 - v) / 0.75;
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.35),
                radius: 0.9,
                colors: [_flashColor.withValues(alpha: 0.42 * a), _flashColor.withValues(alpha: 0)],
              ),
            ),
          );
        },
      );

  Widget _productFlight() {
    final f = _flight!;
    return AnimatedBuilder(
      animation: _flightC,
      builder: (_, _) {
        final t = Curves.easeInOutCubic.transform(_flightC.value);
        // Önce hafifçe büyüyüp parlar, sonra kazananın alanına küçülerek uçar.
        final start = Rect.fromCenter(center: f.from.center, width: f.from.width * 0.6, height: f.from.height * 0.6);
        final end = Rect.fromCenter(center: f.to.center, width: 34, height: 34);
        final r = Rect.lerp(start, end, t)!;
        return Stack(children: [
          Positioned.fromRect(
            rect: r,
            child: Opacity(
              opacity: t > 0.85 ? (1 - t) / 0.15 : 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: f.color.withValues(alpha: 0.6), blurRadius: 24)],
                ),
                child: LotArt(item: f.item, category: s.category, mystery: false, compact: true),
              ),
            ),
          ),
        ]);
      },
    );
  }

  Widget _toastView() {
    final t = _toast!;
    return Positioned(
      left: 0,
      right: 0,
      top: MediaQuery.paddingOf(context).top + 56,
      child: IgnorePointer(
        child: Center(
          child: TweenAnimationBuilder<double>(
            key: ValueKey(t.text),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutBack,
            builder: (_, v, child) => Transform.scale(scale: 0.85 + 0.15 * v, child: Opacity(opacity: v.clamp(0, 1), child: child)),
            child: Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                decoration: BoxDecoration(
                  color: const Color(0xEE04140F),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: t.color.withValues(alpha: 0.8), width: 1.5),
                  boxShadow: [BoxShadow(color: t.color.withValues(alpha: 0.35), blurRadius: 18)],
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (t.seat != null) ...[
                    EmuCoin(color: t.color, size: 18, label: false),
                    const SizedBox(width: 8),
                  ],
                  Text(t.text, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: EmuColors.ink)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MinPill extends StatelessWidget {
  const _MinPill({required this.min, required this.warn});
  final int min;
  final bool warn;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        key: ValueKey('$min-$warn'),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 420),
        builder: (_, v, child) => Transform.translate(
          offset: Offset(warn ? sin(v * pi * 6) * 4 * (1 - v) : 0, 0),
          child: child,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: warn ? const Color(0x33EF4444) : const Color(0x1A9FE3C6),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: warn ? const Color(0xFFFCA5A5) : Emerald.line),
          ),
          child: Text('min $min',
              style: TextStyle(
                  fontSize: 11.5, fontWeight: FontWeight.w800, color: warn ? const Color(0xFFFCA5A5) : Emerald.sheen)),
        ),
      );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(color: const Color(0x8C000000), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(icon, size: 17, color: Emerald.sheen),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5))),
        ]),
      );
}

/// Aynı telefonda sıra başka oyuncuya geçince cihaz el değiştirir; aynı kişi
/// yanlışlıkla peş peşe iki oyuncu adına işlem yapamaz.
class _Handoff extends StatelessWidget {
  const _Handoff({required this.session});
  final AuctionSession session;

  @override
  Widget build(BuildContext context) {
    final seat = session.seats[session.turn!];
    final color = seatColor(seat);
    return Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.2),
            radius: 1.1,
            colors: [Color.alphaBlend(color.withValues(alpha: 0.18), Emerald.base), Emerald.deep],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                EmuCoin(color: color, size: 96),
                const SizedBox(height: 18),
                Text('Sıra ${seat.name} oyuncusunda',
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                const Text('Telefonu ona ver.', style: TextStyle(color: Emerald.mute, fontSize: 16)),
                const SizedBox(height: 26),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: EmuColors.onColor(color)),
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
