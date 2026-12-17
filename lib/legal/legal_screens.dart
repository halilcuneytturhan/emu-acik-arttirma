import '../widgets/pixel_dialog.dart';
import '../l10n/lang.dart';
import '../social/friend_net.dart';
import 'package:flutter/material.dart';

import '../widgets/sprites.dart';

import 'package:flutter/services.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../core/catalog.dart';
import '../online/backend.dart';
import '../social/clan.dart';
import '../screens/credits_screen.dart';
import '../screens/result_screen.dart' show aiJudgeConsentKey;
import '../widgets/common.dart';
import 'legal_config.dart';
import 'legal_document.dart';
import 'legal_texts.dart';
import '../widgets/toast.dart';

/// Yasal onayın cihazda saklandığı anahtar: "sürüm|UTC zamanı".
const _acceptedKey = 'legal.accepted';

bool legalAccepted() =>
    (AppSettings.instance.prefs.getString(_acceptedKey) ?? '').split('|').first == legalTextsVersion;

Future<void> _saveAcceptance() => AppSettings.instance.prefs.setString(
  _acceptedKey,
  '$legalTextsVersion|${DateTime.now().toUtc().toIso8601String()}',
);

/// İlk açılışta (ve metin sürümü değişince) gösterilen onay ekranı.
/// Yasal metinlerin yazısı: piksel değil, normal ve okunaklı (Inter).
const legalTextStyle = TextStyle(fontFamily: 'Inter', fontFamilyFallback: <String>[]);

class LegalConsentScreen extends StatefulWidget {
  const LegalConsentScreen({super.key, required this.onAccepted});
  final VoidCallback onAccepted;

  @override
  State<LegalConsentScreen> createState() => _LegalConsentScreenState();
}

class _LegalConsentScreenState extends State<LegalConsentScreen> {
  bool _checked = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
        children: [
          const Center(child: EmuLogo(size: 88)),
          const SizedBox(height: 22),
          Text(
            L('Hoş geldin!'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 10),
          Text(
            'Oynamaya başlamadan önce kullanım koşullarını ve gizlilik politikasını gözden geçir. '
            'Hesap gerekmez; çevrimdışı modlarda bilgiler yalnızca telefonunda kalır.',
            textAlign: TextAlign.center,
            style: TextStyle(color: EmuColors.grey, height: 1.4).merge(legalTextStyle),
          ),
          const SizedBox(height: 22),
          _DocTile(doc: termsOfUse, label: L('Kullanım Koşulları')),
          const SizedBox(height: 10),
          _DocTile(doc: privacyPolicy, label: L('Gizlilik Politikası ve KVKK Aydınlatma Metni')),
          const SizedBox(height: 18),
          CheckboxListTile(
            value: _checked,
            onChanged: (v) => setState(() => _checked = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            activeColor: EmuColors.gold,
            checkColor: EmuColors.page,
            title: Text(
              L('Kullanım Koşulları\'nı kabul ediyorum; Gizlilik Politikası ve KVKK Aydınlatma Metni\'ni okudum.'),
              style: TextStyle(fontSize: 14, height: 1.35).merge(legalTextStyle),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _checked
                ? () async {
                    await _saveAcceptance();
                    widget.onAccepted();
                  }
                : null,
            child: Text(L('Devam et')),
          ),
        ],
      ),
    ),
  );
}

class _DocTile extends StatelessWidget {
  const _DocTile({required this.doc, required this.label});
  final LegalDocument doc;
  final String label;

  @override
  Widget build(BuildContext context) => Material(
    color: EmuColors.panel,
    borderRadius: BorderRadius.circular(16),
    child: ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      leading: const PixelIcon(Icons.description_outlined, color: EmuColors.gold),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => LegalDocumentScreen.open(context, doc),
    ),
  );
}

/// Yasal metnin uygulama içi tam hâli (internetsiz de açılır).
class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen({super.key, required this.document});
  final LegalDocument document;

  static Future<void> open(BuildContext context, LegalDocument document) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LegalDocumentScreen(document: document)));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(identical(document, privacyPolicy) ? L('Gizlilik') : L('Kullanım Koşulları'))),
    // Yasal metinler okunaklı olsun diye piksel değil, normal yazıyla (Inter).
    body: DefaultTextStyle.merge(style: legalTextStyle, child: ListView(
      padding: EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.paddingOf(context).bottom + 24),
      children: [
        Text(document.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, height: 1.25)),
        const SizedBox(height: 4),
        Text(document.version, style: TextStyle(color: EmuColors.grey, fontSize: 12.5)),
        for (final (title, body) in document.sections) ...[
          const SizedBox(height: 18),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 6),
          for (final para in body.split('\n\n')) _Paragraph(text: para),
        ],
      ],
    )),
  );
}

class _Paragraph extends StatelessWidget {
  const _Paragraph({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final bullet = text.startsWith('• ');
    final body = Text(bullet ? text.substring(2) : text, style: const TextStyle(height: 1.45, fontSize: 14.5));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: bullet
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 8, right: 10),
                  child: Icon(Icons.circle, size: 6, color: EmuColors.gold),
                ),
                Expanded(child: body),
              ],
            )
          : body,
    );
  }
}

/// Hakkında: yasal metinler, görsel kaynakları, lisanslar, iletişim ve veri silme.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key, required this.catalog});
  final Catalog catalog;

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, String title, VoidCallback onTap, {String? subtitle, Color? color}) => ListTile(
      leading: PixelIcon(icon, color: color ?? EmuColors.gold),
      title: Text(
        title,
        style: TextStyle(fontWeight: FontWeight.w700, color: color),
      ),
      subtitle: subtitle == null ? null : Text(subtitle, style: TextStyle(color: EmuColors.grey)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
    return Scaffold(
      appBar: AppBar(title: Text(L('Hakkında'))),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Row(
              children: [
                EmuLogo(size: 52),
                SizedBox(width: 14),
                Expanded(
                  child: Text(
                    L('Emu Açık Artırma\nSürüm 1.0'),
                    style: TextStyle(fontWeight: FontWeight.w800, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
          tile(Icons.gavel_rounded, L('Kullanım Koşulları'), () => LegalDocumentScreen.open(context, termsOfUse)),
          tile(
            Icons.privacy_tip_outlined,
            L('Gizlilik Politikası ve KVKK'),
            () => LegalDocumentScreen.open(context, privacyPolicy),
          ),
          tile(
            Icons.photo_library_outlined,
            L('Görsel kaynakları'),
            () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CreditsScreen(catalog: catalog))),
          ),
          tile(
            Icons.article_outlined,
            L('Lisanslar'),
            () => Navigator.of(context).push(MaterialPageRoute<void>(
              // Lisans metinleri de normal yazıyla.
              builder: (c) => Theme(
                data: Theme.of(c).copyWith(textTheme: Theme.of(c).textTheme.apply(fontFamily: 'Inter')),
                child: LicensePage(applicationName: L('Emu Açık Artırma'), applicationVersion: '1.0'),
              ),
            )),
          ),
          tile(
            Icons.mail_outline_rounded,
            L('İletişim ve bildirim'),
            () => _contact(context),
            subtitle: LegalConfig.contactEmail,
          ),
          if (AppConfig.aiJudge)
            tile(
              Icons.smart_toy_outlined,
              L('Yapay zekâ hakemi'),
              () => _aiConsent(context),
              subtitle: switch (AppSettings.instance.prefs.getBool(aiJudgeConsentKey)) {
                true => L('İzin verildi: kadrolar Gemini/Groq ile değerlendirilir'),
                false => L('Kapalı: sonuç cihazda hesaplanır'),
                null => L('İlk maç sonunda sorulur'),
              },
            ),
          if (AppConfig.onlineConfigured)
            tile(
              Icons.delete_forever_outlined,
              L('Online verilerimi sil'),
              () => _deleteOnline(context),
              subtitle: L('Odalarını, maç kayıtlarını ve anonim kimliğini siler'),
              color: const Color(0xFFFF8A8A),
            ),
        ],
      ),
    );
  }

  Future<void> _aiConsent(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => PixelAlertDialog(
        title: Text(L('Yapay zekâ hakemi'), style: TextStyle(fontWeight: FontWeight.w900)),
        content: Text(
          'İzin verirsen maç sonunda kategori ve kadrolar (isimler, dizilişler) Google Gemini ve '
          'Groq yapay zekâ hizmetlerine gönderilir. Kişisel bilgi gönderilmez. İzin vermezsen '
          'sonuç cihazında hesaplanır.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(L('Kapat'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(L('İzin ver'))),
        ],
      ),
    );
    if (ok == null) return;
    await AppSettings.instance.prefs.setBool(aiJudgeConsentKey, ok);
    if (context.mounted) (context as Element).markNeedsBuild();
  }

  void _contact(BuildContext context) => showDialog<void>(
    context: context,
    builder: (ctx) => PixelAlertDialog(
      title: Text(L('İletişim ve bildirim')),
      content: Text(
        'Soru, öneri, KVKK başvurusu veya uygunsuz bir takma adı bildirmek için e-posta gönderebilirsin:\n\n'
        '${LegalConfig.contactEmail}\n\n'
        'Bildirimde oda kodunu ve takma adı yazman yeterli; en kısa sürede inceleriz. '
        'Online odada oyuncunun yanındaki bayrak simgesiyle de şikâyet edip engelleyebilirsin.',
      ),
      actions: [
        TextButton(
          onPressed: () {
            Clipboard.setData(const ClipboardData(text: LegalConfig.contactEmail));
            Navigator.pop(ctx);
            ScaffoldMessenger.of(context).showSnackBar(emuSnack(L('E-posta adresi kopyalandı.')));
          },
          child: Text(L('Adresi kopyala')),
        ),
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(L('Kapat'))),
      ],
    ),
  );

  Future<void> _deleteOnline(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => PixelAlertDialog(
        title: Text(L('Online verilerini sil')),
        content: Text(
          'Bulunduğun online odalar, bu odalardaki maç kayıtları ve anonim kimliğin sunucudan kalıcı olarak silinir. '
          'Bu işlem geri alınamaz. Çevrimdışı modlar etkilenmez.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(L('Vazgeç'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(L('Sil'), style: TextStyle(color: Color(0xFFFF8A8A))),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Backend.instance.deleteMyData();
      Clan.instance.forgetLocal();
      FriendNet.instance.forgetLocal();
      messenger.showSnackBar(emuSnack(L('Online verilerin silindi.')));
    } catch (_) {
      messenger.showSnackBar(
        emuSnack(L('Silinemedi. İnternet bağlantını kontrol edip tekrar dene ya da bize e-posta gönder.'), error: true),
      );
    }
  }
}
