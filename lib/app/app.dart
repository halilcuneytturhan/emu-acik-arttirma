import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/catalog.dart';
import '../legal/legal_screens.dart';
import '../screens/setup_screen.dart';
import '../screens/intro_screen.dart';
import 'theme.dart';

class EmuApp extends StatelessWidget {
  const EmuApp({super.key, this.skipIntro = false, this.catalog});

  /// Widget testlerinde açılışı atlamak için.
  final bool skipIntro;
  final Catalog? catalog;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'EMU Açık Artırma',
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
      );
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
      child = const ColoredBox(key: ValueKey('wait'), color: IntroScreen.background);
    } else {
      child = SetupScreen(key: const ValueKey('setup'), catalog: _catalog!);
    }
    return AnimatedSwitcher(duration: const Duration(milliseconds: 450), child: child);
  }
}
