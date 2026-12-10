import 'dart:math';

import 'package:flutter/material.dart';

import 'game_joystick.dart';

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

  /// Boyut 0.8..1.3.
  static double get scale => _d('joy_scale', 1.0);
  static set scale(double v) => _set('joy_scale', v);

  /// Hareketli joystick: merkez, parmağın ilk dokunduğu yere gelir.
  static bool get floating => _b('joy_float', true);
  static set floating(bool v) => _set('joy_float', v);

  /// Yüksek kare hızı (60 FPS): daha akıcı ama telefonu ısıtır. Kapalıyken 30.
  static bool get smooth => _b('fps60', true);
  static set smooth(bool v) => _set('fps60', v);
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

  static void reset() {
    sensitivity = 1.7;
    deadZone = 0.04;
    scale = 1.0;
    floating = true;
    curve = 0.7;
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
  backgroundColor: const Color(0xFF14131A),
  isScrollControlled: true,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
  builder: (_) => const _JoySheet(),
);

class _JoySheet extends StatefulWidget {
  const _JoySheet();
  @override
  State<_JoySheet> createState() => _JoySheetState();
}

class _JoySheetState extends State<_JoySheet> {
  Widget _slider(String title, String left, String right, double v, double min, double max, ValueChanged<double> on) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Colors.white)),
        Slider(
          value: v.clamp(min, max),
          min: min,
          max: max,
          activeColor: EmuColors.gold,
          onChanged: (x) => setState(() => on(x)),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(left, style: const TextStyle(fontSize: 11, color: Color(0x99FFFFFF))),
            Text(right, style: const TextStyle(fontSize: 11, color: Color(0x99FFFFFF))),
          ],
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('KONTROL AYARLARI', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 17, color: EmuColors.gold)),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: EmuColors.gold,
            title: const Text('Hareketli joystick', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
            subtitle: const Text('Dokunduğun yer merkez sayılır; joystick yerinde kalır', style: TextStyle(fontSize: 12, color: Color(0x99FFFFFF))),
            value: JoySettings.floating,
            onChanged: (v) => setState(() => JoySettings.floating = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: EmuColors.gold,
            title: const Text('Akıcı oynanış (60 FPS)', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
            subtitle: const Text('Kapatırsan 30 FPS: telefon daha az ısınır, pil uzar', style: TextStyle(fontSize: 12, color: Color(0x99FFFFFF))),
            value: JoySettings.smooth,
            onChanged: (v) => setState(() => JoySettings.smooth = v),
          ),
          // Canlı deneme: ayarı değiştir, burada hemen dene.
          const SizedBox(height: 6),
          const _TryPad(),
          _slider('Hassasiyet', 'Yavaş', 'Çok hızlı', JoySettings.sensitivity, 0.6, 2.6, (x) => JoySettings.sensitivity = x),
          _slider('Tepki', 'Anında tam hız', 'İnce ayar', JoySettings.curve, 0.4, 1.2, (x) => JoySettings.curve = x),
          _slider('Ölü bölge', 'Yok', 'Geniş', JoySettings.deadZone, 0, 0.3, (x) => JoySettings.deadZone = x),
          _slider('Boyut', 'Küçük', 'Büyük', JoySettings.scale, 0.8, 1.3, (x) => JoySettings.scale = x),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => setState(JoySettings.reset),
            child: const Text('Varsayılana dön', style: TextStyle(color: Color(0xBBFFFFFF), fontWeight: FontWeight.w700)),
          ),
        ],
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
    decoration: BoxDecoration(color: const Color(0xFF1E1C28), borderRadius: BorderRadius.circular(16)),
    child: Row(
      children: [
        GameJoystick(size: 120, onChanged: (v) => setState(() => _v = v), register: false),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Burada dene', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: _v.distance.clamp(0.0, 1.0), minHeight: 10, color: EmuColors.gold, backgroundColor: const Color(0x22FFFFFF)),
              ),
              const SizedBox(height: 6),
              Text('Hız %${(_v.distance.clamp(0.0, 1.0) * 100).round()}', style: const TextStyle(fontSize: 12, color: Color(0xAAFFFFFF))),
            ],
          ),
        ),
      ],
    ),
  );
}
