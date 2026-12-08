import 'dart:ui' as ui;

import 'package:flutter/material.dart';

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
    // Bilinmeyen oyuncu: isimden türeyen ama her seferinde aynı görünüm.
    final h = key.hashCode.abs();
    const hairs = [Hair.short, Hair.buzz, Hair.slick, Hair.curly, Hair.short];
    final skin = _skins[key];
    return PlayerLook(
      skin ?? 2 + h % 2,
      hairs[h % hairs.length],
      (h >> 3).isEven ? 'black' : 'brown',
      Beard.values[(h >> 5) % 3],
    );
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

  ui.Picture get picture => _pic ??= () {
    final rec = ui.PictureRecorder();
    _draw(Canvas(rec));
    return rec.endRecording();
  }();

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

    final p = Paint();
    for (final (x, y, col) in px) {
      p.color = col;
      c.drawRect(Rect.fromLTWH(x.toDouble(), y.toDouble() + 1, 1.02, 1.02), p);
    }
  }
}

final _faces = <String, PixelFace>{};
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
