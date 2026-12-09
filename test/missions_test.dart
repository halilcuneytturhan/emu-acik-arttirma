import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/core/cloud_save.dart';
import 'package:emu_acik_artirma/core/missions.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
  });

  test('her gün 3 farklı olaylı görev', () {
    for (var d = 1; d <= 60; d++) {
      final list = Missions.instance.today(DateTime(2026, 1, d));
      expect(list.length, 3);
      expect(list.map((m) => m.event).toSet().length, 3);
    }
  });

  test('maç görevleri ilerletir, ödül bir kez alınır', () {
    final m = Missions.instance;
    final gems0 = Wallet.instance.gems;
    for (var i = 0; i < 6; i++) {
      m.onMatch(won: true, sport: true, kind: 'bots');
    }
    final ready = m.today().where(m.canClaim).toList();
    expect(ready, isNotEmpty);
    final x = ready.first;
    m.claim(x);
    m.claim(x);
    expect(Wallet.instance.gems, gems0 + x.gems);
    final first = Missions.achievements.first;
    expect(Missions.canClaimAch(first), isTrue);
    Missions.instance.claimAch(first);
    expect(Missions.canClaimAch(first), isFalse);
  });

  test('bulut yedeği geri yüklenince kayıtlar aynen döner', () async {
    final p = AppSettings.instance.prefs;
    await p.setInt('w_gems', 777);
    await p.setStringList('w_owned', ['a', 'b']);
    await p.setString('palette', 'yakut');
    await CloudSave.instance.restore({'w_gems': 42, 'w_owned': ['x'], 'mis_day': '2026-1-1'});
    expect(p.getInt('w_gems'), 42);
    expect(p.getStringList('w_owned'), ['x']);
    expect(p.getString('palette'), 'yakut'); // cihaz ayarı korunur
  });
}
