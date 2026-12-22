import '../l10n/lang.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/config.dart';
import '../game/evaluator.dart';

/// Supabase erişimi: anonim oturum, RPC'ler ve AI hakemi.
class Backend {
  Backend._();
  static final instance = Backend._();

  bool _ready = false;
  bool get available => AppConfig.onlineConfigured && _ready;

  static Future<void> init() async {
    if (!AppConfig.onlineConfigured) return;
    try {
      await Supabase.initialize(
        url: AppConfig.supabaseUrl,
        anonKey: AppConfig.supabaseAnonKey,
        // Tarayıcıda Edge Function'ların CORS listesi bu başlığı kabul etmez.
        headers: kIsWeb ? null : const {'x-emu-level': '${AppConfig.level}'},
      );
      instance._ready = true;
    } catch (_) {
      instance._ready = false;
    }
  }

  SupabaseClient get client => Supabase.instance.client;
  SupabaseQuerySchema get db => client.schema('emu_aa');

  String? get userId => client.auth.currentUser?.id;

  /// İlk oyun için üyelik formu yok: anonim oturum + takma ad.
  Future<String> ensureSession() async {
    if (!available) throw const BackendUnavailable();
    final u = client.auth.currentUser;
    if (u != null) return u.id;
    final res = await client.auth.signInAnonymously();
    return res.user!.id;
  }

  Future<Map<String, dynamic>> rpc(String fn, Map<String, dynamic> params) async {
    await ensureSession();
    final res = await db.rpc(fn, params: params);
    return res is Map ? Map<String, dynamic>.from(res) : const <String, dynamic>{};
  }

  /// Uzaktan kapatılan fotoğrafların listesi. Oturum açmaz: hiç online
  /// oynamayanda da çalışır. Sunucuda fonksiyon yoksa istisna fırlatır.
  Future<List<String>> photoBlocks() async {
    if (!available) throw const BackendUnavailable();
    return [for (final k in await client.rpc('emu_aa_photo_blocks') as List) '$k'];
  }

  /// Bu cihazın online verilerini (odalar, maçlar, anonim hesap) sunucudan siler.
  /// Daha önce hiç online oynanmadıysa sunucuda veri yoktur; yalnız yerel oturum kapanır.
  Future<void> deleteMyData() async {
    if (!available) throw const BackendUnavailable();
    if (client.auth.currentUser != null) {
      await db.rpc('delete_my_data');
    }
    await client.auth.signOut();
  }

  /// Gerçek AI hakemi. Başarısız olursa istisna fırlatır; çağıran taraf
  /// sahte AI sonucu üretmez.
  Future<Verdict> judgeTeams(
    String categoryId,
    List<List<String>> teams, {
    List<List<int>>? lineups,
    List<String>? formations,
    String? mode,
  }) async {
    await ensureSession();
    final res = await client.functions.invoke(
      'judge',
      body: {'categoryId': categoryId, 'teams': teams, 'lineups': ?lineups, 'formations': ?formations, 'mode': ?mode},
    );
    return _verdict(res);
  }

  Future<Verdict> judgeMatch(String matchId, {bool list = true}) async {
    await ensureSession();
    final res = await client.functions.invoke('judge', body: {'matchId': matchId, if (list) 'mode': 'list'});
    return _verdict(res);
  }

  Verdict _verdict(FunctionResponse res) {
    final data = res.data;
    if (res.status != 200 || data is! Map || data['error'] != null) {
      throw BackendError(data is Map ? '${data['error']}' : 'AI değerlendirmesi alınamadı');
    }
    final m = Map<String, dynamic>.from(data);
    m['source'] = 'ai';
    return Verdict.fromJson(m);
  }
}

class BackendUnavailable implements Exception {
  const BackendUnavailable();
  @override
  String toString() => L('Online hizmet bu sürümde yapılandırılmamış');
}

class BackendError implements Exception {
  BackendError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Sunucu hata mesajını kullanıcıya kısa ve Türkçe gösterir.
String friendlyError(Object e) {
  if (e is PostgrestException) return L(e.message);
  if (e is BackendError) return e.message;
  if (e is BackendUnavailable) return e.toString();
  if (e is AuthException) return L('Oturum açılamadı. Bağlantını kontrol et.');
  return L('Bağlantı sorunu. Tekrar dene.');
}
