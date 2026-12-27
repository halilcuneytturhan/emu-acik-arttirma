// Kopan bağlantı geri gelince iki telefon yine buluşur (sahte Realtime sunucusu).
import 'dart:convert';
import 'dart:io';

import 'package:emu_acik_artirma/online/match_link.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Phoenix kanal sunucusunun küçük taklidi: katılma, ayrılma ve yayın.
class FakeRealtime {
  late final HttpServer _s;
  final _socks = <WebSocket, Set<String>>{};
  int joins = 0;
  String get url => 'ws://127.0.0.1:${_s.port}/realtime/v1';

  Future<void> start() async {
    _s = await HttpServer.bind('127.0.0.1', 0);
    _s.listen((r) async {
      if (!WebSocketTransformer.isUpgradeRequest(r)) {
        r.response.statusCode = 404;
        return r.response.close();
      }
      final w = await WebSocketTransformer.upgrade(r);
      final topics = _socks[w] = {};
      w.listen((raw) {
        final m = jsonDecode(raw as String);
        final list = m is List;
        final (jr, ref, topic, ev, body) = list ? (m[0], m[1], m[2] as String, m[3], m[4]) : (m['join_ref'], m['ref'], m['topic'] as String, m['event'], m['payload']);
        String pack(Object? j, Object? r, String e, Object? p) => jsonEncode(list ? [j, r, topic, e, p] : {'join_ref': j, 'ref': r, 'topic': topic, 'event': e, 'payload': p});
        if (ev == 'broadcast') {
          for (final o in _socks.entries) {
            if (o.key != w && o.value.contains(topic)) o.key.add(pack(null, null, 'broadcast', body));
          }
          return;
        }
        if (ev == 'phx_join') {
          joins++;
          topics.add(topic);
        }
        if (ev == 'phx_leave') topics.remove(topic);
        w.add(pack(jr, ref, 'phx_reply', {'status': 'ok', 'response': <String, dynamic>{}}));
      }, onDone: () => _socks.remove(w));
    });
  }

  /// Bütün telefonların interneti bir anlığına kopar.
  Future<void> drop() async {
    for (final w in [..._socks.keys]) {
      await w.close(1011);
    }
  }

  Future<void> stop() => _s.close(force: true);
}

Future<bool> until(bool Function() ok, {int seconds = 12}) async {
  for (var i = 0; i < seconds * 20 && !ok(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  return ok();
}

void main() {
  late FakeRealtime server;
  MatchLink phone(bool host) => MatchLink(
    matchId: 'ortak1-ABCDE',
    host: host,
    realtime: RealtimeClient(server.url, params: const {'apikey': 'x'}),
  );
  setUp(() async => (server = FakeRealtime()).start());
  tearDown(() => server.stop());

  test('oda kuranın bağlantısı kopup dönse de arkadaşı girebilir', () async {
    final a = phone(true), b = phone(false);
    await a.open();
    expect(await until(() => a.connected), isTrue);
    await server.drop();
    expect(await until(() => !a.connected), isTrue);
    expect(await until(() => a.connected), isTrue);

    // Geri gelen bağlantı bir daha kendi kendine kapanmaz.
    await Future<void>.delayed(const Duration(milliseconds: 2500));
    final joins = server.joins;
    var cuts = 0;
    a.onChange = () => cuts += a.connected ? 0 : 1;
    await Future<void>.delayed(const Duration(seconds: 7));
    expect((server.joins - joins, cuts), (0, 0));

    await b.open();
    expect(await until(() => a.started && b.started), isTrue);
    await a.close();
    await b.close();
  });
}
