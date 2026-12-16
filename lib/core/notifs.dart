import '../l10n/lang.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../app/config.dart';
import 'season.dart';
import 'wallet.dart';

/// Telefon hatırlatmaları (sunucusuz, yerel): günlük görevler, sezon sonu,
/// haftanın karakteri. Uygulama her açıldığında yeniden planlanır.
class Notifs {
  Notifs._();
  static final instance = Notifs._();
  final _p = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails('hatirlatma', 'Hatırlatmalar',
        channelDescription: 'Günlük görevler, sezon ve haftanın karakteri', importance: Importance.defaultImportance),
    iOS: DarwinNotificationDetails(),
  );

  /// Ayarlardan kapatılabilir.
  static bool get enabled => AppSettings.instance.prefs.getBool('notifs_on') ?? true;
  Future<void> setEnabled(bool on) async {
    await AppSettings.instance.prefs.setBool('notifs_on', on);
    await reschedule();
  }

  Future<void> init() async {
    if (kIsWeb) return;
    try {
      tzdata.initializeTimeZones();
      await _p.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _ready = true;
      await reschedule();
    } catch (e) {
      debugPrint('Notifs.init: $e');
    }
  }

  /// İzni bir kez iste (ilk maçtan sonra çağrılır, açılışta değil).
  Future<void> askOnce() async {
    if (!_ready) return;
    final prefs = AppSettings.instance.prefs;
    if (prefs.getBool('notifs_asked') ?? false) return;
    await prefs.setBool('notifs_asked', true);
    try {
      await _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
      await _p.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      await reschedule();
    } catch (e) {
      debugPrint('Notifs.askOnce: $e');
    }
  }

  Future<void> _at(int id, DateTime when, String title, String body) async {
    if (when.isBefore(DateTime.now().add(const Duration(minutes: 5)))) return;
    await _p.zonedSchedule(
      id: id,
      scheduledDate: tz.TZDateTime.from(when, tz.UTC),
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: title,
      body: body,
    );
  }

  Future<void> reschedule() async {
    if (!_ready) return;
    try {
      await _p.cancelAll();
      if (!enabled) return;
      final now = DateTime.now();
      // Yarın 19:00: görevler yenilendi.
      await _at(1, DateTime(now.year, now.month, now.day + 1, 19), L('Günlük görevlerin yenilendi'),
          L('3 yeni görev seni bekliyor. Tamamla, elmasları kap!'));
      // Sezonun bitmesine 2 gün kala.
      final end = now.add(Season.timeLeft(now));
      final warn = DateTime(end.year, end.month, end.day - 2, 18);
      await _at(2, warn, '${Season.name(now)} bitiyor', L('Sezon ödüllerini almak için son 2 gün.'));
      // Yeni haftanın karakteri.
      final next = now.add(limitedTimeLeft(now)).add(const Duration(hours: 2));
      await _at(3, next, L('Haftanın karakteri değişti'), L('Mağazada yeni sınırlı karakter var, kaçırma!'));
      // 3 gün oynamazsa.
      await _at(4, now.add(const Duration(days: 3)), L('Seni özledik!'), L('Rakiplerin teklif vermeye devam ediyor. Bir maç atalım mı?'));
    } catch (e) {
      debugPrint('Notifs.reschedule: $e');
    }
  }
}
