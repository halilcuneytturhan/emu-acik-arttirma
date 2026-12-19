import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/config.dart';
import '../online/backend.dart';

/// Hata kaydı: yakalanmayan Dart hatalarının teknik özeti sunucuya yazılır
/// (emu_aa.client_errors). Takma ad, kullanıcı kimliği ya da oyun bilgisi
/// eklenmez. Online oturum yoksa kayıt cihazda bekler; yalnız hata göndermek
/// için oturum açılmaz. Yerel (Swift/Kotlin) çökmeler burada görünmez.
class CrashLog {
  CrashLog({Future<bool> Function(Map<String, String>)? send}) : _send = send ?? _toServer;
  static final instance = CrashLog();

  static const pendingKey = 'crash_pending';
  static const _max = 5;

  final Future<bool> Function(Map<String, String>) _send;
  final Set<String> _seen = {};
  Future<void> _queue = Future.value();

  void install() {
    if (!kReleaseMode) return;
    final before = FlutterError.onError;
    FlutterError.onError = (d) {
      before?.call(d);
      // Yüklenemeyen görsel hata değildir.
      if (d.library != 'image resource service') record('flutter', d.exception, d.stack);
    };
    PlatformDispatcher.instance.onError = (e, s) {
      record('async', e, s);
      return false;
    };
  }

  /// Bağlantı kopması hata sayılmaz.
  static bool _network(Object e) {
    final t = '${e.runtimeType} $e';
    return e is TimeoutException ||
        RegExp('SocketException|ClientException|HandshakeException|HttpException|WebSocket|RetryableFetch|RealtimeSubscribe').hasMatch(t);
  }

  static String _clean(String s, int max) {
    final t = s
        .replaceAll(RegExp(r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}', caseSensitive: false), '<id>')
        .replaceAll(RegExp(r'\S+@\S+\.\S+'), '<eposta>');
    return t.length > max ? t.substring(0, max) : t;
  }

  Future<void> record(String kind, Object error, StackTrace? stack) {
    if (_network(error)) return Future.value();
    final message = _clean('${error.runtimeType}: $error', 500);
    if (_seen.length >= _max || !_seen.add(message)) return Future.value();
    final entry = {
      'p_version': AppConfig.version,
      'p_platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
      'p_kind': kind,
      'p_message': message,
      'p_stack': _clean('${stack ?? ''}', 6000),
    };
    return _run((p) async {
      final all = [...p.getStringList(pendingKey) ?? const <String>[], jsonEncode(entry)];
      await p.setStringList(pendingKey, all.length > _max ? all.sublist(all.length - _max) : all);
      await _flush(p);
    });
  }

  /// Önceki açılıştan bekleyen kayıtları gönderir.
  Future<void> flush() => _run(_flush);

  Future<void> _flush(SharedPreferences p) async {
    while (true) {
      final all = p.getStringList(pendingKey) ?? const <String>[];
      if (all.isEmpty || !await _send((jsonDecode(all.first) as Map).cast<String, String>())) return;
      await p.setStringList(pendingKey, all.sublist(1));
    }
  }

  /// İşler sırayla yapılır; kayıt sırasında çıkan hata yeni hata üretmez.
  Future<void> _run(Future<void> Function(SharedPreferences) f) =>
      _queue = _queue.then((_) async => f(await SharedPreferences.getInstance())).catchError((_) {});

  static Future<bool> _toServer(Map<String, String> e) async {
    final b = Backend.instance;
    if (!b.available || b.userId == null) return false;
    await b.db.rpc('log_client_error', params: e);
    return true;
  }
}
