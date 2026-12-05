import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/app.dart';
import 'app/config.dart';
import 'online/backend.dart';
import 'widgets/pearl.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await AppSettings.init();
  await Grain.init();
  await Backend.init();
  runApp(const EmuApp());
}
