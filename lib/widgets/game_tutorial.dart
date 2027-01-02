import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import '../app/config.dart';
import 'sprites.dart';
import 'salon.dart' show cevizle, plakaYolu;

/// Bir oyunun nasıl oynandığı: başlık, simge ve 3-4 kısa satır.
class GameHelp {
  const GameHelp(this.title, this.sprite, this.lines);
  final String title, sprite;
  final List<String> lines;
}

final gameHelps = <String, GameHelp>{
  'football': GameHelp(L('Futbol'), 'ball', [
    L('Sol alttaki joystick ile oyuncunu yönet.'),
    L('ŞUT: basılı tut, güç dolsun. Çok abanırsan ve uzaktan vurursan top dışarı gider; ceza sahasına yaklaş.'),
    L('PAS: arkadaşına ver, koşanın önüne atar. Kanattan verirsen orta olur, arkadaşın kafa vurur.'),
    L('Top sendeyken ÇALIM: rakibin yanından sıyrıl. KOŞ ve ÇALIM enerji harcar.'),
    L('KAP: rakipten topu al; arkadan girersen faul olabilir.'),
    L('Top rakipteyken PAS tuşu DEĞİŞTİR olur: bas, başka oyuncunu yönet. Oyuncuna dokunarak da geçersin.'),
    L('Reyting: hızlı oyuncu kaçar, şutu iyi olan bitirir, güçlü olan topu kaptırmaz.'),
    L('Yarı sonunda ek süre verilir; hakem süren atak bitmeden düdük çalmaz.'),
    L('Berabere biterse uzatma, o da biterse penaltılar.'),
  ]),
  'waterpolo': GameHelp(L('Su topu'), 'volley', [
    L('Boneler ve suyun üstündeki halkalar takım rengidir; altın halka yönettiğin oyuncudur.'),
    L('Her çeyrek yüzme yarışıyla başlar: topa ilk ulaşan hücum eder.'),
    L('Hücum süresi 20 saniye. Süre dolmadan ŞUT at, yoksa top rakibe geçer.'),
    L('PAS: arkadaşına at. KAP: rakipten topu al. YÜZ: hızlan.'),
    L('4 çeyrek oynanır. Uzatma yok: berabere biterse penaltılar. Penaltıda nişanı kaydır, ŞUT\'a bas.'),
  ]),
  'hockey': GameHelp(L('Buz hokeyi'), 'ball', [
    L('Sol alttaki joystick ile oyuncunu yönet.'),
    L('Taç ve aut yok: disk bandlardan seker, oyun durmaz.'),
    L('ŞUT: basılı tut, güç dolsun. PAS ile arkadaşını bul, KAP ile diski al.'),
    L('3 periyot oynanır. Uzatmada ilk gol kazanır; gol olmazsa penaltılar.'),
  ]),
  'handball': GameHelp(L('Hentbol'), 'ball', [
    L('Sol alttaki joystick ile oyuncunu yönet.'),
    L('Kale önündeki mavi alana yalnız kaleci girer: şutu çizginin dışından at.'),
    L('ŞUT: basılı tut, güç dolsun. PAS ile boş arkadaşını bul, KAP ile topu al.'),
    L('2 yarı oynanır. Berabere biterse uzatma, o da biterse 7 metre atışları.'),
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
    L('Joystick\'i ileri tut, araç yolu hafifçe kendisi izler. Keskin virajda FREN, düzlükte NİTRO kullan.'),
    L('Pist dışına çıkarsan yavaşlarsın.'),
  ]),
  'combat': GameHelp(L('Dövüş'), 'glove', [
    L('Joystick ile hareket et, rakibe yaklaş.'),
    L('Kırmızı tuş hızlı, turuncu tuş sert vurur. Joystick\'i yukarı itip basarsan kafaya, aşağı itip basarsan karaciğere ya da bacağa gider.'),
    L('Üst üste bas: kombo olur. Boşa sallarsan yorulur, yavaşlarsın.'),
    L('BLOK\'u basılı tut: darbe azalır. Joystick\'i iterken BLOK\'a basarsan kaçarsın; hemen ardından vuruşun çok daha sert olur.'),
    L('MMA, güreş ve judoda rakibi kavra, fırlat, yere al. Kilit başlayınca hızlı hızlı bas: sıkmak da kurtulmak da öyle.'),
    L('MMA\'da üstteyken: düz vurursan kafaya, aşağı iterek vurursan karaciğere. KİLİT düz boğar; yukarı üçgen boğma, yana Kimura, aşağı kol kilidi. Alttaysan TERS DÖN ile üste geçmeyi dene.'),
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
  'pingpong': GameHelp(L('Masa tenisi'), 'tennis', [
    L('Joystick ile masanın arkasında sağa sola kay.'),
    L('Top senin tarafında sekince VUR; joystick yönü topun gideceği yeri seçer.'),
    L('LOB topu yüksekten aşırır. 7 sayıyı alan kazanır.'),
  ]),
  'surf': GameHelp(L('Sörf'), 'fish', [
    L('Joystick ile dalgada yukarı aşağı kay: her iniş çıkış hız kazandırır.'),
    L('Tepeye çıkınca FİGÜR yeşile döner: o an bas, puanı al.'),
    L('Beyaz köpüğe yakın durmak çok puan getirir ama seni yutarsa düşersin.'),
  ]),
  'skate': GameHelp(L('Kaykay'), 'star', [
    L('Rampanın dibindeki yeşil bölgede POMPA: daha yükseğe çıkarsın.'),
    L('Havadayken DÖN\'e basılı tut; tahta düz gelince (180, 360, 540) bırak.'),
    L('Yan inersen düşersin. Aynı figürü tekrarlamak az puan getirir.'),
  ]),
  'horse': GameHelp(L('Binicilik'), 'flag', [
    L('Atın kendiliğinden koşar. Joystick yukarı hızlandırır, aşağı yavaşlatır.'),
    L('Engele yaklaşınca ZIPLA tuşu yanıp söner: o an bas.'),
    L('Devirdiğin her engel süreye 4 saniye ekler.'),
  ]),
  'sail': GameHelp(L('Yelken'), 'fish', [
    L('Joystick ile gitmek istediğin yönü göster. Sarı ok sıradaki şamandırayı gösterir.'),
    L('Rüzgâra karşı düz gidilmez: bir sağa bir sola çapraz git.'),
    L('Kenar noktaları dolunca ASIL: kısa süre hızlanırsın.'),
  ]),
  'pentathlon': GameHelp(L('Modern pentatlon'), 'medal', [
    L('Eskrim: ŞİMDİ yazısını bekle, hemen bas. Erken basarsan ceza alırsın.'),
    L('Yüzme ve koşu: iki yandaki tuşlara sırayla bas.'),
    L('Binicilik: engelden hemen önce ZIPLA. Atış: ibre yeşildeyken ATIŞ, beş hedef vur.'),
  ]),
  'climb': GameHelp(L('Spor tırmanış'), 'flag', [
    L('Sıradaki tutamak sarı parlar: soldaysa SOL, sağdaysa SAĞ.'),
    L('Ortadaki sarı tutamakta SIÇRA.'),
    L('Yanlış tuşa basarsan kayar ve zaman kaybedersin.'),
  ]),
  'triathlon': GameHelp(L('Triatlon'), 'flame', [
    L('İki yandaki tuşlara sırayla bas. Yüzmede sakin, bisiklette ve koşuda daha hızlı.'),
    L('Yeni bölüme gelince DEĞİŞTİR\'e bas, yoksa bekler durursun.'),
    L('ATAK kısa süre hız verir ama gücünü yer; sona sakla.'),
  ]),
  'snowboard': GameHelp(L('Snowboard'), 'star', [
    L('Joystick ile sağa sola kay, bayrakların arasından geç.'),
    L('Kapıyı kaçırırsan yavaşlarsın.'),
    L('Rampaya gelirken FİGÜR\'e bas: temiz inince hızlanırsın.'),
  ]),
  'skijump': GameHelp(L('Kayakla atlama'), 'flag', [
    L('Rampanın ucunda SIÇRA: ne kadar uca yakın, o kadar iyi.'),
    L('Havada joystick\'i yukarı aşağı oynat, denge ibresini ortada tut.'),
    L('Yere yaklaşınca İNİŞ yeşile döner: basarsan stil puanı alırsın.'),
  ]),
  'beast': GameHelp(L('Hayvan Dövüşü'), 'paw', [
    L('Joystick ile dolaş. Kırmızı tuş hızlı vurur, turuncu tuş atılıp devirir.'),
    L('Rakibin altı kızarınca vuracak: KAÇ ya da ondan önce vur, kritik olur.'),
    L('Altın tuş dolunca hayvanına özel hamle: kükreme, zehir, deprem…'),
    L('Maçtan önce takımından bir hayvan seç. İki raunt alan kazanır.'),
  ]),
  'emu': GameHelp(L('Karakter Kapışması'), 'paw', [
    L('Kırmızı tuşa art arda bas: sol, sağ, aparkat. Aparkat havaya kaldırır, havadayken vurup kombo yap. Çok vuran yorulur.'),
    L("KALKAN korur, tam vuruş anında basarsan rakip sersemler. KALKAN basılıyken joystick'i çekersen sıyrılırsın."),
    L('TEKME kalkanı kırar, YERE AL kalkanı tanımaz. Üstteyken yumruk yağdır; alttaysan art arda basıp kurtul.'),
    L('ÖZEL GÜÇ dolunca her karakter bambaşka bir şey yapar. Üç raunt var: pes ettiren ya da çok raunt alan kazanır.'),
  ]),
  'hero': GameHelp(L('Kahraman Dövüşü'), 'mask', [
    L('Joystick ile dolaş. Kırmızı tuş yumruk, turuncu tuş rakibi deviren tekme.'),
    L('Rakibin altı kızarınca vuracak: KAÇ ya da ondan önce vur, kritik olur.'),
    L('Altın tuş dolunca süper güç: ışın, fırtına, gök inişi…'),
    L('Maçtan önce takımından bir savaşçı seç. İki raunt alan kazanır.'),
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
    return Stack(children: [CustomPaint(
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
                      style: TextStyle(fontFamily: 'Baloo2', fontSize: 13, letterSpacing: 2, color: rampGold[3])),
                  const SizedBox(height: 2),
                  Text(help.title.toUpperCase(),
                      style: TextStyle(
                        fontFamily: 'Baloo2',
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
            // Küçük telefonda ve yan ekranda yazılar kayar, BAŞLA hep görünür.
            Flexible(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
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
                            style: TextStyle(fontFamily: 'Baloo2', fontSize: 14, color: rampGold[0])),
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
            ]))),
            const SizedBox(height: 16),
            PixelButton(label: L('ANLADIM, BAŞLA'), onTap: onDone),
          ],
        ),
      ),
    ),
      PixelCloseButton.positioned(u: u, onTap: onDone),
    ]);
  }
}

/// Emote tarzı piksel panel: kademeli köşe, koyu kontur, renkli çerçeve, sol üst ışık.
class PixelPanelPainter extends CustomPainter {
  PixelPanelPainter(this.u, this.fill, this.ramp, {this.thin = false});
  final double u;
  final Color fill;
  final List<Color> ramp;
  final bool thin;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final k = u * (thin ? 2.0 : 3.2);
    final govde = cevizle(fill);
    if (!thin) canvas.drawPath(plakaYolu(r.shift(Offset(0, u * 2)), k), Paint()..color = const Color(0x80000000));
    // Maden çerçeve: üstte parlak, altta koyu (ışık salonun tavanından).
    canvas.drawPath(plakaYolu(r, k), Paint()..color = const Color(0xFF120B07));
    canvas.drawPath(
      plakaYolu(r.deflate(u * .4), k),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [ramp[4], ramp[3], ramp[1], ramp[2]],
          stops: const [0, .35, .8, 1],
        ).createShader(r),
    );
    final ic = r.deflate(u * 1.25);
    canvas.drawPath(
      plakaYolu(ic, k),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(govde, Colors.white, .09)!, govde, Color.lerp(govde, Colors.black, .2)!],
          stops: const [0, .45, 1],
        ).createShader(ic),
    );
    // Büyük panellerde içte ikinci, ince pirinç çizgi.
    if (!thin && size.shortestSide > 70) {
      canvas.drawPath(
        plakaYolu(r.deflate(u * 2.3), k),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = ramp[3].withValues(alpha: .45),
      );
    }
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
                      fontFamily: 'Baloo2',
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

/// Piksel pencerelerin sağ üst köşesindeki kapatma tuşu. Çerçevenin içinde kalır.
/// Bir `Stack` içinde `PixelCloseButton.positioned(...)` ile kullanılır.
class PixelCloseButton extends StatefulWidget {
  const PixelCloseButton({super.key, this.onTap, this.size = 30});
  final VoidCallback? onTap;
  final double size;

  /// Çerçeve kalınlığı [u] olan bir panelin köşesine yerleştirir.
  static Widget positioned({required double u, VoidCallback? onTap, double size = 30}) =>
      Positioned(top: u * 3 + 6, right: u * 3 + 6, child: PixelCloseButton(onTap: onTap, size: size));

  @override
  State<PixelCloseButton> createState() => _PixelCloseButtonState();
}

class _PixelCloseButtonState extends State<PixelCloseButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return Semantics(
      button: true,
      label: L('Kapat'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap ?? () => Navigator.of(context).maybePop(),
        child: Padding(
          // Dokunma alanı görünen tuştan biraz geniş.
          padding: const EdgeInsets.all(4),
          child: SizedBox(
            width: s,
            height: s,
            child: CustomPaint(painter: _CloseXPainter(_down)),
          ),
        ),
      ),
    );
  }
}

class _CloseXPainter extends CustomPainter {
  _CloseXPainter(this.down);
  final bool down;

  @override
  void paint(Canvas canvas, Size size) {
    // Pirinç halkalı kırmızı mine düğme.
    final c = size.center(Offset(0, down ? 1.5 : 0)), r = size.width / 2;
    final kare = Rect.fromCircle(center: c, radius: r);
    if (!down) canvas.drawCircle(c + const Offset(0, 2), r, Paint()..color = const Color(0x80000000));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFBE58E), Color(0xFF9A6C0E)])
            .createShader(kare),
    );
    canvas.drawCircle(
      c,
      r * .82,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.3, -.5),
          radius: 1.1,
          colors: down ? const [Color(0xFFA32A33), Color(0xFF5E1018)] : const [Color(0xFFE0525C), Color(0xFF8E1C23)],
        ).createShader(kare),
    );
    final p = Paint()
      ..color = Colors.white
      ..strokeWidth = r * .22
      ..strokeCap = StrokeCap.round;
    final d = r * .32;
    canvas.drawLine(c + Offset(-d, -d), c + Offset(d, d), p);
    canvas.drawLine(c + Offset(d, -d), c + Offset(-d, d), p);
  }

  @override
  bool shouldRepaint(_CloseXPainter old) => old.down != down;
}
