import 'dart:io';

import 'package:emu_acik_artirma/core/ad_safety.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

const _real = 'ca-app-pub-6421157294075465/1234567890';
const _google = 'ca-app-pub-3940256099942544/';

void main() {
  bool store(TargetPlatform platform, String? installer, {bool release = true}) =>
      AdSafety.isStoreInstall(release: release, platform: platform, installer: installer);

  test('gerçek reklam yalnız App Store ve Play Store kurulumunda açılır', () {
    expect(store(TargetPlatform.iOS, 'com.apple'), isTrue);
    expect(store(TargetPlatform.android, 'com.android.vending'), isTrue);
  });

  test('TestFlight, simülatör, elle kurulan APK ve bilinmeyen kaynak mağaza sayılmaz', () {
    expect(store(TargetPlatform.iOS, 'com.apple.testflight'), isFalse);
    expect(store(TargetPlatform.iOS, 'com.apple.simulator'), isFalse);
    expect(store(TargetPlatform.android, 'com.google.android.packageinstaller'), isFalse);
    expect(store(TargetPlatform.android, null), isFalse);
    expect(store(TargetPlatform.iOS, null), isFalse);
  });

  test('debug/profile derlemesi hiçbir zaman mağaza sayılmaz', () {
    expect(store(TargetPlatform.iOS, 'com.apple', release: false), isFalse);
    expect(store(TargetPlatform.android, 'com.android.vending', release: false), isFalse);
  });

  test('mağaza dışında her biçim Google test birimine döner, mağazada aynen kalır', () {
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      for (final kind in AdKind.values) {
        expect(AdSafety.pick(_real, kind, store: false, platform: platform), startsWith(_google));
        expect(AdSafety.pick(_real, kind, store: true, platform: platform), _real);
      }
    }
  });

  test('birim tanımlı değilse reklam kapalı kalır', () {
    expect(AdSafety.pick('', AdKind.rewarded, store: false, platform: TargetPlatform.iOS), '');
  });

  test('kurulum kaynağı okunamazsa test reklamı kullanılır', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    expect(await AdSafety.unit(_real, AdKind.rewarded), startsWith(_google));
  });

  test('uygulamadaki her reklam isteği AdSafety üzerinden geçer', () {
    final request = RegExp(r'\badUnitId:\s*([^\n]+)');
    var found = 0;
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      if (!source.contains('package:google_mobile_ads/')) continue;
      for (final match in request.allMatches(source)) {
        found++;
        expect(match[1], startsWith('await AdSafety.unit('), reason: file.path);
      }
    }
    expect(found, greaterThan(0));
  });
}
