import '../app/fonts.dart';
import '../widgets/pixel_dialog.dart';
import '../l10n/lang.dart';
import 'dart:math';

import 'package:flutter/material.dart';
import '../widgets/slow_loop.dart';
import '../widgets/reward_burst.dart';

import '../core/season.dart';
import '../core/store.dart';
import '../core/wallet.dart';
import '../widgets/sprites.dart';
import '../widgets/game_tutorial.dart' show PixelPanelPainter, PixelButton, PixelCloseButton;
import '../core/ads.dart';
import '../widgets/pixel_text.dart';
import '../widgets/toast.dart';

Future<void> showSeason(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SeasonScreen()));

const _gold = Color(0xFFE6B53A);

/// Sezon kartı: üstte seviye ve XP, altta iki yollu ödül listesi.
class SeasonScreen extends StatefulWidget {
  const SeasonScreen({super.key});
  @override
  State<SeasonScreen> createState() => _SeasonScreenState();
}

class _SeasonScreenState extends State<SeasonScreen> {
  final _store = Store.instance;

  void _snack(String t) => ScaffoldMessenger.of(context).showSnackBar(emuSnack(t));

  void _claim(int lv, bool prem) {
    if (Season.claim(lv, prem)) {
      final r = prem ? Season.premium(lv) : Season.free(lv);
      if (Season.lastBox != null) {
        _boxOpened(r.box!, Season.lastBox!);
      } else {
        showRewardBurst(context, sprite: r.character != null ? 'star' : (r.gems > 0 ? 'gem' : 'bolt'), text: '+${r.label}');
      }
      setState(() {});
    }
  }

  void _boxOpened(SeasonBox b, String got) {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0xDD000000),
      pageBuilder: (c, _, _) => BoxOpening(box: b, got: got),
    );
  }

  /// Kutu olasılıkları (App Store 3.1.1: ücretli rastgele ödüllerde zorunlu).
  void _odds() {
    String pc(double x) {
      final v = (x * 1000).round() / 10;
      return '%${v == v.roundToDouble() ? v.round() : v.toString().replaceAll('.', ',')}';
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: Container(
          margin: const EdgeInsets.all(8),
          child: CustomPaint(
            painter: PixelPanelPainter(4, const Color(0xF2141220), rampGold),
            child: Stack(children: [SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(child: Text(L('KUTU OLASILIKLARI'), style: TextStyle(fontFamily: pixelFont, fontSize: 19, color: _gold))),
                  const SizedBox(height: 10),
                  Text(
                    L('Ürün çıkarsa sahip olmadığın, değeri kutuya uyan karakter, forma, top ve gol efektleri arasından eşit şansla seçilir (karakterler 2 kat şanslı). Hepsine sahipsen kutunun değeri kadar elmas verilir.'),
                    style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 12.5, height: 1.35, color: Color(0xCCFFFFFF)),
                  ),
                  const SizedBox(height: 12),
                  for (final b in SeasonBox.all) ...[
                    Row(
                      children: [
                        Box3D(tier: b.id, size: 34),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(b.name.toUpperCase(), style: TextStyle(fontFamily: pixelFont, fontSize: 14, color: boxRamp(b.id)[4])),
                              Text(
                                Lf('Ürün {0} ({1})\n', {'0': pc(1 - b.currency.$1), '1': b.valueLabel}) +
                                Lf('Elmas {0} ({1}–{2}) · Jeton {3} ({4})', {'0': pc(b.currency.$1 / 2), '1': b.currency.$2, '2': b.currency.$3, '3': pc(b.currency.$1 / 2), '4': b.currency.$4}),
                                style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 12, height: 1.35, color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                  PixelButton(label: L('TAMAM'), height: 44, fontSize: 16, onTap: () => Navigator.pop(c)),
                ],
              ),
            ),
            PixelCloseButton.positioned(u: 4, onTap: () => Navigator.pop(c)),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _watchAd() async {
    if (Season.level() >= Season.levels) return _snack(L('Sezonu zaten tamamladın!'));
    if (Season.adsLeftToday <= 0) return _snack(L('Bugünlük reklam hakkın bitti, yarın yine gel.'));
    final ok = await Ads.instance.watchForSeason();
    if (!mounted) return;
    if (!ok) return _snack(L('Reklam şu an hazır değil. Biraz sonra tekrar dene.'));
    setState(() {});
    _snack(Season.adProgress == 0 ? L('1 kademe açıldı!') : 'Reklam ${Season.adProgress}/${Season.adsPerLevel} · 5 reklamda 1 kademe');
  }

  void _buyPass() {
    showPixelSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF15131C),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(L('SEZON KARTI'), style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900, letterSpacing: 3, color: _gold, fontSize: 16)),
            const SizedBox(height: 8),
            Text(
              L('5 sürpriz kutu (karakter, forma, top, gol efekti), her seviyede ekstra elmas ve jeton. Ulaştığın seviyelerin ödülleri hemen açılır.'),
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, color: Colors.white70, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: PxFilledButton(
                style: FilledButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black, padding: const EdgeInsets.all(14)),
                onPressed: _store.busy
                    ? null
                    : () {
                        Navigator.pop(c);
                        if (_store.price(Store.seasonPassId) == null) {
                          _snack(L('Mağazaya şu an bağlanılamadı. Biraz sonra tekrar dene.'));
                        } else {
                          _store.buy(Store.seasonPassId);
                        }
                      },
                child: Text(Lf('{0} ile al', {'0': _store.displayPrice(Store.seasonPassId)}), style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900)),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: PxOutlinedButton(
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(14), side: const BorderSide(color: Color(0x557FD8FF))),
                onPressed: () {
                  Navigator.pop(c);
                  if (Season.buyWithGems()) {
                    _snack(L('Sezon Kartı açıldı!'));
                    setState(() {});
                  } else {
                    _snack(Lf('Yeterli elmasın yok ({0}/{1}).', {'0': Wallet.instance.gems, '1': Season.gemPrice}));
                  }
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Sprite('gem', size: 16, cells: 16, shadow: false),
                    const SizedBox(width: 6),
                    Text('${Season.gemPrice} elmasla al', style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w900, color: Colors.white)),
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
      _snack(Lf('Seviye {0} için {1} XP daha gerekiyor.', {'0': lv, '1': (lv * Season.xpPerLevel) - Season.xp() - Season.adLevels * Season.xpPerLevel}));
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
            // Üst barın arkası: yol altından kayınca karışmasın.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: MediaQuery.paddingOf(context).top + 170,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF2B2440), Color(0xF02B2440), Color(0x002B2440)],
                      stops: [0, 0.7, 1],
                    ),
                  ),
                ),
              ),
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
                    // Dar ekranda (320) sığmazsa satır orantılı küçülür, taşmaz.
                    LayoutBuilder(builder: (context, b) => FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: ConstrainedBox(constraints: BoxConstraints(minWidth: b.maxWidth), child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [Row(mainAxisSize: MainAxisSize.min, children: [
                        _pill(Lf('SEVİYE {0}', {'0': lv}), rampGold, const Color(0xFF2A1A04)),
                        const SizedBox(width: 8),
                        _pill(Lf('{0} GÜN', {'0': Season.timeLeft().inDays}), rampViolet, Colors.white),
                        const SizedBox(width: 8),
                        GestureDetector(onTap: _odds, child: _pill('%', rampBlue, Colors.white, icon: 'info')),
                        const SizedBox(width: 8),
                        ]),
                        GestureDetector(
                          onTap: pass ? null : _buyPass,
                          child: _pill(pass ? L('KART AÇIK') : L('SEZON KARTI'), pass ? rampGreen : rampDark, pass ? const Color(0xFF0E2A12) : _gold, icon: 'crown'),
                        ),
                      ],
                    )))),
                    const SizedBox(height: 8),
                    // 5 reklam = 1 kademe.
                    GestureDetector(
                      onTap: _watchAd,
                      child: CustomPaint(
                        painter: PixelPanelPainter(2.5, const Color(0xF21A1528), rampBlue, thin: true),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 9, 14, 9),
                          child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Sprite('play', size: 20, cells: 16, shadow: false),
                              const SizedBox(width: 8),
                              Text(L('REKLAM İZLE'), style: TextStyle(fontFamily: pixelFont, fontSize: 16, color: Colors.white)),
                              const SizedBox(width: 10),
                              for (var k = 0; k < Season.adsPerLevel; k++)
                                Container(
                                  width: 13,
                                  height: 13,
                                  margin: const EdgeInsets.only(right: 4),
                                  decoration: BoxDecoration(color: k < ads ? _gold : const Color(0x33FFFFFF), border: Border.all(color: const Color(0xFF0B0A0E), width: 2)),
                                ),
                              const SizedBox(width: 6),
                              Text(L('= 1 KADEME'), style: TextStyle(fontFamily: pixelFont, fontSize: 14, color: Color(0xCCFFFFFF))),
                            ],
                          ),)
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
      TextSpan(text: a, style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, color: Colors.white)),
      TextSpan(text: b, style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, color: Color(0x88FFFFFF))),
    ]),
    style: TextStyle(fontFamily: pixelFont, fontSize: 15),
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
    final bubble = big && premLocked;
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
            if (big) ...[
              // 3B kutu basamağın tam ortasına oturur.
              Positioned(
                top: 12 + size / 2 - size * 0.8,
                child: Opacity(opacity: done ? 1 : 0.75, child: _bigReward(i, size * 0.8)),
              ),
              // Etiket yolun boş tarafında, kutunun yanında.
              if (x < width / 2)
                Positioned(left: size * 0.86, top: 12 + size / 2 - size * 0.55, child: _boxTag(i))
              else
                Positioned(right: size * 0.86, top: 12 + size / 2 - size * 0.55, child: _boxTag(i)),
            ],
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
            if (claimable && !big)
              Positioned(top: -24, child: const _Bounce(child: Sprite('chest', size: 22, cells: 16, shadow: false))),
            if (bubble)
              Positioned(top: 12 + size / 2 - size * 0.8 - 50, child: _Bubble(text: L('Sezon Kartı ile aç!'))),
          ],
        ),
      ),
    );
  }

  /// Sürpriz kutu kaidesi: kutu, adı ve değeri; kart kutusu kilitliyse kilit.
  SeasonBox _boxOf(int i) => (Season.premium(i).box ?? Season.free(i).box)!;

  Widget _bigReward(int i, double s) {
    final prem = Season.premium(i).box != null;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _Bounce(child: Box3D(tier: _boxOf(i).id, size: s)),
        if (prem && !Season.hasPass) Positioned(right: -2, bottom: 0, child: Sprite('lock', size: s * 0.3, cells: 16, shadow: false)),
      ],
    );
  }

  Widget _boxTag(int i) {
    final b = _boxOf(i);
    final ramp = boxRamp(b.id);
    // Kutunun yanında duran etiket: adı ve elmas değeri; dokununca olasılıklar.
    return GestureDetector(onTap: _odds, child: CustomPaint(
      painter: PixelPanelPainter(2.5, const Color(0xF2141220), ramp, thin: true),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 5, 8, 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(b.name.toUpperCase(), softWrap: false, style: TextStyle(fontFamily: pixelFont, fontSize: 14, color: ramp[4])),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Sprite('gem', size: 13, cells: 16, shadow: false),
                const SizedBox(width: 3),
                Text(b.max >= 9999 ? '${b.min}+' : '${b.min}–${b.max}', softWrap: false, style: TextStyle(fontFamily: pixelFont, fontSize: 13, color: Colors.white)),
              ],
            ),
          ],
        ),
      ),
    ));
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
            style: TextStyle(fontFamily: pixelFont, fontSize: 26, color: Colors.white, shadows: [Shadow(color: Color(0xAA000000), offset: Offset(1, 1))]),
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
        child: Text(text, softWrap: false, style: TextStyle(fontFamily: pixelFont, fontSize: 13, color: Colors.white)),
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
  late final _c = SlowLoop(vsync: this, duration: const Duration(milliseconds: 700), reverse: true);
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

List<Color> boxRamp(String tier) => switch (tier) {
  'bronze' => rampOrange,
  'silver' => rampSteel,
  'gold' => rampGold,
  _ => rampPink,
};

/// İzometrik 3B piksel kutu: üst, sol ve sağ yüz, kurdele ve "?".
/// [lid] 0..1: kapak yukarı kalkıp eğilir (açılış).
class Box3D extends StatelessWidget {
  const Box3D({super.key, required this.tier, required this.size, this.lid = 0});
  final String tier;
  final double size, lid;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(painter: _BoxPainter(boxRamp(tier), lid)),
  );
}

class _BoxPainter extends CustomPainter {
  _BoxPainter(this.ramp, this.lid);
  final List<Color> ramp;
  final double lid;

  @override
  void paint(Canvas c, Size sz) {
    final w = sz.width, h = sz.height;
    final u = (w / 24).floorToDouble().clamp(1.0, 8.0);
    Offset px(double x, double y) => Offset((x / u).roundToDouble() * u, (y / u).roundToDouble() * u);
    // Küp köşeleri (izometrik): üst rombus + iki yan yüz.
    final cx = w / 2, top = h * 0.22, half = w * 0.42, dh = h * 0.21, body = h * 0.46;
    final t = px(cx, top), r = px(cx + half, top + dh), b = px(cx, top + dh * 2), l = px(cx - half, top + dh);
    final rb = r + Offset(0, body), bb = b + Offset(0, body), lb = l + Offset(0, body);
    final out = Paint()..color = const Color(0xFF120C08);
    Path poly(List<Offset> p) => Path()..addPolygon(p, true);
    // Gölge.
    c.drawOval(Rect.fromCenter(center: bb + Offset(0, u), width: half * 1.9, height: dh * 0.9), Paint()..color = const Color(0x55000000));
    // Yanlar.
    final left = poly([l, b, bb, lb]), right = poly([b, r, rb, bb]);
    c.drawPath(left, Paint()..color = ramp[2]);
    c.drawPath(right, Paint()..color = ramp[1]);
    // Dikey kurdele (iki yüzde).
    final rib = Paint()..color = const Color(0xFFFFF0B8);
    final ribD = Paint()..color = const Color(0xFFD9A93A);
    Offset mix(Offset a, Offset b2, double k) => Offset.lerp(a, b2, k)!;
    c.drawPath(poly([mix(l, b, .42), mix(l, b, .58), mix(lb, bb, .58), mix(lb, bb, .42)]), rib);
    c.drawPath(poly([mix(b, r, .42), mix(b, r, .58), mix(bb, rb, .58), mix(bb, rb, .42)]), ribD);
    // "?" sağ yüzde.
    final tp = TextPainter(
      text: TextSpan(text: '?', style: TextStyle(fontFamily: L('PixelifySans'), fontSize: body * 0.62, color: Colors.white, shadows: const [Shadow(color: Color(0xAA000000), offset: Offset(1, 1))])),
      textDirection: TextDirection.ltr,
    )..layout();
    final fc = mix(mix(l, b, .2), mix(lb, bb, .2), .5);
    tp.paint(c, fc - Offset(tp.width / 2, tp.height / 2));
    // Kenarlar.
    final edge = Paint()
      ..color = out.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = u;
    c.drawPath(left, edge);
    c.drawPath(right, edge);
    // Açıkken kutunun içi (koyu) ve içeriden ışık.
    if (lid > 0) {
      c.drawPath(poly([t, r, b, l]), Paint()..color = const Color(0xFF1A1008));
      c.drawPath(poly([t, r, b, l]), Paint()..color = ramp[5].withValues(alpha: 0.5 * lid));
    }
    // Kapak: açılırken kalkar ve eğilir.
    c.save();
    final lift = lid * h * 0.35;
    c.translate(0, -lift);
    if (lid > 0) {
      c.translate(l.dx, l.dy);
      c.rotate(-lid * 0.6);
      c.translate(-l.dx, -l.dy);
    }
    final thick = Offset(0, u * 2.5);
    final lidTop = poly([t, r, b, l]);
    c.drawPath(poly([l, b, b + thick, l + thick]), Paint()..color = ramp[3]);
    c.drawPath(poly([b, r, r + thick, b + thick]), Paint()..color = ramp[2]);
    c.drawPath(lidTop, Paint()..color = ramp[4]);
    c.drawPath(poly([mix(t, l, .42), mix(t, l, .58), mix(r, b, .58), mix(r, b, .42)]), rib);
    c.drawPath(poly([mix(t, r, .42), mix(t, r, .58), mix(l, b, .58), mix(l, b, .42)]), rib);
    // Parlama.
    c.drawPath(poly([mix(t, l, .1), mix(t, l, .3), mix(t, r, .3), mix(t, r, .1)]), Paint()..color = ramp[5].withValues(alpha: 0.7));
    c.drawPath(lidTop, edge);
    c.restore();
  }

  @override
  bool shouldRepaint(_BoxPainter o) => o.lid != lid || o.ramp != ramp;
}

/// Kutu açılışı: kutu dönerek büyür, sallanır, kapak fırlar, ışık patlar
/// ve içinden çıkan ödül görünür.
class BoxOpening extends StatefulWidget {
  const BoxOpening({super.key, required this.box, required this.got});
  final SeasonBox box;
  final String got;
  @override
  State<BoxOpening> createState() => _BoxOpeningState();
}

class _BoxOpeningState extends State<BoxOpening> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        // 0-0.45: dönerek gelir; 0.45-0.62: sallanır; 0.62-0.75: kapak; sonra ödül.
        final spin = Curves.easeOutCubic.transform((t / 0.45).clamp(0.0, 1.0));
        final shake = t > 0.45 && t < 0.62 ? sin((t - 0.45) * 90) * 0.12 * (1 - (t - 0.45) / 0.17) : 0.0;
        final lid = Curves.easeOutBack.transform(((t - 0.62) / 0.13).clamp(0.0, 1.0));
        final reveal = ((t - 0.72) / 0.2).clamp(0.0, 1.0);
        final ramp = boxRamp(widget.box.id);
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.box.name.toUpperCase(), style: TextStyle(fontFamily: pixelFont, fontSize: 24, color: ramp[4], shadows: const [Shadow(color: Color(0xFF2A1A04), offset: Offset(3, 3))])),
              const SizedBox(height: 20),
              SizedBox(
                width: 260,
                height: 260,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Işık patlaması: dönen ışınlar.
                    if (lid > 0)
                      Transform.rotate(
                        angle: t * 3,
                        child: Opacity(
                          opacity: lid.clamp(0.0, 1.0),
                          child: CustomPaint(size: const Size(260, 260), painter: _Rays(ramp[5])),
                        ),
                      ),
                    Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.002)
                        ..rotateY((1 - spin) * pi * 6)
                        ..rotateZ(shake)
                        ..scaleByDouble(0.3 + 0.7 * spin, 0.3 + 0.7 * spin, 1, 1),
                      child: Box3D(tier: widget.box.id, size: 170, lid: lid),
                    ),
                    if (reveal > 0)
                      Transform.translate(
                        offset: Offset(0, -40 - 30 * reveal),
                        child: Transform.scale(
                          scale: 0.4 + 0.6 * Curves.easeOutBack.transform(reveal),
                          child: Opacity(opacity: reveal, child: const Sprite('star', size: 56, cells: 16)),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Opacity(
                opacity: reveal,
                child: Column(
                  children: [
                    Text(L('İçinden çıktı:'), style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, color: Color(0xAAFFFFFF), fontSize: 14)),
                    const SizedBox(height: 6),
                    Text(widget.got, textAlign: TextAlign.center, style: TextStyle(fontFamily: pixelFont, fontSize: 22, color: Colors.white)),
                    const SizedBox(height: 22),
                    PixelButton(label: L('SÜPER!'), width: 220, onTap: () { if (reveal >= 1) Navigator.pop(context); }),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _Rays extends CustomPainter {
  _Rays(this.color);
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero);
    final p = Paint()..color = color.withValues(alpha: 0.35);
    for (var k = 0; k < 12; k++) {
      final a = k * pi / 6;
      c.drawPath(
        Path()
          ..moveTo(o.dx, o.dy)
          ..lineTo(o.dx + cos(a - 0.12) * s.width / 2, o.dy + sin(a - 0.12) * s.height / 2)
          ..lineTo(o.dx + cos(a + 0.12) * s.width / 2, o.dy + sin(a + 0.12) * s.height / 2)
          ..close(),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_) => false;
}
