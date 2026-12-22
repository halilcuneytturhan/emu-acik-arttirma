import 'dart:math';

import 'dart:ui' show PointMode;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../app/fonts.dart';
import 'landscape.dart';
import 'football_match.dart' show MatchAd, matchAds;

/// Basketbol salonu ve tenis kortu için ortak "stadyum" katmanı:
/// basamaklı tribün + hareketli seyirciler ve futboldaki gibi dönen
/// EMU reklam panoları.

/// Tribün: futboldaki gibi [field] (panoların dış kenarı) dışındaki her yer
/// yoğun, takım renklerinde seyirci noktalarıyla dolu. [excite] (0..1)
/// arttıkça kalabalık dalgalanır (zıplar).
String? _standsKey;
List<List<Offset>> _standsGroups = const [];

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
  final step = max(3.0, unit * 0.24);
  final cols = [c0, c1, const Color(0xFFDADDE3), const Color(0xFF4A505C)];
  // Seyirci noktaları her karede yeniden üretilmez (ısınma): boyut değişince bir kez.
  final key = '$size|$field|$step';
  if (_standsKey != key) {
    final r = Random(7);
    final groups = List.generate(8, (_) => <Offset>[]);
    final count = (size.width * size.height / (step * step) * 0.32).round();
    for (var i = 0; i < count; i++) {
      final p = Offset(r.nextDouble() * size.width, r.nextDouble() * size.height);
      final k = r.nextInt(10);
      final phase = r.nextBool() ? 1 : 0;
      if (field.inflate(step * 0.4).contains(p)) continue;
      groups[(k < 3 ? 0 : (k < 6 ? 1 : (k < 8 ? 2 : 3))) * 2 + phase].add(p);
    }
    _standsGroups = groups;
    _standsKey = key;
  }
  final groups = _standsGroups;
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

/// Salon/kort tribünü: basamaklı sıralar, koltuklar ve oturan seyirciler.
/// Sıralar sahaya paralel uzanır; alt ve üst kısımlar tam genişlikte dolar.
void paintSeatedStands(
  Canvas canvas,
  Size size,
  Rect field,
  double unit, {
  required Color c0,
  required Color c1,
  required double time,
  double excite = 0,
  Color floor = const Color(0xFF17141E),
  Color seat = const Color(0xFF7A1F2B),
  Color stepNear = const Color(0xFF2A2633),
  Color stepFar = const Color(0xFF15121B),
  int maxRows = 4,
}) {
  void draw(Canvas c, double t, double e) => _paintSeatedStandsRaw(c, size, field, unit,
      c0: c0, c1: c1, time: t, excite: e, floor: floor, seat: seat, stepNear: stepNear, stepFar: stepFar, maxRows: maxRows);
  if (excite <= 0.05) {
    final key = 'seat|$size|$field|$unit|${c0.toARGB32()}|${c1.toARGB32()}|${floor.toARGB32()}|${seat.toARGB32()}|$maxRows';
    canvas.drawPicture(_cachedStill(key, (c) => draw(c, 0, 0))!);
    return;
  }
  draw(canvas, time, excite);
}

void _paintSeatedStandsRaw(
  Canvas canvas,
  Size size,
  Rect field,
  double unit, {
  required Color c0,
  required Color c1,
  required double time,
  double excite = 0,
  Color floor = const Color(0xFF17141E),
  Color seat = const Color(0xFF7A1F2B),
  Color stepNear = const Color(0xFF2A2633),
  Color stepFar = const Color(0xFF15121B),
  int maxRows = 4,
}) {
  canvas.drawRect(Offset.zero & size, Paint()..color = floor);
  final row = max(7.0, unit * 0.9);
  final seatColor = seat;
  final seatW = max(5.0, unit * 0.62);
  final palette = [c0, c1, const Color(0xFFE8E2D6), const Color(0xFF3A3F4C), const Color(0xFFE6B53A), c0, c1];
  final skins = [const Color(0xFFE8C39E), const Color(0xFFC68E5E), const Color(0xFF8D5A3B), const Color(0xFFF1D2B6)];
  // Her yön için sıralar: sahadan dışa doğru.
  void band(Rect area, bool horizontal, int seed) {
    if (area.width <= 2 || area.height <= 2) return;
    final r = Random(seed);
    final depth = horizontal ? area.height : area.width;
    // Futboldaki gibi: kalabalık sahanın dibinde birkaç sıra, gerisi karanlık.
    final rows = min((depth / row).floor(), maxRows);
    for (var k = 0; k < rows; k++) {
      // Basamak zemini (dışa doğru koyulaşır)
      final shade = Color.lerp(stepNear, stepFar, k / max(1, rows))!;
      final stripe = horizontal
          ? Rect.fromLTWH(area.left, area.top + (area.top < field.top ? depth - (k + 1) * row : k * row), area.width, row)
          : Rect.fromLTWH(area.left + (area.left < field.left ? depth - (k + 1) * row : k * row), area.top, row, area.height);
      canvas.drawRect(stripe, Paint()..color = shade);
      canvas.drawRect(
        horizontal ? Rect.fromLTWH(stripe.left, stripe.top, stripe.width, 1) : Rect.fromLTWH(stripe.left, stripe.top, 1, stripe.height),
        Paint()..color = const Color(0x22FFFFFF),
      );
      final len = horizontal ? area.width : area.height;
      final n = (len / seatW).floor();
      for (var i = 0; i < n; i++) {
        final along0 = i * seatW + seatW / 2;
        final chairC = horizontal ? Offset(area.left + along0, stripe.center.dy) : Offset(stripe.center.dx, area.top + along0);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: chairC + Offset(0, row * 0.12), width: seatW * 0.86, height: row * 0.62), Radius.circular(seatW * 0.15)),
          Paint()..color = seatColor,
        );
        if (r.nextDouble() < 0.12) continue; // boş koltuk
        final col = palette[r.nextInt(palette.length)];
        final skin = skins[r.nextInt(skins.length)];
        final phase = r.nextDouble() * pi * 2;
        final jump = excite > 0.05 ? max(0.0, sin(time * (7 + r.nextDouble() * 3) + phase)) * excite * seatW * 0.5 : 0.0;
        final along = i * seatW + seatW / 2 + (r.nextDouble() - 0.5) * 1.5;
        final c = horizontal ? Offset(area.left + along, stripe.center.dy - jump) : Offset(stripe.center.dx, area.top + along - jump);
        final bw = seatW * 0.78, bh = row * 0.42;
        canvas.drawRect(Rect.fromCenter(center: c + Offset(0, bh * 0.35), width: bw, height: bh), Paint()..color = col);
        canvas.drawCircle(c - Offset(0, bh * 0.25), seatW * 0.27, Paint()..color = skin);
        // Coşkuda kollar havada
        if (jump > seatW * 0.15) {
          final arm = Paint()
            ..color = skin
            ..strokeWidth = max(1.0, seatW * 0.14);
          canvas.drawLine(c + Offset(-bw * 0.45, 0), c + Offset(-bw * 0.6, -bh * 0.9), arm);
          canvas.drawLine(c + Offset(bw * 0.45, 0), c + Offset(bw * 0.6, -bh * 0.9), arm);
        }
      }
    }
  }

  band(Rect.fromLTRB(0, 0, size.width, field.top), true, 11);
  band(Rect.fromLTRB(0, field.bottom, size.width, size.height), true, 12);
  band(Rect.fromLTRB(0, field.top, field.left, field.bottom), false, 13);
  band(Rect.fromLTRB(field.right, field.top, size.width, field.bottom), false, 14);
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
    var r = rot;
    if (sportLand) {
      // Saha yatay dönükken yazılar futboldaki gibi düz okunsun.
      var screen = rot + pi / 2;
      if ((screen - pi).abs() < 0.01) screen = 0;
      r = screen - pi / 2;
    }
    _board(canvas, c, len, r, unit, matchAds[(cycle + s * 2) % n], matchAds[(cycle + s * 2 + 1) % n], into);
  }
}

final _adText = <String, TextPainter>{};

/// Panonun yüzü (3 boyutlu stadyum da kullanır).
void paintAdFace(Canvas canvas, Rect r, MatchAd ad, double unit) => _adFace(canvas, r, ad, unit);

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

/// Futbol maçının stadyumuyla birebir aynı yerleşim: aynı ekran payları
/// (üstte 175, altta 180), aynı saha dikdörtgeni (40x60 m oranı), aynı
/// noktalı tribün, aynı koyu pano bandı ve dönen panolar. Diğer sporlar
/// kendi sahalarını bu dikdörtgenin içine yerleştirir.
const _fbW = 40.0, _fbH = 60.0;

/// Futboldaki saha dikdörtgeni (ekran pikseli) ve metre başına piksel.
(Rect, double) footballFrame(Size size) {
  // Yatayda (saha dönük) futboldaki gibi: üst-alt pay yok, saha ekran genişliğini doldurur.
  final topPad = sportLand ? 4.0 : 175.0, bottomPad = sportLand ? 4.0 : 180.0;
  final (li, ri) = sportLand ? sportLandInsets : (0.0, 0.0);
  final w = size.width - li - ri;
  final scale = min(w / (_fbW + 5.6), (size.height - topPad - bottomPad) / (_fbH + 5.6));
  final o = Offset(li + (w - _fbW * scale) / 2, topPad + (size.height - topPad - bottomPad - _fbH * scale) / 2);
  return (o & Size(_fbW * scale, _fbH * scale), scale);
}

List<(Offset, int)>? _fbCrowd;
List<(Offset, int)> _fbCrowdDots() => _fbCrowd ??= () {
  final r = Random(7);
  final out = <(Offset, int)>[];
  for (var i = 0; i < 1400; i++) {
    final depth = 3.4 + r.nextDouble() * 9;
    final p = switch (r.nextInt(4)) {
      0 => Offset(-12 + r.nextDouble() * (_fbW + 24), -depth),
      1 => Offset(-12 + r.nextDouble() * (_fbW + 24), _fbH + depth),
      2 => Offset(-depth, r.nextDouble() * _fbH),
      _ => Offset(_fbW + depth, r.nextDouble() * _fbH),
    };
    out.add((p, r.nextInt(10)));
  }
  return out;
}();

/// Seyirci tarzı: futbol noktalı kalabalık; diğerleri kendine özgü.
enum CrowdStyle { dots, arena, tennis, motor, fight, track, pool }

/// Futbol kalabalığının kapladığı bantta (sahadan 3.4–12.4 m dışarıda)
/// sıra sıra seyirci figürleri.
final _crowdPics = <String, ui.Picture>{};

/// Coşku yokken seyirci hareketsizdir: bir kez kaydedilip yeniden kullanılır.
ui.Picture? _cachedStill(String key, void Function(Canvas c) draw) {
  var pic = _crowdPics[key];
  if (pic == null) {
    if (_crowdPics.length > 8) _crowdPics.clear();
    final rec = ui.PictureRecorder();
    draw(Canvas(rec));
    pic = _crowdPics[key] = rec.endRecording();
  }
  return pic;
}

void _figureCrowd(Canvas canvas, Rect field, double scale, CrowdStyle style, Color c0, Color c1, double time, double excite) {
  if (excite <= 0.05 && style != CrowdStyle.track && style != CrowdStyle.motor) {
    canvas.drawPicture(_cachedStill('fig|$field|$scale|$style|${c0.toARGB32()}|${c1.toARGB32()}',
        (c) => _figureCrowdRaw(c, field, scale, style, c0, c1, 0, 0))!);
    return;
  }
  _figureCrowdRaw(canvas, field, scale, style, c0, c1, time, excite);
}

void _figureCrowdRaw(Canvas canvas, Rect field, double scale, CrowdStyle style, Color c0, Color c1, double time, double excite) {
  final r = Random(11);
  final step = scale * 1.05; // koltuk aralığı
  final skins = [const Color(0xFFE8C39E), const Color(0xFFC68E5E), const Color(0xFF8D5A3B), const Color(0xFFF1D2B6)];
  final palette = switch (style) {
    CrowdStyle.arena => [c0, c1, c0, c1, const Color(0xFF26222C), const Color(0xFFE6B53A)],
    CrowdStyle.tennis => [Colors.white, const Color(0xFFF4EEDC), const Color(0xFFBFE3F2), const Color(0xFFF7C9D4), const Color(0xFFD9EFC4), const Color(0xFFFFF1A8)],
    CrowdStyle.pool => [Colors.white, const Color(0xFF7FD4F0), const Color(0xFFF7E37A), c0, c1, const Color(0xFFF4A3C0)],
    CrowdStyle.track => [Colors.white, c0, c1, const Color(0xFFF2C21B), const Color(0xFF2B6FD6), const Color(0xFF2FA84F), const Color(0xFFD7262E)],
    CrowdStyle.fight => [const Color(0xFF1E1E24), const Color(0xFF2A2A32), const Color(0xFF3A3540), c0, c1, const Color(0xFF4A4A55)],
    _ => [c0, c1, const Color(0xFF2B2E35), const Color(0xFFDADDE3), const Color(0xFFD7262E)],
  };
  final inner = field.inflate(3.4 * scale), outer = field.inflate(12.4 * scale);
  void person(Offset c, int seed) {
    final rr = Random(seed);
    final body = palette[rr.nextInt(palette.length)];
    final skin = skins[rr.nextInt(skins.length)];
    final phase = rr.nextDouble() * pi * 2;
    var jump = excite > 0.05 ? max(0.0, sin(time * 8 + phase)) * excite * scale * 0.35 : 0.0;
    // Atletizm: tribünde dönen "meksika dalgası"
    final wave = style == CrowdStyle.track ? pow(max(0.0, cos(atan2(c.dy - field.center.dy, c.dx - field.center.dx) - time * 1.3)), 10).toDouble() : 0.0;
    jump = max(jump, wave * scale * 0.45);
    final p = c - Offset(0, jump);
    final bw = scale * 0.72, bh = scale * 0.5;
    canvas.drawRect(Rect.fromCenter(center: p + Offset(0, bh * 0.45), width: bw, height: bh), Paint()..color = body);
    canvas.drawCircle(p - Offset(0, bh * 0.2), scale * 0.24, Paint()..color = skin);
    switch (style) {
      case CrowdStyle.tennis:
        final k = rr.nextInt(10);
        if (k < 3) {
          // Hasır şapka
          canvas.drawOval(Rect.fromCenter(center: p - Offset(0, bh * 0.38), width: scale * 0.7, height: scale * 0.22), Paint()..color = const Color(0xFFE9D7A0));
        } else if (k == 3) {
          // Güneş şemsiyesi
          final col = [const Color(0xFFD7262E), Colors.white, const Color(0xFF2F6FB3)][rr.nextInt(3)];
          canvas.drawArc(Rect.fromCenter(center: p - Offset(0, bh * 0.5), width: scale * 1.5, height: scale * 1.0), pi, pi, true, Paint()..color = col);
        }
      case CrowdStyle.motor:
        if (rr.nextInt(4) == 0) {
          // Dalgalanan bayrak
          final pole = p + Offset(bw * 0.45, -bh * 0.2);
          final top = pole - Offset(0, scale * 1.1);
          canvas.drawLine(pole, top, Paint()..color = const Color(0xFFCCCCCC)..strokeWidth = 1);
          final wave = sin(time * 6 + phase) * scale * 0.12;
          final fc = rr.nextBool() ? c0 : c1;
          canvas.drawPath(
            Path()
              ..moveTo(top.dx, top.dy)
              ..quadraticBezierTo(top.dx + scale * 0.4, top.dy + wave, top.dx + scale * 0.8, top.dy + wave * 0.5)
              ..lineTo(top.dx + scale * 0.8, top.dy + scale * 0.5 + wave * 0.5)
              ..quadraticBezierTo(top.dx + scale * 0.4, top.dy + scale * 0.5 + wave, top.dx, top.dy + scale * 0.5)
              ..close(),
            Paint()..color = fc,
          );
        }
      case CrowdStyle.arena:
        if (jump > scale * 0.1) {
          final arm = Paint()
            ..color = skin
            ..strokeWidth = max(1.0, scale * 0.12);
          canvas.drawLine(p + Offset(-bw * 0.45, bh * 0.1), p + Offset(-bw * 0.6, -bh * 0.9), arm);
          canvas.drawLine(p + Offset(bw * 0.45, bh * 0.1), p + Offset(bw * 0.6, -bh * 0.9), arm);
        }
      case CrowdStyle.fight:
        // Karanlık salon: telefon ışıkları ve flaşlar, heyecanda yumruk havada
        if (rr.nextInt(7) == 0) {
          final on = sin(time * 3 + phase * 3) > 0.2;
          canvas.drawRect(Rect.fromCenter(center: p + Offset(bw * 0.4, -bh * 0.5), width: scale * 0.22, height: scale * 0.34), Paint()..color = on ? const Color(0xFFEFF6FF) : const Color(0xFF6A7A8A));
        }
        if (rr.nextInt(40) == 0 && sin(time * 11 + phase * 7) > 0.92) {
          canvas.drawCircle(p, scale * 0.7, Paint()..color = const Color(0x99FFFFFF));
        }
        if (jump > scale * 0.1) {
          canvas.drawLine(p + Offset(bw * 0.45, bh * 0.1), p + Offset(bw * 0.5, -bh * 1.0), Paint()..color = skin..strokeWidth = max(1.0, scale * 0.12));
        }
      case CrowdStyle.track:
        if (wave > 0.3) {
          final arm = Paint()
            ..color = skin
            ..strokeWidth = max(1.0, scale * 0.12);
          canvas.drawLine(p + Offset(-bw * 0.45, bh * 0.1), p + Offset(-bw * 0.55, -bh * 1.0), arm);
          canvas.drawLine(p + Offset(bw * 0.45, bh * 0.1), p + Offset(bw * 0.55, -bh * 1.0), arm);
        } else if (rr.nextInt(9) == 0) {
          // ülke bayrağı gibi renkli pankart
          final fc = [c0, c1, Colors.white, const Color(0xFFE6B53A)][rr.nextInt(4)];
          canvas.drawRect(Rect.fromCenter(center: p - Offset(0, bh * 0.9), width: scale * 0.9, height: scale * 0.45), Paint()..color = fc);
        }
      case CrowdStyle.pool:
        // Havuz başı: havlu sallayan, şapkalı yazlık seyirci
        final k = rr.nextInt(8);
        if (k == 0) {
          final sw = sin(time * 5 + phase) * scale * 0.35;
          final hand = p + Offset(bw * 0.5, -bh * 0.9);
          final col = [c0, c1, const Color(0xFFF7E37A), const Color(0xFF7FD4F0)][rr.nextInt(4)];
          canvas.drawLine(p + Offset(bw * 0.4, 0), hand, Paint()..color = skin..strokeWidth = max(1.0, scale * 0.12));
          canvas.drawRect(Rect.fromLTWH(hand.dx + sw - scale * 0.1, hand.dy - scale * 0.5, scale * 0.6, scale * 0.45), Paint()..color = col);
        } else if (k == 1) {
          canvas.drawArc(Rect.fromCenter(center: p - Offset(0, bh * 0.3), width: scale * 0.5, height: scale * 0.4), pi, pi, true, Paint()..color = c0);
        }
      case CrowdStyle.dots:
        break;
    }
  }

  // Sıralar: üst/alt bantta yatay, yanlarda dikey; her koltuk %85 dolu.
  var seed = 0;
  for (var y = inner.top - step * 0.6; y > outer.top; y -= step) {
    for (var x = outer.left + step / 2; x < outer.right; x += step) {
      seed++;
      if (r.nextDouble() < 0.85) person(Offset(x + (r.nextDouble() - 0.5) * 2, y), seed);
    }
  }
  for (var y = inner.bottom + step * 0.6; y < outer.bottom; y += step) {
    for (var x = outer.left + step / 2; x < outer.right; x += step) {
      seed++;
      if (r.nextDouble() < 0.85) person(Offset(x + (r.nextDouble() - 0.5) * 2, y), seed);
    }
  }
  for (final left in [true, false]) {
    for (var d = step * 0.6; inner.left - d > outer.left; d += step) {
      final x = left ? inner.left - d : inner.right + d;
      for (var y = inner.top + step / 2; y < inner.bottom; y += step) {
        seed++;
        if (r.nextDouble() < 0.85) person(Offset(x, y + (r.nextDouble() - 0.5) * 2), seed);
      }
    }
  }
}

/// Futbol stadyumunu çizer; iç zemini [surface] renginde doldurur.
/// Dönüş: saha dikdörtgeni ve ölçek (futbolla aynı).
(Rect, double) paintFootballStadium(
  Canvas canvas,
  Size size, {
  required Color c0,
  required Color c1,
  required double time,
  required Color surface,
  double excite = 0,
  CrowdStyle crowd = CrowdStyle.dots,
  Color stand = const Color(0xFF15181E),
}) {
  final (field, scale) = footballFrame(size);
  Offset at(Offset p) => field.topLeft + p * scale;
  paintOutside(canvas, size, time);
  paintStadiumShell(canvas, Rect.fromPoints(at(const Offset(-13, -13)), at(const Offset(_fbW + 13, _fbH + 13))), scale, turned: sportLand);
  canvas.drawRect(
    Rect.fromPoints(at(const Offset(-13, -13)), at(const Offset(_fbW + 13, _fbH + 13))),
    Paint()..color = stand,
  );
  if (crowd != CrowdStyle.dots) {
    _figureCrowd(canvas, field, scale, crowd, c0, c1, time, excite);
  }
  final groups = List.generate(8, (_) => <Offset>[]);
  var i = 0;
  for (final (p, k) in crowd == CrowdStyle.dots ? _fbCrowdDots() : const <(Offset, int)>[]) {
    groups[(k < 3 ? 0 : (k < 6 ? 1 : (k < 8 ? 2 : 3))) * 2 + (i++ & 1)].add(at(p));
  }
  final cols = [c0, c1, const Color(0xFFDADDE3), const Color(0xFF4A505C)];
  for (var g = 0; g < 8; g++) {
    final jump = excite > 0.05 ? max(0.0, sin(time * 9 + (g.isOdd ? pi : 0))) * excite * scale * 0.5 : 0.0;
    canvas.drawPoints(
      PointMode.points,
      [for (final p in groups[g]) p - Offset(0, jump)],
      Paint()
        ..color = cols[g ~/ 2].withValues(alpha: 0.8)
        ..strokeWidth = scale * 0.55
        ..strokeCap = StrokeCap.round,
    );
  }
  final board = Rect.fromPoints(at(const Offset(-2.8, -2.8)), at(const Offset(_fbW + 2.8, _fbH + 2.8)));
  canvas.drawRRect(RRect.fromRectAndRadius(board, Radius.circular(scale)), Paint()..color = const Color(0xFF1B1E24));
  // Panolar (futboldaki gibi: üst/altta iki, yanlarda beşer)
  final segs = <(Offset, double, double)>[];
  for (final y in [-2.1, _fbH + 2.1]) {
    for (var k = 0; k < 2; k++) {
      segs.add((at(Offset(_fbW * (k + 0.5) / 2, y)), _fbW / 2 * scale, 0));
    }
  }
  for (var k = 0; k < 5; k++) {
    segs.add((at(Offset(-2.1, _fbH * (k + 0.5) / 5)), _fbH / 5 * scale, -pi / 2));
    segs.add((at(Offset(_fbW + 2.1, _fbH * (k + 0.5) / 5)), _fbH / 5 * scale, pi / 2));
  }
  paintAdBoards(canvas, segs, scale * 1.6, time);
  canvas.drawRect(Rect.fromPoints(at(const Offset(-1.4, -1.4)), at(const Offset(_fbW + 1.4, _fbH + 1.4))), Paint()..color = surface);
  return (field, scale);
}

// ── Stadyumun dışı: kuşbakışı mini şehir + süzülen bulutlar ──────────────────
// Kuşbakışı çizildiği için saha yatayda dönse de yönü bozulmaz.
ui.Picture? _cityPic;
Size? _citySize;

ui.Picture _city(Size size) {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  final r = Random(11);
  c.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF12161C));
  const cell = 46.0, road = 9.0;
  final roadP = Paint()..color = const Color(0xFF0A0C10);
  final lineP = Paint()..color = const Color(0x55E8C45A);
  // Yollar
  for (var x = 0.0; x < size.width + cell; x += cell) {
    c.drawRect(Rect.fromLTWH(x, 0, road, size.height), roadP);
    for (var y = 0.0; y < size.height; y += 8) {
      c.drawRect(Rect.fromLTWH(x + road / 2 - 0.5, y, 1, 3), lineP);
    }
  }
  for (var y = 0.0; y < size.height + cell; y += cell) {
    c.drawRect(Rect.fromLTWH(0, y, size.width, road), roadP);
    for (var x = 0.0; x < size.width; x += 8) {
      c.drawRect(Rect.fromLTWH(x, y + road / 2 - 0.5, 3, 1), lineP);
    }
  }
  const roofs = [Color(0xFF2B3340), Color(0xFF3A3236), Color(0xFF2E3A36), Color(0xFF3B3A44), Color(0xFF433A2E), Color(0xFF283546)];
  final win = Paint()..color = const Color(0xFFFFD27A);
  for (var bx = 0.0; bx < size.width; bx += cell) {
    for (var by = 0.0; by < size.height; by += cell) {
      final block = Rect.fromLTWH(bx + road + 2, by + road + 2, cell - road - 4, cell - road - 4);
      if (r.nextDouble() < 0.18) {
        // Park: çim + ağaçlar
        c.drawRect(block, Paint()..color = const Color(0xFF1E3524));
        for (var k = 0; k < 4; k++) {
          final p = block.topLeft + Offset(4 + r.nextDouble() * (block.width - 8), 4 + r.nextDouble() * (block.height - 8));
          c.drawCircle(p + const Offset(1.5, 1.5), 4, Paint()..color = const Color(0x66000000));
          c.drawCircle(p, 4, Paint()..color = const Color(0xFF2F5A34));
          c.drawCircle(p - const Offset(1.2, 1.2), 1.8, Paint()..color = const Color(0xFF4A7D45));
        }
        continue;
      }
      // Blokta 1-4 bina (çatı + gölge + çatı detayı + yanan pencere ışıkları)
      final split = r.nextInt(3);
      final parts = <Rect>[];
      if (split == 0) {
        parts.add(block);
      } else if (split == 1) {
        final h = block.width / 2;
        parts..add(Rect.fromLTWH(block.left, block.top, h - 1.5, block.height))..add(Rect.fromLTWH(block.left + h + 1.5, block.top, h - 1.5, block.height));
      } else {
        final h = block.width / 2;
        for (final dx in [0.0, h + 1.5]) {
          for (final dy in [0.0, h + 1.5]) {
            parts.add(Rect.fromLTWH(block.left + dx, block.top + dy, h - 1.5, h - 1.5));
          }
        }
      }
      for (final b in parts) {
        final tall = 2.0 + r.nextDouble() * 4;
        c.drawRect(b.shift(Offset(tall, tall)), Paint()..color = const Color(0x88000000));
        final col = roofs[r.nextInt(roofs.length)];
        c.drawRect(b, Paint()..color = col);
        c.drawRect(Rect.fromLTWH(b.left, b.top, b.width, 1.5), Paint()..color = Color.lerp(col, Colors.white, 0.18)!);
        c.drawRect(Rect.fromLTWH(b.left, b.top, 1.5, b.height), Paint()..color = Color.lerp(col, Colors.white, 0.12)!);
        if (b.width > 10 && r.nextBool()) {
          // Çatıda klima / su deposu
          c.drawRect(Rect.fromLTWH(b.left + 3, b.top + 3, 4, 4), Paint()..color = Color.lerp(col, Colors.black, 0.35)!);
        }
        for (var k = 0; k < 3; k++) {
          if (r.nextDouble() < 0.55) {
            c.drawRect(Rect.fromLTWH(b.left + 2 + r.nextDouble() * (b.width - 5), b.top + 2 + r.nextDouble() * (b.height - 5), 1.6, 1.6), win);
          }
        }
      }
    }
  }
  return rec.endRecording();
}

/// Tribünlerin dışındaki boşluğu doldurur: şehir (sabit) + yollarda farlı
/// arabalar + yavaşça süzülen yarı saydam bulutlar.
void paintOutside(Canvas canvas, Size size, double time) {
  if (_citySize != size) {
    _cityPic = _city(size);
    _citySize = size;
  }
  canvas.drawPicture(_cityPic!);
  // Arabalar: yollarda gidip gelen ışık noktaları
  const cell = 46.0, road = 9.0;
  final r = Random(5);
  final head = Paint()..color = const Color(0xFFFFF1C2);
  final tail = Paint()..color = const Color(0xFFFF4A3A);
  for (var i = 0; i < 26; i++) {
    final vertical = r.nextBool();
    final lane = (r.nextInt(40)) * cell + (r.nextBool() ? 2.5 : road - 4.5);
    final speed = 14 + r.nextDouble() * 22;
    final dir = r.nextBool() ? 1.0 : -1.0;
    final len = vertical ? size.height : size.width;
    if (lane > (vertical ? size.width : size.height)) continue;
    var t = (r.nextDouble() * len + dir * time * speed) % (len + 20);
    if (t < 0) t += len + 20;
    final body = Paint()..color = [const Color(0xFFB8402E), const Color(0xFF3A6FB8), const Color(0xFFD9D9D9), const Color(0xFFE0B23A)][i % 4];
    final rect = vertical ? Rect.fromLTWH(lane, t - 10, 2.2, 4.5) : Rect.fromLTWH(t - 10, lane, 4.5, 2.2);
    canvas.drawRect(rect, body);
    final front = dir > 0 ? (vertical ? rect.bottomLeft : rect.topRight) : (vertical ? rect.topLeft : rect.topLeft);
    canvas.drawRect((vertical ? Rect.fromLTWH(front.dx, front.dy - (dir > 0 ? 1 : 0), 2.2, 1) : Rect.fromLTWH(front.dx - (dir > 0 ? 1 : 0), front.dy, 1, 2.2)), head);
    final back = dir > 0 ? (vertical ? rect.topLeft : rect.topLeft) : (vertical ? rect.bottomLeft : rect.topRight);
    canvas.drawRect((vertical ? Rect.fromLTWH(back.dx, back.dy - (dir > 0 ? 0 : 1), 2.2, 1) : Rect.fromLTWH(back.dx - (dir > 0 ? 0 : 1), back.dy, 1, 2.2)), tail);
  }
  // Bulutlar: gölgesi yerde, kendisi üstte, rüzgârla kayar
  final cr = Random(3);
  for (var i = 0; i < 7; i++) {
    final w = 60 + cr.nextDouble() * 70;
    final span = size.width + w * 2;
    final x = (cr.nextDouble() * span + time * (5 + cr.nextDouble() * 5)) % span - w;
    final y = cr.nextDouble() * size.height;
    void blob(Offset o, Paint p) {
      for (var k = 0; k < 5; k++) {
        final rr = Random(i * 17 + k);
        canvas.drawOval(Rect.fromCenter(center: o + Offset((k - 2) * w * 0.18, (rr.nextDouble() - 0.5) * w * 0.18), width: w * (0.35 + rr.nextDouble() * 0.2), height: w * (0.25 + rr.nextDouble() * 0.15)), p);
      }
    }
    blob(Offset(x + 14, y + 18), Paint()..color = const Color(0x33000000));
    blob(Offset(x, y), Paint()..color = const Color(0x2EFFFFFF));
  }
  // Göz almasın: şehir loş kalır, saha öne çıkar.
  canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0x8C07080B));
}

/// Stadyum yapısı: tribünleri ([stands]) şehirden ayıran dış cephe halkası,
/// çatı kirişleri, köşelerde ışık kuleleri ve çevresinde ağaçlı, otoparklı
/// beton meydan. Şehir artık tribünün dibine kadar gelmez.
///
/// [turned]: tuval yatay ekran için 90° dönükse (diğer sporlar) yapı da
/// döndürülür; böylece otopark/ağaçlar ekranda futboldakiyle aynı yerde durur.
final _shellPics = <String, ui.Picture>{};

void paintStadiumShell(Canvas canvas, Rect stands, double scale, {bool turned = false}) {
  // Sabit yapı bir kez kaydedilir, her karede yeniden hesaplanmaz (ısınma).
  final key = '$stands|$scale|$turned';
  var pic = _shellPics[key];
  if (pic == null) {
    if (_shellPics.length > 6) _shellPics.clear();
    final rec = ui.PictureRecorder();
    _paintShell(Canvas(rec), stands, scale, turned: turned);
    pic = _shellPics[key] = rec.endRecording();
  }
  canvas.drawPicture(pic);
}

void _paintShell(Canvas canvas, Rect stands, double scale, {bool turned = false}) {
  if (turned) {
    final o = stands.center;
    canvas.save();
    canvas.translate(o.dx, o.dy);
    canvas.rotate(-pi / 2);
    canvas.translate(-o.dx, -o.dy);
    paintStadiumShell(canvas, Rect.fromCenter(center: o, width: stands.height, height: stands.width), scale);
    canvas.restore();
    return;
  }
  final m = scale; // metre başına piksel
  // Meydan (beton) + kenarında yeşil şerit
  final plaza = RRect.fromRectAndRadius(stands.inflate(m * 9), Radius.circular(m * 7));
  canvas.drawRRect(plaza.inflate(m * 1.2), Paint()..color = const Color(0xFF1E3524));
  canvas.drawRRect(plaza, Paint()..color = const Color(0xFF26292D));
  // Meydan döşemesi: ince karolar
  final tile = Paint()
    ..color = const Color(0x22FFFFFF)
    ..strokeWidth = max(0.5, m * 0.06);
  canvas.save();
  canvas.clipRRect(plaza);
  for (var x = plaza.left; x < plaza.right; x += m * 1.6) {
    canvas.drawLine(Offset(x, plaza.top), Offset(x, plaza.bottom), tile);
  }
  for (var y = plaza.top; y < plaza.bottom; y += m * 1.6) {
    canvas.drawLine(Offset(plaza.left, y), Offset(plaza.right, y), tile);
  }
  // Üst ve altta otopark şeritleri (park etmiş arabalar)
  final r = Random(21);
  const carCols = [Color(0xFFB8402E), Color(0xFF3A6FB8), Color(0xFFD9D9D9), Color(0xFFE0B23A), Color(0xFF2A2D33)];
  final lot = Paint()..color = const Color(0xFF26292E);
  final stripe = Paint()
    ..color = const Color(0x66FFFFFF)
    ..strokeWidth = max(0.6, m * 0.08);
  for (final top in [true, false]) {
    final y0 = top ? plaza.top + m * 1.2 : stands.bottom + m * 3.6;
    final area = Rect.fromLTRB(stands.left + m * 4, y0, stands.right - m * 4, y0 + m * 4.2);
    canvas.drawRect(area, lot);
    for (var x = area.left; x <= area.right; x += m * 1.3) {
      canvas.drawLine(Offset(x, area.top), Offset(x, area.top + m * 1.8), stripe);
      canvas.drawLine(Offset(x, area.bottom - m * 1.8), Offset(x, area.bottom), stripe);
      for (final yy in [area.top + m * 0.2, area.bottom - m * 1.6]) {
        if (x + m * 1.3 <= area.right && r.nextDouble() < 0.7) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(x + m * 0.25, yy, m * 0.8, m * 1.4), Radius.circular(m * 0.2)),
            Paint()..color = carCols[r.nextInt(carCols.length)],
          );
        }
      }
    }
  }
  // Yanlarda ağaç sıraları
  for (final left in [true, false]) {
    final x = left ? plaza.left + m * 2.6 : plaza.right - m * 2.6;
    for (var y = stands.top + m * 2; y < stands.bottom - m; y += m * 3.2) {
      final p = Offset(x, y);
      canvas.drawCircle(p + Offset(m * 0.3, m * 0.3), m * 1.1, Paint()..color = const Color(0x66000000));
      canvas.drawCircle(p, m * 1.1, Paint()..color = const Color(0xFF2F5A34));
      canvas.drawCircle(p - Offset(m * 0.35, m * 0.35), m * 0.5, Paint()..color = const Color(0xFF4A7D45));
    }
  }
  canvas.restore();
  // Dış cephe: gölge + açık renk halka + çatı kirişleri
  final shell = RRect.fromRectAndRadius(stands.inflate(m * 3), Radius.circular(m * 4));
  canvas.drawRRect(shell.shift(Offset(m * 0.8, m * 0.8)), Paint()..color = const Color(0x99000000));
  canvas.drawRRect(shell, Paint()..color = const Color(0xFF7E838C));
  canvas.drawRRect(shell.deflate(m * 1.3), Paint()..color = const Color(0xFF555A63));
  final rib = Paint()
    ..color = const Color(0xFF41454D)
    ..strokeWidth = max(1.0, m * 0.22);
  final c = stands.center;
  final outer = shell.outerRect, inner = stands;
  for (var a = 0.0; a < 2 * pi; a += pi / 28) {
    final d = Offset(cos(a), sin(a));
    Offset hit(Rect rc) {
      final tx = d.dx.abs() < 1e-6 ? double.infinity : (rc.width / 2) / d.dx.abs();
      final ty = d.dy.abs() < 1e-6 ? double.infinity : (rc.height / 2) / d.dy.abs();
      return c + d * min(tx, ty);
    }
    canvas.drawLine(hit(inner), hit(outer.deflate(m * 0.4)), rib);
  }
  // Giriş kapıları: dört yüzün ortasında koyu açıklıklar
  final gate = Paint()..color = const Color(0xFF2A2D33);
  for (final g in [
    Rect.fromCenter(center: Offset(c.dx, outer.top + m * 0.65), width: m * 5, height: m * 1.3),
    Rect.fromCenter(center: Offset(c.dx, outer.bottom - m * 0.65), width: m * 5, height: m * 1.3),
    Rect.fromCenter(center: Offset(outer.left + m * 0.65, c.dy), width: m * 1.3, height: m * 5),
    Rect.fromCenter(center: Offset(outer.right - m * 0.65, c.dy), width: m * 1.3, height: m * 5),
  ]) {
    canvas.drawRect(g, gate);
  }
  // Köşelerde ışık kuleleri
  for (final p in [outer.topLeft, outer.topRight, outer.bottomLeft, outer.bottomRight]) {
    final q = p + Offset(p.dx < c.dx ? m * 2.2 : -m * 2.2, p.dy < c.dy ? m * 2.2 : -m * 2.2);
    canvas.drawCircle(q, m * 1.6, Paint()..color = const Color(0x33FFF3C4));
    canvas.drawRect(Rect.fromCenter(center: q, width: m * 1.4, height: m * 1.0), Paint()..color = const Color(0xFF3A3F48));
    canvas.drawRect(Rect.fromCenter(center: q, width: m * 1.1, height: m * 0.6), Paint()..color = const Color(0xFFFFF1C2));
  }
}
