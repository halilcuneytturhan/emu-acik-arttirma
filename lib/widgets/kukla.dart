import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/outfit.dart';
import '../core/wallet.dart';
import '../match/view3d.dart';
import 'salon.dart';

/// Blender'da modellenen karakter ve giysiler (tool/blender/karakter_model.py).
///
/// Dosyada her parça gri durur: renk ve malzeme burada, Blender'da çizilmiş
/// malzeme kürelerinden ([Salon.kure]) hazırlanan küçük bir dokuyla verilir.
/// Her nokta, yüzeyinin baktığı yöne göre o kürelerden okur; böylece stüdyo
/// ışığı her açıda doğru düşer. Dosya açılamazsa düz çizim kullanılır.
class _Parca {
  _Parca(this.mal, this.renk, this.one, this.obek, this.v, this.n, this.ao, this.f);
  final String mal, renk;

  /// Sıralamada izleyene yaklaştırma (gözler gövdenin içinde kalmasın).
  final double one;

  /// 0 sabit, 1 sol kol, 2 sağ kol, 3 göz (kırpınca yassılır).
  final int obek;
  final Int16List v;
  final Int8List n;
  final Uint8List ao;
  final Uint16List f;
}

Map<String, List<_Parca>>? _modeller;
ByteData? _kaynak;

Map<String, List<_Parca>>? _ac() {
  final d = Salon.instance.karakter;
  if (d == null) return null;
  if (identical(d, _kaynak)) return _modeller;
  _kaynak = d;
  try {
    final j = d.getUint32(0, Endian.little), buf = d.buffer, o = d.offsetInBytes;
    final bas = jsonDecode(utf8.decode(buf.asUint8List(o + 4, j))) as List;
    var at = 4 + j;
    Uint8List al(int bytes) {
      final r = Uint8List.fromList(buf.asUint8List(o + at, bytes));
      at += (bytes + 3) & ~3;
      return r;
    }

    return _modeller = {
      for (final m in bas)
        (m as List)[0] as String: [
          for (final p in (m[1] as List).cast<List>())
            _Parca(p[0] as String, p[1] as String, (p[2] as num).toDouble(), p[3] as int, al((p[4] as int) * 6).buffer.asInt16List(),
                al((p[4] as int) * 3).buffer.asInt8List(), al(p[4] as int), al((p[5] as int) * 6).buffer.asUint16List()),
        ],
    };
  } catch (e) {
    debugPrint('Karakter modelleri okunamadı: $e');
    return _modeller = null;
  }
}

/// Giyinmiş karakterin (ya da vitrindeki eşyanın) çizime hazır modeli.
class Kukla {
  Kukla._(this.count, this.x, this.y, this.z, this.nx, this.ny, this.nz, this.tu, this.tv, this.ao, this.obek, this.one, this.tris, this.doku, this.boy);
  final int count;
  final Float32List x, y, z, nx, ny, nz, tu, tv, one;
  final Uint8List ao, obek;
  final Uint16List tris;
  final ui.Image doku;

  /// Dövüşte: kol ve bacak noktasının kemik boyundaki yeri.
  final Float32List? boy;

  /// Gövde yarıçapının çizim kutusundaki payı; ayakların yeri.
  static const r = 0.27, ayak = 1.68;
  static const _kare = 96.0, _kol = 8;

  static final _bellek = LinkedHashMap<Object, Future<Kukla?>>();

  static Future<Kukla?> _sakla(Object k, Future<Kukla?> Function() yap) {
    final f = _bellek.remove(k) ?? yap();
    _bellek[k] = f;
    if (_bellek.length > 10) _bellek.remove(_bellek.keys.first);
    f.then((v) {
      if (v == null) _bellek.remove(k);
    });
    return f;
  }

  static bool get hazir => Salon.instance.karakter != null && Salon.instance.kure != null;

  @visibleForTesting
  static Set<String> get modelAdlari => {...?_ac()?.keys};

  /// Kapalı şapkaların altından çıkmaması gereken saç/anten.
  static const _acik = {'halo', 'horns', 'phones', 'flowers', 'crown'};

  static Future<Kukla?> karakter(EmuCharacter c, Outfit? o, {Color isik = const Color(0xFFFFE2B8), bool kol = true, bool dovus = false}) =>
      _sakla((c, o ?? const Outfit(), isik, kol, dovus), () {
        final sapka = o?[OutfitSlot.hat], gozluk = o?[OutfitSlot.glasses], kolye = o?[OutfitSlot.neck], saat = o?[OutfitSlot.watch], ayakkabi = o?[OutfitSlot.shoes];
        final gece = c.id == 'gece', robot = c.kind == 'robot';
        final iris = c.iris != null || c.pack.price > 0 || c.pack.pro;
        final goz = robot ? 'goz_robot' : gece ? 'goz_gece' : 'goz${c.eyes}';
        final agiz = c.kind == 'chick' ? 'agiz_gaga' : c.kind == 'frog' || c.id == 'kral' ? 'agiz_gulus' : gece ? 'agiz_gece' : 'agiz';
        final bagir = dovus && (agiz == 'agiz' || agiz == 'agiz_gece'), mutlu = dovus && !robot && c.eyes != 1;
        return _kur([
          ('govde', null),
          if (bagir) ('agiz_gulus', null),
          if (mutlu) ('goz1', null),
          if (kol) ...[('kolsol', null), ('kolsag', null)],
          if (!(c.kind == 'chick' && sapka != null && !_acik.contains(sapka.style))) ('kulak_${gece ? 'gece' : c.kind}', null),
          (goz, null),
          if (!robot && !gece && iris && (c.eyes == 0 || c.eyes == 2)) ('iris${c.eyes}', null),
          (agiz, null),
          (robot ? 'yanak_robot' : 'yanak', null),
          if (c.kind == 'cat' && !gece) ('biyik', null),
          ('oz_${c.id}', null),
          if (sapka == null) ('oz_${c.id}_bas', null),
          ayakkabi == null ? ('ayak', null) : ('ayak_${ayakkabi.style}', ayakkabi),
          if (sapka != null) ('sapka_${sapka.style}', sapka),
          if (gozluk != null) ('gozluk_${gozluk.style}', gozluk),
          if (kolye != null) ('kolye_${kolye.style}', kolye),
          if (saat != null && kol) ('saat_${saat.style}', saat),
        ], isik, Color(c.body), Color(c.belly), Color(c.iris ?? c.pack.color), switch (c.id) {
          'altin_bip' => 'm',
          'bip' || 'lacivert' || 'zumrut' || 'inci' || 'neon' => 'g',
          'buzul' => 'c',
          _ => c.kind == 'frog' ? 'g' : 'p',
        }, dovus: dovus ? {if (bagir) agiz: 4, if (bagir) 'agiz_gulus': 5, if (mutlu) 'goz1': 6} : null);
      });

  static Future<Kukla?> esya(String ad) => _sakla(ad, () => _kur([('esya_$ad', null)], const Color(0xFFFFE2B8), Colors.white, Colors.white, Colors.white, 'g'));

  /// 'A~B~.4': iki rengin karışımı.
  static final _renkKalibi = RegExp(r'^(#[0-9A-F]{6}|[a-z]+)([+-][.0-9]+)?(?:@([.0-9]+))?$');

  static Future<Kukla?> _kur(List<(String, OutfitItem?)> adlar, Color isik, Color body, Color belly, Color iris, String yuzey, {Map<String, int>? dovus}) async {
    final m = _ac(), kure = Salon.instance.kure;
    if (m == null || kure == null) return null;
    final ps = <(_Parca, int)>[], grup = <int?>[], kareler = <(String, Color), int>{};
    for (final (ad, it) in adlar) {
      final ayakta = dovus != null && ad.startsWith('ayak');
      // Dövüşte bacak esner: ayağın üstündeki düz sap yerine boru çizilir.
      for (final p in [...?(ad == 'ayak' && ayakta ? m[ad]?.skip(1) : m[ad]), if (ad == 'govde' && dovus != null) ..._bacaklar]) {
        grup.add(ayakta ? 7 : dovus?[ad]);
        Color coz(String ad) {
          final k = _renkKalibi.firstMatch(ad)!;
          final renk = switch (k[1]!) {
            'body' => body,
            'belly' => belly,
            'iris' => iris,
            'col' => Color(0xFF000000 | it!.color),
            'acc' => Color(0xFF000000 | it!.accent),
            final hex => Color(0xFF000000 | int.parse(hex.substring(1), radix: 16)),
          };
          final ton = double.parse(k[2] ?? '0');
          return Color.lerp(renk, ton > 0 ? Colors.white : Colors.black, ton.abs())!.withValues(alpha: double.parse(k[3] ?? '1'));
        }

        final q = p.renk.split('~');
        final renk = q.length == 3 ? Color.lerp(coz(q[0]), coz(q[1]), double.parse(q[2]))! : coz(p.renk);
        ps.add((p, kareler.putIfAbsent((p.mal == 'b' ? yuzey : p.mal, renk), () => kareler.length)));
      }
    }
    if (ps.isEmpty) return null;
    final satir = (kareler.length + _kol - 1) ~/ _kol;
    final rec = ui.PictureRecorder(), canvas = Canvas(rec);
    kareler.forEach((k, i) {
      final (mal, renk) = k;
      final dst = Rect.fromLTWH(i % _kol * _kare, i ~/ _kol * _kare, _kare, _kare);
      Rect src(int q) => Rect.fromLTWH(q * 128.0 + .5, .5, 127, 127);
      canvas.save();
      canvas.clipRect(dst, doAntiAlias: false);
      if (mal == 'e') {
        canvas.drawRect(dst, Paint()..color = renk);
      } else {
        final opak = renk.withValues(alpha: 1);
        // Siyah bile biraz ışık alsın: biçim kaybolmaz.
        final ton = Color.lerp(opak, const Color(0xFF8A8494), opak.computeLuminance() < .03 ? .16 : 0)!;
        canvas.drawImageRect(kure, src(mal == 'm' ? 1 : 0), dst, Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromRGBO(0, 0, 0, renk.a)
          ..colorFilter = ColorFilter.mode(ton, BlendMode.modulate));
        final parlak = switch (mal) { 'p' => 2, 'k' => 3, 'g' => 4, 'c' => 5, _ => 6 };
        canvas.drawImageRect(kure, src(parlak), dst, Paint()
          ..filterQuality = FilterQuality.medium
          ..blendMode = BlendMode.plus);
        canvas.drawImageRect(kure, src(7), dst, Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromRGBO(0, 0, 0, .5 * renk.a)
          ..colorFilter = ColorFilter.mode(isik, BlendMode.modulate)
          ..blendMode = BlendMode.plus);
      }
      canvas.restore();
    });
    final pic = rec.endRecording();
    final doku = await pic.toImage((_kol * _kare).toInt(), (satir * _kare).toInt()).whenComplete(pic.dispose);

    var nv = 0, nt = 0;
    for (final (p, _) in ps) {
      nv += p.ao.length;
      nt += p.f.length;
    }
    Float32List f() => Float32List(nv);
    final x = f(), y = f(), z = f(), nx = f(), ny = f(), nz = f(), tu = f(), tv = f();
    final ao = Uint8List(nv), obek = Uint8List(nv), one = Float32List(nt ~/ 3), tris = Uint16List(nt);
    final boy = dovus == null ? null : f();
    var v0 = 0, t0 = 0;
    for (final (sira, (p, k)) in ps.indexed) {
      final cu = (k % _kol + .5) * _kare, cv = (k ~/ _kol + .5) * _kare;
      for (var i = 0; i < p.ao.length; i++) {
        final q = v0 + i;
        x[q] = p.v[i * 3] / 8000;
        y[q] = p.v[i * 3 + 1] / 8000;
        z[q] = p.v[i * 3 + 2] / 8000;
        nx[q] = p.n[i * 3] / 127;
        ny[q] = p.n[i * 3 + 1] / 127;
        nz[q] = p.n[i * 3 + 2] / 127;
        tu[q] = cu;
        tv[q] = cv;
        ao[q] = p.ao[i];
        obek[q] = grup[sira] ?? p.obek;
      }
      for (var i = 0; i < p.f.length; i++) {
        tris[t0 + i] = p.f[i] + v0;
      }
      // Dövüşte ağız yüzden, ayak bacaktan, kol gövdeden önde basılır.
      final onde = dovus == null ? 0.0 : switch (grup[sira] ?? p.obek) { 5 => .15, 6 => .06, 7 => .12, 1 || 2 => .28, _ => 0.0 };
      one.fillRange(t0 ~/ 3, (t0 + p.f.length) ~/ 3, p.one + onde);
      v0 += p.ao.length;
      t0 += p.f.length;
    }
    if (boy != null) _bagla(x, y, z, nx, ny, nz, obek, boy);
    return Kukla._(nv, x, y, z, nx, ny, nz, tu, tv, ao, obek, one, tris, doku, boy);
  }

  // ------------------------------------------------------------- dövüş

  /// Kol ve bacakta boyuna durak sayısı ve aralığı.
  static const durak = 15, durakBas = -.3, durakSon = 1.3;

  /// Kolun dinlenirkenki omzu ve eli (sağ yan); ayağın bağlandığı nokta.
  static const _omuz = (.84, -.04, .04), _el = (1.47, -.96, .1), _ayak = (.46, -1.5633, .1);
  static const kolBoy = 1.1166;

  static final List<_Parca> _bacaklar = [
    for (final g in const [8, 9])
      () {
        const u = 14, h = 9, cap = [.0, .7, 1.0, 1.0, 1.0, 1.0, 1.0, .72, .0], yer = [-.02, .02, .12, .3, .5, .7, .86, .97, 1.0];
        final v = Int16List(u * h * 3), n = Int8List(u * h * 3), ao = Uint8List(u * h), f = Uint16List(u * (h - 1) * 6);
        for (var j = 0; j < h; j++) {
          for (var i = 0; i < u; i++) {
            final a = i * 2 * pi / u, o = (j * u + i) * 3;
            v[o] = (cos(a) * cap[j] * 8000).round();
            v[o + 1] = (yer[j] * 8000).round();
            v[o + 2] = (sin(a) * cap[j] * 8000).round();
            n[o] = (cos(a) * 127).round();
            n[o + 2] = (sin(a) * 127).round();
            ao[j * u + i] = 235 - j * 12;
            if (j == h - 1) continue;
            final p = j * u + i, q = j * u + (i + 1) % u;
            f.setAll(p * 6, [p, p + u, q, q, p + u, q + u]);
          }
        }
        return _Parca('b', 'body-.08', -.1, g, v, n, ao, f);
      }(),
  ];

  /// Noktaları kemiklerine bağlar: kolda (yan, boy, yan), ayakta bileğe göre.
  static void _bagla(Float32List x, Float32List y, Float32List z, Float32List nx, Float32List ny, Float32List nz, Uint8List obek, Float32List boy) {
    for (var i = 0; i < x.length; i++) {
      switch (obek[i]) {
        case 1 || 2:
          final k = obek[i] == 1 ? -1.0 : 1.0;
          final ax = k * (_el.$1 - _omuz.$1) / kolBoy, ay = (_el.$2 - _omuz.$2) / kolBoy, az = (_el.$3 - _omuz.$3) / kolBoy;
          // U: öne bakan dik; V = A × U
          final l = sqrt(1 - az * az), ux = -az * ax / l, uy = -az * ay / l, uz = (1 - az * az) / l;
          final vx = ay * uz - az * uy, vy = az * ux - ax * uz, vz = ax * uy - ay * ux;
          final px = x[i] - k * _omuz.$1, py = y[i] - _omuz.$2, pz = z[i] - _omuz.$3, mx = nx[i], my = ny[i], mz = nz[i];
          boy[i] = (px * ax + py * ay + pz * az) / kolBoy;
          x[i] = px * ux + py * uy + pz * uz;
          y[i] = 0;
          z[i] = px * vx + py * vy + pz * vz;
          nx[i] = mx * ux + my * uy + mz * uz;
          ny[i] = mx * ax + my * ay + mz * az;
          nz[i] = mx * vx + my * vy + mz * vz;
        case 7:
          if (x[i] > 0) obek[i] = 10;
          x[i] -= x[i] > 0 ? _ayak.$1 : -_ayak.$1;
          y[i] -= _ayak.$2;
          z[i] -= _ayak.$3;
        case 8 || 9:
          boy[i] = y[i];
          y[i] = 0;
      }
    }
  }

  /// Dövüşteki duruşuyla çizer.
  void cizPoz(Canvas canvas, Cam3D cam, KuklaPoz d) {
    final boy = this.boy!, pos = Float32List(count * 2), tex = Float32List(count * 2), dep = Float32List(count), col = Int32List(count);
    final f0 = cam.focus.dx * cam.fx + cam.focus.dy * cam.fy, r0 = -cam.focus.dx * cam.fy + cam.focus.dy * cam.fx;
    var yakin = double.infinity, uzak = -double.infinity;
    final ara = Float64List(12);
    for (var i = 0; i < count; i++) {
      final g = obek[i];
      var py = y[i];
      if (g == 3) py = .12 + (py - .12) * d.goz;
      Float64List a;
      if (g == 1 || g == 2 || g == 8 || g == 9) {
        final l = switch (g) { 1 => d.kol[0], 2 => d.kol[1], 8 => d.bacak[0], _ => d.bacak[1] };
        final q = ((boy[i] - durakBas) / (durakSon - durakBas) * (durak - 1)).clamp(0.0, durak - 1.001), j = q.floor(), t = q - j;
        final m = l[j], n = l[j + 1];
        for (var k = 0; k < 12; k++) {
          ara[k] = m[k] + (n[k] - m[k]) * t;
        }
        a = ara;
      } else {
        a = g == 7 ? d.ayak[0] : g == 10 ? d.ayak[1] : d.govde;
      }
      final px = x[i], pz = z[i], mx = nx[i], my = ny[i], mz = nz[i];
      final wx = a[0] * px + a[3] * py + a[6] * pz + a[9], wy = a[1] * px + a[4] * py + a[7] * pz + a[10], wz = a[2] * px + a[5] * py + a[8] * pz + a[11];
      var ax = a[0] * mx + a[3] * my + a[6] * mz, ay = a[1] * mx + a[4] * my + a[7] * mz, az = a[2] * mx + a[5] * my + a[8] * mz;
      final nl = 1 / max(1e-6, sqrt(ax * ax + ay * ay + az * az));
      ax *= nl;
      ay *= nl;
      az *= nl;
      final f = wx * cam.fx + wy * cam.fy - f0, e = cam.dist + f * cam.cosP - wz * cam.sinP, k = cam.focal / max(Cam3D.near, e);
      pos[i * 2] = cam.center.dx + (wy * cam.fx - wx * cam.fy - r0) * k;
      pos[i * 2 + 1] = cam.center.dy - (f * cam.sinP + wz * cam.cosP) * k;
      dep[i] = e;
      if (e < yakin) yakin = e;
      if (e > uzak) uzak = e;
      tex[i * 2] = tu[i] + (ay * cam.fx - ax * cam.fy) * _kare * .47;
      tex[i * 2 + 1] = tv[i] - ((ax * cam.fx + ay * cam.fy) * cam.sinP + az * cam.cosP) * _kare * .47;
      final o = ao[i];
      col[i] = 0xFF000000 | min(255, o + (255 - o) ~/ 6) << 16 | o << 8 | min(255, o + (255 - o) ~/ 10);
    }
    final gizli = {if (d.mutlu && _var(6)) 3 else 6, if (d.bagir && _var(5)) 4 else 5};
    _bas(canvas, pos, tex, col, (a, b, c, t) => (uzak + .7 * d.olcek - (dep[a] + dep[b] + dep[c]) / 3 + one[t] * d.olcek) / (uzak - yakin + 1.5 * d.olcek), gizli);
  }

  late final Set<int> _gruplar = obek.toSet();
  bool _var(int g) => _gruplar.contains(g);

  static const _kova = 2048;

  /// [taban] ayakların bastığı nokta, [olcek] çizim kutusunun eni, [aci] dönüş.
  /// [kalk] kolların yana kalkması (0 aşağıda, 1 uçuş duruşu).
  void ciz(Canvas canvas, Offset taban, double olcek, double aci, {double nefes = 0, double goz = 1, double kalk = 0}) {
    const egim = 0.13;
    final cs = cos(aci), sn = sin(aci), cp = cos(egim), sp = sin(egim);
    final s = olcek * r, sy = 1 + nefes * .018, sx = 1 - nefes * .012;
    final pos = Float32List(count * 2), tex = Float32List(count * 2), dep = Float32List(count), col = Int32List(count);
    final ka = kalk * 1.15, kc = cos(ka), ks = sin(ka);
    for (var i = 0; i < count; i++) {
      var px = x[i], py = y[i], mx = nx[i], my = ny[i];
      final ob = obek[i];
      if (ob == 3) {
        py = .12 + (py - .12) * goz;
      } else if (ob != 0 && ka != 0) {
        // Kol omuzdan döner.
        final k = ob == 1 ? -1.0 : 1.0, dx = (px - k * .84) * k, dy = py + .04;
        px = k * (.84 + dx * kc - dy * ks);
        py = -.04 + dx * ks + dy * kc;
        final a = mx * k;
        mx = k * (a * kc - my * ks);
        my = a * ks + my * kc;
      }
      px *= sx;
      final yy = -(py + ayak) * sy, pz = z[i] * sx;
      final rx = px * cs + pz * sn, rz = -px * sn + pz * cs;
      final ry = yy * cp + rz * sp, d = rz * cp - yy * sp;
      final k = s / (1 - d * r * .22);
      pos[i * 2] = taban.dx + rx * k;
      pos[i * 2 + 1] = taban.dy + ry * k;
      dep[i] = d;
      final lx = mx * cs + nz[i] * sn, l0 = -mx * sn + nz[i] * cs, ly = -my * cp + l0 * sp;
      tex[i * 2] = tu[i] + lx * _kare * .47;
      tex[i * 2 + 1] = tv[i] + ly * _kare * .47;
      final g = ao[i];
      // Gölge hafif sıcak: gri leke gibi durmaz.
      col[i] = 0xFF000000 | min(255, g + (255 - g) ~/ 6) << 16 | g << 8 | min(255, g + (255 - g) ~/ 10);
    }
    _bas(canvas, pos, tex, col, (a, b, c, t) => ((dep[a] + dep[b] + dep[c]) / 3 + one[t] + 1.9) / 4.6, const {});
  }

  /// Görünen üçgenleri uzaktan yakına basar; [sirala] 0 (uzak) ile 1 arası.
  void _bas(Canvas canvas, Float32List pos, Float32List tex, Int32List col, double Function(int a, int b, int c, int t) sirala, Set<int> gizli) {
    final m = tris.length ~/ 3;
    final sira = Uint16List(m), bas = Int32List(_kova + 1);
    for (var t = 0; t < m; t++) {
      final a = tris[t * 3], b = tris[t * 3 + 1], c = tris[t * 3 + 2];
      if (gizli.isNotEmpty && gizli.contains(obek[a])) {
        sira[t] = _kova;
        continue;
      }
      final ax = pos[a * 2], ay = pos[a * 2 + 1];
      if ((pos[b * 2] - ax) * (pos[c * 2 + 1] - ay) - (pos[b * 2 + 1] - ay) * (pos[c * 2] - ax) >= 0) {
        sira[t] = _kova;
        continue;
      }
      final q = (sirala(a, b, c, t) * (_kova - 1)).round().clamp(0, _kova - 1);
      sira[t] = q;
      bas[q + 1]++;
    }
    for (var q = 0; q < _kova; q++) {
      bas[q + 1] += bas[q];
    }
    final idx = Uint16List(bas[_kova] * 3);
    for (var t = 0; t < m; t++) {
      if (sira[t] == _kova) continue;
      final o = bas[sira[t]]++ * 3;
      idx[o] = tris[t * 3];
      idx[o + 1] = tris[t * 3 + 1];
      idx[o + 2] = tris[t * 3 + 2];
    }
    if (idx.isEmpty) return;
    final v = ui.Vertices.raw(VertexMode.triangles, pos, textureCoordinates: tex, colors: col, indices: idx);
    canvas.drawVertices(
      v,
      BlendMode.modulate,
      Paint()..shader = ui.ImageShader(doku, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage, filterQuality: FilterQuality.medium),
    );
    v.dispose();
  }
}

/// Dövüşçünün bir andaki duruşu. Her yer 12 sayı: x, y, z eksenleri ve başlangıç.
class KuklaPoz {
  KuklaPoz({required this.govde, required this.kol, required this.bacak, required this.ayak, required this.olcek, this.goz = 1, this.mutlu = false, this.bagir = false});
  final Float64List govde;
  final List<List<Float64List>> kol, bacak;
  final List<Float64List> ayak;
  final double olcek, goz;
  final bool mutlu, bagir;
}

/// Küçük resimler: model bir kez görüntüye çizilir, sonra hep o basılır.
class KuklaResim {
  static final _bellek = LinkedHashMap<Object, ui.Image>();
  static final _bekleyen = <Object, List<VoidCallback>>{};
  static Future<void> _kuyruk = Future.value();

  /// Görüntünün kapladığı alan (çizim kutusuna göre): şapka ve kollara pay.
  static const alan = Rect.fromLTWH(-.28, -.42, 1.56, 1.56);

  /// Hazırsa görüntü; değilse sıraya alır ve bitince [hazir] çağrılır.
  static ui.Image? al(EmuCharacter c, Outfit? o, double piksel, {bool kirp = false, bool uc = false, bool kol = true, required VoidCallback hazir}) {
    if (!Kukla.hazir) return null;
    final boy = [96, 160, 256, 400, 640, 900].firstWhere((b) => b >= piksel * alan.width, orElse: () => 900);
    final k = (c.id, o ?? const Outfit(), boy, kirp, uc, kol);
    final var_ = _bellek.remove(k);
    if (var_ != null) return _bellek[k] = var_;
    final bek = _bekleyen[k];
    if (bek != null) {
      bek.add(hazir);
      return null;
    }
    _bekleyen[k] = [hazir];
    _kuyruk = _kuyruk.then((_) async {
      ui.Image? img;
      try {
        final m = await Kukla.karakter(c, o, kol: kol);
        if (m != null) {
          // İki kat büyük çizilip küçültülür: kenarlar pürüzsüz olur.
          final b = boy * (boy <= 400 ? 2 : 1), w = b / alan.width;
          ui.Image bas(int n, void Function(Canvas) ciz) {
            final rec = ui.PictureRecorder();
            ciz(Canvas(rec));
            final pic = rec.endRecording();
            final r = pic.toImageSync(n, n);
            pic.dispose();
            return r;
          }

          final buyuk = bas(b, (cv) => m.ciz(cv, Offset((.5 - alan.left) * w, ((uc ? .96 : .9) - alan.top) * w), w, 0, goz: kirp ? .1 : 1, kalk: uc ? 1 : 0));
          final rec = ui.PictureRecorder();
          Canvas(rec).drawImageRect(buyuk, Rect.fromLTWH(0, 0, b.toDouble(), b.toDouble()), Rect.fromLTWH(0, 0, boy.toDouble(), boy.toDouble()), Paint()..filterQuality = FilterQuality.medium);
          final pic = rec.endRecording();
          img = await pic.toImage(boy, boy);
          pic.dispose();
          buyuk.dispose();
        }
      } catch (e) {
        debugPrint('Karakter resmi çizilemedi: $e');
      }
      if (img != null) {
        _bellek[k] = img;
        if (_bellek.length > 90) _bellek.remove(_bellek.keys.first);
      }
      for (final f in _bekleyen.remove(k) ?? const <VoidCallback>[]) {
        if (img != null) f();
      }
    });
    return null;
  }
}
