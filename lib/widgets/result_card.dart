import '../app/fonts.dart';
import '../l10n/lang.dart';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'sprites.dart';

import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../app/theme.dart';
import '../game/evaluator.dart';
import '../game/session.dart';
import 'common.dart';
import 'toast.dart';

/// Maç sonucunu paylaşılabilir bir görsel kart olarak önizler ve paylaşır.
Future<void> showResultCard(BuildContext context, AuctionSession s, Verdict v) => showDialog<void>(
  context: context,
  builder: (_) => _ResultCardDialog(session: s, verdict: v),
);

class _ResultCardDialog extends StatefulWidget {
  const _ResultCardDialog({required this.session, required this.verdict});
  final AuctionSession session;
  final Verdict verdict;

  @override
  State<_ResultCardDialog> createState() => _ResultCardDialogState();
}

class _ResultCardDialogState extends State<_ResultCardDialog> {
  final _key = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    setState(() => _busy = true);
    // iPad paylaşım penceresinin konumu (beklemeden önce alınır).
    final box = context.findRenderObject() as RenderBox?;
    try {
      final boundary = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError(L('görsel üretilemedi'));
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(data.buffer.asUint8List(), mimeType: 'image/png', name: 'emu-acik-artirma-sonuc.png')],
          text: Lf('{0} maçının sonucu — Emu Açık Artırma', {'0': widget.session.category.title}),
          sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(emuSnack(L('Görsel paylaşılamadı. Tekrar dene.')));
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    insetPadding: const EdgeInsets.all(18),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SingleChildScrollView(
            child: RepaintBoundary(
              key: _key,
              child: ResultCard(session: widget.session, verdict: widget.verdict),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
                child: Text(L('Kapat')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: _busy ? null : _share,
                icon: const PixelIcon(Icons.ios_share_rounded, size: 18),
                label: Text(L('Paylaş')),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Paylaşılan kartın kendisi: kategori, kazanan, puan sıralaması ve kadrolar.
class ResultCard extends StatelessWidget {
  const ResultCard({super.key, required this.session, required this.verdict});
  final AuctionSession session;
  final Verdict verdict;

  @override
  Widget build(BuildContext context) {
    final seats = session.seats;
    final teams = [...verdict.teams]..sort((a, b) => b.total.compareTo(a.total));
    final names = verdict.winners.map((i) => seats[i].name).join(L(' ve '));
    return Container(
      width: 360,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      decoration: BoxDecoration(gradient: EmuColors.bordoGradient, borderRadius: BorderRadius.circular(26)),
      child: DefaultTextStyle(
        style: TextStyle(color: EmuColors.ink, fontFamily: AppFonts.family),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const EmuLogo(size: 40),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Image.asset(
                        'assets/branding/logo_word.webp',
                        height: 17,
                        filterQuality: FilterQuality.medium,
                        semanticLabel: L('Açık Artırma'),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        session.category.title,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                        maxLines: 2,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const PixelIcon(Icons.emoji_events_rounded, color: EmuColors.gold, size: 30),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    verdict.isDraw ? 'Berabere: $names' : 'Kazanan: $names',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, height: 1.15),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            for (final t in teams) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(16),
                  border: verdict.winners.contains(t.team) ? Border.all(color: EmuColors.gold, width: 1.5) : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        PlayerBadge(seat: seats[t.team], size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            seats[t.team].name,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          t.total.toStringAsFixed(1),
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: EmuColors.gold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      session.picks(t.team).map((i) => i.name).join(' · '),
                      style: TextStyle(fontSize: 12.5, height: 1.35, color: EmuColors.bordoSheen),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 4),
            Center(
              child: Text(
                L('Sen de kadronu kur: Emu Açık Artırma'),
                style: TextStyle(color: EmuColors.bordoSheen, fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
