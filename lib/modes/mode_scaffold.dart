import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../creator/creator_layout.dart';
import '../widgets/sprites.dart';

/// Tekli modların ortak iskeleti. Çekim modu açıksa zemin saydamdır ve
/// ekran kameranın üstüne çizilir; kapalıysa uygulamanın zemini kullanılır.
class ModeScaffold extends StatefulWidget {
  const ModeScaffold({super.key, required this.title, required this.child, this.trailing});
  final String title;
  final Widget child;
  final Widget? trailing;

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
    return Scaffold(
      backgroundColor: cam ? Colors.transparent : EmuColors.page,
      body: Column(
        children: [
          SizedBox(height: top + (cam ? 56 : 8)),
          SizedBox(
            height: 48,
            child: Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const PixelIcon(Icons.arrow_back_rounded, size: 22, color: Colors.white),
                ),
                Expanded(
                  child: Text(
                    widget.title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                      shadows: [Shadow(color: Colors.black, blurRadius: 6)],
                    ),
                  ),
                ),
                SizedBox(width: 48, child: widget.trailing),
              ],
            ),
          ),
          Expanded(child: widget.child),
        ],
      ),
    );
  }
}
