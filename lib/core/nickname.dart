/// Online odada başkalarına görünen takma ad için basit içerik denetimi.
///
/// Odalar yalnızca kodu bilenlere açıktır; yine de küfür, hakaret ve açık
/// cinsel içerikli takma adlar kabul edilmez (App Store 1.2 / Google Play UGC).
library;

import '../l10n/lang.dart';

const _blocked = <String>[
  // Türkçe
  'amk', 'aq', 'amina', 'aminak', 'amcik', 'orospu', 'orosbu', 'pic', 'pezevenk',
  'sik', 'sikis', 'sikik', 'yarak', 'yarrak', 'got', 'gotveren', 'ibne', 'kahpe',
  'kaltak', 'yavsak', 'serefsiz', 'gavat', 'puşt', 'pust', 'dalyarak', 'oc', 'mk',
  'porno', 'seks', 'sex',
  // İngilizce
  'fuck', 'shit', 'bitch', 'cunt', 'dick', 'cock', 'pussy', 'whore', 'slut',
  'nigger', 'nigga', 'fag', 'faggot', 'porn', 'nazi', 'hitler', 'rape',
];

/// Harfleri sadeleştirir: küçük harf, Türkçe karakterler ve sayı/simge
/// benzeri yazımlar (0→o, 1→i, 3→e, 4→a, 5→s, @→a, $→s) düz harfe döner.
String _fold(String s) {
  const map = {
    'ı': 'i',
    'İ': 'i',
    'ş': 's',
    'Ş': 's',
    'ğ': 'g',
    'Ğ': 'g',
    'ü': 'u',
    'Ü': 'u',
    'ö': 'o',
    'Ö': 'o',
    'ç': 'c',
    'Ç': 'c',
    'â': 'a',
    'î': 'i',
    'û': 'u',
    '0': 'o',
    '1': 'i',
    '3': 'e',
    '4': 'a',
    '5': 's',
    '7': 't',
    '@': 'a',
    r'$': 's',
  };
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    b.write(map[ch] ?? ch);
  }
  return b.toString();
}

/// Takma ad kabul edilemezse kullanıcıya gösterilecek mesajı, uygunsa null döner.
String? nicknameProblem(String raw) {
  final nick = raw.trim();
  if (nick.isEmpty) return L('Takma adını yaz.');
  if (nick.characters.length > 16) return L('Takma ad en fazla 16 karakter olabilir.');
  final folded = _fold(nick);
  // Kelimelere ayırıp tam eşleşme; kısa kökler (aq, mk, oc…) yalnız tek başına yakalanır.
  final words = folded.split(RegExp(r'[^a-z]+')).where((w) => w.isNotEmpty).toList();
  final joined = words.join();
  for (final bad in _blocked) {
    final b = _fold(bad);
    if (words.contains(b)) return L('Bu takma ad uygun değil, başka bir ad seç.');
    // Uzun köklerin bitişik yazımı da yakalanır (örn. "xfuckx").
    if (b.length >= 4 && joined.contains(b)) return L('Bu takma ad uygun değil, başka bir ad seç.');
  }
  return null;
}

extension on String {
  Iterable<String> get characters => runes.map(String.fromCharCode);
}
