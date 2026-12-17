import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../core/outfit.dart';
import '../core/wallet.dart';
import '../l10n/lang.dart';
import '../widgets/character_avatar.dart';
import '../widgets/pixel_dialog.dart';
import 'wardrobe_screen.dart';

/// Kendi karakterini yap: gövde ve karın rengi, kulak, göz biçimi, göz rengi.
/// Sonuç bir kimliğe yazılır (ör. ozel_ff7f6b_ffe1da_cat_2_1) ve seçili
/// karakter olur; sunucuya giden kimlikten diğer oyuncular da aynısını çizer.
class CharacterCreatorScreen extends StatefulWidget {
  const CharacterCreatorScreen({super.key});

  @override
  State<CharacterCreatorScreen> createState() => _CharacterCreatorScreenState();
}

const _bodies = [
  0xFFF6F1E7, 0xFFE0A15E, 0xFF9AA0AE, 0xFFFFD447, 0xFF6CCB6F, 0xFFEF7B3D, 0xFF8BE0D4, 0xFF7C6CF0,
  0xFF2E2A4F, 0xFFFFB3CF, 0xFFE8434F, 0xFF8EC5FF, 0xFF2BB3D9, 0xFF3E9C6E, 0xFF27407A, 0xFF5E6472,
  0xFF1E1E26, 0xFFC0283D, 0xFFA8C97A, 0xFFF2C14E,
];
const _bellies = [0xFFFFFFFF, 0xFFFFF0C2, 0xFFFFE2C8, 0xFFFFD2D6, 0xFFD9D3FF, 0xFFC9F2B5, 0xFFD3F3FB, 0xFFE4E6EC];

class _CharacterCreatorScreenState extends State<CharacterCreatorScreen> {
  late int _body, _belly, _eyes, _iris;
  late String _kind;

  @override
  void initState() {
    super.initState();
    final cur = characterById(Wallet.instance.selected);
    final base = (cur != null && cur.custom) ? cur : null;
    _body = base?.body ?? _bodies[5];
    _belly = base?.belly ?? _bellies[2];
    _kind = base?.kind ?? 'cat';
    _eyes = base?.eyes ?? 0;
    _iris = base == null ? 1 : customIris.indexOf(base.iris ?? customIris[1]).clamp(0, customIris.length - 1);
  }

  String get _id => encodeCustom(body: _body, belly: _belly, kind: _kind, eyes: _eyes, iris: _iris);
  EmuCharacter get _char => characterById(_id)!;

  static String _kindName(String k) => switch (k) {
    'bunny' => L('Tavşan'),
    'bear' => L('Ayı'),
    'cat' => L('Kedi'),
    'frog' => L('Kurbağa'),
    'chick' => L('Civciv'),
    'alien' => L('Uzaylı'),
    _ => L('Robot'),
  };

  static const _eyeNames = ['Normal', 'Mutlu', 'İri', 'Uykulu', 'Yıldız'];

  void _save() {
    Wallet.instance.selected = _id;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(L('Karakterin kaydedildi ve seçildi'))));
    Navigator.of(context).pop();
  }

  Widget _title(String t) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
    child: Text(t, style: const TextStyle(fontSize: 15, color: EmuColors.gold)),
  );

  Widget _swatches(List<int> cols, int sel, ValueChanged<int> on) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final c in cols)
          Semantics(
            button: true,
            selected: c == sel,
            child: GestureDetector(
              onTap: () {
                AppSettings.instance.tap();
                setState(() => on(c));
              },
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Color(c),
                  shape: BoxShape.circle,
                  border: Border.all(color: c == sel ? EmuColors.gold : const Color(0x55FFFFFF), width: c == sel ? 4 : 2),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  /// Yatay seçenekler: her biri kendi küçük önizlemesiyle.
  Widget _options(int n, bool Function(int) sel, EmuCharacter Function(int) preview, String Function(int) label, ValueChanged<int> on) => SizedBox(
    height: 108,
    child: ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      scrollDirection: Axis.horizontal,
      itemCount: n,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, i) => GestureDetector(
        onTap: () {
          AppSettings.instance.tap();
          setState(() => on(i));
        },
        child: Container(
          width: 82,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0x22FFFFFF),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: sel(i) ? EmuColors.gold : const Color(0x33FFFFFF), width: sel(i) ? 3 : 1.5),
          ),
          child: Column(
            children: [
              Expanded(child: FittedBox(child: CharacterAvatar(preview(i), size: 70, animate: false, aura: false))),
              Text(label(i), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
            ],
          ),
        ),
      ),
    ),
  );

  EmuCharacter _with({String? kind, int? eyes}) =>
      characterById(encodeCustom(body: _body, belly: _belly, kind: kind ?? _kind, eyes: eyes ?? _eyes, iris: _iris))!;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Wallet.instance,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: Text(L('Karakterini yap'))),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 4),
            CharacterAvatar(_char, size: 170, outfit: Outfit.mine),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 12),
                children: [
                  _title(L('Gövde rengi')),
                  _swatches(_bodies, _body, (c) => _body = c),
                  _title(L('Karın rengi')),
                  _swatches(_bellies, _belly, (c) => _belly = c),
                  _title(L('Kulak')),
                  _options(customKinds.length, (i) => customKinds[i] == _kind, (i) => _with(kind: customKinds[i]),
                      (i) => _kindName(customKinds[i]), (i) => _kind = customKinds[i]),
                  _title(L('Göz')),
                  _options(_eyeNames.length, (i) => i == _eyes, (i) => _with(eyes: i), (i) => L(_eyeNames[i]), (i) => _eyes = i),
                  _title(L('Göz rengi')),
                  _swatches(customIris, customIris[_iris], (c) => _iris = customIris.indexOf(c)),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: PxOutlinedButton.icon(
                      onPressed: () async {
                        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WardrobeScreen()));
                        if (mounted) setState(() {});
                      },
                      icon: const Icon(Icons.checkroom_rounded, size: 18),
                      label: Text(L('Aksesuar seç (şapka, saat, kolye…)')),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: SizedBox(width: double.infinity, child: PxFilledButton(onPressed: _save, child: Text(L('Kaydet ve seç')))),
            ),
          ],
        ),
      ),
    ),
  );
}
