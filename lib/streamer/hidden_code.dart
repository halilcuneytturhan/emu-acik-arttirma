import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'streamer.dart';

/// Oda kodu: yayıncı modunda yayında görünmesin diye gizlenir; basılı
/// tutunca birkaç saniye görünür.
class HiddenCode extends StatefulWidget {
  const HiddenCode({super.key, required this.code, this.fontSize = 40});
  final String code;
  final double fontSize;
  @override
  State<HiddenCode> createState() => _HiddenCodeState();
}

class _HiddenCodeState extends State<HiddenCode> {
  bool _peek = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Streamer.instance,
        builder: (context, _) {
          final style = TextStyle(
              fontSize: widget.fontSize, letterSpacing: 8, fontWeight: FontWeight.w900, color: EmuColors.gold);
          if (!Streamer.instance.hideCodes) return SelectableText(widget.code, style: style);
          return GestureDetector(
            onLongPressStart: (_) => setState(() => _peek = true),
            onLongPressEnd: (_) => setState(() => _peek = false),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(_peek ? widget.code : '•' * widget.code.length, style: style),
              Text('Yayıncı modu: görmek için basılı tut',
                  style: TextStyle(fontSize: 11, color: EmuColors.grey, fontWeight: FontWeight.w700)),
            ]),
          );
        },
      );
}
