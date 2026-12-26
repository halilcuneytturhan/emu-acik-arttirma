import '../widgets/pixel_dialog.dart';
import '../widgets/rating_badge.dart';
import '../l10n/lang.dart';
import '../onboarding/onboarding.dart';
import '../onboarding/coach.dart';
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import '../widgets/slow_loop.dart';
import '../widgets/game_tutorial.dart' show PixelCloseButton, PixelPanelPainter;
import '../app/music.dart';

import '../core/currency.dart';

import '../app/fonts.dart';
import '../app/sfx.dart';
import '../app/theme.dart';
import '../core/models.dart';
import '../core/wallet.dart';
import '../game/bid_table.dart';
import '../game/lineup.dart';
import '../game/session.dart';
import '../online/moderation.dart';
import '../online/online_session.dart';
import '../widgets/toast.dart' show emuSnack;
import '../widgets/arena.dart';
import '../widgets/auction_board.dart';
import '../app/game_setup.dart';
import '../widgets/draft_board.dart';
import '../widgets/auction_widgets.dart';
import '../widgets/coin_layer.dart';
import '../widgets/common.dart';
import '../widgets/emu_coin.dart';
import '../widgets/sprites.dart';
import 'lineup_edit_screen.dart';
import 'result_screen.dart';
import '../creator/creator_hud.dart';
import '../creator/creator_layout.dart';

/// Açık artırma ana oyun ekranı (tek sayfa).
///
/// Yukarıdan aşağıya: EMU AÇIK ARTIRMA başlığı ve tur; solda geri sayım ve kum
/// saati, ortada ürün fotoğrafı ve adı, sağda aktif oyuncunun kalan parası;
/// oyuncuların renkli bölgeleri ve birleşim noktasında ortak açık artırma
/// havuzu; en altta büyük artı butonu ve +1 EMU.
///
/// Akış: ürün tanıtımı (büyük → üstteki yerine küçülür) → teklifler (her
/// dokunuş +1 EMU, 3 sn) → kazanma (tokmak, ürün kazananın yuvasına uçar) →
/// sıradaki ürünün tanıtımı. Tanıtım ve kazanma sırasında sayaçlar durur.
class AuctionScreen extends StatefulWidget {
  const AuctionScreen({super.key, required this.session, required this.isLocal});
  final AuctionSession session;
  final bool isLocal;

  @override
  State<AuctionScreen> createState() => _AuctionScreenState();
}

class _Flight {
  const _Flight({required this.item, required this.from, required this.seat, required this.slot});
  final Item item;
  final Rect from;
  final int seat;
  final int slot;
}

class _AuctionScreenState extends State<AuctionScreen> with TickerProviderStateMixin, MusicScreen<AuctionScreen> {
  @override
  MusicTrack get musicTrack => MusicTrack.auction;

  AuctionSession get s => widget.session;
  late final BidTable table = BidTable(s);
  final CoinFx fx = CoinFx(coinSize: 26);

  /// Ürün tanıtımı süresi. Gizemli modda ipucu okunabilsin diye daha uzun.
  Duration get _introDur => Duration(milliseconds: s.mystery ? 5200 : 2500);
  static const _winDur = Duration(milliseconds: 1500);

  final _layerKey = GlobalKey();
  final _poolCoinKey = GlobalKey();
  final _plusKey = GlobalKey();
  final _artKey = GlobalKey();
  final _cardKey = GlobalKey();
  NavigatorState? _zoomNav; // büyütülmüş ürün açıkken
  final _kasaKey = GlobalKey();
  final List<GlobalKey> _regionKeys = [];
  final Map<String, GlobalKey> _slotKeys = {};

  late final AnimationController _introC = AnimationController(vsync: this, duration: _introDur);
  late final AnimationController _winC = AnimationController(vsync: this, duration: _winDur);
  late final AnimationController _shakeC = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );
  int _lastLeader = -1;
  int _shownLot = 0, _introLot = 0;
  Offset? _poolFocus;
  late final _pulseC = SlowLoop(vsync: this, duration: const Duration(milliseconds: 900), reverse: true, fps: 15);
  late final Animation<double> _pulseA = _pulseC.drive(CurveTween(curve: Curves.easeInOut));
  late final Animation<double> _flashA = _winC.drive(Animatable<double>.fromCallback((v) => sin(v * pi)));

  /// Maç başı geri sayımı: 3, 2, 1, 0 (= BAŞLA); null ise yok.
  int? _countdown;

  /// Maç başında, ürünler gelmeden önce mod tanıtımı gösteriliyor.
  bool _preTour = false;

  bool get _wantsPreTour => widget.isLocal && !CreatorMode.instance.on && !Onboarding.guiding && !ModeTour.seen(_tourId);

  String get _tourId => _list ? (s.mystery ? 'listMystery' : 'list') : (s.mystery ? 'mystery' : 'normal');

  /// Koltuk karakterleri: maç boyunca sabit.
  // Online rakiplerin karakteri sunucudan sonradan gelebilir: gelince yenilenir.
  List<EmuCharacter>? _charsCache;
  int _charsKey = -1;
  List<EmuCharacter> get _chars {
    if (_charsCache == null || _charsKey != remoteCharacters.length) {
      _charsKey = remoteCharacters.length;
      _charsCache = seatCharacters([for (final st in s.seats) (name: st.userId ?? st.name, me: st.isMe)]);
    }
    return _charsCache!;
  }
  Timer? _countTimer;
  Set<int> _knownLeft = {};
  // Üstteki kartın gösterdiği ürün (oturum bir sonraki ürüne geçse bile
  // kazanma animasyonu bitene kadar eskisi görünür).
  Item? _shownItem;
  String? _shownHint;
  bool _introActive = false;
  Item? _introItem;
  String? _introHint;

  _Flight? _flight;
  int? _winSeat;
  int? _hiddenSeat;
  int? _hiddenIndex;
  String? _toast;
  Timer? _toastTimer;
  Timer? _seqTimer;
  bool _navigatedToResult = false;
  bool _reconcileQueued = false;
  int? _lastTurn;
  double _lastLandSound = 0;

  @override
  void initState() {
    super.initState();
    _shownItem = s.currentItem;
    _shownLot = s.lotIndex;
    _shownHint = s.currentHint;
    _lastTurn = s.turn;
    table.onLotClosed = _onLotClosed;
    table.onTimerDone = Sfx.instance.timerDone;
    table.onTimeoutPass = Sfx.instance.warn;
    table.onForcedOpen = _onForcedOpen;
    table.addListener(_onTable);
    s.addListener(_onSession);
    CreatorMode.instance.enterHud();
    CreatorMode.instance.addListener(_onCreator);
    fx.onLand = () {
      if (fx.now - _lastLandSound > 0.05) {
        _lastLandSound = fx.now;
        Sfx.instance.land();
      }
    };
    unawaited(Sfx.instance.warmUp());
    table.paused = true;
    _knownLeft = s.leftSeats;
    final fresh =
        !s.finished &&
        s.lotIndex == 0 &&
        [for (var i = 0; i < s.seats.length; i++) s.picks(i).length].every((n) => n == 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _reconcile();
      if (!s.finished) {
        if (fresh && _wantsPreTour) {
          // Önce modun tanıtımı (oyun beklemede), bitince 3-2-1 ve ilk ürün.
          setState(() => _preTour = true);
        } else {
          fresh ? _startCountdown() : _startIntro();
        }
      }
      _onSession();
    });
  }

  @override
  void dispose() {
    // İlk maç yarıda bırakılsa da ipuçları sonraki maçlara taşınmasın.
    if (widget.isLocal && Onboarding.guiding) {
      Onboarding.guiding = false;
      ModeTour.done('normal');
    }
    table.removeListener(_onTable);
    s.removeListener(_onSession);
    CreatorMode.instance.leaveHud();
    CreatorMode.instance.removeListener(_onCreator);
    table.dispose();
    fx.dispose();
    _introC.dispose();
    _winC.dispose();
    _shakeC.dispose();
    _pulseC.dispose();
    _countTimer?.cancel();
    _toastTimer?.cancel();
    _seqTimer?.cancel();
    if (!_navigatedToResult) s.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- akış

  /// Maç başı: 3-2-1-BAŞLA. Katılan herkes ekrana yerleşmeden ilk ürün açılmaz.
  void _startCountdown() {
    s.holdFor(const Duration(milliseconds: 3600) + _introDur + const Duration(milliseconds: 200));
    setState(() => _countdown = 3);
    Sfx.instance.turn();
    _countTimer = Timer.periodic(const Duration(milliseconds: 850), (t) {
      if (!mounted) return t.cancel();
      final next = (_countdown ?? 0) - 1;
      if (next < 0) {
        t.cancel();
        setState(() => _countdown = null);
        _startIntro();
        return;
      }
      setState(() => _countdown = next);
      next == 0 ? Sfx.instance.intro() : Sfx.instance.turn();
    });
  }

  /// Ürün tanıtımı: büyük belirir, ~1,6 sn sonra üstteki yerine küçülür.
  void _startIntro() {
    s.holdFor(_introDur + const Duration(milliseconds: 200));
    setState(() {
      _introActive = true;
      _closeZoom();
      _introItem = s.currentItem;
      _introLot = s.lotIndex;
      _introHint = s.currentHint;
    });
    table.paused = true;
    Sfx.instance.intro();
    _introC.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      setState(() {
        _introActive = false;
        _shownItem = _introItem;
        _shownLot = _introLot;
        _shownHint = _introHint;
      });
      if (!_userPaused) table.paused = false;
    });
  }

  /// Açık artırma kapandı: kazanma animasyonu (veya "satılmadı"), sonra
  /// sıradaki ürünün tanıtımı.
  void _onLotClosed(LotClosed e) {
    table.paused = true;
    final sold = e.sold;
    // Son teklif ekranda hiç atılmadıysa önce havuza fırlat.
    var extra = false;
    e.offers.forEach((seat, n) {
      final missing = n - fx.pileCount(seat);
      final from = _center(_regionKey(seat));
      if (missing > 0 && from != null) {
        extra = true;
        final have = fx.pileCount(seat);
        for (var k = 0; k < missing; k++) {
          fx.launch(
            seat: seat,
            color: _color(seat),
            from: from,
            to: _poolSlot(seat, have + k),
            delay: k * 0.05,
            duration: 0.4,
          );
        }
      }
    });
    final sweepDelay = extra ? 0.5 : 0.3;
    // Kazananın paraları kasaya girer ve orada kalır; diğerleri sahiplerine döner.
    final kasa = _center(_kasaKey);
    fx.sweep(
      (c) => (sold != null && c.seat == sold.winner && kasa != null) ? kasa : (_center(_regionKey(c.seat)) ?? c.to),
      delay: sweepDelay,
    );

    final total = (sold != null ? _winDur : const Duration(milliseconds: 900)) + _introDur;
    s.holdFor(total + const Duration(milliseconds: 300));

    if (sold != null) {
      final pick = s.picks(sold.winner).length - 1;
      // Kadronun mini alanında yerleştiği yuvaya iner.
      final slot = _list ? pick : max(0, s.lineup(sold.winner).indexOf(pick));
      final from = _rect(_artKey);
      setState(() {
        _winSeat = sold.winner;
        _hiddenSeat = sold.winner;
        _hiddenIndex = pick;
        if (from != null) _flight = _Flight(item: sold.item, from: from, seat: sold.winner, slot: slot);
      });
      Sfx.instance.gavel();
      _winC.forward(from: 0).whenComplete(() {
        if (!mounted) return;
        setState(() {
          _flight = null;
          _winSeat = null;
          _hiddenSeat = null;
          _hiddenIndex = null;
        });
        _nextAfterClose();
      });
    } else {
      _showToast(L('SATILMADI'));
      _seqTimer?.cancel();
      _seqTimer = Timer(const Duration(milliseconds: 900), _nextAfterClose);
    }
  }

  void _nextAfterClose() {
    if (!mounted) return;
    if (s.finished) {
      _goResult();
      return;
    }
    _startIntro();
  }

  void _goResult() {
    if (_navigatedToResult) return;
    _navigatedToResult = true;
    Future.delayed(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      // Son oyuncu da geldi: hakemden önce kadro son kez düzenlenebilir.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => s.awaitingLineup
              ? LineupEditScreen(session: s, isLocal: widget.isLocal)
              : ResultScreen(session: s, isLocal: widget.isLocal),
        ),
      );
    });
  }

  void _showToast(String t) {
    _toastTimer?.cancel();
    setState(() => _toast = t);
    _toastTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  void _onTable() {
    if (!mounted) return;
    // Teklifi başka biri geçti: havuz sarsılır, kısa titreşim.
    final leader = table.poolLeader;
    if (leader != _lastLeader) {
      if (_lastLeader >= 0 && leader >= 0 && !_introActive) {
        _shakeC.forward(from: 0);
        Sfx.instance.deny();
      }
      _lastLeader = leader;
    }
    setState(() {});
    if (!_reconcileQueued) {
      _reconcileQueued = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _reconcileQueued = false;
        if (mounted) _reconcile();
      });
    }
  }

  void _onCreator() {
    if (mounted) setState(() {});
  }

  void _onSession() {
    if (!mounted) return;
    final left = s.leftSeats;
    for (final i in left.difference(_knownLeft)) {
      if (i < s.seats.length) _showToast(Lf('{0} AYRILDI', {'0': s.seats[i].name.toUpperCase()}));
    }
    _knownLeft = left;
    if (s.turn != _lastTurn) {
      _lastTurn = s.turn;
      if (s.turn != null && !_introActive && _winSeat == null) Sfx.instance.turn();
    }
    if (s.finished && !_navigatedToResult && _winSeat == null && !_introActive && _seqTimer?.isActive != true) {
      _goResult();
    }
    setState(() {});
  }

  /// Açan oyuncu süresinde teklif vermedi: zorunlu 1 paralık açılış uçar.
  void _onForcedOpen(int seat) {
    if (!mounted) return;
    final from = _center(_plusKey);
    if (from != null) {
      fx.launch(seat: seat, color: _color(seat), from: from, to: _poolSlot(seat, fx.pileCount(seat)), duration: 0.55);
    }
    Sfx.instance.toss();
  }

  void _onPlus() {
    final seat = table.actingSeat;
    if (seat == null) return;
    if (table.tap()) {
      final from = _center(_plusKey);
      if (from != null) {
        fx.launch(seat: seat, color: _color(seat), from: from, to: _poolSlot(seat, fx.pileCount(seat)), duration: 0.55);
      }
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

  // ---------------------------------------------------------------- konumlar

  GlobalKey _regionKey(int seat) {
    while (_regionKeys.length <= seat) {
      _regionKeys.add(GlobalKey());
    }
    return _regionKeys[seat];
  }

  GlobalKey _slotKey(int seat, int i) => _slotKeys.putIfAbsent('$seat/$i', GlobalKey.new);

  Color _color(int seat) => seatColor(s.seats[seat]);
  Color _accent(int seat) => Board.accentOf(_color(seat));

  RenderBox? _box(GlobalKey k) {
    final r = k.currentContext?.findRenderObject();
    return r is RenderBox && r.attached && r.hasSize ? r : null;
  }

  Rect? _rect(GlobalKey k) {
    final b = _box(k), l = _box(_layerKey);
    if (b == null || l == null) return null;
    return l.globalToLocal(b.localToGlobal(Offset.zero)) & b.size;
  }

  Offset? _center(GlobalKey k) => _rect(k)?.center;

  /// Oyuncunun havuzdaki dilimi: paraları kendi renginde, kendi bölgesine
  /// bakan dilimde üst üste birikir. [k] o oyuncunun kaçıncı parası.
  Offset _poolSlot(int seat, int k) {
    final r = _rect(_poolCoinKey) ?? Rect.fromCenter(center: const Offset(200, 400), width: 150, height: 150);
    final home = _center(_regionKey(seat)) ?? r.center.translate(0, 1);
    final v = home - r.center;
    final dir = v.distance == 0 ? const Offset(0, 1) : v / v.distance;
    // Yandan gelen yığınlar rakamın yanına değil, biraz altına ve kenara iner:
    // yoksa "6 MDH" gibi rakamın üstüne biner.
    // Yığın çemberin içinde, oyuncunun tarafında durur; rakamın üstüne binmez.
    final rad = r.width / 2;
    // Hep rakamın altındaki bantta: üstteki oyuncular kenara yakın, alttakiler
    // ortaya yakın; böylece 3-4 kişide de yazının üstüne binmez, çakışmaz.
    final up = dir.dy < -0.5, down = dir.dy > 0.5;
    final base = r.center +
        Offset(dir.dx.sign * rad * (up ? 0.58 : down ? 0.28 : 0.42), rad * (up ? 0.4 : down ? 0.6 : 0.5));
    final col = k ~/ 7, row = k % 7;
    final side = dir.dx >= 0 ? 1.0 : -1.0;
    return base + Offset(col * 7.0 * side, 8 - row * 3.4);
  }

  /// Havuzdaki para sayısını tekliflerle eşitler: rakip teklifleri
  /// bölgelerinden havuza uçar, pas geçenlerin paraları geri döner.
  void _reconcile() {
    if (_winSeat != null) return;
    for (var i = 0; i < s.seats.length; i++) {
      final want = table.offer(i);
      final have = fx.pileCount(i);
      final home = _center(_regionKey(i));
      if (home == null) continue;
      if (want > have) {
        for (var k = 0; k < want - have; k++) {
          fx.launch(seat: i, color: _color(i), from: home, to: _poolSlot(i, have + k), delay: k * 0.07, duration: 0.5);
        }
      } else if (want < have) {
        fx.recall(i, have - want, home);
      }
    }
  }

  // ---------------------------------------------------------------- çıkış

  Future<bool> _confirmExit() async {
    final r = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: L('Kapat'),
      barrierColor: const Color(0xCC000000),
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (_, a, _, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(
          scale: Tween(begin: 0.9, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
          child: child,
        ),
      ),
      pageBuilder: (ctx, _, _) => _ExitSheet(local: widget.isLocal),
    );
    return r == true;
  }

  void _closeZoom() {
    final nav = _zoomNav;
    _zoomNav = null;
    if (nav != null && nav.canPop()) nav.pop();
  }

  /// Ürün kartına dokununca kart yerinden büyüyerek ortaya gelir; tekrar
  /// dokununca (ya da ürün satılınca) eski yerine küçülerek döner.
  void _zoomProduct() {
    final item = _shownItem;
    final from = _rect(_artKey);
    if (item == null || from == null) return;
    final screen = MediaQuery.sizeOf(context);
    final w = min(screen.width * 0.78, 340.0);
    final to = Rect.fromCenter(center: screen.center(Offset.zero) - const Offset(0, 30), width: w, height: w);
    setState(() => _zoomNav = Navigator.of(context));
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: L('Kapat'),
      barrierColor: const Color(0xC0000000),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (ctx, _, _) => const SizedBox.shrink(),
      transitionBuilder: (ctx, a, _, _) {
        final t = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic).value;
        final r = Rect.lerp(from, to, t)!;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.pop(ctx),
          child: Stack(
            children: [
              Positioned.fromRect(
                rect: r,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Board.gold.withValues(alpha: 0.7), width: 2),
                    boxShadow: [BoxShadow(color: Board.gold.withValues(alpha: 0.3 * t), blurRadius: 40)],
                  ),
                  // Açıldıktan sonra iki parmakla yakınlaştırılıp kaydırılabilir.
                  child: ClipOval(
                    child: InteractiveViewer(
                      minScale: 1,
                      maxScale: 5,
                      panEnabled: t > 0.99,
                      scaleEnabled: t > 0.99,
                      child: LotArt(item: item, category: s.category, mystery: false, radius: 999),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 24,
                right: 24,
                top: to.bottom + 18,
                child: Opacity(
                  opacity: t,
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.name.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white),
                        ),
                        FittedBox(fit: BoxFit.scaleDown, child: RatingLine(item)),
                        const SizedBox(height: 6),
                        Text(
                          L('İki parmakla yakınlaştır · kapatmak için dokun'),
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0x99FFFFFF)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ).whenComplete(() {
      if (mounted) setState(() => _zoomNav = null);
    });
  }

  /// Elmasla açılan ikinci ipucu: maçta bir kez, yalnız botlara karşı.
  String? _extraHint;
  int _extraHintLot = -1;

  bool get _canBuyHint =>
      _extraHint == null &&
      !_introActive &&
      !_busyAnim &&
      !Onboarding.guiding &&
      !CreatorMode.instance.on &&
      _shownHint != null &&
      _shownLot == s.lotIndex &&
      s.secondHint != null &&
      Wallet.instance.canPayHint;

  /// Elması düşer, o anki ürünün ikinci ipucu açılır; okunurken oyun durur.
  Future<void> _buyHint() async {
    if (!_canBuyHint || !Wallet.instance.payHint()) return;
    _extraHint = s.secondHint;
    _extraHintLot = s.lotIndex;
    _setUserPaused(true);
    await _showHint();
    if (mounted) _setUserPaused(false);
  }

  /// Gizemli üründe karta dokununca ipucu tekrar gösterilir.
  Future<void> _showHint() async {
    final base = _shownHint;
    if (base == null) return;
    final hint = _extraHint != null && _extraHintLot == _shownLot ? '$base\n\n$_extraHint' : base;
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: L('Kapat'),
      barrierColor: const Color(0xB3000000),
      transitionDuration: const Duration(milliseconds: 200),
      transitionBuilder: (_, a, _, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(
          scale: Tween(begin: 0.9, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
          child: child,
        ),
      ),
      pageBuilder: (ctx, _, _) => GestureDetector(
        onTap: () => Navigator.pop(ctx),
        child: Center(
          child: Material(
            type: MaterialType.transparency,
            child: CustomPaint(painter: PixelPanelPainter(3, const Color(0xF2161320), rampGold), child: Container(
              width: 300,
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
              
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '?',
                    style: TextStyle(fontSize: 44, fontWeight: FontWeight.w900, height: 1, color: Board.gold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    L('İPUCU'),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 3, color: Board.mute),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    hint,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 17,
                      height: 1.35,
                      fontWeight: FontWeight.w700,
                      color: Board.goldLight,
                    ),
                  ),
                ],
              ),
            )),
          ),
        ),
      ),
    );
  }

  Future<void> _tryExit() async {
    final nav = Navigator.of(context);
    if (await _confirmExit()) {
      s.leave();
      nav.pop();
    }
  }

  void _showCollection(int seat) {
    final st = s.seats[seat];
    showPixelSheet<void>(
      context: context,
      backgroundColor: Board.panel,
      showDragHandle: true,
      enableDrag: false,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.6,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: ListenableBuilder(
            listenable: s,
            builder: (_, _) {
              final can = s.canArrange(seat);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${st.name} · ${s.picks(seat).length}/5',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  if (can) ...[
                    const SizedBox(height: 4),
                    Text(
                      L('Bir seçimi basılı tut, başka yere sürükle: yerleri değişir.'),
                      style: TextStyle(color: Board.mute, fontSize: 12.5),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Expanded(
                    child: ArenaView(
                      category: s.category,
                      items: s.picks(seat),
                      color: _accent(seat),
                      lineup: s.lineup(seat),
                      formation: s.formation(seat),
                      onSwap: can ? (a, b) => s.setLineup(seat, swapSlots(s.lineup(seat), a, b)) : null,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- arayüz

  bool get _busyAnim => _introActive || _winSeat != null || (_seqTimer?.isActive ?? false);

  @override
  Widget build(BuildContext context) {
    // Zemindeki saha çizgileri havuzun merkezinden geçsin.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final c = _center(_poolCoinKey);
      if (c != null && (_poolFocus == null || (c - _poolFocus!).distance > 1)) setState(() => _poolFocus = c);
    });
    final mq = MediaQuery.of(context);
    final turn = s.turn;
    final acting = table.actingSeat;
    final activeAccent = turn != null ? _accent(turn) : Board.gold;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _tryExit();
      },
      child: CreatorMode.instance.on
          ? _creatorScaffold()
          : Scaffold(
              backgroundColor: Board.background,
              body: Stack(
                key: _layerKey,
                children: [
                  Positioned.fill(
                    // Liste modunda maç yok: arka planda saha/oyun sahnesi değil, sade zemin.
                    child: _list
                        ? DecoratedBox(
                            // Seçili renk paletine göre zemin.
                            decoration: BoxDecoration(
                              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [EmuColors.homeTop, EmuColors.page, EmuColors.homeBottom]),
                            ),
                          )
                        : ThemedBackdrop(arena: s.category.arena, focus: _poolFocus),
                  ),
                  SafeArea(
                    bottom: false,
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final h = box.maxHeight;
                        final plus = h < 620 ? 62.0 : (h < 680 ? 70.0 : 84.0);
                        // İki kişide her telefonda aynı oran (Pro Max'teki görünüm standart):
                        // oyuncu kartları kullanılabilir yüksekliğin %38'ini alır; fotoğraf,
                        // başlık/durum/alt butonların (≈ plus + 138) kalanını kullanır.
                        // Küçük ekranda (iPhone SE) fotoğraf biraz kısalır, tabaklar büyüsün diye
                        // oyuncu kartlarına daha çok yer kalır.
                        final topH = s.seats.length <= 2 ? max(120.0, h * (h < 680 ? 0.55 : 0.62) - (plus + 138)) : (h * 0.14).clamp(86.0, 124.0);
                        return Column(
                          children: [
                            _header(),
                            if (!s.connected) _notice(Icons.wifi_off_rounded, L('Bağlantı koptu, yeniden bağlanılıyor…')),
                            if (s.lastError != null) _notice(Icons.info_outline_rounded, s.lastError!),
                            if (!_list) ...[
                              SizedBox(height: topH, child: _topRow(activeAccent)),
                              const SizedBox(height: 8),
                            ],
                            Expanded(
                              child: Padding(
                                // Oyuncu alanları ekran genişliğini daha çok kullanır.
                                padding: EdgeInsets.symmetric(horizontal: _list ? 14 : 8),
                                child: _list ? _listBoard() : _board(),
                              ),
                            ),
                            const SizedBox(height: 8),
                            _status(acting),
                            _controls(acting, activeAccent, plus),
                            SizedBox(height: mq.padding.bottom + 6),
                          ],
                        );
                      },
                    ),
                  ),
                  Positioned.fill(child: CoinLayer(fx: fx)),
                  if (_flight != null) Positioned.fill(child: IgnorePointer(child: RepaintBoundary(child: _flightView()))),
                  if (_introActive) Positioned.fill(child: RepaintBoundary(child: _introView())),
                  if (_toast != null) _toastView(),
                  if (_countdown != null) Positioned.fill(child: StartCountdown(value: _countdown!)),
                  if (s.needsHandoff && !_busyAnim) _Handoff(session: s),
                  if (_userPaused) Positioned.fill(child: _pauseOverlay()),
                  // Tablo/liste görünümünde emoji tepkileri: oyuncunun tarafında, fotoğrafın üstünde.
                  if (_list)
                    for (final b in _bubbles())
                      Positioned(
                        top: mq.padding.top + 70,
                        left: b.seat == 0 ? 24 : null,
                        right: b.seat == 0 ? null : 24,
                        child: IgnorePointer(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _ReactionBubble(key: ValueKey('t${b.id}'), emoji: b.emoji, size: 64),
                              Text(
                                b.seat < s.seats.length ? s.seats[b.seat].name : '',
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, shadows: [Shadow(blurRadius: 4)]),
                              ),
                            ],
                          ),
                        ),
                      ),
                  if (_guideTipVisible(_guideTip()) case final tip?)
                    Positioned.fill(
                      child: CoachOverlay(
                        key: ValueKey(tip.$1),
                        target: tip.$3,
                        text: tip.$2,
                        step: tip.$1,
                        onOk: () => setState(() => _guideSeen.add(tip.$1)),
                      ),
                    )
                  else if (!Onboarding.guiding)
                    Positioned.fill(child: _modeTour()),
                ],
              ),
            ),
    );
  }

  /// Çekim modu: kameranın üstüne saydam, video altyazısı tarzı katman.
  Widget _creatorScaffold() => Scaffold(
    backgroundColor: Colors.transparent,
    body: Stack(
      children: [
        Positioned.fill(
          child: CreatorHud(
            session: s,
            table: table,
            item: _shownItem,
            lot: (_shownLot + 1).clamp(1, max(1, s.totalLots)),
            colorOf: _color,
            onPlus: () {
              if (table.tap()) {
                Sfx.instance.toss();
              } else {
                Sfx.instance.deny();
              }
            },
            onPass: _onPass,
          ),
        ),
        if (_countdown != null) Positioned.fill(child: StartCountdown(value: _countdown!)),
        if (s.needsHandoff && !_busyAnim) _Handoff(session: s),
      ],
    ),
  );

  Widget _notice(IconData icon, String text) => Container(
    margin: const EdgeInsets.fromLTRB(14, 0, 14, 6),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(color: const Color(0x8C000000), borderRadius: BorderRadius.circular(12)),
    child: Row(
      children: [
        PixelIcon(icon, size: 17, color: Board.goldLight),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5))),
      ],
    ),
  );

  /// Gelen tepkileri ilk görüldükleri anla tutar; 2,4 sn ekranda kalır.
  final Map<int, DateTime> _reactSeen = {};
  bool _reactPrimed = false;

  List<({int id, int seat, String emoji})> _bubbles() {
    final all = s.reactions;
    final now = DateTime.now();
    for (final r in all) {
      // Ekrana girişte eski tepkiler yeniden oynatılmaz.
      _reactSeen.putIfAbsent(r.id, () => _reactPrimed ? now : now.subtract(const Duration(minutes: 1)));
    }
    _reactPrimed = true;
    final live = [
      for (final r in all)
        if (now.difference(_reactSeen[r.id]!) < const Duration(milliseconds: 2400)) r,
    ];
    // Koltuk başına yalnızca en sonuncusu.
    final bySeat = <int, ({int id, int seat, String emoji})>{};
    for (final r in live) {
      bySeat[r.seat] = r;
    }
    return bySeat.values.toList();
  }

  Future<void> _reactionPicker() async {
    final online = s as OnlineSession;
    final e = await showPixelSheet<String>(
      context: context,
      backgroundColor: EmuColors.page,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final em in OnlineSession.reactionEmojis)
                InkWell(
                  borderRadius: BorderRadius.circular(30),
                  onTap: () => Navigator.pop(ctx, em),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(em, style: const TextStyle(fontSize: 34)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (e == null) return;
    final err = await online.react(e);
    if (err != null && mounted) ScaffoldMessenger.of(context).showSnackBar(emuSnack(err));
  }

  /// Online maçta bir oyuncuyu şikâyet etme / engelleme.
  Future<void> _playerSafety() async {
    final online = s as OnlineSession;
    final roomId = online.roomId;
    final others = online.otherPlayers;
    if (roomId == null || others.isEmpty) return;
    final picked = await showPixelSheet<({String user, String nickname})>(
      context: context,
      backgroundColor: EmuColors.page,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(20, 18, 20, 6),
              child: Text(L('Hangi oyuncu?'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            ),
            for (final p in others)
              ListTile(
                leading: const PixelIcon(Icons.person_outline_rounded),
                title: Text(Blocklist.display(p.user, p.nickname)),
                onTap: () => Navigator.pop(ctx, p),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    await showPlayerActions(
      context,
      roomId: roomId,
      user: picked.user,
      nickname: picked.nickname,
      onChanged: () => setState(() {}),
    );
  }

  Widget _header() => SizedBox(
    height: 56,
    width: double.infinity,
    child: Stack(
      alignment: Alignment.center,
      children: [
        if (s is OnlineSession)
          Positioned(
            right: 48,
            child: IconButton(
              tooltip: L('Tepki gönder'),
              onPressed: _reactionPicker,
              icon: const PixelIcon(Icons.emoji_emotions_outlined, color: Board.mute, size: 22),
            ),
          ),
        // NORMAL'de tablo ↔ liste görünümü (yalnız görünüş; kurallar aynı).
        if (_list)
          Positioned(
            left: 48,
            child: IconButton(
              tooltip: _table ? L('Liste görünümü') : L('Tablo görünümü'),
              onPressed: _busyAnim || _countdown != null ? null : _toggleView,
              icon: PixelIcon(_table ? Icons.view_list_rounded : Icons.grid_view_rounded, color: Board.goldLight, size: 24),
            ),
          ),
        if (s is! OnlineSession)
          Positioned(
            right: 48,
            child: IconButton(
              tooltip: L('Duraklat'),
              onPressed: _busyAnim || _countdown != null || s.finished ? null : () => _setUserPaused(true),
              icon: const PixelIcon(Icons.pause_rounded, color: Board.goldLight, size: 24),
            ),
          ),
        Positioned(
          left: 4,
          child: PixelCloseButton(onTap: _tryExit),
        ),
        if (s is OnlineSession)
          Positioned(
            right: 4,
            child: IconButton(
              tooltip: L('Oyuncular'),
              onPressed: _playerSafety,
              icon: const PixelIcon(Icons.group_rounded, color: Board.goldLight, size: 22),
            ),
          ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // "Açık Artırma" yerine oynanan kategorinin adı (Tatlılar, Süper Lig Efsaneleri…).
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const EmuLogo(size: 27),
                const SizedBox(width: 7),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width - 250),
                  // Uzun adlar (ör. "Günlük Hayatı Kolaylaştıran Güçler") iki satıra iner.
                  child: s.category.title.length > 16
                      ? Text(
                          s.category.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: s.category.title.length > 26 ? 11.5 : 14, height: 1.1, color: Board.goldLight, shadows: const [Shadow(color: Color(0xFF3A2208), offset: Offset(1.5, 1.5))]),
                        )
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            s.category.title,
                            maxLines: 1,
                            style: const TextStyle(fontSize: 20, letterSpacing: 1, color: Board.goldLight, shadows: [Shadow(color: Color(0xFF3A2208), offset: Offset(2, 2))]),
                          ),
                        ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            if (s.mystery)
              Text(
                L('GİZEMLİ MOD'),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.4, color: Board.mute),
              ),
            if (Currency.instance.matchOwner case final o?)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  'Para: $o · ${Currency.instance.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Board.gold),
                ),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _topRow(Color accent) => Stack(
    children: [
      Positioned.fill(child: RepaintBoundary(child: _lotCard(accent))),
      if (_hintVisible) Positioned(top: 4, right: 18, child: _hintButton()),
    ],
  );

  bool get _hintVisible => _canBuyHint && _countdown == null && _zoomNav == null;

  Widget _hintButton() => FilledButton.icon(
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 40),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      backgroundColor: Board.gold,
      foregroundColor: const Color(0xFF2A1C00),
    ),
    onPressed: _buyHint,
    icon: const Icon(Icons.lightbulb_rounded, size: 18),
    label: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(L('2. İPUCU'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900)),
        if (!Wallet.instance.pro) ...const [
          SizedBox(width: 8),
          Sprite('gem', size: 16, cells: 16, shadow: false),
          SizedBox(width: 3),
          Text('${Wallet.hintGemPrice}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
        ],
      ],
    ),
  );

  Widget _lotCard(Color accent) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: Opacity(
      opacity: _introActive || _countdown != null || _zoomNav != null ? 0 : 1,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: s.mystery ? (_shownHint != null ? _showHint : null) : (_shownItem != null ? _zoomProduct : null),
        // İki kişide normal moddaki büyük fotoğraf kartı (ad ve kim olduğu altta).
        child: s.seats.length <= 2
            ? LayoutBuilder(
                builder: (context, c) => DraftLot(
                  key: _cardKey,
                  item: _shownItem,
                  category: s.category,
                  mystery: s.mystery,
                  hint: _shownHint,
                  width: c.maxWidth,
                  artHeight: max(60.0, c.maxHeight - 54),
                  showName: true,
                  showWho: true,
                  framed: true,
                  artKey: _artKey,
                ),
              )
            : ProductStage(
          key: _cardKey,
          item: _shownItem,
          category: s.category,
          mystery: s.mystery,
          hint: _shownHint,
          artKey: _artKey,
          lot: (_shownLot + 1).clamp(1, max(1, s.totalLots)),
          total: s.totalLots,
        ),
      ),
    ),
  );

  /// NORMAL / GİZEMLİ (uyum yok): tablo ya da liste görünümü. KADRO'da masa.
  /// Maçın kuralına bağlıdır; sağ üstteki düğme yalnız tablo ↔ liste değiştirir.
  bool get _list => s.listMode;

  /// Tablo modu: liste modunun lacivert kutulu tabela görünümü.
  bool get _table => _list && GameSetup.instance.tableStyle;
  void _toggleView() {
    setState(() => GameSetup.instance.tableStyle = !GameSetup.instance.tableStyle);
    Sfx.instance.turn();
    // Masadaki paralar yeni teklif çemberine kaysın.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) fx.movePile(_poolSlot);
    });
  }

  /// Kullanıcının duraklatması (yalnız yerel maç): süre işlemez, botlar bekler.
  bool _userPaused = false;

  void _setUserPaused(bool v) {
    if (_userPaused == v) return;
    setState(() => _userPaused = v);
    if (v) {
      table.paused = true;
      s.holdFor(const Duration(hours: 1));
    } else {
      if (!_busyAnim && _countdown == null && !_coaching) table.paused = false;
      s.holdFor(const Duration(milliseconds: 400));
    }
  }

  Widget _pauseOverlay() => Material(
    color: const Color(0xD9000000),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const PixelIcon(Icons.pause_circle_filled_rounded, color: Board.goldLight, size: 64),
          const SizedBox(height: 14),
          Text(L('DURAKLATILDI'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 2, color: Board.goldLight)),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: () => _setUserPaused(false),
            icon: const PixelIcon(Icons.play_arrow_rounded, size: 22),
            label: Text(L('Devam et')),
          ),
          const SizedBox(height: 10),
          TextButton(onPressed: _tryExit, child: Text(L('Maçtan çık'), style: const TextStyle(color: Board.mute))),
        ],
      ),
    ),
  );

  Widget _listBoard() => LayoutBuilder(
    builder: (context, c) {
      final n = s.seats.length;
      final w = c.maxWidth, h = c.maxHeight;
      final two = n == 2;
      // İki kişide ürün en üstte tam genişlikte büyük; altında iki sütun
      // ve aralarında teklif çemberi.
      final lotW = two ? w : (w * 0.56).clamp(150.0, 240.0);
      // İki kişide resmin altında ad ve kim olduğu yazar (≈54 px).
      final artH = two ? min(w * 0.6, h * 0.44) : null;
      final lotH = two ? artH! + 54 : lotW * 0.62 + 40;
      final pool = two ? (w * 0.26).clamp(88.0, 118.0) : (min(w, h) * 0.26).clamp(96.0, 128.0);
      // İki kişide ürün tam ortada, teklif çemberi boş kalan sol alt köşede;
      // kalabalıkta ürün ve çember ortada üst üste.
      // Kalabalıkta ürün ve çember ortadaki bantta yan yana: ürün solda büyük,
      // çember sağda.
      final top = two ? 0.0 : (h - lotH) / 2;
      final lotLeft = two ? 0.0 : 6.0;
      final below = lotH + 14;
      // Kısa ekranda çember yukarı alınır ki altındaki tutar alttaki satıra binmesin.
      final center = two ? Offset(w / 2, max(below + pool / 2 + 6, min(below + pool / 2 + 40, h - pool / 2 - 50))) : Offset(lotLeft + lotW + (w - lotLeft - lotW) / 2, h / 2 - 12);
      // Oyuncu sütunları: iki kişide sol üst ve sağ alt (videodaki gibi çapraz);
      // daha kalabalıkta dört köşe.
      final colW = two ? (w - pool) / 2 - 8 : w * 0.31;
      // İki kişide sütunlar ürünün altındaki boşluğu doldurur: yazılar
      // kalan yüksekliğe göre büyür (sütunun 1 ölçekli yüksekliği ~240).
      final scale = two ? ((h - below - 12) / 240).clamp(0.5, 1.45) : 0.78;
      final corners = two
          ? [Rect.fromLTWH(0, below, colW, h - below), Rect.fromLTWH(w - colW, below, colW, h - below)]
          : [
        Rect.fromLTWH(0, 0, colW, h * 0.5),
        Rect.fromLTWH(w - colW, h * 0.5, colW, h * 0.5),
        Rect.fromLTWH(w - colW, 0, colW, h * 0.5),
        Rect.fromLTWH(0, h * 0.5, colW, h * 0.5),
      ];
      final order = two ? [0, 1] : [0, 2, 1, 3];
      final rects = [for (var i = 0; i < n; i++) corners[order[i]]];
      if (n == 3) rects[2] = Rect.fromLTWH((w - colW) / 2, h * 0.5, colW, h * 0.5);
      final sectors = [
        for (var i = 0; i < n; i++)
          (angle: atan2(rects[i].center.dy - center.dy, rects[i].center.dx - center.dx), color: _color(i)),
      ];
      return Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < n; i++)
            Positioned.fromRect(
              rect: rects[i],
              child: KeyedSubtree(
                key: _regionKey(i),
                child: Align(
                  alignment: two
                      ? (rects[i].left == 0 ? Alignment.topLeft : Alignment.topRight)
                      : n == 3 && i == 2
                      ? Alignment.bottomCenter
                      : rects[i].top == 0
                      ? (rects[i].left == 0 ? Alignment.topLeft : Alignment.topRight)
                      : (rects[i].left == 0 ? Alignment.bottomLeft : Alignment.bottomRight),
                  child: Builder(
                    builder: (_) {
                      final picks = s.picks(i);
                      final prices = s.pickPrices(i);
                      // Listede satırlar alış sırasıyla yukarıdan aşağı dolar.
                      bool hidden(int k) => k >= picks.length || (_hiddenSeat == i && _hiddenIndex == k);
                      String? nameAt(int k) => hidden(k) ? null : picks[k].name;
                      int? priceAt(int k) => hidden(k) || k >= prices.length ? null : prices[k];
                      if (_table) {
                        return TableColumn(
                          name: s.seats[i].name,
                          color: _color(i),
                          budget: s.budget(i),
                          offer: table.offer(i),
                          slots: [for (var k = 0; k < 5; k++) nameAt(k)],
                          prices: [for (var k = 0; k < 5; k++) priceAt(k)],
                          active: s.turn == i && !_busyAnim,
                          passed: s.passedSeats.contains(i) && !_busyAnim,
                          slotKey: (k) => _slotKey(i, k),
                          width: rects[i].width,
                          // Kalabalıkta ortadaki ürün/çember bandına taşmasın.
                          height: two ? rects[i].height - 16 : min(rects[i].height, (h - lotH) / 2) - 8,
                          alignRight: rects[i].left > w / 2,
                          onTap: () => _showCollection(i),
                        );
                      }
                      return DraftColumn(
                        name: s.seats[i].name,
                        color: _color(i),
                        budget: s.budget(i),
                        offer: table.offer(i),
                        slots: [for (var k = 0; k < 5; k++) nameAt(k)],
                        prices: [for (var k = 0; k < 5; k++) priceAt(k)],
                        active: s.turn == i && !_busyAnim,
                        passed: s.passedSeats.contains(i) && !_busyAnim,
                        slotKey: (k) => _slotKey(i, k),
                        alignRight: rects[i].left > w / 2,
                        scale: scale,
                        onTap: () => _showCollection(i),
                      );
                    },
                  ),
                ),
              ),
            ),
          Positioned(
            left: two ? 0 : lotLeft,
            top: top,
            child: Opacity(
              opacity: _introActive || _countdown != null || _zoomNav != null ? 0 : 1,
              child: DraftLot(
                key: _cardKey,
                item: _shownItem,
                category: s.category,
                mystery: s.mystery,
                hint: _shownHint,
                width: lotW,
                artHeight: artH,
                showName: true,
                showWho: two,
                framed: two,
                artKey: _artKey,
                onTap: s.mystery ? (_shownHint != null ? _showHint : null) : (_shownItem != null ? _zoomProduct : null),
              ),
            ),
          ),
          // İki kişide kartın köşesinde; kalabalıkta kart küçük, ipucunu
          // örtmesin diye kartın üstündeki boşlukta.
          if (_hintVisible)
            two
                ? Positioned(top: 4, right: 4, child: _hintButton())
                : Positioned(top: top - 52, left: 0, right: 0, child: Center(child: _hintButton())),
          Positioned(
            left: center.dx - pool / 2 - 8,
            top: center.dy - pool / 2 - 8,
            child: AnimatedBuilder(
              animation: Listenable.merge([_winC, _shakeC]),
              builder: (_, _) {
                final hb = _winSeat ?? (!_introActive && table.poolLeader >= 0 ? table.poolLeader : null);
                final amount = _winSeat != null ? (s.lastSold?.price ?? 0) : (_introActive ? 0 : table.poolHigh);
                final sh = _shakeC.isAnimating ? sin(_shakeC.value * pi * 6) * 7 * (1 - _shakeC.value) : 0.0;
                return Transform.translate(
                  offset: Offset(sh, 0),
                  child: PoolTimer(
                    table: table,
                    size: pool,
                    color: _winSeat == null && s.turn != null && !_introActive
                        ? _accent(s.turn!)
                        : (hb == null ? Board.gold : _accent(hb)),
                    onTick: (urgent) => Sfx.instance.tick(urgent: urgent),
                    child: AuctionPool(
                      size: pool,
                      amount: amount,
                      leader: hb == null || amount == 0 ? null : s.seats[hb].name,
                      leaderColor: hb == null || amount == 0 ? null : _color(hb),
                      turnColor: _winSeat == null && s.turn != null && !_introActive ? _color(s.turn!) : null,
                      celebrate: _winSeat != null ? sin(_winC.value * pi) : 0,
                      coinKey: _poolCoinKey,
                      sectors: sectors,
                    ),
                  ),
                );
              },
            ),
          ),
          if (two)
            Positioned(
              left: center.dx - pool / 2 - 4,
              width: pool + 8,
              top: center.dy + pool / 2 + 14,
              child: Builder(
                builder: (_) {
                  final amount = _winSeat != null ? (s.lastSold?.price ?? 0) : (_introActive ? 0 : table.poolHigh);
                  // Sıfır teklif yoktur: henüz teklif yokken en düşük açılış yazar.
                  return Center(
                    child: amount > 0
                        ? OutlinedText(coins(amount), size: 26, color: const Color(0xFFF4D35E))
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            child: OutlinedText(Lf('EN AZ {0}', {'0': coins(1)}), size: 18, color: const Color(0xFFF4D35E), stroke: 3),
                          ),
                  );
                },
              ),
            ),
        ],
      );
    },
  );

  Widget _board() => LayoutBuilder(
    builder: (context, c) {
      final n = s.seats.length;
      final area = Size(c.maxWidth, c.maxHeight);
      // Mini alanlar ortada kalsın diye havuz küçük tutulur. İki kişide rozet
      // iki kartın arasındaki boşlukta durur: boşluk, rozet (halkası dahil)
      // kartın tabak kutusuna değmeyecek kadar açılır.
      final pool = n == 2 ? (area.width * 0.24).clamp(76.0, 104.0) : (min(area.width, area.height) * 0.26).clamp(86.0, 116.0);
      final rects = regionRects(area, n, gap: n == 2 ? pool * 0.62 + 16 : 10);
      final r = pool / 2;
      final center = n == 2 ? Offset(area.width / 2, area.height / 2) : Offset(area.width / 2, rects[0].bottom + 5);
      // 3 kişide alttaki kutu, dairenin tamamen altından başlar.
      if (n == 3) rects[2] = Rect.fromLTRB(rects[2].left, center.dy + r + 1, rects[2].right, rects[2].bottom);
      final sectors = [
        for (var i = 0; i < n; i++)
          (angle: atan2(rects[i].center.dy - center.dy, rects[i].center.dx - center.dx), color: _color(i)),
      ];
      final left = s.leftSeats;
      final bubbles = _bubbles();
      return Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < n; i++)
            Positioned.fromRect(
              rect: rects[i],
              child: KeyedSubtree(
                key: _regionKey(i),
                // Nabız ve kazanma parlaması yalnız kart çerçevesini canlandırır;
                // kartın kendisi (diziliş, uyum hesabı, tahta) yalnız oyun değişince kurulur.
                child: RepaintBoundary(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 260),
                    // Sırası olmayan oyuncular soluk; kimde sıra olduğu tek bakışta belli.
                    opacity: s.turn == null || s.turn == i || _busyAnim || _winSeat == i ? 1 : 0.5,
                    child: PlayerRegion(
                      character: _chars[i],
                      name: s.seats[i].name,
                      color: _color(i),
                      budget: s.budget(i),
                      offer: table.offer(i),
                      items: s.picks(i),
                      prices: s.pickPrices(i),
                      category: s.category,
                      slots: 5,
                      active: s.turn == i && !_busyAnim,
                      passed: s.passedSeats.contains(i) && !_busyAnim,
                      flash: _winSeat == i ? _flashA : kAlwaysDismissedAnimation,
                      slotKey: (k) => _slotKey(i, k),
                      contentAlign: regionAlign(n, i),
                      reserve: _reserve(n, i, r, rects[i].size),
                      poolRadius: n == 2 || n == 4 || (n == 3 && i < 2) ? r : 0,
                      pitchPoolRadius: r,
                      poolKey: _poolCoinKey,
                      slotOrder: s.lineup(i),
                      pitch: _pitchInfo(i),
                      pack: isPositional(s.category)
                          ? null
                          : PackInfo(
                              stats: packStats(s.category, s.picks(i)),
                              eco: chemistry(s.category, s.picks(i), s.lineup(i), s.formation(i)),
                              label: synergyName(s.category),
                            ),
                      hiddenPick: _hiddenSeat == i ? _hiddenIndex : null,
                      onTap: () => _showCollection(i),
                      left: left.contains(i),
                      pulse: s.turn == i && !_busyAnim ? _pulseA : kAlwaysDismissedAnimation,
                    ),
                  ),
                ),
              ),
            ),
          for (final b in bubbles)
            if (b.seat < n)
              Positioned(
                left: rects[b.seat].center.dx - 22,
                top: rects[b.seat].top - 6,
                child: IgnorePointer(
                  child: _ReactionBubble(key: ValueKey('r${b.id}'), emoji: b.emoji),
                ),
              ),
          Positioned(
            left: center.dx - r - 8,
            top: center.dy - r - 8,
            child: AnimatedBuilder(
              animation: Listenable.merge([_winC, _shakeC]),
              builder: (_, _) {
                // Tanıtım sırasında havuz sıfırdır; kazanma sırasında satış fiyatı görünür.
                final hb = _winSeat ?? (!_introActive && table.poolLeader >= 0 ? table.poolLeader : null);
                final amount = _winSeat != null ? (s.lastSold?.price ?? 0) : (_introActive ? 0 : table.poolHigh);
                final sh = _shakeC.isAnimating ? sin(_shakeC.value * pi * 6) * 7 * (1 - _shakeC.value) : 0.0;
                return Transform.translate(
                  offset: Offset(sh, 0),
                  child: PoolTimer(
                    table: table,
                    size: pool,
                    // Halka sırası gelen oyuncunun renginde yanar (teklif sahibi değil).
                    color: _winSeat == null && s.turn != null && !_introActive
                        ? _accent(s.turn!)
                        : (hb == null ? Board.gold : _accent(hb)),
                    onTick: (urgent) => Sfx.instance.tick(urgent: urgent),
                    child: AuctionPool(
                      size: pool,
                      amount: amount,
                      leader: hb == null || amount == 0 ? null : s.seats[hb].name,
                      leaderColor: hb == null || amount == 0 ? null : _color(hb),
                      turnColor: _winSeat == null && s.turn != null && !_introActive ? _color(s.turn!) : null,
                      celebrate: _winSeat != null ? sin(_winC.value * pi) : 0,
                      coinKey: _poolCoinKey,
                      sectors: sectors,
                    ),
                  ),
                );
              },
            ),
          ),
          if (_winSeat != null)
            Positioned(
              left: center.dx - 120,
              top: center.dy - 40,
              width: 240,
              height: 80,
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _winC,
                  builder: (_, _) => Center(
                    child: SoldStamp(t: _winC.value, color: _accent(_winSeat!)),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );

  PitchInfo _pitchInfo(int seat) {
    final c = s.category;
    final picks = s.picks(seat);
    final lineup = s.lineup(seat);
    final f = s.formation(seat);
    final items = slotItems(picks, lineup);
    final mine = s.seats[seat].isMe || widget.isLocal;
    final lay = fieldLayout(c, f);
    final football = isPositional(c);
    return PitchInfo(
      arena: football ? 'pitch' : surfaceFor(c.arena, c.id),
      fits: [for (var k = 0; k < kSlots; k++) items[k] == null ? null : slotFit(c, items[k]!, k, f)],
      links: linkStrengths(c, picks, lineup, f),
      power: teamPower(c, picks),
      chem: chemistry(c, picks, lineup, f),
      showChem: hasChemistry(c),
      // Uyum aranmayan kategorilerde mevki yok: yuvalar düz kutu ızgarası.
      positions: hasChemistry(c) ? lay.positions : kGridSlots,
      short: hasChemistry(c) ? lay.short : const ['1', '2', '3', '4', '5'],
      pairs: hasChemistry(c) ? lay.pairs : const [],
      formation: football ? f.id : '',
      onFormation: football && s.canSetFormation(seat) && mine ? () => _pickFormation(seat) : null,
      onSwap: s.canArrange(seat) && (s.seats[seat].isMe || widget.isLocal)
          ? (a, b) => s.setLineup(seat, swapSlots(s.lineup(seat), a, b))
          : null,
    );
  }

  /// Diziliş seçimi: üç halısaha dizilişi, mini önizleme ve anlık kimya.
  void _pickFormation(int seat) {
    showPixelSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Board.panel,
      showDragHandle: true,
      builder: (ctx) => ListenableBuilder(
        listenable: s,
        builder: (_, _) {
          final cur = s.formation(seat);
          final picks = s.picks(seat);
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  L('DİZİLİŞ'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 3, color: Board.gold),
                ),
                const SizedBox(height: 4),
                Text(
                  L('Oyuncular yeni mevkilere en uygun şekilde yerleşir.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: Board.mute),
                ),
                const SizedBox(height: 14),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.72,
                  children: [
                    for (final f in Formation.all)
                      GestureDetector(
                        onTap: () => s.setFormation(seat, f),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
                          decoration: BoxDecoration(
                            color: f.id == cur.id ? const Color(0x2EE6B53A) : const Color(0x12FFFFFF),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: f.id == cur.id ? Board.gold : const Color(0x22FFFFFF),
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            children: [
                              Expanded(
                                child: CustomPaint(painter: _FormationPreview(f), size: Size.infinite),
                              ),
                              const SizedBox(height: 6),
                              Text(f.id, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                              Text(
                                f.name,
                                style: const TextStyle(fontSize: 11, color: Board.mute, fontWeight: FontWeight.w700),
                              ),
                              if (picks.isNotEmpty)
                                Text(
                                  Lf('Kimya {0}', {'0': chemistry(s.category, picks, resolveLineup(s.category, picks, null, f), f).toStringAsFixed(1)}),
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: Board.goldLight,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Havuzun örttüğü iç köşe payı.
  EdgeInsets _reserve(int n, int i, double r, Size region) {
    if (n == 2) {
      final d = min((r - 2) * 0.75, region.width * 0.3);
      return i == 0 ? EdgeInsets.only(right: d) : EdgeInsets.only(left: d);
    }
    // Mini alanda yuvalar daireden yana kaçar; dikey pay gerekmez.
    return EdgeInsets.zero;
  }

  Widget _status(int? acting) {
    final t = s.turn;
    String text = '';
    Color color = Board.mute;
    if (_introActive) {
      text = L('SIRADAKİ ÜRÜN');
      color = Board.goldLight;
    } else if (_winSeat != null) {
      text = Lf('{0} KAZANDI', {'0': s.seats[_winSeat!].name.toUpperCase()});
      color = _accent(_winSeat!);
    } else if (t != null) {
      final cname = EmuColors.playerColorNames[s.seats[t].color % EmuColors.playerColorNames.length];
      color = _accent(t);
      if (table.notice == BidNotice.budgetCap && acting != null) {
        text = Lf('BÜTÇE SINIRI · EN FAZLA {0}', {'0': coins(s.maxBid(acting))});
        color = const Color(0xFFFF8A8A);
      } else if (s.seats[t].isBot && s is! OnlineSession) {
        text = Lf('SIRA {0} OYUNCUDA · DÜŞÜNÜYOR', {'0': cname});
      } else if (s.seats[t].isMe) {
        // Botlara karşı ya da online oynarken sıra bu cihazdaki oyuncudaysa doğrudan seslen.
        text = table.mustOpen ? Lf('SIRA SENDE · AÇAN EN AZ {0} VERİR', {'0': coins(1)}) : L('SIRA SENDE');
      } else {
        text = Lf('SIRA {0} OYUNCUDA', {'0': cname});
      }
    }
    var kasa = 0;
    for (var i = 0; i < s.seats.length; i++) {
      for (final p in s.pickPrices(i)) {
        kasa += p;
      }
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: SizedBox(
        height: 32,
        child: Row(
          children: [
            TreasuryBox(total: kasa, boxKey: _kasaKey),
            const SizedBox(width: 10),
            Expanded(
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 220),
                style: TextStyle(
                  fontFamily: AppFonts.family,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: color,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(text, maxLines: 1),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// İlk maç öğreticisi: hangi aşamadaysa o ipucu (bir kez kapatılınca gizlenir).
  final Set<int> _guideSeen = {};

  (int, String, GlobalKey?)? _guideTip() {
    if (!widget.isLocal || !Onboarding.guiding || _introActive || _countdown != null || _busyAnim) return null;
    if (s.finished) {
      Onboarding.guiding = false;
      ModeTour.done('normal');
      return null;
    }
    final me = s.seats.indexWhere((x) => x.isMe);
    if (me < 0) return null;
    final sold = [for (var i = 0; i < s.seats.length; i++) s.picks(i).length].fold(0, (a, b) => a + b);
    final mine = s.picks(me).length;
    final tips = <(int, String, GlobalKey?)>[];
    if (sold == 0) {
      tips.add((0, L('Açık artırmadaki seçenek bu. Herkes onu almak için teklif verir.'), _artKey));
      tips.add((1, L('Ortadaki çember en yüksek teklifi gösterir. Teklif verildikçe para buraya yığılır.'), _poolCoinKey));
      if (s.turn == me) {
        tips.add((2, L('Sıra sende! Artıya dokun: her dokunuş teklifini 1 EMU artırır. Kimse artırmazsa seçenek senin olur.'), _plusKey));
      }
    } else if (sold < 4) {
      tips.add((3, L('Kazandığın seçenekler buraya, senin alanına düşer. Yalnızca kazanan öder; kaybedenin parası geri döner.'), _regionKey(me)));
    } else if (mine < 5) {
      tips.add((4, L('Kasa: ödenen paralar burada birikir. Her oyuncu 5 seçenek toplar; boş kalan her yerin için en az 1 EMU sakla.'), _kasaKey));
    }
    for (final t in tips) {
      if (!_guideSeen.contains(t.$1)) return t;
    }
    return null;
  }

  /// Tanıtım ya da ipucu açıkken oyun durur: süre işlemez, botlar beklemez.
  bool _coaching = false;

  void _setCoaching(bool v) {
    if (!mounted || _coaching == v) return;
    _coaching = v;
    if (v) {
      table.paused = true;
      s.holdFor(const Duration(hours: 1));
    } else {
      if (!_busyAnim && _countdown == null && !_userPaused) table.paused = false;
      // Tanıtım bitince geri sayım başladıysa onun beklemesi geçerli kalsın.
      if (_countdown == null && !_userPaused) s.holdFor(const Duration(milliseconds: 400));
    }
  }

  (int, String, GlobalKey?)? _guideTipVisible((int, String, GlobalKey?)? tip) {
    final v = tip != null;
    if (Onboarding.guiding && v != _coaching) WidgetsBinding.instance.addPostFrameCallback((_) => _setCoaching(v));
    return tip;
  }

  /// Bir moda ilk girişte o modun tanıtımı (bir kez gösterilir).
  Widget _modeTour() {
    if (CreatorMode.instance.on || !widget.isLocal) return const SizedBox.shrink();
    final ready = _preTour || (!_introActive && _countdown == null && !_busyAnim && !s.finished && !s.needsHandoff);
    void done() {
      if (!_preTour) return;
      setState(() => _preTour = false);
      _startCountdown();
    }
    final me = s.seats.indexWhere((x) => x.isMe);
    final mine = me >= 0 ? _regionKey(me) : null;
    final myst = s.mystery;
    if (_list) {
      return CoachTour(
        id: myst ? 'listMystery' : 'list',
        onVisible: _setCoaching,
        onDone: done,
        title: myst ? L('GİZEMLİ LİSTE') : L('LİSTE MODU'),
        ready: ready,
        steps: [
          CoachStep(mine, L('Liste modunda her oyuncunun bir listesi var. Adının altında bütçen ve verdiğin teklif yazar; aldıkların çizgilere tek tek yazılır.')),
          CoachStep(
            _artKey,
            myst
                ? L('Satılık seçenek ortada, ama gizli: yalnızca ipucu görünür. Ne olduğu satıştan sonra listeye yazılınca ortaya çıkar.')
                : L('Satılık seçenek ortada. Dokunursan büyütüp yakından bakabilirsin.'),
          ),
          CoachStep(_poolCoinKey, L('Çember en yüksek teklifi gösterir. Süre dolunca en yüksek teklifi veren seçeneği alır.')),
          CoachStep(_plusKey, L('Sıra sendeyken artıya dokun: her dokunuş 1 EMU. Listen dolmadan paranı bitirme!')),
        ],
      );
    }
    if (myst) {
      return CoachTour(
        id: 'mystery',
        onVisible: _setCoaching,
        onDone: done,
        title: L('GİZEMLİ MOD'),
        ready: ready,
        steps: [
          CoachStep(_artKey, L('Gizemli modda seçenek gizli: yalnızca bir ipucu görürsün. İpucunu okuyup ne olabileceğini tahmin et.')),
          CoachStep(_poolCoinKey, L('Teklifler yine burada toplanır. Herkes aynı ipucunu görüyor; kim daha iyi tahmin ederse o kazanır.')),
          CoachStep(_plusKey, L('İpucu hoşuna gittiyse artıya dokun. Ama dikkat: ucuz sandığın şey bomba da çıkabilir, iyi bir şey de!')),
          if (mine != null) CoachStep(mine, L('Satış bitince seçeneğin ne olduğu açılır ve kazananın alanına düşer.')),
        ],
      );
    }
    return CoachTour(
      id: 'normal',
      onVisible: _setCoaching,
      onDone: done,
      title: L('NORMAL MOD'),
      ready: ready,
      steps: [
        CoachStep(_artKey, L('Açık artırmadaki seçenek bu. Herkes onu almak için teklif verir.')),
        CoachStep(_poolCoinKey, L('Ortadaki çember en yüksek teklifi gösterir. Teklif verildikçe para buraya yığılır.')),
        CoachStep(_plusKey, L('Sıra sendeyken artıya dokun: her dokunuş teklifini 1 EMU artırır. Kimse artırmazsa seçenek senin olur.')),
        if (mine != null) CoachStep(mine, L('Kazandığın seçenekler buraya düşer. Yalnızca kazanan öder; kaybedenin parası geri döner.')),
      ],
    );
  }

  Widget _passButton() {
    return GestureDetector(
      onTap: _onPass,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5A5F6E), Color(0xFF353845)]),
          border: Border.all(color: const Color(0xFFB8BCC8), width: 1.4),
          boxShadow: const [BoxShadow(color: Color(0x88000000), offset: Offset(0, 4), blurRadius: 6)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(L('PAS GEÇ'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1, color: Colors.white)),
            Text(L('bu üründen çekil'), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFFC8CCD6))),
          ],
        ),
      ),
    );
  }

  Widget _confirmButton(Color accent) {
    final ready = table.canConfirm;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: ready ? 1 : 0.35,
      child: GestureDetector(
        onTap: ready
            ? () {
                table.confirm();
                Sfx.instance.turn();
              }
            : null,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 9, 14, 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD86B), Color(0xFFE0A020)]),
            border: Border.all(color: const Color(0xFFFFF4C8), width: 1.4),
            boxShadow: const [BoxShadow(color: Color(0x88000000), offset: Offset(0, 4), blurRadius: 6)],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Sprite('check', size: 22, cells: 16, shadow: false),
              const SizedBox(width: 6),
              FittedBox(
                child: Text(L('ONAYLA'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1, color: Color(0xFF2A1E08))),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _controls(int? acting, Color accent, double plus) {
    final turn = s.turn;
    final money = turn == null ? null : table.available(turn);
    final mine = turn != null && s.seats[turn].isMe;
    final on = acting != null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          // PAS GEÇ: para atılmadan basılırsa süreyi beklemeden çekilir.
          // ONAYLA: para atıldıktan sonra süreyi beklemeden teklifi gönderir.
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: on
                  ? FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      // Para atılmadıysa ve seçeneği açan değilse: beklemeden PAS GEÇ.
                      child: !table.canConfirm && !table.mustOpen ? _passButton() : _confirmButton(accent),
                    )
                  : const SizedBox(),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              KeyedSubtree(
                key: _plusKey,
                child: PlusButton(color: accent, enabled: on && !table.atCap, onPress: _onPlus, size: plus),
              ),
              Transform.translate(
                offset: const Offset(0, -8),
                child: Text(
                  '+${coins(1)}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: on ? Colors.white : const Color(0x55FFFFFF),
                  ),
                ),
              ),
            ],
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  FittedBox(
                    child: Text(
                      turn == null ? L('KALAN PARA') : (mine ? L('KALAN PARAN') : L('KALAN PARASI')),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: Board.mute,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    child: AnimatedValue(
                      money == null ? '—' : coins(money),
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: turn == null ? Board.ink : Color.lerp(accent, Colors.white, 0.35),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Ürün tanıtımı: ortada büyük, sonra üstteki kartın yerine küçülür.
  Widget _introView() => LayoutBuilder(
    builder: (context, c) {
      return AnimatedBuilder(
        animation: _introC,
        builder: (_, _) {
          final v = _introC.value;
          final appear = Curves.easeOutBack.transform((v / 0.18).clamp(0.0, 1.0));
          final move = Curves.easeInOutCubic.transform(((v - 0.64) / 0.36).clamp(0.0, 1.0));
          final big = min(c.maxWidth * 0.72, c.maxHeight * 0.42);
          final bigRect = Rect.fromCenter(center: Offset(c.maxWidth / 2, c.maxHeight * 0.44), width: big, height: big);
          final target = _rect(_artKey) ?? Rect.fromCenter(center: Offset(c.maxWidth / 2, 140), width: 90, height: 90);
          final r = Rect.lerp(bigRect, target, move)!;
          final name = s.mystery ? L('GİZEMLİ ÜRÜN') : (_introItem?.name ?? '');
          return Stack(
            children: [
              // Arka plan kararması: tanıtım boyunca odak üründe.
              Positioned.fill(
                child: IgnorePointer(
                  child: ColoredBox(color: Colors.black.withValues(alpha: 0.6 * (1 - move) * appear.clamp(0, 1))),
                ),
              ),
              Positioned.fromRect(
                rect: r,
                child: Transform.scale(
                  scale: 0.75 + 0.25 * appear,
                  child: Opacity(
                    opacity: appear.clamp(0.0, 1.0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Board.gold.withValues(alpha: 0.35 * (1 - move)),
                            blurRadius: 40,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: LotArt(item: _introItem, category: s.category, mystery: s.mystery, radius: 999),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 24,
                right: 24,
                top: bigRect.bottom + 18,
                child: Opacity(
                  opacity: (appear * (1 - move * 2.5)).clamp(0.0, 1.0),
                  child: Column(
                    children: [
                      Text(
                        name.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                          color: Colors.white,
                        ),
                      ),
                      if (!s.mystery) Padding(padding: const EdgeInsets.only(top: 8), child: FittedBox(fit: BoxFit.scaleDown, child: RatingLine(_introItem))),
                      if (s.mystery && _introHint != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _introHint!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 15, height: 1.3, color: Board.goldLight),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      );
    },
  );

  /// Kazanılan ürün üstteki karttan kazananın ilk boş yuvasına uçar.
  Widget _flightView() {
    final f = _flight!;
    return AnimatedBuilder(
      animation: _winC,
      builder: (_, _) {
        final to = _rect(_slotKey(f.seat, f.slot));
        if (to == null) return const SizedBox.shrink();
        final t = Curves.easeInOutCubic.transform(((_winC.value - 0.22) / 0.62).clamp(0.0, 1.0));
        final r = Rect.lerp(f.from, to, t)!;
        final lift = sin(t * pi) * 40;
        return Stack(
          children: [
            Positioned.fromRect(
              rect: r.translate(0, -lift),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999 * (1 - t) + 9),
                  boxShadow: [BoxShadow(color: _accent(f.seat).withValues(alpha: 0.6), blurRadius: 20)],
                ),
                child: LotArt(
                  item: f.item,
                  category: s.category,
                  mystery: false,
                  radius: 999 * (1 - t) + 9,
                  compact: true,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _toastView() => Positioned(
    left: 0,
    right: 0,
    top: MediaQuery.paddingOf(context).top + 60,
    child: IgnorePointer(
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
          decoration: BoxDecoration(
            color: const Color(0xEE101310),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: Board.line),
          ),
          child: Text(
            _toast!,
            style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 2, fontSize: 13.5, color: Board.mute),
          ),
        ),
      ),
    ),
  );
}

/// Aynı telefonda sıra başka oyuncuya geçince cihaz el değiştirir; aynı kişi
/// yanlışlıkla peş peşe iki oyuncu adına işlem yapamaz.
/// Aynı telefonda sıra değişimi: oyun arkada görünür kalır, ekranın her
/// yerine tek dokunuş yeter. Sıradaki oyuncunun renginde hızlı bir perde.
class _Handoff extends StatelessWidget {
  const _Handoff({required this.session});
  final AuctionSession session;

  @override
  Widget build(BuildContext context) {
    final seat = session.seats[session.turn!];
    final color = Board.accentOf(seatColor(seat));
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: session.confirmHandoff,
        child: TweenAnimationBuilder<double>(
          key: ValueKey(session.turn),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          builder: (_, v, child) => Opacity(
            opacity: v,
            child: Transform.translate(offset: Offset(0, 24 * (1 - v)), child: child),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [const Color(0xB3000000), color.withValues(alpha: 0.22), const Color(0xCC000000)],
              ),
            ),
            child: SafeArea(
              child: Center(
                child: Container(
                  width: 280,
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                  decoration: BoxDecoration(
                    color: const Color(0xF2141814),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: color, width: 2),
                    boxShadow: [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 36)],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CharacterBadge(seat: seat, size: 64),
                      const SizedBox(height: 12),
                      Text(
                        L('SIRA'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 3,
                          color: Board.mute,
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        child: Text(
                          seat.name.toUpperCase(),
                          style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 1.2, color: color),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _BlinkText(L('Oynamak için ekrana dokun')),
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
}

class CharacterBadge extends StatelessWidget {
  const CharacterBadge({super.key, required this.seat, required this.size});
  final Seat seat;
  final double size;
  @override
  Widget build(BuildContext context) => EmuCoin(color: seatColor(seat), size: size);
}

class _BlinkText extends StatefulWidget {
  const _BlinkText(this.text);
  final String text;
  @override
  State<_BlinkText> createState() => _BlinkTextState();
}

class _BlinkTextState extends State<_BlinkText> with SingleTickerProviderStateMixin {
  late final _c = SlowLoop(vsync: this, duration: const Duration(milliseconds: 900), reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: 0.45, end: 1.0).animate(_c),
    child: Text(
      widget.text,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: 0.5),
    ),
  );
}

/// Oyunun kendi tarzında çıkış penceresi: kum saati simgesi, kısa metin,
/// iki büyük oyun düğmesi.
class _ExitSheet extends StatelessWidget {
  const _ExitSheet({required this.local});
  final bool local;

  Widget _btn(BuildContext ctx, String text, bool primary, bool value) => Expanded(
    child: GestureDetector(
      onTap: () => Navigator.pop(ctx, value),
      child: Container(
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: primary ? const Color(0xFFC0283D) : Board.panelHi,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: primary ? const Color(0xFFE5677A) : Board.line, width: 1.4),
          boxShadow: [BoxShadow(color: primary ? const Color(0xFF6B1424) : Colors.black, offset: const Offset(0, 4))],
        ),
        child: Text(
          text,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1.5, color: Board.ink),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Center(
    child: Material(
      type: MaterialType.transparency,
      child: Container(
        width: 300,
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        decoration: BoxDecoration(
          color: Board.panel,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: const Color(0x55D8B65C), width: 1.4),
          boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 30, offset: Offset(0, 12))],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Board.panelHi,
                border: Border.all(color: Board.gold.withValues(alpha: 0.5), width: 1.4),
              ),
              child: const Center(child: Sprite('flag', size: 34, cells: 20, shadow: false)),
            ),
            const SizedBox(height: 14),
            Text(
              L('ÇIKIYOR MUSUN?'),
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 2.4, color: Board.goldLight),
            ),
            const SizedBox(height: 8),
            Text(
              local
                  ? L('Maçın kayıtlı. "Devam et" ile kaldığın yerden dönersin.')
                  : L('Maç sen yokken sürer. Oda koduyla geri dönebilirsin.'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.35, color: Board.mute),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                _btn(context, 'KAL', false, false),
                const SizedBox(width: 10),
                _btn(context, L('ÇIK'), true, true),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Oyuncu panelinin üstünde yükselip kaybolan emoji tepkisi.
class _ReactionBubble extends StatelessWidget {
  const _ReactionBubble({super.key, required this.emoji, this.size = 44});
  final String emoji;
  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 2400),
    builder: (_, t, child) => Transform.translate(
      offset: Offset(0, -28 * t),
      child: Opacity(
        opacity: t < 0.75 ? 1 : (1 - (t - 0.75) / 0.25),
        child: Transform.scale(scale: t < 0.12 ? 0.4 + 5 * t : 1, child: child),
      ),
    ),
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: Color(0x55000000), blurRadius: 8, offset: Offset(0, 3))],
      ),
      child: Text(emoji, style: TextStyle(fontSize: size * 0.55)),
    ),
  );
}

/// Diziliş önizlemesi: küçük saha ve yuva noktaları.
class _FormationPreview extends CustomPainter {
  _FormationPreview(this.f);
  final Formation f;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(8)), Paint()..color = const Color(0xFF1E4A2C));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x40FFFFFF);
    canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), line);
    canvas.drawCircle(r.center, size.shortestSide * 0.16, line);
    const m = 12.0;
    Offset at(int i) =>
        Offset(m + (size.width - 2 * m) * f.positions[i].$1, m + (size.height - 2 * m) * f.positions[i].$2);
    for (final (a, b) in f.links) {
      canvas.drawLine(
        at(a),
        at(b),
        Paint()
          ..color = const Color(0x664ADE80)
          ..strokeWidth = 1.5,
      );
    }
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(at(i), 5.5, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_FormationPreview o) => o.f.id != f.id;
}


/// İlk maç öğreticisinin ipucu balonu.
