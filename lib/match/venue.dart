import 'dart:math';

import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';

import '../app/fonts.dart';
import 'football_match.dart' show MatchAd, matchAds;

/// Basketbol salonu ve tenis kortu için ortak "stadyum" katmanı:
/// basamaklı tribün + hareketli seyirciler ve futboldaki gibi dönen
/// EMU reklam panoları.

/// Tribün: futboldaki gibi [field] (panoların dış kenarı) dışındaki her yer
/// yoğun, takım renklerinde seyirci noktalarıyla dolu. [excite] (0..1)
/// arttıkça kalabalık dalgalanır (zıplar).
void paintStands(
  Canvas canvas,
  Size size,
  Rect field,
  double unit, {
  required Color c0,
  required Color c1,
  required double time,
  double excite = 0,
  Color floor = const Color(0xFF15181E),
}) {
  canvas.drawRect(Offset.zero & size, Paint()..color = floor);
  final r = Random(7);
  final step = max(3.0, unit * 0.24);
  final cols = [c0, c1, const Color(0xFFDADDE3), const Color(0xFF4A505C)];
  final groups = List.generate(8, (_) => <Offset>[]);
  final count = (size.width * size.height / (step * step) * 0.32).round();
  for (var i = 0; i < count; i++) {
    final p = Offset(r.nextDouble() * size.width, r.nextDouble() * size.height);
    final k = r.nextInt(10);
    final phase = r.nextBool() ? 1 : 0;
    if (field.inflate(step * 0.4).contains(p)) continue;
    groups[(k < 3 ? 0 : (k < 6 ? 1 : (k < 8 ? 2 : 3))) * 2 + phase].add(p);
  }
  for (var g = 0; g < 8; g++) {
    final jump = excite > 0.05 ? max(0.0, sin(time * 9 + (g.isOdd ? pi : 0))) * excite * step * 0.8 : 0.0;
    canvas.drawPoints(
      PointMode.points,
      [for (final p in groups[g]) p - Offset(0, jump)],
      Paint()
        ..color = cols[g ~/ 2].withValues(alpha: 0.85)
        ..strokeWidth = step * 0.95
        ..strokeCap = StrokeCap.round,
    );
  }
}

/// Panoların yerleşimi: [inner] (saha) çevresinde, [gap] kadar dışarıda.
/// [skip] verilen bölgeler (ör. pota arkası) boş bırakılır.
List<(Offset, double, double)> adRing(Rect inner, double gap, {int perLong = 4, int perShort = 2}) {
  final out = <(Offset, double, double)>[];
  final top = inner.top - gap, bottom = inner.bottom + gap, left = inner.left - gap, right = inner.right + gap;
  final w = right - left, h = bottom - top;
  for (var i = 0; i < perShort; i++) {
    final cx = left + w * (i + 0.5) / perShort;
    out.add((Offset(cx, top), w / perShort, 0));
    out.add((Offset(cx, bottom), w / perShort, 0));
  }
  for (var i = 0; i < perLong; i++) {
    final cy = top + h * (i + 0.5) / perLong;
    out.add((Offset(left, cy), h / perLong, -pi / 2));
    out.add((Offset(right, cy), h / perLong, pi / 2));
  }
  return out;
}

/// Futboldaki gibi dilim dilim dönen reklam panoları.
void paintAdBoards(Canvas canvas, List<(Offset, double, double)> segs, double unit, double clock) {
  const period = 4.0;
  final n = matchAds.length;
  for (var s = 0; s < segs.length; s++) {
    final (c, len, rot) = segs[s];
    final local = clock - s * 0.18;
    final cycle = (local / period).floor();
    final into = local - cycle * period;
    _board(canvas, c, len, rot, unit, matchAds[(cycle + s * 2) % n], matchAds[(cycle + s * 2 + 1) % n], into);
  }
}

final _adText = <String, TextPainter>{};

void _board(Canvas canvas, Offset q, double length, double rot, double unit, MatchAd cur, MatchAd next, double into) {
  const flipStart = 3.4, flipDur = 0.22, stagger = 0.025;
  canvas.save();
  canvas.translate(q.dx, q.dy);
  canvas.rotate(rot);
  final w = length - unit * 0.3, h = unit * 0.85;
  final r = Rect.fromCenter(center: Offset.zero, width: w, height: h);
  canvas.drawRect(r.inflate(1.2), Paint()..color = const Color(0xFF0B0B0E));
  final slats = max(4, (w / (unit * 0.9)).round());
  final sw = w / slats;
  for (var i = 0; i < slats; i++) {
    final k = ((into - flipStart - i * stagger) / flipDur).clamp(0.0, 1.0);
    final squash = (cos(k * pi)).abs();
    final ad = k >= 0.5 ? next : cur;
    final slat = Rect.fromLTWH(r.left + i * sw, r.top, sw + 0.6, h);
    canvas.save();
    canvas.clipRect(slat);
    if (squash < 0.999) {
      canvas.drawRect(slat, Paint()..color = const Color(0xFF101114));
      canvas.translate(slat.center.dx, 0);
      canvas.scale(max(0.02, squash), 1);
      canvas.translate(-slat.center.dx, 0);
      canvas.clipRect(slat);
    }
    _adFace(canvas, r, ad, unit);
    if (squash < 0.999) canvas.drawRect(slat, Paint()..color = Color.fromRGBO(0, 0, 0, (1 - squash) * 0.6));
    canvas.restore();
  }
  final gap = Paint()..color = const Color(0x55000000);
  for (var i = 1; i < slats; i++) {
    canvas.drawRect(Rect.fromLTWH(r.left + i * sw - 0.4, r.top, 0.8, h), gap);
  }
  canvas.drawRect(Rect.fromLTWH(r.left, r.top, r.width, unit * 0.1), Paint()..color = const Color(0x33FFFFFF));
  canvas.restore();
}

void _adFace(Canvas canvas, Rect r, MatchAd ad, double unit) {
  canvas.drawRect(r, Paint()..color = ad.bg);
  final key = '${ad.text}|${unit.toStringAsFixed(2)}';
  final tp = _adText.putIfAbsent(
    key,
    () => TextPainter(
      text: TextSpan(
        text: ad.text,
        style: TextStyle(fontFamily: AppFonts.family, fontSize: unit * 0.62, fontWeight: FontWeight.w900, color: ad.fg),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(),
  );
  final f = min(1.0, (r.width - unit * 0.6) / tp.width);
  canvas.save();
  canvas.translate(r.center.dx, r.center.dy);
  canvas.scale(f, f);
  tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
  canvas.restore();
}
