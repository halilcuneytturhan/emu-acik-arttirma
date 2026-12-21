import 'package:flutter/material.dart';

import 'game_tutorial.dart';
import 'pixel_text.dart';
import 'sprites.dart';

/// Uygulamanın bütün uyarı/onay pencereleri ve alt sayfaları için emote tarzı
/// piksel çerçeve. Material'in yuvarlak gri pencereleri yerine kullanılır.
const _fill = Color(0xF2161320);
const _gold = Color(0xFFEFC64A);
const _u = 3.0;

/// Eylem düğmesini piksel düğmeye çevirir. Yazılı TextButton / FilledButton /
/// ElevatedButton / OutlinedButton desteklenir; başka bir şeyse olduğu gibi kalır.
Widget _pixelAction(Widget w, {required bool primary}) {
  VoidCallback? onTap;
  Widget? child;
  var filled = false;
  if (w is TextButton) {
    onTap = w.onPressed;
    child = w.child;
  } else if (w is FilledButton) {
    onTap = w.onPressed;
    child = w.child;
    filled = true;
  } else if (w is ElevatedButton) {
    onTap = w.onPressed;
    child = w.child;
    filled = true;
  } else if (w is OutlinedButton) {
    onTap = w.onPressed;
    child = w.child;
  }
  if (child is! Text || child.data == null) return w;
  final gold = filled || primary;
  final label = child.data!;
  return Opacity(
    opacity: onTap == null ? 0.45 : 1,
    child: PixelButton(
      label: label.toUpperCase(),
      onTap: onTap ?? () {},
      ramp: gold ? rampGold : rampSteel,
      height: 44,
      fontSize: label.length > 12 ? 13 : 15,
    ),
  );
}

List<Widget> _pixelActions(List<Widget> actions) => [
  for (var i = 0; i < actions.length; i++) _pixelAction(actions[i], primary: i == actions.length - 1 && actions.length > 1),
];

/// Emote tarzı uyarı penceresi: AlertDialog ile aynı alanlar.
class PixelAlertDialog extends StatelessWidget {
  const PixelAlertDialog({super.key, this.title, this.content, this.actions, this.backgroundColor, this.scrollable = false});
  final Widget? title;
  final Widget? content;
  final List<Widget>? actions;
  final Color? backgroundColor; // Uyumluluk için; çerçeve hep emote renginde.
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final acts = _pixelActions(actions ?? const []);
    Widget body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(
            padding: EdgeInsets.only(right: 4, bottom: content != null ? 12 : 4),
            child: DefaultTextStyle.merge(
              style: TextStyle(fontFamily: pixelFont, fontSize: 20, letterSpacing: 1.5, color: _gold, fontWeight: FontWeight.w600, height: 1.15, shadows: const [Shadow(color: Color(0xFF5E3F06), offset: Offset(2, 2))]),
              child: title!,
            ),
          ),
        if (content != null)
          Flexible(
            child: SingleChildScrollView(
              child: DefaultTextStyle.merge(
                style: const TextStyle(fontSize: 14.5, height: 1.4, color: Color(0xE6FFFFFF), fontWeight: FontWeight.w600),
                child: content!,
              ),
            ),
          ),
        if (acts.isNotEmpty) ...[
          const SizedBox(height: 18),
          if (acts.length <= 2)
            Row(children: [
              for (var i = 0; i < acts.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: acts[i]),
              ],
            ])
          else
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < acts.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                acts[i],
              ],
            ]),
        ],
      ],
    );
    return PixelDialogFrame(child: body);
  }
}

/// SimpleDialog yerine: başlık + seçenek listesi.
class PixelSimpleDialog extends StatelessWidget {
  const PixelSimpleDialog({super.key, this.title, this.children = const []});
  final Widget? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => PixelAlertDialog(
    title: title,
    content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );
}

/// Ekranın ortasında, piksel çerçeveli pencere gövdesi.
class PixelDialogFrame extends StatelessWidget {
  const PixelDialogFrame({super.key, required this.child, this.maxWidth = 360});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: CustomPaint(
        painter: PixelPanelPainter(_u, _fill, rampGold),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
          child: Material(type: MaterialType.transparency, child: child),
        ),
      ),
    ),
  );
}

/// showModalBottomSheet yerine: içerik emote tarzı piksel panelin içinde açılır.
/// Eski çağrılardaki arka plan/şekil/tutamaç ayarları kabul edilir ama
/// görünüm hep piksel çerçevedir.
Future<T?> showPixelSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool enableDrag = true,
  bool showDragHandle = false,
  bool showClose = false,
  BoxConstraints? constraints,
  Color? backgroundColor,
  ShapeBorder? shape,
}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      // Uzun sayfa dinamik adanın / çentiğin ve saatin altına girmesin.
      useSafeArea: true,
      enableDrag: enableDrag,
      backgroundColor: Colors.transparent,
      elevation: 0,
      constraints: constraints,
      // İçerik kendi katmanında: sayfa kayarken her karede yeniden çizilmez.
      builder: (ctx) => PixelSheetFrame(handle: showDragHandle, close: showClose, child: RepaintBoundary(child: Builder(builder: builder))),
    );

class PixelSheetFrame extends StatelessWidget {
  const PixelSheetFrame({super.key, required this.child, this.handle = true, this.close = false});
  final Widget child;
  final bool handle;

  /// Sağ üstte çarpı (içerik kaysa da yerinde durur).
  final bool close;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(6, 0, 6, bottom > 0 ? 2 : 6),
      child: CustomPaint(
        painter: PixelPanelPainter(4, _fill, rampGold),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4 * 3, 4 * 3, 4 * 3, 4 * 3),
          child: Material(
            type: MaterialType.transparency,
            child: Stack(children: [Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (handle) Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 2, bottom: 10),
                  width: 42,
                  height: 6,
                  decoration: const BoxDecoration(color: Color(0xFF9A6C0E), boxShadow: [BoxShadow(color: Color(0xFF5E3F06), offset: Offset(0, 3))]),
                ),
              ),
              Flexible(child: child),
            ]),
              if (close) const Positioned(top: 0, right: 0, child: PixelCloseButton()),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Renkten 6 tonluk piksel rampası (koyu → açık), PixelPanelPainter için.
List<Color> _rampOf(Color c) {
  final h = HSLColor.fromColor(c.withValues(alpha: 1));
  Color l(double v) => h.withLightness(v.clamp(0.0, 1.0)).toColor();
  final b = h.lightness;
  return [l(b * 0.35), l(b * 0.6), l(b * 0.85), c.withValues(alpha: 1), l(b + (1 - b) * 0.45), l(b + (1 - b) * 0.85)];
}

Color? _styleColor(WidgetStateProperty<Color?>? p) => p?.resolve(<WidgetState>{});

/// Alt sayfalardaki Material düğmelerin emote tarzı piksel karşılığı. Aynı
/// alanları alır (onPressed, style, child); stilden yalnızca zemin/yazı rengi okunur.
class _PxButton extends StatefulWidget {
  const _PxButton({required this.onPressed, required this.child, this.style, required this.kind, this.onLongPress});
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final Widget child;
  final ButtonStyle? style;
  final int kind; // 0 dolu, 1 çerçeveli, 2 yazı

  @override
  State<_PxButton> createState() => _PxButtonState();
}

class _PxButtonState extends State<_PxButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final bg = _styleColor(widget.style?.backgroundColor);
    final fgStyle = _styleColor(widget.style?.foregroundColor);
    const u = 3.0;
    final List<Color> ramp = switch (widget.kind) {
      0 => bg != null && bg.a > 0.2 ? _rampOf(bg) : rampGold,
      1 => rampSteel,
      _ => rampGold,
    };
    if (widget.kind == 2) {
      // Yazı düğmesi: çerçevesiz, piksel yazıyla altın bağlantı.
      final fg = fgStyle ?? _gold;
      return Opacity(
        opacity: enabled ? 1 : 0.45,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed,
          onLongPress: widget.onLongPress,
          onTapDown: (_) => setState(() => _down = true),
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Center(
                widthFactor: 1,
                child: _label(fg.withValues(alpha: _down ? 0.6 : 1), const Color(0x99000000)),
              ),
            ),
          ),
        ),
      );
    }
    final face = _down ? ramp[2] : ramp[3];
    final lum = face.computeLuminance();
    final fg = fgStyle ?? (lum > 0.45 ? const Color(0xFF2A1E08) : Colors.white);
    final shadow = lum > 0.45 ? ramp[4] : const Color(0x99000000);
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,
        onLongPress: widget.onLongPress,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 46, minWidth: 64),
          child: Stack(alignment: Alignment.center, children: [
            Positioned.fill(
              top: _down ? u * 2 : 0,
              bottom: _down ? 0 : u * 2,
              child: CustomPaint(painter: PixelPanelPainter(u, face, ramp, thin: true)),
            ),
            if (!_down) Positioned(left: u * 2, right: u * 2, bottom: 0, height: u * 2, child: ColoredBox(color: ramp[0])),
            Padding(
              padding: EdgeInsets.fromLTRB(14, 10 + (_down ? u * 2 : 0), 14, 10 + (_down ? 0 : u * 2)),
              child: Center(widthFactor: 1, heightFactor: 1, child: _label(fg, shadow)),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _label(Color fg, Color shadow) => IconTheme.merge(
    data: IconThemeData(color: fg, size: 20),
    child: DefaultTextStyle.merge(
      style: TextStyle(fontFamily: pixelFont, fontWeight: FontWeight.w600, fontSize: 16, letterSpacing: 1.2, color: fg, shadows: [Shadow(color: shadow, offset: const Offset(1, 1))]),
      textAlign: TextAlign.center,
      child: FittedBox(fit: BoxFit.scaleDown, child: widget.child),
    ),
  );
}

Widget _iconLabel(Widget icon, Widget label) => Row(mainAxisSize: MainAxisSize.min, children: [icon, const SizedBox(width: 8), Flexible(child: label)]);

/// FilledButton / ElevatedButton yerine (alt sayfalarda).
class PxFilledButton extends StatelessWidget {
  const PxFilledButton({super.key, required this.onPressed, required this.child, this.style, this.onLongPress});
  PxFilledButton.icon({super.key, required this.onPressed, required Widget icon, required Widget label, this.style, this.onLongPress}) : child = _iconLabel(icon, label);
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final Widget child;
  final ButtonStyle? style;
  @override
  Widget build(BuildContext context) => _PxButton(onPressed: onPressed, onLongPress: onLongPress, style: style, kind: 0, child: child);
}

/// OutlinedButton yerine (alt sayfalarda).
class PxOutlinedButton extends StatelessWidget {
  const PxOutlinedButton({super.key, required this.onPressed, required this.child, this.style, this.onLongPress});
  PxOutlinedButton.icon({super.key, required this.onPressed, required Widget icon, required Widget label, this.style, this.onLongPress}) : child = _iconLabel(icon, label);
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final Widget child;
  final ButtonStyle? style;
  @override
  Widget build(BuildContext context) => _PxButton(onPressed: onPressed, onLongPress: onLongPress, style: style, kind: 1, child: child);
}

/// TextButton yerine (alt sayfalarda).
class PxTextButton extends StatelessWidget {
  const PxTextButton({super.key, required this.onPressed, required this.child, this.style, this.onLongPress});
  PxTextButton.icon({super.key, required this.onPressed, required Widget icon, required Widget label, this.style, this.onLongPress}) : child = _iconLabel(icon, label);
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final Widget child;
  final ButtonStyle? style;
  @override
  Widget build(BuildContext context) => _PxButton(onPressed: onPressed, onLongPress: onLongPress, style: style, kind: 2, child: child);
}
