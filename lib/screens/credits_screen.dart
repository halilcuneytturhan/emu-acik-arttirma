import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/catalog.dart';

/// Kapak görsellerinin kaynak, yazar ve lisans kayıtları.
class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key, required this.catalog});
  final Catalog catalog;

  @override
  Widget build(BuildContext context) {
    final withCover = catalog.categories.where((c) => c.cover != null).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Görsel kaynakları')),
      body: withCover.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Bu sürümde lisanslı kapak fotoğrafı bulunmuyor; kapaklar metin tabanlıdır.',
                    textAlign: TextAlign.center, style: TextStyle(color: EmuColors.grey)),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: withCover.length,
              separatorBuilder: (_, _) => const Divider(color: EmuColors.line),
              itemBuilder: (_, i) {
                final c = withCover[i];
                final cr = c.cover!;
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  SelectableText(cr.attribution, style: const TextStyle(color: EmuColors.grey, fontSize: 13)),
                  SelectableText(cr.source, style: const TextStyle(color: EmuColors.bordoSheen, fontSize: 12)),
                ]);
              },
            ),
    );
  }
}
