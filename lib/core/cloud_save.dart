import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../app/config.dart';
import '../online/backend.dart';

/// İlerlemenin bulut yedeği. Telefondaki kayıtların (elmas, karakterler,
/// sezon kartı, seviyeler, mağaza alımları…) kopyası sunucuya yazılır;
/// taşıma koduyla başka bir cihaza alınır.
class CloudSave {
  CloudSave._();
  static final instance = CloudSave._();

  /// Yedeğe girmeyen anahtarlar: cihaza özel ayarlar ve geçici durum.
  static const _skip = {'palette', 'cloud_last_v1'};
  static bool _keep(String k) => !_skip.contains(k) && !k.startsWith('flutter.');

  DateTime? _last;
  Timer? _debounce;

  /// Son başarılı yedek zamanı (gösterim için).
  DateTime? get lastBackup {
    final ms = AppSettings.instance.prefs.getInt('cloud_last_v1');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Map<String, Object?> _snapshot() {
    final p = AppSettings.instance.prefs;
    final out = <String, Object?>{};
    for (final k in p.getKeys()) {
      if (!_keep(k)) continue;
      final v = p.get(k);
      out[k] = v is List ? v.map((e) => '$e').toList() : v;
    }
    return out;
  }

  /// Arka planda yedekle (art arda çağrılar birleştirilir).
  void scheduleBackup() {
    if (!Backend.instance.available) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 4), () => unawaited(backup()));
  }

  /// Hemen yedekle. Başarısızsa false döner (sessizce yutulmaz: çağıran gösterir).
  Future<bool> backup() async {
    if (!Backend.instance.available) return false;
    if (_last != null && DateTime.now().difference(_last!) < const Duration(seconds: 3)) return true;
    try {
      await Backend.instance.ensureSession();
      await Backend.instance.db.rpc('save_progress', params: {'p_data': _snapshot()});
      _last = DateTime.now();
      await AppSettings.instance.prefs.setInt('cloud_last_v1', _last!.millisecondsSinceEpoch);
      return true;
    } catch (e) {
      debugPrint('CloudSave.backup: $e');
      return false;
    }
  }

  /// Taşıma kodu (önce güncel yedeği yazar).
  Future<String> transferCode() async {
    if (!Backend.instance.available) throw const BackendUnavailable();
    if (!await backup()) throw Exception('Yedek alınamadı');
    final res = await Backend.instance.db.rpc('transfer_code');
    final code = '$res';
    return '${code.substring(0, 5)}-${code.substring(5)}';
  }

  /// Koddaki yedeği bu cihaza yazar. Uygulamanın yeniden açılması gerekir.
  Future<void> claim(String code) async {
    if (!Backend.instance.available) throw const BackendUnavailable();
    await Backend.instance.ensureSession();
    final res = await Backend.instance.db.rpc('claim_progress', params: {'p_code': code});
    final data = res is String ? jsonDecode(res) as Map<String, dynamic> : Map<String, dynamic>.from(res as Map);
    await restore(data);
  }

  @visibleForTesting
  Future<void> restore(Map<String, dynamic> data) async {
    final p = AppSettings.instance.prefs;
    for (final k in p.getKeys().toList()) {
      if (_keep(k)) await p.remove(k);
    }
    for (final e in data.entries) {
      final v = e.value;
      switch (v) {
        case final bool b:
          await p.setBool(e.key, b);
        case final int i:
          await p.setInt(e.key, i);
        case final double d:
          await p.setDouble(e.key, d);
        case final String s:
          await p.setString(e.key, s);
        case final List l:
          await p.setStringList(e.key, l.map((x) => '$x').toList());
        default:
          break;
      }
    }
  }
}
