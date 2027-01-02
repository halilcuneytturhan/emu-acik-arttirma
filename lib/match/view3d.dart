import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../widgets/joy_settings.dart';

/// Maçların 3 boyutlu görünümü için ortak kamera ve çizim araçları.
///
/// Dünya birimi futbol sahasıdır: x 0..40, y 0..60 (y=0 rakip kale), z yukarı.
/// Oyun mantığı düz (2B) kalır; yalnız çizim perspektife geçer. Zemin mevcut
/// 2B çizimle, [Cam3D.onGround] içinde aynı komutlarla boyanır; ayakta duran
/// her şey [Cam3D.at] ile yerleştirilip [Cam3D.scaleAt] kadar ölçeklenir.
bool get view3dOn => JoySettings.view3d;

const field3dWidth = 40.0;

/// Saha: ortak ölçü (futbol kendi büyük sahasını kullanır, bkz. `kW`).
const field3d = Rect.fromLTWH(0, 0, 40, 60);

/// Zemin çizimlerinin iç çözünürlüğü (birim başına piksel).
const groundRes = 16.0;

class Cam3D {
  Cam3D({
    required this.focus,
    required Offset forward,
    required double pitch,
    required this.dist,
    required this.focal,
    required this.center,
  }) : fx = forward.dx,
       fy = forward.dy,
       sinP = sin(pitch),
       cosP = cos(pitch);

  /// Bakılan yer noktası ve onun ekrandaki yeri.
  final Offset focus, center;

  /// Kameranın yatay bakış yönü (birim vektör).
  final double fx, fy;
  final double sinP, cosP;

  /// Kameranın bakılan noktaya uzaklığı ve odak uzaklığı (piksel).
  final double dist, focal;

  Cam3D._(this.focus, this.fx, this.fy, this.sinP, this.cosP, this.dist, this.focal, this.center);

  /// Dünyanın [k] kat küçültülmüş hâline aynı görüntüyü veren kamera.
  Cam3D scaled(double k) => Cam3D._(focus * k, fx, fy, sinP, cosP, dist * k, focal, center);

  /// Bundan yakın noktalar çizilmez (kameranın arkası).
  static const near = 1.5;

  double _f(double x, double y) => (x - focus.dx) * fx + (y - focus.dy) * fy;
  double _r(double x, double y) => -(x - focus.dx) * fy + (y - focus.dy) * fx;

  /// Kameradan uzaklık: büyük olan arkadadır (önce çizilir).
  double depthXY(double x, double y, [double z = 0]) => dist + _f(x, y) * cosP - z * sinP;
  double depth(Offset p, [double z = 0]) => depthXY(p.dx, p.dy, z);

  Offset at(Offset p, [double z = 0]) {
    final f = _f(p.dx, p.dy);
    final k = focal / max(near, dist + f * cosP - z * sinP);
    return Offset(center.dx + _r(p.dx, p.dy) * k, center.dy - (f * sinP + z * cosP) * k);
  }

  /// O noktada bir birimin piksel karşılığı.
  double scaleAt(Offset p, [double z = 0]) => focal / max(near, depth(p, z));
  bool inFront(Offset p, [double z = 0]) => depth(p, z) > near;

  /// Kameranın yerdeki izdüşümü ve yüksekliği.
  Offset get ground => focus - Offset(fx, fy) * (dist * cosP);
  double get height => dist * sinP;

  /// Sahadaki yön → ekrandaki yön (yerdeki [p] noktasında).
  Offset dirAt(Offset p, Offset d) {
    final v = at(p + d * 0.5) - at(p);
    return v.distance > 0.001 ? v / v.distance : const Offset(0, -1);
  }

  /// Ekran noktası → yer noktası (dokunarak oyuncu seçme).
  Offset toGround(Offset s) {
    final a = (s.dx - center.dx) / focal, b = (center.dy - s.dy) / focal;
    final den = sinP - b * cosP;
    final f = b * dist / (den.abs() < 1e-3 ? 1e-3 : den);
    final r = a * (dist + f * cosP);
    return focus + Offset(fx, fy) * f + Offset(-fy, fx) * r;
  }

  /// Uzaydaki bir düzlemi ekrana taşıyan perspektif matrisi: yerel (x, y)
  /// → [o] + x·[u] + y·[v] (dünya birimi).
  Float64List plane((double, double, double) o, (double, double, double) u, (double, double, double) v) {
    List<double> row((double, double, double) q, double one) {
      // one=1 nokta, 0 yön
      final f = q.$1 * fx + q.$2 * fy - one * (focus.dx * fx + focus.dy * fy);
      final r = -q.$1 * fy + q.$2 * fx - one * (-focus.dx * fy + focus.dy * fx);
      final w = one * dist + f * cosP - q.$3 * sinP;
      return [
        (center.dx * w + r * focal) / dist,
        (center.dy * w - (f * sinP + q.$3 * cosP) * focal) / dist,
        w / dist,
      ];
    }

    final a = row(u, 0), b = row(v, 0), c = row(o, 1);
    return Float64List.fromList([a[0], a[1], 0, a[2], b[0], b[1], 0, b[2], 0, 0, 1, 0, c[0], c[1], 0, c[2]]);
  }

  /// [draw] içindeki 2B çizimi [z] yüksekliğindeki yere serer. Yerel birim:
  /// 1/[res] saha birimi. Bütün noktalar kameranın önünde olmalı.
  void onGround(Canvas c, void Function() draw, {double z = 0, double res = groundRes}) {
    c.save();
    c.transform(plane((0, 0, z), (1 / res, 0, 0), (0, 1 / res, 0)));
    draw();
    c.restore();
  }

  /// Yerde [p] merkezli, saha eksenlerinde küçük bir çizim (merkez 0,0).
  void decal(Canvas c, Offset p, void Function() draw, {double z = 0, double res = groundRes}) {
    if (!inFront(p, z) || depth(p, z) < near * 2) return;
    c.save();
    c.transform(plane((p.dx, p.dy, z), (1 / res, 0, 0), (0, 1 / res, 0)));
    draw();
    c.restore();
  }
}

/// Kamerayı kareler arasında yumuşatan taşıyıcı; her maçın kendi rig'i vardır.
class CamRig {
  Offset? _focus;
  double? _zoom, _pitch;
  double? yaw;
  Cam3D? cam;

  /// Kareler arası yaklaşma oranı: 30 ve 60 FPS'te aynı hız.
  static double ease(double at60) => 1 - pow(1 - at60, 60 / JoySettings.fps).toDouble();

  /// Yayın kamerası: dikeyde kendi kalenin arkasından, yatayda kenardan bakar.
  /// Hedefi [follow] oranında izler. [span]: odakta ekrana sığan genişlik.
  Cam3D broadcast(
    Size size, {
    required Offset target,
    required double span,
    required double landSpan,
    Offset follow = const Offset(0.55, 0.6),
    double pitch = 0.7,
    double dist = 78,
    double zoom = 1,
    double lift = 0,
    bool? sideways,
    Offset middle = const Offset(20, 30),
    double speed = 0.07,
  }) {
    final land = size.width > size.height;
    final side = sideways ?? land;
    final want = middle + Offset((target.dx - middle.dx) * follow.dx, (target.dy - middle.dy) * follow.dy);
    final k = ease(speed);
    _focus = _focus == null ? want : Offset.lerp(_focus!, want, k);
    _zoom = _zoom == null ? zoom : _zoom! + (zoom - _zoom!) * k;
    _pitch = _pitch == null ? pitch : _pitch! + (pitch - _pitch!) * k;
    final top = land ? 58.0 : 165.0, bottom = land ? 8.0 : 185.0;
    final px = size.width / (land ? landSpan : span) * _zoom!;
    return cam = Cam3D(
      focus: _focus!,
      forward: side ? const Offset(-1, 0) : const Offset(0, -1),
      pitch: _pitch!,
      dist: dist,
      focal: px * dist,
      center: Offset(size.width / 2, top + (size.height - top - bottom) * 0.54 + lift),
    );
  }

  /// Takip kamerası: [target]'ın arkasından, gidiş yönüne ([heading]) bakar.
  /// Kamera [bounds] dışına çıkmaz (tribünün içine girmez).
  Cam3D chase(
    Size size, {
    required Offset target,
    required double heading,
    required double dist,
    required double focal,
    required Rect bounds,
    double pitch = 0.36,
    double ahead = 3,
  }) {
    var d = heading - (yaw ?? heading);
    d = atan2(sin(d), cos(d));
    yaw = (yaw ?? heading) + d * ease(0.07);
    final fwd = Offset(cos(yaw!), sin(yaw!));
    final focus = target + fwd * ahead;
    // Kameranın yerdeki izi saha içinde kalana kadar yaklaş.
    var t = 1.0;
    final back = fwd * (dist * cos(pitch));
    for (final (p, b, lo, hi) in [(focus.dx, back.dx, bounds.left, bounds.right), (focus.dy, back.dy, bounds.top, bounds.bottom)]) {
      if (b > 0.001) t = min(t, (p - lo) / b);
      if (b < -0.001) t = min(t, (p - hi) / b);
    }
    final want = t.clamp(0.55, 1.0);
    _zoom = _zoom == null ? want : _zoom! + (want - _zoom!) * ease(0.1);
    return cam = Cam3D(
      focus: focus,
      forward: fwd,
      pitch: pitch,
      dist: dist * _zoom!,
      focal: focal,
      center: Offset(size.width / 2, size.height * 0.5),
    );
  }
}

/// Düz renkli üçgenleri biriktirip tek seferde çizer (seyirci, tribün, araç).
class Mesh3D {
  Mesh3D(this.cam, {this.doku});
  final Cam3D cam;

  /// Dokulu örgü (seyirci atlası): [sprite] bu resimden basar, dokusuz
  /// üçgenler resmin en altındaki beyaz şeritten okur.
  final ui.Image? doku;
  static Float32List _tex = Float32List(24000);
  static Float32List _pos = Float32List(24000);
  static Int32List _col = Int32List(12000);
  int _n = 0; // köşe sayısı

  void _grow() {
    final p = Float32List(_pos.length * 2)..setAll(0, _pos);
    final c = Int32List(_col.length * 2)..setAll(0, _col);
    _pos = p;
    _tex = Float32List(p.length)..setAll(0, _tex);
    _col = c;
  }

  void _v(double x, double y, int c, [double tx = 400, double ty = 298]) {
    if (doku != null) {
      _tex[_n * 2] = tx;
      _tex[_n * 2 + 1] = ty;
    }
    _pos[_n * 2] = x;
    _pos[_n * 2 + 1] = y;
    _col[_n++] = c;
  }

  void tri(Offset a, Offset b, Offset c, int col) {
    if (_n + 3 > _col.length) _grow();
    _v(a.dx, a.dy, col);
    _v(b.dx, b.dy, col);
    _v(c.dx, c.dy, col);
  }

  /// Ekran koordinatında dikdörtgen.
  void rect(double l, double t, double r, double b, int col) {
    if (_n + 6 > _col.length) _grow();
    _v(l, t, col);
    _v(r, t, col);
    _v(l, b, col);
    _v(r, t, col);
    _v(r, b, col);
    _v(l, b, col);
  }

  /// Dokunun [s] bölgesini ekranda [d] içine basar, [col] ile boyar.
  void sprite(Rect d, Rect s, int col) {
    if (_n + 6 > _col.length) _grow();
    _v(d.left, d.top, col, s.left, s.top);
    _v(d.right, d.top, col, s.right, s.top);
    _v(d.left, d.bottom, col, s.left, s.bottom);
    _v(d.right, d.top, col, s.right, s.top);
    _v(d.right, d.bottom, col, s.right, s.bottom);
    _v(d.left, d.bottom, col, s.left, s.bottom);
  }

  /// Yerdeki [r] karesine dokunun tamamını serer (küçük karelerle döşenir);
  /// kameranın arkasına taşan kare çizilmez. Uzaklaştıkça solar.
  void karo(Rect r, double son) {
    final cs = [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft], img = doku!;
    final w = img.width.toDouble(), h = img.height.toDouble();
    final uv = [(0.0, 0.0), (w, 0.0), (w, h), (0.0, h)];
    if (cs.any((p) => cam.depth(p) < Cam3D.near * 1.4)) return;
    if (_n + 6 > _col.length) _grow();
    for (final i in const [0, 1, 2, 0, 2, 3]) {
      final a = ((1 - cam.depth(cs[i]) / son) * 255 * 1.6).round().clamp(0, 255), p = cam.at(cs[i]);
      _v(p.dx, p.dy, a << 24 | 0xFFFFFF, uv[i].$1, uv[i].$2);
    }
  }

  static final _birim = Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);

  static final _x = List.filled(16, 0.0), _y = List.filled(16, 0.0), _w = List.filled(16, 0.0);
  static final _x2 = List.filled(16, 0.0), _y2 = List.filled(16, 0.0), _w2 = List.filled(16, 0.0);

  /// Uzayda dışbükey çokgen; kameranın arkasında kalan kısmı kırpılır.
  void poly(List<(double, double, double)> pts, Color color, {bool cull = false}) {
    final cm = cam, col = color.toARGB32();
    var n = pts.length;
    for (var i = 0; i < n; i++) {
      final (x, y, z) = pts[i];
      final f = cm._f(x, y);
      _x[i] = cm._r(x, y);
      _y[i] = f * cm.sinP + z * cm.cosP;
      _w[i] = cm.dist + f * cm.cosP - z * cm.sinP;
    }
    var m = 0;
    for (var i = 0; i < n; i++) {
      final j = (i + 1) % n;
      final a = _w[i] - Cam3D.near, b = _w[j] - Cam3D.near;
      if (a >= 0) {
        _x2[m] = _x[i];
        _y2[m] = _y[i];
        _w2[m++] = _w[i];
      }
      if ((a >= 0) != (b >= 0)) {
        final t = a / (a - b);
        _x2[m] = _x[i] + (_x[j] - _x[i]) * t;
        _y2[m] = _y[i] + (_y[j] - _y[i]) * t;
        _w2[m++] = Cam3D.near;
      }
    }
    if (m < 3) return;
    n = m;
    for (var i = 0; i < n; i++) {
      final k = cm.focal / _w2[i];
      _x2[i] = cm.center.dx + _x2[i] * k;
      _y2[i] = cm.center.dy - _y2[i] * k;
    }
    if (cull) {
      var area = 0.0;
      for (var i = 0; i < n; i++) {
        final j = (i + 1) % n;
        area += _x2[i] * _y2[j] - _x2[j] * _y2[i];
      }
      if (area <= 0) return;
    }
    if (_n + (n - 2) * 3 > _col.length) _grow();
    for (var i = 1; i < n - 1; i++) {
      _v(_x2[0], _y2[0], col);
      _v(_x2[i], _y2[i], col);
      _v(_x2[i + 1], _y2[i + 1], col);
    }
  }

  /// Yerdeki dikdörtgen.
  void ground(Rect r, Color c, [double z = 0]) =>
      poly([(r.left, r.top, z), (r.right, r.top, z), (r.right, r.bottom, z), (r.left, r.bottom, z)], c);

  static Color shade(Color c, double k) {
    // Karede binlerce kez çağrılır: Color.lerp yerine düz tam sayı işlemi.
    final v = c.toARGB32();
    final t = k >= 1 ? min(1.0, k - 1) : min(1.0, 1 - k), to = k >= 1 ? 255 : 0;
    int ch(int sh) {
      final x = (v >> sh) & 255;
      return (x + (to - x) * t).round() << sh;
    }

    return Color((v & 0xFF000000) | ch(16) | ch(8) | ch(0));
  }

  /// Altı yüzlü: [b] alt dört köşe, [t] üst dört köşe (yukarıdan bakınca saat
  /// yönünde). Yalnız kameraya bakan yüzler çizilir, yanlar gölgelenir.
  void hexa(List<(double, double, double)> b, List<(double, double, double)> t, Color c, {Color? top}) {
    for (var i = 0; i < 4; i++) {
      final j = (i + 1) % 4;
      final dx = b[j].$1 - b[i].$1, dy = b[j].$2 - b[i].$2;
      final l = sqrt(dx * dx + dy * dy);
      // Yüzün dışa bakan yönü: ışık sol arkadan gelir.
      final lit = l < 1e-6 ? 0.8 : 0.72 + 0.16 * ((dy / l) * -0.6 + (-dx / l) * -0.8);
      poly([b[i], b[j], t[j], t[i]], shade(c, lit), cull: true);
    }
    poly(t, top ?? shade(c, 1.1), cull: true);
  }

  /// Eksenlere paralel kutu.
  void box(Rect r, double z0, double z1, Color c, {Color? top}) => hexa(
    [(r.left, r.top, z0), (r.right, r.top, z0), (r.right, r.bottom, z0), (r.left, r.bottom, z0)],
    [(r.left, r.top, z1), (r.right, r.top, z1), (r.right, r.bottom, z1), (r.left, r.bottom, z1)],
    c,
    top: top,
  );

  void flush(Canvas canvas) {
    if (_n == 0) return;
    final img = doku;
    final v = ui.Vertices.raw(
      ui.VertexMode.triangles,
      Float32List.sublistView(_pos, 0, _n * 2),
      textureCoordinates: img == null ? null : Float32List.sublistView(_tex, 0, _n * 2),
      colors: Int32List.sublistView(_col, 0, _n),
    );
    canvas.drawVertices(
      v,
      img == null ? BlendMode.dst : BlendMode.modulate,
      img == null ? Paint() : (Paint()..shader = ui.ImageShader(img, TileMode.clamp, TileMode.clamp, _birim, filterQuality: FilterQuality.medium)),
    );
    v.dispose();
    _n = 0;
  }
}

/// Uzayda kalın çizgi (direk, ip, çember parçası): kalınlık da perspektife uyar.
void line3d(Canvas c, Cam3D cam, Offset a, double za, Offset b, double zb, double width, Color col, {StrokeCap cap = StrokeCap.round}) {
  if (!cam.inFront(a, za) || !cam.inFront(b, zb)) return;
  final s = (cam.scaleAt(a, za) + cam.scaleAt(b, zb)) / 2;
  c.drawLine(
    cam.at(a, za),
    cam.at(b, zb),
    Paint()
      ..color = col
      ..strokeWidth = max(0.8, width * s)
      ..strokeCap = cap,
  );
}

/// Uzaktan yakına sıralı çizim listesi.
class DepthList {
  DepthList(this.cam);
  final Cam3D cam;
  final _items = <(double, void Function())>[];
  void add(Offset p, void Function() draw, {double bias = 0}) {
    if (cam.inFront(p)) _items.add((cam.depth(p) + bias, draw));
  }

  void paint() {
    _items.sort((a, b) => b.$1.compareTo(a.$1));
    for (final (_, d) in _items) {
      d();
    }
    _items.clear();
  }
}
