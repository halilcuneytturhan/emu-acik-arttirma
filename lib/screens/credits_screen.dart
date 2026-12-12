import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/catalog.dart';
import '../core/models.dart';

/// Kapak ve ürün görsellerinin kaynak, yazar ve lisans kayıtları.
class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key, required this.catalog});
  final Catalog catalog;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, ImageCredit)>[
      for (final c in catalog.categories)
        if (c.cover != null) ('${c.title} · kapak', c.cover!),
      for (final c in catalog.categories)
        for (final it in c.items)
          if (it.image != null && it.image!.source.isNotEmpty) ('${it.name} · ${c.coverTitle}', it.image!),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(L('Görsel kaynakları'))),
      body: rows.isEmpty
          ? Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  L('Bu sürümde lisanslı fotoğraf bulunmuyor; kapaklar metin tabanlıdır.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: EmuColors.grey),
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: rows.length,
              separatorBuilder: (_, _) => Divider(color: EmuColors.line),
              itemBuilder: (_, i) {
                final (title, cr) = rows[i];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    SelectableText(cr.attribution, style: TextStyle(color: EmuColors.grey, fontSize: 13)),
                    SelectableText(cr.source, style: TextStyle(color: EmuColors.bordoSheen, fontSize: 12)),
                  ],
                );
              },
            ),
    );
  }
}
