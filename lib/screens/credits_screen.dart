import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/catalog.dart';
import '../core/models.dart';
import '../legal/legal_config.dart';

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
              itemCount: rows.length + 1,
              separatorBuilder: (_, _) => Divider(color: EmuColors.line),
              itemBuilder: (_, i) {
                if (i == 0) {
                  return SelectableText(
                    '${L('Bir görselin hakkını ihlal ettiğini düşünüyorsan bize yaz, hemen kaldıralım:')} ${LegalConfig.contactEmail}',
                    style: TextStyle(color: EmuColors.grey, fontSize: 13),
                  );
                }
                final (title, cr) = rows[i - 1];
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
