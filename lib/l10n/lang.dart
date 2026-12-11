import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart';

import 'en_strings.dart';
import 'test_env_stub.dart' if (dart.library.io) 'test_env_io.dart';

/// Uygulama dili: 'tr' (varsayılan) ya da 'en'.
///
/// Metinler kodda Türkçe yazılır; [L] İngilizce seçiliyken karşılığını
/// [enStrings] sözlüğünden döner, karşılığı yoksa Türkçesini bırakır.
final appLang = ValueNotifier<String>('tr');

bool get isEnglish => appLang.value == 'en';

/// Kayıtlı tercih yoksa cihaz dili Türkçe değilse İngilizce açılır.
String initialLang(String? saved) {
  if (saved == 'tr' || saved == 'en') return saved!;
  // Testler Türkçe metinlere bakar.
  if (inFlutterTest) return 'tr';
  final code = PlatformDispatcher.instance.locale.languageCode;
  return code == 'tr' ? 'tr' : 'en';
}

/// Türkçe metnin seçili dildeki karşılığı.
String L(String tr) => isEnglish ? (enStrings[tr] ?? tr) : tr;

/// Değişkenli metin: `Lf('{n} elmas', {'n': 5})`. Anahtar Türkçe kalıptır.
String Lf(String tr, Map<String, Object?> args) {
  var s = L(tr);
  args.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
  return s;
}

/// Ana ekran grup kutuları için kısa İngilizce grup adı.
String groupShortEn(String tr) => switch (tr) {
  'Futbol ve Spor' => 'FOOTBALL & SPORTS',
  'Hayvanlar ve Yaratıklar' => 'ANIMALS',
  'Kahramanlar ve Güçler' => 'HEROES',
  'Dizi, Film ve Oyun Karakterleri' => 'TV & FILM',
  'Hayatta Kalma ve Ekip Kurma' => 'SURVIVAL',
  'Araçlar ve Yaşam' => 'VEHICLES',
  'Yemekler' => 'FOOD',
  'Gezi ve Diğer' => 'TRAVEL & MORE',
  _ => L(tr).toUpperCase(),
};

