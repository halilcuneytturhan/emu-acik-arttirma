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
  BoxConstraints? constraints,
  Color? backgroundColor,
  ShapeBorder? shape,
}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      enableDrag: enableDrag,
      backgroundColor: Colors.transparent,
      elevation: 0,
      constraints: constraints,
      builder: (ctx) => PixelSheetFrame(handle: showDragHandle, child: Builder(builder: builder)),
    );

class PixelSheetFrame extends StatelessWidget {
  const PixelSheetFrame({super.key, required this.child, this.handle = true});
  final Widget child;
  final bool handle;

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
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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
          ),
        ),
      ),
    );
  }
}
