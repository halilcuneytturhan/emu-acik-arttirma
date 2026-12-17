import 'dart:math';

import 'package:flutter/material.dart';

import '../app/fonts.dart';
import '../core/models.dart';
import '../match/player_look.dart';
import '../match/tournament_screen.dart' show PixelFramePainter;
import '../widgets/sprites.dart';

/// Spor dallarının mini oyun türleri. Benzer branşlar aynı oyunu paylaşır
/// (ör. yüzme ve kürek de bir ritim yarışıdır), görünüm branşa göre değişir.
enum SportKind {
  basketball('BASKETBOL'),
  tennis('TENİS'),
  race('YARIŞ'),
  fight('DÖVÜŞ'),
  motor('MOTOR'),
  archery('OKÇULUK'),
  lift('HALTER');

  const SportKind(this.title);
  final String title;
}

/// Spor kategorileri: kartlar branşa göre mini oyunlarda karşılaşır.
bool isSportsCategory(Category c) => const {
  'other_sports',
  'olympic_sports',
  'volleyball_stars',
  'fencing_stars',
  'weightlifting_stars',
  'gymnastics_stars',
  'hockey_stars',
  'handball_stars',
  'waterpolo_stars',
  'ski_stars',
  'skating_stars',
  'archery_stars',
  'cycling_stars',
  'rowing_stars',
  'curling_stars',
  'basketball_stars',
  'tennis_stars',
  'motorsport_stars',
  'combat_stars',
  'boxing_stars',
  'mma_stars',
  'wrestling_stars',
  'judo_stars',
  'taekwondo_stars',
  'athletics_stars',
  'swimming_stars',
}.contains(c.id);

String _low(String s) => s
    .replaceAll('İ', 'i')
    .replaceAll('I', 'ı')
    .toLowerCase()
    .replaceAll('ı', 'i')
    .replaceAll('ş', 's')
    .replaceAll('ğ', 'g')
    .replaceAll('ü', 'u')
    .replaceAll('ö', 'o')
    .replaceAll('ç', 'c');

/// Kartın branşı: önce `role` (Basketbol, Tenis…), olmazsa adı
/// (olimpik kategoride kartın kendisi branştır: "Atletizm 100 metre").
String branchOf(Item it) {
  final r = it.role ?? '';
  final generic = {'bireysel', 'takim', 'kis', 'su', ''};
  return generic.contains(_low(r)) ? it.name : r;
}

/// Branş adı → mini oyun.
SportKind sportOf(String branch) {
  final b = _low(branch);
  bool has(List<String> ws) => ws.any(b.contains);
  if (has(['masa tenisi', 'tenis', 'voleybol', 'badminton'])) return SportKind.tennis;
  if (has(['basketbol', 'hentbol', 'hokey', 'amerikan', 'su topu', 'futbol'])) return SportKind.basketball;
  if (has(['boks', 'gures', 'eskrim', 'taekwondo', 'judo', 'karate', 'mma'])) return SportKind.fight;
  if (has(['motor', 'formula', 'ralli', 'f1'])) return SportKind.motor;
  if (has(['okculuk', 'curling', 'atici', 'dart'])) return SportKind.archery;
  if (has(['halter', 'jimnastik', 'cimnastik'])) return SportKind.lift;
  return SportKind.race; // atletizm, yüzme, kürek, bisiklet, kayak, paten…
}

/// Roundun mini oyunu ve "ev sahibi". Kartlar aynı oyunu paylaşıyorsa o oynanır.
/// Farklıysa ev sahipliği sırayla döner: tek roundlarda (1, 3, 5) senin kartının
/// branşı, çift roundlarda rakibin. Böylece iki taraf da eşit sayıda kendi
/// sahasında oynar; rakibin branşında oynayan kart %15 güç kaybeder. Bu,
/// gizli seçime strateji katar: kendi roundunda güçlü branşını, rakibin
/// roundunda çok yönlü kartını göndermek mantıklıdır.
(SportKind, String, int?) roundSport(int round, Item mine, Item theirs) {
  final a = branchOf(mine), b = branchOf(theirs);
  final ka = sportOf(a), kb = sportOf(b);
  if (ka == kb) return (ka, a, null);
  final home = round.isEven ? 0 : 1;
  return home == 0 ? (ka, a, 0) : (kb, b, 1);
}

/// Mini oyundaki bir taraf. [power] 0..10: kartın kategori puanlarından gelen
/// genel güç (uyum bonusu ve branş dışı cezası dahil).
class SportAthlete {
  const SportAthlete({required this.name, required this.power, required this.color, this.branch = ''});
  final String name;
  final double power;
  final Color color;
  final String branch;

  /// 0..1 arası güç oranı.
  double get k => (power / 10).clamp(0.0, 1.0);
}

/// Bir kare için oyuncunun girdisi: yön (-1, 0, 1), bu kare basılan tuşlar
/// ve basılı tutulan tuşlar.
class SportInput {
  const SportInput({this.dir = 0, this.tap = const {}, this.hold = const {}});
  final double dir;
  final Set<String> tap, hold;
  static const none = SportInput();
}

class SportButtonSpec {
  const SportButtonSpec(this.id, this.label, this.icon, this.color, {this.flex = 1, this.holdable = false});
  final String id, label, icon;
  final Color color;
  final int flex;
  final bool holdable;
}

class SportFloat {
  SportFloat(this.text, this.color, this.at, {this.big = false});
  final String text;
  final Color color;
  final Offset at; // 0..1 sahne koordinatı
  final bool big;
  double t = 0;
}

/// Bütün mini oyunların ortak iskeleti. Saf Dart: ekran olmadan testte
/// [step] çağrılarak oynatılabilir.
abstract class SportGame {
  SportGame(this.me, this.foe, {int? seed}) : rng = Random(seed);
  final SportAthlete me, foe;
  final Random rng;

  /// 0 sen, 1 rakip; oyun bitince dolar.
  int? winner;
  double clock = 0;
  final events = <String>[];
  final floats = <SportFloat>[];
  String? banner;
  double bannerT = 0;

  SportKind get kind;
  String get hint;
  double get duration;
  double get timeLeft => max(0, duration - clock);
  bool get done => winner != null;
  bool get usesDirection => false;
  List<SportButtonSpec> get buttons;

  /// Skor (sen, rakip) skorbordda.
  (num, num) get score;

  /// Tuşun doluluk çubuğu (bekleme süresi gibi) 0..1; 1 = hazır.
  double fill(String id) => 1;

  void say(String s, {double t = 1.0}) {
    banner = s;
    bannerT = t;
  }

  void float(String s, Color c, Offset at, {bool big = false}) => floats.add(SportFloat(s, c, at, big: big));

  void finish(int w) {
    if (winner != null) return;
    winner = w;
    events.add(w == 0 ? 'win' : 'lose');
  }

  /// Süre bitince skora göre; eşitlikte güçlü kart (o da eşitse rakip).
  void finishByScore() {
    final (a, b) = score;
    finish(a > b ? 0 : (b > a ? 1 : (me.power > foe.power ? 0 : 1)));
  }

  void step(double dt, SportInput input) {
    if (done) return;
    for (final f in floats) {
      f.t += dt;
    }
    floats.removeWhere((f) => f.t > 1.1);
    bannerT = max(0, bannerT - dt);
    clock += dt;
    // Oyun içi hız: süre gerçek saniyeyle akar, hareketler [pace] oranında.
    update(dt * pace, input);
  }

  /// Oyunun akış hızı (1 = ilk sürüm). Daha düşük = daha sakin, keyifli tempo.
  double get pace => 0.8;

  void update(double dt, SportInput input);

  /// İyi oynayan bir oyuncunun bu karedeki girdisi (testler ve demo için).
  SportInput debugBestInput();

  CustomPainter painter(double time);
}

/// Piksel blok çizim yardımcıları.
extension PixelCanvas on Canvas {
  void px(double x, double y, double w, double h, Color c) => drawRect(Rect.fromLTWH(x, y, w, h), Paint()..color = c);
}

/// Basit piksel sporcu: kafa, forma, şort, bacaklar. [pose] 0..1 koşu/kol
/// hareketi, [u] piksel boyutu, (x, y) ayak hizası ortası.
void paintAthlete(
  Canvas c,
  double x,
  double y,
  double u,
  Color kit, {
  double pose = 0,
  bool facingLeft = false,
  double arm = 0,
  Color skin = const Color(0xFFD9A066),
  String? name,
}) {
  final face = name == null ? null : faceFor(name);
  if (face != null) skin = face.look.skinColor;
  final dark = Color.lerp(kit, Colors.black, 0.45)!;
  final leg = sin(pose * pi * 2);
  final ox = x - 3 * u;
  // gölge
  c.drawOval(Rect.fromCenter(center: Offset(x, y), width: 8 * u, height: 2 * u), Paint()..color = Colors.black26);
  // bacaklar
  c.px(ox + 1 * u + leg * u, y - 4 * u, u * 1.5, 4 * u, skin);
  c.px(ox + 3.5 * u - leg * u, y - 4 * u, u * 1.5, 4 * u, skin);
  // şort
  c.px(ox + 0.5 * u, y - 6 * u, 5 * u, 2 * u, dark);
  // gövde
  c.px(ox, y - 11 * u, 6 * u, 5 * u, kit);
  c.px(ox, y - 11 * u, 6 * u, u, Color.lerp(kit, Colors.white, 0.25)!);
  // kollar
  final ay = -arm * 4 * u;
  final front = facingLeft ? ox - u : ox + 6 * u;
  final back = facingLeft ? ox + 6 * u : ox - u;
  c.px(back, y - 10 * u - leg * u * 0.5, u, 4 * u, skin);
  c.px(front, y - 10 * u + ay, u, 4 * u, skin);
  // forma numarası (bilinen sporcular: Jordan 23, Gretzky 99…)
  final no = name == null ? null : athleteNumber(name);
  if (no != null) {
    final tp = TextPainter(
      text: TextSpan(text: '$no', style: TextStyle(fontFamily: AppFonts.family, fontSize: u * 2.4, height: 1, fontWeight: FontWeight.w900, color: Colors.white)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(x - tp.width / 2, y - 9.9 * u));
  }
  // kafa: kartın kendi piksel yüzü (futboldaki gibi), yoksa sade kafa
  if (face != null) {
    final head = 6.5 * u;
    c.save();
    c.translate(x - head / 2, y - 11 * u - head * 0.92);
    c.scale(head / 13);
    c.drawPicture(face.picture);
    c.restore();
    return;
  }
  c.px(ox + 1 * u, y - 15 * u, 4 * u, 4 * u, skin);
  c.px(ox + 1 * u, y - 15 * u, 4 * u, u, const Color(0xFF3A2416));
  c.px(facingLeft ? ox + 1.5 * u : ox + 3.5 * u, y - 13.5 * u, u, u, Colors.black);
}

/// Sporcunun simgeleşmiş forma / yarış numarası.
int? athleteNumber(String name) => const {
  'Michael Jordan': 23,
  'Kareem Abdul-Jabbar': 33,
  'Magic Johnson': 32,
  'Larry Bird': 33,
  'Kobe Bryant': 24,
  "Shaquille O'Neal": 34,
  'Tim Duncan': 21,
  'Stephen Curry': 30,
  'Kevin Durant': 35,
  'Giannis Antetokounmpo': 34,
  'Nikola Jokić': 15,
  'Hakeem Olajuwon': 34,
  'Wilt Chamberlain': 13,
  'Bill Russell': 6,
  'Dirk Nowitzki': 41,
  'Luka Dončić': 77,
  'Victor Wembanyama': 1,
  'Kevin Garnett': 5,
  'Mehmet Okur': 13,
  'LeBron James': 23,
  'Hidayet Türkoğlu': 15,
  'Alperen Şengün': 28,
  'Tom Brady': 12,
  'Wayne Gretzky': 99,
  'Eda Erdem Dündar': 14,
  'Melissa Vargas': 10,
}[name];

/// Emote paketindeki piksel tuş: çerçeve, sprite ikon, etiket.
class SportPixelButton extends StatefulWidget {
  const SportPixelButton({
    super.key,
    required this.label,
    required this.color,
    required this.icon,
    required this.onDown,
    this.onUp,
    this.fill = 1,
    this.height = 72,
  });
  final String label, icon;
  final Color color;
  final VoidCallback onDown;
  final VoidCallback? onUp;
  final double fill, height;

  @override
  State<SportPixelButton> createState() => _SportPixelButtonState();
}

class _SportPixelButtonState extends State<SportPixelButton> {
  bool _down = false;

  void _set(bool v) {
    setState(() => _down = v);
    v ? widget.onDown() : widget.onUp?.call();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.fill < 1 ? Color.lerp(widget.color, const Color(0xFF2A2C33), 0.5)! : widget.color;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: Transform.translate(
        offset: Offset(0, _down ? 3 : 0),
        child: CustomPaint(
          painter: PixelFramePainter(edge: Color.lerp(c, Colors.black, 0.45)!, fill: c, u: 4, glow: _down),
          child: SizedBox(
            height: widget.height,
            child: Stack(
              children: [
                if (widget.fill < 1)
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 7,
                    child: Container(
                      height: 5,
                      color: Colors.black45,
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: widget.fill.clamp(0.0, 1.0),
                        child: Container(color: Colors.white),
                      ),
                    ),
                  ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.icon.isNotEmpty) Sprite(widget.icon, size: widget.height * 0.38, cells: 16, shadow: false),
                      Text(
                        widget.label,
                        style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, 
                          fontSize: widget.icon.isEmpty ? 26 : 13,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                          shadows: const [Shadow(color: Colors.black54, offset: Offset(1, 1))],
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
}
