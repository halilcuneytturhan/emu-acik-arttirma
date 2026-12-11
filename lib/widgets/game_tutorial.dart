import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import '../app/config.dart';
import 'sprites.dart';

/// Bir oyunun nasıl oynandığı: başlık, simge ve 3-4 kısa satır.
class GameHelp {
  const GameHelp(this.title, this.sprite, this.lines);
  final String title, sprite;
  final List<String> lines;
}

final gameHelps = <String, GameHelp>{
  'football': GameHelp(L('Futbol'), 'ball', [
    L('Sol alttaki joystick ile oyuncunu yönet.'),
    L('ŞUT: kaleye vur. PAS: arkadaşına ver. KOŞ: basılı tutunca hızlanırsın.'),
    L('KAP: rakipten topu al. İki kez hızlı basarsan topa en yakın oyuncuna geçersin.'),
    L('Berabere biterse uzatma, o da biterse penaltılar.'),
  ]),
  'basket': GameHelp(L('Basketbol'), 'basket', [
    L('Joystick ile oyuncunu yönet.'),
    L('ŞUT: potaya at; çizginin dışından 3 sayı.'),
    L('PAS ile oyunu kur; savunmada ÇAL ile topu al, BLOK ile şutu kes.'),
  ]),
  'tennis': GameHelp(L('Tenis'), 'tennis', [
    L('Joystick ile topa doğru koş.'),
    L('Top yanına gelince VUR; LOB ile topu rakibin üstünden aşırırsın.'),
    L('Rakibin karşılayamayacağı köşelere oyna.'),
  ]),
  'volley': GameHelp(L('Voleybol'), 'ball', [
    L('Joystick ile topun altına gir.'),
    L('SMAÇ: sert vuruş. MANŞET: güvenli karşılama.'),
    L('Topu yere düşürmeden karşıya geçir.'),
  ]),
  'motor': GameHelp(L('Yarış'), 'car', [
    L('Joystick ile direksiyonu çevir.'),
    L('Araç kendiliğinden hızlanır; virajda FREN, düzlükte NİTRO kullan.'),
    L('Pist dışına çıkarsan yavaşlarsın.'),
  ]),
  'combat': GameHelp(L('Dövüş'), 'glove', [
    L('Joystick ile hareket et, rakibe yaklaş.'),
    L('İki vuruş tuşu var (branşa göre YUMRUK/KROŞE, TEKME/DÖNER, KAVRA/FIRLAT, HAMLE/ATAK): ilki hızlı, ikincisi daha sert ama gücünü tüketir.'),
    L('MMA ve güreşte YERE AL ile rakibin bacaklarına dal: yere düşen rakip birkaç saniye savunmasız kalır, üstten vurursun.'),
    L('BLOK\'u basılı tut: gelen darbe azalır, yere alma denemesini de savuşturabilirsin.'),
    L('Nakavt olmazsa isabet puanı çok olan kazanır.'),
  ]),
  'athletics': GameHelp(L('Yarış'), 'flame', [
    L('SOL ve SAĞ tuşlarına sırayla bas: ne kadar hızlı, o kadar hızlı koşarsın.'),
    L('Aynı tuşa iki kez basarsan ritim bozulur.'),
    L('ATAK tuşu kısa süre hız verir; dikkat, güç biter.'),
  ]),
  'swimming': GameHelp(L('Yüzme'), 'fish', [
    L('SOL ve SAĞ tuşlarına sırayla basarak kulaç at.'),
    L('Oksijen biterse yavaşlarsın: NEFES ile doldur.'),
    L('Duvara gelince DÖNÜŞ\'e zamanında bas.'),
  ]),
  'archery': GameHelp(L('Nişan'), 'star', [
    L('Joystick ile nişan al.'),
    L('Tuşu basılı tut, çubuk yeşildeyken bırak.'),
    L('Rüzgâra dikkat: hedefi biraz kaydırarak dengele.'),
  ]),
  'arena': GameHelp(L('Arena Düellosu'), 'sword', [
    L('Her raundda bir kartını seç.'),
    L('SALDIR, SAVUN ya da karakterine özel hamle: zamanlama barında ibre yeşildeyken bas.'),
    L('Uçabilenler joystick ile yükselip alçalabilir.'),
  ]),
  'quiz': GameHelp(L('Bil Bakalım'), 'mystery', [
    L('Fotoğrafa (ya da ipucuna) bak, dört seçenekten doğrusuna dokun.'),
    L('Ne kadar hızlı bilirsen o kadar çok puan: 10 saniyen var.'),
    L('8 soru sonunda en çok doğru bilen kazanır.'),
  ]),
  'millionaire': GameHelp(L('Bilgi Merdiveni'), 'trophy', [
    L('Sorular masaya seçtiğiniz kartlardan gelir: dört şıktan doğrusuna dokun, rakibin de ayrı cevaplıyor.'),
    L('10 soru, her soru merdivende bir basamak: sorular zorlaştıkça puan 100\'den 32.000\'e çıkar.'),
    L('Jokerler maçta birer kez: 50:50 iki yanlışı siler, SEYİRCİ yüzdeleri gösterir.'),
  ]),
};

/// Oyunun ilk açılışında bir kez kontrolleri anlatır.
Future<void> showGameTutorialOnce(BuildContext context, String key) async {
  final help = gameHelps[key];
  if (help == null) return;
  final prefs = AppSettings.instance.prefs;
  if (prefs.getBool('tut_$key') ?? false) return;
  await prefs.setBool('tut_$key', true);
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierColor: const Color(0xCC000000),
    builder: (c) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 26),
      child: _PixelTutorial(help: help, onDone: () => Navigator.pop(c)),
    ),
  );
}

/// Emote paketiyle aynı piksel dil: kademeli köşeli koyu panel, altın
/// çerçeve, sol üstten ışık, piksel rozetli ikon, numaralı piksel kareler.
class _PixelTutorial extends StatelessWidget {
  const _PixelTutorial({required this.help, required this.onDone});
  final GameHelp help;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    const u = 3.0;
    return CustomPaint(
      painter: PixelPanelPainter(u, const Color(0xFF1A1522), rampGold),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              SizedBox(
                width: 58,
                height: 58,
                child: CustomPaint(
                  painter: PixelPanelPainter(u, const Color(0xFF2A2233), rampGold, thin: true),
                  child: Center(child: Sprite(help.sprite, size: 38, shadow: false)),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(L('NASIL OYNANIR'),
                      style: TextStyle(fontFamily: L('PixelifySans'), fontSize: 13, letterSpacing: 2, color: rampGold[3])),
                  const SizedBox(height: 2),
                  Text(help.title.toUpperCase(),
                      style: TextStyle(
                        fontFamily: L('PixelifySans'),
                        fontSize: 24,
                        height: 1.05,
                        color: Colors.white,
                        shadows: [Shadow(color: rampGold[0], offset: const Offset(2, 2))],
                      )),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            Row(children: List.generate(
                24, (i) => Expanded(child: Container(height: u, color: i.isEven ? rampGold[1] : Colors.transparent)))),
            const SizedBox(height: 12),
            for (var i = 0; i < help.lines.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: CustomPaint(
                      painter: PixelPanelPainter(2, rampGold[2], [Colors.black, ...rampGold.skip(1)], thin: true),
                      child: Center(
                        child: Text('${i + 1}',
                            style: TextStyle(fontFamily: L('PixelifySans'), fontSize: 14, color: rampGold[0])),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(help.lines[i],
                          style: const TextStyle(fontSize: 14.5, height: 1.35, color: Color(0xFFEDE6F2))),
                    ),
                  ),
                ]),
              ),
            const SizedBox(height: 16),
            PixelButton(label: L('ANLADIM, BAŞLA'), onTap: onDone),
          ],
        ),
      ),
    );
  }
}

/// Emote tarzı piksel panel: kademeli köşe, koyu kontur, renkli çerçeve, sol üst ışık.
class PixelPanelPainter extends CustomPainter {
  PixelPanelPainter(this.u, this.fill, this.ramp, {this.thin = false});
  final double u;
  final Color fill;
  final List<Color> ramp;
  final bool thin;

  // Kademeli piksel köşeli dikdörtgen.
  void _stepped(Canvas c, Rect r, double s, Paint p) {
    c.drawRect(Rect.fromLTRB(r.left + 2 * s, r.top, r.right - 2 * s, r.bottom), p);
    c.drawRect(Rect.fromLTRB(r.left + s, r.top + s, r.right - s, r.bottom - s), p);
    c.drawRect(Rect.fromLTRB(r.left, r.top + 2 * s, r.right, r.bottom - 2 * s), p);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    if (!thin) _stepped(canvas, r.shift(Offset(0, u * 2)), u, Paint()..color = const Color(0x99000000));
    _stepped(canvas, r, u, Paint()..color = const Color(0xFF0B0A0E));
    _stepped(canvas, r.deflate(u), u, Paint()..color = ramp[thin ? 2 : 1]);
    _stepped(canvas, r.deflate(u * 2), u, Paint()..color = fill);
    // Sol üstten ışık, alttan gölge
    final inner = r.deflate(u * 2);
    canvas.drawRect(Rect.fromLTWH(inner.left + 2 * u, inner.top, inner.width * 0.45, u), Paint()..color = ramp[4].withValues(alpha: 0.55));
    canvas.drawRect(Rect.fromLTWH(inner.left, inner.top + 2 * u, u, inner.height * 0.3), Paint()..color = ramp[4].withValues(alpha: 0.35));
    canvas.drawRect(Rect.fromLTWH(inner.left + 2 * u, inner.bottom - u, inner.width - 4 * u, u), Paint()..color = const Color(0x55000000));
  }

  @override
  bool shouldRepaint(PixelPanelPainter o) => o.fill != fill || o.u != u;
}

/// Emote tarzı piksel düğme (altın varsayılan).
class PixelButton extends StatefulWidget {
  const PixelButton({super.key, required this.label, required this.onTap, this.ramp = rampGold, this.height = 54, this.fontSize = 18, this.width});
  final String label;
  final VoidCallback onTap;
  final List<Color> ramp;
  final double height, fontSize;
  final double? width;
  @override
  State<PixelButton> createState() => _PixelButtonState();
}

class _PixelButtonState extends State<PixelButton> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    const u = 3.0;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        widget.onTap();
      },
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: Stack(children: [
          Positioned.fill(
            top: _down ? u * 2 : 0,
            bottom: _down ? 0 : u * 2,
            child: CustomPaint(
              painter: PixelPanelPainter(u, _down ? widget.ramp[2] : widget.ramp[3], widget.ramp, thin: true),
              child: Center(
                child: Text(widget.label,
                    style: TextStyle(
                      fontFamily: L('PixelifySans'),
                      fontSize: widget.fontSize,
                      letterSpacing: 2,
                      color: widget.ramp[0],
                      shadows: [Shadow(color: widget.ramp[5], offset: const Offset(1, 1))],
                    )),
              ),
            ),
          ),
          if (!_down)
            Positioned(left: u * 2, right: u * 2, bottom: 0, height: u * 2, child: Container(color: widget.ramp[0])),
        ]),
      ),
    );
  }
}

/// Maç sonu gibi pencereler için emote tarzı piksel kart (ortalanmış, dar).
class PixelCard extends StatelessWidget {
  const PixelCard({super.key, required this.child, this.maxWidth = 330});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: maxWidth),
    child: CustomPaint(
      painter: PixelPanelPainter(3, const Color(0xF21A1522), rampGold),
      child: Padding(padding: const EdgeInsets.fromLTRB(22, 18, 22, 20), child: child),
    ),
  );
}
