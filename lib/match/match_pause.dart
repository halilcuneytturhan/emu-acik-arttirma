import '../widgets/character_duel.dart' show CheerLayer;
import '../widgets/leave_sheet.dart';
import '../l10n/lang.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../widgets/game_tutorial.dart' show PixelPanelPainter, PixelButton;
import '../widgets/sprites.dart';
import '../online/match_link.dart';
import '../widgets/game_joystick.dart';
import '../widgets/joy_settings.dart';

/// Maç ekranlarını saran duraklatma katmanı.
///
/// Sağ üstteki düğmeyle maç durur: oyun döngüleri (Ticker) TickerMode ile
/// susturulur, duraklatan kişiye 60 saniye verilir; süre bitince maç kendiliğinden
/// devam eder. Çevrimiçi maçta duraklatma iki telefonu birlikte durdurur ve
/// yalnız duraklatan taraf erken devam ettirebilir.
class PausableMatch extends StatefulWidget {
  const PausableMatch({super.key, required this.child, this.link, this.ranked = true});

  /// Yarıda bırakmak puan düşürür mü (aynı telefonda iki kişilikte düşürmez).
  final bool ranked;
  final Widget child;
  final MatchLink? link;

  static const limit = 60;

  /// Ticker dışı zamanlayıcıyla akan oyunlar (Bil Bakalım) için: maç duraklı mı.
  static final paused = ValueNotifier<bool>(false);

  @override
  State<PausableMatch> createState() => _PausableMatchState();
}

/// Maç sonu ekranını sarar: ekranda durduğu sürece duraklat tuşu gizlenir
/// (biten maç durdurulmaz, tuş sonuç yazılarına binmez). Rövanşta geri gelir.
class HidePause extends StatefulWidget {
  const HidePause({super.key, required this.child});
  final Widget child;

  @override
  State<HidePause> createState() => _HidePauseState();
}

class _HidePauseState extends State<HidePause> {
  _PausableMatchState? _match;

  @override
  void initState() {
    super.initState();
    _match = context.findAncestorStateOfType<_PausableMatchState>();
    _match?._hide(1);
  }

  @override
  void dispose() {
    _match?._hide(-1);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _PausableMatchState extends State<PausableMatch> {
  /// Ekrandaki [HidePause] sayısı.
  int _hidden = 0;

  /// Çizim sırasında çağrılır; ekran kare bitince yenilenir.
  void _hide(int by) {
    _hidden += by;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  bool _paused = false, _byMe = false;
  int _left = PausableMatch.limit;
  Timer? _timer, _watch;

  /// Rakibin bağlantısı koptu: iki telefon da bekler, yerine bilgisayar oynamaz.
  bool _lost = false;
  void Function(bool)? _prevOnPause;

  @override
  void initState() {
    super.initState();
    final l = widget.link;
    if (l != null) {
      _prevOnPause = l.onPause;
      l.onPause = (p) {
        if (!mounted) return;
        p ? _start(byMe: false) : _stop(send: false);
      };
      _watch = Timer.periodic(const Duration(milliseconds: 250), (_) {
        final lost = l.peerLost && !l.peerGone && _hidden == 0;
        if (!lost && !_lost) return;
        setState(() => _lost = lost);
        _sync();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _watch?.cancel();
    PausableMatch.paused.value = false;
    if (widget.link != null) widget.link!.onPause = _prevOnPause;
    super.dispose();
  }

  void _sync() => PausableMatch.paused.value = _paused || _lost;

  void _start({required bool byMe}) {
    if (_paused) return;
    setState(() {
      _paused = true;
      _byMe = byMe;
      _left = PausableMatch.limit;
    });
    _sync();
    if (byMe) widget.link?.sendPause(true);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _left--);
      // Süre doldu: duraklatan taraf iki telefonu birden devam ettirir;
      // karşı taraf mesaj gelmezse de kendi süresi bitince devam eder.
      if (_left <= 0) _stop(send: _byMe);
    });
  }

  void _stop({required bool send}) {
    if (!_paused) return;
    _timer?.cancel();
    setState(() => _paused = false);
    _sync();
    if (send) widget.link?.sendPause(false);
  }

  /// Çıkış sorusu ekranda: botla oynanan maç bu sırada bekler.
  bool _asking = false;

  Future<void> _askLeave() async {
    if (_asking) return;
    final nav = Navigator.of(context), l = widget.link;
    // Rakip gelmediyse ya da gittiyse yarıda bırakılan bir şey yok.
    if (l != null && (!l.started || l.peerGone || l.peerLost)) return nav.pop();
    final hold = l == null && !PausableMatch.paused.value;
    setState(() => _asking = true);
    if (hold) PausableMatch.paused.value = true;
    final ok = await askLeave(context, ranked: widget.ranked, online: l != null);
    if (hold) PausableMatch.paused.value = false;
    if (!mounted) return;
    setState(() => _asking = false);
    // Soru ekrandayken maç bittiyse sonuç ekranı kalır.
    if (!ok) return;
    if (l != null) {
      // Çıkan hükmen kaybeder; rakip beklemeden sonucu görür.
      await l.settle(0, 3, 'disconnect').timeout(const Duration(seconds: 2), onTimeout: () => null);
      l.sendBye();
      if (!mounted) return;
    }
    nav.pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Sonuç ekranında serbest; maç sürerken önce sorulur.
    canPop: _hidden > 0,
    onPopInvokedWithResult: (did, _) {
      if (!did) _askLeave();
    },
    child: _layers(context),
  );

  Widget _layers(BuildContext context) => Stack(
    children: [
      TickerMode(enabled: !_paused && !_lost && !(_asking && widget.link == null), child: JoyZone(child: widget.child)),
      const CheerLayer(),
      if (!_paused && _hidden == 0)
        Positioned(
          // Yatayda ekranın yuvarlak köşesi ve çentik payı: tuş kesilmesin.
          top: MediaQuery.paddingOf(context).top + 10,
          right: MediaQuery.paddingOf(context).right + 12,
          child: GestureDetector(
            onTap: () => _start(byMe: true),
            child: SizedBox(
              width: 40,
              height: 40,
              child: CustomPaint(
                painter: PixelPanelPainter(2.5, const Color(0xCC1A1522), rampGold, thin: true),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Container(width: 5, height: 15, color: Colors.white),
                  const SizedBox(width: 5),
                  Container(width: 5, height: 15, color: Colors.white),
                ]),
              ),
            ),
          ),
        ),
      if (_lost && !_paused)
        Positioned.fill(
          child: Material(
            color: const Color(0xCC000000),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFFFFE15A))),
                    const SizedBox(height: 16),
                    Text(L('Bağlantı koptu'), textAlign: TextAlign.center, style: TextStyle(fontFamily: _px, fontSize: 24, color: Colors.white)),
                    const SizedBox(height: 6),
                    Text(
                      Lf('Maç durdu, rakibin bekleniyor… {0} sn', {'0': widget.link!.lostLeft}),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xCCFFFFFF)),
                    ),
                    const SizedBox(height: 18),
                    PixelButton(label: L('MAÇTAN ÇIK'), onTap: () => Navigator.of(context).maybePop(), ramp: rampRed, height: 46, fontSize: 15),
                  ],
                ),
              ),
            ),
          ),
        ),
      if (_paused)
        Positioned.fill(
          child: Material(
            color: const Color(0xCC000000),
            child: Center(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 30),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: _PixelPause(
                      left: _left,
                      byMe: _byMe,
                      onResume: () => _stop(send: true),
                      onSettings: () => showJoySettings(context),
                      onExit: () {
                        // Rakip ayrıldıysa ya da gelmiyorsa beklemeden maçtan çık.
                        _stop(send: true);
                        Navigator.of(context).maybePop();
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

final _px = 'Baloo2';

/// Emote paketi tarzında duraklatma paneli: büyük piksel sayaç geriye sayar,
/// altında boşalan piksel bloklar.
class _PixelPause extends StatelessWidget {
  const _PixelPause({required this.left, required this.byMe, required this.onResume, required this.onSettings, required this.onExit});
  final int left;
  final bool byMe;
  final VoidCallback onResume, onSettings, onExit;

  @override
  Widget build(BuildContext context) {
    const u = 3.0;
    final urgent = left <= 10;
    final ramp = urgent ? rampRed : rampGold;
    return CustomPaint(
      painter: PixelPanelPainter(u, const Color(0xFF1A1522), rampGold),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              byMe ? L('DURAKLATILDI') : L('RAKİP DURAKLATTI'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: _px,
                fontSize: 26,
                letterSpacing: 2,
                color: Colors.white,
                decoration: TextDecoration.none,
                shadows: [Shadow(color: rampGold[0], offset: const Offset(2, 2))],
              ),
            ),
            const SizedBox(height: 14),
            // Sayaç: her saniye hafifçe zıplar, son 10 saniye kırmızı
            Center(
              child: SizedBox(
                width: 130,
                height: 110,
                child: CustomPaint(
                  painter: PixelPanelPainter(u, const Color(0xFF0F0C14), ramp, thin: true),
                  child: Center(
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey(left),
                      tween: Tween(begin: 1.35, end: 1),
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      builder: (_, k, child) => Transform.scale(scale: k, child: child),
                      child: Text(
                        '$left',
                        style: TextStyle(
                          fontFamily: _px,
                          fontSize: 58,
                          height: 1,
                          color: ramp[4],
                          decoration: TextDecoration.none,
                          shadows: [Shadow(color: ramp[0], offset: const Offset(3, 3))],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Boşalan piksel bloklar (her blok 3 saniye)
            Row(
              children: [
                for (var i = 0; i < 20; i++)
                  Expanded(
                    child: Container(
                      height: 10,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      color: i < (left / PausableMatch.limit * 20).ceil() ? ramp[3] : const Color(0x22FFFFFF),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              byMe ? L('Süre bitince maç kendiliğinden devam eder') : Lf('En geç {0} saniye sonra maç devam eder', {'0': left}),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xBBFFFFFF), decoration: TextDecoration.none),
            ),
            const SizedBox(height: 16),
            if (byMe) ...[
              PixelButton(label: L('DEVAM ET'), onTap: onResume),
              const SizedBox(height: 10),
            ],
            PixelButton(label: L('KONTROL AYARLARI'), onTap: onSettings, ramp: rampViolet, height: 46, fontSize: 15),
            const SizedBox(height: 10),
            PixelButton(label: L('MAÇTAN ÇIK'), onTap: onExit, ramp: rampRed, height: 46, fontSize: 15),
          ],
        ),
      ),
    );
  }
}
