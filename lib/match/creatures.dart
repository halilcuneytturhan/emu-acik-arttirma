import 'dart:math';

import 'package:flutter/material.dart';

/// Üstten (sırtından) görülen hayvanların gövde tipi.
enum CreatureKind { feline, canine, horse, antelope, ostrich, rabbit, turtle, bird, insect, fish, shark, whale, octopus, jelly, ray, croc, seal, bear, elephant, reptile, dragon, penguin, kangaroo }

/// Bir hayvanın çizim tarifi: tip, ana/ikincil renk ve desen.
class CreatureLook {
  const CreatureLook(this.kind, this.body, this.accent, {this.pattern = 0, this.size = 1, this.wings = 1, this.bill = false});
  final CreatureKind kind;
  final Color body, accent;

  /// 0 düz, 1 benekli, 2 çizgili, 3 alt/üst iki renk, 4 kanat ucu ikinci renk
  final int pattern;

  /// Görece boy (1 = normal).
  final double size;

  /// Kanat açıklığı çarpanı (kuşlar).
  final double wings;

  /// Uzun gaga (leylek, pelikan, flamingo, sinek kuşu).
  final bool bill;

  static final _cache = <String, CreatureLook>{};

  /// İsimden tarif (anahtar kelimelerle; bilinmeyen hayvan isimden renk alır).
  static CreatureLook of(String name) => _cache.putIfAbsent(name, () => _resolve(name.toLowerCase()));

  static CreatureLook _resolve(String n) {
    for (final (keys, look) in _table) {
      if (keys.any(n.contains)) return look;
    }
    final h = n.hashCode.abs();
    return CreatureLook(CreatureKind.canine, HSLColor.fromAHSL(1, (h % 360).toDouble(), 0.35, 0.45).toColor(), const Color(0xFF3A2A20));
  }

  static const _gold = Color(0xFFD9A441), _brown = Color(0xFF7A5230), _dark = Color(0xFF2A2420), _grey = Color(0xFF8A9099), _white = Color(0xFFF2F0EA);

  static const _table = <(List<String>, CreatureLook)>[
    // Özel adlar genel kelimelerden önce: "deniz aslanı" aslan değildir.
    (['deniz aslanı'], CreatureLook(CreatureKind.seal, Color(0xFF6A4A34), Color(0xFF8A6A50), size: 1.25)),
    (['deniz kaplumbağası'], CreatureLook(CreatureKind.turtle, Color(0xFF2E4A52), Color(0xFF5A7A80), size: 1.2)),
    (['penguen'], CreatureLook(CreatureKind.penguin, Color(0xFF1C2028), _white, size: 0.8)),
    (['kanguru'], CreatureLook(CreatureKind.kangaroo, Color(0xFFB07A4E), Color(0xFFE2C4A0), size: 1.1)),
    (['zebra'], CreatureLook(CreatureKind.horse, _white, _dark, pattern: 2, size: 1.2)),
    (['narval'], CreatureLook(CreatureKind.whale, Color(0xFF8A98A6), Color(0xFF3E4A56), pattern: 1, size: 1.2, bill: true)),
    (['beluga'], CreatureLook(CreatureKind.whale, Color(0xFFEFF3F5), Color(0xFFC8D4DC), size: 1.2)),
    (['fener bal'], CreatureLook(CreatureKind.fish, Color(0xFF4A3226), Color(0xFF8CF0E0), pattern: 1, size: 0.9)),
    (['yarasa'], CreatureLook(CreatureKind.bird, Color(0xFF4A3A30), Color(0xFF2A2018), size: 0.7, wings: 1.3)),
    (['kel kartal'], CreatureLook(CreatureKind.bird, Color(0xFF4A3020), Color(0xFFF2E8D0), wings: 1.35, size: 1.1)),
    (['kar baykuşu'], CreatureLook(CreatureKind.bird, Color(0xFFF4F3EE), Color(0xFF8A8A88), pattern: 1)),
    (['turna'], CreatureLook(CreatureKind.bird, Color(0xFFA9B2BC), Color(0xFF2A2420), wings: 1.35, bill: true, size: 1.1, pattern: 4)),
    (['kırlangıç'], CreatureLook(CreatureKind.bird, Color(0xFF1F3F7A), Color(0xFFC0502E), size: 0.6, wings: 1.25)),
    (['papağan'], CreatureLook(CreatureKind.bird, Color(0xFFD7262E), Color(0xFF1F6FD1), size: 0.85, pattern: 4)),
    (['sekreter'], CreatureLook(CreatureKind.bird, Color(0xFFB8BEC6), Color(0xFF17171B), wings: 1.2, size: 1.15, pattern: 4)),
    (['harpi', 'altın kartal', 'ak kuyruklu', 'blakiston', 'atmaca', 'kerkenez', 'balaban'], CreatureLook(CreatureKind.bird, _brown, Color(0xFF4A2E1A), wings: 1.2, pattern: 1)),
    (['çita'], CreatureLook(CreatureKind.feline, _gold, _dark, pattern: 1)),
    (['leopar fok'], CreatureLook(CreatureKind.seal, Color(0xFF9AA0A6), _dark, pattern: 1, size: 1.2)),
    (['leopar', 'jaguar'], CreatureLook(CreatureKind.feline, _gold, _dark, pattern: 1, size: 1.1)),
    (['kaplan böce'], CreatureLook(CreatureKind.insect, Color(0xFF2E8B57), Color(0xFFE8D29A), size: 0.5)),
    (['kaplan köpek'], CreatureLook(CreatureKind.shark, Color(0xFF6E7F8A), Color(0xFF3A4A55), pattern: 2, size: 1.4)),
    (['kaplan'], CreatureLook(CreatureKind.feline, Color(0xFFE07A2A), _dark, pattern: 2, size: 1.2)),
    (['aslan'], CreatureLook(CreatureKind.feline, Color(0xFFC89A50), Color(0xFF7A4A20), size: 1.2)),
    (['puma', 'kedi', 'vaşak'], CreatureLook(CreatureKind.feline, Color(0xFFB08A60), _dark, size: 0.8)),
    (['antilo', 'springbok', 'ceylan', 'geyik', 'gnu'], CreatureLook(CreatureKind.antelope, Color(0xFFC08A55), _white, pattern: 3)),
    (['devekuşu', 'emu'], CreatureLook(CreatureKind.ostrich, _dark, _white, size: 1.2)),
    (['tavşan'], CreatureLook(CreatureKind.rabbit, Color(0xFFB8A48C), _white, size: 0.6)),
    (['kaplumbağa'], CreatureLook(CreatureKind.turtle, Color(0xFF5E7A3A), Color(0xFF8BA05A), size: 0.8)),
    (['yarış atı', ' atı', 'zebra', 'eşek'], CreatureLook(CreatureKind.horse, Color(0xFF6B3E22), _dark, size: 1.3)),
    (['arı kuşu', 'sinek kuşu'], CreatureLook(CreatureKind.bird, Color(0xFF2FA88A), Color(0xFFF2D21B), size: 0.5, bill: true)),
    (['yusufçuk', 'arı', 'böce'], CreatureLook(CreatureKind.insect, Color(0xFF2A9DB8), Color(0xFFBFE8F2), size: 0.5)),
    (['kılıç bal', 'marlin', 'yelken bal'], CreatureLook(CreatureKind.fish, Color(0xFF2A4F7A), Color(0xFFBFD4E8), pattern: 3, size: 1.3, bill: true)),
    (['orkinos', 'barakuda', 'balık'], CreatureLook(CreatureKind.fish, Color(0xFF3A5A7A), Color(0xFFC8D8E6), pattern: 3)),
    (['balina köpek'], CreatureLook(CreatureKind.shark, Color(0xFF3A4E66), _white, pattern: 1, size: 1.7)),
    (['çekiç'], CreatureLook(CreatureKind.shark, Color(0xFF7A8794), _white, pattern: 3, size: 1.3, bill: true)),
    (['köpek bal', 'köpekbal', 'mako'], CreatureLook(CreatureKind.shark, Color(0xFF7A8794), _white, pattern: 3, size: 1.4)),
    (['tazı', 'köpek', 'kurt', 'çakal', 'tilki', 'sırtlan'], CreatureLook(CreatureKind.canine, Color(0xFFB59A7A), _brown)),
    (['orka'], CreatureLook(CreatureKind.whale, Color(0xFF15171C), _white, pattern: 3, size: 1.5)),
    (['yunus'], CreatureLook(CreatureKind.whale, Color(0xFF6F8EA8), Color(0xFFD8E2EA), pattern: 3)),
    (['mavi balina', 'kambur', 'ispermeçet', 'balina'], CreatureLook(CreatureKind.whale, Color(0xFF41566E), Color(0xFF8FA4B8), pattern: 3, size: 2.0)),
    (['ahtapot', 'mürekkep', 'sepya', 'kalamar'], CreatureLook(CreatureKind.octopus, Color(0xFFC0503A), Color(0xFFF0B8A0), size: 1.1)),
    (['denizanası'], CreatureLook(CreatureKind.jelly, Color(0xCCB8E8F8), Color(0xFFE8A8D8))),
    (['vatoz', 'manta'], CreatureLook(CreatureKind.ray, Color(0xFF2E3A48), _white, size: 1.5)),
    (['timsah'], CreatureLook(CreatureKind.croc, Color(0xFF4E6A3A), Color(0xFF8BA05A), size: 1.5)),
    (['mors', 'fok'], CreatureLook(CreatureKind.seal, Color(0xFF8A6A50), Color(0xFFE8E0D0))),
    (['akbaba', 'kondor'], CreatureLook(CreatureKind.bird, _dark, _white, size: 1.3, wings: 1.4)),
    (['albatros', 'martı', 'sumru'], CreatureLook(CreatureKind.bird, _white, _grey, wings: 1.5)),
    (['firkateyn', 'karga', 'ebabil', 'sürmeli', 'yarasa'], CreatureLook(CreatureKind.bird, Color(0xFF22252C), Color(0xFF4A4F5A), wings: 1.2)),
    (['baykuş', 'puhu'], CreatureLook(CreatureKind.bird, Color(0xFF9A7A55), Color(0xFFE8D8B8), pattern: 1)),
    (['leylek', 'pelikan'], CreatureLook(CreatureKind.bird, _white, _dark, wings: 1.3, bill: true)),
    (['flamingo'], CreatureLook(CreatureKind.bird, Color(0xFFF08AA8), _dark, bill: true)),
    (['kartal', 'doğan', 'şahin', 'atmaca', 'balaban'], CreatureLook(CreatureKind.bird, _brown, Color(0xFFF2E8D0), wings: 1.2)),
    (['ayı', 'goril'], CreatureLook(CreatureKind.bear, Color(0xFF5A3E2A), _dark, size: 1.4)),
    (['fil', 'gergedan', 'su aygırı', 'bizon', 'manda'], CreatureLook(CreatureKind.elephant, _grey, Color(0xFF6A707A), size: 1.8)),
    (['ejderha', 'ejder'], CreatureLook(CreatureKind.dragon, Color(0xFF3A8A4A), Color(0xFFD7262E), size: 1.6, wings: 1.3)),
    (['yılan', 'kertenkele', 'komodo', 'anakonda', 'piton', 'kobra'], CreatureLook(CreatureKind.reptile, Color(0xFF5E7A3A), Color(0xFFD9C27A), pattern: 1)),
    (['rex', 'raptor', 'zor', 'saurus', 'dino'], CreatureLook(CreatureKind.croc, Color(0xFF5E7A3A), Color(0xFFB8A050), size: 1.8)),
  ];

  /// Su canlısı mı (denizde yüzer)?
  bool get aquatic => const {CreatureKind.fish, CreatureKind.shark, CreatureKind.whale, CreatureKind.octopus, CreatureKind.jelly, CreatureKind.ray, CreatureKind.seal}.contains(kind);

  /// Uçar mı?
  bool get flies => kind == CreatureKind.bird || kind == CreatureKind.insect || kind == CreatureKind.dragon;
}

/// Hayvanı üstten çizer: [at] merkezi, [dir] gidiş yönü (birim), [u] ölçek
/// (gövde boyu ≈ 10u), [phase] koşu/kanat/yüzgeç ritmi.
void paintCreature(Canvas c, Offset at, Offset dir, double u, CreatureLook l, double phase, {bool shadow = true}) {
  c.save();
  c.translate(at.dx, at.dy);
  c.rotate(atan2(dir.dy, dir.dx) + pi / 2); // burun yukarı (-y)
  final k = u * l.size;
  if (shadow) {
    c.drawOval(Rect.fromCenter(center: Offset(k * 0.8, k * 1.2), width: k * 5, height: k * 10), Paint()..color = const Color(0x33000000));
  }
  final body = Paint()..color = l.body;
  final acc = Paint()..color = l.accent;
  final dark = Paint()..color = const Color(0xFF15151A);
  final sw = sin(phase);
  void eyes(double y, double dx, [double r = 0.35]) {
    c.drawCircle(Offset(-dx * k, y * k), r * k, dark);
    c.drawCircle(Offset(dx * k, y * k), r * k, dark);
  }

  void legs(double y0, double y1, double w, double len) {
    final lp = Paint()
      ..color = Color.lerp(l.body, Colors.black, 0.25)!
      ..strokeWidth = k * 0.7
      ..strokeCap = StrokeCap.round;
    for (final (y, side, ph) in [(y0, -1.0, 0.0), (y0, 1.0, pi), (y1, -1.0, pi), (y1, 1.0, 0.0)]) {
      final s = sin(phase + ph);
      c.drawLine(Offset(side * w * k, y * k), Offset(side * (w + 0.6) * k, (y - s * len) * k), lp);
    }
  }

  void spots(Rect r, {bool stripes = false}) {
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(r, Radius.circular(r.width / 2)));
    final rr = Random(l.body.toARGB32());
    if (stripes) {
      for (var y = r.top; y < r.bottom; y += k * 1.1) {
        c.drawRect(Rect.fromLTWH(r.left, y, r.width, k * 0.4), acc);
      }
    } else {
      for (var i = 0; i < 14; i++) {
        c.drawCircle(Offset(r.left + rr.nextDouble() * r.width, r.top + rr.nextDouble() * r.height), k * 0.3, acc);
      }
    }
    c.restore();
  }

  switch (l.kind) {
    case CreatureKind.feline || CreatureKind.canine || CreatureKind.horse || CreatureKind.antelope || CreatureKind.bear || CreatureKind.elephant || CreatureKind.rabbit:
      final (w, len, head, tail) = switch (l.kind) {
        CreatureKind.horse => (1.4, 5.4, 1.1, 1.6),
        CreatureKind.antelope => (1.2, 4.6, 0.9, 0.6),
        CreatureKind.canine => (1.1, 4.4, 1.0, 1.4),
        CreatureKind.bear => (2.0, 4.6, 1.3, 0.3),
        CreatureKind.elephant => (2.6, 5.4, 1.7, 0.6),
        CreatureKind.rabbit => (1.4, 3.0, 1.0, 0.4),
        _ => (1.25, 5.0, 1.15, 2.2),
      };
      legs(-len * 0.32, len * 0.32, w * 0.75, 1.0);
      // kuyruk
      final tp = Paint()
        ..color = l.kind == CreatureKind.horse ? l.accent : l.body
        ..strokeWidth = k * (l.kind == CreatureKind.horse ? 0.8 : 0.45)
        ..strokeCap = StrokeCap.round;
      c.drawLine(Offset(0, len * 0.5 * k), Offset(sw * k * 0.8, (len * 0.5 + tail) * k), tp);
      final torso = Rect.fromCenter(center: Offset.zero, width: w * 2 * k, height: len * k);
      c.drawRRect(RRect.fromRectAndRadius(torso, Radius.circular(w * k)), body);
      if (l.pattern == 1) spots(torso);
      if (l.pattern == 2) spots(torso, stripes: true);
      if (l.pattern == 3) c.drawRRect(RRect.fromRectAndRadius(torso.deflate(w * k * 0.45), Radius.circular(w * k * 0.5)), Paint()..color = Color.lerp(l.body, Colors.white, 0.15)!);
      final hc = Offset(0, -(len * 0.5 + head * 0.6) * k);
      if (l.kind == CreatureKind.feline && l.accent.computeLuminance() < 0.3 && l.pattern == 0) {
        c.drawCircle(hc, head * 1.45 * k, acc); // yele
      }
      if (l.kind == CreatureKind.horse) c.drawRect(Rect.fromCenter(center: Offset(0, -len * 0.3 * k), width: k * 0.5, height: len * 0.6 * k), acc); // yele
      c.drawOval(Rect.fromCenter(center: hc, width: head * 2 * k, height: head * (l.kind == CreatureKind.horse ? 2.6 : 2.0) * k), body);
      if (l.kind == CreatureKind.elephant) {
        c.drawOval(Rect.fromCenter(center: hc + Offset(-head * 1.2 * k, 0), width: head * 1.4 * k, height: head * 2 * k), acc); // kulak
        c.drawOval(Rect.fromCenter(center: hc + Offset(head * 1.2 * k, 0), width: head * 1.4 * k, height: head * 2 * k), acc);
        c.drawLine(hc, hc + Offset(sw * k * 0.5, -head * 1.8 * k), Paint()..color = l.body..strokeWidth = k * 0.7..strokeCap = StrokeCap.round);
      }
      if (l.kind == CreatureKind.rabbit) {
        for (final s in [-1.0, 1.0]) {
          c.drawOval(Rect.fromCenter(center: hc + Offset(s * head * 0.5 * k, -head * 1.6 * k), width: k * 0.7, height: head * 2.2 * k), body);
        }
      } else if (l.kind == CreatureKind.antelope) {
        final hp = Paint()
          ..color = const Color(0xFF2A2420)
          ..strokeWidth = k * 0.3;
        c.drawLine(hc + Offset(-0.4 * k, -0.4 * k), hc + Offset(-0.8 * k, -2.0 * k), hp);
        c.drawLine(hc + Offset(0.4 * k, -0.4 * k), hc + Offset(0.8 * k, -2.0 * k), hp);
      } else if (l.kind != CreatureKind.elephant) {
        c.drawCircle(hc + Offset(-head * 0.75 * k, head * 0.2 * k), head * 0.35 * k, body); // kulaklar
        c.drawCircle(hc + Offset(head * 0.75 * k, head * 0.2 * k), head * 0.35 * k, body);
      }
      eyes(hc.dy / k - head * 0.2, head * 0.45, 0.22);
    case CreatureKind.penguin:
      // Paytak yürüyüş: siyah sırt, yanda kanatçık, turuncu ayak ve gaga
      final orange = Paint()..color = const Color(0xFFF28A2A);
      for (final s in [-1.0, 1.0]) {
        c.drawOval(Rect.fromCenter(center: Offset(s * 0.8 * k, (1.6 - s * sw * 0.7) * k), width: 1.0 * k, height: 1.5 * k), orange);
        c.save();
        c.translate(s * 1.5 * k, -0.6 * k);
        c.rotate(-s * (0.35 + sw.abs() * 0.3));
        c.drawOval(Rect.fromCenter(center: Offset(0, 1.1 * k), width: 0.8 * k, height: 2.8 * k), body);
        c.restore();
      }
      c.drawOval(Rect.fromCenter(center: Offset(0, 0.2 * k), width: 3.4 * k, height: 4.4 * k), acc);
      c.drawOval(Rect.fromCenter(center: Offset(0, 0.4 * k), width: 2.9 * k, height: 4.3 * k), body);
      c.drawPath(Path()..addPolygon([Offset(-0.35 * k, -3.0 * k), Offset(0.35 * k, -3.0 * k), Offset(0, -4.1 * k)], true), orange);
      c.drawCircle(Offset(0, -2.3 * k), 1.05 * k, body);
      c.drawRect(Rect.fromCenter(center: Offset(0, -2.4 * k), width: 1.7 * k, height: 0.35 * k), acc); // Gentoo'nun beyaz bandı
      eyes(-2.7, 0.55, 0.18);
    case CreatureKind.kangaroo:
      // Sıçrarken iki arka ayak birlikte; kalın kuyruk dengede tutar
      final hop = sw * 0.9;
      final lp = Paint()
        ..color = Color.lerp(l.body, Colors.black, 0.2)!
        ..strokeCap = StrokeCap.round;
      c.drawLine(Offset(0, 1.6 * k), Offset(sw * 0.4 * k, 5.6 * k), lp..strokeWidth = 0.9 * k);
      for (final s in [-1.0, 1.0]) {
        c.drawOval(Rect.fromCenter(center: Offset(s * 1.2 * k, 1.0 * k), width: 1.4 * k, height: 2.4 * k), body);
        c.drawLine(Offset(s * 1.4 * k, 1.4 * k), Offset(s * 1.5 * k, (-0.4 - hop * 1.4) * k), lp..strokeWidth = 0.6 * k);
        c.drawLine(Offset(s * 0.7 * k, -1.5 * k), Offset(s * 0.9 * k, -2.6 * k), lp..strokeWidth = 0.4 * k);
      }
      c.drawOval(Rect.fromCenter(center: Offset(0, 0.2 * k), width: 2.5 * k, height: 4.8 * k), body);
      c.drawOval(Rect.fromCenter(center: Offset(0, -2.9 * k), width: 1.4 * k, height: 2.2 * k), body);
      for (final s in [-1.0, 1.0]) {
        c.drawOval(Rect.fromCenter(center: Offset(s * 0.6 * k, -2.2 * k), width: 0.6 * k, height: 1.5 * k), acc);
      }
      eyes(-3.2, 0.5, 0.18);
    case CreatureKind.ostrich:
      legs(0, 0, 0.5, 1.6);
      c.drawOval(Rect.fromCenter(center: Offset.zero, width: k * 4, height: k * 4.6), body);
      c.drawOval(Rect.fromCenter(center: Offset(0, k * 1.6), width: k * 2.6, height: k * 1.6), acc); // kuyruk tüyü
      c.drawLine(Offset(0, -2 * k), Offset(sw * 0.3 * k, -4.6 * k), Paint()..color = const Color(0xFFE8B8A0)..strokeWidth = k * 0.6);
      c.drawCircle(Offset(sw * 0.3 * k, -4.8 * k), k * 0.7, Paint()..color = const Color(0xFFE8B8A0));
    case CreatureKind.turtle:
      for (final (x, y) in [(-1.6, -1.2), (1.6, -1.2), (-1.6, 1.4), (1.6, 1.4)]) {
        c.drawOval(Rect.fromCenter(center: Offset(x * k, (y + sw * 0.2) * k), width: k * 1.2, height: k * 0.8), Paint()..color = l.accent);
      }
      c.drawCircle(Offset(0, -2.8 * k), k * 0.9, Paint()..color = l.accent);
      c.drawOval(Rect.fromCenter(center: Offset.zero, width: k * 3.8, height: k * 4.6), body);
      final hex = Paint()
        ..color = Color.lerp(l.body, Colors.black, 0.3)!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      c.drawOval(Rect.fromCenter(center: Offset.zero, width: k * 2, height: k * 2.6), hex);
    case CreatureKind.bird || CreatureKind.dragon:
      final flap = sin(phase * 1.4);
      final span = 4.2 * l.wings * (0.75 + flap * 0.25);
      for (final s in [-1.0, 1.0]) {
        final wp = Path()
          ..moveTo(s * 0.6 * k, -0.6 * k)
          ..quadraticBezierTo(s * span * 0.6 * k, (-1.4 - flap * 0.4) * k, s * span * k, (0.4 + flap * 0.3) * k)
          ..lineTo(s * span * 0.7 * k, 1.2 * k)
          ..quadraticBezierTo(s * span * 0.4 * k, 0.6 * k, s * 0.6 * k, 1.0 * k)
          ..close();
        c.drawPath(wp, l.kind == CreatureKind.dragon ? acc : body);
        c.drawPath(
          Path()
            ..moveTo(s * span * (l.pattern == 4 ? 0.45 : 0.7) * k, (l.pattern == 4 ? 0.75 : 1.2) * k)
            ..lineTo(s * span * (l.pattern == 4 ? 0.62 : 1) * k, (l.pattern == 4 ? -0.6 : 0.4 + flap * 0.3) * k)
            ..lineTo(s * span * k, (0.4 + flap * 0.3) * k)
            ..lineTo(s * span * (l.pattern == 4 ? 0.7 : 0.85) * k, (l.pattern == 4 ? 1.2 : 1.0) * k)
            ..close(),
          Paint()..color = l.pattern == 4 ? l.accent : Color.lerp(l.body, Colors.black, 0.35)!,
        );
      }
      // kuyruk
      c.drawPath(
        Path()
          ..moveTo(-0.6 * k, 1.4 * k)
          ..lineTo(0.6 * k, 1.4 * k)
          ..lineTo(1.0 * k, (l.kind == CreatureKind.dragon ? 4.5 : 3.0) * k)
          ..lineTo(-1.0 * k, (l.kind == CreatureKind.dragon ? 4.5 : 3.0) * k)
          ..close(),
        body,
      );
      c.drawOval(Rect.fromCenter(center: Offset(0, 0.3 * k), width: 1.8 * k, height: 3.4 * k), body);
      if (l.pattern == 1) spots(Rect.fromCenter(center: Offset(0, 0.3 * k), width: 1.8 * k, height: 3.4 * k));
      c.drawCircle(Offset(0, -1.6 * k), 0.95 * k, l.accent == const Color(0xFFF2E8D0) || l.accent == const Color(0xFFE8D8B8) ? acc : body);
      final beak = Paint()..color = const Color(0xFFE8A82E);
      c.drawPath(
        Path()
          ..moveTo(-0.3 * k, -2.3 * k)
          ..lineTo(0.3 * k, -2.3 * k)
          ..lineTo(0, (l.bill ? -4.6 : -3.0) * k)
          ..close(),
        beak,
      );
      eyes(-1.8, 0.45, 0.18);
    case CreatureKind.insect:
      final buzz = sin(phase * 6);
      final wing = Paint()..color = const Color(0x88E8F6FF);
      for (final s in [-1.0, 1.0]) {
        for (final y in [-0.6, 0.6]) {
          c.drawOval(Rect.fromCenter(center: Offset(s * 2.2 * k, (y + buzz * 0.15) * k), width: 4 * k, height: 1.1 * k), wing);
        }
      }
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, 1.6 * k), width: 0.8 * k, height: 5 * k), Radius.circular(0.4 * k)), body);
      c.drawCircle(Offset(0, -1.2 * k), 1.0 * k, body);
      eyes(-1.6, 0.55, 0.4);
    case CreatureKind.fish || CreatureKind.shark:
      final wag = sin(phase * 1.3) * 0.6;
      final len = 7.0;
      final tail = Path()
        ..moveTo(0, len * 0.42 * k)
        ..lineTo((wag - 1.6) * k, (len * 0.62) * k)
        ..lineTo((wag + 1.6) * k, (len * 0.62) * k)
        ..close();
      c.drawPath(tail, body);
      for (final s in [-1.0, 1.0]) {
        c.drawPath(
          Path()
            ..moveTo(s * 0.8 * k, -0.6 * k)
            ..lineTo(s * 2.4 * k, 1.0 * k)
            ..lineTo(s * 0.8 * k, 0.6 * k)
            ..close(),
          Paint()..color = Color.lerp(l.body, Colors.black, 0.2)!,
        );
      }
      final torso = Rect.fromCenter(center: Offset(wag * 0.2 * k, 0), width: (l.kind == CreatureKind.shark ? 2.2 : 1.8) * k, height: len * k);
      c.drawOval(torso, body);
      if (l.pattern == 1) spots(torso);
      if (l.pattern == 2) spots(torso, stripes: true);
      if (l.pattern == 3) c.drawOval(torso.deflate(0.55 * k), Paint()..color = Color.lerp(l.body, Colors.white, 0.18)!);
      if (l.kind == CreatureKind.shark) {
        c.drawPath(
          Path()
            ..moveTo(0, -0.4 * k)
            ..lineTo(0.4 * k, 1.2 * k)
            ..lineTo(-0.4 * k, 1.2 * k)
            ..close(),
          Paint()..color = Color.lerp(l.body, Colors.black, 0.35)!,
        ); // sırt yüzgeci
      }
      if (l.accent == const Color(0xFF8CF0E0)) {
        // fener balığının ışığı
        c.drawLine(Offset(0, -len * 0.42 * k), Offset(wag * 0.5 * k, -len * 0.68 * k), Paint()..color = l.body..strokeWidth = 0.25 * k);
        c.drawCircle(Offset(wag * 0.5 * k, -len * 0.7 * k), 1.1 * k, Paint()..color = const Color(0x558CF0E0));
        c.drawCircle(Offset(wag * 0.5 * k, -len * 0.7 * k), 0.5 * k, acc);
      }
      if (l.bill && l.kind == CreatureKind.fish) {
        c.drawLine(Offset(0, -len * 0.48 * k), Offset(0, -len * 0.8 * k), Paint()..color = l.body..strokeWidth = 0.35 * k);
        // yelken
        c.drawPath(
          Path()
            ..moveTo(0, -1.8 * k)
            ..quadraticBezierTo(2.0 * k, -0.5 * k, 0.2 * k, 2.0 * k)
            ..close(),
          Paint()..color = const Color(0xCC1F4FD1),
        );
      }
      if (l.bill && l.kind == CreatureKind.shark) {
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, -len * 0.48 * k), width: 3.2 * k, height: 0.8 * k), Radius.circular(0.4 * k)), body); // çekiç
        eyes(-len * 0.48, 1.5, 0.3);
      } else {
        eyes(-len * 0.36, 0.55, 0.22);
      }
    case CreatureKind.whale || CreatureKind.seal:
      final wag = sin(phase * 0.9) * 0.4;
      final len = l.kind == CreatureKind.seal ? 5.0 : 7.0;
      final fl = Paint()..color = Color.lerp(l.body, Colors.black, 0.15)!;
      c.drawPath(
        Path()
          ..moveTo(0, len * 0.42 * k)
          ..quadraticBezierTo((wag - 2.4) * k, len * 0.55 * k, (wag - 2.2) * k, len * 0.66 * k)
          ..lineTo(wag * k, len * 0.58 * k)
          ..lineTo((wag + 2.2) * k, len * 0.66 * k)
          ..quadraticBezierTo((wag + 2.4) * k, len * 0.55 * k, 0, len * 0.42 * k),
        fl,
      );
      for (final s in [-1.0, 1.0]) {
        c.drawOval(Rect.fromCenter(center: Offset(s * 1.6 * k, -len * 0.12 * k), width: 1.6 * k, height: 0.9 * k), fl);
      }
      final torso = Rect.fromCenter(center: Offset.zero, width: (l.kind == CreatureKind.seal ? 2.4 : 2.6) * k, height: len * k);
      c.drawOval(torso, body);
      if (l.pattern == 1) spots(torso);
      if (l.pattern == 3 && l.body.computeLuminance() < 0.05) {
        // orka beyaz göz lekesi
        c.drawOval(Rect.fromCenter(center: Offset(-0.7 * k, -len * 0.3 * k), width: 0.7 * k, height: 1.2 * k), acc);
        c.drawOval(Rect.fromCenter(center: Offset(0.7 * k, -len * 0.3 * k), width: 0.7 * k, height: 1.2 * k), acc);
        c.drawPath(
          Path()
            ..moveTo(0, -0.6 * k)
            ..lineTo(0.35 * k, 1.4 * k)
            ..lineTo(-0.35 * k, 1.4 * k)
            ..close(),
          Paint()..color = Colors.black,
        );
      }
      if (l.kind == CreatureKind.seal && l.size < 1.1) {
        // mors dişleri
        c.drawLine(Offset(-0.3 * k, -len * 0.48 * k), Offset(-0.3 * k, -len * 0.62 * k), Paint()..color = const Color(0xFFF2F0EA)..strokeWidth = 0.25 * k);
        c.drawLine(Offset(0.3 * k, -len * 0.48 * k), Offset(0.3 * k, -len * 0.62 * k), Paint()..color = const Color(0xFFF2F0EA)..strokeWidth = 0.25 * k);
      }
      if (l.bill) {
        // narvalın burgulu dişi
        c.drawLine(Offset(0.2 * k, -len * 0.46 * k), Offset(0.2 * k, -len * 0.98 * k), Paint()..color = const Color(0xFFF2E8D0)..strokeWidth = 0.34 * k..strokeCap = StrokeCap.round);
      }
      eyes(-len * 0.38, 0.7, 0.2);
    case CreatureKind.octopus:
      final tp = Paint()
        ..color = l.body
        ..strokeWidth = 0.6 * k
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      for (var i = 0; i < 8; i++) {
        final x = (i - 3.5) * 0.45;
        final w = sin(phase * 1.2 + i) * 0.8;
        c.drawPath(
          Path()
            ..moveTo(x * k, 0.8 * k)
            ..quadraticBezierTo((x * 1.6 + w) * k, 3 * k, (x * 2.2 - w) * k, 5.2 * k),
          tp,
        );
      }
      c.drawOval(Rect.fromCenter(center: Offset(0, -1.0 * k), width: 3.4 * k, height: 4.2 * k), body);
      for (var i = 0; i < 6; i++) {
        c.drawCircle(Offset((i % 3 - 1) * 0.8 * k, (-1.8 + (i ~/ 3) * 1.2) * k), 0.22 * k, acc);
      }
      eyes(0.2, 0.8, 0.3);
    case CreatureKind.jelly:
      final pulse = 1 + sin(phase) * 0.12;
      final tp = Paint()
        ..color = l.accent.withValues(alpha: 0.7)
        ..strokeWidth = 0.25 * k
        ..style = PaintingStyle.stroke;
      for (var i = 0; i < 7; i++) {
        final x = (i - 3) * 0.5;
        c.drawPath(
          Path()
            ..moveTo(x * k, 0.5 * k)
            ..quadraticBezierTo((x + sin(phase + i)) * k, 3 * k, x * k, 5.5 * k),
          tp,
        );
      }
      c.drawCircle(Offset.zero, 2.2 * pulse * k, body);
      c.drawCircle(Offset.zero, 1.2 * pulse * k, Paint()..color = l.accent.withValues(alpha: 0.5));
    case CreatureKind.ray:
      final flap = sin(phase) * 0.5;
      c.drawPath(
        Path()
          ..moveTo(0, -3 * k)
          ..quadraticBezierTo(4 * k, (-1 + flap) * k, 5 * k, (0.8 + flap) * k)
          ..quadraticBezierTo(2 * k, 1.6 * k, 0, 2.2 * k)
          ..quadraticBezierTo(-2 * k, 1.6 * k, -5 * k, (0.8 + flap) * k)
          ..quadraticBezierTo(-4 * k, (-1 + flap) * k, 0, -3 * k),
        body,
      );
      c.drawLine(Offset(0, 2 * k), Offset(sin(phase) * 0.5 * k, 5.5 * k), Paint()..color = l.body..strokeWidth = 0.3 * k);
      c.drawOval(Rect.fromCenter(center: Offset(0, -1.6 * k), width: 1.8 * k, height: 1.0 * k), Paint()..color = l.accent.withValues(alpha: 0.4));
    case CreatureKind.croc || CreatureKind.reptile:
      final wag = sin(phase) * 0.8;
      final long = l.kind == CreatureKind.reptile;
      if (!long) legs(-1.6, 1.4, 1.1, 0.7);
      final path = Path()..moveTo(0, -4.4 * k);
      final pts = [for (var i = 0; i <= 10; i++) Offset(sin(i * 0.6 + phase) * (long ? 0.8 : 0.2) * k + (i > 6 ? wag * (i - 6) * 0.3 * k : 0), (-4 + i * 0.9) * k)];
      final pp = Paint()
        ..color = l.body
        ..strokeWidth = (long ? 1.0 : 1.9) * k
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      for (final p in pts) {
        path.lineTo(p.dx, p.dy);
      }
      c.drawPath(path, pp);
      if (l.pattern == 1) {
        for (final p in pts.skip(1)) {
          c.drawCircle(p, 0.25 * k, acc);
        }
      }
      if (!long) {
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, -5.0 * k), width: 1.4 * k, height: 2.4 * k), Radius.circular(0.5 * k)), body); // uzun ağız
        for (var i = 0; i < 5; i++) {
          c.drawRect(Rect.fromCenter(center: Offset(0, (-2.4 + i * 0.9) * k), width: 1.2 * k, height: 0.25 * k), acc); // pullar
        }
      }
      eyes(-4.4, 0.45, 0.2);
  }
  c.restore();
}
