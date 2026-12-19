// Sürüm numarası, hata kaydı ve sürüm uyumu.
import 'dart:convert';
import 'dart:io';

import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/core/crash_log.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('AppConfig.version pubspec ile aynı', () {
    final m = RegExp(r'^version: ([\d.]+)\+', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync());
    expect(AppConfig.version, m!.group(1));
  });

  test('hata kaydı: gönderilemezse bekler, sonra gönderilir', () async {
    SharedPreferences.setMockInitialValues({});
    var online = false;
    final sent = <Map<String, String>>[];
    final log = CrashLog(send: (e) async {
      if (online) sent.add(e);
      return online;
    });
    await log.record('async', StateError('oda 123e4567-e89b-12d3-a456-426614174000 a@b.com'), StackTrace.current);
    final p = await SharedPreferences.getInstance();
    expect(p.getStringList(CrashLog.pendingKey), hasLength(1));
    online = true;
    await log.flush();
    expect(p.getStringList(CrashLog.pendingKey), isEmpty);
    expect(sent.single['p_message'], allOf(contains('<id>'), contains('<eposta>'), isNot(contains('123e4567'))));
    expect(sent.single['p_stack'], isNotEmpty);
    expect(jsonEncode(sent.single), contains(AppConfig.version));
  });

  test('hata kaydı: aynı hata bir kez, bağlantı kopması hiç, oturumda en çok 5', () async {
    SharedPreferences.setMockInitialValues({});
    final sent = <Map<String, String>>[];
    final log = CrashLog(send: (e) async {
      sent.add(e);
      return true;
    });
    await log.record('async', const SocketException('yok'), null);
    for (var i = 0; i < 3; i++) {
      await log.record('async', StateError('aynı'), null);
    }
    expect(sent, hasLength(1));
    for (var i = 0; i < 9; i++) {
      await log.record('async', StateError('hata $i'), null);
    }
    expect(sent, hasLength(5));
  });

  test('gönderim hata verirse uygulama etkilenmez', () async {
    SharedPreferences.setMockInitialValues({});
    final log = CrashLog(send: (_) async => throw StateError('sunucu'));
    await log.record('async', StateError('x'), null);
    final p = await SharedPreferences.getInstance();
    expect(p.getStringList(CrashLog.pendingKey), hasLength(1));
  });
}
