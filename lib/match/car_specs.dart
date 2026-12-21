import 'package:flutter/material.dart';

/// Bir otomobilin gerçek ölçüleri (metre) ve onu tanıtan ayrıntıları.
/// Marka adı ve amblem bilerek yok; tanınırlık gövdeden gelir.
class CarSpec {
  const CarSpec(
    this.l,
    this.w,
    this.wb,
    this.wd,
    this.color, {
    required this.body,
    required this.cab,
    this.win = const [],
    this.wn = 0.78,
    this.wt = 0.86,
    this.rw = 0.7,
    this.ch = 0.24,
    this.clear = 0.16,
    this.front = '',
    this.lamps = 'slit',
    this.tail = 'rect',
    this.wing = '',
    this.pipes = 2,
    this.color2,
    this.rim = const Color(0xFFC2C7CE),
    this.spokes = 5,
    this.rimSize = 0.68,
    this.stripe,
    this.f = const {},
  });

  /// Boy, en, dingil arası, tekerlek çapı.
  final double l, w, wb, wd;
  final Color color;

  /// Gövdenin ve kabinin yandan görünüşü: (burundan kuyruğa 0..1, yükseklik).
  /// Kabinin ilk parçası ön cam, son parçası arka camdır.
  final List<(double, double)> body, cab;

  /// Yan camları bölen direkler.
  final List<double> win;

  /// Burun, kuyruk ve tavan genişliği (enin oranı); omuz yuvarlaklığı; yerden yükseklik.
  final double wn, wt, rw, ch, clear;
  final String front, lamps, tail, wing;
  final int pipes, spokes;
  final Color? color2, stripe;
  final Color rim;
  final double rimSize;

  /// Ayrıntılar: whiteroof, blackroof, glassroof, open, two (iki renk alt),
  /// upper (iki renk üst), cline, strakes, intake, clad, fenders, runboard,
  /// spare, rack, snorkel, chrome, fins, scoop, bed, louver, sidepipe, buggy.
  final Set<String> f;
}

const _chrome = Color(0xFFDDE2E8), _black = Color(0xFF17171B), _white = Color(0xFFF2F1EC), _gold = Color(0xFFC9A04A), _steel = Color(0xFF8E949C);

/// Kartlardaki otomobiller. Anahtar: kart adının küçük harfi.
const carSpecs = <String, CarSpec>{
  // ---- Rüya garajı ----
  'bugatti chiron': CarSpec(4.54, 2.04, 2.71, 0.74, Color(0xFF2C5FC4), color2: Color(0xFF101E45), wn: 0.8, wt: 0.9, rw: 0.6, clear: 0.12, front: 'shoe', lamps: 'blocks', tail: 'bar', wing: 'lip', pipes: 1, f: {'cline', 'two', 'spine'},
      body: [(0, .62), (.08, .74), (.25, .88), (.5, .94), (.78, 1.0), (.95, .94), (1, .84)], cab: [(.24, .87), (.40, 1.16), (.50, 1.21), (.64, 1.15), (.88, .97)], win: [.60]),
  'ferrari sf90 stradale': CarSpec(4.71, 1.97, 2.65, 0.72, Color(0xFFD7141A), wn: 0.8, rw: 0.56, clear: 0.12, front: 'low', lamps: 'slit', tail: 'square', wing: 'lip', pipes: 2, f: {'intake', 'blackroof', 'louver'},
      body: [(0, .52), (.1, .68), (.24, .84), (.5, .88), (.76, .98), (.94, .96), (1, .88)], cab: [(.22, .80), (.38, 1.12), (.47, 1.186), (.60, 1.12), (.84, .95)], win: [.57]),
  'lamborghini revuelto': CarSpec(4.95, 2.03, 2.78, 0.74, Color(0xFF9BC41E), wn: 0.86, wt: 0.94, rw: 0.54, ch: 0.12, clear: 0.12, front: 'low', lamps: 'y', tail: 'y', wing: 'gt', pipes: 3, f: {'intake', 'louver', 'wedge'},
      body: [(0, .46), (.14, .64), (.3, .82), (.55, .90), (.78, 1.0), (.95, 1.0), (1, .92)], cab: [(.20, .74), (.42, 1.13), (.50, 1.16), (.60, 1.11), (.86, .97)], win: [.58]),
  'porsche 911 turbo s': CarSpec(4.54, 1.90, 2.45, 0.71, Color(0xFFB9BFC7), wn: 0.74, wt: 0.94, rw: 0.58, ch: 0.34, front: 'low', lamps: 'bug', tail: 'bar', wing: 'big', pipes: 4, f: {'hips', 'intake'},
      body: [(0, .56), (.1, .72), (.28, .84), (.5, .90), (.75, .98), (.93, .90), (1, .74)], cab: [(.29, .85), (.43, 1.24), (.52, 1.30), (.68, 1.19), (.93, .90)], win: [.61]),
  'mclaren 720s': CarSpec(4.54, 1.93, 2.67, 0.70, Color(0xFFFF7A00), wn: 0.76, rw: 0.54, ch: 0.34, clear: 0.12, front: 'low', lamps: 'socket', tail: 'thin', wing: 'lip', pipes: 2, f: {'blackroof', 'louver'},
      body: [(0, .50), (.1, .66), (.26, .84), (.5, .86), (.76, .97), (.94, .92), (1, .84)], cab: [(.22, .80), (.39, 1.14), (.48, 1.196), (.62, 1.12), (.86, .94)], win: [.58]),
  'rolls-royce phantom': CarSpec(5.76, 2.02, 3.55, 0.80, Color(0xFF17171F), color2: Color(0xFFB9BEC8), wn: 0.9, wt: 0.88, rw: 0.74, ch: 0.12, front: 'temple', lamps: 'block', tail: 'vert', rim: _chrome, spokes: 8, f: {'chrome', 'upper'},
      body: [(0, 1.02), (.04, 1.10), (.3, 1.14), (.6, 1.12), (.9, 1.02), (1, .86)], cab: [(.33, 1.13), (.44, 1.58), (.55, 1.645), (.72, 1.60), (.87, 1.05)], win: [.50, .70]),
  'mercedes-amg g 63': CarSpec(4.87, 1.98, 2.89, 0.84, Color(0xFF2B2D31), wn: 0.97, wt: 0.97, rw: 0.88, ch: 0.05, clear: 0.27, front: 'bars', lamps: 'round', tail: 'small', pipes: 0, rim: _black, f: {'clad', 'spare', 'flare', 'sidepipe', 'fender_lamps'},
      body: [(0, 1.16), (.03, 1.22), (.27, 1.26), (1, 1.26)], cab: [(.27, 1.26), (.33, 1.90), (.6, 1.96), (.985, 1.93), (.998, 1.26)], win: [.36, .56, .77]),
  'range rover': CarSpec(5.05, 2.05, 3.0, 0.83, Color(0xFF44584A), wn: 0.88, wt: 0.88, rw: 0.76, ch: 0.16, clear: 0.24, front: 'grid', lamps: 'thin', tail: 'vert', pipes: 0, f: {'blackroof', 'floating'},
      body: [(0, .98), (.05, 1.10), (.28, 1.18), (1, 1.14)], cab: [(.27, 1.18), (.38, 1.80), (.55, 1.87), (.90, 1.78), (.985, 1.16)], win: [.55, .78]),
  'tesla model s plaid': CarSpec(5.02, 1.99, 2.96, 0.71, Color(0xFFF0F0F2), wn: 0.76, wt: 0.84, rw: 0.64, ch: 0.3, front: 'none', lamps: 'slit', tail: 'cshape', wing: 'lip', pipes: 0, rim: Color(0xFF3A3D44), f: {'glassroof'},
      body: [(0, .60), (.08, .76), (.26, .93), (.6, 1.0), (.88, 1.06), (.97, 1.06), (1, .94)], cab: [(.25, .92), (.41, 1.38), (.51, 1.43), (.67, 1.37), (.91, 1.06)], win: [.52, .72]),
  'toyota land cruiser': CarSpec(4.92, 1.98, 2.85, 0.80, Color(0xFFD9CDB2), wn: 0.92, wt: 0.94, rw: 0.82, ch: 0.08, clear: 0.24, front: 'grid', lamps: 'round', tail: 'vert', pipes: 0, rim: _steel, f: {'clad', 'whiteroof', 'rack', 'flare'},
      body: [(0, 1.08), (.04, 1.16), (.28, 1.21), (1, 1.20)], cab: [(.27, 1.21), (.35, 1.86), (.55, 1.92), (.94, 1.88), (.99, 1.20)], win: [.52, .74]),
  'ford mustang gt': CarSpec(4.81, 1.92, 2.72, 0.70, Color(0xFF1E4FC8), wn: 0.88, wt: 0.88, rw: 0.62, ch: 0.16, front: 'wide', lamps: 'slit', tail: 'tri', wing: 'lip', pipes: 4, rim: _black, stripe: _white, f: {'scoop'},
      body: [(0, .84), (.06, .92), (.36, 1.0), (.7, 1.06), (.93, 1.10), (1, .98)], cab: [(.36, 1.0), (.49, 1.33), (.57, 1.38), (.70, 1.33), (.91, 1.09)], win: [.68]),
  'chevrolet corvette z06': CarSpec(4.69, 2.02, 2.72, 0.70, Color(0xFFE8C21C), wn: 0.82, wt: 0.94, rw: 0.56, ch: 0.14, clear: 0.12, front: 'low', lamps: 'slit', tail: 'square', wing: 'gt', pipes: 4, rim: _black, f: {'intake', 'blackroof', 'wedge', 'louver'},
      body: [(0, .56), (.1, .72), (.26, .86), (.5, .92), (.78, 1.03), (.96, 1.04), (1, .94)], cab: [(.24, .84), (.40, 1.18), (.48, 1.235), (.60, 1.16), (.88, 1.02)], win: [.58]),
  'audi r8': CarSpec(4.43, 1.94, 2.65, 0.71, Color(0xFF3A3D45), color2: Color(0xFFC2C7CE), wn: 0.84, rw: 0.56, ch: 0.2, front: 'hex', lamps: 'thin', tail: 'rect', wing: 'lip', pipes: 2, f: {'blade', 'louver'},
      body: [(0, .62), (.08, .76), (.26, .88), (.5, .92), (.78, 1.0), (.95, .98), (1, .86)], cab: [(.26, .87), (.41, 1.19), (.50, 1.24), (.62, 1.18), (.88, .98)], win: [.58]),
  'bmw m3': CarSpec(4.79, 1.90, 2.86, 0.69, Color(0xFF2E6FD8), wn: 0.88, wt: 0.88, rw: 0.68, ch: 0.16, front: 'kidney', lamps: 'thin', tail: 'lshape', wing: 'lip', pipes: 4, rim: _black, f: {'blackroof', 'scoop'},
      body: [(0, .84), (.05, .92), (.30, 1.0), (.7, 1.04), (.93, 1.10), (1, .96)], cab: [(.29, 1.0), (.42, 1.39), (.51, 1.43), (.67, 1.38), (.84, 1.08)], win: [.50, .69]),
  'toyota gr supra': CarSpec(4.38, 1.85, 2.47, 0.68, Color(0xFFD7262E), wn: 0.74, wt: 0.84, rw: 0.56, ch: 0.32, front: 'tri', lamps: 'thin', tail: 'thin', wing: 'duck', pipes: 2, rim: _black, f: {'hips', 'bubble'},
      body: [(0, .66), (.08, .80), (.36, .94), (.6, .96), (.78, 1.04), (.94, 1.06), (1, .92)], cab: [(.37, .94), (.50, 1.25), (.58, 1.29), (.70, 1.23), (.91, 1.05)], win: [.66]),
  'nissan gt-r': CarSpec(4.71, 1.90, 2.78, 0.71, Color(0xFFC9CED6), wn: 0.88, wt: 0.9, rw: 0.62, ch: 0.12, front: 'wide', lamps: 'boomerang', tail: 'quad', wing: 'gt', pipes: 4, f: {'scoop', 'blackpillar'},
      body: [(0, .78), (.06, .88), (.32, .98), (.7, 1.04), (.93, 1.08), (1, .96)], cab: [(.31, .97), (.45, 1.33), (.54, 1.37), (.68, 1.32), (.90, 1.07)], win: [.67]),
  'volkswagen golf gti': CarSpec(4.29, 1.79, 2.63, 0.65, Color(0xFFD7262E), wn: 0.84, wt: 0.88, rw: 0.72, ch: 0.18, front: 'redline', lamps: 'thin', tail: 'rect', wing: 'roof', pipes: 2, f: {},
      body: [(0, .72), (.06, .86), (.27, .97), (.7, 1.02), (.97, 1.02), (1, .90)], cab: [(.26, .97), (.41, 1.42), (.53, 1.46), (.86, 1.40), (.97, 1.02)], win: [.52, .76]),
  'mazda mx-5': CarSpec(3.92, 1.73, 2.31, 0.62, Color(0xFFB0122A), wn: 0.74, wt: 0.8, rw: 0.7, ch: 0.34, front: 'mouth', lamps: 'thin', tail: 'roundthin', pipes: 2, f: {'open'},
      body: [(0, .62), (.08, .74), (.36, .88), (.55, .88), (.72, .94), (.93, .94), (1, .82)], cab: [(.37, .88), (.46, 1.16), (.47, 1.16)]),
  'porsche taycan': CarSpec(4.96, 1.97, 2.90, 0.72, Color(0xFF6A8FB0), wn: 0.78, wt: 0.88, rw: 0.62, ch: 0.32, front: 'none', lamps: 'quadslit', tail: 'bar', wing: 'lip', pipes: 0, rim: Color(0xFF3A3D44), f: {'glassroof', 'hips'},
      body: [(0, .60), (.08, .74), (.27, .88), (.55, .95), (.80, 1.02), (.95, 1.0), (1, .86)], cab: [(.27, .88), (.42, 1.34), (.51, 1.38), (.68, 1.31), (.91, 1.0)], win: [.52, .71]),
  'togg t10x': CarSpec(4.60, 1.89, 2.89, 0.74, Color(0xFF2F8FA8), wn: 0.86, wt: 0.9, rw: 0.72, ch: 0.18, clear: 0.2, front: 'tulip', lamps: 'thin', tail: 'bar', wing: 'roof', pipes: 0, rim: Color(0xFF3A3D44), f: {'clad', 'glassroof', 'blackpillar'},
      body: [(0, .88), (.05, 1.02), (.26, 1.10), (.7, 1.14), (.97, 1.14), (1, .98)], cab: [(.25, 1.10), (.38, 1.62), (.52, 1.68), (.84, 1.60), (.96, 1.14)], win: [.50, .74]),
  'aston martin db12': CarSpec(4.73, 1.98, 2.81, 0.71, Color(0xFF1F5A3E), wn: 0.8, wt: 0.9, rw: 0.58, ch: 0.3, front: 'grin', lamps: 'oval', tail: 'cshape', wing: 'lip', pipes: 2, f: {'hips', 'vent'},
      body: [(0, .70), (.08, .82), (.36, .94), (.6, .97), (.8, 1.04), (.95, 1.0), (1, .84)], cab: [(.37, .94), (.50, 1.26), (.58, 1.29), (.71, 1.23), (.92, 1.02)], win: [.67]),
  'jeep wrangler rubicon': CarSpec(4.33, 1.88, 2.46, 0.86, Color(0xFFE8A01C), wn: 0.74, wt: 0.92, rw: 0.84, ch: 0.05, clear: 0.34, front: 'slots', lamps: 'round', tail: 'square', pipes: 0, rim: _black, f: {'jeepfender', 'spare', 'blackroof', 'winch'},
      body: [(0, 1.16), (.03, 1.20), (.32, 1.24), (1, 1.22)], cab: [(.33, 1.24), (.38, 1.80), (.6, 1.85), (.975, 1.84), (.995, 1.22)], win: [.42, .66]),
  'lamborghini huracán': CarSpec(4.52, 1.93, 2.62, 0.70, Color(0xFFF2B71C), wn: 0.88, wt: 0.92, rw: 0.54, ch: 0.12, clear: 0.12, front: 'low', lamps: 'y', tail: 'yslim', wing: 'lip', pipes: 4, rim: _black, f: {'intake', 'louver', 'wedge'},
      body: [(0, .48), (.12, .66), (.28, .82), (.52, .86), (.78, .98), (.95, .98), (1, .88)], cab: [(.21, .75), (.41, 1.12), (.49, 1.165), (.60, 1.11), (.88, .97)], win: [.58]),
  'ferrari roma': CarSpec(4.66, 1.97, 2.67, 0.71, Color(0xFF8E1420), wn: 0.76, wt: 0.84, rw: 0.56, ch: 0.36, front: 'bodygrid', lamps: 'thin', tail: 'dots', wing: 'lip', pipes: 4, f: {'hips'},
      body: [(0, .66), (.08, .80), (.36, .92), (.6, .95), (.8, 1.03), (.94, .98), (1, .80)], cab: [(.38, .92), (.51, 1.26), (.59, 1.30), (.71, 1.24), (.93, 1.0)], win: [.67]),
  'bentley continental gt': CarSpec(4.85, 1.97, 2.85, 0.74, Color(0xFF2A5240), wn: 0.82, wt: 0.9, rw: 0.62, ch: 0.26, front: 'mesh', lamps: 'twin', tail: 'oval', pipes: 2, rim: _chrome, spokes: 10, f: {'hips', 'chrome2'},
      body: [(0, .88), (.05, .96), (.34, 1.02), (.6, 1.03), (.8, 1.10), (.95, 1.04), (1, .86)], cab: [(.35, 1.02), (.48, 1.36), (.57, 1.40), (.71, 1.34), (.92, 1.07)], win: [.67]),
  'porsche cayenne turbo': CarSpec(4.93, 1.98, 2.90, 0.79, Color(0xFF7A2230), wn: 0.8, wt: 0.88, rw: 0.68, ch: 0.28, clear: 0.2, front: 'low', lamps: 'quadslit', tail: 'bar', wing: 'roof', pipes: 4, f: {'hips', 'clad'},
      body: [(0, .84), (.06, .98), (.28, 1.10), (.7, 1.14), (.97, 1.16), (1, 1.0)], cab: [(.28, 1.10), (.41, 1.62), (.53, 1.69), (.80, 1.60), (.96, 1.16)], win: [.52, .74]),
  'rivian r1t': CarSpec(5.51, 2.08, 3.45, 0.85, Color(0xFF3E6A5A), wn: 0.92, wt: 0.94, rw: 0.78, ch: 0.12, clear: 0.3, front: 'none', lamps: 'stadium', tail: 'fullbar', pipes: 0, rim: Color(0xFF3A3D44), f: {'clad', 'bed', 'glassroof'},
      body: [(0, 1.02), (.04, 1.16), (.24, 1.24), (.7, 1.27), (1, 1.27)], cab: [(.23, 1.24), (.33, 1.88), (.46, 1.97), (.61, 1.92), (.68, 1.27)], win: [.44]),
  'honda civic type r': CarSpec(4.59, 1.89, 2.73, 0.67, Color(0xFFF4F4F4), wn: 0.86, wt: 0.88, rw: 0.68, ch: 0.16, front: 'wide', lamps: 'thin', tail: 'lshape', wing: 'gt', pipes: 3, rim: _black, f: {'scoop'},
      body: [(0, .74), (.05, .86), (.29, .97), (.7, 1.02), (.95, 1.04), (1, .92)], cab: [(.28, .97), (.43, 1.37), (.53, 1.40), (.72, 1.35), (.94, 1.05)], win: [.52, .73]),
  'koenigsegg jesko': CarSpec(4.61, 2.03, 2.70, 0.71, Color(0xFFF0EFEA), wn: 0.78, wt: 0.92, rw: 0.52, ch: 0.3, clear: 0.1, front: 'low', lamps: 'slit', tail: 'roundthin', wing: 'giant', pipes: 1, rim: _black, stripe: Color(0xFFE8751A), f: {'intake', 'blackroof', 'wrap', 'louver'},
      body: [(0, .46), (.1, .64), (.26, .82), (.5, .88), (.78, .98), (.95, .96), (1, .84)], cab: [(.19, .72), (.38, 1.15), (.46, 1.21), (.58, 1.14), (.86, .97)], win: [.55]),
  'dodge challenger srt hellcat': CarSpec(5.02, 1.99, 2.95, 0.72, Color(0xFF6A2AA8), wn: 0.94, wt: 0.94, rw: 0.62, ch: 0.12, front: 'black', lamps: 'twin', tail: 'racetrack', wing: 'lip', pipes: 2, rim: _black, stripe: _black, f: {'scoop2', 'hips'},
      body: [(0, .92), (.04, .98), (.36, 1.06), (.6, 1.08), (.75, 1.14), (.95, 1.14), (1, 1.0)], cab: [(.36, 1.06), (.49, 1.40), (.57, 1.45), (.69, 1.41), (.86, 1.13)], win: [.66]),

  // ---- Klasikler ----
  'ford model t': CarSpec(3.40, 1.68, 2.54, 0.78, Color(0xFF151518), wn: 0.56, wt: 0.72, rw: 0.92, ch: 0.05, clear: 0.42, front: 'brass', lamps: 'brass', tail: 'none', pipes: 0, rim: Color(0xFFB08A4A), spokes: 12, rimSize: 0.86, f: {'fenders', 'runboard', 'canopy', 'bodynarrow'},
      body: [(0, 1.12), (.30, 1.18), (.34, 1.20), (1, 1.22)], cab: [(.36, 1.2), (.37, 1.98), (.70, 2.05), (.98, 1.98), (.985, 1.2)]),
  'volkswagen beetle': CarSpec(4.08, 1.54, 2.40, 0.66, Color(0xFF6FA8DC), wn: 0.42, wt: 0.46, rw: 0.62, ch: 0.42, clear: 0.2, front: 'none', lamps: 'fender', tail: 'fender', pipes: 2, rim: _white, spokes: 0, f: {'fenders', 'runboard', 'chrome', 'bodynarrow', 'louver'},
      body: [(0, .44), (.05, .66), (.16, .86), (.33, .98), (.7, 1.0), (.88, .76), (.97, .5), (1, .40)], cab: [(.33, .98), (.42, 1.42), (.53, 1.50), (.68, 1.42), (.86, .82)], win: [.62]),
  'mini cooper (klasik)': CarSpec(3.05, 1.41, 2.04, 0.50, Color(0xFFC0202A), wn: 0.86, wt: 0.88, rw: 0.78, ch: 0.2, front: 'smile', lamps: 'round', tail: 'vertsmall', pipes: 1, rim: _white, stripe: _white, f: {'whiteroof', 'chrome'},
      body: [(0, .74), (.05, .84), (.26, .92), (.92, .92), (1, .80)], cab: [(.26, .92), (.37, 1.30), (.55, 1.35), (.80, 1.31), (.93, .92)], win: [.62]),
  'jaguar e-type': CarSpec(4.45, 1.66, 2.44, 0.64, Color(0xFF1E5A3A), wn: 0.46, wt: 0.56, rw: 0.62, ch: 0.42, front: 'oval', lamps: 'glassround', tail: 'thin', pipes: 2, rim: _chrome, spokes: 14, f: {'chrome', 'centerpipe', 'bulge'},
      body: [(0, .50), (.08, .66), (.25, .78), (.46, .88), (.62, .88), (.8, .88), (.94, .74), (1, .58)], cab: [(.47, .88), (.54, 1.16), (.61, 1.22), (.72, 1.15), (.94, .78)], win: [.68]),
  'mercedes-benz 300 sl': CarSpec(4.52, 1.79, 2.40, 0.68, Color(0xFFC9CED6), wn: 0.72, wt: 0.68, rw: 0.62, ch: 0.36, front: 'starbar', lamps: 'glassround', tail: 'small', pipes: 1, rim: _chrome, spokes: 0, f: {'chrome', 'brow', 'vent', 'gull', 'bulge'},
      body: [(0, .64), (.08, .76), (.38, .90), (.6, .92), (.82, .90), (.95, .74), (1, .58)], cab: [(.40, .90), (.48, 1.24), (.56, 1.30), (.65, 1.24), (.82, .91)], win: [.64]),
  'ferrari 250 gto': CarSpec(4.33, 1.60, 2.40, 0.66, Color(0xFFC8141A), wn: 0.56, wt: 0.74, rw: 0.62, ch: 0.38, front: 'oval3', lamps: 'glassround', tail: 'dots', wing: 'duck', pipes: 4, rim: _chrome, spokes: 14, f: {'vent', 'roundel'},
      body: [(0, .50), (.08, .66), (.26, .80), (.44, .86), (.62, .86), (.8, .92), (.96, .90), (1, .80)], cab: [(.45, .86), (.53, 1.16), (.60, 1.21), (.71, 1.14), (.93, .92)], win: [.67]),
  'porsche 911 (1964)': CarSpec(4.16, 1.61, 2.21, 0.62, Color(0xFFE6D9B4), wn: 0.66, wt: 0.72, rw: 0.62, ch: 0.34, front: 'none', lamps: 'bug', tail: 'wrap', pipes: 1, rim: _chrome, f: {'chrome', 'louver'},
      body: [(0, .52), (.08, .68), (.29, .84), (.6, .90), (.76, .90), (.93, .72), (1, .52)], cab: [(.30, .84), (.42, 1.26), (.51, 1.32), (.66, 1.24), (.92, .74)], win: [.61]),
  'chevrolet bel air (1957)': CarSpec(5.08, 1.88, 2.92, 0.70, Color(0xFF4FC4BC), color2: _white, wn: 0.88, wt: 0.86, rw: 0.72, ch: 0.16, front: 'american', lamps: 'round', tail: 'fin', pipes: 0, rim: _white, spokes: 0, f: {'chrome', 'whiteroof', 'fins', 'spear', 'whitewall'},
      body: [(0, .92), (.05, 1.0), (.32, 1.04), (.7, 1.02), (.95, .98), (1, .84)], cab: [(.33, 1.04), (.41, 1.45), (.54, 1.52), (.68, 1.46), (.78, 1.03)], win: [.60]),
  'ford mustang (1965)': CarSpec(4.61, 1.73, 2.74, 0.64, Color(0xFFD7262E), wn: 0.88, wt: 0.88, rw: 0.66, ch: 0.12, front: 'corral', lamps: 'round', tail: 'tri', pipes: 2, rim: _chrome, stripe: _white, f: {'chrome', 'scallop'},
      body: [(0, .82), (.05, .88), (.40, .93), (.7, .95), (.94, .96), (1, .82)], cab: [(.41, .93), (.50, 1.25), (.59, 1.30), (.68, 1.27), (.80, .95)], win: [.66]),
  'cadillac eldorado (1959)': CarSpec(5.72, 2.04, 3.30, 0.72, Color(0xFFF2A8C0), wn: 0.92, wt: 0.92, rw: 0.76, ch: 0.12, front: 'american', lamps: 'twin', tail: 'rocket', pipes: 0, rim: _white, spokes: 0, f: {'chrome', 'open', 'bigfins', 'whitewall', 'spear'},
      body: [(0, .86), (.05, .92), (.34, .96), (.7, .94), (.95, .90), (1, .74)], cab: [(.34, .96), (.42, 1.32), (.43, 1.32)]),
  'citroën ds': CarSpec(4.87, 1.80, 3.13, 0.70, Color(0xFF22304E), wn: 0.62, wt: 0.58, rw: 0.76, ch: 0.36, front: 'none', lamps: 'cat', tail: 'none', pipes: 1, rim: _chrome, spokes: 0, f: {'chrome', 'whiteroof', 'skirt', 'roofcone'},
      body: [(0, .44), (.08, .70), (.26, .92), (.7, .95), (.9, .80), (1, .56)], cab: [(.27, .92), (.38, 1.40), (.50, 1.47), (.70, 1.40), (.82, .92)], win: [.49, .67]),
  'fiat 500 (1957)': CarSpec(2.97, 1.32, 1.84, 0.50, Color(0xFFF0E2BC), wn: 0.68, wt: 0.72, rw: 0.74, ch: 0.38, front: 'moustache', lamps: 'round', tail: 'small', pipes: 1, rim: _white, spokes: 0, f: {'chrome', 'softtop', 'louver'},
      body: [(0, .60), (.08, .78), (.26, .88), (.7, .90), (.9, .80), (1, .60)], cab: [(.27, .88), (.39, 1.26), (.52, 1.32), (.70, 1.26), (.88, .84)], win: [.64]),
  'lamborghini miura': CarSpec(4.36, 1.76, 2.50, 0.65, Color(0xFFFF8A1E), wn: 0.72, wt: 0.78, rw: 0.58, ch: 0.36, clear: 0.13, front: 'mouth', lamps: 'lash', tail: 'grid', pipes: 2, rim: _gold, f: {'louver', 'sill', 'intake'},
      body: [(0, .46), (.1, .64), (.28, .76), (.55, .80), (.78, .88), (.94, .80), (1, .68)], cab: [(.28, .76), (.42, 1.01), (.50, 1.05), (.61, 1.0), (.86, .85)], win: [.58]),
  'aston martin db5': CarSpec(4.57, 1.68, 2.49, 0.68, Color(0xFFB8BEC6), wn: 0.72, wt: 0.72, rw: 0.66, ch: 0.3, front: 'grin', lamps: 'glassround', tail: 'dots', pipes: 2, rim: _chrome, spokes: 14, f: {'chrome', 'vent', 'scoop'},
      body: [(0, .70), (.06, .82), (.38, .94), (.65, .95), (.88, .90), (1, .68)], cab: [(.39, .94), (.48, 1.28), (.57, 1.34), (.70, 1.28), (.87, .92)], win: [.65]),
  'anadol': CarSpec(4.38, 1.64, 2.57, 0.62, Color(0xFFE8B01C), wn: 0.9, wt: 0.88, rw: 0.74, ch: 0.12, front: 'plain', lamps: 'round', tail: 'rect', pipes: 1, rim: _chrome, spokes: 0, f: {'chrome'},
      body: [(0, .82), (.04, .88), (.33, .93), (.7, .94), (.95, .92), (1, .78)], cab: [(.34, .93), (.44, 1.36), (.55, 1.42), (.68, 1.38), (.76, .94)], win: [.60]),
  'devrim': CarSpec(4.50, 1.80, 2.65, 0.68, Color(0xFF151518), wn: 0.86, wt: 0.84, rw: 0.76, ch: 0.18, front: 'american', lamps: 'round', tail: 'fin', pipes: 1, rim: _chrome, spokes: 0, f: {'chrome', 'fins', 'spear'},
      body: [(0, .88), (.05, .98), (.31, 1.03), (.7, 1.03), (.95, .98), (1, .80)], cab: [(.31, 1.03), (.41, 1.50), (.54, 1.55), (.70, 1.48), (.79, 1.03)], win: [.52, .67]),
  'tofaş murat 131 "şahin"': CarSpec(4.26, 1.65, 2.49, 0.60, Color(0xFFF4F4F4), wn: 0.94, wt: 0.94, rw: 0.76, ch: 0.07, front: 'plain', lamps: 'rect', tail: 'rect', pipes: 1, rim: _steel, f: {'bumper'},
      body: [(0, .82), (.04, .86), (.32, .92), (.7, .94), (.97, .95), (1, .84)], cab: [(.33, .92), (.43, 1.36), (.54, 1.41), (.69, 1.38), (.79, .94)], win: [.52, .68]),
  'shelby cobra': CarSpec(3.96, 1.73, 2.29, 0.68, Color(0xFF1E3F9E), wn: 0.62, wt: 0.72, rw: 0.7, ch: 0.42, front: 'oval', lamps: 'round', tail: 'dots', pipes: 0, rim: _steel, stripe: _white, f: {'open', 'sidepipe', 'rollbar', 'flare2', 'scoop'},
      body: [(0, .56), (.08, .72), (.22, .84), (.46, .84), (.6, .80), (.78, .90), (.93, .82), (1, .62)], cab: [(.47, .84), (.52, 1.12), (.53, 1.12)]),
  'toyota 2000gt': CarSpec(4.18, 1.60, 2.33, 0.62, Color(0xFFF2F2F0), wn: 0.68, wt: 0.72, rw: 0.62, ch: 0.38, front: 'oval', lamps: 'roundlow', tail: 'twinround', pipes: 2, rim: _steel, f: {'vent'},
      body: [(0, .52), (.08, .66), (.25, .80), (.46, .82), (.65, .82), (.8, .86), (.95, .80), (1, .66)], cab: [(.47, .82), (.55, 1.10), (.62, 1.16), (.73, 1.09), (.93, .82)], win: [.69]),
  'lancia stratos': CarSpec(3.71, 1.75, 2.18, 0.66, Color(0xFFF0F0EE), color2: Color(0xFF1E8A4A), wn: 0.82, wt: 0.92, rw: 0.62, ch: 0.16, clear: 0.15, front: 'low', lamps: 'spots', tail: 'twinround', wing: 'duck', pipes: 2, rim: _gold, stripe: Color(0xFFD7262E), f: {'visor', 'louver', 'roundel'},
      body: [(0, .50), (.14, .66), (.34, .80), (.62, .84), (.82, .96), (.97, .98), (1, .86)], cab: [(.33, .79), (.51, 1.09), (.57, 1.11), (.66, 1.09), (.76, .92)], win: [.68]),
  'delorean dmc-12': CarSpec(4.27, 1.86, 2.41, 0.64, Color(0xFFAEB4BB), wn: 0.92, wt: 0.92, rw: 0.62, ch: 0.06, front: 'plain', lamps: 'rect2', tail: 'blocks', pipes: 2, rim: _steel, f: {'louvers', 'sill', 'wedge', 'gull'},
      body: [(0, .64), (.05, .72), (.32, .86), (.6, .90), (.9, .96), (1, .88)], cab: [(.31, .86), (.48, 1.11), (.57, 1.14), (.67, 1.12), (.94, .95)], win: [.64]),
  'land rover series i': CarSpec(3.35, 1.55, 2.03, 0.74, Color(0xFF7E9472), wn: 0.96, wt: 0.96, rw: 0.92, ch: 0.04, clear: 0.3, front: 'mesh2', lamps: 'inset', tail: 'small', pipes: 0, rim: Color(0xFFE6E2D0), spokes: 0, f: {'canvas', 'hoodspare', 'flare'},
      body: [(0, 1.0), (.03, 1.04), (.36, 1.08), (1, 1.10)], cab: [(.38, 1.08), (.40, 1.78), (.6, 1.86), (.985, 1.84), (.995, 1.1)]),
  'volkswagen t1 (bulli)': CarSpec(4.28, 1.72, 2.40, 0.66, Color(0xFFD9542B), color2: _white, wn: 0.86, wt: 0.88, rw: 0.84, ch: 0.12, clear: 0.24, front: 'vee', lamps: 'round', tail: 'small', pipes: 1, rim: _white, spokes: 0, f: {'bus', 'upper', 'whiteroof', 'chrome'},
      body: [(0, .98), (.03, 1.14), (.1, 1.16), (.97, 1.16), (1, 1.06)], cab: [(.015, 1.15), (.09, 1.78), (.3, 1.92), (.88, 1.90), (.985, 1.15)], win: [.24, .42, .60, .78]),
  'alfa romeo giulia (1962)': CarSpec(4.14, 1.56, 2.51, 0.60, Color(0xFFF1F0EA), wn: 0.88, wt: 0.88, rw: 0.74, ch: 0.12, front: 'shield', lamps: 'twin', tail: 'vertsmall', pipes: 1, rim: _steel, spokes: 0, f: {'chrome', 'scallop'},
      body: [(0, .86), (.04, .92), (.31, .97), (.7, .98), (.95, .98), (1, .80)], cab: [(.31, .97), (.41, 1.38), (.54, 1.43), (.70, 1.39), (.78, .98)], win: [.51, .68]),
  'bmw 2002': CarSpec(4.23, 1.59, 2.50, 0.60, Color(0xFFE8701E), wn: 0.88, wt: 0.88, rw: 0.74, ch: 0.12, front: 'kidneysmall', lamps: 'round', tail: 'roundbig', pipes: 1, rim: _steel, f: {'chrome', 'beltline'},
      body: [(0, .82), (.04, .90), (.31, .95), (.7, .96), (.95, .94), (1, .78)], cab: [(.31, .95), (.41, 1.35), (.54, 1.41), (.69, 1.37), (.79, .96)], win: [.62]),
  'datsun 240z': CarSpec(4.14, 1.63, 2.30, 0.62, Color(0xFFE0641C), wn: 0.76, wt: 0.8, rw: 0.62, ch: 0.28, front: 'mouth', lamps: 'scoopround', tail: 'rect', wing: 'lip', pipes: 1, rim: _steel, f: {'chrome', 'bulge'},
      body: [(0, .66), (.08, .78), (.42, .90), (.65, .91), (.85, .92), (.96, .88), (1, .76)], cab: [(.44, .90), (.54, 1.22), (.62, 1.28), (.72, 1.23), (.94, .90)], win: [.70]),
  'renault 12 (toros)': CarSpec(4.35, 1.64, 2.44, 0.60, Color(0xFFD9C9A0), wn: 0.92, wt: 0.88, rw: 0.76, ch: 0.12, front: 'plain', lamps: 'rect', tail: 'rect', pipes: 1, rim: _steel, f: {'bumper', 'droptail'},
      body: [(0, .76), (.04, .84), (.32, .94), (.68, .96), (.84, .90), (.97, .78), (1, .68)], cab: [(.32, .94), (.43, 1.38), (.55, 1.43), (.68, 1.39), (.79, .93)], win: [.52, .67]),
  'chevrolet impala (1964)': CarSpec(5.33, 2.02, 3.02, 0.70, Color(0xFF2A6FB0), wn: 0.94, wt: 0.94, rw: 0.72, ch: 0.08, front: 'american', lamps: 'twin', tail: 'sixround', pipes: 0, rim: _chrome, spokes: 14, f: {'chrome', 'whiteroof', 'spear', 'whitewall'},
      body: [(0, .84), (.03, .90), (.34, .96), (.7, .96), (.97, .95), (1, .82)], cab: [(.35, .96), (.43, 1.33), (.54, 1.39), (.66, 1.35), (.77, .96)], win: [.60]),
  'ferrari testarossa': CarSpec(4.49, 1.98, 2.55, 0.66, Color(0xFFD7141A), wn: 0.8, wt: 0.96, rw: 0.54, ch: 0.1, clear: 0.13, front: 'plainlow', lamps: 'none', tail: 'slats', wing: 'lip', pipes: 2, f: {'strakes', 'louver', 'wedge', 'blacksill'},
      body: [(0, .54), (.06, .64), (.28, .78), (.55, .84), (.76, .92), (.96, .92), (1, .84)], cab: [(.27, .77), (.42, 1.08), (.50, 1.13), (.62, 1.09), (.76, .91)], win: [.58]),
  'land rover defender (klasik)': CarSpec(4.0, 1.79, 2.36, 0.80, Color(0xFF2E5A3C), wn: 0.95, wt: 0.96, rw: 0.88, ch: 0.04, clear: 0.32, front: 'grid', lamps: 'round', tail: 'small', pipes: 0, rim: _black, spokes: 6, f: {'whiteroof', 'spare', 'clad', 'flare', 'rack', 'snorkel', 'alpine'},
      body: [(0, 1.12), (.03, 1.16), (.33, 1.19), (1, 1.19)], cab: [(.34, 1.19), (.40, 1.88), (.6, 1.97), (.985, 1.95), (.997, 1.19)], win: [.62]),

  // ---- Arazi ve ralli ----
  'jeep wrangler': CarSpec(4.33, 1.88, 2.46, 0.84, Color(0xFF2F6B3A), wn: 0.74, wt: 0.92, rw: 0.84, ch: 0.05, clear: 0.34, front: 'slots', lamps: 'round', tail: 'square', pipes: 0, rim: _black, f: {'jeepfender', 'spare', 'open', 'rollcage'},
      body: [(0, 1.16), (.03, 1.20), (.32, 1.24), (1, 1.22)], cab: [(.33, 1.24), (.37, 1.78), (.38, 1.78)]),
  'pickup': CarSpec(5.35, 1.90, 3.20, 0.80, Color(0xFF9A1F24), wn: 0.92, wt: 0.92, rw: 0.78, ch: 0.12, clear: 0.3, front: 'grid', lamps: 'rect', tail: 'vert', pipes: 0, rim: _steel, f: {'clad', 'bed', 'flare', 'rollbar2'},
      body: [(0, 1.0), (.04, 1.12), (.25, 1.20), (.62, 1.22), (1, 1.22)], cab: [(.25, 1.20), (.35, 1.76), (.46, 1.82), (.59, 1.78), (.64, 1.22)], win: [.45]),
  'rally_c4': CarSpec(4.27, 1.80, 2.61, 0.65, Color(0xFFD7262E), color2: Color(0xFFF2F1EC), wn: 0.84, wt: 0.9, rw: 0.66, ch: 0.28, clear: 0.2, front: 'wide', lamps: 'thin', tail: 'vert', wing: 'rally', pipes: 1, rim: _white, f: {'upper', 'roofscoop', 'flare2', 'mud'},
      body: [(0, .70), (.06, .86), (.26, .98), (.7, 1.02), (.96, 1.04), (1, .9)], cab: [(.24, .97), (.42, 1.38), (.54, 1.42), (.78, 1.34), (.95, 1.04)], win: [.56]),
  'rally_polo': CarSpec(3.98, 1.82, 2.48, 0.65, Color(0xFF1B3B8F), color2: Color(0xFFF2F1EC), wn: 0.86, wt: 0.92, rw: 0.68, ch: 0.18, clear: 0.2, front: 'wide', lamps: 'rect', tail: 'rect', wing: 'rally', pipes: 1, rim: _white, stripe: Color(0xFFD7262E), f: {'two', 'roofscoop', 'flare2', 'mud'},
      body: [(0, .72), (.06, .88), (.27, .99), (.7, 1.02), (.97, 1.02), (1, .9)], cab: [(.26, .98), (.41, 1.38), (.53, 1.42), (.84, 1.36), (.97, 1.02)], win: [.56]),
  'rally_impreza': CarSpec(4.34, 1.77, 2.52, 0.64, Color(0xFF1C3FA8), color2: Color(0xFFF2D21B), wn: 0.88, wt: 0.88, rw: 0.68, ch: 0.16, clear: 0.2, front: 'wide', lamps: 'spots', tail: 'rect', wing: 'gt', pipes: 1, rim: _gold, f: {'scoop', 'roofscoop', 'flare2', 'mud'},
      body: [(0, .76), (.05, .86), (.30, .95), (.7, .98), (.94, 1.0), (1, .86)], cab: [(.30, .95), (.42, 1.35), (.53, 1.40), (.68, 1.36), (.82, .99)], win: [.62]),
};
