import 'dart:math';

import 'package:flutter/material.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../core/creator_parts.dart';
import '../core/outfit.dart';
import '../core/wallet.dart';
import '../l10n/lang.dart';
import '../widgets/toast.dart';
import '../widgets/character_avatar.dart';
import '../widgets/character_stage.dart';
import '../widgets/pixel_dialog.dart';
import '../widgets/ad_offer.dart' show showGemShort;
import '../widgets/sprites.dart';
import 'wardrobe_screen.dart';

/// Kendi karakterini yap: gövde ve karın rengi, kulak, göz biçimi, göz rengi.
/// Sonuç bir kimliğe yazılır (ör. ozel_ff7f6b_ffe1da_cat_2_1) ve seçili
/// karakter olur; sunucuya giden kimlikten diğer oyuncular da aynısını çizer.
class CharacterCreatorScreen extends StatefulWidget {
  const CharacterCreatorScreen({super.key});

  @override
  State<CharacterCreatorScreen> createState() => _CharacterCreatorScreenState();
}

const _bodies = CreatorParts.bodies, _bellies = CreatorParts.bellies;

class _CharacterCreatorScreenState extends State<CharacterCreatorScreen> {
  late int _body, _belly, _eyes, _iris;
  late String _kind;

  @override
  void initState() {
    super.initState();
    CreatorParts.keep(Wallet.instance.selected);
    final cur = characterById(Wallet.instance.selected);
    final base = (cur != null && cur.custom) ? cur : null;
    _body = base?.body ?? _bodies[3];
    _belly = base?.belly ?? _bellies[1];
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

  /// Kilitli parçalar önce denenir; kaydederken elmasla açılır.
  void _save() {
    final cost = CreatorParts.cost(_id);
    if (!CreatorParts.unlock(_id)) {
      showGemShort(context, cost);
      return;
    }
    Wallet.instance.selected = _id;
    ScaffoldMessenger.of(context).showSnackBar(emuSnack(L('Karakterin kaydedildi ve seçildi')));
    Navigator.of(context).pop();
  }

  /// Kilitli parçanın elmas fiyatı.
  Widget _price(int gems) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
    decoration: BoxDecoration(color: const Color(0xF0100C18), borderRadius: BorderRadius.circular(4), border: Border.all(color: EmuColors.gold, width: 1)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Sprite('gem', size: 10, cells: 16, shadow: false),
        const SizedBox(width: 2),
        Text('$gems', style: const TextStyle(fontSize: 10.5, height: 1.1, fontWeight: FontWeight.w900, color: Colors.white)),
      ],
    ),
  );

  Widget _swatches(List<int> cols, int sel, String Function(int) part, ValueChanged<int> on) => Padding(
    padding: EdgeInsets.zero,
    child: Wrap(
      spacing: 10,
      runSpacing: 12,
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
              child: _badged(CreatorParts.owns(part(c)) ? 0 : CreatorParts.price(part(c)), AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-0.4, -0.5),
                    colors: [Color.lerp(Color(c), Colors.white, 0.35)!, Color(c), Color.lerp(Color(c), Colors.black, 0.25)!],
                    stops: const [0, 0.6, 1],
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(color: c == sel ? EmuColors.gold : const Color(0x44FFFFFF), width: c == sel ? 3.5 : 1.5),
                  boxShadow: c == sel ? const [BoxShadow(color: Color(0x88F2C14E), blurRadius: 10)] : null,
                ),
                child: c == sel
                    ? Icon(Icons.check_rounded, size: 20, color: Color(c).computeLuminance() > 0.5 ? const Color(0xFF1E1A24) : Colors.white)
                    : null,
              )),
            ),
          ),
      ],
    ),
  );

  Widget _badged(int gems, Widget child) => gems == 0
      ? child
      : Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [child, Positioned(bottom: -6, child: _price(gems))],
        );

  /// Yatay seçenekler: her biri kendi küçük önizlemesiyle.
  Widget _options(int n, String Function(int) part, bool Function(int) sel, EmuCharacter Function(int) preview, String Function(int) label, ValueChanged<int> on) =>
      SizedBox(
        height: 108,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: n,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) => GestureDetector(
            onTap: () {
              AppSettings.instance.tap();
              setState(() => on(i));
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 84,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: sel(i) ? const [Color(0xFF4A3A16), Color(0xFF2A2010)] : const [Color(0xFF2C2440), Color(0xFF1C1729)],
                ),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: sel(i) ? EmuColors.gold : const Color(0x33FFFFFF), width: sel(i) ? 2.5 : 1),
                boxShadow: sel(i) ? const [BoxShadow(color: Color(0x66F2C14E), blurRadius: 12)] : null,
              ),
              child: Column(
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(child: FittedBox(child: CharacterAvatar(preview(i), size: 70, animate: false, aura: false))),
                        if (!CreatorParts.owns(part(i))) Positioned(top: 0, right: 0, child: _price(CreatorParts.price(part(i)))),
                      ],
                    ),
                  ),
                  Text(label(i), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                ],
              ),
            ),
          ),
        ),
      );

  EmuCharacter _with({String? kind, int? eyes}) =>
      characterById(encodeCustom(body: _body, belly: _belly, kind: kind ?? _kind, eyes: eyes ?? _eyes, iris: _iris))!;

  void _random() {
    final r = Random();
    setState(() {
      // Yalnız açık parçalardan seçer: zar sürpriz bir fiyat çıkarmaz.
      T pick<T>(Iterable<T> all, String Function(T) part) => (all.where((x) => CreatorParts.owns(part(x))).toList()..shuffle(r)).first;
      _body = pick(_bodies, CreatorParts.body);
      _belly = pick(_bellies, CreatorParts.belly);
      _kind = pick(customKinds, CreatorParts.kind);
      _eyes = pick(Iterable.generate(_eyeNames.length), CreatorParts.eyes);
      _iris = pick(Iterable.generate(customIris.length), CreatorParts.iris);
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Wallet.instance,
    builder: (context, _) => Scaffold(
      backgroundColor: const Color(0xFF100C18),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(L('Karakterini yap')),
        actions: [
          Center(child: Text('💎 ${Wallet.instance.gems}', style: const TextStyle(fontSize: 17, color: EmuColors.gold))),
          IconButton(
            tooltip: L('Rastgele'),
            onPressed: _random,
            icon: const Icon(Icons.casino_rounded, color: EmuColors.gold),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(center: Alignment(0, -0.75), radius: 1.1, colors: [Color(0xFF2E2350), Color(0xFF100C18)]),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              CharacterStage(
                height: 220,
                accent: Color(_body),
                child: CharacterAvatar(_char, size: 170, fps: 60, outfit: Outfit.mine),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 12, top: 4),
                  children: [
                    PremiumPanel(title: L('Gövde rengi'), child: _swatches(_bodies, _body, CreatorParts.body, (c) => _body = c)),
                    PremiumPanel(title: L('Karın rengi'), child: _swatches(_bellies, _belly, CreatorParts.belly, (c) => _belly = c)),
                    PremiumPanel(
                      title: L('Kulak'),
                      child: _options(
                        customKinds.length,
                        (i) => CreatorParts.kind(customKinds[i]),
                        (i) => customKinds[i] == _kind,
                        (i) => _with(kind: customKinds[i]),
                        (i) => _kindName(customKinds[i]),
                        (i) => _kind = customKinds[i],
                      ),
                    ),
                    PremiumPanel(
                      title: L('Göz'),
                      child: _options(_eyeNames.length, CreatorParts.eyes, (i) => i == _eyes, (i) => _with(eyes: i), (i) => L(_eyeNames[i]), (i) => _eyes = i),
                    ),
                    PremiumPanel(
                      title: L('Göz rengi'),
                      child: _swatches(customIris, customIris[_iris], (c) => CreatorParts.iris(customIris.indexOf(c)), (c) => _iris = customIris.indexOf(c)),
                    ),
                    const SizedBox(height: 12),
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
                child: SizedBox(
                  width: double.infinity,
                  child: PxFilledButton(onPressed: _save, child: Text(CreatorParts.cost(_id) == 0 ? L('Kaydet ve seç') : Lf('Kilitleri aç ve seç · 💎 {0}', {'0': CreatorParts.cost(_id)}))),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
