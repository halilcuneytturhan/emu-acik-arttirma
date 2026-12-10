import 'dart:async';

import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../online/match_link.dart';
import '../widgets/joy_settings.dart';

/// Maç ekranlarını saran duraklatma katmanı.
///
/// Sağ üstteki düğmeyle maç durur: oyun döngüleri (Ticker) TickerMode ile
/// susturulur, duraklatan kişiye 60 saniye verilir; süre bitince maç kendiliğinden
/// devam eder. Çevrimiçi maçta duraklatma iki telefonu birlikte durdurur ve
/// yalnız duraklatan taraf erken devam ettirebilir.
class PausableMatch extends StatefulWidget {
  const PausableMatch({super.key, required this.child, this.link});
  final Widget child;
  final MatchLink? link;

  static const limit = 60;

  /// Ticker dışı zamanlayıcıyla akan oyunlar (Bil Bakalım) için: maç duraklı mı.
  static final paused = ValueNotifier<bool>(false);

  @override
  State<PausableMatch> createState() => _PausableMatchState();
}

class _PausableMatchState extends State<PausableMatch> {
  bool _paused = false, _byMe = false;
  int _left = PausableMatch.limit;
  Timer? _timer;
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
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    PausableMatch.paused.value = false;
    if (widget.link != null) widget.link!.onPause = _prevOnPause;
    super.dispose();
  }

  void _start({required bool byMe}) {
    if (_paused) return;
    setState(() {
      _paused = true;
      _byMe = byMe;
      _left = PausableMatch.limit;
    });
    PausableMatch.paused.value = true;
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
    PausableMatch.paused.value = false;
    if (send) widget.link?.sendPause(false);
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      TickerMode(enabled: !_paused, child: widget.child),
      if (!_paused)
        Positioned(
          top: MediaQuery.paddingOf(context).top + 6,
          right: 8,
          child: Material(
            color: const Color(0x99000000),
            shape: const CircleBorder(side: BorderSide(color: Color(0x55FFFFFF))),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => _start(byMe: true),
              child: const SizedBox(width: 38, height: 38, child: Icon(Icons.pause_rounded, color: Colors.white, size: 22)),
            ),
          ),
        ),
      if (_paused)
        Positioned.fill(
          child: ColoredBox(
            color: const Color(0xCC000000),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _byMe ? 'DURAKLATILDI' : 'RAKİP DURAKLATTI',
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 3, color: Colors.white, decoration: TextDecoration.none),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: 120,
                    height: 120,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: _left / PausableMatch.limit,
                            strokeWidth: 7,
                            color: EmuColors.gold,
                            backgroundColor: const Color(0x33FFFFFF),
                          ),
                        ),
                        Text(
                          '$_left',
                          style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: Colors.white, decoration: TextDecoration.none),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _byMe ? 'Süre bitince maç kendiliğinden devam eder' : 'En fazla $_left saniye içinde maç devam eder',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xBBFFFFFF), decoration: TextDecoration.none),
                  ),
                  if (_byMe) ...[
                    const SizedBox(height: 22),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: EmuColors.gold,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                      ),
                      onPressed: () => _stop(send: true),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('DEVAM ET', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                    ),
                  ],
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Color(0x66FFFFFF)),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
                    onPressed: () => showJoySettings(context),
                    icon: const Icon(Icons.tune_rounded, size: 20),
                    label: const Text('Kontrol ayarları', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}
