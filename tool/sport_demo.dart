import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/match/match_audio.dart';
import 'package:emu_acik_artirma/sports/sport_core.dart';
import 'package:emu_acik_artirma/sports/sport_view.dart';
import 'package:flutter/material.dart';

/// Yalnızca deneme için: spor mini oyunlarını açık artırmaya girmeden açar.
/// flutter build web -t tool/sport_demo.dart -o build/sport_demo
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.init();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Inter'),
      home: const _Menu(),
    ),
  );
}

const _branch = {
  SportKind.basketball: 'Basketbol',
  SportKind.tennis: 'Tenis',
  SportKind.race: 'Atletizm',
  SportKind.fight: 'Boks',
  SportKind.motor: 'Motor',
  SportKind.archery: 'Okçuluk',
  SportKind.lift: 'Halter',
};

class _Menu extends StatefulWidget {
  const _Menu();
  @override
  State<_Menu> createState() => _MenuState();
}

class _MenuState extends State<_Menu> {
  double me = 6, foe = 6;
  String? last;

  void _open(SportKind k, String branch) {
    final audio = MatchAudio()..start();
    final g = makeSportGame(
      k,
      SportAthlete(name: 'Sen', power: me, color: const Color(0xFFE6B53A)),
      SportAthlete(name: 'Rakip', power: foe, color: const Color(0xFF3B7BEA)),
      branch: branch,
    );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (c) => Scaffold(
          backgroundColor: const Color(0xFF07080A),
          body: SafeArea(
            child: DefaultTextStyle(
              style: const TextStyle(color: Colors.white),
              child: SportGameView(
                game: g,
                audio: audio,
                title: branch,
                onDone: (w) {
                  audio.dispose();
                  final (a, b) = g.score;
                  setState(() => last = '$branch: ${w == 0 ? 'KAZANDIN' : 'KAYBETTİN'} ($a - $b)');
                  Navigator.of(c).pop();
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF07080A),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('SPOR MİNİ OYUNLARI · DENEME', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFFFFE15A))),
          const SizedBox(height: 4),
          const Text('Kart gücünü ayarla, bir oyuna dokun.', style: TextStyle(color: Colors.white70)),
          if (last != null) ...[
            const SizedBox(height: 10),
            Text(last!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          ],
          const SizedBox(height: 10),
          Text('Senin gücün: ${me.toStringAsFixed(0)}'),
          Slider(value: me, min: 1, max: 10, divisions: 9, onChanged: (v) => setState(() => me = v)),
          Text('Rakibin gücü: ${foe.toStringAsFixed(0)}'),
          Slider(value: foe, min: 1, max: 10, divisions: 9, onChanged: (v) => setState(() => foe = v)),
          const SizedBox(height: 8),
          for (final e in [..._branch.entries, const MapEntry(SportKind.race, 'Yüzme')])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SizedBox(
                height: 64,
                child: SportPixelButton(
                  label: e.value.toUpperCase(),
                  color: const Color(0xFF2F6BD1),
                  icon: '',
                  height: 64,
                  onDown: () {},
                  onUp: () => _open(e.key, e.value),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
