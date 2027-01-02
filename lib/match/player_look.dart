import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../widgets/salon.dart';
import 'mac_cizim.dart';

/// Futbolcunun piksel yüzü: ten, saç biçimi/rengi, sakal ve kendine has
/// aksesuarı (Osimhen'in maskesi, Ronaldinho'nun saç bandı, Rüştü'nün göz
/// altı boyası…). Bilinen oyuncular elle tanımlı; bilinmeyenler için isimden
/// türetilen sabit bir görünüm kullanılır.
enum Hair { bald, buzz, short, slick, curly, afro, long, bun, receding }

enum Beard { none, stubble, full, mustache, goatee }

enum Acc { none, mask, headband, eyeblack }

const skinTones = [
  Color(0xFFF6D3B5),
  Color(0xFFE7B48C),
  Color(0xFFC98E62),
  Color(0xFFA36A43),
  Color(0xFF7B4B2C),
  Color(0xFF5A341E),
];

const hairColors = {
  'black': Color(0xFF1C1612),
  'brown': Color(0xFF5B3A22),
  'blond': Color(0xFFE2C26A),
  'ginger': Color(0xFFC0622B),
  'bleach': Color(0xFFF1D98A),
  'gray': Color(0xFFB9B9BE),
};

class PlayerLook {
  const PlayerLook(this.skin, this.hair, this.hairColor, [this.beard = Beard.none, this.acc = Acc.none]);
  final int skin; // 1..6
  final Hair hair;
  final String hairColor;
  final Beard beard;
  final Acc acc;

  Color get skinColor => skinTones[(skin - 1).clamp(0, 5)];
  Color get hairPaint => hairColors[hairColor] ?? hairColors['black']!;

  static PlayerLook of(String? name) {
    final key = _norm(name ?? '');
    final known = _looks[key];
    if (known != null) return known;
    // Bilinmeyen oyuncu: isimden türeyen, her seferinde aynı ve başka
    // oyuncularla çakışmayan görünüm (ten, saç biçimi/rengi, sakal).
    return _generated.putIfAbsent(key, () {
      var h = _fnv(key);
      final skin = _skins[key];
      const hairs = [Hair.short, Hair.buzz, Hair.slick, Hair.curly, Hair.afro, Hair.long, Hair.bun, Hair.receding, Hair.bald];
      const colors = ['black', 'brown', 'black', 'brown', 'blond', 'ginger', 'gray'];
      for (var tries = 0; tries < 40; tries++) {
        final sk = skin ?? 1 + h % 6;
        var hair = hairs[(h >> 3) % hairs.length];
        // Koyu tende afro/kıvırcık, açık tende düz saç daha olası.
        if (sk >= 5 && (h >> 9) % 3 == 0) hair = Hair.afro;
        var col = colors[(h >> 12) % colors.length];
        if (sk >= 4 && (col == 'blond' || col == 'ginger')) col = 'black';
        final look = PlayerLook(sk, hair, col, Beard.values[(h >> 16) % Beard.values.length]);
        if (_taken.add(look._sig)) return look;
        h = _fnv('$key#$tries');
      }
      return PlayerLook(skin ?? 3, Hair.short, 'black');
    });
  }

  /// Yüzü elle tanımlı mı?
  static bool isKnown(String name) => _looks.containsKey(_norm(name));

  String get _sig => '$skin|${hair.index}|$hairColor|${beard.index}|${acc.index}';

  static final _generated = <String, PlayerLook>{};
  static final Set<String> _taken = {for (final l in _looks.values) l._sig};

  static int _fnv(String s) {
    var h = 0x811c9dc5;
    for (final c in s.codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0x7fffffff;
    }
    return h;
  }

  static final _skins = <String, int>{};

  /// Tablodaki görünümü olmayan oyuncu için yalnızca ten rengini bildirir
  /// (1 açık … 6 koyu). Saç ve sakal isimden türer.
  static void registerSkin(String name, int skin) => _skins[_norm(name)] = skin;

  static String _norm(String s) {
    const map = {
      'ç': 'c',
      'ğ': 'g',
      'ı': 'i',
      'ö': 'o',
      'ş': 's',
      'ü': 'u',
      'é': 'e',
      'á': 'a',
      'ã': 'a',
      'í': 'i',
      'ú': 'u',
      'š': 's',
      'ć': 'c',
      'ä': 'a',
      'ó': 'o',
      'ñ': 'n',
      'İ': 'i',
      'Ş': 's',
      'Ç': 'c',
      'Ö': 'o',
      'Ü': 'u',
      'Ğ': 'g',
    };
    final b = StringBuffer();
    for (final ch in s.toLowerCase().split('')) {
      b.write(map[ch] ?? ch);
    }
    return b.toString().replaceAll(RegExp(r'[^a-z ]'), '').trim();
  }
}

const _b = 'black', _br = 'brown', _bl = 'blond';

final Map<String, PlayerLook> _looks = {
  for (final e in <String, PlayerLook>{
    // Süper Lig — güncel
    'Victor Osimhen': const PlayerLook(6, Hair.short, 'bleach', Beard.none, Acc.mask),
    'Rafael Leão': const PlayerLook(5, Hair.buzz, _b, Beard.goatee),
    'Leroy Sané': const PlayerLook(4, Hair.buzz, _b, Beard.stubble),
    'İlkay Gündoğan': const PlayerLook(2, Hair.short, _b, Beard.full),
    'Lucas Torreira': const PlayerLook(2, Hair.long, _b, Beard.stubble),
    'Mario Lemina': const PlayerLook(5, Hair.buzz, _b, Beard.stubble),
    'Barış Alper Yılmaz': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Uğurcan Çakır': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Romelu Lukaku': const PlayerLook(6, Hair.bald, _b, Beard.stubble),
    "N'Golo Kanté": const PlayerLook(6, Hair.buzz, _b),
    'Marco Asensio': const PlayerLook(1, Hair.slick, _br, Beard.stubble),
    'Ederson': const PlayerLook(3, Hair.buzz, _b, Beard.full),
    'Nathan Aké': const PlayerLook(4, Hair.short, _b, Beard.stubble),
    'Mason Greenwood': const PlayerLook(4, Hair.curly, _b, Beard.stubble),
    'Matteo Guendouzi': const PlayerLook(3, Hair.afro, _b, Beard.stubble),
    'Milan Škriniar': const PlayerLook(1, Hair.slick, _br, Beard.full),
    'Kerem Aktürkoğlu': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Nélson Semedo': const PlayerLook(4, Hair.short, _b, Beard.stubble),
    'Dušan Vlahović': const PlayerLook(1, Hair.bun, _br, Beard.stubble),
    'Leandro Trossard': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Orkun Kökçü': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Wilfred Ndidi': const PlayerLook(6, Hair.buzz, _b),
    'Alexander Nübel': const PlayerLook(1, Hair.short, _bl),
    'Abbosbek Fayzullaev': const PlayerLook(2, Hair.short, _b),
    // Süper Lig efsaneleri
    'Mário Jardel': const PlayerLook(3, Hair.short, _b),
    'Metin Oktay': const PlayerLook(2, Hair.slick, _b),
    'Lefter Küçükandonyadis': const PlayerLook(2, Hair.slick, _b),
    'Gheorghe Hagi': const PlayerLook(1, Hair.long, _b),
    'Alex de Souza': const PlayerLook(3, Hair.short, _b, Beard.stubble),
    'Tanju Çolak': const PlayerLook(2, Hair.curly, _b, Beard.mustache),
    'Rüştü Reçber': const PlayerLook(2, Hair.long, _b, Beard.none, Acc.eyeblack),
    'Volkan Demirel': const PlayerLook(1, Hair.short, _b, Beard.stubble),
    'Bülent Korkmaz': const PlayerLook(2, Hair.short, _b, Beard.mustache),
    'Alpay Özalan': const PlayerLook(2, Hair.short, _b, Beard.full),
    'Ogün Temizkanoğlu': const PlayerLook(2, Hair.short, _br),
    'Tugay Kerimoğlu': const PlayerLook(2, Hair.long, _b, Beard.stubble),
    'Emre Belözoğlu': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Sergen Yalçın': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Arif Erdem': const PlayerLook(2, Hair.short, _b),
    'Feyyaz Uçar': const PlayerLook(2, Hair.curly, _b, Beard.mustache),
    'Şenol Güneş': const PlayerLook(2, Hair.short, _b, Beard.mustache),
    'Rıdvan Dilmen': const PlayerLook(2, Hair.curly, _b, Beard.mustache),
    'Pierre van Hooijdonk': const PlayerLook(1, Hair.buzz, _br),
    'Gheorghe Popescu': const PlayerLook(1, Hair.short, _br),
    'Hami Mandıralı': const PlayerLook(2, Hair.receding, _b),
    'Oğuz Çetin': const PlayerLook(2, Hair.short, _b, Beard.mustache),
    // Dünyanın en iyileri
    'Kylian Mbappé': const PlayerLook(5, Hair.bald, _b),
    'Erling Haaland': const PlayerLook(1, Hair.bun, _bl),
    'Mohamed Salah': const PlayerLook(3, Hair.afro, _b, Beard.full),
    'Vinícius Júnior': const PlayerLook(5, Hair.curly, _b),
    'Jude Bellingham': const PlayerLook(4, Hair.buzz, _b),
    'Rodri': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Lamine Yamal': const PlayerLook(3, Hair.curly, _b),
    'Harry Kane': const PlayerLook(1, Hair.short, _br),
    'Kevin De Bruyne': const PlayerLook(1, Hair.short, 'ginger', Beard.stubble),
    'Virgil van Dijk': const PlayerLook(4, Hair.short, _b, Beard.full),
    'William Saliba': const PlayerLook(5, Hair.short, _b),
    'Achraf Hakimi': const PlayerLook(3, Hair.curly, _b, Beard.stubble),
    'Thibaut Courtois': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Alisson Becker': const PlayerLook(1, Hair.slick, _br, Beard.full),
    'Gianluigi Donnarumma': const PlayerLook(1, Hair.short, _b, Beard.stubble),
    'Florian Wirtz': const PlayerLook(1, Hair.short, _br),
    'Jamal Musiala': const PlayerLook(4, Hair.curly, _b),
    'Pedri': const PlayerLook(1, Hair.short, _b),
    'Bukayo Saka': const PlayerLook(6, Hair.short, _b),
    'Lautaro Martínez': const PlayerLook(2, Hair.slick, _b, Beard.full),
    'Federico Valverde': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Rúben Dias': const PlayerLook(2, Hair.buzz, _b, Beard.full),
    'Declan Rice': const PlayerLook(1, Hair.short, _br),
    'Ousmane Dembélé': const PlayerLook(5, Hair.curly, _b),
    // Futbol efsaneleri
    'Pelé': const PlayerLook(6, Hair.short, _b),
    'Diego Maradona': const PlayerLook(2, Hair.curly, _b),
    'Lionel Messi': const PlayerLook(2, Hair.short, _br, Beard.full),
    'Cristiano Ronaldo': const PlayerLook(2, Hair.slick, _b),
    'Johan Cruyff': const PlayerLook(1, Hair.long, _br),
    'Franz Beckenbauer': const PlayerLook(1, Hair.short, _br),
    'Zinedine Zidane': const PlayerLook(1, Hair.receding, _br),
    'Ronaldo Nazário': const PlayerLook(4, Hair.bald, _b),
    'Paolo Maldini': const PlayerLook(1, Hair.long, _b),
    'Lev Yashin': const PlayerLook(1, Hair.short, _b),
    'Gianluigi Buffon': const PlayerLook(1, Hair.long, _br, Beard.stubble),
    'Ronaldinho': const PlayerLook(4, Hair.long, _b, Beard.none, Acc.headband),
    'Andrés Iniesta': const PlayerLook(1, Hair.receding, _br),
    'Xavi Hernández': const PlayerLook(1, Hair.short, _b, Beard.stubble),
    'Thierry Henry': const PlayerLook(5, Hair.bald, _b),
    'Marco van Basten': const PlayerLook(1, Hair.short, _bl),
    'Roberto Carlos': const PlayerLook(4, Hair.bald, _b),
    'Cafu': const PlayerLook(5, Hair.bald, _b),
    'Franco Baresi': const PlayerLook(1, Hair.receding, _b),
    'Gerd Müller': const PlayerLook(1, Hair.short, _b),
    'Alfredo Di Stéfano': const PlayerLook(1, Hair.receding, _br),
    'Ferenc Puskás': const PlayerLook(1, Hair.slick, _b),
    'Lothar Matthäus': const PlayerLook(1, Hair.short, _br),
    'Kaká': const PlayerLook(2, Hair.short, _b),
    // Diğer sporlar (spor mini oyunları)
    'Kareem Abdul-Jabbar': const PlayerLook(5, Hair.bald, _b, Beard.none, Acc.headband),
    'Magic Johnson': const PlayerLook(5, Hair.buzz, _b),
    'Larry Bird': const PlayerLook(1, Hair.short, _bl, Beard.mustache),
    'Kobe Bryant': const PlayerLook(4, Hair.bald, _b, Beard.stubble),
    "Shaquille O'Neal": const PlayerLook(5, Hair.bald, _b, Beard.goatee),
    'Tim Duncan': const PlayerLook(5, Hair.buzz, _b),
    'Stephen Curry': const PlayerLook(4, Hair.buzz, _b, Beard.stubble),
    'Kevin Durant': const PlayerLook(5, Hair.buzz, _b, Beard.full),
    'Giannis Antetokounmpo': const PlayerLook(5, Hair.buzz, _b, Beard.full),
    'Nikola Jokić': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Hakeem Olajuwon': const PlayerLook(5, Hair.short, _b, Beard.goatee),
    'Wilt Chamberlain': const PlayerLook(5, Hair.short, _b, Beard.goatee),
    'Bill Russell': const PlayerLook(6, Hair.receding, _b, Beard.goatee),
    'Dirk Nowitzki': const PlayerLook(1, Hair.short, _bl, Beard.stubble),
    'Luka Dončić': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Victor Wembanyama': const PlayerLook(5, Hair.curly, _b),
    'Kevin Garnett': const PlayerLook(5, Hair.bald, _b, Beard.goatee),
    'Mehmet Okur': const PlayerLook(1, Hair.short, _b, Beard.stubble),
    'Mike Tyson': const PlayerLook(5, Hair.buzz, _b),
    'Khabib Nurmagomedov': const PlayerLook(2, Hair.short, _b, Beard.full),
    'Conor McGregor': const PlayerLook(1, Hair.slick, 'ginger', Beard.full),
    'Taha Akgül': const PlayerLook(2, Hair.buzz, _b, Beard.stubble),
    'Rıza Kayaalp': const PlayerLook(2, Hair.buzz, _b, Beard.stubble),
    'Max Verstappen': const PlayerLook(1, Hair.short, _br),
    'Michael Schumacher': const PlayerLook(1, Hair.short, _br),
    'Carlos Alcaraz': const PlayerLook(2, Hair.curly, _br),
    'Jannik Sinner': const PlayerLook(1, Hair.curly, 'ginger'),
    'Michael Jordan': const PlayerLook(5, Hair.bald, _b),
    'LeBron James': const PlayerLook(5, Hair.buzz, _b, Beard.full, Acc.headband),
    'Hidayet Türkoğlu': const PlayerLook(1, Hair.buzz, _br, Beard.stubble),
    'Alperen Şengün': const PlayerLook(1, Hair.short, _b, Beard.stubble),
    'Usain Bolt': const PlayerLook(5, Hair.short, _b),
    'Michael Phelps': const PlayerLook(1, Hair.short, _br),
    'Serena Williams': const PlayerLook(5, Hair.long, _b),
    'Novak Đoković': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Roger Federer': const PlayerLook(1, Hair.short, _br, Beard.none, Acc.headband),
    'Rafael Nadal': const PlayerLook(2, Hair.long, _br, Beard.none, Acc.headband),
    'Simone Biles': const PlayerLook(5, Hair.bun, _b),
    'Lewis Hamilton': const PlayerLook(4, Hair.long, _b, Beard.goatee),
    'Ayrton Senna': const PlayerLook(2, Hair.short, _br),
    'Muhammad Ali': const PlayerLook(5, Hair.short, _b),
    'Naim Süleymanoğlu': const PlayerLook(2, Hair.short, _b, Beard.mustache),
    'Eda Erdem Dündar': const PlayerLook(2, Hair.bun, _br),
    'Melissa Vargas': const PlayerLook(5, Hair.bun, _b),
    'Yasemin Adar Yiğit': const PlayerLook(2, Hair.bun, _br),
    'Hamza Yerlikaya': const PlayerLook(2, Hair.buzz, _b, Beard.stubble),
    'Tom Brady': const PlayerLook(1, Hair.short, _br),
    'Wayne Gretzky': const PlayerLook(1, Hair.curly, _bl),
    'Valentino Rossi': const PlayerLook(1, Hair.curly, _br, Beard.stubble),
    'Mete Gazoz': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Busenaz Sürmeneli': const PlayerLook(2, Hair.bun, _br),
    // Diğer sporların yıldızları
    'Pete Sampras': const PlayerLook(2, Hair.short, _b),
    'Andre Agassi': const PlayerLook(1, Hair.bald, _b, Beard.goatee),
    'Steffi Graf': const PlayerLook(1, Hair.long, _bl),
    'Martina Navratilova': const PlayerLook(1, Hair.short, _bl),
    'Björn Borg': const PlayerLook(1, Hair.long, _bl, Beard.none, Acc.headband),
    'John McEnroe': const PlayerLook(1, Hair.curly, _br, Beard.none, Acc.headband),
    'Venus Williams': const PlayerLook(5, Hair.long, _b),
    'Maria Sharapova': const PlayerLook(1, Hair.long, _bl),
    'Iga Świątek': const PlayerLook(1, Hair.bun, _br),
    'Aryna Sabalenka': const PlayerLook(1, Hair.bun, _bl),
    'Andy Murray': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Rod Laver': const PlayerLook(1, Hair.short, 'ginger'),
    'Naomi Osaka': const PlayerLook(4, Hair.curly, _b),
    'Monica Seles': const PlayerLook(1, Hair.long, _br),
    'Çağla Büyükakçay': const PlayerLook(2, Hair.bun, _b),
    'Alain Prost': const PlayerLook(1, Hair.curly, _br),
    'Juan Manuel Fangio': const PlayerLook(1, Hair.receding, _b),
    'Niki Lauda': const PlayerLook(1, Hair.short, _br),
    'Sebastian Vettel': const PlayerLook(1, Hair.short, _bl, Beard.stubble),
    'Fernando Alonso': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Kimi Räikkönen': const PlayerLook(1, Hair.short, _bl, Beard.stubble),
    'Jim Clark': const PlayerLook(1, Hair.short, _b),
    'Jackie Stewart': const PlayerLook(1, Hair.long, _br),
    'Nigel Mansell': const PlayerLook(1, Hair.short, _br, Beard.mustache),
    'Mika Häkkinen': const PlayerLook(1, Hair.short, _bl),
    'Charles Leclerc': const PlayerLook(1, Hair.short, _br),
    'Lando Norris': const PlayerLook(1, Hair.curly, _br),
    'Sébastien Loeb': const PlayerLook(1, Hair.buzz, _br, Beard.stubble),
    'Marc Márquez': const PlayerLook(2, Hair.short, _b),
    'Giacomo Agostini': const PlayerLook(1, Hair.short, _b),
    'Kenan Sofuoğlu': const PlayerLook(2, Hair.buzz, _b, Beard.stubble),
    'Toprak Razgatlıoğlu': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Floyd Mayweather Jr.': const PlayerLook(5, Hair.bald, _b, Beard.stubble),
    'Manny Pacquiao': const PlayerLook(3, Hair.short, _b),
    'Sugar Ray Robinson': const PlayerLook(5, Hair.slick, _b, Beard.mustache),
    'Joe Louis': const PlayerLook(5, Hair.short, _b),
    'Rocky Marciano': const PlayerLook(1, Hair.short, _b),
    'Canelo Álvarez': const PlayerLook(1, Hair.short, 'ginger', Beard.full),
    'Oleksandr Usyk': const PlayerLook(1, Hair.buzz, _b, Beard.mustache),
    'Vasyl Lomachenko': const PlayerLook(1, Hair.buzz, _br),
    'Buse Naz Çakıroğlu': const PlayerLook(2, Hair.bun, _b),
    'Joe Frazier': const PlayerLook(5, Hair.short, _b, Beard.mustache),
    'George Foreman': const PlayerLook(5, Hair.bald, _b),
    'Lennox Lewis': const PlayerLook(5, Hair.long, _b, Beard.goatee),
    'Wladimir Klitschko': const PlayerLook(1, Hair.buzz, _bl),
    'Evander Holyfield': const PlayerLook(5, Hair.buzz, _b, Beard.mustache),
    'Tyson Fury': const PlayerLook(1, Hair.buzz, _br, Beard.full),
    'Naoya Inoue': const PlayerLook(2, Hair.short, _b),
    'Terence Crawford': const PlayerLook(5, Hair.buzz, _b, Beard.full),
    'Sugar Ray Leonard': const PlayerLook(5, Hair.short, _b),
    'Marvin Hagler': const PlayerLook(5, Hair.bald, _b, Beard.goatee),
    'Jon Jones': const PlayerLook(5, Hair.buzz, _b, Beard.stubble),
    'Georges St-Pierre': const PlayerLook(1, Hair.buzz, _br),
    'Anderson Silva': const PlayerLook(4, Hair.bald, _b, Beard.goatee),
    'Israel Adesanya': const PlayerLook(5, Hair.short, _b),
    'Alex Pereira': const PlayerLook(3, Hair.buzz, _b, Beard.stubble),
    'Islam Makhachev': const PlayerLook(2, Hair.buzz, _b, Beard.full),
    'Kamaru Usman': const PlayerLook(6, Hair.buzz, _b, Beard.full),
    'Amanda Nunes': const PlayerLook(4, Hair.short, _b),
    'Ronda Rousey': const PlayerLook(1, Hair.bun, _bl),
    'Fedor Emelianenko': const PlayerLook(1, Hair.buzz, _br),
    'Daniel Cormier': const PlayerLook(5, Hair.bald, _b, Beard.full),
    'Stipe Miocic': const PlayerLook(1, Hair.bald, _br, Beard.full),
    'Francis Ngannou': const PlayerLook(6, Hair.bald, _b, Beard.full),
    'Max Holloway': const PlayerLook(2, Hair.short, _b, Beard.full),
    'Dustin Poirier': const PlayerLook(1, Hair.short, _br, Beard.full),
    'Alexander Volkanovski': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Demetrious Johnson': const PlayerLook(5, Hair.buzz, _b),
    'Valentina Shevchenko': const PlayerLook(1, Hair.bun, _bl),
    'Charles Oliveira': const PlayerLook(3, Hair.buzz, _b, Beard.full),
    'Henry Cejudo': const PlayerLook(3, Hair.buzz, _b, Beard.mustache),
    'Aleksandr Karelin': const PlayerLook(1, Hair.buzz, _br),
    'Yaşar Doğu': const PlayerLook(2, Hair.buzz, _b),
    'Hamit Kaplan': const PlayerLook(2, Hair.short, _b),
    'Ahmet Ayık': const PlayerLook(2, Hair.short, _b, Beard.mustache),
    'Mithat Bayrak': const PlayerLook(2, Hair.short, _b),
    'Gazanfer Bilge': const PlayerLook(2, Hair.short, _b, Beard.mustache),
    'Nasuh Akar': const PlayerLook(2, Hair.short, _b),
    'Celal Atik': const PlayerLook(2, Hair.short, _b),
    'Mahmut Atalay': const PlayerLook(2, Hair.short, _b, Beard.mustache),
    'Ramazan Şahin': const PlayerLook(2, Hair.buzz, _b, Beard.stubble),
    'Recep Kara': const PlayerLook(2, Hair.buzz, _b, Beard.mustache),
    'Mijaín López': const PlayerLook(5, Hair.bald, _b, Beard.stubble),
    'Buvaisar Saitiev': const PlayerLook(2, Hair.buzz, _b, Beard.full),
    'Jordan Burroughs': const PlayerLook(5, Hair.buzz, _b, Beard.full),
    'Kaori Icho': const PlayerLook(2, Hair.short, _b),
    'Saori Yoshida': const PlayerLook(2, Hair.short, _b),
    'Abdulrashid Sadulaev': const PlayerLook(2, Hair.buzz, _b, Beard.full),
    'Dan Gable': const PlayerLook(1, Hair.short, _br),
    'Teddy Riner': const PlayerLook(5, Hair.buzz, _b),
    'Yasuhiro Yamashita': const PlayerLook(2, Hair.short, _b),
    'Tadahiro Nomura': const PlayerLook(2, Hair.short, _b),
    'Ryoko Tani': const PlayerLook(2, Hair.bun, _b),
    'Kayla Harrison': const PlayerLook(1, Hair.bun, _bl),
    'Shohei Ono': const PlayerLook(2, Hair.short, _b),
    'Hitoshi Saito': const PlayerLook(2, Hair.short, _b),
    'David Douillet': const PlayerLook(1, Hair.short, _br),
    'Ilias Iliadis': const PlayerLook(1, Hair.buzz, _b, Beard.stubble),
    'Hifumi Abe': const PlayerLook(2, Hair.short, _b),
    'Uta Abe': const PlayerLook(2, Hair.bun, _b),
    'Clarisse Agbegnenou': const PlayerLook(5, Hair.bun, _b),
    'Majlinda Kelmendi': const PlayerLook(1, Hair.bun, _br),
    'Peter Seisenbacher': const PlayerLook(1, Hair.short, _br, Beard.mustache),
    'Anton Geesink': const PlayerLook(1, Hair.short, _bl),
    'Kosei Inoue': const PlayerLook(2, Hair.short, _b),
    'Lukáš Krpálek': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Jigoro Kano': const PlayerLook(2, Hair.receding, _b, Beard.mustache),
    'Daria Bilodid': const PlayerLook(1, Hair.long, _bl),
    'Aaron Wolf': const PlayerLook(2, Hair.short, _b),
    'Servet Tazegül': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Steven López': const PlayerLook(2, Hair.short, _b),
    'Hadi Saei': const PlayerLook(2, Hair.short, _b, Beard.full),
    'Jade Jones': const PlayerLook(1, Hair.bun, _br),
    'Wu Jingyu': const PlayerLook(2, Hair.bun, _b),
    'Hwang Kyung-seon': const PlayerLook(2, Hair.bun, _b),
    'Moon Dae-sung': const PlayerLook(2, Hair.short, _b),
    'Nur Tatar': const PlayerLook(2, Hair.bun, _b),
    'Bahri Tanrıkulu': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Azize Tanrıkulu': const PlayerLook(2, Hair.bun, _b),
    'Hatice Kübra İlgün': const PlayerLook(2, Hair.bun, _b),
    'Zheng Shuyin': const PlayerLook(2, Hair.bun, _b),
    'Ahmad Abughaush': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    "Vito Dell'Aquila": const PlayerLook(1, Hair.short, _b),
    'Cheick Sallah Cissé': const PlayerLook(6, Hair.buzz, _b),
    'Ulugbek Rashitov': const PlayerLook(2, Hair.short, _b),
    'Lee Dae-hoon': const PlayerLook(2, Hair.short, _b),
    'Chen Shih-hsin': const PlayerLook(2, Hair.bun, _b),
    'Joel González': const PlayerLook(1, Hair.short, _b, Beard.stubble),
    'Anastasija Zolotic': const PlayerLook(1, Hair.long, _br),
    'Carl Lewis': const PlayerLook(5, Hair.short, _b),
    'Jesse Owens': const PlayerLook(5, Hair.short, _b),
    'Florence Griffith-Joyner': const PlayerLook(5, Hair.long, _b),
    'Eliud Kipchoge': const PlayerLook(6, Hair.buzz, _b),
    'Mo Farah': const PlayerLook(5, Hair.bald, _b, Beard.stubble),
    'Haile Gebrselassie': const PlayerLook(5, Hair.short, _b),
    'Kenenisa Bekele': const PlayerLook(5, Hair.buzz, _b),
    'Sergey Bubka': const PlayerLook(1, Hair.short, _br),
    'Armand Duplantis': const PlayerLook(1, Hair.curly, _bl),
    'Yelena İsinbayeva': const PlayerLook(1, Hair.bun, _bl),
    'Michael Johnson': const PlayerLook(5, Hair.buzz, _b, Beard.goatee),
    'Allyson Felix': const PlayerLook(5, Hair.bun, _b),
    'Shelly-Ann Fraser-Pryce': const PlayerLook(5, Hair.long, 'bleach'),
    'Jackie Joyner-Kersee': const PlayerLook(5, Hair.long, _b),
    'Faith Kipyegon': const PlayerLook(6, Hair.buzz, _b),
    'Noah Lyles': const PlayerLook(5, Hair.short, _b),
    'Sydney McLaughlin-Levrone': const PlayerLook(4, Hair.bun, _b),
    'Paavo Nurmi': const PlayerLook(1, Hair.receding, _bl),
    'Wilma Rudolph': const PlayerLook(5, Hair.short, _b),
    'Ramil Guliyev': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Yasemin Can': const PlayerLook(5, Hair.bun, _b),
    'Mark Spitz': const PlayerLook(1, Hair.short, _b, Beard.mustache),
    'Katie Ledecky': const PlayerLook(1, Hair.short, _br),
    'Ian Thorpe': const PlayerLook(1, Hair.short, _br),
    'Caeleb Dressel': const PlayerLook(1, Hair.short, _br, Beard.full),
    'Léon Marchand': const PlayerLook(1, Hair.short, _br),
    'Ryan Lochte': const PlayerLook(1, Hair.short, 'bleach'),
    'Missy Franklin': const PlayerLook(1, Hair.long, _br),
    'Sarah Sjöström': const PlayerLook(1, Hair.long, _bl),
    'Adam Peaty': const PlayerLook(1, Hair.buzz, _br, Beard.stubble),
    'Federica Pellegrini': const PlayerLook(1, Hair.long, _br),
    'Summer McIntosh': const PlayerLook(1, Hair.long, _br),
    'Dara Torres': const PlayerLook(1, Hair.short, _bl),
    'Matt Biondi': const PlayerLook(1, Hair.short, _bl, Beard.mustache),
    'Kyle Chalmers': const PlayerLook(1, Hair.short, _bl),
    'Ariarne Titmus': const PlayerLook(1, Hair.long, _bl),
    'Katinka Hosszú': const PlayerLook(1, Hair.long, _br),
    'Alexander Popov': const PlayerLook(1, Hair.short, _bl),
    'Krisztina Egerszegi': const PlayerLook(1, Hair.short, _br),
    'Emre Sakçı': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Derya Büyükuncu': const PlayerLook(2, Hair.short, _b),
    'Jack Dempsey': const PlayerLook(1, Hair.short, _b),
    'Jack Johnson': const PlayerLook(5, Hair.bald, _b),
    'Larry Holmes': const PlayerLook(5, Hair.short, _b, Beard.mustache),
    'Julio César Chávez': const PlayerLook(2, Hair.short, _b, Beard.mustache),
    'Roberto Durán': const PlayerLook(3, Hair.short, _b, Beard.full),
    'Thomas Hearns': const PlayerLook(5, Hair.short, _b, Beard.mustache),
    'Oscar De La Hoya': const PlayerLook(2, Hair.short, _b),
    'Bernard Hopkins': const PlayerLook(5, Hair.buzz, _b, Beard.goatee),
    'Roy Jones Jr.': const PlayerLook(5, Hair.bald, _b, Beard.goatee),
    'Pernell Whitaker': const PlayerLook(5, Hair.short, _b, Beard.mustache),
    'Gennady Golovkin': const PlayerLook(2, Hair.short, _b),
    'Anthony Joshua': const PlayerLook(5, Hair.buzz, _b, Beard.full),
    'Deontay Wilder': const PlayerLook(5, Hair.buzz, _b, Beard.full),
    'Vitali Klitschko': const PlayerLook(1, Hair.short, _bl),
    'Archie Moore': const PlayerLook(5, Hair.short, _b, Beard.mustache),
    'Henry Armstrong': const PlayerLook(5, Hair.short, _b),
    'Willie Pep': const PlayerLook(1, Hair.slick, _b),
    'Claressa Shields': const PlayerLook(5, Hair.bun, _b),
    'Katie Taylor': const PlayerLook(1, Hair.bun, _br),
    'Sinan Şamil Sam': const PlayerLook(2, Hair.buzz, _b),
    'Ricky Hatton': const PlayerLook(1, Hair.buzz, _br),
    'Naseem Hamed': const PlayerLook(3, Hair.short, _b),
    'Cain Velasquez': const PlayerLook(3, Hair.buzz, _b, Beard.goatee),
    'Brock Lesnar': const PlayerLook(1, Hair.buzz, _bl, Beard.goatee),
    'Chuck Liddell': const PlayerLook(1, Hair.bald, _b, Beard.goatee),
    'Randy Couture': const PlayerLook(1, Hair.bald, _bl),
    'B.J. Penn': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'José Aldo': const PlayerLook(3, Hair.buzz, _b),
    'Khamzat Chimaev': const PlayerLook(2, Hair.short, _b, Beard.full),
    'Tom Aspinall': const PlayerLook(1, Hair.short, _br, Beard.full),
    'Ilia Topuria': const PlayerLook(1, Hair.short, _b, Beard.full),
    'Leon Edwards': const PlayerLook(5, Hair.buzz, _b, Beard.full),
    'Jiří Procházka': const PlayerLook(1, Hair.long, _br, Beard.stubble),
    'Zhang Weili': const PlayerLook(2, Hair.bun, _b),
    'Rose Namajunas': const PlayerLook(1, Hair.buzz, _bl),
    'Joanna Jędrzejczyk': const PlayerLook(1, Hair.bun, _bl),
    'Holly Holm': const PlayerLook(1, Hair.bun, _br),
    'Nate Diaz': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Tony Ferguson': const PlayerLook(2, Hair.short, _b, Beard.mustache),
    'Justin Gaethje': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    "Sean O'Malley": const PlayerLook(1, Hair.short, 'bleach', Beard.stubble),
    'Mirko Cro Cop': const PlayerLook(1, Hair.buzz, _br),
    'Royce Gracie': const PlayerLook(2, Hair.short, _b),
    'Merab Dvalishvili': const PlayerLook(2, Hair.buzz, _b, Beard.full),
    'Yaşar Erkan': const PlayerLook(2, Hair.buzz, _b),
    'Mustafa Dağıstanlı': const PlayerLook(2, Hair.short, _b),
    'Hasan Gemici': const PlayerLook(2, Hair.short, _b),
    'Bayram Şit': const PlayerLook(2, Hair.short, _b, Beard.mustache),
    'İsmet Atlı': const PlayerLook(2, Hair.short, _b),
    'Müzahir Sille': const PlayerLook(2, Hair.short, _b),
    'Tevfik Kış': const PlayerLook(2, Hair.buzz, _b),
    'Ahmet Bilek': const PlayerLook(2, Hair.short, _b),
    'Mehmet Oktav': const PlayerLook(2, Hair.short, _b, Beard.mustache),
    'Ahmet Kireççi': const PlayerLook(2, Hair.short, _b),
    'Selçuk Çebi': const PlayerLook(2, Hair.buzz, _b, Beard.stubble),
    'Metehan Başar': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Soner Demirtaş': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Kurtdereli Mehmet Pehlivan': const PlayerLook(2, Hair.bald, _b, Beard.mustache),
    'Koca Yusuf': const PlayerLook(2, Hair.bald, _b, Beard.mustache),
    'Bruce Baumgartner': const PlayerLook(1, Hair.short, _br, Beard.mustache),
    'John Smith': const PlayerLook(1, Hair.short, _br),
    'Kyle Snyder': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Helen Maroulis': const PlayerLook(1, Hair.bun, _br),
    'Gable Steveson': const PlayerLook(5, Hair.short, _b),
    'Ivar Johansson': const PlayerLook(1, Hair.slick, _bl),
    'Masato Uchishiba': const PlayerLook(2, Hair.short, _b),
    'Keiji Suzuki': const PlayerLook(2, Hair.short, _b),
    'Satoshi Ishii': const PlayerLook(2, Hair.buzz, _b),
    'Naohisa Takato': const PlayerLook(2, Hair.short, _b),
    'Takanori Nagase': const PlayerLook(2, Hair.short, _b),
    'Rafaela Silva': const PlayerLook(5, Hair.bun, _b),
    'Mayra Aguiar': const PlayerLook(1, Hair.bun, _br),
    'Distria Krasniqi': const PlayerLook(1, Hair.bun, _br),
    'Nora Gjakova': const PlayerLook(1, Hair.bun, _br),
    'Lasha Bekauri': const PlayerLook(1, Hair.short, _b, Beard.stubble),
    'Beslan Mudranov': const PlayerLook(2, Hair.buzz, _b),
    'Khasan Khalmurzaev': const PlayerLook(2, Hair.buzz, _b, Beard.stubble),
    'Fabio Basile': const PlayerLook(1, Hair.short, _b),
    'Kaori Matsumoto': const PlayerLook(2, Hair.bun, _b),
    'Mashu Baker': const PlayerLook(2, Hair.short, _b),
    'Akira Sone': const PlayerLook(2, Hair.bun, _b),
    'Chizuru Arai': const PlayerLook(2, Hair.bun, _b),
    'Idalys Ortiz': const PlayerLook(5, Hair.bun, _b),
    'Driulis González': const PlayerLook(4, Hair.bun, _b),
    'Robert Van de Walle': const PlayerLook(1, Hair.short, _br, Beard.mustache),
    'Wilhelm Ruska': const PlayerLook(1, Hair.short, _bl),
    'Hidehiko Yoshida': const PlayerLook(2, Hair.short, _b),
    'Milica Mandić': const PlayerLook(1, Hair.bun, _br),
    'Bianca Walkden': const PlayerLook(1, Hair.bun, _bl),
    'Kim So-hui': const PlayerLook(2, Hair.bun, _b),
    'Oh Hye-ri': const PlayerLook(2, Hair.bun, _b),
    'Panipak Wongpattanakit': const PlayerLook(3, Hair.bun, _b),
    'Matea Jelić': const PlayerLook(1, Hair.bun, _br),
    'Maksim Khramtsov': const PlayerLook(1, Hair.short, _br),
    'Vladislav Larin': const PlayerLook(1, Hair.short, _br),
    'Sebastián Crismanich': const PlayerLook(1, Hair.short, _b),
    'Carlo Molfetta': const PlayerLook(1, Hair.short, _b, Beard.stubble),
    'Kim Kyong-hun': const PlayerLook(2, Hair.short, _b),
    'Pascal Gentil': const PlayerLook(5, Hair.bald, _b),
    'Sarah Stevenson': const PlayerLook(1, Hair.bun, _br),
    'Ángel Matos': const PlayerLook(4, Hair.short, _b),
    'Zhao Shuai': const PlayerLook(2, Hair.short, _b),
    'Chen Zhong': const PlayerLook(2, Hair.bun, _b),
    'Mark López': const PlayerLook(2, Hair.short, _b),
    'Diana López': const PlayerLook(2, Hair.bun, _b),
    'Rohullah Nikpai': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Aaron Cook': const PlayerLook(1, Hair.short, _br),
    'Lutalo Muhammad': const PlayerLook(5, Hair.short, _b),

    // Genç yıldızlar
    'Arda Güler': const PlayerLook(2, Hair.curly, _b),
    'Kenan Yıldız': const PlayerLook(2, Hair.short, _b),
    'Endrick': const PlayerLook(4, Hair.buzz, _b),
    'Pau Cubarsí': const PlayerLook(1, Hair.short, _br),
    'Warren Zaïre-Emery': const PlayerLook(5, Hair.buzz, _b),
    'Alejandro Garnacho': const PlayerLook(2, Hair.slick, _b),
    'Kobbie Mainoo': const PlayerLook(5, Hair.curly, _b),
    'Désiré Doué': const PlayerLook(5, Hair.buzz, _b),
    'Estêvão': const PlayerLook(4, Hair.curly, _b),
    'Leny Yoro': const PlayerLook(5, Hair.buzz, _b),
    'Mathys Tel': const PlayerLook(5, Hair.curly, _b),
    'Can Uzun': const PlayerLook(2, Hair.short, _br),
    'Semih Kılıçsoy': const PlayerLook(2, Hair.short, _b),
    'Franco Mastantuono': const PlayerLook(2, Hair.long, _br),
    'Lennart Karl': const PlayerLook(1, Hair.short, _br),
    'Jorrel Hato': const PlayerLook(5, Hair.buzz, _b),
    'Xavi Simons': const PlayerLook(3, Hair.curly, _b),
    'Joško Gvardiol': const PlayerLook(1, Hair.buzz, _br),
    'Michael Olise': const PlayerLook(4, Hair.short, _b),
    'Archie Gray': const PlayerLook(1, Hair.short, _br),
    'Rayan Cherki': const PlayerLook(3, Hair.curly, _b, Beard.stubble),
    // Gol kralları
    'Robert Lewandowski': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Romário': const PlayerLook(4, Hair.buzz, _b),
    'Eusébio': const PlayerLook(6, Hair.short, _b),
    'Miroslav Klose': const PlayerLook(1, Hair.short, _br),
    'Luis Suárez': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Zlatan Ibrahimović': const PlayerLook(2, Hair.bun, _b, Beard.full),
    'Karim Benzema': const PlayerLook(3, Hair.buzz, _b, Beard.full),
    'Alan Shearer': const PlayerLook(1, Hair.receding, _br),
    'Mauro Icardi': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    // Kaleciler
    'Manuel Neuer': const PlayerLook(1, Hair.short, _bl),
    'Iker Casillas': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Peter Schmeichel': const PlayerLook(1, Hair.short, _bl),
    'Oliver Kahn': const PlayerLook(1, Hair.short, _bl),
    'Mert Günok': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Fernando Muslera': const PlayerLook(2, Hair.long, _br, Beard.stubble, Acc.headband),
    'Dino Zoff': const PlayerLook(1, Hair.short, _b),
    'Gordon Banks': const PlayerLook(1, Hair.receding, _br),
    'Jan Oblak': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Emiliano Martínez': const PlayerLook(2, Hair.short, _b, Beard.full),
    'Marc-André ter Stegen': const PlayerLook(1, Hair.short, _bl),
    'Yassine Bounou': const PlayerLook(3, Hair.buzz, _b, Beard.full),
    'Petr Čech': const PlayerLook(1, Hair.short, _br),
    // Teknik direktörler
    'Pep Guardiola': const PlayerLook(1, Hair.bald, _br, Beard.stubble),
    'Sir Alex Ferguson': const PlayerLook(1, Hair.receding, 'gray'),
    'José Mourinho': const PlayerLook(1, Hair.short, 'gray'),
    'Carlo Ancelotti': const PlayerLook(1, Hair.receding, 'gray'),
    'Jürgen Klopp': const PlayerLook(1, Hair.short, _bl, Beard.full),
    'Fatih Terim': const PlayerLook(1, Hair.slick, 'gray'),
    'Arsène Wenger': const PlayerLook(1, Hair.short, 'gray'),
    'Arrigo Sacchi': const PlayerLook(1, Hair.receding, 'gray'),
    'Diego Simeone': const PlayerLook(2, Hair.slick, _b),
    'Luis Enrique': const PlayerLook(2, Hair.bald, _br, Beard.stubble),
    'Mircea Lucescu': const PlayerLook(1, Hair.receding, 'gray'),
    'Marcelo Bielsa': const PlayerLook(1, Hair.short, 'gray'),
    'Antonio Conte': const PlayerLook(1, Hair.short, _b),
    'Mikel Arteta': const PlayerLook(2, Hair.slick, _b),
    'Rinus Michels': const PlayerLook(1, Hair.short, 'gray'),
    'Vicente del Bosque': const PlayerLook(1, Hair.receding, 'gray', Beard.mustache),
    'Xabi Alonso': const PlayerLook(2, Hair.slick, _br, Beard.full),
    'Ernst Happel': const PlayerLook(1, Hair.slick, 'gray'),
    'Mustafa Denizli': const PlayerLook(1, Hair.short, 'gray', Beard.mustache),
    // Voleybol
    'Karch Kiraly': const PlayerLook(1, Hair.short, _br),
    'Giba': const PlayerLook(3, Hair.buzz, _b),
    'Zhu Ting': const PlayerLook(2, Hair.bun, _b),
    'Ebrar Karakurt': const PlayerLook(2, Hair.buzz, _bl),
    'Zehra Güneş': const PlayerLook(2, Hair.bun, _br),
    'Naz Aydemir Akyol': const PlayerLook(2, Hair.bun, _br),
    'Paola Egonu': const PlayerLook(5, Hair.bun, _b),
    'Wilfredo León': const PlayerLook(5, Hair.buzz, _b),
    "Earvin N'Gapeth": const PlayerLook(4, Hair.short, _b, Beard.stubble),
    'Ivan Zaytsev': const PlayerLook(1, Hair.buzz, _br, Beard.full),
    'Sergio Santos': const PlayerLook(3, Hair.buzz, _b),
    'Kim Yeon-koung': const PlayerLook(2, Hair.bun, _b),
    'Gabi Guimarães': const PlayerLook(3, Hair.bun, _b),
    'Tijana Bošković': const PlayerLook(1, Hair.bun, _br),
    'Misty May-Treanor': const PlayerLook(2, Hair.bun, _bl),
    'Kerri Walsh Jennings': const PlayerLook(1, Hair.bun, _bl),
    'Yuji Nishida': const PlayerLook(2, Hair.short, _b),
    'Matt Anderson': const PlayerLook(1, Hair.short, _br),
    'Hande Baladın': const PlayerLook(2, Hair.bun, _br),
    'Meliha İsmailoğlu': const PlayerLook(2, Hair.bun, _b),
    'Cansu Özbay': const PlayerLook(2, Hair.bun, _br),
    'Gizem Örge': const PlayerLook(2, Hair.bun, _br),
    'Neriman Özsoy': const PlayerLook(2, Hair.bun, _br),
    'Bartosz Kurek': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Simone Giannelli': const PlayerLook(1, Hair.short, _br),
    'Lorenzo Bernardi': const PlayerLook(1, Hair.short, _br),
    'Regla Torres': const PlayerLook(5, Hair.bun, _b),
    'Logan Tom': const PlayerLook(3, Hair.bun, _b),
    // Eskrim
    'Aladár Gerevich': const PlayerLook(1, Hair.slick, _br),
    'Edoardo Mangiarotti': const PlayerLook(1, Hair.slick, _b),
    'Valentina Vezzali': const PlayerLook(2, Hair.bun, _b),
    'Áron Szilágyi': const PlayerLook(1, Hair.short, _br),
    'Ramón Fonst': const PlayerLook(2, Hair.slick, _b, Beard.mustache),
    "Christian d'Oriola": const PlayerLook(1, Hair.slick, _br),
    'Stanislav Pozdnyakov': const PlayerLook(1, Hair.short, _br),
    'Mariel Zagunis': const PlayerLook(1, Hair.bun, _bl),
    'Inna Deriglazova': const PlayerLook(1, Hair.bun, _br),
    'Lee Kiefer': const PlayerLook(2, Hair.bun, _b),
    'Romain Cannone': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Daniele Garozzo': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Ruben Limardo': const PlayerLook(3, Hair.short, _b),
    'Sofya Velikaya': const PlayerLook(1, Hair.bun, _b),
    'Olga Kharlan': const PlayerLook(1, Hair.bun, _bl),
    'Oh Sang-uk': const PlayerLook(2, Hair.short, _b),
    'Gu Bon-gil': const PlayerLook(2, Hair.short, _b),
    'Cheung Ka-long': const PlayerLook(2, Hair.short, _b),
    'Nathalie Moellhausen': const PlayerLook(1, Hair.bun, _br),
    'Elisa Di Francisca': const PlayerLook(2, Hair.bun, _b),
    'Paolo Pizzo': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Rudolf Kárpáti': const PlayerLook(1, Hair.slick, _b),
    'Ilona Elek': const PlayerLook(1, Hair.bun, _br),
    'Nedo Nadi': const PlayerLook(1, Hair.slick, _b, Beard.mustache),
    'Philippe Riboud': const PlayerLook(1, Hair.short, _br),
    'Laura Flessel': const PlayerLook(5, Hair.bun, _b),
    'Enzo Lefort': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Alexander Massialas': const PlayerLook(1, Hair.short, _br),
    'Vivian Kong': const PlayerLook(2, Hair.bun, _b),
    'Sára Kun': const PlayerLook(1, Hair.bun, _br),
    // Halter
    'Halil Mutlu': const PlayerLook(2, Hair.short, _b),
    'Nurcan Taylan': const PlayerLook(2, Hair.bun, _b),
    'Taner Sağır': const PlayerLook(2, Hair.short, _b),
    'Lasha Talakhadze': const PlayerLook(2, Hair.buzz, _b, Beard.full),
    'Pyrros Dimas': const PlayerLook(2, Hair.short, _b),
    'Lü Xiaojun': const PlayerLook(2, Hair.short, _b),
    'Shi Zhiyong': const PlayerLook(2, Hair.short, _b),
    'Hossein Rezazadeh': const PlayerLook(2, Hair.short, _b, Beard.full),
    'Vasily Alekseyev': const PlayerLook(1, Hair.short, _br),
    'Tommy Kono': const PlayerLook(2, Hair.short, _b),
    'Leonid Taranenko': const PlayerLook(1, Hair.short, _br),
    'Hidilyn Diaz': const PlayerLook(3, Hair.bun, _b),
    'Tatiana Kashirina': const PlayerLook(1, Hair.bun, _br),
    'Li Wenwen': const PlayerLook(2, Hair.bun, _b),
    'Hou Zhihui': const PlayerLook(2, Hair.bun, _b),
    'Akakios Kakiasvili': const PlayerLook(2, Hair.short, _b),
    'Karlos Nasar': const PlayerLook(1, Hair.buzz, _b),
    'Mohamed Ehab': const PlayerLook(3, Hair.short, _b, Beard.stubble),
    'Sevdalin Minchev': const PlayerLook(1, Hair.short, _br),
    'Yurik Vardanyan': const PlayerLook(2, Hair.short, _b, Beard.mustache),
    'Andrei Chemerkin': const PlayerLook(1, Hair.buzz, _br),
    'Ilya Ilyin': const PlayerLook(2, Hair.buzz, _b),
    'Rim Jong-sim': const PlayerLook(2, Hair.bun, _b),
    'Chen Lijun': const PlayerLook(2, Hair.short, _b),
    'Sukanya Srisurat': const PlayerLook(3, Hair.bun, _b),
    'Sibel Özkan': const PlayerLook(2, Hair.bun, _b),
    'Daniyar İsmayilov': const PlayerLook(2, Hair.buzz, _b, Beard.stubble),
    'Muhammed Furkan Özbek': const PlayerLook(2, Hair.short, _b),
    'Behdad Salimi': const PlayerLook(2, Hair.buzz, _b, Beard.full),
    // Cimnastik
    'Nadia Comăneci': const PlayerLook(1, Hair.bun, _br),
    'Larisa Latynina': const PlayerLook(1, Hair.bun, _br),
    'Kōhei Uchimura': const PlayerLook(2, Hair.short, _b),
    'Ferhat Arıcan': const PlayerLook(2, Hair.short, _b),
    'Adem Asil': const PlayerLook(2, Hair.short, _b),
    'İbrahim Çolak': const PlayerLook(2, Hair.short, _b),
    'Olga Korbut': const PlayerLook(1, Hair.bun, _br),
    'Vitaly Scherbo': const PlayerLook(1, Hair.short, _br),
    'Nikolai Andrianov': const PlayerLook(1, Hair.short, _br),
    'Sawao Kato': const PlayerLook(2, Hair.short, _b),
    'Věra Čáslavská': const PlayerLook(1, Hair.bun, _bl),
    'Svetlana Khorkina': const PlayerLook(1, Hair.bun, _br),
    'Daiki Hashimoto': const PlayerLook(2, Hair.short, _b),
    'Rebeca Andrade': const PlayerLook(5, Hair.bun, _b),
    'Aliya Mustafina': const PlayerLook(2, Hair.bun, _b),
    'Max Whitlock': const PlayerLook(1, Hair.short, _br),
    'Kim Zmeskal': const PlayerLook(1, Hair.bun, _br),
    'Sunisa Lee': const PlayerLook(2, Hair.bun, _b),
    'Oksana Chusovitina': const PlayerLook(1, Hair.bun, _br),
    'Mary Lou Retton': const PlayerLook(1, Hair.short, _br),
    'Shannon Miller': const PlayerLook(1, Hair.bun, _br),
    'Gabby Douglas': const PlayerLook(5, Hair.bun, _b),
    'Aly Raisman': const PlayerLook(1, Hair.bun, _br),
    'Li Ning': const PlayerLook(2, Hair.short, _b),
    'Alexei Nemov': const PlayerLook(1, Hair.short, _br),
    'Epke Zonderland': const PlayerLook(1, Hair.short, _bl),
    'Oleg Verniaiev': const PlayerLook(1, Hair.short, _br),
    'Göksu Üçtaş Şanlı': const PlayerLook(2, Hair.bun, _br),
    'Ahmet Önder': const PlayerLook(2, Hair.short, _b),
    // Buz hokeyi
    'Mario Lemieux': const PlayerLook(1, Hair.short, _br),
    'Gordie Howe': const PlayerLook(1, Hair.short, _br),
    'Bobby Orr': const PlayerLook(1, Hair.short, _br),
    'Sidney Crosby': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Alexander Ovechkin': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Connor McDavid': const PlayerLook(1, Hair.short, _br),
    'Jaromír Jágr': const PlayerLook(1, Hair.long, _br),
    'Maurice Richard': const PlayerLook(1, Hair.slick, _b),
    'Patrick Roy': const PlayerLook(1, Hair.short, _br),
    'Dominik Hašek': const PlayerLook(1, Hair.short, _br),
    'Vladislav Tretiak': const PlayerLook(1, Hair.short, _br),
    'Nicklas Lidström': const PlayerLook(1, Hair.short, _bl),
    'Teemu Selänne': const PlayerLook(1, Hair.short, _bl),
    'Pavel Datsyuk': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Auston Matthews': const PlayerLook(1, Hair.short, _br, Beard.mustache),
    'Nathan MacKinnon': const PlayerLook(1, Hair.short, _br),
    'Hayley Wickenheiser': const PlayerLook(1, Hair.bun, _bl),
    'Marie-Philip Poulin': const PlayerLook(1, Hair.bun, _br),
    'Mark Messier': const PlayerLook(1, Hair.receding, _br),
    'Jean Béliveau': const PlayerLook(1, Hair.slick, _b),
    'Bobby Hull': const PlayerLook(1, Hair.short, _bl),
    'Guy Lafleur': const PlayerLook(1, Hair.long, _bl),
    'Steve Yzerman': const PlayerLook(1, Hair.short, _br),
    'Joe Sakic': const PlayerLook(1, Hair.short, _br),
    'Martin Brodeur': const PlayerLook(1, Hair.short, _br),
    'Peter Forsberg': const PlayerLook(1, Hair.short, _bl),
    'Sergei Fedorov': const PlayerLook(1, Hair.short, _br),
    'Henrik Lundqvist': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Leon Draisaitl': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    // Hentbol
    'Nikola Karabatić': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Mikkel Hansen': const PlayerLook(1, Hair.long, _br, Beard.full),
    'Ivano Balić': const PlayerLook(1, Hair.short, _br),
    'Talant Dujshebaev': const PlayerLook(2, Hair.receding, _b),
    'Thierry Omeyer': const PlayerLook(1, Hair.bald, _br),
    'Niklas Landin': const PlayerLook(1, Hair.short, _br, Beard.full),
    'Domagoj Duvnjak': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Mathias Gidsel': const PlayerLook(1, Hair.short, _bl),
    'Sander Sagosen': const PlayerLook(1, Hair.short, _bl, Beard.stubble),
    'Aron Pálmarsson': const PlayerLook(1, Hair.short, _br, Beard.full),
    'Daniel Narcisse': const PlayerLook(5, Hair.buzz, _b),
    'Uwe Gensheimer': const PlayerLook(1, Hair.short, _br),
    'Kiril Lazarov': const PlayerLook(1, Hair.short, _b, Beard.stubble),
    'Laszlo Nagy': const PlayerLook(1, Hair.short, _br),
    'Anja Andersen': const PlayerLook(1, Hair.bun, _bl),
    'Cristina Neagu': const PlayerLook(1, Hair.bun, _br),
    'Stine Oftedal': const PlayerLook(1, Hair.bun, _bl),
    'Nora Mørk': const PlayerLook(1, Hair.bun, _bl),
    'Dika Mem': const PlayerLook(5, Hair.buzz, _b),
    'Remili Ludovic': const PlayerLook(3, Hair.short, _b),
    'Jackson Richardson': const PlayerLook(5, Hair.long, _b),
    'Magnus Wislander': const PlayerLook(1, Hair.short, _bl),
    'Stefan Lövgren': const PlayerLook(1, Hair.short, _bl),
    'Iker Romero': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Luc Abalo': const PlayerLook(5, Hair.buzz, _b),
    'Andreas Wolff': const PlayerLook(1, Hair.short, _br, Beard.full),
    'Alex Dujshebaev': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Doğan Ali Kazdal': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Yasemin Güler': const PlayerLook(2, Hair.bun, _b),
    'Heidi Løke': const PlayerLook(1, Hair.bun, _bl),
    // Sutopu
    'Dezső Gyarmati': const PlayerLook(1, Hair.slick, _br),
    'Tibor Benedek': const PlayerLook(1, Hair.short, _br),
    'Manuel Estiarte': const PlayerLook(2, Hair.short, _b),
    'Tamás Kásás': const PlayerLook(1, Hair.short, _br),
    'Filip Filipović': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Dušan Mandić': const PlayerLook(1, Hair.short, _br),
    'Felipe Perrone': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Aleksandar Šapić': const PlayerLook(1, Hair.short, _br),
    'Ratko Rudić': const PlayerLook(1, Hair.receding, _br),
    'Maggie Steffens': const PlayerLook(1, Hair.bun, _br),
    'Brenda Villa': const PlayerLook(3, Hair.bun, _b),
    'Tony Azevedo': const PlayerLook(2, Hair.short, _b),
    'Pietro Figlioli': const PlayerLook(2, Hair.short, _b),
    'Dénes Varga': const PlayerLook(1, Hair.short, _br),
    'Francesco Di Fulvio': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Gergely Kiss': const PlayerLook(1, Hair.short, _br),
    'Ashleigh Johnson': const PlayerLook(5, Hair.bun, _b),
    'Stefano Tempesti': const PlayerLook(1, Hair.short, _br),
    'Viktor Nagy': const PlayerLook(1, Hair.short, _br),
    'Bea Ortiz': const PlayerLook(2, Hair.bun, _br),
    'Ferenc Szívós': const PlayerLook(1, Hair.short, _br),
    'Igor Milanović': const PlayerLook(1, Hair.short, _br),
    'Alessandro Campagna': const PlayerLook(1, Hair.short, _br),
    'Vanja Udovičić': const PlayerLook(1, Hair.short, _br),
    'Nikola Jakšić': const PlayerLook(1, Hair.short, _br),
    'Sandro Sukno': const PlayerLook(1, Hair.short, _br),
    'Josip Pavić': const PlayerLook(1, Hair.short, _br, Beard.full),
    'Kaleigh Gilchrist': const PlayerLook(1, Hair.bun, _bl),
    'Rita Keszthelyi': const PlayerLook(1, Hair.bun, _br),
    'Laura Ester': const PlayerLook(2, Hair.bun, _br),
    // Kayak (kar)
    'Ingemar Stenmark': const PlayerLook(1, Hair.short, _br),
    'Mikaela Shiffrin': const PlayerLook(1, Hair.bun, _br),
    'Lindsey Vonn': const PlayerLook(1, Hair.long, _bl),
    'Marcel Hirscher': const PlayerLook(1, Hair.short, _br),
    'Hermann Maier': const PlayerLook(1, Hair.short, _br),
    'Alberto Tomba': const PlayerLook(1, Hair.short, _b),
    'Jean-Claude Killy': const PlayerLook(1, Hair.short, _br),
    'Marit Bjørgen': const PlayerLook(1, Hair.bun, _bl),
    'Bjørn Dæhlie': const PlayerLook(1, Hair.short, _bl),
    'Ole Einar Bjørndalen': const PlayerLook(1, Hair.short, _br),
    'Johannes Høsflot Klæbo': const PlayerLook(1, Hair.short, _bl),
    'Aksel Lund Svindal': const PlayerLook(1, Hair.short, _bl),
    'Lasse Kjus': const PlayerLook(1, Hair.short, _bl),
    'Janica Kostelić': const PlayerLook(1, Hair.bun, _bl),
    'Annemarie Moser-Pröll': const PlayerLook(1, Hair.bun, _br),
    'Bode Miller': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Marco Odermatt': const PlayerLook(1, Hair.short, _br),
    'Tina Maze': const PlayerLook(1, Hair.bun, _br),
    'Kjetil André Aamodt': const PlayerLook(1, Hair.short, _bl),
    'Petra Vlhová': const PlayerLook(1, Hair.bun, _br),
    'Toni Sailer': const PlayerLook(1, Hair.slick, _b),
    'Franz Klammer': const PlayerLook(1, Hair.short, _bl),
    'Pirmin Zurbriggen': const PlayerLook(1, Hair.short, _br),
    'Vreni Schneider': const PlayerLook(1, Hair.bun, _br),
    'Katja Seizinger': const PlayerLook(1, Hair.bun, _bl),
    'Anja Pärson': const PlayerLook(1, Hair.bun, _bl),
    'Didier Cuche': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Sofia Goggia': const PlayerLook(1, Hair.long, _br),
    'Henrik Kristoffersen': const PlayerLook(1, Hair.short, _bl),
    'Therese Johaug': const PlayerLook(1, Hair.bun, _bl),
    // Paten
    'Eric Heiden': const PlayerLook(1, Hair.short, _br),
    'Sven Kramer': const PlayerLook(1, Hair.short, _bl),
    'Ireen Wüst': const PlayerLook(1, Hair.bun, _bl),
    'Bonnie Blair': const PlayerLook(1, Hair.short, _br),
    'Claudia Pechstein': const PlayerLook(1, Hair.short, _br),
    'Apolo Ohno': const PlayerLook(2, Hair.long, _b, Beard.goatee),
    'Viktor Ahn': const PlayerLook(2, Hair.short, _b),
    'Arianna Fontana': const PlayerLook(1, Hair.bun, _br),
    'Yuzuru Hanyu': const PlayerLook(2, Hair.short, _b),
    'Kim Yuna': const PlayerLook(2, Hair.bun, _b),
    'Katarina Witt': const PlayerLook(1, Hair.long, _br),
    'Evgeni Plushenko': const PlayerLook(1, Hair.long, _bl),
    'Nathan Chen': const PlayerLook(2, Hair.short, _b),
    'Scott Hamilton': const PlayerLook(1, Hair.short, _br),
    'Sonja Henie': const PlayerLook(1, Hair.short, _bl),
    'Irina Rodnina': const PlayerLook(1, Hair.short, _br),
    'Tessa Virtue': const PlayerLook(1, Hair.bun, _br),
    'Kjeld Nuis': const PlayerLook(1, Hair.short, _bl),
    'Nao Kodaira': const PlayerLook(2, Hair.bun, _b),
    'Jordan Stolz': const PlayerLook(1, Hair.short, _bl),
    'Gunda Niemann-Stirnemann': const PlayerLook(1, Hair.short, _bl),
    'Johann Olav Koss': const PlayerLook(1, Hair.short, _bl),
    'Lidia Skoblikova': const PlayerLook(1, Hair.short, _br),
    'Marc Gagnon': const PlayerLook(1, Hair.short, _br),
    'Choi Min-jeong': const PlayerLook(2, Hair.bun, _b),
    'Alina Zagitova': const PlayerLook(1, Hair.bun, _br),
    'Tara Lipinski': const PlayerLook(1, Hair.bun, _br),
    'Brian Boitano': const PlayerLook(1, Hair.short, _br),
    'Patrick Chan': const PlayerLook(2, Hair.short, _b),
    'Shoma Uno': const PlayerLook(2, Hair.short, _b),
    // Okculuk
    'Yasemin Anagöz': const PlayerLook(2, Hair.bun, _b),
    'Natalia Avdeeva': const PlayerLook(1, Hair.bun, _br),
    'Kim Woo-jin': const PlayerLook(2, Hair.short, _b),
    'An San': const PlayerLook(2, Hair.buzz, _b),
    'Lim Si-hyeon': const PlayerLook(2, Hair.bun, _b),
    'Kim Soo-nyung': const PlayerLook(2, Hair.short, _b),
    'Darrell Pace': const PlayerLook(1, Hair.short, _br),
    'Brady Ellison': const PlayerLook(1, Hair.short, _br, Beard.full),
    'Mauro Nespoli': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Marco Galiazzo': const PlayerLook(1, Hair.short, _br),
    'Ku Bon-chan': const PlayerLook(2, Hair.short, _b),
    'Deepika Kumari': const PlayerLook(3, Hair.bun, _b),
    'Ki Bo-bae': const PlayerLook(2, Hair.bun, _b),
    'Park Sung-hyun': const PlayerLook(2, Hair.short, _b),
    'Florian Unruh': const PlayerLook(1, Hair.short, _br),
    'Sjef van den Berg': const PlayerLook(1, Hair.short, _bl),
    'Steve Wijler': const PlayerLook(1, Hair.short, _bl),
    'Justin Huish': const PlayerLook(1, Hair.long, _br),
    'Mackenzie Brown': const PlayerLook(1, Hair.bun, _bl),
    'Hubert Van Innis': const PlayerLook(1, Hair.short, _br, Beard.full),
    'Simon Fairweather': const PlayerLook(1, Hair.short, _br),
    'Viktor Ruban': const PlayerLook(1, Hair.short, _br),
    'Oh Jin-hyek': const PlayerLook(2, Hair.short, _b),
    'Kang Chae-young': const PlayerLook(2, Hair.bun, _b),
    'Zhang Juanjuan': const PlayerLook(2, Hair.bun, _b),
    'Gülnaz Coşkun': const PlayerLook(2, Hair.bun, _b),
    'Fatih Bozlar': const PlayerLook(2, Hair.short, _b),
    'Ayşe Bera Süzer': const PlayerLook(2, Hair.bun, _br),
    'Mathias Fullerton': const PlayerLook(1, Hair.short, _bl),
    // Bisiklet
    'Eddy Merckx': const PlayerLook(1, Hair.short, _br),
    'Bernard Hinault': const PlayerLook(1, Hair.short, _br),
    'Miguel Induráin': const PlayerLook(2, Hair.short, _b),
    'Jacques Anquetil': const PlayerLook(1, Hair.short, _bl),
    'Fausto Coppi': const PlayerLook(1, Hair.slick, _b),
    'Tadej Pogačar': const PlayerLook(1, Hair.short, _br),
    'Jonas Vingegaard': const PlayerLook(1, Hair.short, _bl),
    'Chris Froome': const PlayerLook(1, Hair.short, _br),
    'Mark Cavendish': const PlayerLook(1, Hair.short, _br),
    'Peter Sagan': const PlayerLook(1, Hair.long, _br, Beard.goatee),
    'Wout van Aert': const PlayerLook(1, Hair.short, _bl),
    'Mathieu van der Poel': const PlayerLook(1, Hair.short, _br),
    'Remco Evenepoel': const PlayerLook(1, Hair.short, _br),
    'Marianne Vos': const PlayerLook(1, Hair.bun, _bl),
    'Chris Hoy': const PlayerLook(1, Hair.buzz, _br),
    'Jason Kenny': const PlayerLook(1, Hair.short, _br),
    'Laura Kenny': const PlayerLook(1, Hair.bun, 'ginger'),
    'Greg LeMond': const PlayerLook(1, Hair.short, _bl),
    'Ahmet Örken': const PlayerLook(2, Hair.short, _b),
    'Primož Roglič': const PlayerLook(1, Hair.short, _br),
    'Lance Armstrong': const PlayerLook(1, Hair.short, _br),
    'Alberto Contador': const PlayerLook(2, Hair.short, _b),
    'Vincenzo Nibali': const PlayerLook(1, Hair.short, _b),
    'Marco Pantani': const PlayerLook(1, Hair.bald, _b, Beard.goatee),
    'Fabian Cancellara': const PlayerLook(1, Hair.short, _br),
    'Bradley Wiggins': const PlayerLook(1, Hair.short, _br, Beard.full),
    'Geraint Thomas': const PlayerLook(1, Hair.short, _br),
    'Tom Boonen': const PlayerLook(1, Hair.short, _br),
    'Annemiek van Vleuten': const PlayerLook(1, Hair.bun, _bl),
    'Elia Viviani': const PlayerLook(1, Hair.short, _br),
    // Kurek / kano
    'Steve Redgrave': const PlayerLook(1, Hair.short, _br),
    'Matthew Pinsent': const PlayerLook(1, Hair.short, _br),
    'Elisabeta Lipă': const PlayerLook(1, Hair.bun, _br),
    'Pertti Karppinen': const PlayerLook(1, Hair.short, _bl, Beard.full),
    'Mahé Drysdale': const PlayerLook(1, Hair.short, _bl),
    'Hamish Bond': const PlayerLook(1, Hair.short, _br),
    'Eric Murray': const PlayerLook(1, Hair.bald, _br),
    'Kim Brennan': const PlayerLook(1, Hair.bun, _bl),
    'Ekaterina Karsten': const PlayerLook(1, Hair.bun, _bl),
    'Oliver Zeidler': const PlayerLook(1, Hair.short, _bl),
    'Helen Glover': const PlayerLook(1, Hair.bun, _bl),
    'Birgit Fischer': const PlayerLook(1, Hair.short, _bl),
    'Gert Fredriksson': const PlayerLook(1, Hair.slick, _br),
    'Isaquias Queiroz': const PlayerLook(4, Hair.buzz, _b),
    'Lisa Carrington': const PlayerLook(2, Hair.bun, _b),
    'Sebastian Brendel': const PlayerLook(1, Hair.short, _br),
    'Adam van Koeverden': const PlayerLook(1, Hair.short, _br),
    'Tony Estanguet': const PlayerLook(1, Hair.short, _br),
    'Danuta Kozák': const PlayerLook(1, Hair.bun, _br),
    'Jessica Fox': const PlayerLook(1, Hair.bun, _br),
    'Jack Beresford': const PlayerLook(1, Hair.slick, _br),
    'Vyacheslav Ivanov': const PlayerLook(1, Hair.short, _bl),
    'Thomas Lange': const PlayerLook(1, Hair.short, _br),
    'Xeno Müller': const PlayerLook(1, Hair.short, _br),
    "Paul O'Donovan": const PlayerLook(1, Hair.short, 'ginger'),
    'Martin Sinković': const PlayerLook(1, Hair.short, _br, Beard.full),
    'Max Rendschmidt': const PlayerLook(1, Hair.short, _br),
    'Knut Holmann': const PlayerLook(1, Hair.short, _bl),
    'Marcus Walz': const PlayerLook(1, Hair.short, _br),
    'Emma Twigg': const PlayerLook(1, Hair.bun, _bl),
    // Curling
    'Kevin Martin': const PlayerLook(1, Hair.short, _br),
    'Brad Gushue': const PlayerLook(1, Hair.short, _br, Beard.full),
    'Niklas Edin': const PlayerLook(1, Hair.short, _br, Beard.full),
    'Anna Hasselborg': const PlayerLook(1, Hair.bun, _bl),
    'Jennifer Jones': const PlayerLook(1, Hair.bun, _br),
    'Eve Muirhead': const PlayerLook(1, Hair.bun, 'ginger'),
    'Thomas Ulsrud': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Rachel Homan': const PlayerLook(1, Hair.bun, _br),
    'John Shuster': const PlayerLook(1, Hair.short, _br, Beard.full),
    'Bruce Mouat': const PlayerLook(1, Hair.short, _br, Beard.full),
    'Silvana Tirinzoni': const PlayerLook(1, Hair.bun, _br),
    'Peja Lindholm': const PlayerLook(1, Hair.short, _bl),
    'Pål Trulsen': const PlayerLook(1, Hair.receding, _br, Beard.mustache),
    'Mirjam Ott': const PlayerLook(1, Hair.bun, _br),
    'Rhona Martin': const PlayerLook(1, Hair.short, _br),
    'Satsuki Fujisawa': const PlayerLook(2, Hair.bun, _b),
    'Kim Eun-jung': const PlayerLook(2, Hair.bun, _b),
    'Stefania Constantini': const PlayerLook(1, Hair.bun, _br),
    'Amos Mosaner': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Glenn Howard': const PlayerLook(1, Hair.receding, _br),
    'Ernie Richardson': const PlayerLook(1, Hair.slick, _br),
    'Sandra Schmirler': const PlayerLook(1, Hair.short, _br),
    'Brad Jacobs': const PlayerLook(1, Hair.short, _br, Beard.full),
    'Kaitlyn Lawes': const PlayerLook(1, Hair.bun, _br),
    'John Morris': const PlayerLook(1, Hair.short, _br),
    'David Murdoch': const PlayerLook(1, Hair.short, _br),
    'Torger Nergård': const PlayerLook(1, Hair.short, _bl, Beard.full),
    'Yannick Schwaller': const PlayerLook(1, Hair.short, _br),
    'Dilşat Yıldız': const PlayerLook(2, Hair.bun, _b),
    'Uğurcan Karagöz': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    // Süper Lig ve efsaneleri
    'Davinson Sánchez': const PlayerLook(5, Hair.short, _b),
    'Wilfried Singo': const PlayerLook(6, Hair.buzz, _b),
    'Ismail Jakobs': const PlayerLook(5, Hair.short, _b, Beard.stubble),
    'Eren Elmalı': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Gabriel Sara': const PlayerLook(2, Hair.short, _br, Beard.stubble),
    'Yunus Akgün': const PlayerLook(2, Hair.short, _b),
    'Jayden Oosterwolde': const PlayerLook(5, Hair.curly, _b),
    'Çağlar Söyüncü': const PlayerLook(2, Hair.long, _br, Beard.full),
    'Mert Müldür': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Archie Brown': const PlayerLook(5, Hair.curly, _b, Beard.stubble),
    'İsmail Yüksek': const PlayerLook(2, Hair.buzz, _b, Beard.stubble),
    'Dorgeles Nene': const PlayerLook(6, Hair.buzz, _b),
    'Emmanuel Agbadou': const PlayerLook(6, Hair.short, _b, Beard.goatee),
    'Tiago Djaló': const PlayerLook(5, Hair.curly, _b),
    'Amir Murillo': const PlayerLook(5, Hair.short, _b, Beard.full),
    'Rıdvan Yılmaz': const PlayerLook(2, Hair.slick, _br),
    'Salih Özcan': const PlayerLook(2, Hair.short, _b, Beard.full),
    'Václav Černý': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Ernest Poku': const PlayerLook(5, Hair.curly, _b),
    'Oh Hyeon-gyu': const PlayerLook(2, Hair.short, _b),
    'Hakan Şükür': const PlayerLook(2, Hair.short, _b),
    'Cláudio Taffarel': const PlayerLook(1, Hair.short, _bl),
    'Harald Schumacher': const PlayerLook(1, Hair.curly, _bl),
    'Engin İpekoğlu': const PlayerLook(2, Hair.short, _b, Beard.mustache),
    'Fatih Akyel': const PlayerLook(2, Hair.buzz, _b),
    'Hakan Ünsal': const PlayerLook(2, Hair.short, _b),
    'Servet Çetin': const PlayerLook(2, Hair.long, _b),
    'Rıza Çalımbay': const PlayerLook(2, Hair.short, _br, Beard.mustache),
    'Okan Buruk': const PlayerLook(2, Hair.slick, _b),
    'Selçuk İnan': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Wesley Sneijder': const PlayerLook(1, Hair.buzz, _b),
    'Ümit Karan': const PlayerLook(2, Hair.long, _b, Beard.stubble),
    'Recep Çetin': const PlayerLook(2, Hair.short, _b, Beard.mustache),
    // Dünya futbolu
    'Mike Maignan': const PlayerLook(6, Hair.bald, _b, Beard.goatee),
    'Marquinhos': const PlayerLook(3, Hair.short, _b, Beard.stubble),
    'Antonio Rüdiger': const PlayerLook(6, Hair.buzz, _b, Beard.full),
    'Alessandro Bastoni': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Trent Alexander-Arnold': const PlayerLook(4, Hair.short, _b, Beard.stubble),
    'Theo Hernández': const PlayerLook(2, Hair.short, _b, Beard.full),
    'Alphonso Davies': const PlayerLook(6, Hair.short, _b),
    'Joshua Kimmich': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Martin Ødegaard': const PlayerLook(1, Hair.short, _bl),
    'Bruno Fernandes': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Khvicha Kvaratskhelia': const PlayerLook(1, Hair.curly, _br, Beard.full),
    'Bobby Moore': const PlayerLook(1, Hair.curly, _bl),
    'Fabio Cannavaro': const PlayerLook(2, Hair.buzz, _b),
    'Sergio Ramos': const PlayerLook(2, Hair.slick, _br, Beard.full),
    'Philipp Lahm': const PlayerLook(1, Hair.short, _br),
    'Carles Puyol': const PlayerLook(1, Hair.curly, _br),
    'Javier Zanetti': const PlayerLook(1, Hair.slick, _b),
    'Andrea Pirlo': const PlayerLook(1, Hair.long, _br, Beard.full),
    'Patrick Vieira': const PlayerLook(6, Hair.bald, _b),
    'Steven Gerrard': const PlayerLook(1, Hair.short, _br),
    'Garrincha': const PlayerLook(4, Hair.short, _b),
    'George Best': const PlayerLook(1, Hair.long, _b, Beard.full),
    'Bobby Charlton': const PlayerLook(1, Hair.receding, _bl),
    'Bart Verbruggen': const PlayerLook(1, Hair.short, _bl),
    'Guillaume Restes': const PlayerLook(1, Hair.short, _br),
    'Lucas Chevalier': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Nuno Mendes': const PlayerLook(5, Hair.curly, _b, Beard.stubble),
    'Milos Kerkez': const PlayerLook(1, Hair.short, _b, Beard.stubble),
    'João Neves': const PlayerLook(1, Hair.short, _br),
    'Aleksandar Pavlović': const PlayerLook(1, Hair.short, _br),
    'Carlos Baleba': const PlayerLook(6, Hair.buzz, _b),
    'Benjamin Šeško': const PlayerLook(1, Hair.short, _br),
    'Rasmus Højlund': const PlayerLook(1, Hair.short, _bl),
    'Castello Lukeba': const PlayerLook(6, Hair.short, _b),
    'Gabriel Batistuta': const PlayerLook(1, Hair.long, _br),
    'Raúl González': const PlayerLook(2, Hair.short, _b),
    'Andriy Shevchenko': const PlayerLook(1, Hair.short, _br),
    'Ruud van Nistelrooy': const PlayerLook(1, Hair.short, _b),
    "Samuel Eto'o": const PlayerLook(6, Hair.buzz, _b),
    'Didier Drogba': const PlayerLook(6, Hair.long, _b, Beard.goatee),
    'Edin Džeko': const PlayerLook(1, Hair.short, _b, Beard.stubble),
    'Burak Yılmaz': const PlayerLook(2, Hair.short, _b, Beard.full),
    'Alessandro Del Piero': const PlayerLook(1, Hair.curly, _br),
    'Sepp Maier': const PlayerLook(1, Hair.curly, _br),
    'Edwin van der Sar': const PlayerLook(1, Hair.short, _br),
    'David de Gea': const PlayerLook(1, Hair.slick, _br, Beard.goatee),
    'Keylor Navas': const PlayerLook(3, Hair.short, _b, Beard.stubble),
    'Hugo Lloris': const PlayerLook(1, Hair.short, _b, Beard.stubble),
    'José Luis Chilavert': const PlayerLook(3, Hair.short, _b),
    'Ömer Çatkıç': const PlayerLook(2, Hair.short, _b),
    'Luiz Felipe Scolari': const PlayerLook(1, Hair.receding, 'gray', Beard.mustache),
    'Unai Emery': const PlayerLook(1, Hair.slick, _b),
    'Didier Deschamps': const PlayerLook(1, Hair.short, 'gray'),
    'Helmut Schön': const PlayerLook(1, Hair.receding, 'gray'),
    'Valeriy Lobanovskyi': const PlayerLook(1, Hair.receding, 'gray'),
    'Ange Postecoglou': const PlayerLook(2, Hair.short, 'gray', Beard.full),
    'Thomas Tuchel': const PlayerLook(1, Hair.receding, _br, Beard.full),
    'Ottmar Hitzfeld': const PlayerLook(1, Hair.short, 'gray'),
    // Basketbol
    'Allen Iverson': const PlayerLook(5, Hair.afro, _b, Beard.goatee),
    'Charles Barkley': const PlayerLook(5, Hair.bald, _b),
    'Scottie Pippen': const PlayerLook(6, Hair.short, _b),
    'Dwyane Wade': const PlayerLook(6, Hair.buzz, _b, Beard.goatee),
    'Kawhi Leonard': const PlayerLook(5, Hair.afro, _b, Beard.goatee),
    'Jayson Tatum': const PlayerLook(5, Hair.short, _b, Beard.full),
    'Shai Gilgeous-Alexander': const PlayerLook(5, Hair.long, _b),
    'Cedi Osman': const PlayerLook(1, Hair.short, _br, Beard.full),
    'İbrahim Kutluay': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    // Tenis
    'Ivan Lendl': const PlayerLook(1, Hair.short, _br),
    'Boris Becker': const PlayerLook(1, Hair.short, 'ginger'),
    'Chris Evert': const PlayerLook(1, Hair.bun, _bl),
    'Billie Jean King': const PlayerLook(1, Hair.short, _br),
    'Justine Henin': const PlayerLook(1, Hair.bun, _bl),
    'Stan Wawrinka': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Coco Gauff': const PlayerLook(5, Hair.bun, _b),
    'Marsel İlhan': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    'Zeynep Sönmez': const PlayerLook(2, Hair.bun, _br),
    // Motor sporları
    'Oscar Piastri': const PlayerLook(1, Hair.short, _br),
    'Jenson Button': const PlayerLook(1, Hair.short, _br, Beard.full),
    'Nico Rosberg': const PlayerLook(1, Hair.short, _bl),
    'Damon Hill': const PlayerLook(1, Hair.short, _b, Beard.goatee),
    'Sébastien Ogier': const PlayerLook(1, Hair.short, _br, Beard.stubble),
    'Colin McRae': const PlayerLook(1, Hair.short, _br),
    'Casey Stoner': const PlayerLook(1, Hair.short, _br),
    'Francesco Bagnaia': const PlayerLook(1, Hair.curly, _br, Beard.stubble),
    'Cem Bölükbaşı': const PlayerLook(2, Hair.short, _b, Beard.stubble),
    // Atletizm
    'Edwin Moses': const PlayerLook(5, Hair.afro, _b, Beard.full),
    'Bob Beamon': const PlayerLook(5, Hair.short, _b),
    'Javier Sotomayor': const PlayerLook(5, Hair.short, _b, Beard.mustache),
    'Jan Železný': const PlayerLook(1, Hair.short, _br),
    'Wayde van Niekerk': const PlayerLook(4, Hair.buzz, _b),
    'Jakob Ingebrigtsen': const PlayerLook(1, Hair.short, _bl),
    'Süreyya Ayhan': const PlayerLook(2, Hair.bun, _b),
    'Elvan Abeylegesse': const PlayerLook(5, Hair.bun, _b),
    // Yüzme
    'Johnny Weissmuller': const PlayerLook(1, Hair.slick, _br),
    'Grant Hackett': const PlayerLook(1, Hair.short, _br),
    'Kosuke Kitajima': const PlayerLook(2, Hair.short, _b),
    'Pan Zhanle': const PlayerLook(2, Hair.short, _b),
    'Kaylee McKeown': const PlayerLook(1, Hair.bun, _bl),
    'Ruta Meilutyte': const PlayerLook(1, Hair.buzz, _bl),
    'Merve Tuncel': const PlayerLook(2, Hair.bun, _br),
    'Kuzey Tunçelli': const PlayerLook(1, Hair.short, _br),
    // Voleybol
    'Neslihan Demir Darnel': const PlayerLook(2, Hair.bun, _br),
    'Isabelle Haak': const PlayerLook(1, Hair.bun, _bl),
    'Sergio Dutra (Serginho)': const PlayerLook(4, Hair.buzz, _b),
    'Yuki Ishikawa': const PlayerLook(2, Hair.short, _b),
  }.entries)
    PlayerLook._norm(e.key): e.value,
};

/// 12x12 piksellik ön yüz. [paint] koordinatları piksel birimidir:
/// çağıran ölçekler/öteler.
class PixelFace {
  PixelFace(this.look);
  final PlayerLook look;
  ui.Picture? _pic;

  static const n = 12;

  final _yon = <int, ui.Picture>{};

  /// Blender kafası, [aci] yönünden (0 yüz, 12 ense). [sapka]: saç çizilmez,
  /// üstüne bone ya da kask gelecektir. Görsel yoksa null.
  ui.Picture? yon(int aci, {bool sapka = false}) {
    if (Salon.instance.kafa == null) return null;
    return _yon.putIfAbsent(aci + (sapka ? kafaAci : 0), () => _rec((c) {
      // Simsiyah saçın kıvrımı da seçilsin.
      final sac = Color.lerp(look.hairPaint, Colors.white, .1)!;
      kafaCiz(c, 'ten', aci, look.skinColor);
      if (look.beard == Beard.stubble) kafaCiz(c, 'sakal_stubble', aci, sac.withValues(alpha: .4));
      kafaCiz(c, 'goz', aci);
      kafaCiz(c, 'kas', aci, Color.lerp(sac, Colors.black, .2)!);
      if (look.acc == Acc.eyeblack) kafaCiz(c, 'boya', aci);
      if (look.beard.index > Beard.stubble.index) kafaCiz(c, 'sakal_${look.beard.name}', aci, sac);
      if (look.acc == Acc.mask) kafaCiz(c, 'maske', aci);
      if (!sapka && look.hair != Hair.bald) kafaCiz(c, 'sac_${look.hair.name}', aci, sac);
      if (!sapka && look.acc == Acc.headband) kafaCiz(c, 'bant', aci);
    }));
  }

  ui.Picture get picture => yon(0) ?? (_pic ??= () {
    final rec = ui.PictureRecorder();
    _draw(Canvas(rec));
    return rec.endRecording();
  }());

  ui.Picture? _backPic, _sidePic;

  /// Arkadan görünüş: ense ve saç, yüz yok.
  ui.Picture get back => yon(kafaAci - 1) ?? (_backPic ??= _rec(_drawBack));

  /// Yandan görünüş, sağa bakar (sola bakan için yatay çevrilir).
  ui.Picture get side => yon(6) ?? (_sidePic ??= _rec(_drawSide));

  static ui.Picture _rec(void Function(Canvas) f) {
    final rec = ui.PictureRecorder();
    f(Canvas(rec));
    return rec.endRecording();
  }

  /// Pikseller: kenar yumuşatma kapalı, araları çizgi çizgi görünmez.
  static void _flushPx(Canvas c, List<(int, int, Color)> px) {
    final p = Paint()..isAntiAlias = false;
    for (final (x, y, col) in px) {
      p.color = col;
      c.drawRect(Rect.fromLTWH(x.toDouble(), y.toDouble() + 1, 1.02, 1.02), p);
    }
  }

  static const _outline = Color(0xFF120D0A);

  /// Saçın ensede indiği son satır (-1: saç yok).
  int get _nape => switch (look.hair) {
    Hair.bald => -1,
    Hair.buzz => 6,
    Hair.receding || Hair.short => 7,
    Hair.slick || Hair.bun => 8,
    Hair.curly || Hair.afro => 8,
    Hair.long => 10,
  };

  void _drawBack(Canvas c) {
    final px = <(int, int, Color)>[];
    void row(int y, int x0, int x1, Color col) {
      for (var x = x0; x <= x1; x++) {
        px.add((x, y, col));
      }
    }

    final skin = look.skinColor, shade = Color.lerp(skin, Colors.black, 0.22)!;
    final hair = look.hairPaint, hi = Color.lerp(hair, Colors.white, 0.22)!, lo = Color.lerp(hair, Colors.black, 0.3)!;
    const shape = [(2, 4, 7), (3, 3, 8), (4, 2, 9), (5, 2, 9), (6, 2, 9), (7, 2, 9), (8, 2, 9), (9, 3, 8), (10, 4, 7)];
    row(1, 4, 7, _outline);
    row(11, 4, 7, _outline);
    for (final (y, a, b) in shape) {
      row(y, a - 1, a - 1, _outline);
      row(y, b + 1, b + 1, _outline);
      row(y, a, b, y <= _nape ? hair : (y >= 9 ? shade : skin));
      if (y <= _nape && y == _nape) row(y, a + 1, b - 1, lo);
    }
    // Kulaklar
    if (look.hair != Hair.long && look.hair != Hair.afro) {
      for (final x in [1, 10]) {
        row(6, x, x, skin);
        row(7, x, x, shade);
      }
    }
    switch (look.hair) {
      case Hair.bald:
        row(3, 4, 5, Color.lerp(skin, Colors.white, 0.35)!);
      case Hair.buzz:
        row(1, 4, 7, hair);
      case Hair.receding:
        row(2, 4, 7, skin);
        row(3, 4, 7, Color.lerp(skin, hair, 0.4)!);
      case Hair.short || Hair.slick:
        row(1, 4, 7, hair);
        row(2, 3, 8, hair);
        row(3, 2, 9, hair);
        row(2, 5, 6, hi);
        row(4, 4, 4, hi);
      case Hair.curly || Hair.afro:
        final w = look.hair == Hair.afro ? 0 : 1;
        row(0, 3, 8, hair);
        row(1, 2, 9, hair);
        for (var y = 2; y <= 7; y++) {
          row(y, w, 11 - w, hair);
        }
        for (final (x, y) in const [(4, 1), (7, 2), (3, 4), (8, 5), (5, 6)]) {
          row(y, x, x, hi);
        }
      case Hair.long:
        row(1, 3, 8, hair);
        for (var y = 2; y <= 10; y++) {
          row(y, 1, 10, hair);
        }
        row(11, 2, 9, lo);
        for (var y = 3; y <= 9; y++) {
          row(y, y.isEven ? 4 : 7, y.isEven ? 4 : 7, hi);
        }
      case Hair.bun:
        row(1, 3, 8, hair);
        row(0, 4, 7, hair);
        row(-1, 5, 6, hair);
        row(3, 4, 7, lo); // topuzun gölgesi
        row(1, 5, 5, hi);
    }
    if (look.acc == Acc.headband) row(4, 1, 10, Colors.white);
    if (look.acc == Acc.mask) row(5, 1, 10, const Color(0xFF0B0B0D)); // maskenin lastiği
    _flushPx(c, px);
  }

  void _drawSide(Canvas c) {
    final px = <(int, int, Color)>[];
    void row(int y, int x0, int x1, Color col) {
      for (var x = x0; x <= x1; x++) {
        px.add((x, y, col));
      }
    }

    final skin = look.skinColor, shade = Color.lerp(skin, Colors.black, 0.22)!;
    final hair = look.hairPaint, hi = Color.lerp(hair, Colors.white, 0.22)!;
    const shape = [(2, 4, 7), (3, 3, 8), (4, 2, 9), (5, 2, 9), (6, 2, 9), (7, 2, 9), (8, 2, 9), (9, 3, 9), (10, 4, 8)];
    row(1, 4, 7, _outline);
    row(11, 4, 8, _outline);
    for (final (y, a, b) in shape) {
      row(y, a - 1, a - 1, _outline);
      row(y, b + 1, b + 1, _outline);
      row(y, a, b, skin);
    }
    // Burun, göz, kaş, ağız, kulak
    row(7, 10, 10, skin);
    row(7, 11, 11, _outline);
    row(6, 8, 8, const Color(0xFF1A1A1A));
    row(6, 7, 7, Colors.white);
    row(5, 7, 8, Color.lerp(hair, Colors.black, 0.2)!);
    row(9, 8, 9, const Color(0xFF8A3B32));
    if (look.beard == Beard.full || look.beard == Beard.goatee) {
      row(10, 6, 8, hair);
      if (look.beard == Beard.full) row(9, 5, 7, hair);
    }
    if (look.beard == Beard.full || look.beard == Beard.mustache) row(8, 8, 9, hair);
    if (look.beard == Beard.stubble) row(10, 5, 8, Color.lerp(skin, hair, 0.35)!);
    if (look.hair != Hair.bald) {
      for (final (y, a, b) in shape) {
        if (y <= _nape) row(y, a, y <= 3 ? (look.hair == Hair.receding ? 5 : b) : (y == 4 ? 5 : 4), hair);
      }
      if (look.hair != Hair.receding && look.hair != Hair.buzz) {
        row(1, 4, 7, hair);
        row(1, 5, 5, hi);
      }
      if (look.hair == Hair.afro || look.hair == Hair.curly) {
        row(0, 3, 7, hair);
        row(1, 2, 9, hair);
        for (var y = 2; y <= 7; y++) {
          row(y, 1, 1, hair);
        }
      }
      if (look.hair == Hair.bun) row(3, 0, 1, hair);
      if (look.hair == Hair.long) row(10, 2, 4, hair);
    }
    row(6, 5, 5, shade);
    row(7, 5, 5, shade);
    if (look.acc == Acc.headband) row(3, 2, 9, Colors.white);
    if (look.acc == Acc.mask) row(5, 6, 9, const Color(0xFF0B0B0D));
    _flushPx(c, px);
  }

  void _draw(Canvas c) {
    final px = <(int, int, Color)>[];
    void put(int x, int y, Color col) => px.add((x, y, col));
    void row(int y, int x0, int x1, Color col) {
      for (var x = x0; x <= x1; x++) {
        put(x, y, col);
      }
    }

    final skin = look.skinColor;
    final shade = Color.lerp(skin, Colors.black, 0.22)!;
    final hair = look.hairPaint;
    final hairHi = Color.lerp(hair, Colors.white, 0.25)!;
    const outline = Color(0xFF120D0A);

    // Kafa (oval) + kulak
    const shape = [(2, 4, 7), (3, 3, 8), (4, 2, 9), (5, 2, 9), (6, 2, 9), (7, 2, 9), (8, 2, 9), (9, 3, 8), (10, 4, 7)];
    for (final (y, a, b) in shape) {
      put(a - 1, y, outline);
      put(b + 1, y, outline);
      row(y, a, b, skin);
    }
    row(1, 4, 7, outline);
    row(11, 4, 7, outline);
    put(3, 10, outline);
    put(8, 10, outline);
    put(1, 6, skin);
    put(10, 6, skin);
    put(1, 7, shade);
    put(10, 7, shade);
    row(9, 3, 8, Color.lerp(skin, shade, 0.4)!); // çene gölgesi

    // Kaşlar, gözler, burun, ağız
    final brow = Color.lerp(hair, Colors.black, 0.2)!;
    row(5, 3, 4, brow);
    row(5, 7, 8, brow);
    put(4, 6, Colors.white);
    put(3, 6, const Color(0xFF1A1A1A));
    put(7, 6, Colors.white);
    put(8, 6, const Color(0xFF1A1A1A));
    put(5, 7, shade);
    put(6, 7, shade);
    row(9, 5, 6, const Color(0xFF8A3B32));

    // Sakal
    switch (look.beard) {
      case Beard.stubble:
        final st = Color.lerp(skin, hair, 0.35)!;
        row(8, 3, 4, st);
        row(8, 7, 8, st);
        row(9, 3, 4, st);
        row(9, 7, 8, st);
        row(10, 4, 7, st);
      case Beard.full:
        row(7, 2, 2, hair);
        row(7, 9, 9, hair);
        row(8, 2, 4, hair);
        row(8, 7, 9, hair);
        row(9, 3, 4, hair);
        row(9, 7, 8, hair);
        row(10, 4, 7, hair);
        row(8, 5, 6, hair); // bıyık
      case Beard.mustache:
        row(8, 4, 7, hair);
      case Beard.goatee:
        row(10, 5, 6, hair);
        put(5, 8, hair);
        put(6, 8, hair);
      case Beard.none:
        break;
    }

    // Saç
    switch (look.hair) {
      case Hair.bald:
        put(5, 2, Color.lerp(skin, Colors.white, 0.35)!); // parlama
      case Hair.buzz:
        row(2, 4, 7, hair);
        row(3, 3, 8, Color.lerp(hair, skin, 0.35)!);
      case Hair.short:
        row(1, 4, 7, hair);
        row(2, 3, 8, hair);
        row(3, 2, 9, hair);
        put(2, 4, hair);
        put(9, 4, hair);
        put(5, 1, hairHi);
      case Hair.slick:
        row(1, 3, 8, hair);
        row(2, 2, 9, hair);
        row(3, 2, 5, hair);
        put(9, 3, hair);
        put(2, 4, hair);
        row(1, 4, 5, hairHi);
      case Hair.curly:
        row(0, 3, 4, hair);
        row(0, 6, 8, hair);
        row(1, 2, 9, hair);
        row(2, 2, 9, hair);
        row(3, 2, 9, hair);
        put(1, 3, hair);
        put(10, 3, hair);
        put(4, 1, hairHi);
        put(7, 2, hairHi);
      case Hair.afro:
        row(0, 3, 8, hair);
        row(1, 1, 10, hair);
        row(2, 1, 10, hair);
        row(3, 1, 10, hair);
        for (var y = 4; y <= 6; y++) {
          put(1, y, hair);
          put(10, y, hair);
          put(0, y, hair);
          put(11, y, hair);
        }
        put(4, 1, hairHi);
        put(8, 2, hairHi);
      case Hair.long:
        row(1, 3, 8, hair);
        row(2, 2, 9, hair);
        row(3, 2, 9, hair);
        for (var y = 4; y <= 10; y++) {
          put(1, y, hair);
          put(10, y, hair);
          if (y < 9) {
            put(2, y, hair);
            put(9, y, hair);
          }
        }
        put(5, 1, hairHi);
      case Hair.bun:
        row(-1, 5, 6, hair);
        row(0, 4, 7, hair);
        row(1, 3, 8, hair);
        row(2, 2, 9, hair);
        row(3, 2, 3, hair);
        row(3, 8, 9, hair);
        put(5, -1, hairHi);
      case Hair.receding:
        row(2, 2, 3, hair);
        row(2, 8, 9, hair);
        put(2, 3, hair);
        put(9, 3, hair);
        put(2, 4, hair);
        put(9, 4, hair);
    }

    // Aksesuar
    switch (look.acc) {
      case Acc.mask:
        // Siyah koruyucu yüz maskesi: alın, burun köprüsü ve göz çevresi.
        const m = Color(0xFF0B0B0D);
        row(4, 2, 9, m);
        row(5, 2, 9, m);
        row(6, 2, 2, m);
        row(6, 5, 6, m);
        row(6, 9, 9, m);
        row(7, 2, 3, m);
        row(7, 5, 6, m);
        row(7, 8, 9, m);
        put(1, 5, m);
        put(10, 5, m);
        row(4, 4, 5, const Color(0xFF3A3A40)); // parlama
      case Acc.headband:
        row(3, 2, 9, Colors.white);
        put(1, 3, Colors.white);
        put(10, 3, Colors.white);
      case Acc.eyeblack:
        const e = Color(0xFF111111);
        row(7, 3, 4, e);
        row(7, 7, 8, e);
      case Acc.none:
        break;
    }

    _flushPx(c, px);
  }
}

/// Kafanın kameraya göre duruşu: [away] 1 sırtı dönük, -1 yüzü dönük;
/// [right] ekranda sağa (+) ya da sola (-) bakış.
void paintHead(Canvas canvas, Offset center, double size, String? name, {double away = -1, double right = 0, Color? helmet, Color? cap, Color capEars = Colors.white}) {
  final f = faceFor(name);
  // Blender kafası: 15 derecelik 13 yön, sola bakış aynalanır.
  final aci = (atan2(right.abs(), -away) / pi * (kafaAci - 1)).round().clamp(0, kafaAci - 1);
  final kafa = f.yon(aci, sapka: cap != null || helmet != null);
  if (kafa != null) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (right < 0) canvas.scale(-1, 1);
    canvas.scale(size / 13);
    canvas.translate(-6, -6.5);
    canvas.drawPicture(kafa);
    if (cap != null) {
      kafaCiz(canvas, 'bone', aci, cap);
      kafaCiz(canvas, 'bone_kulak', aci, capEars);
    }
    if (helmet != null) kafaCiz(canvas, 'kask', aci, helmet);
    canvas.restore();
    return;
  }
  final sideOn = away.abs() < 0.55 && right.abs() > 0.3;
  canvas.save();
  canvas.translate(center.dx, center.dy);
  if (sideOn && right < 0) canvas.scale(-1, 1);
  canvas.translate(-size / 2, -size / 2);
  canvas.scale(size / 13);
  canvas.drawPicture(sideOn ? f.side : (away > 0 ? f.back : f.picture));
  if (cap != null) {
    // Su topu bonesi: saçı bütünüyle örter, kulaklıkları ve çene bağı vardır.
    final p = Paint()..isAntiAlias = false;
    void r(double x, double y, double w, double h, Color c) => canvas.drawRect(Rect.fromLTWH(x, y, w, h), p..color = c);
    const o = Color(0xFF120D0A);
    final dark = Color.lerp(cap, Colors.black, 0.28)!, behind = !sideOn && away > 0;
    final low = behind ? 9.0 : 4.0; // arkadan bakınca ense de örtülü
    r(2, -1, 8, 1, o);
    r(1, 0, 10, low, o);
    r(0, 1, 12, low, o);
    r(2, 0, 8, 1, cap);
    r(1, 1, 10, low, cap);
    r(1, low, 10, 1, dark);
    r(3, 1, 3, 1, Color.lerp(cap, Colors.white, 0.45)!);
    for (final x in sideOn ? [3.0] : [0.0, 10.0]) {
      r(x - (sideOn ? 1 : 0), 4, sideOn ? 4 : 2, 4, o);
      r(x, sideOn ? 5 : 4.5, 2, sideOn ? 2 : 3, capEars);
    }
  }
  if (helmet != null) {
    // Binici tokası: alnı ve tepeyi örter, önde siperliği var.
    final p = Paint()..isAntiAlias = false;
    void r(double x, double y, double w, double h, Color c) => canvas.drawRect(Rect.fromLTWH(x, y, w, h), p..color = c);
    const o = Color(0xFF120D0A);
    r(3, 0, 6, 1, o);
    r(1, 1, 10, 4, o);
    r(0, 3, 12, 3, o);
    r(3, 1, 6, 1, helmet);
    r(2, 2, 8, 1, helmet);
    r(1, 3, 10, 2, helmet);
    r(4, 1, 2, 2, Color.lerp(helmet, Colors.white, 0.4)!);
    r(1, 5, 10, 1, Color.lerp(helmet, Colors.black, 0.4)!);
    if (sideOn) r(10, 5, 3, 1, o);
  }
  canvas.restore();
}

final _faces = <String, PixelFace>{};
/// Saha kenarındaki görevli ve yedeklerin yüz adı: 16 ayrı görünüm. Oyuncuların
/// isimden türeyen yüzlerine karışmaz.
String sideFace(int i) {
  final k = i.abs() % 16, n = 'kenar$k';
  _faces.putIfAbsent(n, () {
    const hairs = [Hair.short, Hair.curly, Hair.buzz, Hair.long, Hair.slick, Hair.afro, Hair.bun, Hair.receding], cols = ['black', 'brown', 'blond', 'black', 'gray', 'black', 'brown', 'ginger'];
    return PixelFace(PlayerLook(1 + k * 5 % 6, hairs[k * 3 % 8], cols[(k + k ~/ 8) % 8], Beard.values[k % Beard.values.length]));
  });
  return n;
}

PixelFace faceFor(String? name) => _faces.putIfAbsent(name ?? '', () => PixelFace(PlayerLook.of(name)));

/// Kadro listelerinde kullanılan küçük piksel yüz.
class PixelFaceIcon extends StatelessWidget {
  const PixelFaceIcon(this.name, {super.key, this.size = 24});
  final String? name;
  final double size;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _FaceIconPainter(faceFor(name)));
}

class _FaceIconPainter extends CustomPainter {
  _FaceIconPainter(this.face);
  final PixelFace face;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 13);
    canvas.drawPicture(face.picture);
  }

  @override
  bool shouldRepaint(_FaceIconPainter o) => o.face != face;
}
