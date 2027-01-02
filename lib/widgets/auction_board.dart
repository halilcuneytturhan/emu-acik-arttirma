import '../match/ratings.dart';
import 'rating_badge.dart';
import '../app/fonts.dart';
import 'salon.dart';
import 'game_tutorial.dart';
import '../l10n/lang.dart';
import 'dart:math';
import 'dart:ui' as ui show lerpDouble;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../core/currency.dart';

import 'package:flutter/scheduler.dart';

import '../app/theme.dart';
import '../core/models.dart';
import '../game/bid_table.dart';
import '../game/lineup.dart';
import 'auction_widgets.dart';
import 'baked.dart';
import 'bid_hourglass.dart';
import 'emu_coin.dart';
import 'sprites.dart';
import 'character_avatar.dart';
import '../core/wallet.dart';

/// Oyun para birimi.
String get kCoin => Currency.instance.short;
String coins(int n) => Currency.instance.amount(n);

/// Değer değişince yumuşak geçişle güncellenen sayı/metin.
class AnimatedValue extends StatefulWidget {
  const AnimatedValue(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;

  @override
  State<AnimatedValue> createState() => _AnimatedValueState();
}

class _AnimatedValueState extends State<AnimatedValue> {
  // Değer hızla eski bir değere dönse bile anahtarlar tekrar etmesin.
  int _serial = 0;

  @override
  void didUpdateWidget(AnimatedValue old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _serial++;
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 200),
    transitionBuilder: (w, a) => ScaleTransition(
      scale: Tween(begin: 0.7, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
      child: FadeTransition(opacity: a, child: w),
    ),
    child: Text(widget.text, key: ValueKey(_serial), style: widget.style, maxLines: 1),
  );
}

/// Üst bilgi kutusu (KALAN SÜRE / KALAN PARA).
class InfoBox extends StatelessWidget {
  const InfoBox({super.key, required this.label, required this.child, this.border, this.fill});
  final String label;
  final Widget child;
  final Color? border;
  final Color? fill;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 250),
    padding: const EdgeInsets.fromLTRB(8, 8, 8, 9),
    decoration: BoxDecoration(
      color: fill ?? Board.panel,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: border ?? Board.line, width: border == null ? 1 : 1.6),
      boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 6))],
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          child: Text(
            label,
            style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 10.5, fontWeight: FontWeight.w600, letterSpacing: 1, color: Board.mute),
          ),
        ),
        const SizedBox(height: 4),
        child,
      ],
    ),
  );
}

/// Geri sayım: 3.0 → 0.0 (0,1 sn hassasiyet) ve dönen kum saati. Son saniyede
/// kırmızıya döner ve hafifçe nabız atar.
class CountdownBox extends StatefulWidget {
  const CountdownBox({super.key, required this.table, required this.color, this.onLastSecond});
  final BidTable table;
  final Color color;
  final VoidCallback? onLastSecond;

  @override
  State<CountdownBox> createState() => _CountdownBoxState();
}

class _CountdownBoxState extends State<CountdownBox> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) => setState(() {}));
  int _warnedEpoch = -1;

  @override
  void initState() {
    super.initState();
    widget.table.addListener(_sync);
    _sync();
  }

  void _sync() {
    if (widget.table.timing) {
      if (!_ticker.isActive) _ticker.start();
    } else if (_ticker.isActive) {
      _ticker.stop();
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.table.removeListener(_sync);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.table;
    final r = t.remaining;
    final secs = r == null ? null : (r.inMilliseconds / 1000);
    final warn = secs != null && secs < 1.0;
    if (warn && _warnedEpoch != t.epoch) {
      _warnedEpoch = t.epoch;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onLastSecond?.call());
    }
    final pulse = warn ? 1 + 0.06 * sin(DateTime.now().millisecondsSinceEpoch / 60) : 1.0;
    return InfoBox(
      label: L('KALAN SÜRE'),
      border: warn ? const Color(0xFFE5484D) : null,
      child: secs == null
          ? const SizedBox(
              height: 28,
              child: Center(
                child: Text(
                  '–.–',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 26, fontWeight: FontWeight.w800, height: 1, color: Board.ink),
                ),
              ),
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                BidHourglass(epoch: t.epoch, running: t.timing, duration: t.span, color: widget.color, size: 28),
                const SizedBox(width: 4),
                Flexible(
                  child: Transform.scale(
                    scale: pulse,
                    child: FittedBox(
                      child: Text(
                        secs.clamp(0, 99).toStringAsFixed(1).padLeft(4, '0'),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          height: 1,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: warn ? const Color(0xFFFF6B6B) : Board.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Ortadaki ürün kartı (fotoğraf + ad).
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.item,
    required this.category,
    required this.mystery,
    this.hint,
    this.artKey,
  });
  final Item? item;
  final Category category;
  final bool mystery;
  final String? hint;
  final Key? artKey;

  @override
  Widget build(BuildContext context) {
    final name = mystery ? L('GİZEMLİ ÜRÜN') : (item?.name ?? '').toUpperCase();
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      decoration: BoxDecoration(
        color: const Color(0xFF243024),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0x55D8B65C)),
        boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 20, offset: Offset(0, 8))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Expanded(
            child: AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    key: artKey,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF3A3424)),
                    clipBehavior: Clip.antiAlias,
                    child: LotArt(item: item, category: category, mystery: mystery, radius: 999, rating: false),
                  ),
                  // Sporcu reytingi (gizemli üründe ipucu vermesin diye yok)
                  if (!mystery) Align(alignment: Alignment.bottomRight, child: RatingBadge(item, size: 17)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 18,
            child: FittedBox(
              child: Text(
                name,
                maxLines: 1,
                style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: Board.ink),
              ),
            ),
          ),
          if (!mystery && Rating.of(item) != null)
            SizedBox(
              height: 14,
              child: FittedBox(
                child: Text(
                  Rating.of(item)!.line,
                  style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xCCFFFFFF)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 20 küçük para bloğu: harcanan (sönük), kalan (oyuncu rengi/altın) ve bu
/// açık artırmada teklife ayrılmış geçici kısım (parlayan altın çerçeve).
class MoneyBlocks extends StatelessWidget {
  const MoneyBlocks({super.key, required this.total, required this.budget, required this.offer, required this.color});
  final int total;
  final int budget;
  final int offer;
  final Color color;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      const perRow = 10;
      const gap = 2.0;
      final rows = (total / perRow).ceil();
      final w = ((c.maxWidth - gap * (perRow - 1)) / perRow).clamp(2.0, 9.0);
      const h = 5.0;
      final fill = Color.lerp(Board.accentOf(color), Board.gold, 0.35)!;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var r = 0; r < rows; r++) ...[
            if (r > 0) const SizedBox(height: gap),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var k = r * perRow; k < min(total, (r + 1) * perRow); k++) ...[
                    if (k > r * perRow) const SizedBox(width: gap),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      width: w,
                      height: h,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(1.5),
                        color: k >= budget
                            ? const Color(0x14FFFFFF) // harcandı
                            : k >= budget - offer
                            ? Board
                                  .gold // teklife ayrıldı (geçici)
                            : fill,
                        boxShadow: k < budget && k >= budget - offer
                            ? const [BoxShadow(color: Color(0xAAD8B65C), blurRadius: 4)]
                            : null,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

/// Oyuncu bölgesi: ad, kalan bütçe, para blokları, kazanılan ürünlerin
/// fotoğrafları ve fiyatları, boş yuvalar.
class PlayerRegion extends StatelessWidget {
  const PlayerRegion({
    super.key,
    required this.name,
    required this.color,
    required this.budget,
    required this.offer,
    required this.items,
    required this.prices,
    required this.category,
    required this.slots,
    required this.active,
    required this.passed,
    required this.flash,
    required this.slotKey,
    required this.contentAlign,
    required this.reserve,
    this.hiddenPick,
    this.onTap,
    this.left = false,
    this.pulse = kAlwaysDismissedAnimation,
    this.slotOrder,
    this.character,
    this.poolRadius = 0,
    this.pitchPoolRadius = 0,
    this.poolKey,
    this.pitch,
    this.pack,
  });

  /// Hayvan kadrosu: özellik çubukları ve ekosistem puanı.
  final PackInfo? pack;

  /// Futbol kadrosu: mevkili mini saha (yoksa düz liste).
  final PitchInfo? pitch;

  /// Ortadaki havuzun yarıçapı: satırlar dairenin altında kalmasın diye
  /// her satırın iç kenarı dairenin girdiği kadar içeri çekilir.
  final double poolRadius;

  /// Saha düzeni için teklif dairesinin yarıçapı (her oyuncu sayısında).
  final double pitchPoolRadius;

  /// Havuz dairesinin anahtarı: verilirse sahadaki yuvalar dairenin
  /// gerçek konumuna göre dışa kaçar (iki oyuncuda daire sahaların arasında).
  final GlobalKey? poolKey;

  /// Oyuncunun karakteri (ad kısmının yanında).
  final EmuCharacter? character;

  /// Oyuncu odadan ayrıldı (online).
  final bool left;

  /// Sıra bu oyuncudayken fosforlu parıltının nabzı (0..1).
  final Animation<double> pulse;

  /// Yuva → seçim sırası (kadro dizilişi); verilmezse alınış sırası.
  final List<int>? slotOrder;

  final String name;
  final Color color;
  final int budget;
  final int offer;
  final List<Item> items;
  final List<int> prices;
  final Category category;
  final int slots;
  final bool active;
  final bool passed;

  /// Kazanma parlaması (0..1).
  final Animation<double> flash;
  final GlobalKey Function(int index) slotKey;

  /// İçeriğin yaslandığı dış köşe (havuzdan uzak taraf).
  final Alignment contentAlign;

  /// Havuzun örttüğü iç köşe payı (piksel).
  final EdgeInsets reserve;

  /// Uçuşu süren (henüz yerleşmemiş) seçim: gösterilmez.
  final int? hiddenPick;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // Ekip modunda renkler mat: doygunluğu ve parlaklığı düşük, neon yok.
    final accent = pitch != null ? _matte(Board.accentOf(color)) : Board.accentOf(color);
    final base = color.computeLuminance() < 0.03 ? const Color(0xFF26292C) : Color.lerp(color, Board.background, 0.52)!;
    // Fosforlu sıra vurgusu: oyuncu renginin parlak, nabız atan hâli.
    final neon = pitch != null ? accent : Color.lerp(accent, Colors.white, 0.18)!;
    final order = slotOrder ?? [for (var i = 0; i < slots; i++) i < items.length ? i : -1];
    Item? at(int i) => order[i] >= 0 && order[i] < items.length ? items[order[i]] : null;
    int? priceAt(int i) => order[i] >= 0 && order[i] < prices.length ? prices[order[i]] : null;
    bool hidden(int i) => hiddenPick != null && order[i] == hiddenPick;
    // Kartın çerçevesi: [on] sıra geçişi (0..1), nabız ve kazanma parlaması.
    // Yalnız bu kutu canlanır; içerik (tahta, yazılar) hiç yeniden kurulmaz.
    BoxDecoration frame(double on, double pulse, double flash) => BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: pitch != null
          ? _standsGradient(pitch!.arena, accent, flash)
          : LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.lerp(
                  Color.lerp(base, accent, 0.35 * on)!,
                  Colors.white,
                  0.06 + 0.12 * flash,
                )!.withValues(alpha: 0.88),
                Color.lerp(base, Colors.black, 0.18 - 0.1 * flash)!.withValues(alpha: 0.88),
              ],
            ),
      border: Border.all(
        color: Color.lerp(
          Color.lerp(accent.withValues(alpha: pitch != null ? 0.95 : 0.35), Colors.white, flash * 0.6),
          Color.lerp(neon, Colors.white, (pitch != null ? 0.08 : 0.25) * pulse + flash * 0.6),
          on,
        )!,
        width: ui.lerpDouble(pitch != null ? 2.4 : 1.2, 3, on)!,
      ),
      boxShadow: pitch != null
          ? const [BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 4))]
          : [
              BoxShadow(
                color: neon.withValues(alpha: ((0.55 + 0.35 * pulse) * on + 0.7 * flash).clamp(0.0, 1.0)),
                blurRadius: 16 + 16 * pulse * on + 18 * flash,
                spreadRadius: 1 + 3 * pulse * on,
              ),
              if (on > 0)
                BoxShadow(color: neon.withValues(alpha: (0.35 + 0.25 * pulse) * on), blurRadius: 4, spreadRadius: 0.5),
            ],
    );
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 260),
        opacity: left ? 0.4 : (passed ? 0.55 : 1),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: active ? 1 : 0),
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          builder: (_, on, content) => AnimatedBuilder(
            animation: Listenable.merge([pulse, flash]),
            builder: (_, content) => DecoratedBox(decoration: frame(on, pulse.value, flash.value), child: content),
            child: content,
          ),
          // Pay sabit 3: çerçeve kalınlığı sırayla değişse de iç alan hep aynı boyutta kalır.
          child: RepaintBoundary(child: Padding(padding: const EdgeInsets.all(3),
          child: Padding(
            // Sahalı kartta yalnızca dikey pay bırakılır: saha kartın tüm genişliğini
            // kullanır, ortadaki teklif dairesine yaklaşan yuvalar kendisi kaçar.
            padding: pitch != null
                ? (_tableArena(pitch!.arena)
                        // Sofra: örtü kartın kenarlarına her yanda eşit (~10) uzaklıkta.
                        ? const EdgeInsets.fromLTRB(0, 6, 0, 0)
                        : !pitch!.showChem
                            // Düz kutulu kategoriler: zemin kartın kenarlarına her yanda ~8.
                            ? const EdgeInsets.fromLTRB(4, 6, 4, 4)
                            : const EdgeInsets.fromLTRB(6, 8, 6, 6))
                    .add(EdgeInsets.only(top: reserve.top, bottom: reserve.bottom))
                : const EdgeInsets.fromLTRB(12, 10, 12, 10).add(reserve),
            child: LayoutBuilder(
              builder: (context, c) {
                // Başlık sabit yükseklikte: para sayacı (AnimatedValue) sayarken veya
                // sıra değişince başlık bir piksel bile oynarsa alttaki tahta her karede
                // yeniden yerleşip baştan çizilir (takılmanın ana sebebi).
                final avatar = min(c.maxHeight * 0.14, c.maxWidth * 0.14).clamp(18.0, 44.0);
                final header = SizedBox(height: character != null ? avatar + 9 : 22, child: Row(
                  children: [
                    if (character != null) ...[
                      // Oyuncunun karakteri: kartın kimliği, belirgin ve renkli halkalı.
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black.withValues(alpha: 0.25),
                          border: Border.all(
                            color: active ? neon : accent.withValues(alpha: 0.7),
                            width: active ? 2.5 : 1.5,
                          ),
                        ),
                        child: CharacterAvatar(
                          character!,
                          size: avatar,
                          aura: false,
                          // Küçük rozet: nefes için yeter; her kare bütün ekranı yeniden çizdirir.
                          fps: 15,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      // Ad hiçbir zaman "EM…" diye kesilmez; sığmazsa küçülür.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          name.toUpperCase(),
                          maxLines: 1,
                          style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: active ? neon : Color.lerp(accent, Colors.white, 0.45),
                          ),
                        ),
                      ),
                    ),
                    if (left)
                      Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: _tag(L('AYRILDI'), const Color(0xFFFF8A8A))))
                    else if (passed)
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Container(
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Board.mute),
                        ),
                        child: const Text(
                          'PAS',
                          style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                            color: Board.mute,
                          ),
                        ),
                      ),
                        ),
                      ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: c.maxWidth * 0.42),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: AnimatedValue(
                          coins(max(0, budget - offer)),
                          style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 15, fontWeight: FontWeight.w800, color: Board.ink),
                        ),
                      ),
                    ),
                  ],
                ));
                final top = contentAlign.y <= 0;
                final leftSide = contentAlign.x <= 0;
                final pi0 = pitch;
                final pitchView = pi0 == null
                    ? null
                    : Expanded(
                        child: LayoutBuilder(
                          // Saha kartın tamamını kaplar.
                          builder: (context, g) => Align(
                            alignment: Alignment.center,
                            child: SizedBox(
                              // Geniş kartlarda (3 kişilikte alttaki) saha basıklaşmasın: ortada, dik kalır.
                              // Saha kartın tüm alanını kaplar (3 kişide alttaki geniş kart dahil).
                              width: g.maxWidth,
                              height: g.maxHeight,
                              child: _PoolLocal(
                            poolKey: poolKey,
                            builder: (measured) => _MiniPitch(
                            size: Size(g.maxWidth, g.maxHeight),
                            info: pi0,
                            accent: accent,
                            items: [for (var i = 0; i < slots; i++) hidden(i) ? null : at(i)],
                            category: category,
                            slotKey: slotKey,
                            outerLeft: leftSide,
                            poolCenter: measured ?? (poolRadius <= 0 || reserve.horizontal > 0
                                ? null
                                : Offset(
                                    leftSide ? g.maxWidth + 19 : -19,
                                    top ? g.maxHeight + 12 + reserve.vertical - (g.maxHeight - g.maxHeight) / 2 : -(12 + reserve.vertical) - (g.maxHeight - g.maxHeight) / 2,
                                  )),
                            poolRadius: measured != null ? max(poolRadius, pitchPoolRadius) + 14 : poolRadius + 14,
                          ),
                          ),
                            ),
                          ),
                        ),
                      );
                // Kadro listesi: her satırda ad çizgisi ve sağda kare yuva.
                // Ürün alınınca çizginin yerine adı, kutuya fotoğrafı gelir.
                final grid = Expanded(
                  child: LayoutBuilder(
                    builder: (context, g) {
                      const gap = 3.0;
                      final row = ((g.maxHeight - gap * (slots - 1)) / slots).clamp(0.0, 50.0);
                      if (row < 10) return const SizedBox.shrink();
                      final line = Color.lerp(accent, Colors.white, 0.55)!.withValues(alpha: 0.35);
                      final total = slots * row + (slots - 1) * gap;
                      final top0 = top ? 0.0 : g.maxHeight - total;
                      // Daire merkezi: liste alanının iç köşesinin hemen dışında.
                      final cy = top ? g.maxHeight + 12 + reserve.vertical : -(12 + reserve.vertical);
                      final pr = poolRadius + 14;
                      double indent(int i) {
                        if (poolRadius <= 0 || reserve.horizontal > 0) return 0;
                        final dy = cy - (top0 + i * (row + gap) + row / 2);
                        final d2 = pr * pr - dy * dy;
                        if (d2 <= 0) return 0;
                        return max(0.0, sqrt(d2) - 19).clamp(0.0, g.maxWidth - row - 30);
                      }

                      return Align(
                        alignment: Alignment(0, contentAlign.y),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < slots; i++) ...[
                              if (i > 0) const SizedBox(height: gap),
                              SizedBox(
                                height: row,
                                child: Padding(
                                  padding: leftSide
                                      ? EdgeInsets.only(right: indent(i))
                                      : EdgeInsets.only(left: indent(i)),
                                  child: Row(
                                    textDirection: leftSide ? TextDirection.rtl : TextDirection.ltr,
                                    children: [
                                      Expanded(
                                        child: at(i) != null && !hidden(i)
                                            ? Row(
                                                children: [
                                                  Expanded(
                                                    // Hepsi aynı boyda; sığmayan ad "…" ile kısalır.
                                                    child: Text(
                                                      at(i)!.name,
                                                      maxLines: 1,
                                                      softWrap: false,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                                                        fontSize: min(13.0, row * 0.42),
                                                        fontWeight: FontWeight.w800,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  ),
                                                  if (pack != null && row >= 15 && indent(i) < 24) ...[
                                                    const SizedBox(width: 4),
                                                    _RoleBadge(
                                                      text: at(i)!.role ?? at(i)!.tags.firstOrNull ?? '',
                                                      unique: uniqueRole(items, at(i)!),
                                                      size: min(9.5, row * 0.3),
                                                    ),
                                                  ],
                                                  if (priceAt(i) != null) ...[
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      coins(priceAt(i)!),
                                                      style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                                                        fontSize: min(10.5, row * 0.34),
                                                        fontWeight: FontWeight.w800,
                                                        color: Board.goldLight,
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              )
                                            : Align(
                                                alignment: Alignment.bottomCenter,
                                                child: Padding(
                                                  padding: EdgeInsets.only(bottom: row * 0.28),
                                                  child: SizedBox(
                                                    height: 1.5,
                                                    child: CustomPaint(
                                                      painter: _DashLinePainter(line),
                                                      size: Size.infinite,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                      ),
                                      const SizedBox(width: 10),
                                      CustomPaint(
                                        key: slotKey(i),
                                        foregroundPainter: at(i) != null && !hidden(i)
                                            ? null
                                            : DashedSlotPainter(color: line),
                                        child: SizedBox.square(
                                          dimension: row,
                                          child: at(i) != null && !hidden(i)
                                              ? KeyedSubtree(
                                                  key: ValueKey(at(i)!.id),
                                                  child: DecoratedBox(
                                                    position: DecorationPosition.foreground,
                                                    decoration: BoxDecoration(
                                                      borderRadius: BorderRadius.circular(8),
                                                      border: Border.all(
                                                        color: accent.withValues(alpha: 0.85),
                                                        width: 1.5,
                                                      ),
                                                    ),
                                                    child: LotArt(
                                                      item: at(i),
                                                      category: category,
                                                      mystery: false,
                                                      compact: true,
                                                      radius: 8,
                                                    ),
                                                  ),
                                                )
                                              : null,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                );
                final info = <Widget>[
                  header,
                  if (pi0 != null && pack == null) ...[
                    const SizedBox(height: 4),
                    _PitchStats(info: pi0, alignLeft: leftSide),
                  ],
                  if (pack != null) ...[const SizedBox(height: 4), _PackStats(info: pack!, alignLeft: leftSide)],
                ];
                final body = pitchView ?? grid;
                return Column(
                  crossAxisAlignment: leftSide ? CrossAxisAlignment.start : CrossAxisAlignment.end,
                  children: top
                      ? [...info, const SizedBox(height: 6), body]
                      : [body, const SizedBox(height: 6), ...info],
                );
              },
            ),
          ),
          )),
        ),
      ),
    );
  }
}

Widget _tag(String text, Color color) => Container(
  margin: const EdgeInsets.only(right: 6),
  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(6),
    border: Border.all(color: color),
  ),
  child: Text(
    text,
    style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 0.8, color: color),
  ),
);

/// Ad yerine geçen kesik çizgi.
class _DashLinePainter extends CustomPainter {
  _DashLinePainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = size.height
      ..strokeCap = StrokeCap.round;
    // Her satırda tam 4 çizgi: genişlik ne olursa olsun düzenli.
    const n = 4;
    final unit = size.width / (n + (n - 1) * 0.6);
    for (var k = 0; k < n; k++) {
      final x = k * unit * 1.6;
      canvas.drawLine(Offset(x, size.height / 2), Offset(x + unit, size.height / 2), p);
    }
  }

  @override
  bool shouldRepaint(_DashLinePainter o) => o.color != color;
}

/// Boş ürün yuvasının çerçevesi.
class DashedSlotPainter extends CustomPainter {
  DashedSlotPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Sade boş yuva: hafif dolgu ve ince düz çerçeve (kesik çizgi kalabalığı yok).
    final rr = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.75),
      Radius.circular(min(10, size.shortestSide * 0.22)),
    );
    canvas.drawRRect(rr, Paint()..color = color.withValues(alpha: color.a * 0.18));
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = color.withValues(alpha: color.a * 0.45),
    );
  }

  @override
  bool shouldRepaint(DashedSlotPainter o) => o.color != color;
}

/// Oyuncu bölgelerinin birleşim noktasındaki ortak açık artırma havuzu.
class AuctionPool extends StatelessWidget {
  const AuctionPool({
    super.key,
    required this.size,
    required this.amount,
    required this.leader,
    required this.leaderColor,
    required this.celebrate,
    required this.coinKey,
    this.sectors = const [],
    this.turnColor,
  });

  /// Sırası gelen oyuncunun rengi: ışık halkası onun renginde yanar.
  final Color? turnColor;

  /// Masa ortası oyuncu sayısı kadar dilime bölünür; her dilim o oyuncunun
  /// bölgesine bakar ve onun renginde olur. Açı radyandır.
  final List<({double angle, Color color})> sectors;

  final double size;
  final int amount;
  final String? leader;
  final Color? leaderColor;

  /// Kazanma animasyonu (0..1).
  final double celebrate;
  final Key coinKey;

  @override
  Widget build(BuildContext context) {
    final glowOf = turnColor ?? leaderColor;
    final ring = glowOf == null ? Board.gold : Board.accentOf(glowOf);
    final s = size;
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: ring),
      duration: const Duration(milliseconds: 450),
      builder: (_, c, _) {
        final rc = c ?? Board.gold;
        return SizedBox.square(
          dimension: s,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Işık halkası (teklif sahibinin renginde).
              Container(
                width: s,
                height: s,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Board.background,
                  boxShadow: [
                    BoxShadow(
                      color: rc.withValues(alpha: 0.55 + 0.4 * celebrate),
                      blurRadius: 18 + 26 * celebrate,
                      spreadRadius: 1 + 6 * celebrate,
                    ),
                  ],
                ),
              ),
              Container(
                width: s - 10,
                height: s - 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(colors: [Color(0xFF283028), Color(0xFF161A16)]),
                  border: Border.all(color: Color.lerp(Board.gold, rc, 0.55)!, width: 3),
                ),
              ),
              // Takozun ceviz gövdesi ve pirinç halkası; dilimler ahşabın üstünde renk verir.
              SizedBox.square(dimension: s, child: CustomPaint(painter: TakozPainter())),
              if (sectors.length > 1)
                Opacity(
                  opacity: 0.72,
                  child: SizedBox.square(
                    dimension: s * 0.745,
                    child: CustomPaint(painter: PoolSectorPainter(sectors)),
                  ),
                ),
              // Paraların indiği alan: tüm havuz; paralar sahibinin dilimine iner.
              SizedBox.square(key: coinKey, dimension: s),
              Transform.scale(
                scale: 1 + 0.12 * sin(celebrate * pi),
                // Paralar çevrede, kendi dilimlerinde; ortada yalnız tutar ve isim.
                child: Container(
                  width: s * (s < 105 ? 0.36 : 0.42),
                  padding: EdgeInsets.only(top: s * 0.06),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (celebrate > 0)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            L('SATILDI'),
                            style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 8.5, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: Board.goldLight),
                          ),
                        ),
                      SizedBox(
                        height: s * 0.17,
                        child: FittedBox(
                          child: AnimatedValue(
                            amount > 0 ? coins(amount) : '—',
                            style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                              fontSize: 40,
                              fontWeight: FontWeight.w900,
                              height: 1.05,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          leader?.toUpperCase() ?? L('TEKLİF BEKLENİYOR'),
                          style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                            fontSize: 9,
                            height: 1.1,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: leader != null ? Color.lerp(rc, Colors.white, 0.35) : Board.mute,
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
  }
}

/// Oyuncu yönlerinden ([angles]) dilimlerin orta açıları, aynı sırayla.
/// Dilimler eşittir (360/n) ve oyuncu yönlerine en iyi oturacak açıyla
/// döndürülür. Paralar da bu açıya konur: herkesin parası kendi diliminde.
List<double> poolSectorAngles(List<double> angles) {
  final n = angles.length;
  final order = [for (var i = 0; i < n; i++) i]..sort((a, b) => angles[a].compareTo(angles[b]));
  final step = 2 * pi / n;
  var sx = 0.0, sy = 0.0;
  for (var k = 0; k < n; k++) {
    final d = angles[order[k]] - k * step;
    sx += cos(d);
    sy += sin(d);
  }
  final base = atan2(sy, sx);
  final out = List<double>.filled(n, 0);
  for (var k = 0; k < n; k++) {
    out[order[k]] = base + k * step;
  }
  return out;
}

/// Havuz dilimleri: her oyuncuya eşit dilim, oyuncunun yönüne bakar.
class PoolSectorPainter extends CustomPainter {
  PoolSectorPainter(this.sectors);
  final List<({double angle, Color color})> sectors;

  @override
  void paint(Canvas canvas, Size size) {
    final list = [...sectors]..sort((a, b) => a.angle.compareTo(b.angle));
    final n = list.length;
    final rect = Offset.zero & size;
    final c = rect.center;
    final r = size.width / 2;
    final step = 2 * pi / n;
    final mid = poolSectorAngles([for (final s in list) s.angle]);
    for (var k = 0; k < n; k++) {
      final start = mid[k] - step / 2;
      final end = start + step;
      final col = Board.accentOf(list[k].color);
      canvas.drawArc(
        rect,
        start,
        end - start,
        true,
        Paint()
          ..shader = RadialGradient(colors: [col.withValues(alpha: 0.10), col.withValues(alpha: 0.34)])
              .createShader(rect),
      );
      canvas.drawLine(
        c,
        c + Offset(cos(start), sin(start)) * r,
        Paint()
          ..color = const Color(0x55FFFFFF)
          ..strokeWidth = 1.2,
      );
    }
  }

  @override
  bool shouldRepaint(PoolSectorPainter old) =>
      old.sectors.length != sectors.length ||
      [for (var i = 0; i < sectors.length; i++) old.sectors[i].angle != sectors[i].angle || old.sectors[i].color != sectors[i].color].any((x) => x);
}

/// Masada biriken paraların gittiği kasa: açık artırması kapanan paralar
/// buraya girer ve orada kalır.
class TreasuryBox extends StatelessWidget {
  const TreasuryBox({super.key, required this.total, this.boxKey});
  final int total;
  final Key? boxKey;

  @override
  Widget build(BuildContext context) => Container(
    height: 30,
    padding: const EdgeInsets.symmetric(horizontal: 8),
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [Color(0xFF5A3F14), Color(0xFF2E200A)]),
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: Board.gold.withValues(alpha: 0.7), width: 1.2),
      boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 3))],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          key: boxKey,
          width: 18,
          height: 18,
          child: const PixelIcon(Icons.inventory_2_rounded, size: 18, color: Board.goldLight),
        ),
        const SizedBox(width: 6),
        Text(
          L('HARCANAN'),
          style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
            color: Board.goldLight.withValues(alpha: 0.85),
          ),
        ),
        const SizedBox(width: 6),
        AnimatedValue(
          '$total',
          style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white),
        ),
      ],
    ),
  );
}

/// Oyuncu sayısına göre bölge yerleşimi (2: iki dikey, 3: üstte iki altta
/// geniş, 4: 2x2). Dönen dikdörtgenler [area] içindedir; havuz merkezdedir.
List<Rect> regionRects(Size area, int n, {double gap = 10}) {
  final w = area.width, h = area.height;
  final hw = (w - gap) / 2, hh = (h - gap) / 2;
  switch (n) {
    case 2:
      return [Rect.fromLTWH(0, 0, hw, h), Rect.fromLTWH(hw + gap, 0, hw, h)];
    case 3:
      return [Rect.fromLTWH(0, 0, hw, hh), Rect.fromLTWH(hw + gap, 0, hw, hh), Rect.fromLTWH(0, hh + gap, w, hh)];
    default:
      return [
        Rect.fromLTWH(0, 0, hw, hh),
        Rect.fromLTWH(hw + gap, 0, hw, hh),
        Rect.fromLTWH(0, hh + gap, hw, hh),
        Rect.fromLTWH(hw + gap, hh + gap, hw, hh),
      ];
  }
}

/// Bölge içeriğinin yaslanacağı dış köşe.
Alignment regionAlign(int n, int i) => switch ((n, i)) {
  (2, 0) => Alignment.topLeft,
  (2, _) => Alignment.topRight,
  (3, 2) => Alignment.bottomLeft,
  (_, 0) => Alignment.topLeft,
  (_, 1) => Alignment.topRight,
  (_, 2) => Alignment.bottomLeft,
  _ => Alignment.bottomRight,
};

/// Altın para ikonu (küçük).
class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, this.size = 16, this.color = Board.gold});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => EmuCoin(color: color, size: size, label: false);
}

/// Maç başı 3-2-1 geri sayımı: EMU parası üzerinde büyük rakam, sonra BAŞLA.
class StartCountdown extends StatelessWidget {
  const StartCountdown({super.key, required this.value});
  final int value;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ColoredBox(
      color: const Color(0xB3000000),
      child: Center(
        child: TweenAnimationBuilder<double>(
          key: ValueKey(value),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutBack,
          builder: (_, v, child) => Opacity(
            opacity: v.clamp(0.0, 1.0),
            child: Transform.scale(scale: 0.4 + 0.6 * v, child: child),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value > 0 ? L('MAÇ BAŞLIYOR') : L('HAZIR OL'),
                style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 3,
                  color: Board.goldLight,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox.square(
                dimension: 170,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const EmuCoin(color: Board.gold, size: 170, label: false, glyph: false),
                    // Paranın yüzü 170'lik karenin tam ortasında; yazı da oraya.
                    Center(
                      child: value > 0
                          ? PixelText('$value', height: 80, ramp: rampCream)
                          : SizedBox(
                              width: 112,
                              child: FittedBox(child: PixelText(L('BAŞLA!'), height: 40, ramp: rampCream)),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Havuzun çevresinde azalan süre halkası. Süre azaldıkça saat tıkırdar,
/// son saniyede halka kırmızıya döner ve nabız gibi atar.
class PoolTimer extends StatefulWidget {
  const PoolTimer({
    super.key,
    required this.table,
    required this.size,
    required this.color,
    required this.child,
    this.onTick,
  });
  final BidTable table;
  final double size;
  final Color color;
  final Widget child;

  /// Tıkırtı anı; urgent = son saniye.
  final void Function(bool urgent)? onTick;

  @override
  State<PoolTimer> createState() => _PoolTimerState();
}

class _PoolTimerState extends State<PoolTimer> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) => _frame());
  // Kalan süre eşikleri (sn): giderek sıklaşan tıkırtı.
  static const _marks = [2.0, 1.5, 1.0, 0.75, 0.5, 0.25];
  int _epoch = -1;
  int _next = 0;

  @override
  void initState() {
    super.initState();
    widget.table.addListener(_sync);
    _sync();
  }

  void _sync() {
    if (widget.table.timing) {
      if (!_ticker.isActive) _ticker.start();
    } else if (_ticker.isActive) {
      _ticker.stop();
    }
    if (mounted) setState(() {});
  }

  void _frame() {
    final t = widget.table;
    if (t.epoch != _epoch) {
      _epoch = t.epoch;
      _next = 0;
    }
    final r = t.remaining;
    if (r != null && t.timing && !t.paused) {
      final secs = r.inMilliseconds / 1000;
      while (_next < _marks.length && secs <= _marks[_next]) {
        // Kaçırılan eşikler (ör. yeni başlayan kısa süre) sessizce atlanır; yalnızca sonuncusu çalar.
        final last = _next + 1 >= _marks.length || secs > _marks[_next + 1];
        if (last) widget.onTick?.call(_marks[_next] <= 1.0);
        _next++;
      }
    }
    setState(() {});
  }

  @override
  void dispose() {
    widget.table.removeListener(_sync);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.table;
    final r = t.remaining;
    final span = t.span.inMilliseconds;
    final frac = r == null || span == 0 || !t.timing ? null : (r.inMilliseconds / span).clamp(0.0, 1.0);
    final secs = r == null ? 99.0 : r.inMilliseconds / 1000;
    final urgent = frac != null && secs < 1.0;
    final pulse = urgent ? 1 + 0.035 * sin(DateTime.now().millisecondsSinceEpoch / 55) : 1.0;
    final ring = widget.size + 16;
    // Halka her karede çizilir: kendi katmanında, ekranın geri kalanı yeniden çizilmesin.
    return RepaintBoundary(child: SizedBox.square(
      dimension: ring,
      child: Transform.scale(
        scale: pulse,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Sayaç her karede döner; havuz ve kartlar ayrı katmanda kalsın, yeniden çizilmesin.
            RepaintBoundary(child: widget.child),
            IgnorePointer(
              child: SizedBox.square(
                dimension: ring,
                child: CustomPaint(
                  painter: _TimerRingPainter(
                    frac: frac,
                    color: urgent ? const Color(0xFFFF4D4F) : (secs < 2 ? const Color(0xFFFFB648) : widget.color),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ));
  }
}

class _TimerRingPainter extends CustomPainter {
  _TimerRingPainter({required this.frac, required this.color});
  final double? frac;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 3;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0x1FFFFFFF),
    );
    final f = frac;
    if (f == null || f <= 0) return;
    final rect = Rect.fromCircle(center: c, radius: r);
    // Parıltı: bulanıklık filtresi yerine iç içe saydam çizgiler (halka her karede çizilir).
    for (final (w, a) in const [(18.0, 0.03), (15.5, 0.04), (13.0, 0.05), (10.5, 0.07), (8.0, 0.12)]) {
      canvas.drawArc(
        rect,
        -pi / 2,
        2 * pi * f,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: a),
      );
    }
    canvas.drawArc(
      rect,
      -pi / 2,
      2 * pi * f,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
    // Uçtaki parlak nokta.
    final a = -pi / 2 + 2 * pi * f;
    canvas.drawCircle(c + Offset(cos(a), sin(a)) * r, 4.2, Paint()..color = Color.lerp(color, Colors.white, 0.6)!);
  }

  @override
  bool shouldRepaint(_TimerRingPainter o) => o.frac != frac || o.color != color;
}

const _boardRoles = {'GK', 'CB', 'FB', 'DM', 'CM', 'AM', 'W', 'FW'};

/// Mevki rozetinin rengi: kaleci sarı, defans mavi, orta saha yeşil, forvet kırmızı.
Color _posColor(String role) => switch (role) {
  'GK' => const Color(0xFFC9931E),
  'CB' || 'FB' => const Color(0xFF2F6FD0),
  'FW' => const Color(0xFFD0453A),
  _ => const Color(0xFF2E9A55),
};

/// Ürün sahnesi: büyük görsel ve ad, yatay geniş kart.
class ProductStage extends StatelessWidget {
  const ProductStage({
    super.key,
    required this.item,
    required this.category,
    required this.mystery,
    required this.lot,
    required this.total,
    this.hint,
    this.artKey,
  });
  final Item? item;
  final Category category;
  final bool mystery;
  final int lot, total;
  final String? hint;
  final Key? artKey;

  @override
  Widget build(BuildContext context) {
    final name = mystery ? L('GİZEMLİ ÜRÜN') : (item?.name ?? '');
    final role = item?.role;
    final pos = !mystery && role != null && _boardRoles.contains(role) ? roleLabel(role) : null;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2A3329), Color(0xFF171C17)],
        ),
        border: Border.all(color: const Color(0x50D8B65C)),
        boxShadow: const [BoxShadow(color: Color(0x90000000), blurRadius: 24, offset: Offset(0, 10))],
      ),
      child: Row(
        children: [
          AspectRatio(
            // Duvardaki tablo gibi: fotoğraf yaldızlı çerçevede.
            aspectRatio: 0.82,
            child: YaldizCerceve(
              kalinlik: 11,
              child: Container(
                key: artKey,
                decoration: const BoxDecoration(
                  color: Color(0xFF3A3424),
                  boxShadow: [BoxShadow(color: Color(0x80000000), blurRadius: 12, offset: Offset(0, 5))],
                ),
                padding: const EdgeInsets.all(6),
                child: LotArt(item: item, category: category, mystery: mystery, radius: 0),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Lf('ÜRÜN {0} / {1}', {'0': lot, '1': total}),
                  style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2,
                    color: Board.gold,
                  ),
                ),
                const SizedBox(height: 4),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      name.toUpperCase(),
                      maxLines: 2,
                      style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                        fontSize: 22,
                        height: 1.1,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                if (pos != null) ...[
                  // Futbolcunun mevkisi ve kısa tanıtımı: oyuncuları tanımayan da kadrosunu kurabilsin.
                  Row(
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: _posColor(item!.role!), borderRadius: BorderRadius.circular(6)),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              pos.toUpperCase(),
                              maxLines: 1,
                              style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1, color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  // Küçük ekranda tanıtım satırı gösterilmez (kart taşmasın).
                  if (item!.description.isNotEmpty && MediaQuery.sizeOf(context).height >= 700) ...[
                    const SizedBox(height: 3),
                    Flexible(
                      child: Text(
                        item!.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 11.5, height: 1.2, fontWeight: FontWeight.w600, color: Board.mute),
                      ),
                    ),
                  ],
                ] else if (mystery && hint != null)
                  // Gizemli modda ipucu doğrudan kartta yazar.
                  Flexible(
                    child: Text(
                      hint!,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 13, height: 1.25, fontWeight: FontWeight.w700, color: Board.goldLight),
                    ),
                  )
                else
                  Text(
                    mystery ? (hint == null ? L('İpucu için dokun') : L('İpucunu görmek için dokun')) : category.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 12, fontWeight: FontWeight.w600, color: Board.mute),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "SATILDI" mührü: büyükten küçülerek masaya vurulur.
class SoldStamp extends StatelessWidget {
  const SoldStamp({super.key, required this.t, required this.color});

  /// Animasyon (0..1).
  final double t;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final hit = (t / 0.07).clamp(0.0, 1.0);
    final scale =
        2.4 - 1.4 * Curves.easeIn.transform(hit) + (hit >= 1 ? 0.06 * sin(min(1, (t - 0.07) / 0.12) * pi) : 0);
    final fade = t > 0.8 ? (1 - (t - 0.8) / 0.2) : 1.0;
    return Opacity(
      opacity: (hit * fade).clamp(0.0, 1.0),
      child: Transform.rotate(
        angle: -0.18,
        child: Transform.scale(
          scale: scale,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              border: Border.all(color: color, width: 4),
              borderRadius: BorderRadius.circular(10),
              color: const Color(0xCC120E0E),
            ),
            child: Text(
              L('SATILDI'),
              style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 4, color: color, height: 1.1),
            ),
          ),
        ),
      ),
    );
  }
}

/// Masa zemini: koyu yeşil keçe, üstten salon ışığı, kenarlarda gölge ve
/// ince doku.
class FeltBackdrop extends StatelessWidget {
  const FeltBackdrop({super.key});
  @override
  Widget build(BuildContext context) => const BakedPaint(painter: _FeltPainter());
}

class _FeltPainter extends CustomPainter {
  const _FeltPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = Board.background);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.15),
          radius: 0.95,
          colors: [Color(0xFF1F2A1F), Color(0xFF141A14), Color(0x00000000)],
          stops: [0, 0.55, 1],
        ).createShader(rect),
    );
    // Keçe dokusu: sabit tohumlu ince noktalar.
    final rnd = Random(7);
    final light = Paint()..color = const Color(0x0AFFFFFF);
    final dark = Paint()..color = const Color(0x14000000);
    final n = (size.width * size.height / 90).round();
    for (var i = 0; i < n; i++) {
      final o = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      canvas.drawRect(Rect.fromLTWH(o.dx, o.dy, 1, 1), i.isEven ? light : dark);
    }
    // Kenar gölgesi.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          radius: 1.0,
          colors: [Color(0x00000000), Color(0x8C000000)],
          stops: [0.6, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_FeltPainter o) => false;
}

/// Kategoriye göre masa zemini: saha, savan, uzay, okyanus, şehir, krallık...; diğerleri keçe.
/// Kartlar okunur kalsın diye koyu ve sade çizilir. [focus] havuzun merkezi.
class ThemedBackdrop extends StatelessWidget {
  const ThemedBackdrop({super.key, required this.arena, this.focus});
  final String arena;
  final Offset? focus;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      _sahne,
      // Her kategori aynı ceviz müzayede masasının üstünde oynanır.
      MasaZemin(cuha: _cuha),
    ],
  );

  /// Kendi sahnesi olmayan kategorilerde masanın yeşil çuhası görünür.
  bool get _cuha => _sahne is FeltBackdrop;

  Widget get _sahne => switch (arena) {
    'pitch' || 'tournament' => BakedPaint(painter: _PitchPainter(focus)),
    'wild' => const BakedPaint(painter: _SavannaPainter()),
    'space' ||
    'ocean' ||
    'sky' ||
    'city' ||
    'kingdom' ||
    'realm' ||
    'haunted' ||
    'garage' ||
    'stage' ||
    'map' ||
    'table' ||
    'dessert' => BakedPaint(painter: _ArenaPainter(arena)),
    _ => const FeltBackdrop(),
  };
}

void _vignette(Canvas canvas, Rect rect, [double a = 0.6]) {
  canvas.drawRect(
    rect,
    Paint()
      ..shader = RadialGradient(
        radius: 1.0,
        colors: [const Color(0x00000000), Color.fromRGBO(0, 0, 0, a)],
        stops: const [0.55, 1],
      ).createShader(rect),
  );
}

class _PitchPainter extends CustomPainter {
  const _PitchPainter(this.focus);
  final Offset? focus;

  /// Futbol zemini: saha çizimi yok; sade, koyu yeşil ve üstten yumuşak ışık.
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF122619), Color(0xFF0E1E14), Color(0xFF09120C)],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.3),
          radius: 0.9,
          colors: [Color(0x1A66FF99), Color(0x00000000)],
        ).createShader(rect),
    );
    _vignette(canvas, rect, 0.7);
  }

  @override
  bool shouldRepaint(_PitchPainter o) => false;
}

class _SavannaPainter extends CustomPainter {
  const _SavannaPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // Gün batımı gökyüzünden toprağa.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2B1A12), Color(0xFF3A2414), Color(0xFF1E2412), Color(0xFF141A0E)],
          stops: [0, 0.22, 0.55, 1],
        ).createShader(rect),
    );
    // Batan güneş: başlığın yanında, görünen üst boşlukta.
    final sun = Offset(size.width * 0.84, size.height * 0.05);
    canvas.drawCircle(
      sun,
      size.width * 0.45,
      Paint()
        ..shader = RadialGradient(colors: const [Color(0x55FFA040), Color(0x00FFA040)])
            .createShader(Rect.fromCircle(center: sun, radius: size.width * 0.45)),
    );
    canvas.drawCircle(sun, size.width * 0.07, Paint()..color = const Color(0x88FFB35C));
    // Ufuk: alt kısımda, butonların arkasında tepe silüeti ve akasyalar.
    final hy = size.height * 0.86;
    final hills = Path()..moveTo(0, hy);
    for (var x = 0.0; x <= size.width; x += 8) {
      hills.lineTo(x, hy - size.height * (0.012 * sin(x / 37) + 0.008 * sin(x / 13) + 0.01));
    }
    hills
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(hills, Paint()..color = const Color(0xAA0E0A06));
    void acacia(Offset base, double s) {
      final p = Paint()..color = const Color(0xEE0E0A06);
      canvas.drawRect(Rect.fromCenter(center: base - Offset(0, s * 0.45), width: s * 0.07, height: s * 0.9), p);
      canvas.drawLine(base - Offset(0, s * 0.6), base - Offset(s * 0.28, s * 0.9), p..strokeWidth = s * 0.05);
      canvas.drawLine(base - Offset(0, s * 0.55), base - Offset(-s * 0.3, s * 0.88), p);
      canvas.drawOval(Rect.fromCenter(center: base - Offset(0, s * 0.98), width: s * 1.5, height: s * 0.28), p);
      canvas.drawOval(Rect.fromCenter(center: base - Offset(s * 0.3, s * 1.06), width: s * 0.8, height: s * 0.2), p);
    }

    acacia(Offset(size.width * 0.1, hy), size.width * 0.17);
    acacia(Offset(size.width * 0.93, hy - 2), size.width * 0.13);
    // Çimen tutamları (sabit tohum).
    final rnd = Random(11);
    final grass = Paint()
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 260; i++) {
      final x = rnd.nextDouble() * size.width;
      final y = size.height * (0.24 + 0.76 * rnd.nextDouble());
      final h = 4 + rnd.nextDouble() * 7 * (y / size.height);
      grass.color = Color.lerp(const Color(0x40C8A860), const Color(0x4090B060), rnd.nextDouble())!;
      canvas.drawLine(Offset(x, y), Offset(x - 2, y - h), grass);
      canvas.drawLine(Offset(x, y), Offset(x + 2, y - h * 0.8), grass);
    }
    // Pati izleri, alt köşede.
    final paw = Paint()..color = const Color(0x18E8D2A0);
    for (var k = 0; k < 4; k++) {
      final o = Offset(size.width * (0.08 + 0.07 * k), size.height * (0.93 - 0.035 * k));
      canvas.drawOval(Rect.fromCenter(center: o, width: 9, height: 7), paw);
      for (var t = -1; t <= 1; t++) {
        canvas.drawCircle(o + Offset(t * 4.5, -6 - (t == 0 ? 1.5 : 0)), 2, paw);
      }
    }
    _vignette(canvas, rect, 0.65);
  }

  @override
  bool shouldRepaint(_SavannaPainter o) => false;
}

/// Hayvan kadrosu için hesaplanmış bilgi: takım özellikleri ve ekosistem.
class PackInfo {
  const PackInfo({required this.stats, required this.eco, this.label = 'EKO'});
  final List<({String label, double value})> stats;
  final double eco;
  final String label;
}

/// Türün takımda tek olup olmadığını gösteren küçük rozet.
class _RoleBadge extends StatelessWidget {
  const _RoleBadge({required this.text, required this.unique, required this.size});
  final String text;
  final bool unique;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox.shrink();
    final c = unique ? const Color(0xFF4ADE80) : const Color(0xFFFACC15);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: c.withValues(alpha: 0.6), width: 0.8),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: size, fontWeight: FontWeight.w900, letterSpacing: 0.4, color: c),
      ),
    );
  }
}

/// Ölçüt adının kısa hâli: "En yüksek hız" → "HIZ", "Zekâ ve taktik" → "ZEKÂ".
String _shortLabel(String label) {
  final w = label.split(' ').where((x) => x.length > 2 && x.toLowerCase() != 'yüksek').toList();
  final pick = w.isEmpty ? label : (label.toLowerCase().startsWith('en ') ? w.last : w.first);
  return pick.toUpperCase();
}

/// Üç özellik çubuğu (takım ortalaması) ve EKO puanı.
class _PackStats extends StatelessWidget {
  const _PackStats({required this.info, required this.alignLeft});
  final PackInfo info;
  final bool alignLeft;

  @override
  Widget build(BuildContext context) {
    Widget bar(String label, double v) => Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${_shortLabel(label)} ${v.toStringAsFixed(1)}',
            style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 9.5, fontWeight: FontWeight.w900, letterSpacing: 0.5, color: Board.mute),
          ),
          const SizedBox(height: 2),
          Container(
            width: 58,
            height: 5,
            decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(2)),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: (v / 10).clamp(0.0, 1.0),
              child: Container(
                decoration: BoxDecoration(color: Board.goldLight, borderRadius: BorderRadius.circular(2)),
              ),
            ),
          ),
        ],
      ),
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignLeft ? Alignment.centerLeft : Alignment.centerRight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final st in info.stats) bar(st.label, st.value),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(6)),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${info.label} ',
                    style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, color: Board.mute),
                  ),
                  TextSpan(
                    text: info.eco.toStringAsFixed(1),
                    style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, color: _fitColor(info.eco / 10)),
                  ),
                ],
              ),
              style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.6),
            ),
          ),
        ],
      ),
    );
  }
}

/// Mini saha için hesaplanmış kadro bilgisi.
class PitchInfo {
  const PitchInfo({
    this.arena = 'pitch',
    required this.fits,
    required this.links,
    required this.power,
    required this.chem,
    required this.positions,
    required this.short,
    required this.pairs,
    required this.formation,
    this.onSwap,
    this.onFormation,
    this.showChem = true,
  });

  /// Uyum (kimya) gösterilsin mi? Spor dışı kategorilerde gizli.
  final bool showChem;

  /// Mini alanın teması (kategori arenası; futbolda 'pitch').
  final String arena;

  /// Dizilişin yuva yerleri (0..1), kısaltmaları, bağ çiftleri ve adı ("1-2-1").
  final List<(double, double)> positions;
  final List<String> short;
  final List<(int, int)> pairs;
  final String formation;

  /// Dizilişe dokununca (yalnızca kendi kadron) seçim penceresi.
  final VoidCallback? onFormation;

  /// Yuva başına mevki uyumu (boşsa null).
  final List<double?> fits;

  /// [kLinks] sırasıyla bağ gücü (boşsa null).
  final List<double?> links;
  final int power;
  final double chem;

  /// Basılı tutup sürükleyerek iki yuvayı değiştirir (yalnızca kendi kadron).
  final void Function(int a, int b)? onSwap;
}

/// Uyum aranmayan kategorilerde yuvalar: üstte 2, ortada 2, altta 1 kutu.
const kGridSlots = [(0.22, 0.0), (0.78, 0.0), (0.22, 0.5), (0.78, 0.5), (0.5, 1.0)];

Color _fitColor(double v) =>
    v >= 0.85 ? const Color(0xFF4ADE80) : (v >= 0.6 ? const Color(0xFFFACC15) : const Color(0xFFF87171));

class _PitchStats extends StatelessWidget {
  const _PitchStats({required this.info, required this.alignLeft});
  final PitchInfo info;
  final bool alignLeft;

  @override
  Widget build(BuildContext context) {
    Widget chip(String k, String v, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(6)),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$k ',
              style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, color: Board.mute),
            ),
            TextSpan(
              text: v,
              style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, color: c),
            ),
          ],
        ),
        style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.6),
      ),
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignLeft ? Alignment.centerLeft : Alignment.centerRight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: info.onFormation,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0x33000000),
                borderRadius: BorderRadius.circular(6),
                border: info.onFormation == null ? null : Border.all(color: const Color(0x66FFFFFF)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    info.formation,
                    style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                      color: Colors.white,
                    ),
                  ),
                  if (info.onFormation != null) ...[
                    const SizedBox(width: 4),
                    const CustomPaint(size: Size(8, 5), painter: _PixelChevron(Colors.white)),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          chip(L('GÜÇ'), '${info.power}', Colors.white),
          if (info.showChem) ...[
            const SizedBox(width: 6),
            chip(L('KİMYA'), info.chem.toStringAsFixed(1), _fitColor(info.chem / 10)),
          ],
        ],
      ),
    );
  }
}

class _MiniPitch extends StatelessWidget {
  const _MiniPitch({
    required this.size,
    required this.info,
    required this.accent,
    required this.items,
    required this.category,
    required this.slotKey,
    required this.outerLeft,
    required this.poolCenter,
    required this.poolRadius,
  });
  final Size size;
  final PitchInfo info;
  final Color accent;
  final List<Item?> items;
  final Category category;
  final GlobalKey Function(int) slotKey;
  final bool outerLeft;
  final Offset? poolCenter;
  final double poolRadius;

  @override
  Widget build(BuildContext context) {
    final w = size.width, h = size.height;
    if (w < 60 || h < 60) return const SizedBox.shrink();
    // Daire sahanın üst/alt kenarının ortasına giriyorsa (3 kişide alttaki saha)
    // yuvalar dairenin dışında kalan bantta dizilir; saha çizimi aynı kalır.
    // Geniş saha (3 kişide alttaki): diziliş yatay yerleşir, kaleci solda,
    // forvet sağda; yuvalar dairenin iki yanındaki tam boyu kullanır.
    final pv = poolCenter;
    // Sofra kutusu: 2-2-1 ile tek sıra (5 yan yana) arasından, ölçülen iç alana
    // göre tabağı daha büyük çıkan dizilim seçilir.
    final tbl = _tableArena(info.arena);
    // Düz kutulu (uyumsuz) kategorilerin hepsi kutunun ölçülen iç alanına göre dizilir.
    final fill = !info.showChem;
    final tIn = tbl ? 12.0 : (fill ? 8.0 : 0.0);
    final b221 = min((w - 2 * tIn) / 2.35, (h - 2 * tIn - 3 * 12 - 2 * 4) / 3);
    final bRow = min((w - 2 * tIn - 4 * 6) / 5, h - 2 * tIn - 12);
    final wide = fill ? bRow > b221 : w > h * 1.4;
    var y0 = 0.0, y1 = h;
    if (!wide && pv != null && poolRadius > 0 && (pv.dx - w / 2).abs() < w * 0.3) {
      if (pv.dy < h * 0.2) y0 = (pv.dy + poolRadius + 2).clamp(0.0, h * 0.45);
      if (pv.dy > h * 0.8) y1 = (pv.dy - poolRadius - 2).clamp(h * 0.55, h);
    }
    final hs = y1 - y0;
    // Yuvaların (tabak dahil) kalacağı iç pay: sofra zemininde örtünün kenarı
    // (zemin 4 + ahşap kenar 6) ve 2'lik nefes payı.
    final inset = tIn;
    // Uyum aranmayan kategoriler: normal moddaki gibi alt alta beş satır,
    // zemin arkada görünür.
    final grid = !info.showChem;
    var b = wide
        ? (grid ? ((h - 2 * 12) / 2.6).clamp(14.0, 46.0) : ((h - 2 * 12) / 3.4).clamp(14.0, 27.0))
        : grid
            // 2-2-1 blok kutunun ölçülen iç alanına sığar: çap = min(genişliğe
            // göre, yüksekliğe göre). Genişlik: 2 yuva + 0.35 aralık = 2.35b.
            // Yükseklik: 3 sıra (yuva + ad satırı) + 2 en az 4'lük aralık.
            ? min((w - 2 * inset) / 2.35, (hs - 2 * inset - 3 * 12 - 2 * 4) / 3).clamp(14.0, 96.0)
            : min(w * 0.145, (hs - 4 * 12) / 5.5).clamp(14.0, 27.0);
    const label = 12.0;
    // Yuva merkezleri; dairenin girdiği yerden dış kenara doğru kaçırılır.
    final centers = <Offset>[];
    final pc = poolCenter;
    final half0 = grid ? 0.55 : 0.5; // kutu ya da ad, hangisi genişse
    // Daire sahanın bir köşesindeyse (4 kişi, 3 kişide üsttekiler) dört köşenin
    // aynası da denetlenir: böylece bütün sahalar birebir aynı dizilir.
    final corner = !wide && pc != null && poolRadius > 0 &&
        (pc.dx - w / 2).abs() >= w * 0.3 && (pc.dy < h * 0.2 || pc.dy > h * 0.8);
    final circles = pc == null
        ? const <Offset>[]
        : corner
            ? [pc, Offset(w - pc.dx, pc.dy), Offset(pc.dx, h - pc.dy), Offset(w - pc.dx, h - pc.dy)]
            : [pc];
    bool clear(List<Offset> ps) => pc == null || poolRadius <= 0 || ps.every((o) {
          final half = b * half0;
          final r = Rect.fromLTRB(o.dx - half, o.dy - b / 2, o.dx + half, o.dy + b / 2 + label);
          return circles.every((c) {
            final nx = c.dx.clamp(r.left, r.right), ny = c.dy.clamp(r.top, r.bottom);
            return (Offset(nx, ny) - c).distance >= poolRadius + (grid ? 0 : 1);
          });
        });
    if (wide && grid) {
      // Sırayla 1-2-3-4-5, tek satır; dairenin altındaki bantta ortalı.
      // Daire yandaysa (2 kişi) ya da yoksa; üst/alt ortadaysa (3 kişide alttaki kart) eski dizilim.
      if (fill && (pc == null || (pc.dx - w / 2).abs() >= w * 0.3)) {
        // Sıra dikeyde ortalı; yatayda kutunun iç kenarından, daire
        // kutuya giriyorsa dairenin bittiği yerden başlar (tabak daireye girmez).
        var lo = inset, hi = w - inset;
        final y = h / 2 - label / 2;
        if (pc != null && poolRadius > 0) {
          // Rozetin gerçek yarıçapı (halkası dahil; [poolRadius] 6 fazla paylıdır).
          // Sıranın hizasında dairenin kapladığı yarı genişlik (en yakın nokta).
          final pr = poolRadius - 6;
          // Tabak + ad satırının dikey aralığı (tabağın alabileceği en büyük boyla).
          final bMax = h - 2 * inset - label;
          final top = y - bMax / 2, bot = y + bMax / 2 + label;
          final dy = pc.dy < top ? top - pc.dy : (pc.dy > bot ? pc.dy - bot : 0.0);
          final half = dy >= pr ? 0.0 : sqrt(pr * pr - dy * dy);
          if (pc.dx > w / 2) {
            hi = min(hi, pc.dx - half - 2);
          } else {
            lo = max(lo, pc.dx + half + 2);
          }
        }
        b = min((hi - lo - 4 * 6) / 5, h - 2 * inset - label).clamp(14.0, 96.0);
        final step = (hi - lo - b) / 4;
        for (var k = 0; k < 5; k++) {
          centers.add(Offset(lo + b / 2 + step * k, y));
        }
      } else {
      final top = pc != null && poolRadius > 0 ? max(0.0, pc.dy + poolRadius + 4) : 0.0;
      b = min(b, min((w - 6 * 10) / 5 / 1.1, (h - top - label - 6)));
      final y = top + (h - top - b - label) / 2 + b / 2;
      final step = (w - 2 * 14 - b) / 4;
      for (var k = 0; k < 5; k++) {
        centers.add(Offset(14 + b / 2 + step * k, y));
      }
      }
    } else if (wide) {
      List<Offset> lay(double top) => [
            for (final (px, py) in info.positions)
              Offset(b / 2 + (w - b) * (0.04 + 0.92 * (1 - py)), top + b / 2 + (h - top - b - label) * px),
          ];
      var ps = lay(0);
      // Daireye değen olursa diziliş, dairenin altında kalan banda iner.
      if (!clear(ps) && pc != null) {
        final top = (pc.dy + poolRadius + 2).clamp(0.0, h * 0.75);
        ps = lay(top);
        for (var k = 0; k < 30 && b > 14 && !clear(ps); k++) {
          b = max(14.0, b * 0.96);
          ps = lay(top);
        }
      }
      centers.addAll(ps);
    } else if (grid) {
      // Düz ızgara: iki sütun, üç satır; kutular ve adlar asla üst üste binmez.
      // Eşit aralıklı, kartın ortasında. Daireye değerse kutular küçülür.
      var shift = 0.0, vshift = 0.0;
      List<Offset> layout() {
        final g = b * 0.35;
        final vg = ((hs - 2 * inset - 3 * (b + label)) / 2).clamp(4.0, b * 0.35);
        final top = y0 + (hs - 3 * (b + label) - 2 * vg) / 2;
        final xs = [w / 2 - (b + g) / 2, w / 2 + (b + g) / 2];
        return [
          for (var k = 0; k < 5; k++)
            Offset((k == 4 ? w / 2 : xs[k % 2]) + shift, top + vshift + (k ~/ 2) * (b + label + vg) + b / 2),
        ];
      }
      var pts = layout();
      // Önce blok dairenin karşı tarafına kayar (kenara kadar), yetmezse küçülür.
      final vert = !corner && pc != null && (pc.dy < h * 0.2 || pc.dy > h * 0.8);
      if (vert) {
        // Daire üstte ya da altta: blok ters yöne (dikeyde) kayar.
        final dir = pc.dy < h / 2 ? 1.0 : -1.0;
        final ys = [for (final o in pts) o.dy];
        final vroom = dir > 0 ? h - label - b / 2 - ys.reduce(max) : ys.reduce(min) - b / 2;
        for (var k = 0; k < 60 && !clear(pts) && vshift.abs() < vroom; k++) {
          vshift = (vshift + dir * 2).clamp(-vroom, vroom);
          pts = layout();
        }
      }
      // Daire yanda: blok ortada kalır; 1-2 dairenin üstüne, 3-4 ve 5 altına
      // dizilir (yana hiç kaymaz). Sığmazsa kutular küçülür.
      final side = !corner && !vert && pc != null && poolRadius > 0;
      if (side && !clear(pts)) {
        // İki aday, ikisi de tam ortalı: 2-2-1 blok ya da alt alta tek sütun.
        // Daireye değmeyen ve kutuların en büyük kaldığı seçilir.
        bool okAt(double bb, List<Offset> Function(double) f) {
          final t = b;
          b = bb;
          final ps = f(bb);
          final ok = clear(ps) && ps.first.dy - bb / 2 >= 2 && ps.last.dy + bb / 2 + label <= h - 2;
          b = t;
          return ok;
        }
        List<Offset> block(double bb) {
          final t = b;
          b = bb;
          final ps = layout();
          b = t;
          return ps;
        }
        // Her zaman 2-2-1, yatayda ortalı; blok dikeyde daireden uzaklaşabilir,
        // kutuların en büyük kaldığı konum seçilir.
        final b0 = b;
        var bb1 = 0.0, bestV = 0.0;
        for (var v = 0.0; v <= 0.0; v += 1) {
          vshift = v;
          var bb = b0;
          while (bb > 14 && !okAt(bb, block)) {
            bb *= 0.97;
          }
          if (bb > bb1 + 0.5 || (bb > bb1 - 0.5 && v.abs() < bestV.abs())) {
            bb1 = bb;
            bestV = v;
          }
        }
        vshift = bestV;
        final sp = block(bb1);
        b = bb1;
        pts = sp;
      }
      final away = 0.0;
      final room = (w / 2 - (b + b * 0.35) / 2 - b / 2 * 1.1 - 6).clamp(0.0, w);
      for (var k = 0; k < 30 && !clear(pts) && shift.abs() < room; k++) {
        shift = (shift + away * 3).clamp(-room, room);
        pts = layout();
      }
      for (var k = 0; k < 40 && b > 22 && !clear(pts); k++) {
        b = max(16.0, b * 0.96);
        pts = layout();
      }
      centers.addAll(pts);
    } else
    {
      for (final (px, py) in info.positions) {
        centers.add(Offset(b / 2 + (w - b) * px, y0 + b / 2 + (hs - b - label) * py));
      }
    }
    // Dizilişli sahalar: hiçbir kutu (ad dahil) dairenin içine girmez. Diziliş
    // bozulmaz ve ortalı kalır; gerekirse tümü saha ortasına doğru daralır.
    if (!grid && !clear(centers)) {
      // Daireye değen satır, genişliği hiç değişmeden alttaki boş alana
      // (bir alt satırın üstüne kadar) iner; diziliş ortalı kalır.
      // Altındaki satırlar da (kaleci hariç) aynı boşlukla birlikte iner.
      final rowsY = {for (final c in centers) c.dy}.toList()..sort();
      final gapMin = b + label + 4;
      final side = pc!.dy >= h * 0.2 && pc.dy <= h * 0.8;
      for (var r = 1; side && r < rowsY.length - 1; r++) {
        List<int> at(double y) => [for (var i = 0; i < centers.length; i++) if ((centers[i].dy - y).abs() < 0.5) i];
        final idx = at(rowsY[r]);
        if (clear([for (final i in idx) centers[i]])) continue;
        final last = rowsY.last;
        while (!clear([for (final i in idx) centers[i]])) {
          // Bu satırı 2 px indir; alttakiler sıkışırsa onları da it (kaleci sabit).
          final ny = rowsY[r] + 2;
          var ok = true;
          final next = List<double>.of(rowsY);
          next[r] = ny;
          for (var q = r + 1; q < next.length - 1; q++) {
            if (next[q] - next[q - 1] < gapMin) next[q] = next[q - 1] + gapMin;
          }
          if (next.length >= 2 && last - next[next.length - 2] < gapMin) ok = false;
          if (!ok) break;
          for (var q = r; q < next.length - 1; q++) {
            for (final i in at(rowsY[q])) {
              centers[i] = Offset(centers[i].dx, next[q]);
            }
          }
          for (var q = r; q < next.length - 1; q++) {
            rowsY[q] = next[q];
          }
        }
      }
      // Daire üstte ya da altta: diziliş uzak kenara doğru dikeyde sıkışır
      // (yan yana dizilim hiç değişmez).
      if (!corner && !clear(centers) && (pc.dy < h * 0.2 || pc.dy > h * 0.8)) {
        final anchorY = pc.dy < h / 2 ? h - b / 2 - label : b / 2;
        final vb = List<Offset>.of(centers);
        for (var k = 1; k < 50 && !clear(centers); k++) {
          final f = 1 - k * 0.012;
          for (var i = 0; i < vb.length; i++) {
            centers[i] = Offset(vb[i].dx, anchorY + (vb[i].dy - anchorY) * f);
          }
        }
      }
      final base = List<Offset>.of(centers);
      for (var k = 1; k < 60 && !clear(centers); k++) {
        final f = 1 - k * 0.012;
        for (var i = 0; i < base.length; i++) {
          centers[i] = Offset(w / 2 + (base[i].dx - w / 2) * f, base[i].dy);
        }
      }
    }
    // Çakışma çözümü: her yuvanın kutu + ad alanı ayrı kalsın; önce dikey,
    // sığmazsa yatay itilir. Ad genişliği hedefi b * 1.9.
    final fw = b * (grid ? 1.1 : 1.9), fh = b + label + 3;
    final minY = b / 2, maxY = max(b / 2, h - b / 2 - label);
    final minX = b / 2, maxX = max(b / 2, w - b / 2);
    for (var it = 0; it < (grid ? 0 : 40); it++) {
      var moved = false;
      for (var i = 0; i < centers.length; i++) {
        for (var j = i + 1; j < centers.length; j++) {
          final a = centers[i], c = centers[j];
          final ox = fw - (a.dx - c.dx).abs(), oy = fh - (a.dy - c.dy).abs();
          if (ox <= 0.5 || oy <= 0.5) continue;
          moved = true;
          // Yatay kaydırma daha azsa ve yer varsa yana, yoksa dikeye.
          final sy = a.dy <= c.dy ? -1.0 : 1.0, sx = a.dx <= c.dx ? -1.0 : 1.0;
          if (oy <= ox) {
            centers[i] = Offset(a.dx, (a.dy + sy * oy / 2).clamp(minY, maxY));
            centers[j] = Offset(c.dx, (c.dy - sy * oy / 2).clamp(minY, maxY));
          } else {
            centers[i] = Offset((a.dx + sx * ox / 2).clamp(minX, maxX), a.dy);
            centers[j] = Offset((c.dx - sx * ox / 2).clamp(minX, maxX), c.dy);
          }
        }
      }
      if (!moved) break;
    }
    // Ad genişliği: ad satırıyla aynı hizadaki komşu yuvaya (kutu ya da ad) taşmaz.
    double nameW(int i) {
      if (grid) return min(b + 6, w / 2 - 4);
      var wv = fw;
      for (var j = 0; j < centers.length; j++) {
        if (j == i) continue;
        // Bu yuvanın ad satırı ile komşunun kutusu / ad satırı aynı yükseklikte mi?
        final rowTop = centers[i].dy + b / 2, rowBot = rowTop + label;
        final dx = (centers[j].dx - centers[i].dx).abs();
        final boxTop = centers[j].dy - b / 2, boxBot = centers[j].dy + b / 2;
        if (rowBot > boxTop && rowTop < boxBot) wv = min(wv, 2 * (dx - b / 2 - 3));
        if (rowBot > boxBot && rowTop < boxBot + label) wv = min(wv, dx - 4);
      }
      // Kart kenarı.
      wv = min(wv, 2 * min(centers[i].dx, w - centers[i].dx) + 8);
      // Teklif dairesi: ad satırı dairenin hizasındaysa daireye uzanmaz.
      final pcx = poolCenter;
      if (pcx != null && poolRadius > 0) {
        final ry = centers[i].dy + b / 2 + label / 2;
        final dy = (ry - pcx.dy).abs();
        if (dy < poolRadius) {
          final edge = (pcx.dx - centers[i].dx).abs() - sqrt(poolRadius * poolRadius - dy * dy);
          wv = min(wv, 2 * edge - 4);
        }
      }
      return max(wv, b * 0.8);
    }

    /// Ad: önce yazı küçülür (en fazla 7 pt'ye), yine sığmazsa "…" ile kısalır.
    Widget nameText(String name, double width) {
      const style = TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 8, fontWeight: FontWeight.w800, color: Colors.white, height: 1.1);
      final tp = TextPainter(
        text: TextSpan(text: name, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final avail = width - 6;
      final size = tp.width <= avail ? 8.0 : max(6.5, 8 * avail / tp.width);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(color: const Color(0xB3000000), borderRadius: BorderRadius.circular(4)),
        child: Text(
          name,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: style.copyWith(fontSize: size),
        ),
      );
    }

    Widget box(int i) {
      final it = items[i];
      final fit = grid ? null : info.fits[i];
      final content = SizedBox.square(
        dimension: b,
        child: it != null
            ? DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: fit == null ? accent : _fitColor(fit), width: 1.8),
                ),
                child: LotArt(item: it, category: category, mystery: false, compact: true, radius: 8),
              )
            : CustomPaint(
                painter: DashedSlotPainter(color: Color.lerp(accent, Colors.white, 0.55)!.withValues(alpha: 0.4)),
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        info.short[i],
                        maxLines: 1,
                        style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                          fontSize: b * (info.short[i].length > 2 ? 0.22 : 0.3),
                          fontWeight: FontWeight.w900,
                          color: const Color(0x99FFFFFF),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      );
      // Dolu yuvaya dokununca kim olduğu büyük kartta görünür (rakibinki de).
      final keyed = KeyedSubtree(
        key: slotKey(i),
        child: it == null
            ? content
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => showSlotItem(context, it, category, fit == null ? accent : _fitColor(fit)),
                child: content,
              ),
      );
      final swap = info.onSwap;
      if (swap == null) return keyed;
      return DragTarget<int>(
        onWillAcceptWithDetails: (d) => d.data != i,
        onAcceptWithDetails: (d) => swap(d.data, i),
        builder: (_, cand, _) {
          final hl = cand.isNotEmpty;
          final child = AnimatedScale(scale: hl ? 1.12 : 1, duration: const Duration(milliseconds: 120), child: keyed);
          if (it == null) return child;
          return LongPressDraggable<int>(
            data: i,
            feedback: Material(
              type: MaterialType.transparency,
              child: Transform.scale(scale: 1.2, child: content),
            ),
            childWhenDragging: Opacity(opacity: 0.3, child: content),
            child: child,
          );
        },
      );
    }

    // Kendi katmanı: ortadaki sayaç/havuz animasyonu her karede bu tahtayı
    // (renk filtresi katmanı, örtü, tabaklar, yuvalar) yeniden çizdirmesin.
    return RepaintBoundary(child: Stack(
      // Kutulu kategorilerde yuvalar kutunun dışına hiç çıkmaz: ölçek doğru, kırpma yalnızca güvence.
      clipBehavior: fill ? Clip.hardEdge : Clip.none,
      children: [
        Positioned.fill(
          // Zemin (renk filtresi katmanı + örtü + tabaklar) en pahalı çizim: kendi katmanında
          // kalır, üstündeki yuvalar/kartlar oynasa da yeniden çizilmez.
          child: BakedPaint(
            bleed: 12,
            painter: _MiniPitchPainter(
              box: b,
              arena: info.arena,
              centers: centers,
              links: info.links,
              pairs: info.pairs,
              decor: !grid,
              dishes: [for (var i = 0; i < centers.length; i++) _dishKind(i < items.length ? items[i] : null, i, info.arena == 'dessert')],
              line: Colors.white.withValues(alpha: 0.55),
            ),
          ),
        ),
        for (var i = 0; i < 5; i++)
          Positioned(
            left: centers[i].dx - nameW(i) / 2,
            top: centers[i].dy - b / 2,
            width: nameW(i),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                box(i),
                const SizedBox(height: 2),
                SizedBox(
                  height: label - 2,
                  child: items[i] != null
                      ? Center(child: nameText(items[i]!.name, nameW(i)))
                      : Center(
                          child: SizedBox(
                            width: min(b * 1.4, nameW(i) - 6),
                            height: 1.5,
                            child: CustomPaint(painter: _DashLinePainter(const Color(0x40FFFFFF))),
                          ),
                        ),
                ),
              ],
            ),
          ),
        // Sağ alt köşede küçük, yarı saydam diziliş hapı.
        if (info.onFormation != null)
          Positioned(
            // Dairenin karşı köşesinde; daire altta ise üst köşede.
            right: pc != null && pc.dx > w / 2 ? null : 3,
            left: pc != null && pc.dx > w / 2 ? 3 : null,
            bottom: pc != null && pc.dy > h * 0.8 && (pc.dx - w / 2).abs() < w * 0.25 ? null : 3,
            top: pc != null && pc.dy > h * 0.8 && (pc.dx - w / 2).abs() < w * 0.25 ? 3 : null,
            child: GestureDetector(
              onTap: info.onFormation,
              child: Container(
                padding: const EdgeInsets.fromLTRB(6, 3, 7, 3),
                decoration: BoxDecoration(
                  color: const Color(0xB3121016),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Board.gold.withValues(alpha: .7), width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.tune_rounded, size: 11, color: Board.goldLight),
                    const SizedBox(width: 3),
                    Text(
                      info.formation,
                      style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 9.5, fontWeight: FontWeight.w800, color: Board.goldLight, letterSpacing: .3),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ));
  }

}

class _MiniPitchPainter extends CustomPainter {
  _MiniPitchPainter({
    required this.arena,
    required this.centers,
    required this.links,
    required this.pairs,
    required this.line,
    required this.box,
    this.dishes = const [],
    this.decor = true,
  });
  final double box;
  /// Her yuvanın kabı (bkz. [_dishKind]).
  final List<int> dishes;
  final bool decor;
  final String arena;
  final List<Offset> centers;
  final List<double?> links;
  final List<(int, int)> pairs;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final lp = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = line;
    // Zemin mat: doygunluk %55'e iner, hafif koyulaşır (göz yormasın,
    // oyuncu kutuları öne çıksın).
    const s = 0.55, k = 0.82;
    const r = 0.2126 * (1 - s), g = 0.7152 * (1 - s), bl = 0.0722 * (1 - s);
    canvas.saveLayer(Offset.zero & size, Paint()..colorFilter = const ColorFilter.matrix([
      (r + s) * k, g * k, bl * k, 0, 0,
      r * k, (g + s) * k, bl * k, 0, 0,
      r * k, g * k, (bl + s) * k, 0, 0,
      0, 0, 0, 1, 0,
    ]));
    // Geniş alan (3 kişide alttaki): zemin de yatay çizilir.
    if (size.width > size.height * 1.4) {
      canvas.save();
      canvas.translate(size.width, 0);
      canvas.rotate(pi / 2);
      final rs = Size(size.height, size.width);
      _surfacePaint(canvas, rs, arena);
      if (decor && !_ownLines.contains(arena)) _fieldDecor(canvas, rs, arena, lp);
      canvas.restore();
    } else {
      _surfacePaint(canvas, size, arena);
      if (decor && !_ownLines.contains(arena)) _fieldDecor(canvas, size, arena, lp);
    }
    canvas.restore();
    // Sofra: her yemeğin altında kendi tabağı (zemin matlaştırmasından sonra, canlı renkte).
    if (arena == 'table' || arena == 'dessert') _paintDishes(canvas, centers, box, dishes);
    // Kimya bağları: yeşil güçlü, sarı orta, kırmızı zayıf.
    for (var k = 0; k < pairs.length && k < links.length; k++) {
      final (a, b) = pairs[k];
      final v = links[k];
      // Çizgi kutuların kenarından başlar; ad satırının üstünden geçmez.
      final d = centers[b] - centers[a];
      final len = d.distance;
      if (len < box * 1.2) continue;
      final u = d / len;
      double edge(Offset dir) => box / 2 / max(dir.dx.abs(), dir.dy.abs()) + 2;
      canvas.drawLine(
        centers[a] + u * edge(u),
        centers[b] - u * edge(u),
        Paint()
          ..strokeWidth = v == null ? 1 : 2.4
          ..strokeCap = StrokeCap.round
          ..color = v == null ? const Color(0x1FFFFFFF) : _fitColor(v).withValues(alpha: 0.75),
      );
    }
  }

  @override
  bool shouldRepaint(_MiniPitchPainter o) =>
      o.arena != arena || o.box != box || o.line != line || !listEquals(o.dishes, dishes) ||
      !listEquals(o.centers, centers) || !listEquals(o.links, links) || !listEquals(o.pairs, pairs);
}

/// Mat ton: rengin doygunluğu ve parlaklığı kısılır.
Color _matte(Color c) {
  final h = HSLColor.fromColor(c);
  return h.withSaturation((h.saturation * 0.55).clamp(0.0, 1.0)).withLightness((h.lightness * 0.85).clamp(0.0, 1.0)).toColor();
}

/// Kadro modunda kategoriye özel zemin: (koyu, açık şerit, tribün).
({Color a, Color b, Color stand, bool stripes}) _surface(String arena) => switch (arena) {
  'pitch' || 'tournament' => (a: const Color(0xFF2E7D32), b: const Color(0xFF388E3C), stand: const Color(0xFF1B232B), stripes: true),
  'court' => (a: const Color(0xFFC98A4B), b: const Color(0xFFD69A5C), stand: const Color(0xFF201A22), stripes: true),
  'clay' => (a: const Color(0xFFC4612F), b: const Color(0xFFCF6E3A), stand: const Color(0xFF1E2A22), stripes: false),
  'volley' => (a: const Color(0xFF2B6CB0), b: const Color(0xFFE59A3A), stand: const Color(0xFF1A1E2A), stripes: false),
  'cage' => (a: const Color(0xFF2A2C30), b: const Color(0xFF34373C), stand: const Color(0xFF0E0F12), stripes: false),
  'cinema' => (a: const Color(0xFF3A1416), b: const Color(0xFF5A1A1E), stand: const Color(0xFF120A0C), stripes: false),
  'ring' => (a: const Color(0xFF1F4E8C), b: const Color(0xFF2A5FA3), stand: const Color(0xFF141418), stripes: false),
  'mat' => (a: const Color(0xFFB8322E), b: const Color(0xFF2F5FB0), stand: const Color(0xFF16161C), stripes: false),
  'track' => (a: const Color(0xFFB5462F), b: const Color(0xFF2E7D32), stand: const Color(0xFF1A1E24), stripes: false),
  'race' => (a: const Color(0xFF3A3D42), b: const Color(0xFF45484E), stand: const Color(0xFF141619), stripes: false),
  'pool' => (a: const Color(0xFF1E88C8), b: const Color(0xFF2A9AD8), stand: const Color(0xFF182630), stripes: false),
  'ocean' => (a: const Color(0xFF125C8A), b: const Color(0xFF1A6E9E), stand: const Color(0xFF0C2234), stripes: false),
  'wild' || 'camp' => (a: const Color(0xFF8A7A3A), b: const Color(0xFF9A8A46), stand: const Color(0xFF2A2414), stripes: false),
  'sky' => (a: const Color(0xFF4A90C8), b: const Color(0xFF5AA0D8), stand: const Color(0xFF1C2E44), stripes: false),
  'space' => (a: const Color(0xFF1A1838), b: const Color(0xFF242050), stand: const Color(0xFF08080F), stripes: false),
  'stage' || 'team' => (a: const Color(0xFF6A4228), b: const Color(0xFF7A4E30), stand: const Color(0xFF2A1030), stripes: true),
  'city' || 'garage' => (a: const Color(0xFF44474D), b: const Color(0xFF4E5157), stand: const Color(0xFF16181C), stripes: false),
  'house' || 'gameroom' || 'board' => (a: const Color(0xFF8A5A34), b: const Color(0xFF96663E), stand: const Color(0xFF221812), stripes: true),
  'kingdom' || 'realm' || 'haunted' => (a: const Color(0xFF5A5A60), b: const Color(0xFF66666C), stand: const Color(0xFF18161C), stripes: false),
  'map' => (a: const Color(0xFFC8AE78), b: const Color(0xFFD4BC88), stand: const Color(0xFF2A2014), stripes: false),
  'table' || 'dessert' => (a: const Color(0xFF1E5A3A), b: const Color(0xFF246844), stand: const Color(0xFF241810), stripes: false),
  'power' => (a: const Color(0xFF3A2A6A), b: const Color(0xFF46347A), stand: const Color(0xFF120E20), stripes: false),
  _ => (a: const Color(0xFF2E3A4A), b: const Color(0xFF36445A), stand: const Color(0xFF14181E), stripes: false),
};

/// Kategori kimliğinden sporun zemini (takım kategorileri için).
String surfaceFor(String arena, String categoryId) {
  if (arena != 'team') return arena;
  final id = categoryId;
  if (id.contains('basket')) return 'court';
  if (id.contains('tennis')) return 'clay';
  if (id.contains('volley')) return 'volley';
  if (id.contains('mma')) return 'cage';
  if (id.contains('boxing') || id.contains('combat')) return 'ring';
  if (id.contains('wrestl') || id.contains('judo') || id.contains('taekwondo')) return 'mat';
  if (id.contains('athlet') || id.contains('olympic')) return 'track';
  if (id.contains('motor') || id.contains('f1') || id.contains('race')) return 'race';
  if (id.contains('swim')) return 'pool';
  if (id.contains('series') || id.contains('movie') || id.contains('anime') || id.contains('cartoon') || id.contains('game')) return 'cinema';
  return 'team';
}

/// Oyuncu kartı zemini: koyu stad tribünü, oyuncu rengi yalnızca hafif ışık.
LinearGradient _standsGradient(String arena, Color accent, double flash) {
  final st = _surface(arena).stand;
  return LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color.lerp(Color.lerp(st, accent, 0.18)!, Colors.white, 0.1 * flash)!,
      st,
      Color.lerp(st, Colors.black, 0.35)!,
    ],
  );
}

/// Saha zemini + çevresinde seyirci tribünü (kalabalık noktaları).
void _surfacePaint(Canvas canvas, Size size, String arena) {
  final sf = _surface(arena);
  final w = size.width, h = size.height;
  // Tribün kalabalığı: kenar boyunca renkli noktalar.
  final rnd = Random(arena.hashCode & 0xff);
  const crowd = [Color(0xFFE8E2D0), Color(0xFFD94F4F), Color(0xFF4F8FD9), Color(0xFFE6B53A), Color(0xFF9A9AA8)];
  final dot = Paint();
  if (const {'pitch', 'tournament', 'court', 'clay', 'volley', 'ring', 'cage', 'mat', 'track', 'race', 'pool'}.contains(arena)) {
    for (var k = 0; k < 140; k++) {
      final t = rnd.nextDouble();
      final side = rnd.nextInt(4);
      final d = rnd.nextDouble() * 3;
      final o = switch (side) {
        0 => Offset(t * w, d),
        1 => Offset(t * w, h - d),
        2 => Offset(d, t * h),
        _ => Offset(w - d, t * h),
      };
      dot.color = crowd[rnd.nextInt(crowd.length)].withValues(alpha: 0.35 + rnd.nextDouble() * 0.3);
      canvas.drawCircle(o, 1.1, dot);
    }
  }
  final field = Rect.fromLTRB(4, 4, w - 4, h - 4);
  final rr = RRect.fromRectAndRadius(field, const Radius.circular(8));
  final white = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4
    ..color = Colors.white.withValues(alpha: 0.7);
  canvas.save();
  canvas.clipRRect(rr);
  canvas.drawRect(field, Paint()..color = sf.a);
  switch (arena) {
    case 'ring':
      _paintRing(canvas, field);
    case 'cage':
      _paintCage(canvas, field);
    case 'cinema' || 'stage':
      _paintCinema(canvas, field);
    case 'court':
      _paintCourt(canvas, field, white);
    case 'wild':
      _paintSavanna(canvas, field);
    case 'space' || 'power':
      _paintSpace(canvas, field, arena == 'power');
    case 'city':
      _paintCity(canvas, field);
    case 'ocean':
      _paintOcean(canvas, field);
    case 'sky':
      _paintSky(canvas, field);
    case 'camp':
      _paintCamp(canvas, field);
    case 'kingdom' || 'realm' || 'haunted':
      _paintCastle(canvas, field, arena == 'haunted');
    case 'garage':
      _paintGarage(canvas, field);
    case 'house' || 'gameroom' || 'board':
      _paintRoom(canvas, field);
    case 'map':
      _paintMap(canvas, field);
    case 'table' || 'dessert':
      _paintTable(canvas, field, arena == 'dessert');
    case 'team':
      _paintOffice(canvas, field);
    case 'clay':
      _paintTennis(canvas, field, white);
    case 'volley':
      final c = field.deflate(field.width * 0.1);
      canvas.drawRect(c, Paint()..color = sf.b);
      canvas.drawRect(c, white);
      canvas.drawLine(Offset(c.left - 4, c.center.dy), Offset(c.right + 4, c.center.dy), white..strokeWidth = 3);
      white.strokeWidth = 1.4;
      for (final f in [-1, 1]) {
        final y = c.center.dy + f * c.height / 6;
        canvas.drawLine(Offset(c.left, y), Offset(c.right, y), white);
      }
    case 'mat':
      canvas.drawCircle(field.center, field.shortestSide * 0.44, Paint()..color = const Color(0xFFE8C64A));
      canvas.drawCircle(field.center, field.shortestSide * 0.4, Paint()..color = sf.b);
      canvas.drawCircle(field.center, field.shortestSide * 0.08, white);
      // Köşeler: kırmızı ve mavi.
      // Köşe üçgenleri alanın içinde kalır; ikisi de tam görünür.
      final cs = field.shortestSide * 0.2;
      canvas.drawPath(
          Path()
            ..moveTo(field.right, field.top)
            ..lineTo(field.right - cs, field.top)
            ..lineTo(field.right, field.top + cs)
            ..close(),
          Paint()..color = const Color(0xFFB8322E));
      canvas.drawPath(
          Path()
            ..moveTo(field.left, field.bottom)
            ..lineTo(field.left + cs, field.bottom)
            ..lineTo(field.left, field.bottom - cs)
            ..close(),
          Paint()..color = const Color(0xFF2F5FB0));
    case 'track':
      final lanes = 6;
      final inner = field.deflate(field.shortestSide * 0.32);
      canvas.drawRRect(RRect.fromRectAndRadius(inner, Radius.circular(inner.width / 2)), Paint()..color = sf.b);
      for (var k = 0; k <= lanes; k++) {
        final r = inner.inflate(k * field.shortestSide * 0.3 / lanes);
        canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(r.width / 2)), white..strokeWidth = 1);
      }
    case 'race':
      // Asfalt, iki yanda kırmızı-beyaz bordür, start ızgarası.
      final kerb = field.width * 0.07;
      for (var y = field.top; y < field.bottom; y += 10) {
        final red = ((y - field.top) ~/ 10).isEven;
        final p = Paint()..color = red ? const Color(0xFFC62828) : Colors.white;
        canvas.drawRect(Rect.fromLTWH(field.left, y, kerb, 10), p);
        canvas.drawRect(Rect.fromLTWH(field.right - kerb, y, kerb, 10), p);
      }
      final dash = Paint()..color = Colors.white.withValues(alpha: 0.6)..strokeWidth = 2;
      for (var y = field.top; y < field.bottom; y += 16) {
        canvas.drawLine(Offset(field.center.dx, y), Offset(field.center.dx, y + 8), dash);
      }
      final sq = field.width / 12;
      for (var k = 0; k < 12; k++) {
        for (var r = 0; r < 2; r++) {
          if ((k + r).isEven) {
            canvas.drawRect(Rect.fromLTWH(field.left + k * sq, field.bottom - sq * (2 - r) - 6, sq, sq), Paint()..color = Colors.white.withValues(alpha: 0.85));
          }
        }
      }
    case 'pool':
      // Kulvar ipleri: renkli şamandıra dizileri; dipte koyu kulvar çizgileri.
      const lanes = 5;
      final lw = field.width / lanes;
      for (var k = 0; k < lanes; k++) {
        canvas.drawRect(Rect.fromLTWH(field.left + lw * k + lw / 2 - 2, field.top + 14, 4, field.height - 28), Paint()..color = const Color(0xFF0E4A78));
      }
      for (var k = 1; k < lanes; k++) {
        final x = field.left + lw * k;
        for (var y = field.top; y < field.bottom; y += 6) {
          final edge = y < field.top + 30 || y > field.bottom - 30;
          canvas.drawCircle(Offset(x, y), 2.2, Paint()..color = edge ? const Color(0xFFD32F2F) : (((y ~/ 6) % 3 == 0) ? Colors.white : const Color(0xFF1E5FB0)));
        }
      }
    default:
      if (sf.stripes) {
        const n = 8;
        for (var k = 0; k < n; k += 2) {
          canvas.drawRect(
            Rect.fromLTWH(field.left, field.top + field.height * k / n, field.width, field.height / n),
            Paint()..color = sf.b,
          );
        }
      }
  }
  // Işıklandırma: ortası parlak, kenarlar gölgeli.
  canvas.drawRect(
    field,
    Paint()
      ..shader = RadialGradient(
        colors: [Colors.white.withValues(alpha: 0.10), Colors.black.withValues(alpha: 0.32)],
      ).createShader(field),
  );
  canvas.restore();
  canvas.drawRRect(rr, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = Colors.white.withValues(alpha: 0.3));
}

/// Kendi çizgilerini çizen zeminler (eski tema çizgileri üstüne binmez).
const _ownLines = {'ring', 'cage', 'cinema', 'stage', 'court', 'clay', 'volley', 'mat', 'track', 'race', 'pool', 'wild', 'camp', 'space', 'power', 'city', 'ocean', 'sky', 'kingdom', 'realm', 'haunted', 'garage', 'house', 'gameroom', 'board', 'map', 'table', 'dessert', 'team'};

Shader _vgrad(Rect r, List<Color> c, [List<double>? stops]) =>
    LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c, stops: stops).createShader(r);

/// Savan: gün batımı gökyüzü, güneş, akasya ağaçları, kuru ot ve su birikintisi.
void _paintSavanna(Canvas canvas, Rect f) {
  final horizon = f.top + f.height * 0.34;
  canvas.drawRect(Rect.fromLTRB(f.left, f.top, f.right, horizon), Paint()..shader = _vgrad(f, const [Color(0xFFF28A3A), Color(0xFFF7C46A)], const [0, 0.34]));
  canvas.drawCircle(Offset(f.left + f.width * 0.66, horizon - f.height * 0.06), f.width * 0.13, Paint()..color = const Color(0xFFFFE6A0));
  final ground = Rect.fromLTRB(f.left, horizon, f.right, f.bottom);
  canvas.drawRect(ground, Paint()..shader = _vgrad(ground, const [Color(0xFFB59A4A), Color(0xFF8A7230), Color(0xFF6E5A24)]));
  // Uzak tepeler.
  final hills = Path()..moveTo(f.left, horizon);
  for (var x = 0.0; x <= f.width; x += 6) {
    hills.lineTo(f.left + x, horizon - 4 - sin(x / f.width * pi * 3) * 5);
  }
  hills..lineTo(f.right, horizon)..close();
  canvas.drawPath(hills, Paint()..color = const Color(0xFF8A6A3A));
  // Akasya siluetleri.
  final tree = Paint()..color = const Color(0xFF2A1E10);
  for (final (x, sc) in [(0.18, 1.0), (0.84, 0.75)]) {
    final base = Offset(f.left + f.width * x, horizon + 2);
    final th = f.height * 0.1 * sc;
    canvas.drawLine(base, base.translate(0, -th), tree..strokeWidth = 2.2 * sc);
    canvas.drawOval(Rect.fromCenter(center: base.translate(0, -th), width: f.width * 0.32 * sc, height: f.height * 0.03 * sc), tree);
  }
  // Su birikintisi.
  canvas.drawOval(Rect.fromCenter(center: Offset(f.center.dx, f.top + f.height * 0.62), width: f.width * 0.6, height: f.height * 0.1), Paint()..color = const Color(0xFF4A86A8));
  canvas.drawOval(Rect.fromCenter(center: Offset(f.center.dx - 6, f.top + f.height * 0.61), width: f.width * 0.3, height: f.height * 0.03), Paint()..color = const Color(0x55FFFFFF));
  // Ot tutamları.
  final rnd = Random(11);
  final grass = Paint()..strokeWidth = 1..color = const Color(0xFFD8C070);
  for (var k = 0; k < 60; k++) {
    final o = Offset(f.left + rnd.nextDouble() * f.width, horizon + 10 + rnd.nextDouble() * (f.bottom - horizon - 10));
    canvas.drawLine(o, o.translate(-2, -5), grass);
    canvas.drawLine(o, o.translate(1.5, -6), grass);
  }
}

/// Uzay: yıldız alanı, bulutsu, halkalı gezegen; güç kategorilerinde mor enerji.
void _paintSpace(Canvas canvas, Rect f, bool power) {
  canvas.drawRect(f, Paint()..shader = _vgrad(f, power ? const [Color(0xFF1A0E3A), Color(0xFF2A1458), Color(0xFF0E0820)] : const [Color(0xFF050818), Color(0xFF0E1236), Color(0xFF04050E)]));
  canvas.drawCircle(Offset(f.left + f.width * 0.3, f.top + f.height * 0.4), f.width * 0.55,
      Paint()..shader = RadialGradient(colors: [power ? const Color(0x667A3AE0) : const Color(0x553A5AE0), const Color(0x00000000)]).createShader(Rect.fromCircle(center: Offset(f.left + f.width * 0.3, f.top + f.height * 0.4), radius: f.width * 0.55)));
  canvas.drawCircle(Offset(f.left + f.width * 0.8, f.top + f.height * 0.75), f.width * 0.4,
      Paint()..shader = RadialGradient(colors: [power ? const Color(0x55E04AA0) : const Color(0x44C04AE0), const Color(0x00000000)]).createShader(Rect.fromCircle(center: Offset(f.left + f.width * 0.8, f.top + f.height * 0.75), radius: f.width * 0.4)));
  final rnd = Random(7);
  for (var k = 0; k < 90; k++) {
    final o = Offset(f.left + rnd.nextDouble() * f.width, f.top + rnd.nextDouble() * f.height);
    final r = rnd.nextDouble() * 1.1 + 0.3;
    canvas.drawCircle(o, r, Paint()..color = Colors.white.withValues(alpha: 0.4 + rnd.nextDouble() * 0.6));
  }
  // Halkalı gezegen.
  final pc = Offset(f.left + f.width * 0.78, f.top + f.height * 0.2);
  final pr = f.width * 0.12;
  canvas.drawCircle(pc, pr, Paint()..shader = RadialGradient(center: const Alignment(-0.4, -0.4), colors: power ? const [Color(0xFFE0A0FF), Color(0xFF6A2AA8)] : const [Color(0xFFF2C88A), Color(0xFFA0602A)]).createShader(Rect.fromCircle(center: pc, radius: pr)));
  canvas.save();
  canvas.translate(pc.dx, pc.dy);
  canvas.rotate(-0.35);
  canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: pr * 3.4, height: pr * 0.8), Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = const Color(0xAAE8D8B0));
  canvas.restore();
  // Küçük ay.
  canvas.drawCircle(Offset(f.left + f.width * 0.16, f.top + f.height * 0.86), f.width * 0.06, Paint()..color = const Color(0xFFB8BCC8));
}

/// Şehir: gece silueti, ışıklı pencereler, ay ve ıslak cadde yansıması.
void _paintCity(Canvas canvas, Rect f) {
  canvas.drawRect(f, Paint()..shader = _vgrad(f, const [Color(0xFF0E1A3A), Color(0xFF2A2A5A), Color(0xFF4A3060)]));
  canvas.drawCircle(Offset(f.left + f.width * 0.78, f.top + f.height * 0.12), f.width * 0.07, Paint()..color = const Color(0xFFF2EAD0));
  final rnd = Random(5);
  final ground = f.top + f.height * 0.78;
  for (final (far, col) in [(true, const Color(0xFF26284A)), (false, const Color(0xFF14152A))]) {
    var x = f.left;
    while (x < f.right) {
      final bw = f.width * (0.1 + rnd.nextDouble() * 0.12);
      final bh = f.height * (far ? 0.3 + rnd.nextDouble() * 0.3 : 0.18 + rnd.nextDouble() * 0.3);
      final b = Rect.fromLTRB(x, ground - bh, x + bw, ground);
      canvas.drawRect(b, Paint()..color = col);
      if (!far) {
        for (var wy = b.top + 4; wy < b.bottom - 4; wy += 6) {
          for (var wx = b.left + 3; wx < b.right - 3; wx += 5) {
            if (rnd.nextDouble() < 0.4) canvas.drawRect(Rect.fromLTWH(wx, wy, 2.2, 3), Paint()..color = const Color(0xFFF2C66A).withValues(alpha: 0.85));
          }
        }
      }
      x += bw + (far ? 0 : 2);
    }
  }
  final road = Rect.fromLTRB(f.left, ground, f.right, f.bottom);
  canvas.drawRect(road, Paint()..shader = _vgrad(road, const [Color(0xFF1A1A24), Color(0xFF0A0A10)]));
  for (var x = f.left; x < f.right; x += 14) {
    canvas.drawRect(Rect.fromLTWH(x, road.center.dy - 1, 7, 2), Paint()..color = const Color(0xCCE6C36A));
  }
  // Fener ışıkları.
  for (final x in [0.2, 0.55, 0.9]) {
    final o = Offset(f.left + f.width * x, ground + 2);
    canvas.drawCircle(o, 10, Paint()..shader = RadialGradient(colors: const [Color(0x88FFD88A), Color(0x00FFD88A)]).createShader(Rect.fromCircle(center: o, radius: 10)));
  }
}

/// Okyanus: yüzeyden ışık süzmeleri, derinlik, kabarcıklar, mercan ve kum.
void _paintOcean(Canvas canvas, Rect f) {
  canvas.drawRect(f, Paint()..shader = _vgrad(f, const [Color(0xFF2AA8D8), Color(0xFF12609A), Color(0xFF06243E)]));
  for (final x in [0.15, 0.45, 0.75]) {
    final p = Path()
      ..moveTo(f.left + f.width * x, f.top)
      ..lineTo(f.left + f.width * (x + 0.1), f.top)
      ..lineTo(f.left + f.width * (x + 0.25), f.bottom)
      ..lineTo(f.left + f.width * (x + 0.05), f.bottom)
      ..close();
    canvas.drawPath(p, Paint()..shader = _vgrad(f, const [Color(0x40FFFFFF), Color(0x00FFFFFF)]));
  }
  final sand = Path()..moveTo(f.left, f.bottom - f.height * 0.1);
  for (var x = 0.0; x <= f.width; x += 6) {
    sand.lineTo(f.left + x, f.bottom - f.height * 0.1 - sin(x / f.width * pi * 2) * 5);
  }
  sand..lineTo(f.right, f.bottom)..lineTo(f.left, f.bottom)..close();
  canvas.drawPath(sand, Paint()..color = const Color(0xFFC8A870));
  // Mercanlar ve yosun.
  final coral = Paint()..strokeWidth = 3..strokeCap = StrokeCap.round..color = const Color(0xFFE0605A);
  final b1 = Offset(f.left + f.width * 0.2, f.bottom - f.height * 0.1);
  canvas.drawLine(b1, b1.translate(0, -16), coral);
  canvas.drawLine(b1.translate(0, -8), b1.translate(-7, -16), coral);
  canvas.drawLine(b1.translate(0, -10), b1.translate(6, -18), coral);
  final weed = Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5..color = const Color(0xFF2E8A5A);
  for (final x in [0.7, 0.78]) {
    final b = Offset(f.left + f.width * x, f.bottom - f.height * 0.1);
    canvas.drawPath(Path()..moveTo(b.dx, b.dy)..quadraticBezierTo(b.dx - 8, b.dy - 14, b.dx, b.dy - 26)..quadraticBezierTo(b.dx + 6, b.dy - 34, b.dx - 2, b.dy - 40), weed);
  }
  final rnd = Random(9);
  for (var k = 0; k < 24; k++) {
    final o = Offset(f.left + rnd.nextDouble() * f.width, f.top + rnd.nextDouble() * f.height * 0.85);
    canvas.drawCircle(o, rnd.nextDouble() * 2 + 0.8, Paint()..style = PaintingStyle.stroke..strokeWidth = 0.8..color = const Color(0x88FFFFFF));
  }
}

/// Gökyüzü: yumuşak gradyan, güneş ve katmanlı bulutlar.
void _paintSky(Canvas canvas, Rect f) {
  canvas.drawRect(f, Paint()..shader = _vgrad(f, const [Color(0xFF3A8AD8), Color(0xFF8AC4F0), Color(0xFFDCEEFA)]));
  final sun = Offset(f.left + f.width * 0.75, f.top + f.height * 0.14);
  canvas.drawCircle(sun, f.width * 0.3, Paint()..shader = RadialGradient(colors: const [Color(0x88FFF2B0), Color(0x00FFF2B0)]).createShader(Rect.fromCircle(center: sun, radius: f.width * 0.3)));
  canvas.drawCircle(sun, f.width * 0.08, Paint()..color = const Color(0xFFFFF2C0));
  void cloud(double x, double y, double s) {
    final c = Offset(f.left + f.width * x, f.top + f.height * y);
    final u = f.width * 0.09 * s;
    final p = Paint()..color = Colors.white.withValues(alpha: 0.92);
    canvas.drawOval(Rect.fromCenter(center: c, width: u * 4, height: u * 1.3), p);
    canvas.drawCircle(c.translate(-u * 0.7, -u * 0.4), u * 0.8, p);
    canvas.drawCircle(c.translate(u * 0.5, -u * 0.6), u, p);
  }
  cloud(0.3, 0.3, 1);
  cloud(0.72, 0.52, 0.8);
  cloud(0.25, 0.75, 1.1);
  cloud(0.8, 0.88, 0.9);
}

/// Şato avlusu: taş döşeme, surlar, kuleler ve bayraklar; perili için sis ve ay.
void _paintCastle(Canvas canvas, Rect f, bool haunted) {
  canvas.drawRect(f, Paint()..shader = _vgrad(f, haunted ? const [Color(0xFF14142A), Color(0xFF2A2440)] : const [Color(0xFF4A7AB8), Color(0xFF9AC0E0)]));
  if (haunted) canvas.drawCircle(Offset(f.left + f.width * 0.75, f.top + f.height * 0.1), f.width * 0.09, Paint()..color = const Color(0xFFE8E4D0));
  final wallTop = f.top + f.height * 0.3;
  final stone = haunted ? const Color(0xFF3A3842) : const Color(0xFF8A8478);
  final dark = haunted ? const Color(0xFF26242C) : const Color(0xFF6A645A);
  canvas.drawRect(Rect.fromLTRB(f.left, wallTop, f.right, f.top + f.height * 0.42), Paint()..color = stone);
  for (var x = f.left; x < f.right; x += 12) {
    canvas.drawRect(Rect.fromLTWH(x, wallTop - 6, 7, 6), Paint()..color = stone);
  }
  for (final x in [0.12, 0.88]) {
    final t = Rect.fromCenter(center: Offset(f.left + f.width * x, f.top + f.height * 0.27), width: f.width * 0.16, height: f.height * 0.3);
    canvas.drawRect(t, Paint()..color = dark);
    canvas.drawPath(Path()..moveTo(t.left - 3, t.top)..lineTo(t.center.dx, t.top - f.height * 0.08)..lineTo(t.right + 3, t.top)..close(), Paint()..color = haunted ? const Color(0xFF1A1820) : const Color(0xFF8A2A2A));
    final pole = Offset(t.center.dx, t.top - f.height * 0.08);
    canvas.drawLine(pole, pole.translate(0, -10), Paint()..strokeWidth = 1..color = Colors.white70);
    canvas.drawPath(Path()..moveTo(pole.dx, pole.dy - 10)..lineTo(pole.dx + 8, pole.dy - 7)..lineTo(pole.dx, pole.dy - 4)..close(), Paint()..color = const Color(0xFFD8B65C));
  }
  // Kapı.
  final gate = Rect.fromCenter(center: Offset(f.center.dx, f.top + f.height * 0.38), width: f.width * 0.16, height: f.height * 0.1);
  canvas.drawRRect(RRect.fromRectAndCorners(gate, topLeft: Radius.circular(gate.width / 2), topRight: Radius.circular(gate.width / 2)), Paint()..color = const Color(0xFF2A1A10));
  // Taş avlu.
  final yard = Rect.fromLTRB(f.left, f.top + f.height * 0.42, f.right, f.bottom);
  canvas.drawRect(yard, Paint()..color = haunted ? const Color(0xFF2E2C34) : const Color(0xFF9A9284));
  final joint = Paint()..strokeWidth = 0.8..color = const Color(0x40000000);
  var row = 0;
  for (var y = yard.top; y < yard.bottom; y += 12, row++) {
    canvas.drawLine(Offset(yard.left, y), Offset(yard.right, y), joint);
    for (var x = yard.left + (row.isEven ? 0 : 10); x < yard.right; x += 20) {
      canvas.drawLine(Offset(x, y), Offset(x, y + 12), joint);
    }
  }
  if (haunted) {
    canvas.drawRect(yard, Paint()..shader = _vgrad(yard, const [Color(0x00B0C0D0), Color(0x55B0C0D0)]));
  }
}

/// Garaj: beton zemin, sarı park çizgileri, yağ lekeleri, alet panosu.
void _paintGarage(Canvas canvas, Rect f) {
  canvas.drawRect(f, Paint()..shader = _vgrad(f, const [Color(0xFF55585E), Color(0xFF3A3C40)]));
  final board = Rect.fromLTWH(f.left, f.top, f.width, f.height * 0.12);
  canvas.drawRect(board, Paint()..color = const Color(0xFF6A4A2A));
  for (var x = board.left + 6; x < board.right; x += 6) {
    for (var y = board.top + 4; y < board.bottom; y += 6) {
      canvas.drawCircle(Offset(x, y), 0.8, Paint()..color = const Color(0x55000000));
    }
  }
  final y = Paint()..strokeWidth = 3..color = const Color(0xFFE6B53A);
  for (final x in [0.33, 0.67]) {
    canvas.drawLine(Offset(f.left + f.width * x, board.bottom + 10), Offset(f.left + f.width * x, f.bottom - 10), y);
  }
  for (var x = f.left; x < f.right; x += 16) {
    canvas.drawPath(Path()..moveTo(x, f.bottom)..lineTo(x + 8, f.bottom)..lineTo(x + 14, f.bottom - 8)..lineTo(x + 6, f.bottom - 8)..close(), Paint()..color = const Color(0xFFE6B53A));
  }
  for (final (x, yy) in [(0.2, 0.5), (0.8, 0.7)]) {
    canvas.drawOval(Rect.fromCenter(center: Offset(f.left + f.width * x, f.top + f.height * yy), width: 22, height: 12), Paint()..color = const Color(0x40000000));
  }
}

/// Oda: ahşap parke, halı ve duvar kenarı.
void _paintRoom(Canvas canvas, Rect f) {
  final wall = Rect.fromLTWH(f.left, f.top, f.width, f.height * 0.07);
  canvas.drawRect(wall, Paint()..shader = _vgrad(wall, const [Color(0xFF4A6A7A), Color(0xFF3A5664)]));
  // Pencere.
  final win = Rect.fromCenter(center: wall.center, width: f.width * 0.3, height: wall.height * 0.6);
  canvas.drawRect(win, Paint()..color = const Color(0xFFB8DCF0));
  canvas.drawRect(win, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = const Color(0xFFF2EAD8));
  canvas.drawLine(win.topCenter, win.bottomCenter, Paint()..strokeWidth = 1.5..color = const Color(0xFFF2EAD8));
  final floor = Rect.fromLTRB(f.left, wall.bottom, f.right, f.bottom);
  canvas.drawRect(floor, Paint()..color = const Color(0xFF9A6A3E));
  final plank = Paint()..strokeWidth = 0.7..color = const Color(0x40000000);
  var row = 0;
  for (var y = floor.top; y < floor.bottom; y += 9, row++) {
    canvas.drawLine(Offset(floor.left, y), Offset(floor.right, y), plank);
    for (var x = floor.left + (row % 3) * 14; x < floor.right; x += 42) {
      canvas.drawLine(Offset(x, y), Offset(x, y + 9), plank);
    }
  }
  canvas.drawLine(Offset(f.left, wall.bottom), Offset(f.right, wall.bottom), Paint()..strokeWidth = 3..color = const Color(0xFF2A1E14));
  // Halı zeminin neredeyse tamamını kaplar; kartlar halının içinde kalır.
  final rug = Rect.fromCenter(center: floor.center, width: f.width * 0.9, height: floor.height * 0.92);
  canvas.drawRRect(RRect.fromRectAndRadius(rug, const Radius.circular(6)), Paint()..color = const Color(0xFF7A2A30));
  canvas.drawRRect(RRect.fromRectAndRadius(rug.deflate(5), const Radius.circular(4)), Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = const Color(0xFFD8B65C));
  canvas.drawOval(Rect.fromCenter(center: rug.center, width: rug.width * 0.5, height: rug.height * 0.4), Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2..color = const Color(0x99D8B65C));
}

/// Hazine haritası: parşömen, kıyı çizgisi, kesik rota, X ve pusula.
void _paintMap(Canvas canvas, Rect f) {
  canvas.drawRect(f, Paint()..shader = RadialGradient(colors: const [Color(0xFFE8D4A0), Color(0xFFB8955A)]).createShader(f));
  final sea = Path()
    ..moveTo(f.left, f.top)
    ..lineTo(f.left + f.width * 0.4, f.top)
    ..quadraticBezierTo(f.left + f.width * 0.25, f.top + f.height * 0.3, f.left + f.width * 0.1, f.top + f.height * 0.45)
    ..lineTo(f.left, f.top + f.height * 0.5)
    ..close();
  canvas.drawPath(sea, Paint()..color = const Color(0x664A8AA8));
  final route = Path()
    ..moveTo(f.left + f.width * 0.2, f.top + f.height * 0.15)
    ..quadraticBezierTo(f.right, f.top + f.height * 0.3, f.left + f.width * 0.5, f.top + f.height * 0.55)
    ..quadraticBezierTo(f.left, f.top + f.height * 0.8, f.left + f.width * 0.72, f.top + f.height * 0.86);
  final dash = Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6..color = const Color(0xFF8A2A1A);
  for (final m in route.computeMetrics()) {
    for (var d = 0.0; d < m.length; d += 9) {
      canvas.drawPath(m.extractPath(d, d + 5), dash);
    }
  }
  final x = Offset(f.left + f.width * 0.72, f.top + f.height * 0.86);
  final xp = Paint()..strokeWidth = 3..color = const Color(0xFFB0201A);
  canvas.drawLine(x.translate(-6, -6), x.translate(6, 6), xp);
  canvas.drawLine(x.translate(6, -6), x.translate(-6, 6), xp);
  final c = Offset(f.right - f.width * 0.16, f.top + f.height * 0.12);
  final r = f.width * 0.1;
  canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2..color = const Color(0xFF5A3A1A));
  canvas.drawPath(Path()..moveTo(c.dx, c.dy - r)..lineTo(c.dx + 3, c.dy)..lineTo(c.dx, c.dy + r)..lineTo(c.dx - 3, c.dy)..close(), Paint()..color = const Color(0xFF5A3A1A));
  // Eskimiş kenar gölgesi.
  canvas.drawRect(f, Paint()..shader = RadialGradient(colors: const [Color(0x00000000), Color(0x555A3A1A)], stops: const [0.6, 1]).createShader(f));
}

bool _tableArena(String a) => a == 'table' || a == 'dessert';

/// Sofra: ahşap masa üstünde örtü. Tabaklar her yemeğin altına ayrı çizilir
/// (bkz. [_paintDishes]); ortada tek boş tabak yok.
void _paintTable(Canvas canvas, Rect f, bool dessert) {
  // Ahşap masa kenarı.
  canvas.drawRect(f, Paint()..color = const Color(0xFF6A4228));
  final cloth = f.deflate(6);
  // Yemek: kırmızı-beyaz kareli köy sofrası örtüsü; tatlı: krem dantel örtü.
  canvas.drawRRect(RRect.fromRectAndRadius(cloth, const Radius.circular(10)), Paint()..color = dessert ? const Color(0xFFF6EBDD) : const Color(0xFFF4EEE6));
  canvas.save();
  canvas.clipRRect(RRect.fromRectAndRadius(cloth, const Radius.circular(10)));
  final s = cloth.width / 8;
  final band = Paint()..color = dessert ? const Color(0x33E08A9A) : const Color(0x66C8322E);
  for (var x = cloth.left; x < cloth.right; x += s * 2) {
    canvas.drawRect(Rect.fromLTWH(x, cloth.top, s, cloth.height), band);
  }
  for (var y = cloth.top; y < cloth.bottom; y += s * 2) {
    canvas.drawRect(Rect.fromLTWH(cloth.left, y, cloth.width, s), band);
  }
  canvas.restore();
  // Örtü kenarında ince dikiş.
  final seam = Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = dessert ? const Color(0x88C86A8A) : const Color(0x88A0201C);
  final inner = RRect.fromRectAndRadius(cloth.deflate(4), const Radius.circular(8));
  for (final m in (Path()..addRRect(inner)).computeMetrics()) {
    for (var d = 0.0; d < m.length; d += 6) {
      canvas.drawPath(m.extractPath(d, d + 3), seam);
    }
  }
}

/// Sofradaki her yemeğin altına kendi kabı: pizza tahtası, burger tahtası,
/// çorba kâsesi, oval servis tabağı, düz tabak. Tatlıda: pasta altlığı, tatlı
/// tabakları. [box] kutu boyu; kap kutudan biraz büyük çizilir.
/// Yemeğin türüne göre kabı: 0 pizza tahtası, 1 burger tahtası, 2 kâse,
/// 3 oval servis tabağı, 4 taş tabak, 5 pasta altlığı, 6 tatlı tabağı,
/// 7 cam kâse. Boş yuvada sıraya göre seçilir (sofra dolu görünsün).
int _dishKind(Item? it, int i, bool dessert) {
  if (it == null) return dessert ? i % 3 + 5 : i % 5;
  final n = it.trName.toLowerCase();
  bool has(List<String> w) => w.any(n.contains);
  if (dessert) {
    if (has(['pasta', 'cheesecake', 'tiramisu', 'kek', 'turta', 'sufle', 'brownie', 'profiterol', 'ekler', 'magnolia'])) return 5;
    if (has(['sütlaç', 'muhallebi', 'puding', 'dondurma', 'aşure', 'keşkül', 'güllaç', 'tavuk göğsü', 'trileçe', 'kazandibi', 'panna', 'krem', 'mousse', 'sorbe'])) return 7;
    if (has(['karpuz', 'kiraz', 'çilek', 'üzüm', 'yaban', 'nar', 'böğürtlen', 'ahududu', 'dut'])) return 7;
    return 6;
  }
  if (has(['pizza', 'pide', 'lahmacun', 'hamur', 'gözleme', 'tortilla', 'lavaş', 'bazlama', 'pita'])) return 0;
  if (has(['burger', 'tost', 'dürüm', 'sandviç', 'ekmek', 'simit', 'kumpir', 'hot dog', 'taco', 'waffle', 'krep', 'pankek', 'ekmeği'])) return 1;
  if (has(['çorba', 'ramen', 'pho', 'güveç', 'mantı', 'makarna', 'spagetti', 'penne', 'erişte', 'pilav', 'risotto', 'paella', 'kuru fasulye', 'nohut', 'menemen', 'çay', 'kahve', 'ayran', 'salep', 'boza', 'şalgam', 'zeytin', 'bal ve', 'reçel', 'kaymak', 'sos', 'curry', 'köri'])) return 2;
  if (has(['sushi', 'steak', 'biftek', 'peynir', 'kaşar', 'sucuk', 'pastırma', 'balık', 'somon', 'midye'])) return 4;
  return 3; // kebap, köfte, döner, karnıyarık… oval servis tabağı
}

void _paintDishes(Canvas canvas, List<Offset> centers, double box, List<int> dishes) {
  // Her kap, dalgalı kenarı ve gölgesi dahil yuvanın (box × box) içinde kalır:
  // dış yarıçap en fazla R; gölge için 2 pay ayrılır.
  final R = box / 2 - 2;
  final shadow = Paint()..color = const Color(0x44000000)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);
  final rim = Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2..color = const Color(0x33000000);
  const porcelain = Color(0xFFFDFBF7), wood = Color(0xFFB07A44), woodDark = Color(0xFF7A4E26), slate = Color(0xFF3A3A40);
  void round(Offset c, double rad, Color fill, {Color? ring}) {
    canvas.drawCircle(c.translate(0, 1), rad, shadow);
    canvas.drawCircle(c, rad, Paint()..color = fill);
    canvas.drawCircle(c, rad, rim);
    if (ring != null) canvas.drawCircle(c, rad * 0.74, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.4..color = ring);
  }
  for (var i = 0; i < centers.length; i++) {
    final c = centers[i];
    final kind = i < dishes.length ? dishes[i] : i % 5;
    switch (kind) {
      case 0: // Pizza tahtası: yuvarlak ahşap, sapı köşeye doğru; hepsi R içinde.
        final r = R * 0.8;
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(-pi / 4);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(r * 0.6, -r * 0.14, R, r * 0.14), Radius.circular(r * 0.14)), Paint()..color = woodDark);
        canvas.restore();
        round(c, r, wood, ring: woodDark.withValues(alpha: 0.5));
      case 1: // Burger tahtası: köşeleri yuvarlak kare ahşap + kâğıt.
        final b = Rect.fromCenter(center: c, width: R * 1.9, height: R * 1.7);
        canvas.drawRRect(RRect.fromRectAndRadius(b.shift(const Offset(0, 1)), Radius.circular(R * 0.2)), shadow);
        canvas.drawRRect(RRect.fromRectAndRadius(b, Radius.circular(R * 0.2)), Paint()..color = wood);
        canvas.drawRRect(RRect.fromRectAndRadius(b, Radius.circular(R * 0.2)), rim);
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(-0.2);
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: R * 1.2, height: R * 1.2), Paint()..color = const Color(0xFFEFE3C8));
        canvas.restore();
      case 2: // Çorba kâsesi: derin, iç gölgeli.
        round(c, R, porcelain);
        canvas.drawCircle(c, R * 0.76, Paint()..shader = RadialGradient(colors: const [Color(0xFFEDE6DA), Color(0xFFC9BFAF)]).createShader(Rect.fromCircle(center: c, radius: R * 0.76)));
      case 3: // Oval servis tabağı (kebap, döner…).
        final o = Rect.fromCenter(center: c, width: R * 2, height: R * 1.45);
        canvas.drawOval(o.shift(const Offset(0, 1)), shadow);
        canvas.drawOval(o, Paint()..color = porcelain);
        canvas.drawOval(o, rim);
        canvas.drawOval(o.deflate(R * 0.18), Paint()..style = PaintingStyle.stroke..strokeWidth = 1.4..color = const Color(0x66B8962E));
      case 4: // Taş servis tabağı (siyah arduvaz).
        final b = Rect.fromCenter(center: c, width: R * 2, height: R * 1.4);
        canvas.drawRRect(RRect.fromRectAndRadius(b.shift(const Offset(0, 1)), Radius.circular(R * 0.12)), shadow);
        canvas.drawRRect(RRect.fromRectAndRadius(b, Radius.circular(R * 0.12)), Paint()..color = slate);
      case 5: // Pasta altlığı: dantelli kenar; dantel dahil dış yarıçap R.
        final r = R / 1.16;
        for (var k = 0; k < 16; k++) {
          final a = k * pi / 8;
          canvas.drawCircle(c + Offset(cos(a), sin(a)) * r, r * 0.16, Paint()..color = const Color(0xFFFFFFFF));
        }
        round(c, r, porcelain, ring: const Color(0x66E08A9A));
      case 6: // Altın kenarlı tatlı tabağı.
        round(c, R, porcelain, ring: const Color(0xAAD8B65C));
      default: // Cam tatlı kâsesi.
        round(c, R * 0.95, const Color(0xDDE8F4F8), ring: const Color(0x55FFFFFF));
    }
  }
}

/// Ofis / ekip odası: toplantı masası, sandalyeler, beyaz tahta.
void _paintOffice(Canvas canvas, Rect f) {
  canvas.drawRect(f, Paint()..color = const Color(0xFF4A505A));
  const s = 16.0;
  for (var y = f.top; y < f.bottom; y += s) {
    for (var x = f.left; x < f.right; x += s) {
      canvas.drawRect(Rect.fromLTWH(x, y, s, s), Paint()..style = PaintingStyle.stroke..strokeWidth = 0.6..color = const Color(0x22FFFFFF));
    }
  }
  final board = Rect.fromLTWH(f.left + f.width * 0.15, f.top + 6, f.width * 0.7, f.height * 0.1);
  canvas.drawRect(board, Paint()..color = const Color(0xFFEEF0F2));
  canvas.drawRect(board, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = const Color(0xFF9AA0A8));
  final table = Rect.fromCenter(center: f.center.translate(0, f.height * 0.06), width: f.width * 0.42, height: f.height * 0.56);
  canvas.drawRRect(RRect.fromRectAndRadius(table, Radius.circular(table.width / 2)), Paint()..shader = _vgrad(table, const [Color(0xFF8A5A34), Color(0xFF5A3A1E)]));
  for (var k = 0; k < 4; k++) {
    final y = table.top + table.height * (0.2 + 0.2 * k);
    for (final x in [table.left - 8, table.right + 8]) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: 10, height: 12), const Radius.circular(3)), Paint()..color = const Color(0xFF22262C));
    }
  }
}

/// Terk edilmiş kamp: yeşilimsi sisli gece, kuru ağaçlar, yırtık çadırlar,
/// sönmek üzere bir kamp ateşi ve yıkık tel örgü çit.
void _paintCamp(Canvas canvas, Rect f) {
  canvas.drawRect(f, Paint()..shader = _vgrad(f, const [Color(0xFF0E1612), Color(0xFF1E2A1E), Color(0xFF2A2A1A)]));
  canvas.drawCircle(Offset(f.left + f.width * 0.72, f.top + f.height * 0.1), f.width * 0.08, Paint()..color = const Color(0xFFD8E0B8));
  canvas.drawCircle(Offset(f.left + f.width * 0.72, f.top + f.height * 0.1), f.width * 0.22,
      Paint()..shader = RadialGradient(colors: const [Color(0x40C8E0A0), Color(0x00C8E0A0)]).createShader(Rect.fromCircle(center: Offset(f.left + f.width * 0.72, f.top + f.height * 0.1), radius: f.width * 0.22)));
  final horizon = f.top + f.height * 0.3;
  // Kuru çam siluetleri.
  final tree = Paint()..color = const Color(0xFF080C08);
  for (var k = 0; k < 7; k++) {
    final x = f.left + f.width * (k / 6);
    final th = f.height * (0.1 + (k * 37 % 5) * 0.02);
    canvas.drawPath(Path()..moveTo(x - 9, horizon)..lineTo(x, horizon - th)..lineTo(x + 9, horizon)..close(), tree);
  }
  // Toprak zemin.
  final ground = Rect.fromLTRB(f.left, horizon, f.right, f.bottom);
  canvas.drawRect(ground, Paint()..shader = _vgrad(ground, const [Color(0xFF3A3424), Color(0xFF26221A)]));
  final rnd = Random(13);
  for (var k = 0; k < 40; k++) {
    final o = Offset(f.left + rnd.nextDouble() * f.width, horizon + rnd.nextDouble() * ground.height);
    canvas.drawCircle(o, rnd.nextDouble() * 1.5 + 0.5, Paint()..color = const Color(0x30000000));
  }
  // Yırtık çadırlar.
  void tent(double x, double y, double s, Color c) {
    final b = Offset(f.left + f.width * x, f.top + f.height * y);
    final w = f.width * 0.26 * s, h = f.height * 0.1 * s;
    canvas.drawPath(Path()..moveTo(b.dx - w / 2, b.dy)..lineTo(b.dx, b.dy - h)..lineTo(b.dx + w / 2, b.dy)..close(), Paint()..color = c);
    canvas.drawPath(Path()..moveTo(b.dx - w * 0.1, b.dy)..lineTo(b.dx, b.dy - h * 0.6)..lineTo(b.dx + w * 0.14, b.dy)..close(), Paint()..color = const Color(0xFF0A0C08));
    canvas.drawLine(Offset(b.dx + w * 0.2, b.dy - h * 0.35), Offset(b.dx + w * 0.32, b.dy - h * 0.15), Paint()..strokeWidth = 1..color = const Color(0x88000000));
  }
  tent(0.22, 0.42, 1, const Color(0xFF4A5A34));
  tent(0.8, 0.5, 0.85, const Color(0xFF5A4A2A));
  // Kamp ateşi: kor ve sıcak ışık.
  final fire = Offset(f.center.dx, f.top + f.height * 0.7);
  canvas.drawCircle(fire, f.width * 0.3, Paint()..shader = RadialGradient(colors: const [Color(0x55F2782A), Color(0x00F2782A)]).createShader(Rect.fromCircle(center: fire, radius: f.width * 0.3)));
  final log = Paint()..strokeWidth = 4..strokeCap = StrokeCap.round..color = const Color(0xFF3A2414);
  canvas.drawLine(fire.translate(-10, 4), fire.translate(10, -2), log);
  canvas.drawLine(fire.translate(-10, -2), fire.translate(10, 4), log);
  canvas.drawPath(Path()..moveTo(fire.dx - 5, fire.dy)..quadraticBezierTo(fire.dx, fire.dy - 14, fire.dx + 5, fire.dy)..close(), Paint()..color = const Color(0xFFF2A03A));
  for (var k = 0; k < 6; k++) {
    final a = k * pi / 3;
    canvas.drawCircle(fire + Offset(cos(a) * 13, sin(a) * 6), 2.6, Paint()..color = const Color(0xFF55585A));
  }
  // Yıkık tel örgü çit (altta) ve uyarı tabelası.
  final fy = f.bottom - f.height * 0.1;
  final post = Paint()..strokeWidth = 2..color = const Color(0xFF5A5A52);
  final wire = Paint()..strokeWidth = 0.7..color = const Color(0x99A0A090);
  for (var k = 0; k <= 5; k++) {
    final x = f.left + f.width * k / 5;
    final lean = k == 3 ? 8.0 : 0.0;
    canvas.drawLine(Offset(x, f.bottom), Offset(x + lean, fy - 6), post);
  }
  for (var x = f.left; x < f.right; x += 5) {
    if (x > f.left + f.width * 0.5 && x < f.left + f.width * 0.66) continue; // yırtık kısım
    canvas.drawLine(Offset(x, fy), Offset(x + 5, f.bottom), wire);
    canvas.drawLine(Offset(x + 5, fy), Offset(x, f.bottom), wire);
  }
  final sign = Rect.fromCenter(center: Offset(f.left + f.width * 0.2, fy - 4), width: f.width * 0.2, height: 10);
  canvas.save();
  canvas.translate(sign.center.dx, sign.center.dy);
  canvas.rotate(-0.12);
  canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: sign.width, height: sign.height), Paint()..color = const Color(0xFFB89A2A));
  for (var x = -sign.width / 2; x < sign.width / 2; x += 6) {
    canvas.drawLine(Offset(x, sign.height / 2), Offset(x + 4, -sign.height / 2), Paint()..strokeWidth = 2..color = const Color(0xFF1A1A1A));
  }
  canvas.restore();
  // Yerde yeşil zehirli sis.
  canvas.drawRect(ground, Paint()..shader = _vgrad(ground, const [Color(0x0090D070), Color(0x3090D070)]));
}

/// Boks ringi: koyu önlük, açık kanvas, köşe direkleri ve üç sıra halat.
void _paintRing(Canvas canvas, Rect f) {
  canvas.drawRect(f, Paint()..color = const Color(0xFF14161A));
  final m = f.shortestSide * 0.08;
  final c = f.deflate(m);
  canvas.drawRect(
    c,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF3C6FB0), Color(0xFF285490)],
      ).createShader(c),
  );
  // Ortada logo dairesi.
  canvas.drawCircle(c.center, c.shortestSide * 0.22, Paint()..color = Colors.white.withValues(alpha: 0.08));
  canvas.drawCircle(c.center, c.shortestSide * 0.22, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2..color = Colors.white.withValues(alpha: 0.25));
  // Halatlar: kırmızı, beyaz, mavi (dıştan içe).
  const ropes = [Color(0xFFD32F2F), Color(0xFFEDEDED), Color(0xFF1E5FB0)];
  for (var k = 0; k < 3; k++) {
    final r = c.deflate(k * 3.0 + 1);
    canvas.drawRect(r, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = ropes[k]);
  }
  // Köşe direkleri ve minderleri: kırmızı, mavi, iki nötr beyaz.
  final posts = [(c.topLeft, const Color(0xFFD32F2F)), (c.bottomRight, const Color(0xFF1E5FB0)), (c.topRight, Colors.white), (c.bottomLeft, Colors.white)];
  for (final (o, col) in posts) {
    canvas.drawCircle(o, 6, Paint()..color = const Color(0xFF9EA4AC));
    canvas.drawCircle(o, 4, Paint()..color = col);
  }
}

/// MMA kafesi: siyah zemin, sekizgen kanvas, tel örgü çit.
void _paintCage(Canvas canvas, Rect f) {
  canvas.drawRect(f, Paint()..color = const Color(0xFF0E0F12));
  final c = f.center;
  final rx = f.width / 2 - 6, ry = f.height / 2 - 6;
  Path oct(double sx, double sy) {
    final p = Path();
    for (var k = 0; k < 8; k++) {
      final a = pi / 8 + k * pi / 4;
      final o = Offset(c.dx + cos(a) * sx / cos(pi / 8), c.dy + sin(a) * sy / cos(pi / 8));
      k == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    return p..close();
  }

  final floor = oct(rx, ry);
  canvas.drawPath(
    floor,
    Paint()
      ..shader = RadialGradient(colors: const [Color(0xFF4A4D54), Color(0xFF2A2C30)]).createShader(f),
  );
  // Ortada amblem ve köşe sponsor şeritleri.
  canvas.drawCircle(c, f.shortestSide * 0.2, Paint()..color = const Color(0x22FFFFFF));
  canvas.drawCircle(c, f.shortestSide * 0.2, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2..color = const Color(0x55D8B65C));
  canvas.drawRect(Rect.fromCenter(center: c.translate(0, -ry * 0.6), width: rx * 0.9, height: 6), Paint()..color = const Color(0x33D32F2F));
  canvas.drawRect(Rect.fromCenter(center: c.translate(0, ry * 0.6), width: rx * 0.9, height: 6), Paint()..color = const Color(0x331E5FB0));
  // Tel örgü: kalın kenar + ince çapraz desen.
  canvas.save();
  canvas.clipPath(Path.combine(PathOperation.difference, oct(rx + 6, ry + 6), oct(rx - 2, ry - 2)));
  final mesh = Paint()..strokeWidth = 0.7..color = const Color(0x99B0B4BA);
  for (var d = -f.height; d < f.width + f.height; d += 5) {
    canvas.drawLine(Offset(f.left + d, f.top), Offset(f.left + d - f.height, f.bottom), mesh);
    canvas.drawLine(Offset(f.left + d - f.height, f.top), Offset(f.left + d, f.bottom), mesh);
  }
  canvas.restore();
  canvas.drawPath(oct(rx - 2, ry - 2), Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = const Color(0xFF1A1A1C));
  canvas.drawPath(oct(rx + 6, ry + 6), Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = const Color(0xFF6A6E74));
}

/// Sinema sahnesi: kadife perdeler, ahşap sahne, spot ışıkları, altın çerçeve.
void _paintCinema(Canvas canvas, Rect f) {
  // Arka: perde arkası karanlık ve hafif ışıklı perde.
  canvas.drawRect(
    f,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF5A1018), Color(0xFF2A070C)],
      ).createShader(f),
  );
  // Ahşap sahne zemini (alt bölüm, perspektif tahtalar).
  final stageTop = f.top + f.height * 0.72;
  final stage = Rect.fromLTRB(f.left, stageTop, f.right, f.bottom);
  canvas.drawRect(
    stage,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF8A5A30), Color(0xFF4A2C14)],
      ).createShader(stage),
  );
  final plank = Paint()..strokeWidth = 0.8..color = const Color(0x40000000);
  for (var k = 0; k <= 10; k++) {
    final x = f.left + f.width * k / 10;
    canvas.drawLine(Offset(f.center.dx + (x - f.center.dx) * 0.6, stageTop), Offset(x, f.bottom), plank);
  }
  canvas.drawLine(Offset(f.left, stageTop), Offset(f.right, stageTop), Paint()..strokeWidth = 2..color = const Color(0xFFD8B65C));
  // Spot ışıkları: yukarıdan sahneye düşen konik ışık.
  for (final x in [0.25, 0.5, 0.75]) {
    final top = Offset(f.left + f.width * x, f.top);
    final p = Path()
      ..moveTo(top.dx - 3, top.dy)
      ..lineTo(top.dx + 3, top.dy)
      ..lineTo(top.dx + f.width * 0.16, f.bottom - f.height * 0.06)
      ..lineTo(top.dx - f.width * 0.16, f.bottom - f.height * 0.06)
      ..close();
    canvas.drawPath(
      p,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0x55FFF1C8), const Color(0x08FFF1C8)],
        ).createShader(f),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(top.dx, f.bottom - f.height * 0.08), width: f.width * 0.3, height: f.height * 0.06),
      Paint()..color = const Color(0x30FFF1C8),
    );
  }
  // Yan perdeler: kıvrımlı kadife.
  for (final left in [true, false]) {
    final cw = f.width * 0.16;
    final r = left ? Rect.fromLTWH(f.left, f.top, cw, f.height) : Rect.fromLTWH(f.right - cw, f.top, cw, f.height);
    canvas.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          colors: const [Color(0xFF7A0E1A), Color(0xFFB01E2C), Color(0xFF6A0A14), Color(0xFFA01826), Color(0xFF5A0810)],
          tileMode: TileMode.mirror,
        ).createShader(Rect.fromLTWH(r.left, r.top, cw / 1.5, r.height)),
    );
    canvas.drawRect(r, Paint()..shader = LinearGradient(begin: left ? Alignment.centerLeft : Alignment.centerRight, end: left ? Alignment.centerRight : Alignment.centerLeft, colors: const [Color(0x00000000), Color(0x66000000)]).createShader(r));
  }
  // Üst saçak: altın püsküllü bordo şerit.
  final val = Rect.fromLTWH(f.left, f.top, f.width, f.height * 0.07);
  canvas.drawRect(val, Paint()..color = const Color(0xFF8A1020));
  canvas.drawLine(val.bottomLeft, val.bottomRight, Paint()..strokeWidth = 2..color = const Color(0xFFD8B65C));
  for (var x = f.left + 4; x < f.right; x += 8) {
    canvas.drawCircle(Offset(x, val.bottom + 2), 1.6, Paint()..color = const Color(0xFFE6C36A));
  }
}

/// Basketbol: parke tahtalar, boyalı pota alanları, orta yuvarlak, üçlük yayları.
void _paintCourt(Canvas canvas, Rect f, Paint white) {
  final plank = Paint()..strokeWidth = 0.6..color = const Color(0x30000000);
  for (var x = f.left; x < f.right; x += 7) {
    canvas.drawLine(Offset(x, f.top), Offset(x, f.bottom), plank);
  }
  final c = f.deflate(6);
  canvas.drawRect(c, white);
  canvas.drawLine(Offset(c.left, c.center.dy), Offset(c.right, c.center.dy), white);
  canvas.drawCircle(c.center, c.width * 0.16, white);
  canvas.drawCircle(c.center, c.width * 0.16, Paint()..color = const Color(0x33B03A2E));
  final kw = c.width * 0.34, kh = c.height * 0.2;
  for (final top in [true, false]) {
    final key = Rect.fromLTWH(c.center.dx - kw / 2, top ? c.top : c.bottom - kh, kw, kh);
    canvas.drawRect(key, Paint()..color = const Color(0x66B03A2E));
    canvas.drawRect(key, white);
    final arc = Rect.fromCenter(center: Offset(c.center.dx, top ? c.top : c.bottom), width: c.width * 0.86, height: c.height * 0.56);
    canvas.drawArc(arc, top ? 0 : pi, pi, false, white);
    canvas.drawCircle(Offset(c.center.dx, top ? c.top + 6 : c.bottom - 6), 3, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.4..color = const Color(0xFFE07A2E));
  }
}

/// Tenis: toprak kort, çift/tek çizgileri, servis kareleri ve file.
void _paintTennis(Canvas canvas, Rect f, Paint white) {
  final c = f.deflate(f.width * 0.1);
  canvas.drawRect(c, white);
  final single = c.deflate(c.width * 0.12).inflate(0);
  canvas.drawLine(Offset(single.left, c.top), Offset(single.left, c.bottom), white);
  canvas.drawLine(Offset(single.right, c.top), Offset(single.right, c.bottom), white);
  for (final f2 in [-1, 1]) {
    final y = c.center.dy + f2 * c.height * 0.27;
    canvas.drawLine(Offset(single.left, y), Offset(single.right, y), white);
  }
  canvas.drawLine(Offset(c.center.dx, c.center.dy - c.height * 0.27), Offset(c.center.dx, c.center.dy + c.height * 0.27), white);
  // File: gölgeli koyu şerit.
  canvas.drawLine(Offset(c.left - 4, c.center.dy + 2), Offset(c.right + 4, c.center.dy + 2), Paint()..strokeWidth = 3..color = const Color(0x55000000));
  canvas.drawLine(Offset(c.left - 4, c.center.dy), Offset(c.right + 4, c.center.dy), Paint()..strokeWidth = 2.5..color = const Color(0xFFF2F2F2));
}

/// Mini alanın hafif tema çizgileri: kategoriye göre saha, savan, dalga, yörünge...
void _fieldDecor(Canvas canvas, Size size, String arena, Paint lp) {
  final r = Offset.zero & size;
  final w = size.width, h = size.height;
  final fill = Paint()..color = lp.color.withValues(alpha: lp.color.a * 0.6);
  switch (arena) {
    case 'pitch' || 'tournament':
      canvas.drawRRect(RRect.fromRectAndRadius(r.deflate(2), const Radius.circular(6)), lp);
      canvas.drawLine(Offset(2, h / 2), Offset(w - 2, h / 2), lp);
      canvas.drawCircle(r.center, size.shortestSide * 0.16, lp);
      final bw = w * 0.44, bh = h * 0.12;
      canvas.drawRect(Rect.fromLTWH(r.center.dx - bw / 2, 2, bw, bh), lp);
      canvas.drawRect(Rect.fromLTWH(r.center.dx - bw / 2, h - 2 - bh, bw, bh), lp);
    case 'wild':
      // Su birikintisi ve çevresinde patika halkası.
      canvas.drawOval(Rect.fromCenter(center: r.center, width: w * 0.42, height: h * 0.26), lp);
      canvas.drawOval(Rect.fromCenter(center: r.center, width: w * 0.86, height: h * 0.8), lp..strokeWidth = 0.8);
      for (var k = 0; k < 6; k++) {
        final x = w * (0.15 + 0.14 * k);
        canvas.drawLine(Offset(x, h - 3), Offset(x - 2, h - 9), lp);
        canvas.drawLine(Offset(x, h - 3), Offset(x + 2, h - 8), lp);
      }
    case 'ocean':
      for (var row = 0; row < 3; row++) {
        final y = h * (0.25 + 0.25 * row);
        final p = Path()..moveTo(0, y);
        for (var x = 0.0; x <= w; x += 4) {
          p.lineTo(x, y + sin(x / w * pi * 4 + row) * h * 0.04);
        }
        canvas.drawPath(p, lp);
      }
    case 'sky':
      for (final (cx, cy, s) in [(0.2, 0.3, 1.0), (0.78, 0.7, 0.8), (0.5, 0.08, 0.6)]) {
        final c = Offset(w * cx, h * cy);
        final u = w * 0.07 * s;
        canvas.drawArc(Rect.fromCircle(center: c, radius: u), pi, pi, false, lp);
        canvas.drawArc(Rect.fromCircle(center: c + Offset(u * 1.3, u * 0.3), radius: u * 0.7), pi, pi, false, lp);
        canvas.drawLine(c + Offset(-u, 0), c + Offset(u * 2, u * 0.3), lp);
      }
    case 'space':
      canvas.drawOval(Rect.fromCenter(center: r.center, width: w * 0.9, height: h * 0.55), lp);
      canvas.drawOval(Rect.fromCenter(center: r.center, width: w * 0.5, height: h * 0.3), lp);
      final rnd = Random(3);
      for (var k = 0; k < 18; k++) {
        canvas.drawCircle(Offset(rnd.nextDouble() * w, rnd.nextDouble() * h), rnd.nextDouble() * 1.1 + 0.4, fill);
      }
    case 'stage':
      canvas.drawLine(Offset(0, h * 0.82), Offset(w, h * 0.82), lp);
      for (final x in [0.2, 0.5, 0.8]) {
        final p = Path()
          ..moveTo(w * x, 0)
          ..lineTo(w * (x - 0.12), h * 0.82)
          ..lineTo(w * (x + 0.12), h * 0.82)
          ..close();
        canvas.drawPath(p, Paint()..color = lp.color.withValues(alpha: lp.color.a * 0.35));
      }
    case 'city':
      final base = h - 2;
      final p = Path()..moveTo(0, base);
      final rnd = Random(5);
      var x = 0.0;
      while (x < w) {
        final bw = w * (0.06 + rnd.nextDouble() * 0.08), bh = h * (0.1 + rnd.nextDouble() * 0.22);
        p
          ..lineTo(x, base - bh)
          ..lineTo(x + bw, base - bh)
          ..lineTo(x + bw, base);
        x += bw;
      }
      canvas.drawPath(p, lp);
      canvas.drawLine(Offset(0, h / 2), Offset(w, h / 2), lp..strokeWidth = 0.8);
      canvas.drawLine(Offset(w / 2, 0), Offset(w / 2, h), lp);
    case 'garage' || 'house' || 'gameroom':
      // Park yeri / oda çizgileri.
      canvas.drawRRect(RRect.fromRectAndRadius(r.deflate(2), const Radius.circular(6)), lp);
      for (final fx in [0.33, 0.67]) {
        canvas.drawLine(Offset(w * fx, 2), Offset(w * fx, h * 0.3), lp);
        canvas.drawLine(Offset(w * fx, h * 0.7), Offset(w * fx, h - 2), lp);
      }
    case 'kingdom' || 'realm' || 'haunted':
      // Sur ve mazgallar.
      final y = h * 0.62;
      final p = Path()..moveTo(2, y);
      for (var x = 2.0; x < w - 2; x += w / 12) {
        p
          ..lineTo(x, y - h * 0.05)
          ..lineTo(x + w / 24, y - h * 0.05)
          ..lineTo(x + w / 24, y)
          ..lineTo(x + w / 12, y);
      }
      canvas.drawPath(p, lp);
      canvas.drawRect(Rect.fromLTRB(2, y, w - 2, h - 2), lp);
    case 'map':
      final p = Path()
        ..moveTo(w * 0.05, h * 0.05)
        ..quadraticBezierTo(w * 0.9, 0, w * 0.95, h * 0.45)
        ..quadraticBezierTo(w * 0.6, h * 0.8, w * 0.05, h);
      for (final m in p.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 9) {
          canvas.drawPath(m.extractPath(d, d + 4), lp);
        }
      }
    case 'table' || 'dessert':
      canvas.drawOval(Rect.fromCenter(center: r.center, width: w * 0.92, height: h * 0.86), lp);
      canvas.drawOval(Rect.fromCenter(center: r.center, width: w * 0.3, height: h * 0.24), lp);
    default:
      canvas.drawRRect(RRect.fromRectAndRadius(r.deflate(2), const Radius.circular(10)), lp);
      canvas.drawCircle(r.center, size.shortestSide * 0.2, lp);
  }
}

/// Diğer kategorilerin sade, koyu zeminleri. Kartlar okunsun diye düşük
/// kontrastlı çizilir; ayrıntılar kenarlarda ve alt kısımda kalır.
class _ArenaPainter extends CustomPainter {
  const _ArenaPainter(this.arena);
  final String arena;

  void _gradient(Canvas canvas, Rect rect, List<Color> colors) => canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
      ).createShader(rect),
  );

  void _glow(Canvas canvas, Offset c, double r, Color color) => canvas.drawCircle(
    c,
    r,
    Paint()
      ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
          .createShader(Rect.fromCircle(center: c, radius: r)),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width, h = size.height;
    final rnd = Random(arena.hashCode & 0xffff);
    switch (arena) {
      case 'space':
        _gradient(canvas, rect, const [Color(0xFF0A0B1E), Color(0xFF120E2A), Color(0xFF07070F)]);
        _glow(canvas, Offset(w * 0.15, h * 0.2), w * 0.6, const Color(0x2A7B5CFF));
        _glow(canvas, Offset(w * 0.9, h * 0.75), w * 0.5, const Color(0x1E3FA9F5));
        for (var i = 0; i < 160; i++) {
          final o = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h);
          canvas.drawCircle(
            o,
            rnd.nextDouble() * 1.2 + 0.3,
            Paint()..color = Colors.white.withValues(alpha: 0.15 + rnd.nextDouble() * 0.45),
          );
        }
        // Halkalı gezegen, sağ üstte.
        final pc = Offset(w * 0.86, h * 0.06);
        canvas.drawCircle(pc, w * 0.09, Paint()..color = const Color(0xFF2A2350));
        canvas.save();
        canvas.translate(pc.dx, pc.dy);
        canvas.rotate(-0.35);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: w * 0.32, height: w * 0.07),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = const Color(0x66B9A6FF),
        );
        canvas.restore();
      case 'ocean':
        _gradient(canvas, rect, const [Color(0xFF06283A), Color(0xFF041C2C), Color(0xFF020B14)]);
        // Yüzeyden süzülen ışık huzmeleri.
        for (var i = 0; i < 5; i++) {
          final x = w * (0.1 + 0.2 * i);
          final p = Path()
            ..moveTo(x, 0)
            ..lineTo(x + w * 0.06, 0)
            ..lineTo(x + w * 0.2, h * 0.7)
            ..lineTo(x + w * 0.1, h * 0.7)
            ..close();
          canvas.drawPath(
            p,
            Paint()
              ..shader = const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x1A9FE8FF), Color(0x009FE8FF)],
              ).createShader(rect),
          );
        }
        final bub = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x339FE8FF);
        for (var i = 0; i < 40; i++) {
          canvas.drawCircle(
            Offset(rnd.nextDouble() * w, h * (0.2 + rnd.nextDouble() * 0.8)),
            1.5 + rnd.nextDouble() * 3,
            bub,
          );
        }
        // Dipte kum ve yosun.
        final sand = Path()..moveTo(0, h * 0.9);
        for (var x = 0.0; x <= w; x += 8) {
          sand.lineTo(x, h * 0.9 - h * 0.012 * sin(x / 41));
        }
        sand
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close();
        canvas.drawPath(sand, Paint()..color = const Color(0xAA05121A));
        final weed = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = const Color(0x5531A37A);
        for (final x in [0.06, 0.1, 0.9, 0.95]) {
          final p = Path()..moveTo(w * x, h);
          for (var k = 1; k <= 6; k++) {
            p.lineTo(w * x + sin(k * 1.3) * 6, h - k * h * 0.025);
          }
          canvas.drawPath(p, weed);
        }
      case 'sky':
        _gradient(canvas, rect, const [Color(0xFF0E2A4A), Color(0xFF173A5C), Color(0xFF0B1A2C)]);
        _glow(canvas, Offset(w * 0.82, h * 0.05), w * 0.5, const Color(0x33FFD58A));
        final cloud = Paint()..color = const Color(0x14FFFFFF);
        for (var i = 0; i < 7; i++) {
          final c = Offset(rnd.nextDouble() * w, h * (0.15 + rnd.nextDouble() * 0.85));
          final u = w * (0.06 + rnd.nextDouble() * 0.06);
          canvas.drawOval(Rect.fromCenter(center: c, width: u * 4, height: u * 1.1), cloud);
          canvas.drawCircle(c + Offset(-u * 0.6, -u * 0.4), u * 0.7, cloud);
          canvas.drawCircle(c + Offset(u * 0.5, -u * 0.5), u * 0.9, cloud);
        }
      case 'city':
        _gradient(canvas, rect, const [Color(0xFF0D1224), Color(0xFF141A30), Color(0xFF0A0C14)]);
        _glow(canvas, Offset(w * 0.5, h), w * 0.8, const Color(0x22FF8A3D));
        // Alt kısımda şehir silüeti ve yanan pencereler.
        var x = 0.0;
        final bld = Paint()..color = const Color(0xFF080A12);
        final win = Paint()..color = const Color(0x55FFD27A);
        while (x < w) {
          final bw = w * (0.07 + rnd.nextDouble() * 0.08), bh = h * (0.08 + rnd.nextDouble() * 0.16);
          final r = Rect.fromLTWH(x, h - bh, bw - 2, bh);
          canvas.drawRect(r, bld);
          for (var wy = r.top + 6; wy < h - 6; wy += 9) {
            for (var wx = r.left + 4; wx < r.right - 4; wx += 7) {
              if (rnd.nextDouble() < 0.3) canvas.drawRect(Rect.fromLTWH(wx, wy, 3, 4), win);
            }
          }
          x += bw;
        }
      case 'kingdom' || 'realm' || 'haunted':
        final haunted = arena == 'haunted';
        _gradient(
          canvas,
          rect,
          haunted
              ? const [Color(0xFF120C1C), Color(0xFF1A1226), Color(0xFF07060B)]
              : const [Color(0xFF1A1426), Color(0xFF221830), Color(0xFF0C0A10)],
        );
        // Ay.
        final moon = Offset(w * 0.84, h * 0.06);
        _glow(canvas, moon, w * 0.35, haunted ? const Color(0x2290FF9A) : const Color(0x26FFE7B0));
        canvas.drawCircle(moon, w * 0.05, Paint()..color = haunted ? const Color(0x66C8FFD0) : const Color(0x66FFF1CC));
        // Alt kısımda kale silüeti.
        final cas = Paint()..color = const Color(0xEE07050A);
        final base = h * 0.9;
        canvas.drawRect(Rect.fromLTRB(0, base, w, h), cas);
        for (final (cx, tw, th) in [(0.12, 0.1, 0.12), (0.88, 0.1, 0.12), (0.5, 0.14, 0.09)]) {
          final r = Rect.fromLTWH(w * cx - w * tw / 2, base - h * th, w * tw, h * th);
          canvas.drawRect(r, cas);
          for (var k = 0; k < 3; k++) {
            canvas.drawRect(Rect.fromLTWH(r.left + k * r.width / 2.5, r.top - 6, r.width / 5, 6), cas);
          }
          if (!haunted) {
            canvas.drawLine(
              Offset(r.center.dx, r.top - 6),
              Offset(r.center.dx, r.top - 22),
              Paint()
                ..strokeWidth = 1.5
                ..color = const Color(0xEE07050A),
            );
            canvas.drawRect(Rect.fromLTWH(r.center.dx, r.top - 22, 10, 6), Paint()..color = const Color(0x88B8323C));
          }
        }
        if (haunted) {
          final fog = Paint()..color = const Color(0x10C8FFD0);
          for (var i = 0; i < 6; i++) {
            canvas.drawOval(
              Rect.fromCenter(
                center: Offset(rnd.nextDouble() * w, h * (0.75 + rnd.nextDouble() * 0.2)),
                width: w * 0.6,
                height: h * 0.04,
              ),
              fog,
            );
          }
        }
      case 'garage':
        _gradient(canvas, rect, const [Color(0xFF16181C), Color(0xFF1C1F24), Color(0xFF0C0D10)]);
        // Tavan lambaları ve beton zemin çizgileri.
        for (final x in [0.25, 0.75]) {
          _glow(canvas, Offset(w * x, 0), w * 0.45, const Color(0x1FCFE8FF));
        }
        final stripe = Paint()
          ..strokeWidth = 3
          ..color = const Color(0x22E6B53A);
        for (var i = 1; i < 4; i++) {
          canvas.drawLine(Offset(w * i / 4, h * 0.88), Offset(w * i / 4, h), stripe);
        }
        canvas.drawLine(Offset(0, h * 0.88), Offset(w, h * 0.88), stripe..strokeWidth = 2);
        // Uyarı bandı, en altta.
        for (var x = -20.0; x < w; x += 24) {
          final p = Path()
            ..moveTo(x, h)
            ..lineTo(x + 12, h)
            ..lineTo(x + 22, h - 8)
            ..lineTo(x + 10, h - 8)
            ..close();
          canvas.drawPath(p, Paint()..color = const Color(0x33E6B53A));
        }
      case 'stage':
        _gradient(canvas, rect, const [Color(0xFF14081C), Color(0xFF1C0C24), Color(0xFF09040C)]);
        // Spot ışıkları üstten.
        for (final (x, c) in [
          (0.15, const Color(0x22FF4FD8)),
          (0.5, const Color(0x22FFE08A)),
          (0.85, const Color(0x2244C8FF)),
        ]) {
          final p = Path()
            ..moveTo(w * x - 6, 0)
            ..lineTo(w * x + 6, 0)
            ..lineTo(w * x + w * 0.22, h)
            ..lineTo(w * x - w * 0.22, h)
            ..close();
          canvas.drawPath(
            p,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [c, c.withValues(alpha: 0)],
              ).createShader(rect),
          );
        }
        // Perdeler kenarlarda.
        final cur = Paint()..color = const Color(0x66500A1E);
        for (final left in [true, false]) {
          for (var k = 0; k < 3; k++) {
            final x0 = left ? k * w * 0.02 : w - (k + 1) * w * 0.02;
            canvas.drawRect(Rect.fromLTWH(x0, 0, w * 0.018, h), cur);
          }
        }
      case 'map':
        _gradient(canvas, rect, const [Color(0xFF14202A), Color(0xFF182630), Color(0xFF0A1016)]);
        // Enlem-boylam çizgileri ve kesik rota.
        final grid = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x12FFFFFF);
        for (var i = 1; i < 6; i++) {
          canvas.drawLine(Offset(0, h * i / 6), Offset(w, h * i / 6), grid);
        }
        for (var i = 1; i < 4; i++) {
          canvas.drawLine(Offset(w * i / 4, 0), Offset(w * i / 4, h), grid);
        }
        final route = Path()
          ..moveTo(w * 0.05, h * 0.92)
          ..cubicTo(w * 0.4, h * 0.7, w * 0.1, h * 0.3, w * 0.95, h * 0.1);
        final rp = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0x33E6B53A);
        for (final m in route.computeMetrics()) {
          for (var d = 0.0; d < m.length; d += 14) {
            canvas.drawPath(m.extractPath(d, d + 7), rp);
          }
        }
        // Pusula gülü, sol üstte.
        final cc = Offset(w * 0.1, h * 0.07);
        final cp = Paint()..color = const Color(0x33E6B53A);
        for (var k = 0; k < 4; k++) {
          final a = k * pi / 2;
          canvas.drawPath(
            Path()
              ..moveTo(cc.dx + cos(a) * 16, cc.dy + sin(a) * 16)
              ..lineTo(cc.dx + cos(a + 0.5) * 4, cc.dy + sin(a + 0.5) * 4)
              ..lineTo(cc.dx + cos(a - 0.5) * 4, cc.dy + sin(a - 0.5) * 4)
              ..close(),
            cp,
          );
        }
      default: // 'table' || 'dessert'
        // Ahşap masa.
        _gradient(canvas, rect, const [Color(0xFF22160E), Color(0xFF2A1B10), Color(0xFF120B06)]);
        final grain = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x14000000);
        for (var y = 0.0; y < h; y += 7) {
          final p = Path()..moveTo(0, y);
          for (var x = 0.0; x <= w; x += 10) {
            p.lineTo(x, y + sin(x / 53 + y) * 2);
          }
          canvas.drawPath(p, grain);
        }
        for (var y = h / 6; y < h; y += h / 6) {
          canvas.drawLine(
            Offset(0, y),
            Offset(w, y),
            Paint()
              ..color = const Color(0x22000000)
              ..strokeWidth = 2,
          );
        }
        _glow(canvas, Offset(w / 2, h * 0.45), w * 0.8, const Color(0x18FFC27A));
    }
    _vignette(canvas, rect, 0.65);
  }

  @override
  bool shouldRepaint(_ArenaPainter o) => o.arena != arena;
}

/// Piksel tarzı küçük aşağı ok (diziliş seçimi).
class _PixelChevron extends CustomPainter {
  const _PixelChevron(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    final u = size.width / 8;
    // 8x5 piksel: üstten daralan V.
    const rows = [
      [0, 1, 6, 7],
      [1, 2, 5, 6],
      [2, 3, 4, 5],
      [3, 4],
    ];
    for (var y = 0; y < rows.length; y++) {
      for (final x in rows[y]) {
        canvas.drawRect(Rect.fromLTWH(x * u, y * u * 1.2, u, u * 1.2), p);
      }
    }
  }

  @override
  bool shouldRepaint(_PixelChevron o) => o.color != color;
}


/// Sahadaki bir yuvanın büyük kartı: görsel, ad, rol ve açıklama.
Future<void> showSlotItem(BuildContext context, Item it, Category category, Color accent) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: true,
  barrierLabel: it.name,
  barrierColor: const Color(0xB3000000),
  transitionDuration: const Duration(milliseconds: 180),
  transitionBuilder: (_, a, _, child) => ScaleTransition(
    scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
    child: FadeTransition(opacity: a, child: child),
  ),
  pageBuilder: (ctx, _, _) {
    final w = min(MediaQuery.sizeOf(ctx).width * 0.78, 340.0);
    return Center(
      child: GestureDetector(
        onTap: () => Navigator.pop(ctx),
        child: Material(
          color: Colors.transparent,
          child: CustomPaint(painter: PixelPanelPainter(3, const Color(0xFF17151B), rampGold), child: Container(
            width: w,
            padding: const EdgeInsets.all(12),
            
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: w - 24,
                  height: (w - 24) * 1.05,
                  child: LotArt(item: it, category: category, mystery: false, radius: 14),
                ),
                const SizedBox(height: 12),
                Text(
                  it.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white),
                ),
                if (it.role != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    L(it.role!).replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase(),
                    style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 11, letterSpacing: 2, fontWeight: FontWeight.w900, color: accent),
                  ),
                ],
                if (Rating.of(it) != null) ...[
                  const SizedBox(height: 8),
                  FittedBox(fit: BoxFit.scaleDown, child: RatingLine(it)),
                ],
                const SizedBox(height: 8),
                Text(
                  it.description,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xCCFFFFFF), height: 1.3),
                ),
                const SizedBox(height: 4),
              ],
            ),
          )),
        ),
      ),
    );
  },
);

/// Arka plan çizimini mat bir katmana alır: doygunluk düşer, hafif
/// koyulaşır. Neon zeminlerin göz yormaması için.
void paintMatte(Canvas canvas, Size size, void Function() draw) {
  const s = 0.55, k = 0.82;
  const r = 0.2126 * (1 - s), g = 0.7152 * (1 - s), bl = 0.0722 * (1 - s);
  canvas.saveLayer(Offset.zero & size, Paint()..colorFilter = const ColorFilter.matrix([
    (r + s) * k, g * k, bl * k, 0, 0,
    r * k, (g + s) * k, bl * k, 0, 0,
    r * k, g * k, (bl + s) * k, 0, 0,
    0, 0, 0, 1, 0,
  ]));
  draw();
  canvas.restore();
}


/// Havuz dairesinin merkezini bu kutunun yerel koordinatına çevirir
/// (çizimden sonra ölçülür; konum değişirse yeniden hesaplanır).
class _PoolLocal extends StatefulWidget {
  const _PoolLocal({required this.poolKey, required this.builder});
  final GlobalKey? poolKey;
  final Widget Function(Offset? poolCenter) builder;
  @override
  State<_PoolLocal> createState() => _PoolLocalState();
}

class _PoolLocalState extends State<_PoolLocal> {
  Offset? _pc;

  void _measure(_) {
    if (!mounted || widget.poolKey == null) return;
    final me = context.findRenderObject() as RenderBox?;
    final pool = widget.poolKey!.currentContext?.findRenderObject() as RenderBox?;
    if (me == null || pool == null || !me.hasSize || !pool.hasSize) return;
    final c = me.globalToLocal(pool.localToGlobal(pool.size.center(Offset.zero)));
    if (_pc == null || (c - _pc!).distance > 1) setState(() => _pc = c);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.poolKey != null) WidgetsBinding.instance.addPostFrameCallback(_measure);
    return widget.builder(_pc);
  }
}
