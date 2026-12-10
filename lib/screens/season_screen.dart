import 'package:flutter/material.dart';

import '../core/season.dart';
import '../core/store.dart';
import '../core/wallet.dart';
import '../widgets/character_avatar.dart';
import '../widgets/sprites.dart';
import '../widgets/game_tutorial.dart' show PixelPanelPainter, PixelCard, PixelButton;
import '../core/ads.dart';
import '../widgets/pixel_text.dart';

Future<void> showSeason(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SeasonScreen()));

const _gold = Color(0xFFE6B53A);
const _violet = Color(0xFF8B5CF6);

/// Sezon kartı: üstte seviye ve XP, altta iki yollu ödül listesi.
class SeasonScreen extends StatefulWidget {
  const SeasonScreen({super.key});
  @override
  State<SeasonScreen> createState() => _SeasonScreenState();
}

class _SeasonScreenState extends State<SeasonScreen> {
  final _store = Store.instance;

  void _snack(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  void _claim(int lv, bool prem) {
    if (Season.claim(lv, prem)) {
      final r = prem ? Season.premium(lv) : Season.free(lv);
      if (Season.lastBox != null) {
        _boxOpened(r.box!, Season.lastBox!);
      } else {
        _snack('${r.label} kazandın!');
      }
      setState(() {});
    }
  }

  void _boxOpened(SeasonBox b, String got) {
    showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        backgroundColor: Colors.transparent,
        child: PixelCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(b.name.toUpperCase(), style: const TextStyle(fontFamily: pixelFont, fontSize: 20, color: _gold)),
              const SizedBox(height: 12),
              const _Bounce(child: Sprite('chest', size: 72, cells: 16)),
              const SizedBox(height: 12),
              const Text('İçinden çıktı:', style: TextStyle(color: Color(0xAAFFFFFF), fontSize: 13)),
              const SizedBox(height: 4),
              Text(got, textAlign: TextAlign.center, style: const TextStyle(fontFamily: pixelFont, fontSize: 19, color: Colors.white)),
              const SizedBox(height: 18),
              PixelButton(label: 'SÜPER!', width: 200, onTap: () => Navigator.pop(c)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _watchAd() async {
    if (Season.level() >= Season.levels) return _snack('Sezonu zaten tamamladın!');
    if (Season.adsLeftToday <= 0) return _snack('Bugünlük reklam hakkın bitti, yarın yine gel.');
    final ok = await Ads.instance.watchForSeason();
    if (!mounted) return;
    if (!ok) return _snack('Reklam şu an hazır değil. Biraz sonra tekrar dene.');
    setState(() {});
    _snack(Season.adProgress == 0 ? '1 kademe açıldı!' : 'Reklam ${Season.adProgress}/${Season.adsPerLevel} · 5 reklamda 1 kademe');
  }

  void _buyPass() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF15131C),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('SEZON KARTI', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3, color: _gold, fontSize: 16)),
            const SizedBox(height: 8),
            const Text(
              '5 sürpriz kutu (karakter, forma, top, gol efekti), her seviyede ekstra elmas ve jeton. Ulaştığın seviyelerin ödülleri hemen açılır.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black, padding: const EdgeInsets.all(14)),
                onPressed: _store.busy
                    ? null
                    : () {
                        Navigator.pop(c);
                        if (_store.price(Store.seasonPassId) == null) {
                          _snack('Mağazaya şu an bağlanılamadı. Biraz sonra tekrar dene.');
                        } else {
                          _store.buy(Store.seasonPassId);
                        }
                      },
                child: Text('${_store.displayPrice(Store.seasonPassId)} ile al', style: const TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(14), side: const BorderSide(color: Color(0x557FD8FF))),
                onPressed: () {
                  Navigator.pop(c);
                  if (Season.buyWithGems()) {
                    _snack('Sezon Kartı açıldı!');
                    setState(() {});
                  } else {
                    _snack('Yeterli elmasın yok (${Wallet.instance.gems}/${Season.gemPrice}).');
                  }
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Sprite('gem', size: 16, cells: 16, shadow: false),
                    const SizedBox(width: 6),
                    Text('${Season.gemPrice} elmasla al', style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Seviyeye dokununca: açık ödülleri (ücretsiz + kart) alır; kart
  /// ödülü kilitliyse kart satın alma penceresi açılır.
  void _tapLevel(int lv) {
    var any = false;
    if (Season.canClaim(lv, false)) {
      _claim(lv, false);
      any = true;
    }
    if (Season.canClaim(lv, true)) {
      _claim(lv, true);
      any = true;
    }
    if (any) return;
    if (!Season.hasPass && lv <= Season.level() && !Season.claimed(lv, true)) {
      _buyPass();
    } else if (lv > Season.level()) {
      _snack('Seviye $lv için ${(lv * Season.xpPerLevel) - Season.xp() - Season.adLevels * Season.xpPerLevel} XP daha gerekiyor.');
    }
  }

  // Yolun basamak aralığı ve konumları (alttan yukarı, yılan gibi kıvrılır).
  static const _step = 100.0;
  static const _xs = [0.30, 0.50, 0.70, 0.74, 0.56, 0.36, 0.24, 0.40, 0.62, 0.72];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([Wallet.instance, _store]),
    builder: (context, _) {
      final xp = Season.xp();
      final lv = Season.level();
      final inLv = lv >= Season.levels ? Season.xpPerLevel : xp % Season.xpPerLevel;
      final pass = Season.hasPass;
      final w = Wallet.instance;
      final ads = Season.adProgress;
      return Scaffold(
        backgroundColor: const Color(0xFF120E1C),
        body: Stack(
          children: [
            // Üstte açık, altta koyu mor: yolun yukarısı "henüz gelmedi".
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF2B2440), Color(0xFF1B1530), Color(0xFF2A1748)],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: LayoutBuilder(builder: (context, c) {
                final width = c.maxWidth;
                final h = Season.levels * _step + 360;
                return SingleChildScrollView(
                  controller: _scroll,
                  reverse: true,
                  child: SizedBox(
                    width: width,
                    height: h,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        for (var i = Season.levels; i >= 1; i--) _node(i, lv, pass, width, h),
                      ],
                    ),
                  ),
                );
              }),
            ),
            // Üst bar: oyuncu, XP, jeton, elmas, menü / kart.
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomPaint(
                      painter: PixelPanelPainter(3, const Color(0xF21A1528), rampViolet, thin: true),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: () => Navigator.of(context).maybePop(),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 4),
                                child: Icon(Icons.arrow_back_rounded, color: Colors.white, size: 22),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Sprite('bolt', size: 18, cells: 16, shadow: false),
                            const SizedBox(width: 4),
                            _num('$inLv', '/${Season.xpPerLevel}'),
                            const Spacer(),
                            Sprite('coin', size: 18, cells: 16, shadow: false),
                            const SizedBox(width: 4),
                            _num('${w.tokens}', ''),
                            const SizedBox(width: 12),
                            Sprite('gem', size: 18, cells: 16, shadow: false),
                            const SizedBox(width: 4),
                            _num('${w.gems}', ''),
                            const SizedBox(width: 6),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _pill('SEVİYE $lv', rampGold, const Color(0xFF2A1A04)),
                        const SizedBox(width: 8),
                        _pill('${Season.timeLeft().inDays} GÜN', rampViolet, Colors.white),
                        const Spacer(),
                        GestureDetector(
                          onTap: pass ? null : _buyPass,
                          child: _pill(pass ? 'KART AÇIK' : 'SEZON KARTI', pass ? rampGreen : rampDark, pass ? const Color(0xFF0E2A12) : _gold, icon: 'crown'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // 5 reklam = 1 kademe.
                    GestureDetector(
                      onTap: _watchAd,
                      child: CustomPaint(
                        painter: PixelPanelPainter(2.5, const Color(0xF21A1528), rampBlue, thin: true),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Sprite('play', size: 15, cells: 16, shadow: false),
                              const SizedBox(width: 6),
                              const Text('REKLAM İZLE', style: TextStyle(fontFamily: pixelFont, fontSize: 13, color: Colors.white)),
                              const SizedBox(width: 8),
                              for (var k = 0; k < Season.adsPerLevel; k++)
                                Container(width: 8, height: 8, margin: const EdgeInsets.only(right: 3), color: k < ads ? _gold : const Color(0x44FFFFFF)),
                              const SizedBox(width: 4),
                              const Text('= 1 KADEME', style: TextStyle(fontFamily: pixelFont, fontSize: 11, color: Color(0xAAFFFFFF))),
                            ],
                          ),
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
    },
  );

  Widget _num(String a, String b) => Text.rich(
    TextSpan(children: [
      TextSpan(text: a, style: const TextStyle(color: Colors.white)),
      TextSpan(text: b, style: const TextStyle(color: Color(0x88FFFFFF))),
    ]),
    style: const TextStyle(fontFamily: pixelFont, fontSize: 15),
  );

  Widget _pill(String t, List<Color> ramp, Color fg, {String? icon}) => CustomPaint(
    painter: PixelPanelPainter(2.5, ramp[3], ramp, thin: true),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Sprite(icon, size: 15, cells: 16, shadow: false), const SizedBox(width: 6)],
          Text(t, style: TextStyle(fontFamily: pixelFont, fontSize: 13, color: fg)),
        ],
      ),
    ),
  );

  Widget _node(int i, int lv, bool pass, double width, double h) {
    final x = _xs[(i - 1) % _xs.length] * width;
    final y = h - 150 - (i - 1) * _step;
    final big = Season.isBox(i);
    final done = i <= lv;
    final claimable = Season.canClaim(i, false) || Season.canClaim(i, true);
    final premLocked = !pass && i <= lv && !Season.claimed(i, true);
    final next = i == lv + 1;
    final size = big ? 128.0 : 80.0;
    // Sıradaki büyük ödülün üstünde konuşma balonu.
    final bubble = big && (i > lv ? i == [for (var k = lv + 1; k <= Season.levels; k++) if (Season.isBox(k)) k].firstOrNull : premLocked);
    return Positioned(
      left: x - size / 2,
      top: y - size / 2,
      width: size,
      height: size + 24,
      child: GestureDetector(
        onTap: () => _tapLevel(i),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            _IsoTile(
              size: size,
              state: done ? (claimable ? 2 : 1) : (next ? 3 : 0),
              big: big,
              label: big ? null : _IsoLabel(reward: Season.free(i), faded: !done, claimed: Season.claimed(i, false)),
            ),
            if (big)
              Positioned(
                top: -40,
                child: Opacity(
                  opacity: done ? 1 : 0.55,
                  child: _bigReward(i),
                ),
              ),
            if (!big)
              // Kart ödülü: küçük altın rozet.
              Positioned(
                right: -6,
                top: -6,
                child: Opacity(
                  opacity: Season.claimed(i, true) ? 0.3 : 1,
                  child: _badge(Season.premium(i), pass),
                ),
              ),
            if (claimable)
              Positioned(top: big ? -40 : -24, child: const _Bounce(child: Sprite('chest', size: 22, cells: 16, shadow: false))),
            if (bubble)
              Positioned(top: -86, child: _Bubble(text: i > lv ? 'Sürpriz kutu!' : 'Sezon Kartı ile aç!')),
          ],
        ),
      ),
    );
  }

  /// Sürpriz kutu kaidesi: kutu, adı ve değeri; kart kutusu kilitliyse kilit.
  Widget _bigReward(int i) {
    final prem = Season.premium(i).box != null;
    final b = (prem ? Season.premium(i) : Season.free(i)).box!;
    final ramp = switch (b.id) { 'bronze' => rampOrange, 'silver' => rampSteel, 'gold' => rampGold, _ => rampPink };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            const Sprite('chest', size: 58, cells: 16),
            if (prem && !Season.hasPass) const Positioned(right: -4, bottom: -2, child: Sprite('lock', size: 18, cells: 16, shadow: false)),
            const Positioned(left: 20, top: 14, child: Text('?', style: TextStyle(fontFamily: pixelFont, fontSize: 18, color: Colors.white))),
          ],
        ),
        CustomPaint(
          painter: PixelPanelPainter(2, ramp[3], ramp, thin: true),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            child: Text(b.name.toUpperCase(), style: const TextStyle(fontFamily: pixelFont, fontSize: 10, color: Colors.white)),
          ),
        ),
        const SizedBox(height: 2),
        Text(b.valueLabel, style: const TextStyle(fontFamily: pixelFont, fontSize: 9, color: Color(0xCCFFFFFF))),
      ],
    );
  }

  Widget _badge(SeasonReward r, bool pass) => CustomPaint(
    painter: PixelPanelPainter(2, const Color(0xFF3A2A08), rampGold, thin: true),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Sprite(pass ? (r.gems > 0 ? 'gem' : 'bolt') : 'lock', size: 13, cells: 16, shadow: false),
    ),
  );
}

/// Eğik (izometrik) piksel basamak: üst yüz + koyu yan yüz.
class _IsoTile extends StatelessWidget {
  const _IsoTile({required this.size, required this.state, required this.big, this.label});
  final Widget? label;
  final double size;

  /// 0 kilitli, 1 geçildi, 2 ödül hazır, 3 sıradaki.
  final int state;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final ramp = switch (state) {
      1 => rampViolet,
      2 => rampGold,
      3 => rampLilac,
      _ => rampSteel,
    };
    final face = Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0015)
        ..rotateX(0.85)
        ..rotateZ(-0.55),
      child: SizedBox(
        width: size * 0.82,
        height: size * 0.82,
        child: CustomPaint(
          painter: PixelPanelPainter(size / 22, ramp[state == 0 ? 2 : 3], ramp),
          child: label == null ? null : Center(child: label),
        ),
      ),
    );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Yan yüz: aynı şekil koyu ve aşağıda.
          for (var k = big ? 14 : 8; k > 0; k -= 2)
            Transform.translate(
              offset: Offset(0, k.toDouble()),
              child: ColorFiltered(
                colorFilter: ColorFilter.mode(Color.lerp(ramp[0], Colors.black, 0.35)!, BlendMode.srcATop),
                child: face,
              ),
            ),
          if (state == 2 || state == 3)
            Container(
              width: size * 0.9,
              height: size * 0.5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: ramp[4].withValues(alpha: 0.45), blurRadius: 26, spreadRadius: 2)],
              ),
            ),
          Opacity(opacity: state == 0 ? 0.6 : 1, child: face),
        ],
      ),
    );
  }
}

/// Basamağın üstüne basılmış gibi eğik ödül yazısı (ör. "15").
class _IsoLabel extends StatelessWidget {
  const _IsoLabel({required this.reward, required this.faded, required this.claimed});
  final SeasonReward reward;
  final bool faded, claimed;

  @override
  Widget build(BuildContext context) => FittedBox(
    child: Opacity(
      opacity: faded ? 0.5 : (claimed ? 0.35 : 1),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Sprite(reward.gems > 0 ? 'gem' : 'coin', size: 22, cells: 16, shadow: false),
          const SizedBox(width: 2),
          Text(
            '${reward.gems > 0 ? reward.gems : reward.tokens}',
            style: const TextStyle(fontFamily: pixelFont, fontSize: 26, color: Colors.white, shadows: [Shadow(color: Color(0xAA000000), offset: Offset(1, 1))]),
          ),
        ],
      ),
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(color: const Color(0xFF0E0B16), borderRadius: BorderRadius.circular(4), border: Border.all(color: const Color(0xFFE6B53A), width: 2)),
        child: Text(text, softWrap: false, style: const TextStyle(fontFamily: pixelFont, fontSize: 13, color: Colors.white)),
      ),
      CustomPaint(size: const Size(14, 7), painter: _Tail()),
    ],
  );
}

class _Tail extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    c.drawPath(Path()..moveTo(0, 0)..lineTo(s.width, 0)..lineTo(s.width / 2, s.height)..close(), Paint()..color = const Color(0xFFE6B53A));
  }

  @override
  bool shouldRepaint(_) => false;
}

class _Bounce extends StatefulWidget {
  const _Bounce({required this.child});
  final Widget child;
  @override
  State<_Bounce> createState() => _BounceState();
}

class _BounceState extends State<_Bounce> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, child) => Transform.translate(offset: Offset(0, -5 * _c.value), child: child),
    child: widget.child,
  );
}
