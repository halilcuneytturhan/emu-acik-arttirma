part of 'beast_match.dart';

/// Oyunun kendi karakterleri açık artırmada: bulutların üstündeki adada kapışırlar.
bool isEmuCategory(Category c) => c.id == 'emu_characters';

/// Her karakterin özel hareketi. Paralı karakterler farklı oynar, daha güçlü olmaz.
const _emuKits = <String, BeastKit>{
  'pamuk': BeastKit('TOKAT', 'YUVARLAN', 'HAVUÇ HÜCUMU', BeastPower.ram),
  'tarcin': BeastKit('TOKAT', 'YUVARLAN', 'AYI KUCAĞI', BeastPower.grab),
  'mirnav': BeastKit('TOKAT', 'YUVARLAN', 'PATİ YAĞMURU', BeastPower.ram),
  'vak': BeastKit('TOKAT', 'YUVARLAN', 'VAK ÇIĞLIĞI', BeastPower.roar),
  'vrak': BeastKit('TOKAT', 'YUVARLAN', 'DEV SIÇRAYIŞ', BeastPower.dive),
  'kizil': BeastKit('TOKAT', 'YUVARLAN', 'KUYRUK TUZAĞI', BeastPower.charm),
  'zibo': BeastKit('TOKAT', 'YUVARLAN', 'UZAY IŞINI', BeastPower.beam),
  'bip': BeastKit('TOKAT', 'YUVARLAN', 'ELEKTRİK ŞOKU', BeastPower.roar),
  'roket': BeastKit('TOKAT', 'YUVARLAN', 'KALKIŞ', BeastPower.dive),
  'kral': BeastKit('TOKAT', 'YUVARLAN', 'KRAL FERMANI', BeastPower.wave),
  'gece': BeastKit('TOKAT', 'YUVARLAN', 'AY IŞIĞI', BeastPower.beam),
  'lokum': BeastKit('TOKAT', 'YUVARLAN', 'TATLI BAKIŞ', BeastPower.charm),
  'fistik': BeastKit('TOKAT', 'YUVARLAN', 'TOMBUL EZİŞ', BeastPower.wave),
  'duman': BeastKit('TOKAT', 'YUVARLAN', 'SİS PERDESİ', BeastPower.poison),
  'kiraz': BeastKit('TOKAT', 'YUVARLAN', 'ÇEKİRDEK ATIŞI', BeastPower.beam),
  'bulut': BeastKit('TOKAT', 'YUVARLAN', 'SAĞANAK', BeastPower.roar),
  'piril': BeastKit('TOKAT', 'YUVARLAN', 'GÖZ KAMAŞTIR', BeastPower.charm),
  'mercan': BeastKit('TOKAT', 'YUVARLAN', 'BALONCUK TAKLASI', BeastPower.ram),
  'dalga': BeastKit('TOKAT', 'YUVARLAN', 'DEV DALGA', BeastPower.wave),
  'inci': BeastKit('TOKAT', 'YUVARLAN', 'İNCİ BÜYÜSÜ', BeastPower.charm),
  'yosun': BeastKit('TOKAT', 'YUVARLAN', 'DİP SARSINTISI', BeastPower.wave),
  'lacivert': BeastKit('TOKAT', 'YUVARLAN', 'DERİN DALIŞ', BeastPower.dive),
  'kopuk': BeastKit('TOKAT', 'YUVARLAN', 'KÖPÜK BANYOSU', BeastPower.poison),
  'kor': BeastKit('TOKAT', 'YUVARLAN', 'ALEV TAKLASI', BeastPower.ram),
  'buzul': BeastKit('TOKAT', 'YUVARLAN', 'YERİ DONDUR', BeastPower.roar),
  'sakura': BeastKit('TOKAT', 'YUVARLAN', 'ÇİÇEK FIRTINASI', BeastPower.charm),
  'neon': BeastKit('TOKAT', 'YUVARLAN', 'LAZER ŞOV', BeastPower.beam),
  'altin_bip': BeastKit('TOKAT', 'YUVARLAN', 'ALTIN YUMRUK', BeastPower.wave),
  'zumrut': BeastKit('TOKAT', 'YUVARLAN', 'MÜCEVHER İNİŞİ', BeastPower.dive),
  'simsek': BeastKit('TOKAT', 'YUVARLAN', 'YILDIRIM', BeastPower.beam),
};

/// Arenadaki karakter: kart kimliğinden mağazadaki karakteri bulur.
class EmuFighter {
  EmuFighter(this.c, this.kit);
  final EmuCharacter c;
  final BeastKit kit;

  /// Karakter oyuncunun kendisinin: kendi kıyafeti ve özel sevinciyle çıkar.
  bool own = false;
  Outfit? outfit;

  static EmuFighter? of(String id) {
    final c = characterById(id), k = _emuKits[id];
    return c == null || k == null ? null : EmuFighter(c, k);
  }

  late final BeastLook body = BeastLook(BeastShape.brute, Color(c.body), Color(c.belly), size: 1.35);
  EmuCheer get cheer => own ? EmuCheer.of(c) : const EmuCheer('', EmuMove.hop, EmuSpark.confetti);
}

/// Karakterin arenadaki genişliği (dünya birimi).
const _emuSize = 5.3;

/// Karakteri çizer: hamlesine göre zıplar, yuvarlanır, tokat atar; kazanınca sevinir.
void paintEmu(Canvas canvas, Cam3D cam, Beast b, double time, {bool win = false}) {
  final e = b.emu!, u = cam.scaleAt(b.pos), w = u * _emuSize, at = cam.at(b.pos);
  // Baktığı yön ekranda sağ mı sol mu (-1..1).
  final right = -sin(b.face) * -cam.fx + cos(b.face) * -cam.fy, dir = right >= 0 ? 1.0 : -1.0;
  final q = b._q, up = sin(q * pi), special = b.move == _Move.special, power = b.kit.power;
  var x = 0.0, y = 0.0, rot = 0.0, turn = right.clamp(-1.0, 1.0) * .55, sx = 1.0, sy = 1 + sin(time * 3 + b.side) * .02, paw = 0.0;
  var spark = false;
  void hop(double k) => y -= k;
  if (win) {
    final p = e.cheer.pose((time * .6) % 1);
    x = p.x;
    y = p.y;
    rot = p.rot;
    turn = p.turn;
    sx = p.sx;
    sy = p.sy;
    spark = true;
  } else {
    switch (b.act) {
      case _Act.windup:
        sy = 1 - .16 * q;
        sx = 1 + .1 * q;
        rot = -dir * .14 * q;
        if (special) {
          x = sin(time * 60) * .012;
          spark = true;
        }
      case _Act.strike:
        if (special) {
          spark = true;
          switch (power) {
            case BeastPower.ram:
              rot = dir * q * 4 * pi;
              hop(up * .16);
            case BeastPower.dive:
              hop(up * .8);
              rot = dir * (q < .5 ? 0 : .3);
              sy = 1 + up * .1;
            case BeastPower.wave:
              final k = min(1.0, q * 3);
              hop(sin(k * pi) * .4);
              if (k >= 1) sy = .8 + q * .2;
              sx = 2 - sy;
            case BeastPower.beam:
              rot = dir * .16;
              x = -dir * .06 * up;
              paw = 1;
            case BeastPower.charm:
              turn = q * 4 * pi;
              hop(up * .14);
            case BeastPower.grab:
              rot = dir * .25 * up;
              sx = 1 + .16 * up;
              paw = up;
            case BeastPower.roar || BeastPower.poison:
              sx = 1 + .18 * up;
              sy = 1 + .14 * up;
              x = sin(time * 70) * .014;
          }
        } else if (b.move == _Move.heavy) {
          rot = dir * q * 2 * pi;
          hop(up * .24);
        } else {
          paw = up;
          rot = dir * .2 * up;
          x = dir * .08 * up;
        }
      case _Act.recover:
        sy = 1 - .08 * (1 - q);
      case _Act.dodge:
        turn = q * 2 * pi;
        hop(up * .28);
      case _Act.down:
        rot = -dir * 1.5 * (q < .2 ? q * 5 : (q > .7 ? (1 - q) / .3 : 1));
        hop(sin(min(1, q * 3) * pi) * .16);
      case _Act.held:
        x = sin(time * 40) * .03;
        sx = .84;
        sy = 1.1;
      case _Act.dead:
        rot = -dir * 1.5 * min(1, b.t * 2.4);
      case _Act.none:
        if (b.stun > 0) {
          rot = sin(time * 9) * .16;
          sy = .94;
        } else if (b.walk > .05) {
          rot = sin(b.gait) * .12 * b.walk + dir * .06;
          hop(sin(b.gait).abs() * .07 * b.walk);
        }
    }
  }
  canvas.drawOval(Rect.fromCenter(center: at, width: w * .5 * (1 + y * .5).clamp(.4, 1.0), height: w * .1), Paint()..color = const Color(0x55000000));
  canvas.save();
  canvas.translate(at.dx - w / 2, at.dy - w * .9);
  final box = Size.square(w), t = (time * .9) % 1;
  if (spark) paintCheerSparks(canvas, box, EmuCheer.of(e.c).spark, Color(e.c.body), t, front: false);
  canvas.save();
  // Dönüşler gövdenin ortasından, esneme ayak hizasından.
  final px = w / 2, py = w * (rot.abs() > .4 ? .56 : .9);
  canvas.translate(px + x * w, py + y * w);
  canvas.transform((Matrix4.identity()
        ..rotateZ(rot)
        ..rotateY(turn)
        ..scaleByDouble(sx, sy, 1, 1))
      .storage);
  canvas.translate(-px, -py);
  final tint = b.flash > 0 ? const Color(0xB3FFFFFF) : (b.poison > 0 && !win ? const Color(0x556BE04A) : null);
  if (tint != null) canvas.saveLayer(Rect.fromLTWH(-w * .3, -w * .4, w * 1.6, w * 1.6), Paint()..colorFilter = ColorFilter.mode(tint, BlendMode.srcATop));
  final shut = b.act == _Act.dead || b.act == _Act.down || b.stun > 0 || (time * .3 + b.side * .4) % 1 < .04;
  paintCharacterLayer(canvas, box, e.c, e.outfit, cos(turn) < 0 ? CharLayer.back : (shut && !win ? CharLayer.blink : CharLayer.front));
  if (tint != null) canvas.restore();
  canvas.restore();
  if (paw > .02) {
    // Uzayan pati: gövde renginde kol, ucunda yumruk.
    final from = Offset(w * (.5 + x + dir * .16), w * .6), to = from + Offset(dir * w * .36 * paw, -w * .04), c = Color(e.c.body);
    final ink = Color.lerp(c, const Color(0xFF1A1020), .62)!;
    final p = Paint()..strokeCap = StrokeCap.round;
    canvas.drawLine(from, to, p..color = ink..strokeWidth = w * .155);
    canvas.drawCircle(to, w * .105, p);
    canvas.drawLine(from, to, p..color = c..strokeWidth = w * .1);
    canvas.drawCircle(to, w * .08, p);
    canvas.drawCircle(to + Offset(-w * .02, -w * .025), w * .026, p..color = Colors.white.withValues(alpha: .5));
  }
  if (spark) paintCheerSparks(canvas, box, EmuCheer.of(e.c).spark, Color(e.c.body), t);
  if (b.act == _Act.dead) paintSadCloud(canvas, box, t);
  canvas.restore();
}

/// Bulutların üstündeki ada: gün batımı göğü, bulutlar ve adanın toprağı.
void _skyIsland(Canvas canvas, Size size, Cam3D cam, double time, double r) {
  canvas.drawRect(
    Offset.zero & size,
    Paint()
      ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3E6FD9), Color(0xFF8FC6FF), Color(0xFFFFD9E6), Color(0xFF9CCBFF)], stops: [0, .34, .56, 1])
          .createShader(Offset.zero & size),
  );
  final white = Paint();
  for (var i = 0; i < 26; i++) {
    final p = _BeastPainter._c + Offset.fromDirection(i * 2.39996 + time * .012, 24.0 + i * 2.6), z = -7.0 + (i * 5 % 11);
    if (cam.depth(p) < cam.dist * .7) continue;
    final o = cam.at(p, z), k = cam.scaleAt(p) * (2.2 + i % 3);
    if (o.dx < -k * 3 || o.dx > size.width + k * 3) continue;
    white.color = Color.lerp(const Color(0xFFD6E9FF), Colors.white, (i % 4) / 3)!;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: k * 3.6, height: k * .9), Radius.circular(k)), white);
    canvas.drawCircle(o + Offset(-k * .6, -k * .4), k * .7, white);
    canvas.drawCircle(o + Offset(k * .5, -k * .55), k * .9, white);
  }
  // Adanın altı: kameraya bakan yüzü toprak, aşağı doğru sivrilir.
  final rim = <Offset>[], low = <Offset>[], mid = <Offset>[];
  final front = Offset(-cam.fx, -cam.fy).direction;
  for (var i = 0; i <= 24; i++) {
    final d = Offset.fromDirection(front - pi / 2 + i * pi / 24, 1), k = 1 + (i * 7 % 4) * .06;
    rim.add(cam.at(_BeastPainter._c + d * r));
    mid.add(cam.at(_BeastPainter._c + d * r * .98, -.9 * k));
    low.add(cam.at(_BeastPainter._c + d * r * .5, -7 * k));
  }
  canvas.drawPath(Path()..addPolygon([...rim, ...low.reversed], true), Paint()..color = const Color(0xFF8A5A3C));
  canvas.drawPath(Path()..addPolygon([...rim, ...mid.reversed], true), Paint()..color = const Color(0xFF4FA04A));
}
