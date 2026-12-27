import '../l10n/lang.dart';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import '../widgets/slow_loop.dart';

import '../app/config.dart';
import 'wallet.dart';

/// Profil çerçevesi: karakterin etrafında dönen renkli halka.
class ProfileFrame {
  const ProfileFrame(this.id, this.name, this.price, this.colors, {this.pack});

  /// Bu seti tamamlayana ödül: satılmaz, set bitince kendiliğinden açılır.
  final CharacterPack? pack;
  final String id, name;
  final int price;
  final List<Color> colors; // boşsa çerçeve yok
}

const profileFrames = <ProfileFrame>[
  ProfileFrame('none', 'Yok', 0, []),
  ProfileFrame('gold', 'Altın', 80, [Color(0xFFFFF0B3), Color(0xFFE6B53A), Color(0xFF8B6914), Color(0xFFE6B53A)]),
  ProfileFrame('neon', 'Neon', 80, [Color(0xFF39FF9E), Color(0xFF00E5FF), Color(0xFF39FF9E)]),
  ProfileFrame('fire', 'Alev', 100, [Color(0xFFFFE082), Color(0xFFFF5722), Color(0xFFB71C1C), Color(0xFFFF9800)]),
  ProfileFrame('rainbow', 'Gökkuşağı', 120, [Color(0xFFFF4F8B), Color(0xFFFFD447), Color(0xFF39FF9E), Color(0xFF4FC3F7), Color(0xFF7C6CF0), Color(0xFFFF4F8B)]),
  ProfileFrame('galaxy', 'Galaksi', 150, [Color(0xFF311B92), Color(0xFF7C4DFF), Color(0xFFE040FB), Color(0xFF311B92)]),
  ProfileFrame('ice', 'Buz', 80, [Color(0xFFFFFFFF), Color(0xFF8FE0FF), Color(0xFF3FA9F5), Color(0xFF8FE0FF), Color(0xFFFFFFFF)]),
  ProfileFrame('sakura', 'Kiraz Çiçeği', 90, [Color(0xFFFFE3EC), Color(0xFFFF8FB8), Color(0xFFC75F82), Color(0xFFFF8FB8), Color(0xFFFFE3EC)]),
  ProfileFrame('aurora', 'Kuzey Işığı', 130, [Color(0xFF38EDB0), Color(0xFF3FA9F5), Color(0xFFA04DF5), Color(0xFFFF5CAC), Color(0xFF38EDB0)]),
  ProfileFrame('set_forest', 'Orman Tacı', 0, [Color(0xFFE9FFC7), Color(0xFF4CC26A), Color(0xFF17532B), Color(0xFFF2C14E), Color(0xFF4CC26A), Color(0xFFE9FFC7)], pack: packForest),
  ProfileFrame('set_space', 'Yıldız Yörüngesi', 0, [Color(0xFFFFFFFF), Color(0xFF7C6CF0), Color(0xFF1B1446), Color(0xFF8BE0D4), Color(0xFF7C6CF0), Color(0xFFFFFFFF)], pack: packSpace),
  ProfileFrame('set_treats', 'Şeker Halkası', 0, [Color(0xFFFFFFFF), Color(0xFFFF8FB8), Color(0xFFFFFFFF), Color(0xFFE8434F), Color(0xFFFFFFFF), Color(0xFFFF8FB8), Color(0xFFFFFFFF)], pack: packTreats),
  ProfileFrame('set_ocean', 'Mercan Halkası', 0, [Color(0xFFBDEBFF), Color(0xFF2BB3D9), Color(0xFF123A6B), Color(0xFFFF7F6B), Color(0xFF2BB3D9), Color(0xFFBDEBFF)], pack: packOcean),
  ProfileFrame('ruby', 'Yakut', 110, [Color(0xFFFFB3A0), Color(0xFFE8343F), Color(0xFF7A1420), Color(0xFFE8343F), Color(0xFFFFB3A0)]),
];

/// Profilde adının altında görünen unvan.
class ProfileTitle {
  const ProfileTitle(this.id, this._name, this.price, this.color);
  final String id, _name;

  String get name => L(_name);
  final int price;
  final Color color;
}

const profileTitles = <ProfileTitle>[
  ProfileTitle('none', 'Unvan yok', 0, Colors.white54),
  ProfileTitle('rookie', 'Çaylak Yıldız', 30, Color(0xFF80D8FF)),
  ProfileTitle('golking', 'Gol Kralı', 60, Color(0xFFFFD447)),
  ProfileTitle('wall', 'Aşılmaz Duvar', 60, Color(0xFF90A4AE)),
  ProfileTitle('cup', 'Kupa Avcısı', 80, Color(0xFF39FF9E)),
  ProfileTitle('collector', 'Büyük Koleksiyoncu', 80, Color(0xFFE040FB)),
  ProfileTitle('captain', 'Kaptan', 40, Color(0xFFFFB45A)),
  ProfileTitle('tactic', 'Taktik Dehası', 70, Color(0xFF7CF2B4)),
  ProfileTitle('lastmin', 'Son Dakikacı', 60, Color(0xFFFF8A8A)),
  ProfileTitle('joker', 'Joker', 50, Color(0xFFC9A2FF)),
  ProfileTitle('style', 'Stil İkonu', 90, Color(0xFFFF9CD0)),
  ProfileTitle('legend', 'Efsane', 150, Color(0xFFFF7A2E)),
];

abstract final class ProfileStyle {
  static Set<String> _set(String k) {
    final raw = AppSettings.instance.prefs.getString(k);
    return {'none', if (raw != null) ...(jsonDecode(raw) as List).cast<String>()};
  }

  static Set<String> get ownedFrames => {
    ..._set('pf_frames'),
    for (final f in profileFrames)
      if (f.pack != null && Wallet.instance.ownsPack(f.pack!)) f.id,
  };

  /// Set tamamlanınca verilen çerçeve (yoksa null).
  static ProfileFrame? rewardOf(CharacterPack p) => profileFrames.where((f) => f.pack == p).firstOrNull;
  static Set<String> get ownedTitles => _set('pf_titles');

  static ProfileFrame get frame {
    final id = AppSettings.instance.prefs.getString('pf_frame') ?? 'none';
    return profileFrames.firstWhere((f) => f.id == id && ownedFrames.contains(id), orElse: () => profileFrames.first);
  }

  static ProfileTitle get title {
    final id = AppSettings.instance.prefs.getString('pf_title') ?? 'none';
    return profileTitles.firstWhere((t) => t.id == id && ownedTitles.contains(id), orElse: () => profileTitles.first);
  }

  static void selectFrame(String id) {
    if (!ownedFrames.contains(id)) return;
    AppSettings.instance.prefs.setString('pf_frame', id);
    Wallet.instance.touch();
  }

  static void selectTitle(String id) {
    if (!ownedTitles.contains(id)) return;
    AppSettings.instance.prefs.setString('pf_title', id);
    Wallet.instance.touch();
  }

  static bool _buy(String key, String id, int price) {
    final w = Wallet.instance;
    final own = _set(key);
    if (own.contains(id) || w.gems < price) return false;
    w.addGems(-price);
    AppSettings.instance.prefs.setString(key, jsonEncode([...own.where((e) => e != 'none'), id]));
    return true;
  }

  static bool buyFrame(ProfileFrame f) {
    if (f.pack != null) return false;
    if (!_buy('pf_frames', f.id, f.price)) return false;
    selectFrame(f.id);
    return true;
  }

  static bool buyTitle(ProfileTitle t) {
    if (!_buy('pf_titles', t.id, t.price)) return false;
    selectTitle(t.id);
    return true;
  }
}

/// [child] etrafında dönen çerçeve.
class FramedAvatar extends StatefulWidget {
  const FramedAvatar({super.key, required this.frame, required this.size, required this.child});
  final ProfileFrame frame;
  final double size;
  final Widget child;
  @override
  State<FramedAvatar> createState() => _FramedAvatarState();
}

class _FramedAvatarState extends State<FramedAvatar> with SingleTickerProviderStateMixin {
  late final _c = SlowLoop(vsync: this, duration: const Duration(seconds: 5));
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.frame.colors.isEmpty) return widget.child;
    final s = widget.size;
    return SizedBox.square(
      dimension: s,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _c,
            builder: (_, _) => CustomPaint(size: Size.square(s), painter: _FramePainter(widget.frame.colors, _c.value * 2 * pi)),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _FramePainter extends CustomPainter {
  _FramePainter(this.colors, this.rot);
  final List<Color> colors;
  final double rot;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - size.width * 0.05;
    final rect = Rect.fromCircle(center: c, radius: r);
    final sweep = SweepGradient(colors: colors, transform: GradientRotation(rot)).createShader(rect);
    canvas.drawCircle(c, r, Paint()..shader = sweep..style = PaintingStyle.stroke..strokeWidth = size.width * 0.06..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * 0.04));
    canvas.drawCircle(c, r, Paint()..shader = sweep..style = PaintingStyle.stroke..strokeWidth = size.width * 0.035);
  }

  @override
  bool shouldRepaint(_FramePainter o) => o.rot != rot;
}
