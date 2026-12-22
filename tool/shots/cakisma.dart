// Üst üste binme denetçisi: ekrandaki yazı, tuş ve panelleri çizim sırasıyla
// toplar; çakışanı, ekrandan/çentiğe taşanı ve üç noktayla kesileni bildirir.
import 'dart:math';

import 'package:emu_acik_artirma/widgets/game_joystick.dart';
import 'package:emu_acik_artirma/widgets/game_orb.dart';
import 'package:emu_acik_artirma/widgets/game_tutorial.dart' show PixelCloseButton;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

class _It {
  _It(this.name, this.rect, this.order, this.kind);
  final String name;
  final Rect rect;
  final int order;
  final String kind; // yazı | tuş | panel
}

class Cakisma {
  final found = <String, (int, int)>{}; // sorun → (kaç kez, ilk kare)

  static String _norm(String s) => s.replaceAll('\n', ' ').replaceAll(RegExp(r'\d+'), '#').trim();

  void look(WidgetTester t, int frame) {
    final size = t.view.physicalSize / t.view.devicePixelRatio, pad = t.view.padding;
    final screen = Offset.zero & size, dpr = t.view.devicePixelRatio;
    final safe = Rect.fromLTRB(pad.left / dpr, pad.top / dpr, size.width - pad.right / dpr, size.height);
    final items = <_It>[];
    final keys = <RenderObject, String>{
      for (final e in find.byType(GameOrb).evaluate()) e.renderObject!: 'TUŞ ${(e.widget as GameOrb).label}',
      for (final e in find.byType(GameJoystick).evaluate()) e.renderObject!: 'JOYSTICK',
      for (final e in find.byType(PixelCloseButton).evaluate()) e.renderObject!: 'KAPAT',
    };
    var n = 0;
    void walk(RenderObject o, Rect clip) {
      n++;
      if (o is RenderOffstage && o.offstage) return;
      if (o is RenderOpacity && o.opacity < 0.15) return;
      if (o is RenderAnimatedOpacity && o.opacity.value < 0.15) return;
      if (o is RenderBox && o.hasSize && o.attached) {
        Rect box() => MatrixUtils.transformRect(o.getTransformTo(null), Offset.zero & o.size);
        final k = keys[o] ?? (o is RenderCustomPaint && o.size == const Size(40, 40) && o.painter.runtimeType.toString() == 'PixelPanelPainter' ? 'DURAKLAT' : null);
        if (k != null) {
          final r = MatrixUtils.transformRect(o.getTransformTo(null), Offset.zero & o.size).intersect(clip);
          if (r.width > 1 && r.height > 1) items.add(_It(k, r.deflate(r.width * 0.07), n, 'tuş'));
          return;
        }
        if (o is RenderParagraph) {
          final s = _norm(o.text.toPlainText(includePlaceholders: false));
          final alpha = o.text.style?.color?.a ?? 1;
          if (s.isNotEmpty && alpha > 0.15) {
            final bs = o.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: o.text.toPlainText().length));
            if (bs.isNotEmpty) {
              var r = bs.first.toRect();
              for (final b in bs) {
                r = r.expandToInclude(b.toRect());
              }
              final full = MatrixUtils.transformRect(o.getTransformTo(null), r), v = full.intersect(clip);
              if (v.width > 2 && v.height > 2) {
                items.add(_It(s, Rect.fromLTRB(v.left, v.top + v.height * 0.18, v.right, v.bottom - v.height * 0.18), n, 'yazı'));
                if (o.didExceedMaxLines) _add('KESİK "$s"', frame);
                if (clip == screen && !_scrolls(o) && (full.left < safe.left - 1 || full.right > safe.right + 1 || full.top < safe.top - 1 || full.bottom > safe.bottom + 1)) _add('TAŞAN "$s" ${_r(full)}', frame);
              }
            }
          }
        } else {
          var cover = false;
          if (o is RenderDecoratedBox && o.decoration is BoxDecoration) {
            final d = o.decoration as BoxDecoration;
            cover = (d.color?.a ?? 0) > 0.5 || d.gradient != null;
          } else if (o.runtimeType.toString() == '_RenderColoredBox') {
            cover = ((o as dynamic).color as Color).a > 0.5;
          } else if (o is RenderCustomPaint) {
            cover = RegExp('Panel|Card|Button|Frame|Board').hasMatch(o.painter.runtimeType.toString());
          } else if (o is RenderPhysicalModel || o is RenderPhysicalShape) {
            cover = true;
          }
          if (cover) {
            final r = box().intersect(clip);
            if (r.width > 4 && r.height > 4) items.add(_It(o is RenderCustomPaint ? o.painter.runtimeType.toString() : 'kutu', r, n, 'panel'));
          }
        }
      }
      o.visitChildren((c) {
        final d = o.describeApproximatePaintClip(c);
        var k = clip;
        if (d != null && o is RenderBox) k = clip.intersect(MatrixUtils.transformRect(o.getTransformTo(null), d));
        if (k.width > 0 && k.height > 0) walk(c, k);
      });
    }

    walk(t.binding.renderViews.first, screen);
    final panels = [for (final i in items) if (i.kind == 'panel') i];
    final live = [for (final i in items) if (i.kind != 'panel') i];
    bool hidden(_It a, Rect at, int before) => panels.any((p) => p.order > a.order && p.order < before && p.rect.inflate(1).contains(at.topLeft) && p.rect.inflate(1).contains(at.bottomRight - const Offset(0.01, 0.01)));
    for (var i = 0; i < live.length; i++) {
      final a = live[i];
      for (var j = i + 1; j < live.length; j++) {
        final b = live[j], x = a.rect.intersect(b.rect);
        if (x.width < 2 || x.height < 2) continue;
        if (a.kind == 'tuş' && b.kind == 'tuş') {
          // Yuvarlak tuşlar: köşe kutuları değil daireler
          if ((a.rect.center - b.rect.center).distance > (a.rect.width + b.rect.width) / 2 - 2) continue;
        }
        if (hidden(a, x, b.order)) continue;
        _add('ÇAKIŞMA "${a.name}" × "${b.name}" ${_r(x)}', frame);
      }
      // Köşe tuşu (kapat/duraklat) bir panelin kenarına biniyor mu?
      if (a.name == 'KAPAT' || a.name == 'DURAKLAT') {
        for (final p in panels) {
          final x = a.rect.intersect(p.rect);
          if (x.width < 3 || x.height < 3 || p.rect.inflate(1).contains(a.rect.topLeft) && p.rect.inflate(1).contains(a.rect.bottomRight)) continue;
          if (panels.any((q) => q.order > min(a.order, p.order) && q.order < max(a.order, p.order) && q.rect.width * q.rect.height > size.width * size.height * 0.6)) continue;
          _add('BİNEN "${a.name}" ~ ${p.name} ${_r(x)}', frame);
        }
      }
      // Yazının bir kısmını sonradan çizilen küçük panel kapatıyor mu?
      for (final p in panels) {
        if (p.order < a.order || p.rect.width * p.rect.height > size.width * size.height * 0.6) continue;
        final x = a.rect.intersect(p.rect);
        if (x.width < 3 || x.height < 3 || hidden(a, a.rect, p.order)) continue;
        if (panels.any((q) => q.order > a.order && q.order < p.order && q.rect.width * q.rect.height > size.width * size.height * 0.6)) continue;
        _add('KAPANAN "${a.name}" ← ${p.name} ${_r(x)}', frame);
      }
    }
  }

  /// Kaydırılan sayfadaki yazı ekranın altında kalabilir: taşma sayılmaz.
  static bool _scrolls(RenderObject o) {
    for (var p = o.parent; p != null; p = p.parent) {
      if (p is RenderAbstractViewport) return true;
    }
    return false;
  }

  static String _r(Rect r) => '[${r.left.round()},${r.top.round()} ${r.width.round()}x${r.height.round()}]';

  void _add(String k, int frame) {
    final key = k.replaceAll(RegExp(r' \[.*\]$'), '');
    final old = found[key];
    found[key] = (old == null ? 1 : old.$1 + 1, old?.$2 ?? frame);
    if (old == null) where[key] = k;
  }

  final where = <String, String>{};

  void report(String name) {
    for (final e in found.entries) {
      // ignore: avoid_print
      print('BULGU $name | ${where[e.key]} | ${e.value.$1} kez, kare ${e.value.$2}');
    }
  }
}

/// Rastgele oynar: joystick, tuşlar; tuşsuz ekranda ekrandaki düğmeler.
class RastgeleOyuncu {
  final r = Random(7);
  TestGesture? _j;

  Future<void> play(WidgetTester t, int i) async {
    final js = find.byType(GameJoystick);
    if (i % 20 == 0) {
      await _j?.up();
      _j = null;
      if (js.evaluate().isNotEmpty) {
        _j = await t.startGesture(t.getCenter(js.first), pointer: 7);
        await _j!.moveBy(Offset.fromDirection(r.nextDouble() * 2 * pi, 42));
      }
    }
    if (i % 5 != 0) return;
    final o = find.byType(GameOrb).evaluate().toList();
    if (o.isNotEmpty) {
      final b = o[r.nextInt(o.length)].renderObject! as RenderBox;
      final g = await t.startGesture(b.localToGlobal(b.size.center(Offset.zero)), pointer: 100 + i);
      await t.pump(const Duration(milliseconds: 40));
      await g.up();
    } else if (js.evaluate().isEmpty && i % 15 == 0) {
      final h = t.view.physicalSize.height / t.view.devicePixelRatio;
      final g = find.byType(GestureDetector).evaluate().where((e) {
        final b = e.renderObject as RenderBox?;
        if (b == null || !b.hasSize || b.localToGlobal(Offset.zero).dy < h * 0.2) return false;
        return find.descendant(of: find.byWidget(e.widget), matching: find.textContaining(RegExp('BİTİR|ÇIK|Çık'))).evaluate().isEmpty;
      }).toList();
      if (g.isEmpty) return;
      final b = g[r.nextInt(g.length)].renderObject! as RenderBox;
      await t.tapAt(b.localToGlobal(b.size.center(Offset.zero)));
    }
  }

  Future<void> stop() async => _j?.up();
}
