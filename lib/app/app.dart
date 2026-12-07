import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/catalog.dart';
import '../legal/legal_screens.dart';
import '../screens/setup_screen.dart';
import '../screens/intro_screen.dart';
import 'theme.dart';
import '../streamer/overlay.dart';

/// Uygulama gezgini (yayıncı katmanı diyalogları için).
final appNavigatorKey = GlobalKey<NavigatorState>();

class EmuApp extends StatelessWidget {
  const EmuApp({super.key, this.skipIntro = false, this.catalog});

  /// Widget testlerinde açılışı atlamak için.
  final bool skipIntro;
  final Catalog? catalog;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<AppPalette>(
        valueListenable: appPalette,
        builder: (context, _, _) => _PaletteRefresh(
          child: MaterialApp(
        title: 'Emu Açık Artırma',
        navigatorKey: appNavigatorKey,
        builder: (context, child) => StreamerOverlay(navigatorKey: appNavigatorKey, child: child ?? const SizedBox()),
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: const Locale('tr', 'TR'),
        supportedLocales: const [Locale('tr', 'TR')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: AppGate(skipIntro: skipIntro, catalog: catalog),
          ),
        ),
      );
}

/// Palet değişince açık tüm ekranlar (sabit widget'lar dahil) yeni
/// renklerle yeniden çizilir; ekran durumu ve gezinme korunur.
class _PaletteRefresh extends StatefulWidget {
  const _PaletteRefresh({required this.child});
  final Widget child;
  @override
  State<_PaletteRefresh> createState() => _PaletteRefreshState();
}

class _PaletteRefreshState extends State<_PaletteRefresh> {
  String _id = appPalette.value.id;

  @override
  Widget build(BuildContext context) {
    if (_id != appPalette.value.id) {
      _id = appPalette.value.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        void rebuild(Element e) {
          e.markNeedsBuild();
          e.visitChildren(rebuild);
        }
        (context as Element).visitChildren(rebuild);
      });
    }
    return widget.child;
  }
}

/// Açılış animasyonu -> ana menü. Katalog açılış sırasında yüklenir.
class AppGate extends StatefulWidget {
  const AppGate({super.key, this.skipIntro = false, this.catalog, this.skipLegal = false});
  final bool skipIntro;

  /// Widget testlerinde yasal onay ekranını atlamak için.
  final bool skipLegal;
  final Catalog? catalog;

  @override
  State<AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<AppGate> {
  late bool _introDone = widget.skipIntro;
  late bool _legalOk = widget.skipLegal || widget.skipIntro || legalAccepted();
  Catalog? _catalog;

  @override
  void initState() {
    super.initState();
    _catalog = widget.catalog;
    if (_catalog == null && widget.skipIntro) _load();
  }

  Future<void> _load() async {
    final c = await Catalog.load();
    if (mounted) setState(() => _catalog = c);
  }

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (!_introDone) {
      child = IntroScreen(
        key: const ValueKey('intro'),
        warmUp: () async {
          _catalog ??= await Catalog.load();
        },
        onFinished: () => setState(() => _introDone = true),
      );
    } else if (!_legalOk) {
      child = LegalConsentScreen(key: const ValueKey('legal'), onAccepted: () => setState(() => _legalOk = true));
    } else if (_catalog == null) {
      child = ColoredBox(key: const ValueKey('wait'), color: IntroScreen.background);
    } else {
      child = SetupScreen(key: const ValueKey('setup'), catalog: _catalog!);
    }
    return AnimatedSwitcher(duration: const Duration(milliseconds: 450), child: child);
  }
}
