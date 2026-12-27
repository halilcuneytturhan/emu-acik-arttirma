import 'dart:math';

import 'wallet.dart';

/// Sevinç hareketleri: karakterin gövdesini oynatır.
enum EmuMove { hop, wave, spin, flip, slide, floss, stomp, rocket, headspin, float, shake, bow }

/// Sevincin etrafa saçtığı parçacık.
enum EmuSpark { confetti, leaf, drop, star, bolt, candy, heart, bubble, wave, flame, snow, petal, coin, gem, moon }

/// Bir karakterin yalnız ona ait sevinci: maçta gol olunca ve kazanınca oynar.
class EmuCheer {
  const EmuCheer(this.name, this.move, this.spark);

  /// Türkçe ad; ekranda L() ile gösterilir.
  final String name;
  final EmuMove move;
  final EmuSpark spark;

  static const _all = <String, EmuCheer>{
    'pamuk': EmuCheer('Pofuduk Zıplayış', EmuMove.hop, EmuSpark.confetti),
    'tarcin': EmuCheer('Ayı Selamı', EmuMove.wave, EmuSpark.confetti),
    'mirnav': EmuCheer('Pati Salla', EmuMove.shake, EmuSpark.confetti),
    'vak': EmuCheer('Vak Vak Dansı', EmuMove.floss, EmuSpark.leaf),
    'vrak': EmuCheer('Dev Sıçrayış', EmuMove.hop, EmuSpark.drop),
    'kizil': EmuCheer('Tilki Kayışı', EmuMove.slide, EmuSpark.leaf),
    'zibo': EmuCheer('Yerçekimsiz', EmuMove.float, EmuSpark.star),
    'bip': EmuCheer('Kısa Devre', EmuMove.shake, EmuSpark.bolt),
    'roket': EmuCheer('Kalkışa Üç İki Bir', EmuMove.rocket, EmuSpark.flame),
    'kral': EmuCheer('Kraliyet Selamı', EmuMove.bow, EmuSpark.coin),
    'gece': EmuCheer('Gece Dönüşü', EmuMove.spin, EmuSpark.moon),
    'lokum': EmuCheer('Şeker Yağmuru', EmuMove.floss, EmuSpark.candy),
    'fistik': EmuCheer('Tombul Tepiniş', EmuMove.stomp, EmuSpark.candy),
    'duman': EmuCheer('Ters Kayış', EmuMove.slide, EmuSpark.star),
    'kiraz': EmuCheer('Kalp Atışı', EmuMove.hop, EmuSpark.heart),
    'bulut': EmuCheer('Bulut Uçuşu', EmuMove.float, EmuSpark.drop),
    'piril': EmuCheer('Işıltı Turu', EmuMove.spin, EmuSpark.gem),
    'mercan': EmuCheer('Baloncuk Taklası', EmuMove.flip, EmuSpark.bubble),
    'dalga': EmuCheer('Dalga Sörfü', EmuMove.slide, EmuSpark.wave),
    'inci': EmuCheer('İnci Dönüşü', EmuMove.spin, EmuSpark.bubble),
    'yosun': EmuCheer('Dip Sarsıntısı', EmuMove.stomp, EmuSpark.wave),
    'lacivert': EmuCheer('Derin Dalış', EmuMove.headspin, EmuSpark.bubble),
    'kopuk': EmuCheer('Köpük Partisi', EmuMove.floss, EmuSpark.bubble),
    'kor': EmuCheer('Alev Taklası', EmuMove.flip, EmuSpark.flame),
    'buzul': EmuCheer('Buz Kıran', EmuMove.stomp, EmuSpark.snow),
    'sakura': EmuCheer('Çiçek Fırtınası', EmuMove.spin, EmuSpark.petal),
    'neon': EmuCheer('Neon Baş Dönüşü', EmuMove.headspin, EmuSpark.bolt),
    'altin_bip': EmuCheer('Altın Yağmuru', EmuMove.rocket, EmuSpark.coin),
    'zumrut': EmuCheer('Zümrüt Takla', EmuMove.flip, EmuSpark.gem),
    'simsek': EmuCheer('Yıldırım Kalkışı', EmuMove.rocket, EmuSpark.bolt),
  };

  /// Kendi yapılan karakter ve bilinmeyenler sade zıplar.
  static EmuCheer of(EmuCharacter c) => _all[c.id] ?? const EmuCheer('Neşeli Zıplayış', EmuMove.hop, EmuSpark.confetti);

  /// Hareketin [t] (0..1, döngü) anındaki duruşu. Uzunluklar karakter boyuna oranlıdır.
  EmuPoseT pose(double t) {
    final a = t * 2 * pi, s = sin(a), hop = sin(a * 2).abs();
    double ease(double x) => x * x * (3 - 2 * x);
    return switch (move) {
      EmuMove.hop => EmuPoseT(y: -hop * .3, sx: 1 - hop * .06 + (1 - hop) * .08, sy: 1 + hop * .08 - (1 - hop) * .1),
      EmuMove.wave => EmuPoseT(x: s * .05, rot: s * .22, y: -hop * .05),
      EmuMove.spin => EmuPoseT(y: -.1 - sin(a).abs() * .08, turn: a * 2),
      EmuMove.flip => t < .55
          ? EmuPoseT(y: -sin(t / .55 * pi) * .55, rot: -ease(t / .55) * 2 * pi)
          : EmuPoseT(sy: 1 - sin((t - .55) / .45 * pi) * .12, sx: 1 + sin((t - .55) / .45 * pi) * .1),
      EmuMove.slide => EmuPoseT(x: s * .32, rot: -.14 * cos(a), turn: cos(a) >= 0 ? 0 : pi),
      EmuMove.floss => EmuPoseT(x: sin(a * 2) * .09, rot: -sin(a * 2) * .2, y: -sin(a * 4).abs() * .06),
      EmuMove.stomp => EmuPoseT(rot: s * .16, y: -max(0, sin(a * 2)) * .2, sy: 1 - max(0, -sin(a * 2)) * .2, sx: 1 + max(0, -sin(a * 2)) * .16),
      EmuMove.rocket => t < .25
          ? EmuPoseT(x: sin(t * 160) * .015, sy: 1 - t * .7, sx: 1 + t * .5)
          : EmuPoseT(y: -sin((t - .25) / .75 * pi) * .75, turn: ease((t - .25) / .75) * 2 * pi, sy: 1.06),
      EmuMove.headspin => EmuPoseT(rot: t < .12 ? ease(t / .12) * pi : (t > .88 ? pi + ease((t - .88) / .12) * pi : pi), turn: t < .12 || t > .88 ? 0 : (t - .12) / .76 * 6 * pi),
      EmuMove.float => EmuPoseT(y: -.22 + s * .1, x: cos(a) * .12, rot: s * .3),
      EmuMove.shake => EmuPoseT(x: sin(a * 9) * .03, rot: sin(a * 7) * .1, sy: 1 + sin(a * 4) * .06),
      EmuMove.bow => t < .5 ? EmuPoseT(sy: 1 - sin(t * 2 * pi) * .24, rot: sin(t * 2 * pi) * .12) : EmuPoseT(y: -sin((t - .5) * 2 * pi) * .28, turn: ease((t - .5) * 2) * 2 * pi),
    };
  }
}

/// Karakterin bir andaki duruşu: kayma, eğim, kendi etrafında dönüş, esneme.
class EmuPoseT {
  const EmuPoseT({this.x = 0, this.y = 0, this.rot = 0, this.turn = 0, this.sx = 1, this.sy = 1});
  final double x, y, rot, turn, sx, sy;
}
