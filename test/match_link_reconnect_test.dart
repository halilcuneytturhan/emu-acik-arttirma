// Kopan bağlantı geri gelince iki telefon yine buluşur (sahte Realtime sunucusu).
import 'package:emu_acik_artirma/online/match_link.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers_realtime.dart';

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
