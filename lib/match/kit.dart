import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/fonts.dart';
import '../core/wallet.dart';

/// Kişiye özel forma (Pro). Maçta senin takımın bu formayla çıkar.
enum KitPattern { plain, stripes, hoops, halves, sash, pinstripe, checker }

const kitPatternNames = {
  KitPattern.plain: 'Düz',
  KitPattern.stripes: 'Dikey çizgi',
  KitPattern.hoops: 'Yatay çizgi',
  KitPattern.halves: 'İki renk',
  KitPattern.sash: 'Çapraz bant',
  KitPattern.pinstripe: 'İnce çizgi',
  KitPattern.checker: 'Dama',
};

const kitColors = [
  Color(0xFFE6B53A),
  Color(0xFFFFE15A),
  Color(0xFFF08A24),
  Color(0xFFD7262E),
  Color(0xFF8E1B2B),
  Color(0xFFE85AA0),
  Color(0xFF7B3FD0),
  Color(0xFF1F4FD1),
  Color(0xFF3FA9F5),
  Color(0xFF13A86B),
  Color(0xFF0B5E36),
  Color(0xFFF4F4F6),
  Color(0xFF9EA3AD),
  Color(0xFF2A2C33),
  Color(0xFF0C0C0F),
];

/// İki renk sahada/formada birbirinden ayırt edilemeyecek kadar yakın mı.
bool kitColorsClash(Color a, Color b) {
  final dr = (a.r - b.r) * 255, dg = (a.g - b.g) * 255, db = (a.b - b.b) * 255;
  // İnsan gözü yeşile daha duyarlı: ağırlıklı uzaklık.
  return (dr * dr * 0.3 + dg * dg * 0.59 + db * db * 0.11) < 55 * 55;
}

/// [avoid] renklerinin hiçbirine benzemeyen, okunaklı bir renk seçer.
Color contrastingKitColor(List<Color> avoid) {
  const options = [
    Color(0xFFD7262E),
    Color(0xFF1F4FD1),
    Color(0xFFF4F4F6),
    Color(0xFF0C0C0F),
    Color(0xFF13A86B),
    Color(0xFFF08A24),
    Color(0xFF7B3FD0),
    Color(0xFFE6B53A),
  ];
  return options.firstWhere((o) => avoid.every((a) => !kitColorsClash(o, a)), orElse: () => options.first);
}

class Kit {
  const Kit({required this.primary, required this.secondary, required this.pattern, required this.number});
  final Color primary, secondary, number;
  final KitPattern pattern;

  Kit copyWith({Color? primary, Color? secondary, KitPattern? pattern, Color? number}) => Kit(
    primary: primary ?? this.primary,
    secondary: secondary ?? this.secondary,
    pattern: pattern ?? this.pattern,
    number: number ?? this.number,
  );

  /// Takım renginden düz forma (varsayılan, herkes).
  factory Kit.plain(Color c) => Kit(
    primary: c,
    secondary: Color.lerp(c, Colors.black, 0.35)!,
    pattern: KitPattern.plain,
    number: c.computeLuminance() > 0.45 ? const Color(0xFF15110A) : Colors.white,
  );

  String encode() => '${primary.toARGB32()},${secondary.toARGB32()},${pattern.index},${number.toARGB32()}';

  static Kit? decode(String? s) {
    if (s == null) return null;
    final p = s.split(',');
    if (p.length != 4) return null;
    final v = p.map(int.tryParse).toList();
    if (v.contains(null)) return null;
    return Kit(
      primary: Color(v[0]!),
      secondary: Color(v[1]!),
      pattern: KitPattern.values[v[2]!.clamp(0, KitPattern.values.length - 1)],
      number: Color(v[3]!),
    );
  }

  /// Formanın gövdesini [r] içine boyar (desen dahil).
  void paintTorso(Canvas canvas, RRect r) => paintClipped(canvas, Path()..addRRect(r), r.outerRect);

  /// Ön yüz forma silüeti (kollu tişört), vitrin önizlemesi için.
  void paintShirt(Canvas canvas, Rect b, {String? numberText}) {
    final w = b.width, h = b.height;
    Offset q(double x, double y) => Offset(b.left + w * x, b.top + h * y);
    final path = Path()..moveTo(q(.36, .02).dx, q(.36, .02).dy);
    for (final pt in [
      q(.5, .1),
      q(.64, .02),
      q(.86, .1),
      q(1, .34),
      q(.84, .44),
      q(.8, .36),
      q(.8, 1),
      q(.2, 1),
      q(.2, .36),
      q(.16, .44),
      q(0, .34),
      q(.14, .1),
    ]) {
      path.lineTo(pt.dx, pt.dy);
    }
    path.close();
    canvas.drawPath(path.shift(Offset(w * .02, h * .03)), Paint()..color = const Color(0x66000000));
    paintClipped(canvas, path, b);
    // Yaka ve kol uçları ikinci renkte
    final trim = Paint()
      ..color = secondary
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * .035;
    canvas.drawPath(
      Path()
        ..moveTo(q(.36, .02).dx, q(.36, .02).dy)
        ..lineTo(q(.5, .1).dx, q(.5, .1).dy)
        ..lineTo(q(.64, .02).dx, q(.64, .02).dy),
      trim,
    );
    canvas.drawLine(q(1, .34), q(.84, .44), trim);
    canvas.drawLine(q(0, .34), q(.16, .44), trim);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * .012
        ..color = const Color(0xFF0B0A0E),
    );
    if (numberText != null) {
      // Göğüste kalın numara: kontrast kenar çizgisi + ince gölge, her desende okunur.
      final light = number.computeLuminance() > 0.5;
      final edge = light ? const Color(0xFF15110A) : Colors.white;
      final fs = h * .27;
      TextPainter tp(Paint? stroke, Color? fill) => TextPainter(
        text: TextSpan(
          text: numberText,
          style: TextStyle(
            fontFamily: AppFonts.family,
            fontSize: fs,
            fontWeight: FontWeight.w900,
            letterSpacing: -fs * 0.04,
            height: 1,
            foreground: stroke,
            color: fill,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final outline = tp(
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = fs * 0.09
          ..strokeJoin = StrokeJoin.round
          ..color = edge.withValues(alpha: 0.85),
        null,
      );
      final shadow = tp(
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = fs * 0.14
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0x66000000),
        null,
      );
      final fill = tp(null, number);
      final at = q(.5, .44) - Offset(fill.width / 2, fill.height / 2);
      shadow.paint(canvas, at + Offset(fs * .04, fs * .05));
      outline.paint(canvas, at);
      fill.paint(canvas, at);
    }
  }

  void paintClipped(Canvas canvas, Path clip, Rect rect) {
    canvas.save();
    canvas.clipPath(clip);
    canvas.drawRect(rect, Paint()..color = primary);
    final p = Paint()..color = secondary;
    final w = rect.width, h = rect.height;
    switch (pattern) {
      case KitPattern.plain:
        break;
      case KitPattern.stripes:
        for (var i = 1; i < 6; i += 2) {
          canvas.drawRect(Rect.fromLTWH(rect.left + w * i / 6, rect.top, w / 6, h), p);
        }
      case KitPattern.hoops:
        for (var i = 1; i < 6; i += 2) {
          canvas.drawRect(Rect.fromLTWH(rect.left, rect.top + h * i / 6, w, h / 6), p);
        }
      case KitPattern.halves:
        canvas.drawRect(Rect.fromLTWH(rect.left + w / 2, rect.top, w / 2, h), p);
      case KitPattern.sash:
        final path = Path()
          ..moveTo(rect.left, rect.top + h * 0.15)
          ..lineTo(rect.left + w * 0.3, rect.top)
          ..lineTo(rect.right, rect.top + h * 0.85)
          ..lineTo(rect.right - w * 0.3, rect.bottom)
          ..close();
        canvas.drawPath(path, p);
      case KitPattern.pinstripe:
        for (var i = 1; i < 10; i++) {
          canvas.drawRect(Rect.fromLTWH(rect.left + w * i / 10 - w * 0.015, rect.top, w * 0.03, h), p);
        }
      case KitPattern.checker:
        for (var y = 0; y < 4; y++) {
          for (var x = 0; x < 4; x++) {
            if ((x + y).isOdd)
              canvas.drawRect(Rect.fromLTWH(rect.left + w * x / 4, rect.top + h * y / 4, w / 4, h / 4), p);
          }
        }
    }
    // Hafif hacim: soldan ışık, sağda gölge
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(colors: [Color(0x33FFFFFF), Color(0x00000000), Color(0x55000000)])
            .createShader(rect),
    );
    canvas.restore();
  }
}

/// Kayıtlı forma. Yalnızca Pro üyelerde maça yansır.
class KitStore extends ChangeNotifier {
  KitStore._();
  static final instance = KitStore._();
  static const _key = 'custom_kit_v1';

  Kit? _kit;
  bool _loaded = false;

  Kit? get saved {
    if (!_loaded) {
      _loaded = true;
      try {
        _kit = Kit.decode(AppSettings.instance.prefs.getString(_key));
      } catch (e) {
        debugPrint('kit: $e');
      }
    }
    return _kit;
  }

  set saved(Kit? k) {
    _kit = k;
    _loaded = true;
    try {
      if (k == null) {
        AppSettings.instance.prefs.remove(_key);
      } else {
        AppSettings.instance.prefs.setString(_key, k.encode());
      }
    } catch (e) {
      debugPrint('kit: $e');
    }
    notifyListeners();
  }

  void touch() => notifyListeners();

  /// Maçta kullanılacak forma: Pro ve kayıtlı tasarım varsa o; yoksa
  /// mağazadan alınıp seçilen forma seti; o da yoksa null.
  Kit? get active {
    try {
      if (Wallet.instance.pro && saved != null) return saved;
    } catch (e) {
      debugPrint('kit: $e');
    }
    return KitSetStore.selected?.kit;
  }
}

/// Mağazada elmasla satılan hazır forma seti.
class KitSet {
  const KitSet(this.id, this.name, this.price, this.kit);
  final String id, name;
  final int price;
  final Kit kit;
}

const kitSets = <KitSet>[
  KitSet('gece', 'Altın Gece', 60, Kit(primary: Color(0xFF0C0C0F), secondary: Color(0xFFE6B53A), pattern: KitPattern.pinstripe, number: Color(0xFFE6B53A))),
  KitSet('ates', 'Ateş', 60, Kit(primary: Color(0xFFD7262E), secondary: Color(0xFFFFE15A), pattern: KitPattern.halves, number: Colors.white)),
  KitSet('okyanus', 'Okyanus', 60, Kit(primary: Color(0xFF1F4FD1), secondary: Color(0xFFF4F4F6), pattern: KitPattern.stripes, number: Colors.white)),
  KitSet('orman', 'Orman', 80, Kit(primary: Color(0xFF0B5E36), secondary: Color(0xFFF4F4F6), pattern: KitPattern.hoops, number: Colors.white)),
  KitSet('simsek', 'Şimşek', 80, Kit(primary: Color(0xFFF4F4F6), secondary: Color(0xFF7B3FD0), pattern: KitPattern.sash, number: Color(0xFF7B3FD0))),
  KitSet('gunbatimi', 'Gün Batımı', 80, Kit(primary: Color(0xFFF08A24), secondary: Color(0xFF8E1B2B), pattern: KitPattern.checker, number: Colors.white)),
  KitSet('buz', 'Buz', 100, Kit(primary: Color(0xFF3FA9F5), secondary: Color(0xFFF4F4F6), pattern: KitPattern.sash, number: Colors.white)),
  KitSet('efsane', 'Efsane', 150, Kit(primary: Color(0xFF7B3FD0), secondary: Color(0xFFE6B53A), pattern: KitPattern.stripes, number: Color(0xFFE6B53A))),
  KitSet('kiraz', 'Kiraz Çiçeği', 60, Kit(primary: Color(0xFFF7A8C8), secondary: Color(0xFFF4F4F6), pattern: KitPattern.checker, number: Color(0xFF8E1B4B))),
  KitSet('nane', 'Nane', 60, Kit(primary: Color(0xFF8FE8C8), secondary: Color(0xFF0F5E4C), pattern: KitPattern.halves, number: Color(0xFFFFFFFF))),
  KitSet('karbon', 'Karbon', 80, Kit(primary: Color(0xFF23262E), secondary: Color(0xFF35E0D0), pattern: KitPattern.pinstripe, number: Color(0xFF35E0D0))),
  KitSet('kuzey', 'Kuzey Işığı', 100, Kit(primary: Color(0xFF2E1B66), secondary: Color(0xFF38EDB0), pattern: KitPattern.sash, number: Color(0xFFFFFFFF))),
  KitSet('karpuz', 'Karpuz', 80, Kit(primary: Color(0xFF1F8A45), secondary: Color(0xFFFF6F86), pattern: KitPattern.hoops, number: Color(0xFFFFFFFF))),
];

class KitSetStore {
  static const _owned = 'kitset_owned_v1', _sel = 'kitset_sel_v1';

  static Set<String> get owned {
    try {
      return (AppSettings.instance.prefs.getStringList(_owned) ?? const []).toSet();
    } catch (_) {
      return {};
    }
  }

  static KitSet? get selected {
    try {
      final id = AppSettings.instance.prefs.getString(_sel);
      if (id == null || !owned.contains(id)) return null;
      return kitSets.where((k) => k.id == id).firstOrNull;
    } catch (_) {
      return null;
    }
  }

  static void select(String? id) {
    final p = AppSettings.instance.prefs;
    id == null ? p.remove(_sel) : p.setString(_sel, id);
    KitStore.instance.touch();
  }

  static bool buy(KitSet k) {
    if (owned.contains(k.id)) return true;
    final w = Wallet.instance;
    if (w.gems < k.price) return false;
    w.addGems(-k.price);
    AppSettings.instance.prefs.setStringList(_owned, [...owned, k.id]);
    select(k.id);
    return true;
  }
}
