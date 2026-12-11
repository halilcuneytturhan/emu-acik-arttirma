import '../l10n/lang.dart';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../app/theme.dart';
import '../creator/app_qr.dart';
import '../widgets/common.dart';
import '../widgets/sprites.dart';
import 'mode_scaffold.dart';
import '../widgets/toast.dart';

/// Sonucu dikey (9:16) görsel kart olarak önizler ve resim olarak paylaşır;
/// resim paylaşıldığı için telefonun paylaş listesinde TikTok, Instagram,
/// WhatsApp gibi uygulamalar çıkar.
Future<void> showShareCard(
  BuildContext context, {
  required String title,
  required String subtitle,
  required Widget body,
  required String caption,
}) => showDialog<void>(
  context: context,
  builder: (_) => _ShareDialog(title: title, subtitle: subtitle, body: body, caption: caption),
);

class _ShareDialog extends StatefulWidget {
  const _ShareDialog({required this.title, required this.subtitle, required this.body, required this.caption});
  final String title, subtitle, caption;
  final Widget body;

  @override
  State<_ShareDialog> createState() => _ShareDialogState();
}

class _ShareDialogState extends State<_ShareDialog> {
  final _key = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    setState(() => _busy = true);
    final box = context.findRenderObject() as RenderBox?;
    try {
      final boundary = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 4);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError(L('görsel üretilemedi'));
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(data.buffer.asUint8List(), mimeType: 'image/png', name: 'emu-acik-artirma.png')],
          text: widget.caption,
          sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(emuSnack(L('Görsel paylaşılamadı. Tekrar dene.')));
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: AspectRatio(
            aspectRatio: 9 / 16,
            child: RepaintBoundary(
              key: _key,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: TexturedSurface(
                  theme: homeTheme,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          widget.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.subtitle,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: EmuColors.gold),
                        ),
                        const SizedBox(height: 12),
                        Expanded(child: widget.body),
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const EmuLogo(size: 30),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                L('Emu Açık Artırma'),
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white),
                              ),
                            ),
                            const AppQr(size: 48),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: ModeButton(label: L('KAPAT'), onTap: _busy ? null : () => Navigator.of(context).pop()),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ModeButton(
                primary: true,
                icon: Icons.ios_share_rounded,
                label: L('PAYLAŞ'),
                onTap: _busy ? null : _share,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PixelIcon(Icons.info_outline_rounded, size: 13, color: Color(0xB3FFFFFF)),
            SizedBox(width: 6),
            Text(
              L('Telefonunun paylaş listesinden istediğin yere gönder'),
              style: TextStyle(fontSize: 11.5, color: Color(0xB3FFFFFF), fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ],
    ),
  );
}
