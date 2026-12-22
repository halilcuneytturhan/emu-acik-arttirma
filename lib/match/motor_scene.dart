part of 'motor_match.dart';

/// Yarışın görüntü katmanı: ideal çizgideki lastik karası, fren izleri, toz,
/// duman, kıvılcım, çakıl havuzu, lastik bariyer, hız hissi. Yarışın kurallarını
/// etkilemez; her telefon kendi gördüğünden üretir.
class _Puff {
  _Puff(this.p, this.v, this.z, this.vz, this.size, this.life, this.color, {this.spark = false});
  Offset p;
  final Offset v;
  double z, vz, age = 0;
  final double size, life;
  final Color color;
  final bool spark;
}

class _RaceFx {
  static const maxMarks = 320, maxPuffs = 70;
  final marks = <(Offset, Offset, double)>[]; // iki uç ve koyuluk
  final puffs = <_Puff>[];
  final _wheel = <_Car, (Offset, Offset)>{};
  final _rnd = Random(5);
  double _spawn = 0;

  /// Kameranın yumuşak hız payı ve pist dışı sarsıntısı.
  double rush = 0, shake = 0;

  void tick(_MSim sim, double dt) {
    final me = sim.me;
    rush += ((me.v / me.vmax).clamp(0.0, 1.3) - rush) * min(1.0, dt * 3);
    shake += ((me.off && me.v > 6 ? 1.0 : 0.0) - shake) * min(1.0, dt * 8);
    for (final p in puffs) {
      p.age += dt;
      p.p += p.v * dt;
      p.z = max(0.05, p.z + p.vz * dt);
      if (p.spark) p.vz -= 9 * dt;
    }
    puffs.removeWhere((p) => p.age >= p.life);
    if (!JoySettings.effects) return;
    _spawn += dt;
    final emit = _spawn > 0.045;
    if (emit) _spawn = 0;
    for (final c in sim.cars) {
      if (c.look.type == VehicleKind.craft) continue;
      final f = c.fwd, n = Offset(-f.dy, f.dx), back = c.center - f * c.hl * 0.65;
      final w = c.bike ? 0.0 : c.hw * 0.8;
      final a = back + n * w, b = back - n * w;
      final slide = c.v > 12 && (c.yawRate.abs() * c.v > 48 || c.slow > 20);
      final was = _wheel[c];
      // Kısa parçalar hâlinde iz: 0,8 birimde bir
      if (was != null && (a - was.$1).distance < 0.8) continue;
      _wheel[c] = (a, b);
      if (was != null && (a - was.$1).distance < 4 && (slide || c.off) && c.v > 4) {
        marks.add((was.$1, a, c.off ? 0.22 : 0.42));
        if (w > 0) marks.add((was.$2, b, c.off ? 0.22 : 0.42));
        while (marks.length > maxMarks) {
          marks.removeAt(0);
        }
      }
      if (!emit || puffs.length > maxPuffs) continue;
      final side = _rnd.nextBool() ? a : b;
      final drift = Offset(_rnd.nextDouble() - 0.5, _rnd.nextDouble() - 0.5) * 3 + f * c.v * 0.25;
      if ((c.off || _dirt) && c.v > 7) {
        puffs.add(_Puff(side, drift, 0.15, 0.7, 0.34, 0.9, _dirt ? const Color(0xFFB98A58) : const Color(0xFFA58F62)));
      } else if (slide) {
        puffs.add(_Puff(side, drift, 0.12, 0.5, 0.3, 0.7, const Color(0xFFE6E8EC)));
      }
    }
  }

  /// Çarpışmada saçılan kıvılcımlar.
  void sparks(_Car c) {
    if (!JoySettings.effects) return;
    for (var i = 0; i < 12; i++) {
      final a = _rnd.nextDouble() * 2 * pi;
      puffs.add(_Puff(c.center, Offset(cos(a), sin(a)) * (4 + _rnd.nextDouble() * 6) + c.fwd * c.v * 0.6, 0.4, 1.5 + _rnd.nextDouble() * 2, 0.05, 0.45, const Color(0xFFFFD27A), spark: true));
    }
  }
}

/// Parkura bir kez hesaplanan süsler.
class _Scenery {
  _Scenery(_Track t) {
    final n = t.n;
    // İdeal çizgi: virajın içine yanaşır, giriş ve çıkışta yumuşar.
    final raw = [for (var i = 0; i < n; i++) (t.bend[i] * 26).clamp(-2.6, 2.6)];
    for (var i = 0; i < n; i++) {
      var s = 0.0;
      for (var k = -20; k <= 20; k++) {
        s += raw[(i + k + n) % n];
      }
      line.add(s / 41);
    }
    final r = Random(11);
    for (var i = 0; i < 620; i++) {
      final at = r.nextInt(n);
      specks.add((t.pts[at] + t.normal(at) * ((r.nextDouble() * 2 - 1) * (_half - 0.5)), 0.1 + r.nextDouble() * 0.24, r.nextInt(3)));
    }
    bool clear(Offset p, double d) => t.pts.every((q) => (q - p).distance > d);
    for (var i = 0; i < 900; i++) {
      final p = Offset(r.nextDouble() * _fw, r.nextDouble() * _fh);
      if (clear(p, _half + 2)) tufts.add((p, 0.3 + r.nextDouble() * 0.7, r.nextBool()));
    }
    // Sert virajların dışına lastik bariyer; girişine 3-2-1 fren levhası
    var last = -99;
    for (var i = 0; i < n; i++) {
      final out = t.bend[i] > 0 ? -1.0 : 1.0;
      if (t.bend[i].abs() > 0.065 && i % 5 == 0) {
        final p = t.pts[i] + t.normal(i) * out * (_half + 4.0);
        if (clear(p, _half + 2.6) && p.dx > 2 && p.dx < _fw - 2 && p.dy > 2 && p.dy < _fh - 2) tyres.add((p, t.tan[i]));
      }
      if (t.bend[i].abs() > 0.065 && i - last > 45) {
        for (var k = 1; k <= 3; k++) {
          final j = t.ahead(i, -(k * 7.0) + t.length) % n, p = t.pts[j] + t.normal(j) * out * (_half + 2.6);
          if (clear(p, _half + 1.6)) boards.add((p, t.tan[j], k));
        }
      }
      if (t.bend[i].abs() > 0.065) last = i;
    }
  }
  final line = <double>[];
  final specks = <(Offset, double, int)>[];
  final tufts = <(Offset, double, bool)>[];
  final tyres = <(Offset, Offset)>[];
  final boards = <(Offset, Offset, int)>[];

  static final _cache = <String, _Scenery>{};
  static _Scenery get now => _cache[_track.name] ??= _Scenery(_track);
}

/// Uzaktaki renk akşam havasına karışır.
Color _hazed(Color c, double depth) {
  final k = ((depth - 14) / 6).ceil().clamp(0, 4);
  return k <= 0 ? c : _haze[(c, k)] ??= Color.lerp(c, const Color(0xFF6F8593), k * 0.085)!;
}

final _haze = <(Color, int), Color>{};

/// [p] çevresindeki [r] birimlik yer ekranda görünür mü (kabaca)?
bool onView(Cam3D cam, Size size, Offset p, double r) {
  final d = cam.depth(p);
  if (d < -4) return false;
  if (d < 4) return true;
  final x = cam.at(p).dx, m = cam.scaleAt(p) * r;
  return x > -m && x < size.width + m;
}

extension _RaceScene on _CircuitPainter {
  static const _k = _CircuitPainter._k;

  /// Çimdeki öbekler (yalnız yakındakiler).
  void grass(Mesh3D m, Cam3D cam, Size size) {
    if (!JoySettings.effects) return;
    for (final (p, s, light) in _Scenery.now.tufts) {
      final d = cam.depth(p * _k);
      if (d < 2 || d > 20 || !onView(cam, size, p * _k, 0.5)) continue;
      m.ground(Rect.fromCenter(center: p * _k, width: s * _k * 0.9, height: s * _k * 0.5), light ? const Color(0x24B9E07A) : const Color(0x24001A08), 0.005);
    }
  }

  /// Asfaltın üstü: yama ve taneler, ideal çizgide lastik karası, fren izleri.
  void roadWear(Mesh3D m, Cam3D cam, Size size, List<bool> seen) {
    final t = _track, sc = _Scenery.now, n = t.n;
    (double, double, double) g(Offset p) => (p.dx * _k, p.dy * _k, 0.01);
    void strip(int i, int j, double a, double b, Color c) {
      final p = t.pts[i], q = t.pts[j], np = t.normal(i), nq = t.normal(j), li = sc.line[i], lj = sc.line[j];
      m.poly([g(p + np * (li + a)), g(p + np * (li + b)), g(q + nq * (lj + b)), g(q + nq * (lj + a))], c);
    }

    if (!_dirt) {
      for (var i = 0; i < n; i += 2) {
        final j = (i + 2) % n;
        if (!seen[i] && !seen[j]) continue;
        final k = 0.5 + min(0.5, t.curve[i] * 2);
        strip(i, j, -1.7, 1.7, Color.fromRGBO(16, 17, 20, 0.14 * k));
        strip(i, j, -1.15, -0.5, Color.fromRGBO(12, 12, 15, 0.26 * k));
        strip(i, j, 0.5, 1.15, Color.fromRGBO(12, 12, 15, 0.26 * k));
      }
    }
    if (!JoySettings.effects) return;
    for (final (p, s, kind) in sc.specks) {
      final d = cam.depth(p * _k);
      if (d < 2 || d > 16 || !onView(cam, size, p * _k, 0.5)) continue;
      m.ground(Rect.fromCenter(center: p * _k, width: s * _k, height: s * _k * 0.7), kind == 0 ? const Color(0x18FFFFFF) : const Color(0x20000000), 0.012);
    }
    for (final (a, b, al) in sim.fx.marks) {
      final d = cam.depth(a * _k);
      if (d < 1 || d > 34) continue;
      final u = b - a, l = u.distance;
      if (l < 0.01) continue;
      final w = Offset(-u.dy, u.dx) / l * 0.24;
      m.poly([g(a + w), g(b + w), g(b - w), g(a - w)], Color.fromRGBO(10, 10, 12, al));
    }
  }

  void barriers(Mesh3D m, Cam3D cam, Size size, DepthList list) {
    for (final (p, t) in _Scenery.now.tyres) {
      final at = p * _k, d = cam.depth(at);
      if (d < 4 || d > 46 || !onView(cam, size, at, 1)) continue;
      list.add(at, () {
        final n = Offset(-t.dy, t.dx);
        for (var i = -1; i <= 1; i++) {
          final c = at + t * (i * 0.52);
          for (var h = 0; h < 2; h++) {
            final a = c + t * 0.24 + n * 0.22, b = c - t * 0.24 + n * 0.22, e = c - t * 0.24 - n * 0.22, f = c + t * 0.24 - n * 0.22;
            final z0 = h * 0.32, z1 = z0 + 0.3;
            m.hexa([for (final q in [f, a, b, e]) (q.dx, q.dy, z0)], [for (final q in [f, a, b, e]) (q.dx, q.dy, z1)], h == 0 ? const Color(0xFF24262B) : ((i + 1).isEven ? const Color(0xFFD7262E) : const Color(0xFFE9EAEC)));
          }
        }
      });
    }
    for (final (p, t, k) in _Scenery.now.boards) {
      final at = p * _k, d = cam.depth(at);
      if (d < 4 || d > 40 || !onView(cam, size, at, 1)) continue;
      list.add(at, () {
        final n = Offset(-t.dy, t.dx) * 0.27;
        (double, double, double) q(double x, double z) => (at.dx + n.dx * x, at.dy + n.dy * x, z);
        m.poly([q(-0.1, 0), q(0.1, 0), q(0.1, 0.4), q(-0.1, 0.4)], const Color(0xFF8E949C));
        m.poly([q(-1, 0.36), q(1, 0.36), q(1, 1.12), q(-1, 1.12)], const Color(0xFFF4F4F2));
        for (var i = 0; i < k; i++) {
          final z = 0.43 + i * 0.23;
          m.poly([q(-0.8, z), q(0.8, z + 0.07), q(0.8, z + 0.2), q(-0.8, z + 0.13)], const Color(0xFFD7262E));
        }
      });
    }
  }

  /// Toz, duman ve kıvılcım.
  void puffs(Canvas canvas, Cam3D cam) {
    final paint = Paint();
    for (final p in sim.fx.puffs) {
      final at = p.p * _k;
      if (!cam.inFront(at, p.z)) continue;
      final k = p.age / p.life, c = cam.at(at, p.z), u = cam.scaleAt(at, p.z);
      if (u > 200) continue;
      if (p.spark) {
        canvas.drawRect(Rect.fromCenter(center: c, width: u * 0.09, height: u * 0.09), paint..color = p.color.withValues(alpha: 1 - k));
      } else {
        final r = u * p.size * (0.7 + k * 2.2);
        canvas.drawCircle(c, r, paint..color = p.color.withValues(alpha: 0.2 * (1 - k)));
        canvas.drawCircle(c + Offset(r * 0.3, -r * 0.3), r * 0.62, paint..color = p.color.withValues(alpha: 0.16 * (1 - k)));
      }
    }
  }

  /// Nitroda kenarlardan akan ince hız çizgileri.
  void rushLines(Canvas canvas, Size size) {
    if (sim.boost <= 0 || !JoySettings.effects) return;
    final c = Offset(size.width / 2, size.height * 0.4), r = size.longestSide * 0.62;
    final pts = <Offset>[];
    for (var i = 0; i < 26; i++) {
      final a = i * 2.399, t = (sim.time * 2.6 + i * 0.37) % 1;
      final d = Offset(cos(a), sin(a));
      pts.addAll([c + d * r * (0.62 + t * 0.4), c + d * r * (0.7 + t * 0.52)]);
    }
    canvas.drawPoints(ui.PointMode.lines, pts, Paint()..color = Color.fromRGBO(255, 255, 255, 0.2 * min(1.0, sim.boost * 2))..strokeWidth = 1.6);
  }

  /// Haritanın altında hız göstergesi.
  void speedo(Canvas canvas, Rect map) {
    final r = Rect.fromLTWH(map.left - 5, map.bottom + 8, map.width + 10, 38);
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(8)), Paint()..color = const Color(0x99101216));
    final me = sim.me, k = (me.v / me.vmax).clamp(0.0, 1.3);
    void text(String s, double size, Offset at, Color c) {
      final t = TextPainter(text: TextSpan(text: s, style: TextStyle(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, fontSize: size, height: 1, fontWeight: FontWeight.w900, color: c)), textDirection: TextDirection.ltr)..layout();
      t.paint(canvas, at - Offset(t.width / 2, t.height / 2));
      t.dispose();
    }

    text('${me.kmh}', 18, Offset(r.center.dx, r.top + 12), Colors.white);
    text(L('km/sa'), 9, Offset(r.center.dx, r.top + 25), const Color(0xAAFFFFFF));
    final bar = Rect.fromLTWH(r.left + 7, r.bottom - 6, r.width - 14, 3);
    canvas.drawRect(bar, Paint()..color = const Color(0x33FFFFFF));
    canvas.drawRect(Rect.fromLTWH(bar.left, bar.top, bar.width * min(1.0, k), 3), Paint()..color = k > 0.92 ? const Color(0xFFE5484D) : const Color(0xFFFFB13A));
  }
}
