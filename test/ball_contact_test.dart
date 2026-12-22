import 'dart:math';

import 'package:emu_acik_artirma/match/athlete3d.dart';
import 'package:emu_acik_artirma/match/figure3d.dart';
import 'package:flutter_test/flutter_test.dart';

/// Top elin, ayağın ve gövdenin içine girmez.
void main() {
  double gap(V3 p, V3 a, V3 b) {
    final d = vSub(b, a), l = vDot(d, d), t = l < 1e-9 ? 0.0 : (vDot(vSub(p, a), d) / l).clamp(0.0, 1.0);
    return vLen(vSub(p, vAdd(a, vMul(d, t))));
  }

  List<V3> runner(double ph) => (Pose.idle(0)..run(ph, 5)).build().toList();

  test('koşarken yerdeki top ayağa ve bacağa girmez', () {
    const r = 0.196;
    for (var i = 0; i < 60; i++) {
      final j = runner(i * 2 * pi / 60);
      for (final ball in <V3>[(0, 0.56, r), (0.3, 0.47, r), (-0.35, 0.42, r)]) {
        final k = [...j];
        feetOff(k, ball, r);
        for (var f = 0; f < 2; f++) {
          expect(gap(ball, k[Joint.ft + f], k[Joint.toe + f]), greaterThan(r - 0.02), reason: 'adım $i, ayak $f, top $ball');
        }
      }
    }
  });

  test('top gövdenin dışına itilir', () {
    const r = 0.15;
    for (var i = 0; i < 40; i++) {
      final j = runner(i * 0.4), b = clearBall((0.02, 0.05, 0.7 + i * 0.015), r, j, 1);
      expect(gap(b, j[Joint.pelvis], j[Joint.chest]), greaterThan(r + 0.1));
      expect(gap(b, j[Joint.neck], j[Joint.head]), greaterThan(r + 0.1));
    }
  });

  test('iki elle tutulan topun yüzeyine avuç değer', () {
    const r = 0.153;
    for (final z in [1.2, 1.5, 1.7, 2.0]) {
      final j = runner(0), b = holdBoth(j, (0, 0.42, z), r);
      for (var h = 0; h < 2; h++) {
        final d = vLen(vSub(j[Joint.ha + h], b));
        expect(d, greaterThan(r), reason: 'el $h topun içinde, z $z');
        expect(d, lessThan(r + 0.16), reason: 'el $h toptan uzak, z $z');
      }
    }
  });
}
