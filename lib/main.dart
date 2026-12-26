import 'social/friend_net.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app/app.dart';
import 'app/config.dart';
import 'app/sfx.dart';
import 'core/ads.dart';
import 'core/cloud_save.dart';
import 'core/crash_log.dart';
import 'core/missions.dart';
import 'core/notifs.dart';
import 'core/wallet.dart';
import 'core/photo_block.dart';
import 'core/store.dart';
import 'online/app_update.dart';
import 'online/backend.dart';
import 'online/invite_links.dart';
import 'widgets/pearl.dart';
import 'widgets/panorama_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  CrashLog.instance.install();
  // Inter font lisansı (OFL 1.1): lisanslar sayfasında gösterilir.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Inter'], await rootBundle.loadString('assets/fonts/OFL-Inter.txt'));
    yield LicenseEntryWithLineBreaks(['Baloo 2'], await rootBundle.loadString('assets/fonts/OFL-Baloo2.txt'));
    yield LicenseEntryWithLineBreaks(['earshot'], await rootBundle.loadString('assets/sfx/earshot.LICENSE.txt'));
  });
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await AppSettings.init();
  unawaited(Sfx.instance.prepareSplash());
  await Grain.init();
  await PhotoBlock.load();
  await Backend.init();
  await Pano.load();
  runApp(const EmuApp());
  // Elmas, karakter ya da alım değişince bulut yedeği (birleştirilerek).
  Wallet.instance.addListener(CloudSave.instance.scheduleBackup);
  Missions.instance.addListener(CloudSave.instance.scheduleBackup);
  unawaited(CrashLog.instance.flush());
  unawaited(AppUpdate.refreshPhotos());
  AppLifecycleListener(onResume: AppUpdate.refreshPhotos);
  InviteLinks.init();
  FriendNet.instance.boot();
  unawaited(Store.instance.init());
  unawaited(Ads.instance.init());
  unawaited(Notifs.instance.init());
  // Kişiye özel günlük görevler sunucudan.
  unawaited(Missions.instance.sync());
}
