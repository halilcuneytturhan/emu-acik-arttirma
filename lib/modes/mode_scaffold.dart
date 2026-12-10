import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../creator/creator_layout.dart';
import '../widgets/common.dart';
import '../widgets/sprites.dart';

/// Ana ekranla aynı zemin: seçili paletin dokulu geçişi.
GroupTheme get homeTheme {
  final p = appPalette.value;
  return GroupTheme(p.homeTop, p.homeBottom, p.bordoSheen, p.bordoDark);
}

/// Ana ekrandaki kartlarla aynı yüzey.
BoxDecoration cardDecoration({double radius = 22}) => BoxDecoration(
  color: appPalette.value.card,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: const Color(0x1FFFFFFF)),
);

/// Ekran başlığı: geri düğmesi + başlık (+ alt satır).
class ModeHeader extends StatelessWidget {
  const ModeHeader({super.key, required this.title, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 6, 16, 6),
    child: Row(
      children: [
        GestureDetector(
          onTap: () => Navigator.of(context).maybePop(),
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0x33000000),
              border: Border.all(color: const Color(0x33FFFFFF)),
            ),
            child: const Center(child: PixelIcon(Icons.arrow_back_rounded, size: 20, color: Colors.white)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  shadows: [Shadow(color: Color(0x88000000), blurRadius: 6)],
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: EmuColors.gold),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Tekli modların ortak iskeleti. Çekim modu açıksa zemin saydamdır ve
/// ekran kameranın üstüne çizilir; kapalıysa ana ekranın zemini kullanılır.
class ModeScaffold extends StatefulWidget {
  const ModeScaffold({super.key, required this.title, required this.child, this.subtitle, this.tour});
  final String title;

  /// İlk girişte gösterilecek mod tanıtımı (çekim modunda gösterilmez).
  final Widget? tour;
  final String? subtitle;
  final Widget child;

  @override
  State<ModeScaffold> createState() => _ModeScaffoldState();
}

class _ModeScaffoldState extends State<ModeScaffold> {
  @override
  void initState() {
    super.initState();
    CreatorMode.instance.enterHud();
    CreatorMode.instance.addListener(_r);
  }

  void _r() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    CreatorMode.instance.leaveHud();
    CreatorMode.instance.removeListener(_r);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cam = CreatorMode.instance.on;
    final top = MediaQuery.paddingOf(context).top;
    final body = Column(
      children: [
        SizedBox(height: top + (cam ? 56 : 4)),
        ModeHeader(title: widget.title, subtitle: widget.subtitle),
        Expanded(child: widget.child),
      ],
    );
    return Scaffold(
      backgroundColor: cam ? Colors.transparent : homeTheme.bottom,
      body: cam
          ? body
          : Stack(
              children: [
                Positioned.fill(child: TexturedSurface(theme: homeTheme, child: body)),
                if (widget.tour != null) Positioned.fill(child: widget.tour!),
              ],
            ),
    );
  }
}

/// Tekli modlarda kullanılan basılabilir düğme (ana ekrandaki gibi).
class ModeButton extends StatefulWidget {
  const ModeButton({super.key, required this.label, required this.onTap, this.primary = false, this.icon});
  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final IconData? icon;

  @override
  State<ModeButton> createState() => _ModeButtonState();
}

class _ModeButtonState extends State<ModeButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final p = appPalette.value.play;
    final on = widget.onTap != null;
    final top = widget.primary ? p[0] : const Color(0xFF3A3A44);
    final bottom = widget.primary ? p[1] : const Color(0xFF26262E);
    final edge = widget.primary ? p[2] : const Color(0xFF15151A);
    final fg = widget.primary ? p[4] : Colors.white;
    const depth = 4.0;
    final d = _down ? 1.0 : depth;
    return Opacity(
      opacity: on ? 1 : 0.4,
      child: GestureDetector(
        onTapDown: on ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 70),
          margin: EdgeInsets.only(top: depth - d),
          padding: EdgeInsets.only(bottom: d),
          decoration: BoxDecoration(
            color: edge,
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 10, offset: Offset(0, 6))],
          ),
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 22),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, bottom]),
              border: Border.all(color: const Color(0x33FFFFFF)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon != null) ...[
                  PixelIcon(widget.icon!, size: 18, color: widget.primary ? fg : EmuColors.gold),
                  const SizedBox(width: 8),
                ],
                Text(
                  widget.label,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: 0.8, color: fg),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
