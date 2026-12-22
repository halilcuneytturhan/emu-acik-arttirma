import '../l10n/lang.dart';
import 'dart:math';

import 'package:flutter/material.dart';

import 'game_joystick.dart';
import 'game_tutorial.dart' show PixelPanelPainter, PixelButton, PixelCloseButton;
import 'pixel_text.dart';
import 'sprites.dart' show rampGold, rampViolet;

import '../app/config.dart';
import '../app/theme.dart';

/// Joystick ayarları: oyuncu kendi eline göre ayarlar, tüm maçlarda geçerlidir.
class JoySettings {
  JoySettings._();

  static final changed = ValueNotifier<int>(0);

  static double _d(String k, double def) {
    try {
      return AppSettings.instance.prefs.getDouble(k) ?? def;
    } catch (_) {
      return def;
    }
  }

  static bool _b(String k, bool def) {
    try {
      return AppSettings.instance.prefs.getBool(k) ?? def;
    } catch (_) {
      return def;
    }
  }

  static void _set(String k, Object v) {
    try {
      final p = AppSettings.instance.prefs;
      v is bool ? p.setBool(k, v) : p.setDouble(k, (v as num).toDouble());
    } catch (_) {}
    changed.value++;
  }

  /// Hassasiyet 0.6..2.6: yüksekse parmağı az oynatmak tam hıza yeter.
  /// (Anahtar yenilendi: eski düşük varsayılan herkeste sıfırlansın.)
  static double get sensitivity => _d('joy_sens2', 1.7);
  static set sensitivity(double v) => _set('joy_sens2', v);

  /// Ölü bölge 0..0.3: merkezdeki küçük titremeler yok sayılır.
  static double get deadZone => _d('joy_dead2', 0.04);
  static set deadZone(double v) => _set('joy_dead2', v);

  /// Tepki eğrisi 0.4..1.2: düşükse küçük hareket bile hızlı koşturur,
  /// yüksekse yavaş yürüyüş için ince ayar kolaylaşır.
  static double get curve => _d('joy_curve', 0.7);
  static set curve(double v) => _set('joy_curve', v);

  /// Tuş boyutu 0.75..1.4 (varsayılan 1.15) (ŞUT, PAS, vuruş tuşları…).
  static double get buttons => _d('btn_scale', 1.15);
  static set buttons(double v) => _set('btn_scale', v);

  /// Boyut 0.8..1.3.
  static double get scale => _d('joy_scale', 1.0);
  static set scale(double v) => _set('joy_scale', v);

  /// Hareketli joystick: merkez, parmağın ilk dokunduğu yere gelir.
  static bool get floating => _b('joy_float', true);
  static set floating(bool v) => _set('joy_float', v);

  /// Yüksek kare hızı (60 FPS): daha akıcı ama telefonu ısıtır. Kapalıyken 30.
  static bool get smooth => _b('fps60', true);
  static set smooth(bool v) => _set('fps60', v);
  /// Maçlar 3 boyutlu mu görünür (kapalıyken üstten 2 boyutlu).
  static bool get view3d => _b('view3d', true);
  static set view3d(bool v) => _set('view3d', v);
  /// Büyük stat ve efektler (ikinci kat, hava, duman, konfeti). Eski
  /// telefonda kapatılınca stat tek katlı ve sade çizilir.
  static bool get effects => _b('stad_fx', true);
  static set effects(bool v) => _set('stad_fx', v);
  /// Motor yarışında iki takımın bütün araçları (10) yarışsın; kapalıyken teke tek.
  static bool get teamRace => _b('team_race', false);
  static set teamRace(bool v) => _set('team_race', v);
  static int get fps => smooth ? 60 : 30;

  /// Hareketli joystick'te merkez, parmak menzilden çıkınca onu izler: ters
  /// yöne dönmek için parmağı tüm yolu geri getirmek gerekmez.
  static Offset follow(Offset anchor, Offset finger, double radius) {
    if (!floating) return anchor;
    final r = radius / sensitivity;
    final d = finger - anchor;
    if (d.distance <= r) return anchor;
    return finger - d / d.distance * r;
  }

  /// Direksiyon ve nişan için ince ayar: ortadaki küçük kaymalar sayılmaz, az
  /// itince az, sonuna kadar itince tam etki eder (-1..1 → -1..1).
  static double fine(double x) {
    final t = ((x.abs() - 0.08) / 0.92).clamp(0.0, 1.0);
    return pow(t, 1.5) * x.sign;
  }

  /// [fine]'ın iki eksenli hâli: yön korunur, yalnız şiddeti ayarlanır.
  static Offset fine2(Offset j) {
    final m = j.distance;
    return m < 0.001 ? Offset.zero : j / m * fine(m);
  }

  /// Koşan oyuncunun hızı: hemen tepki verir ama parmak titreyince titremez.
  /// Yaklaşık 0,1 sn'de istenen hıza çıkar ve yön değiştirir.
  static Offset ease(Offset now, Offset want, double dt) => Offset.lerp(now, want, 1 - exp(-20 * dt))!;

  static void reset() {
    sensitivity = 1.7;
    deadZone = 0.04;
    scale = 1.0;
    floating = true;
    curve = 0.7;
    buttons = 1.0;
    view3d = true;
    effects = true;
    teamRace = false;
  }

  /// Parmağın merkezden farkını (piksel) -1..1 yöne çevirir: ölü bölge ve
  /// yumuşak tepki eğrisi uygulanır. [radius] tam hız için gereken mesafe.
  static Offset vector(Offset delta, double radius) {
    final r = radius / sensitivity;
    final m = delta.distance / r;
    final dz = deadZone;
    if (m <= dz || delta.distance < 0.001) return Offset.zero;
    final t = ((m - dz) / (1 - dz)).clamp(0.0, 1.0);
    // Başta biraz yumuşak, sonra hızlı: ince ayar kolay, tam hıza kolay ulaşılır.
    final out = pow(t, curve).toDouble();
    return delta / delta.distance * out;
  }
}

/// Oyun içinden açılan joystick ayar penceresi.
Future<void> showJoySettings(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  backgroundColor: Colors.transparent,
  isScrollControlled: true,
  builder: (_) => const _JoySheet(),
);

class _JoySheet extends StatefulWidget {
  const _JoySheet();
  @override
  State<_JoySheet> createState() => _JoySheetState();
}

class _JoySheetState extends State<_JoySheet> {
  /// Kare kare ayar: önerilen kare yeşil; üstü önce turuncu sonra kırmızı,
  /// önerilenin altı kırmızı.
  Widget _blocks(String title, String left, String right, double v, double lo, double hi, double rec, ValueChanged<double> on) {
    const n = 11;
    int idx(double x) => (((x - lo) / (hi - lo)) * (n - 1)).round().clamp(0, n - 1);
    final sel = idx(v), r = idx(rec);
    Color col(int k) {
      final d = k - r;
      if (d.abs() <= 1) return const Color(0xFF3FBF5A);
      if (d > 0 && d <= 3) return const Color(0xFFF08A24);
      return const Color(0xFFE5484D);
    }
    void pick(double dx, double w) {
      final k = (dx / w * n).floor().clamp(0, n - 1);
      setState(() => on(lo + (hi - lo) * k / (n - 1)));
    }
    final c = col(sel);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(title.toUpperCase(), style: TextStyle(fontFamily: pixelFont, fontSize: 15, color: Colors.white)),
              const Spacer(),
              Text(
                (sel - r).abs() <= 1 ? L('ÖNERİLEN') : ((sel > r) ? (sel - r <= 3 ? L('YÜKSEK') : L('ÇOK YÜKSEK')) : L('DÜŞÜK')),
                style: TextStyle(fontFamily: pixelFont, fontSize: 12, color: c),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(builder: (context, cs) {
            final w = cs.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => pick(d.localPosition.dx, w),
              onHorizontalDragUpdate: (d) => pick(d.localPosition.dx, w),
              child: Row(
                children: [
                  for (var k = 0; k < n; k++)
                    Expanded(
                      child: Container(
                        height: 22,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          // Dolu kareler seçili bölgenin renginde; boşlar bölgelerini soluk gösterir.
                          color: k <= sel ? c : Color.lerp(const Color(0xFF2A2638), col(k), 0.28),
                          border: Border.all(color: k == r ? Colors.white : const Color(0xFF0B0A0E), width: k == r ? 2 : 2),
                          boxShadow: k <= sel ? [BoxShadow(color: Color.lerp(c, Colors.black, 0.5)!, offset: const Offset(0, 3))] : null,
                        ),
                      ),
                    ),
                ],
              ),
            );
          }),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(left, style: TextStyle(fontFamily: pixelFont, fontSize: 11, color: Color(0x99FFFFFF))),
              Text(right, style: TextStyle(fontFamily: pixelFont, fontSize: 11, color: Color(0x99FFFFFF))),
            ],
          ),
        ],
      ),
    );
  }

  /// Piksel aç/kapa.
  Widget _toggle(String title, String sub, bool v, ValueChanged<bool> on) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(() => on(!v)),
    child: Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title.toUpperCase(), style: TextStyle(fontFamily: pixelFont, fontSize: 15, color: Colors.white)),
                const SizedBox(height: 2),
                Text(sub, style: const TextStyle(fontSize: 12, color: Color(0x99FFFFFF))),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 56,
            height: 28,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(color: v ? const Color(0xFF2E7D3E) : const Color(0xFF2A2638), border: Border.all(color: const Color(0xFF0B0A0E), width: 2)),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 120),
              alignment: v ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(width: 22, color: v ? const Color(0xFF7CFC9A) : const Color(0xFF6B6680)),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: CustomPaint(
        painter: PixelPanelPainter(4, const Color(0xF2141220), rampGold),
        child: Stack(
          children: [
            SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(L('KONTROL AYARLARI'), textAlign: TextAlign.center, style: TextStyle(fontFamily: pixelFont, fontSize: 20, color: EmuColors.gold, shadows: [Shadow(color: Color(0xFF2A1A04), offset: Offset(3, 3))])),
              const SizedBox(height: 4),
              Text(L('Yeşil kare önerilen ayar'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Color(0x99FFFFFF))),
              const SizedBox(height: 10),
              const _TryPad(),
              _blocks(L('Hassasiyet'), L('Yavaş'), L('Çok hızlı'), JoySettings.sensitivity, 0.6, 2.6, 1.7, (x) => JoySettings.sensitivity = x),
              _blocks(L('Tepki'), L('Anında tam hız'), L('İnce ayar'), JoySettings.curve, 0.4, 1.2, 0.7, (x) => JoySettings.curve = x),
              _blocks(L('Ölü bölge'), L('Yok'), L('Geniş'), JoySettings.deadZone, 0, 0.3, 0.04, (x) => JoySettings.deadZone = x),
              _blocks(L('Joystick boyutu'), L('Küçük'), L('Büyük'), JoySettings.scale, 0.8, 1.3, 1.0, (x) => JoySettings.scale = x),
              _blocks(L('Tuş boyutu'), L('Küçük'), L('Büyük'), JoySettings.buttons, 0.75, 1.4, 1.15, (x) => JoySettings.buttons = x),
              _toggle(L('Hareketli joystick'), L('Dokunduğun yer merkez sayılır; joystick yerinde kalır'), JoySettings.floating, (v) => JoySettings.floating = v),
              _toggle(L('Akıcı oynanış (60 FPS)'), L('Kapatırsan 30 FPS: telefon daha az ısınır, pil uzar'), JoySettings.smooth, (v) => JoySettings.smooth = v),
              _toggle(L('3 boyutlu maç'), L('Kapatırsan saha üstten, 2 boyutlu görünür; eski telefonda daha hafif'), JoySettings.view3d, (v) => JoySettings.view3d = v),
              _toggle(L('Büyük stat ve efektler'), L('Kapatırsan stat sadeleşir; eski telefonda daha akıcı'), JoySettings.effects, (v) => JoySettings.effects = v),
              _toggle(L('Takım yarışı (10 araç)'), L('Kapalıyken yarışta yalnız sen ve rakibin olursunuz'), JoySettings.teamRace, (v) => JoySettings.teamRace = v),
              const SizedBox(height: 18),
              PixelButton(label: L('TAMAM'), onTap: () => Navigator.pop(context), height: 48, fontSize: 17),
              const SizedBox(height: 8),
              PixelButton(label: L('VARSAYILANA DÖN'), onTap: () => setState(JoySettings.reset), height: 42, fontSize: 14, ramp: rampViolet),
            ],
          ),
        ),
            // Çıkış: sağ üst köşede kapat düğmesi.
            PixelCloseButton.positioned(u: 4),
          ],
        )
      ),
    ),
  );
}

/// Ayar penceresindeki deneme joystick'i: yönü ve hızı canlı gösterir.
class _TryPad extends StatefulWidget {
  const _TryPad();
  @override
  State<_TryPad> createState() => _TryPadState();
}

class _TryPadState extends State<_TryPad> {
  Offset _v = Offset.zero;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: const Color(0xFF1E1C28), border: Border.all(color: const Color(0xFF0B0A0E), width: 2)),
    child: Row(
      children: [
        GameJoystick(size: 120, onChanged: (v) => setState(() => _v = v), register: false),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(L('BURADA DENE'), style: TextStyle(fontFamily: pixelFont, fontSize: 14, color: Colors.white)),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: _v.distance.clamp(0.0, 1.0), minHeight: 10, color: EmuColors.gold, backgroundColor: const Color(0x22FFFFFF)),
              ),
              const SizedBox(height: 6),
              Text(Lf('Hız %{0}', {'0': (_v.distance.clamp(0.0, 1.0) * 100).round()}), style: const TextStyle(fontSize: 12, color: Color(0xAAFFFFFF))),
            ],
          ),
        ),
      ],
    ),
  );
}
