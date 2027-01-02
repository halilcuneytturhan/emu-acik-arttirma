import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../widgets/salon.dart';

/// Maçların Blender'da çizilen parçaları (tool/blender/mac_render.py): kafalar,
/// toplar, zemin dokuları ve tuşlar. Görseller yüklenemezse her işlev false
/// döner ve çağıran eski çizimini kullanır.

// ---------------------------------------------------------------- kafa
/// Atlas satırları (mac_render.py'deki KAFA sırası).
const kafaKatman = ['ten', 'goz', 'kas', 'sac_buzz', 'sac_short', 'sac_slick', 'sac_curly', 'sac_afro', 'sac_long', 'sac_bun', 'sac_receding', 'sakal_stubble', 'sakal_full', 'sakal_mustache', 'sakal_goatee', 'maske', 'bant', 'boya', 'bone', 'bone_kulak', 'kask'];

/// Yüzü dönük 0, sırtı dönük 12.
const kafaAci = 13;

/// Bir kafa katmanını 12x12'lik yüz ızgarasına oturtur; [renk] verilirse boyar.
void kafaCiz(Canvas c, String katman, int aci, [Color? renk]) {
  final img = Salon.instance.kafa;
  if (img == null) return;
  const g = 128.0, d = 17.6;
  c.drawImageRect(
    img,
    Rect.fromLTWH(aci * g + .5, kafaKatman.indexOf(katman) * g + .5, g - 1, g - 1),
    Rect.fromCenter(center: const Offset(6, 6.9), width: d, height: d),
    Paint()
      ..filterQuality = FilterQuality.medium
      ..colorFilter = renk == null ? null : ColorFilter.mode(renk, BlendMode.modulate),
  );
}

// ---------------------------------------------------------------- top
enum Top { futbol, yama, basket, voley, tenis, hentbol, sutopu }

/// [b] merkezli, [r] yarıçaplı, [donus] radyan yuvarlanmış top.
bool topCiz(Canvas c, Offset b, double r, Top tur, double donus, {Color? renk, Color? yama}) {
  final img = Salon.instance.top;
  if (img == null) return false;
  final k = ((donus / (2 * pi) * 16).floor() % 16).toDouble();
  void kat(Top t, Color? col) => c.drawImageRect(
    img,
    Rect.fromLTWH(k * 96 + .5, t.index * 96.0 + .5, 95, 95),
    Rect.fromCircle(center: b, radius: r * 1.05),
    Paint()
      ..filterQuality = FilterQuality.medium
      ..colorFilter = col == null ? null : ColorFilter.mode(col, BlendMode.modulate),
  );
  // İnce koyu kenar: top açık zeminde de seçilir.
  c.drawCircle(b, r + max(.6, r * .05), Paint()..color = const Color(0x99101010));
  kat(tur, renk);
  if (yama != null) kat(Top.yama, yama);
  return true;
}

// ---------------------------------------------------------------- zemin
Paint _doseme(ui.Image img, Offset o, double birim) => Paint()
  ..shader = ui.ImageShader(
    img,
    TileMode.repeated,
    TileMode.repeated,
    Float64List.fromList([birim / img.width, 0, 0, 0, 0, birim / img.width, 0, 0, 0, 0, 1, 0, o.dx, o.dy, 0, 1]),
    filterQuality: FilterQuality.medium,
  );

/// Çimin ışık-gölgesi: altındaki yeşilin (şeritler, desen) üstüne serilir.
bool cimSer(Canvas c, Rect r, double s) {
  final img = Salon.instance.cim;
  if (img == null) return false;
  c.drawRect(r, _doseme(img, r.topLeft, s * 7));
  return true;
}

/// Kayın parke; [s] bir metrenin boyu.
bool parkeSer(Canvas c, Rect r, double s) {
  final img = Salon.instance.parke;
  if (img == null) return false;
  c.drawRect(r, _doseme(img, r.topLeft, s * 2.6));
  return true;
}

/// Salon ışığının cilalı zemindeki yansıması.
void zeminIsigi(Canvas c, Rect r, [double guc = .2]) => c.drawRect(
  r,
  Paint()
    ..shader = RadialGradient(radius: .75, colors: [Color.fromRGBO(255, 250, 235, guc), const Color(0x00FFFAEB), Color.fromRGBO(0, 0, 0, guc * .9)], stops: const [0, .55, 1]).createShader(r),
);

// ---------------------------------------------------------------- tuş
/// Pirinç çemberli mineli tuş. [dolum] çemberin üstünde akan halka (ŞUT gücü,
/// KOŞ dayanıklılığı); [yesil] doğru basma aralığını gösterir.
bool tusCiz(Canvas c, Size size, List<Color> ramp, {required bool basili, double? dolum, bool yesil = false, Color dolu = const Color(0xFFFFE9A8)}) {
  final img = Salon.instance.tus;
  if (img == null) return false;
  final w = size.width, d = basili ? w * .03 : 0.0;
  final r = Rect.fromLTWH(0, d, w, w), p = Paint()..filterQuality = FilterQuality.medium;
  if (!basili) c.drawCircle(r.center + Offset(0, w * .045), w * .47, Paint()..color = const Color(0x77000000));
  void kat(double x, Paint p) => c.drawImageRect(img, Rect.fromLTWH(x + .5, .5, 255, 255), r, p);
  kat(0, p);
  kat(256, Paint()..filterQuality = FilterQuality.medium..colorFilter = ColorFilter.mode(Color.lerp(ramp[2], ramp[3], basili ? 0 : .75)!, BlendMode.modulate));
  kat(512, Paint()..filterQuality = FilterQuality.medium..color = Color.fromRGBO(255, 255, 255, basili ? .45 : .85));
  if (dolum != null) {
    final yay = Rect.fromCircle(center: r.center, radius: w * .434);
    Paint kalem(Color col, double k) => Paint()
      ..color = col
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * k;
    c.drawCircle(r.center, w * .434, kalem(const Color(0xE6141015), .062));
    if (yesil) c.drawArc(yay, -pi / 2 + .65 * 2 * pi, .2 * 2 * pi, false, kalem(const Color(0xFF1F7A3E), .04));
    final v = dolum.clamp(0.0, 1.0);
    if (v > .01) c.drawArc(yay, -pi / 2, v * 2 * pi, false, kalem(yesil && (v - .75).abs() < .1 ? const Color(0xFF3CF07A) : dolu, .038));
  }
  return true;
}

/// Çuha yataklı pirinç joystick: [o] merkez, [r] yatağın yarıçapı, [k] topuzun yeri.
bool joystickCiz(Canvas c, Offset o, double r, Offset k) {
  final img = Salon.instance.tus;
  if (img == null) return false;
  c.drawImageRect(img, const Rect.fromLTWH(768.5, .5, 319, 319), Rect.fromCircle(center: o, radius: r * 1.06), Paint()..filterQuality = FilterQuality.medium..color = const Color(0xD0FFFFFF));
  final t = r * .46;
  c.drawCircle(k + Offset(0, t * .22), t * .98, Paint()..color = const Color(0x80000000));
  c.drawImageRect(img, const Rect.fromLTWH(1088.5, .5, 191, 191), Rect.fromCircle(center: k, radius: t * 1.06), Paint()..filterQuality = FilterQuality.medium);
  return true;
}
