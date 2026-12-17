import 'pixel_dialog.dart';
import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/game_setup.dart';
import '../app/theme.dart';
import '../core/nickname.dart';
import '../core/wallet.dart';
import 'character_avatar.dart';

/// Oyuncunun tek adı: online takma ad, yoksa bot maçındaki ad.
String playerDisplayName() {
  final n = AppSettings.instance.nickname.trim();
  return n.isNotEmpty ? n : GameSetup.instance.myName.trim();
}

/// Adı düzenleme penceresi. Kaydedilen ad botlu, aynı telefon (1. oyuncu)
/// ve online maçlarda kullanılır. Kaydedilirse yeni adı döndürür.
Future<String?> showNameSheet(BuildContext context) => showPixelSheet<String>(
  context: context,
  isScrollControlled: true,
  backgroundColor: EmuColors.panel,
  showDragHandle: true,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
  builder: (_) => const _NameSheet(),
);

class _NameSheet extends StatefulWidget {
  const _NameSheet();
  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  late final _c = TextEditingController(text: playerDisplayName());
  String? _error;

  @override
  void initState() {
    super.initState();
    _c.addListener(() => setState(() => _error = null));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _save() {
    final v = _c.text.trim();
    final p = nicknameProblem(v);
    if (p != null) {
      setState(() => _error = p);
      return;
    }
    final g = GameSetup.instance;
    g.nickname = v;
    g.myName = v;
    g.setHumanName(0, v);
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    final me = characterById(Wallet.instance.selected) ?? characters.first;
    final len = _c.text.trim().runes.length;
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 0, 22, 18 + MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: EmuColors.gold.withValues(alpha: 0.8), width: 2),
                ),
                child: CharacterAvatar(me, size: 72),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              L('Oyuncu adın'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Text(
              L('Maçlarda, sonuç ekranında ve online odalarda bu ad görünür.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: EmuColors.grey, fontSize: 13.5),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _c,
              autofocus: true,
              maxLength: 16,
              textAlign: TextAlign.center,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.words,
              onSubmitted: (_) => _save(),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              decoration: InputDecoration(
                hintText: L('Örn. Kaptan'),
                counterText: '',
                errorText: _error,
                filled: true,
                fillColor: const Color(0x22000000),
                contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0x33FFFFFF)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: EmuColors.gold, width: 2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6, right: 4),
              child: Text(
                '$len/16',
                textAlign: TextAlign.right,
                style: TextStyle(color: EmuColors.grey, fontSize: 12),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 52,
              child: PxFilledButton(
                onPressed: len == 0 ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: EmuColors.gold,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: Text(L('Kaydet'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
