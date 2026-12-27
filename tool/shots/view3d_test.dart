// 3 boyutlu maç görüntüleri (dikey ve yatay):
//   flutter test tool/shots/view3d_test.dart [--plain-name futbol]
// Çıktı: tool/shots/out/3d_<spor>_<dikey|yatay>.png. SHOT_2D=1 ile 2 boyutlusu.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:emu_acik_artirma/widgets/character_duel.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:emu_acik_artirma/arena/arena_duel.dart';
import 'package:emu_acik_artirma/match/quiz_match.dart';
import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/app/sfx.dart';
import 'package:emu_acik_artirma/core/catalog.dart';
import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/lineup.dart';
import 'package:emu_acik_artirma/match/action_match.dart';
import 'package:emu_acik_artirma/match/archery_match.dart';
import 'package:emu_acik_artirma/match/athlete3d.dart';
import 'package:emu_acik_artirma/match/athletics_match.dart';
import 'package:emu_acik_artirma/match/basketball_match.dart';
import 'package:emu_acik_artirma/match/combat_match.dart';
import 'package:emu_acik_artirma/match/combat_pick.dart';
import 'package:emu_acik_artirma/match/football_match.dart';
import 'package:emu_acik_artirma/match/match_pause.dart';
import 'package:emu_acik_artirma/match/motor_match.dart';
import 'package:emu_acik_artirma/match/swimming_match.dart';
import 'package:emu_acik_artirma/match/tennis_match.dart';
import 'package:emu_acik_artirma/widgets/auction_board.dart';
import 'package:emu_acik_artirma/widgets/game_joystick.dart';
import 'package:emu_acik_artirma/widgets/game_orb.dart';
import 'package:emu_acik_artirma/widgets/joy_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cakisma.dart';

Item _i(String n, [String role = '']) =>
    Item(id: n, categoryId: 'x', name: n, description: role, hint: '', role: role, scores: const {'a': 8, 'b': 7, 'c': 7, 'd': 7});

MatchTeam _team(String name, Color c, List<String> ns, [String role = '']) =>
    MatchTeam(name: name, color: c, formation: Formation.all.first, items: [for (final n in ns) _i(n, role)]);

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({'lang': Platform.environment['DIL'] ?? 'tr'});
    await AppSettings.init();
    Sfx.disabled = true;
    ActionMatchScreen.debugAuto = true;
    JoySettings.view3d = Platform.environment['SHOT_2D'] == null;
    for (final (fam, ws) in [('Inter', [400, 500, 600, 700, 800, 900]), ('Baloo2', [400, 500, 600, 700, 800])]) {
      final l = FontLoader(fam);
      for (final w in ws) {
        l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$fam-$w.ttf').readAsBytesSync())));
      }
      await l.load();
    }
  });

  (MatchTeam, MatchTeam) pair(List<String> a, List<String> b, [String role = '']) =>
      (_team('Sen', const Color(0xFFE6B53A), a, role), _team('Bot', const Color(0xFFD7262E), b, role));

  // Reytingler görünsün diye futbolcular gerçek katalogdan gelir.
  final cat = Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());
  MatchTeam real(String name, Color c, List<String> ids) => MatchTeam(name: name, color: c, formation: Formation.all.first, items: [for (final i in ids) cat.item(i)!]);
  final foot = (
    real('Sen', const Color(0xFFE6B53A), ['superlig_best.victor_osimhen', 'football_legends.ronaldinho', 'world_best.erling_haaland', 'world_best.virgil_van_dijk', 'superlig_legends.rustu_recber']),
    real('Bot', const Color(0xFFD7262E), ['world_best.mohamed_salah', 'superlig_best.lucas_torreira', 'world_best.kevin_de_bruyne', 'football_legends.zinedine_zidane', 'superlig_best.ederson']),
  );
  final boxers = [for (final i in cat.category('boxing_stars')!.items.take(4)) i];
  Widget cards() => Center(
    child: Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final id in ['superlig_best.victor_osimhen', 'superlig_best.ederson', 'football_legends.pele', 'basketball_stars.victor_wembanyama', 'volleyball_stars.melissa_vargas', 'waterpolo_stars.dezso_gyarmati', 'coaches.pep_guardiola', 'national_teams.arjantin', 'boxing_stars.${boxers.first.id.split('.').last}'])
          SizedBox(width: 120, height: 150, child: ProductCard(item: cat.item(id), category: cat.category(id.split('.').first)!, mystery: false)),
      ],
    ),
  );
  final many = pair(['Usain Bolt', 'Carl Lewis', 'Michael Phelps', 'Mo Farah', 'Jesse Owens'], ['Yohan Blake', 'Ian Thorpe', 'Justin Gatlin', 'Tyson Gay', 'Mark Spitz']);
  final cars = pair(['Lewis Hamilton', 'Valentino Rossi', 'Sébastien Loeb', 'Jim Clark', 'Lando Norris'], ['Ayrton Senna', 'Marc Márquez', 'Max Verstappen', 'Bugatti Chiron', 'Charles Leclerc']);
  final bikes = pair(['Toprak Razgatlıoğlu', 'Lando Norris'], ['Valentino Rossi', 'Nico Rosberg']);
  final garage = pair(['Ford Mustang GT', 'Range Rover', 'Volkswagen Beetle', 'BMW M3', 'Mazda MX-5'], ['Bugatti Chiron', 'Jeep Wrangler Rubicon', 'Tesla Model S Plaid', 'Cadillac Eldorado (1959)', 'Audi R8']);
  final beasts = pair(['Çita', 'Aslan', 'Yarış atı', 'Tavşan', 'Fil'], ['Kaplan', 'Tazı', 'Devekuşu', 'Ceylan', 'Ayı']);
  final sea = pair(['Yunus', 'Orka', 'Kılıç balığı', 'Ahtapot'], ['Çekiç başlı köpek balığı', 'Manta vatozu', 'Mavi balina', 'Fok']);
  final sky = pair(['Kartal', 'Albatros', 'Leylek', 'Ejderha'], ['Atmaca', 'Baykuş', 'Yusufçuk', 'Flamingo']);

  final screens = <String, (int, Widget Function())>{
    'kadro': (45, () => FootballMatchScreen(me: foot.$1, rival: foot.$2)),
    'kartlar': (20, cards),
    'sporcusec': (20, () => AthletePickScreen(me: MatchTeam(name: 'Sen', color: Colors.amber, formation: Formation.all.first, items: boxers), rival: foot.$2, play: (a, b) => const SizedBox())),
    'futbol': (170, () => FootballMatchScreen(me: foot.$1, rival: foot.$2)),
    'serbest': (110, () => FootballMatchScreen(me: foot.$1, rival: foot.$2)),
    'serbest_vurus': (128, () => FootballMatchScreen(me: foot.$1, rival: foot.$2)),
    'futbol_baslangic': (25, () => FootballMatchScreen(me: foot.$1, rival: foot.$2)),
    for (final (i, n) in [14, 45, 90, 130].indexed) 'fifa_cikis$i': (n, () => FootballMatchScreen(me: foot.$1, rival: foot.$2)),
    for (final (i, n) in [44, 62, 85, 130, 165, 190].indexed) 'fifa_gol$i': (n, () => FootballMatchScreen(me: foot.$1, rival: foot.$2)),
    'fifa_son': (3400, () => FootballMatchScreen(me: foot.$1, rival: foot.$2)),
    for (final w in ['yagmur', 'kar', 'sade']) 'fifa_$w': (270, () => FootballMatchScreen(me: foot.$1, rival: foot.$2)),
    'futbol_santra': (104, () => FootballMatchScreen(me: foot.$1, rival: foot.$2)),
    'futbol_kosu': (121, () => FootballMatchScreen(me: foot.$1, rival: foot.$2)),
    for (final s in PitchStyle.values) 'saha_${s.name}': (190, () => FootballMatchScreen(me: foot.$1, rival: foot.$2, pitch: s)),
    // Diğer dalların penaltısı: nişan anı ve atış
    for (final p in PitchStyle.values)
      for (final (i, n) in [60, 118].indexed) 'pen_${p.name}$i': (n, () => FootballMatchScreen(me: foot.$1, rival: foot.$2, pitch: p)),
    'penalti': (110, () => FootballMatchScreen(me: foot.$1, rival: foot.$2)),
    'basket': (200, () => BasketballMatchScreen(me: foot.$1, rival: foot.$2)),
    'tenis': (170, () => TennisMatchScreen(me: foot.$1, rival: foot.$2)),
    for (final (i, n) in [100, 150, 175, 200].indexed) 'masa$i': (n, () => TennisMatchScreen(me: foot.$1, rival: foot.$2, table: true)),
    'voleybol': (170, () => TennisMatchScreen(me: foot.$1, rival: foot.$2, volley: true)),
    // MMA yer hamleleri ve maç sonu töreni
    for (final k in ['gnp', 'govde', 'alt', 'choke', 'armbar', 'kimura', 'triangle'])
      'yer_$k': (70, () {
        final p = pair(['Khabib Nurmagomedov'], ['Conor McGregor'], 'mma');
        return CombatMatchScreen(me: p.$1, rival: p.$2);
      }),
    for (final (k, role) in [('boks', ''), ('mma', 'mma'), ('gures', 'güreş'), ('eskrim', 'eskrim')])
      'toren_$k': (4200, () {
        final p = pair(['Joe Frazier'], ['George Foreman'], role);
        return CombatMatchScreen(me: p.$1, rival: p.$2);
      }),
    // Dövüş: maçın farklı anları (giriş, dövüş, raunt arası…)
    // Yazı ekrana gelene kadar oynar, 12 kare sonra çeker (bkz. _until)
    for (final (k, role) in [('boks', ''), ('mma', 'mma'), ('gures', 'güreş'), ('tkd', 'taekwondo')])
      for (final w in ['tekrar', 'kose', 'son'])
        'dvan_${k}_$w': (4200, () {
          final p = pair(['Joe Frazier'], ['George Foreman'], role);
          return CombatMatchScreen(me: p.$1, rival: p.$2);
        }),
    for (final (k, role, n1, n2) in [('boks', '', 'Muhammad Ali', 'Mike Tyson'), ('mma', 'mma', 'Khabib Nurmagomedov', 'Conor McGregor'), ('gures', 'güreş', 'Rıza Kayaalp', 'Aleksandr Karelin'), ('judo', 'judo', 'Teddy Riner', 'Shohei Ono'), ('tkd', 'taekwondo', 'Servet Tazegül', 'Hadi Saei'), ('eskrim', 'eskrim', 'Valentina Vezzali', 'Oh Sang-uk')])
      for (final (i, n) in [30, 150, 190, 230, 270, 310, 350, 400, 460, 1040].indexed)
        'dvs_$k$i': (n, () {
          final p = pair([n1], [n2], role);
          return CombatMatchScreen(me: p.$1, rival: p.$2);
        }),
    for (final (k, role) in [('boks', ''), ('mma', 'mma'), ('gures', 'güreş'), ('judo', 'judo'), ('eskrim', 'eskrim')])
      k: (190, () {
        final p = pair(['Muhammad Ali'], ['Mike Tyson'], role);
        return CombatMatchScreen(me: p.$1, rival: p.$2);
      }),
    for (final s in ActSport.values)
      for (final (i, n) in [215, 470, 640].indexed) 'dal_${s.name}$i': (n, () => ActionMatchScreen(sport: s, me: many.$1, rival: many.$2, seed: 3)),
    // Düello (hayvan, kahraman, dünya) ve bilgi yarışı ekranları.
    for (final (k, c) in [('duello_hayvan', 'fastest_animals'), ('duello_ilk', cat.categories.last.id)])
      k: (120, () {
        final items = cat.category(c)!.items;
        MatchTeam team(String n, Color col, int from) => MatchTeam(name: n, color: col, formation: Formation.all.first, items: [for (var i = 0; i < 5; i++) items[from + i]], arena: true);
        return ArenaDuelScreen(category: cat.category(c)!, me: team('Sen', Colors.amber, 0), rival: team('Bot', Colors.red, 5));
      }),
    'bilgi': (120, () {
      final items = cat.categories.last.items;
      MatchTeam team(String n, Color col, int from) => MatchTeam(name: n, color: col, formation: Formation.all.first, items: [for (var i = 0; i < 5; i++) items[from + i]], arena: true);
      return QuizMatchScreen(category: cat.categories.last, me: team('Sen', Colors.amber, 0), rival: team('Bot', Colors.red, 5));
    }),
    'motor': (230, () => MotorMatchScreen(me: cars.$1, rival: cars.$2, layout: 0)),
    for (final (i, n) in [200, 264, 275, 290].indexed) 'motor_bikegec$i': (n, () => MotorMatchScreen(me: bikes.$1, rival: bikes.$2, layout: 0)),
    'motor_start': (60, () => MotorMatchScreen(me: cars.$1, rival: cars.$2, layout: 0)),
    'motor_sollama': (185, () => MotorMatchScreen(me: cars.$1, rival: cars.$2, layout: 0)),
    'motor_viraj': (250, () => MotorMatchScreen(me: cars.$1, rival: cars.$2, layout: 2)),
    // Geç kalkınca kalabalık yanından geçer: sollama ve viraj yakından görünür.
    for (final (i, n) in [175, 190, 205, 282, 300].indexed) 'motor_gec$i': (n, () => MotorMatchScreen(me: cars.$1, rival: cars.$2, layout: 0)),
    for (final (i, n) in [180, 200, 290].indexed) 'garaj_gec$i': (n, () => MotorMatchScreen(me: garage.$1, rival: garage.$2, layout: 0)),
    'garaj_dur': (190, () => MotorMatchScreen(me: garage.$1, rival: garage.$2, layout: 0)),
    'garaj_start': (60, () => MotorMatchScreen(me: garage.$1, rival: garage.$2, layout: 0)),
    'garaj': (150, () => MotorMatchScreen(me: garage.$1, rival: garage.$2, layout: 2, dirt: true)),
    'yuzme': (260, () => SwimmingMatchScreen(me: many.$1, rival: many.$2)),
    'yuzme_start': (40, () => SwimmingMatchScreen(me: many.$1, rival: many.$2)),
    'deniz': (260, () => SwimmingMatchScreen(me: sea.$1, rival: sea.$2, sea: true)),
    'kurek': (260, () => SwimmingMatchScreen(me: many.$1, rival: many.$2, rowing: true)),
    for (final (k, t) in [('atletizm', RaceTheme.humans), ('bisiklet', RaceTheme.cycling), ('kayak', RaceTheme.ski), ('paten', RaceTheme.skating)])
      k: (240, () => AthleticsMatchScreen(me: many.$1, rival: many.$2, theme: t)),
    'hayvan': (240, () => AthleticsMatchScreen(me: beasts.$1, rival: beasts.$2, theme: RaceTheme.animals)),
    'gokyuzu': (240, () => AthleticsMatchScreen(me: sky.$1, rival: sky.$2, theme: RaceTheme.sky)),
    for (final s in AimSport.values) 'atis_${s.name}': (420, () => ArcheryMatchScreen(me: many.$1, rival: many.$2, sport: s)),
  };

  // CAKISMA=1: resim çekmez; maçı rastgele oynatıp üst üste binen yazı/tuş arar.
  if (Platform.environment['CAKISMA'] != null) {
    final secs = int.parse(Platform.environment['CAKISMA']!);
    for (final MapEntry(key: name, value: (_, make)) in screens.entries) {
      for (final (label, w, h, notch) in [('dikey', 390.0, 844.0, true), ('kucukdikey', 320.0, 568.0, false), ('yatay', 844.0, 390.0, true), ('kucukyatay', 667.0, 375.0, false)]) {
        testWidgets('$name $label', (t) async {
          t.view
            ..physicalSize = Size(w * 2, h * 2)
            ..devicePixelRatio = 2;
          if (notch) t.view.padding = w > h ? const FakeViewPadding(left: 118, right: 118, bottom: 42) : const FakeViewPadding(top: 118, bottom: 68);
          addTearDown(t.view.reset);
          FootballMatchScreen.debugStartPenalties = name == 'penalti' || name.startsWith('pen_');
          FootballMatchScreen.debugGoal = name.startsWith('fifa_gol') || name == 'fifa_son';
          final errs = <String>{};
          final old = FlutterError.onError;
          FlutterError.onError = (d) => errs.add(d.exceptionAsString().split('\n').first);
          await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(fontFamily: 'Inter', brightness: Brightness.dark), home: Material(child: PausableMatch(child: make()))));
          final c = Cakisma(), p = RastgeleOyuncu(), sw = Stopwatch()..start();
          var i = 0, ended = -1;
          for (; i < 8000 && sw.elapsed.inSeconds < secs; i++) {
            try {
              await p.play(t, i);
            } catch (e, st) {
              errs.add('OYUNCU $e ${st.toString().split('\n').take(4).join(' ')}'); // denetçinin kendi hatası
            }
            await t.pump(const Duration(milliseconds: 50));
            if (i % 6 == 0) c.look(t, i);
            if (ended < 0 && i % 6 == 0 && find.textContaining(RegExp(r'^(BİTİR|FINISH|DONE)$')).evaluate().isNotEmpty) ended = i;
            if (ended >= 0 && i > ended + 40) break;
          }
          await p.stop();
          FlutterError.onError = old;
          c.report('$name $label');
          // ignore: avoid_print
          print('BİTTİ $name $label kare=$i son=${ended >= 0} hata=$errs');
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 3));
        });
      }
    }
    return;
  }

  // FILM=80: maçı rastgele oynatır, 80. kareden sonra her 6 karede bir resim (hareketlere bakmak için).
  if (Platform.environment['FILM'] != null) {
    final from = int.parse(Platform.environment['FILM']!), step = int.parse(Platform.environment['ADIM'] ?? '6');
    for (final MapEntry(key: name, value: (_, make)) in screens.entries) {
      final top = Platform.environment['TOP'] == '1';
      testWidgets('$name film', (t) async {
        t.view
          ..physicalSize = const Size(780, 1688)
          ..devicePixelRatio = 2;
        addTearDown(t.view.reset);
        final key = GlobalKey();
        await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(fontFamily: 'Inter', brightness: Brightness.dark), home: RepaintBoundary(key: key, child: Material(child: make()))));
        final p = RastgeleOyuncu();
        TestGesture? hold;
        for (var i = 0, n = 0; n < 16; i++) {
          if (name.startsWith('atis')) {
            // Bas-tut-bırak
            final o = find.byType(GameOrb);
            if (i % 45 == 0 && o.evaluate().isNotEmpty) hold = await t.startGesture(t.getCenter(o.last), pointer: 9);
            if (i % 45 == 32) await hold?.up();
          } else {
            await p.play(t, i);
          }
          await t.pump(const Duration(milliseconds: 33));
          if (i < from || (i - from) % step != 0) continue;
          await t.runAsync(() async {
            final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: top ? 4 : 1.5);
            final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
            File('tool/shots/out/film_${name}_${n.toString().padLeft(2, '0')}.png')
              ..createSync(recursive: true)
              ..writeAsBytesSync(bytes!.buffer.asUint8List());
            // TOP=1: topun yeri, yakın plan kırpmak için
            if (top) File('tool/shots/out/film_${name}_${n.toString().padLeft(2, '0')}.txt').writeAsStringSync('${ballSeen?.dx} ${ballSeen?.dy}');
          });
          n++;
        }
        await p.stop();
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 3));
      });
    }
    return;
  }

  for (final MapEntry(key: name, value: (frames, make)) in screens.entries) {
    for (final land in [false, true]) {
      testWidgets('$name ${land ? 'yatay' : 'dikey'}', (t) async {
        // KUCUK=1: küçük telefon (375x667)
        final (sw, sh) = switch (Platform.environment['KUCUK']) { null => (390.0, 844.0), '320' => (320.0, 568.0), _ => (375.0, 667.0) };
        t.view.physicalSize = land ? Size(sh * 2, sw * 2) : Size(sw * 2, sh * 2);
        // Çentik payı (iPhone): CENTIK=1
        if (Platform.environment['CENTIK'] == '1') t.view.padding = land ? const FakeViewPadding(left: 118, right: 118, bottom: 42) : const FakeViewPadding(top: 118, bottom: 68);
        t.view.devicePixelRatio = 2;
        addTearDown(t.view.reset);
        final key = GlobalKey();
        FootballMatchScreen.debugStartPenalties = name == 'penalti' || name.startsWith('pen_');
        FootballMatchScreen.debugGoal = name.startsWith('fifa_gol') || name == 'fifa_son';
        FootballMatchScreen.debugFree = name.startsWith('serbest');
        FootballMatchScreen.debugWeather = name == 'fifa_yagmur' ? MatchWeather.rain : (name == 'fifa_kar' ? MatchWeather.snow : MatchWeather.clear);
        JoySettings.effects = name != 'fifa_sade';
        CombatMatchScreen.debugScene = name.startsWith('yer_') ? name.substring(4) : null;
        await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(fontFamily: 'Inter', brightness: Brightness.dark), home: RepaintBoundary(key: key, child: Material(child: Platform.environment['SEVINC'] == '1' ? PausableMatch(child: make()) : make()))));
        // SEVINC=1: golde karakterler de çıkar
        if (Platform.environment['SEVINC'] == '1') MatchCheer.set(Duelist('Ben', characterById('kor')!, Colors.blue), Duelist('O', characterById('dalga')!, Colors.red));
        // Motorda joystick ileri itilir, viraja göre sağa/sola yatırılır.
        TestGesture? g;
        final until = name.startsWith('toren_') ? 'VE KAZANAN' : name.startsWith('dvan_') ? {'tekrar': 'TEKRAR', 'kose': 'Antrenör', 'son': 'BİTİR'}[name.split('_').last] : null;
        var after = -1;
        for (var i = 0; i < frames; i++) {
          if (until != null && after < 0 && i % 4 == 0 && find.textContaining(until).evaluate().isNotEmpty) after = i;
          if (after >= 0 && i > after + (name.startsWith('toren_') ? 100 : 34)) break;
          if (i == (name.contains('gec') ? 165 : 125) && name != 'garaj_dur' && find.byType(GameJoystick).evaluate().isNotEmpty && (name.startsWith('motor') || name.startsWith('garaj'))) {
            final c = t.getCenter(find.byType(GameJoystick));
            g = await t.startGesture(c);
            await g.moveBy(const Offset(0, -50));
          }
          // OK=<kare>: okçulukta yay gerilir, o kareden 24 kare önce basılır (gerilmiş, uçan, saplanmış ok)
          if (Platform.environment['OK'] case final o? when name == 'atis_archery') {
            final down = int.parse(o);
            if (i == down) g = await t.startGesture(t.getCenter(find.byWidgetPredicate((w) => w.runtimeType.toString() == 'GameOrb').last));
            if (i == down + 34) {
              await g?.up();
              g = null;
            }
          }
          if (name == 'serbest_vurus' && (i == 95 || i == 110)) {
            if (i == 95) {
              g = await t.startGesture(t.getCenter(find.byWidgetPredicate((w) => w.runtimeType.toString() == '_HoldBtn').first));
            } else {
              await g?.up();
              g = null;
            }
          }
          if (i == 258 && name.contains('gec')) await g?.moveBy(const Offset(42, 12)); // ilk viraj sağa
          await t.pump(const Duration(milliseconds: 33));
        }
        await g?.up();
        await t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          File('tool/shots/out/${JoySettings.view3d ? '3d' : '2d'}_${name}_${land ? 'yatay' : 'dikey'}.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(bytes!.buffer.asUint8List());
        });
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 3));
      });
    }
  }
}
