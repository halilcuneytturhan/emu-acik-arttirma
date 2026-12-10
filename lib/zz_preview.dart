import 'package:flutter/material.dart';
import 'app/config.dart';
import 'app/theme.dart';
import 'core/history.dart';
import 'screens/season_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.init();
  for (var i = 0; i < 12; i++) {
    await MatchHistory.add(MatchRecord(at: DateTime.now(), categoryId: 'x', categoryTitle: 'x', kind: 'bots', players: 2, winners: const [], myResult: 'win'));
  }
  runApp(MaterialApp(theme: buildTheme(), home: const SeasonScreen()));
}
