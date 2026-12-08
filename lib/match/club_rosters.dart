import 'package:flutter/material.dart';

import '../core/models.dart';
import 'kit.dart';
import 'player_look.dart';

/// Futbol takımları ve millî takımlar için maç kadroları: her takımın en iyi
/// beş oyuncusu, halısaha dizilişi sırasıyla (forvet, sol kanat, sağ kanat,
/// defans, kaleci). 2025-26 sezonu başı kadrolarına göre; transferlerle
/// değişebilir, burada güncellenir.
///
/// Satır biçimi: 'İsim;rol;kalite;hücum;savunma;form;ten(1 açık … 6 koyu)'.
const Map<String, List<String>> _rosters = {
  // ------------------------------------------------------------ kulüpler
  'real_madrid': [
    'Kylian Mbappé;FW;10;10;2;10;5',
    'Vinícius Júnior;W;10;10;3;9;5',
    'Jude Bellingham;AM;10;9;6;9;4',
    'Antonio Rüdiger;CB;9;4;9;8;5',
    'Thibaut Courtois;GK;10;1;10;9;1',
  ],
  'fc_barcelona': [
    'Robert Lewandowski;FW;9;10;3;8;1',
    'Lamine Yamal;W;10;10;3;10;4',
    'Raphinha;W;9;9;4;10;3',
    'Pau Cubarsí;CB;8;3;9;9;1',
    'Joan García;GK;8;1;9;9;1',
  ],
  'manchester_city': [
    'Erling Haaland;FW;10;10;3;10;1',
    'Phil Foden;W;9;9;4;8;1',
    'Jérémy Doku;W;8;9;3;8;5',
    'Rúben Dias;CB;9;4;10;8;2',
    'Gianluigi Donnarumma;GK;9;1;10;9;2',
  ],
  'liverpool': [
    'Hugo Ekitiké;FW;8;9;3;9;4',
    'Mohamed Salah;W;10;10;3;9;3',
    'Florian Wirtz;AM;9;9;4;8;1',
    'Virgil van Dijk;CB;10;5;10;9;5',
    'Alisson;GK;10;1;10;9;2',
  ],
  'arsenal': [
    'Viktor Gyökeres;FW;9;10;3;9;1',
    'Bukayo Saka;W;10;9;5;9;5',
    'Martin Ødegaard;AM;9;9;5;8;1',
    'William Saliba;CB;10;4;10;9;5',
    'David Raya;GK;9;1;9;9;2',
  ],
  'bayern_munih': [
    'Harry Kane;FW;10;10;4;10;1',
    'Michael Olise;W;9;9;3;10;4',
    'Luis Díaz;W;9;9;4;9;3',
    'Dayot Upamecano;CB;8;3;9;8;5',
    'Manuel Neuer;GK;9;2;9;8;1',
  ],
  'paris_saint_germain': [
    'Ousmane Dembélé;FW;10;10;3;10;5',
    'Khvicha Kvaratskhelia;W;9;10;3;9;1',
    'Désiré Doué;W;8;9;3;9;5',
    'Marquinhos;CB;9;4;9;8;3',
    'Lucas Chevalier;GK;8;1;9;8;1',
  ],
  'inter': [
    'Lautaro Martínez;FW;10;10;4;9;2',
    'Marcus Thuram;W;9;9;4;8;5',
    'Nicolò Barella;AM;9;8;7;8;1',
    'Alessandro Bastoni;CB;9;5;10;8;1',
    'Yann Sommer;GK;8;1;9;7;1',
  ],
  'ac_milan': [
    'Santiago Giménez;FW;8;9;3;7;2',
    'Rafael Leão;W;9;10;2;8;5',
    'Luka Modrić;AM;9;8;6;8;1',
    'Fikayo Tomori;CB;8;3;9;8;5',
    'Mike Maignan;GK;9;1;10;9;5',
  ],
  'juventus': [
    'Dušan Vlahović;FW;8;9;3;8;1',
    'Kenan Yıldız;W;8;9;3;9;2',
    'Francisco Conceição;W;8;9;3;8;2',
    'Gleison Bremer;CB;9;3;9;8;4',
    'Michele Di Gregorio;GK;8;1;9;8;1',
  ],
  'borussia_dortmund': [
    'Serhou Guirassy;FW;9;10;3;9;5',
    'Karim Adeyemi;W;8;9;3;8;4',
    'Julian Brandt;AM;8;8;4;7;1',
    'Nico Schlotterbeck;CB;8;4;9;8;1',
    'Gregor Kobel;GK;9;1;9;8;1',
  ],
  'atletico_madrid': [
    'Julián Álvarez;FW;9;10;4;9;2',
    'Antoine Griezmann;W;9;9;5;8;1',
    'Giuliano Simeone;W;8;8;5;9;2',
    'José María Giménez;CB;8;3;9;7;2',
    'Jan Oblak;GK;9;1;10;8;1',
  ],
  'galatasaray': [
    'Victor Osimhen;FW;10;10;3;10;6',
    'Barış Alper Yılmaz;W;8;9;5;9;2',
    'Leroy Sané;W;9;9;3;8;4',
    'Davinson Sánchez;CB;8;3;9;8;5',
    'Uğurcan Çakır;GK;8;1;9;8;1',
  ],
  'fenerbahce': [
    'Youssef En-Nesyri;FW;8;9;3;8;4',
    'Marco Asensio;W;8;9;3;8;1',
    'Kerem Aktürkoğlu;W;8;9;4;8;2',
    'Milan Škriniar;CB;8;3;9;8;1',
    'Ederson;GK;9;2;9;8;3',
  ],
  'besiktas': [
    'Tammy Abraham;FW;8;8;3;8;5',
    'Orkun Kökçü;AM;8;8;5;8;2',
    'Cengiz Ünder;W;7;8;3;7;2',
    'Emirhan Topçu;CB;7;3;8;8;2',
    'Ersin Destanoğlu;GK;7;1;8;7;2',
  ],
  'trabzonspor': [
    'Paul Onuachu;FW;8;9;3;8;6',
    'Oleksandr Zubkov;W;7;8;3;7;1',
    'Ernest Muçi;W;7;8;3;7;1',
    'Stefan Savić;CB;8;3;9;7;1',
    'André Onana;GK;8;1;9;7;6',
  ],
  'benfica': [
    'Vangelis Pavlidis;FW;8;9;3;8;1',
    'Andreas Schjelderup;W;7;8;3;8;1',
    'Fredrik Aursnes;W;8;7;7;8;1',
    'António Silva;CB;8;3;9;8;2',
    'Anatoliy Trubin;GK;8;1;9;8;1',
  ],
  'fc_porto': [
    'Samu Aghehowa;FW;8;9;3;8;5',
    'Pepê;W;8;8;5;8;4',
    'Rodrigo Mora;W;8;9;3;8;2',
    'Jan Bednarek;CB;7;3;8;7;1',
    'Diogo Costa;GK;9;1;9;8;2',
  ],
  'ajax': [
    'Wout Weghorst;FW;7;8;4;7;1',
    'Mika Godts;W;7;8;3;8;1',
    'Kenneth Taylor;W;7;7;6;7;1',
    'Josip Šutalo;CB;7;3;8;7;1',
    'Remko Pasveer;GK;7;1;8;7;1',
  ],
  'chelsea': [
    'João Pedro;FW;8;9;3;9;4',
    'Cole Palmer;W;9;10;3;9;1',
    'Pedro Neto;W;8;9;4;8;2',
    'Levi Colwill;CB;8;4;9;8;3',
    'Robert Sánchez;GK;8;1;8;7;2',
  ],
  'manchester_united': [
    'Benjamin Šeško;FW;8;9;3;8;1',
    'Bryan Mbeumo;W;8;9;4;9;5',
    'Bruno Fernandes;AM;9;9;5;8;2',
    'Matthijs de Ligt;CB;8;4;9;7;1',
    'Senne Lammens;GK;7;1;8;7;1',
  ],
  'napoli': [
    'Romelu Lukaku;FW;8;9;3;8;6',
    'Kevin De Bruyne;W;9;9;4;8;1',
    'Scott McTominay;W;9;9;6;9;1',
    'Amir Rrahmani;CB;8;3;9;8;2',
    'Alex Meret;GK;8;1;8;7;1',
  ],
  'bayer_leverkusen': [
    'Patrik Schick;FW;8;9;3;8;1',
    'Malik Tillman;W;8;8;4;8;3',
    'Alejandro Grimaldo;W;8;8;6;8;2',
    'Edmond Tapsoba;CB;8;3;9;8;6',
    'Mark Flekken;GK;7;1;8;7;1',
  ],
  // ------------------------------------------------------------ millî takımlar
  'arjantin': [
    'Lautaro Martínez;FW;10;10;4;9;2',
    'Lionel Messi;W;10;10;3;9;2',
    'Julián Álvarez;W;9;10;4;9;2',
    'Cristian Romero;CB;9;4;9;8;2',
    'Emiliano Martínez;GK;10;1;10;9;2',
  ],
  'fransa': [
    'Kylian Mbappé;FW;10;10;2;10;5',
    'Ousmane Dembélé;W;10;10;3;10;5',
    'Michael Olise;W;9;9;3;10;4',
    'William Saliba;CB;10;4;10;9;5',
    'Mike Maignan;GK;9;1;10;9;5',
  ],
  'ispanya': [
    'Mikel Oyarzabal;FW;8;9;4;8;1',
    'Lamine Yamal;W;10;10;3;10;4',
    'Pedri;AM;10;9;6;9;1',
    'Dean Huijsen;CB;8;4;9;9;1',
    'Unai Simón;GK;8;1;9;8;1',
  ],
  'ingiltere': [
    'Harry Kane;FW;10;10;4;10;1',
    'Bukayo Saka;W;10;9;5;9;5',
    'Jude Bellingham;AM;10;9;6;9;4',
    'Marc Guéhi;CB;8;3;9;8;5',
    'Jordan Pickford;GK;8;1;9;8;1',
  ],
  'brezilya': [
    'Vinícius Júnior;FW;10;10;3;9;5',
    'Raphinha;W;9;9;4;10;3',
    'Rodrygo;W;8;9;3;7;4',
    'Marquinhos;CB;9;4;9;8;3',
    'Alisson;GK;10;1;10;9;2',
  ],
  'almanya': [
    'Kai Havertz;FW;8;9;4;8;1',
    'Florian Wirtz;W;9;9;4;8;1',
    'Jamal Musiala;W;10;10;4;9;3',
    'Antonio Rüdiger;CB;9;4;9;8;5',
    'Marc-André ter Stegen;GK;9;1;9;7;1',
  ],
  'portekiz': [
    'Cristiano Ronaldo;FW;9;10;2;8;2',
    'Bruno Fernandes;W;9;9;5;8;2',
    'Rafael Leão;W;9;10;2;8;5',
    'Rúben Dias;CB;9;4;10;8;2',
    'Diogo Costa;GK;9;1;9;8;2',
  ],
  'hollanda': [
    'Memphis Depay;FW;8;9;3;7;4',
    'Cody Gakpo;W;8;9;4;8;4',
    'Frenkie de Jong;W;9;8;7;8;1',
    'Virgil van Dijk;CB;10;5;10;9;5',
    'Bart Verbruggen;GK;8;1;8;8;1',
  ],
  'italya': [
    'Mateo Retegui;FW;8;9;3;8;1',
    'Nicolò Barella;W;9;8;7;8;1',
    'Sandro Tonali;W;8;7;7;8;1',
    'Alessandro Bastoni;CB;9;5;10;8;1',
    'Gianluigi Donnarumma;GK;9;1;10;9;2',
  ],
  'belcika': [
    'Romelu Lukaku;FW;8;9;3;8;6',
    'Kevin De Bruyne;W;9;9;4;8;1',
    'Jérémy Doku;W;8;9;3;8;5',
    'Arthur Theate;CB;7;4;8;7;1',
    'Thibaut Courtois;GK;10;1;10;9;1',
  ],
  'hirvatistan': [
    'Andrej Kramarić;FW;8;9;3;7;1',
    'Luka Modrić;W;9;8;6;8;1',
    'Mateo Kovačić;W;8;7;7;7;1',
    'Joško Gvardiol;CB;9;5;9;8;1',
    'Dominik Livaković;GK;8;1;9;7;1',
  ],
  'uruguay': [
    'Darwin Núñez;FW;8;9;3;7;3',
    'Federico Valverde;W;9;8;8;9;2',
    'Rodrigo Bentancur;W;8;7;7;7;2',
    'Ronald Araújo;CB;8;3;9;7;4',
    'Sergio Rochet;GK;7;1;8;7;2',
  ],
  'turkiye': [
    'Kenan Yıldız;FW;8;9;3;9;2',
    'Arda Güler;W;9;9;4;9;2',
    'Hakan Çalhanoğlu;W;9;8;7;8;2',
    'Merih Demiral;CB;8;4;9;8;2',
    'Uğurcan Çakır;GK;8;1;9;8;1',
  ],
  'fas': [
    'Youssef En-Nesyri;FW;8;9;3;8;4',
    'Achraf Hakimi;W;9;8;7;9;4',
    'Brahim Díaz;W;8;9;3;8;3',
    'Nayef Aguerd;CB;8;3;9;7;4',
    'Yassine Bounou;GK;9;1;9;8;4',
  ],
  'japonya': [
    'Ayase Ueda;FW;7;8;3;8;2',
    'Kaoru Mitoma;W;8;9;3;8;2',
    'Takefusa Kubo;W;8;9;3;8;2',
    'Ko Itakura;CB;7;3;8;7;2',
    'Zion Suzuki;GK;7;1;8;8;4',
  ],
  'kolombiya': [
    'Jhon Durán;FW;8;9;3;8;4',
    'Luis Díaz;W;9;9;4;9;3',
    'James Rodríguez;W;8;9;3;7;2',
    'Davinson Sánchez;CB;8;3;9;8;5',
    'Camilo Vargas;GK;7;1;8;7;3',
  ],
  'senegal': [
    'Nicolas Jackson;FW;8;9;3;7;6',
    'Sadio Mané;W;8;9;4;7;6',
    'Ismaïla Sarr;W;8;8;3;8;6',
    'Kalidou Koulibaly;CB;8;3;9;7;6',
    'Édouard Mendy;GK;8;1;8;7;6',
  ],
  'abd': [
    'Folarin Balogun;FW;7;8;3;7;5',
    'Christian Pulisic;W;9;9;3;9;1',
    'Weston McKennie;W;8;7;7;7;1',
    'Chris Richards;CB;7;3;8;7;5',
    'Matt Turner;GK;7;1;8;6;1',
  ],
  'meksika': [
    'Raúl Jiménez;FW;7;8;3;8;3',
    'Hirving Lozano;W;7;8;3;7;3',
    'Edson Álvarez;W;8;6;8;7;3',
    'César Montes;CB;7;3;8;7;3',
    'Luis Malagón;GK;7;1;8;7;3',
  ],
  'guney_kore': [
    'Son Heung-min;FW;9;9;3;8;2',
    'Lee Kang-in;W;8;8;4;8;2',
    'Hwang Hee-chan;W;7;8;3;7;2',
    'Kim Min-jae;CB;9;3;10;8;2',
    'Jo Hyeon-woo;GK;7;1;8;7;2',
  ],
  'isvicre': [
    'Breel Embolo;FW;7;8;3;7;5',
    'Granit Xhaka;W;8;7;7;8;1',
    'Dan Ndoye;W;7;8;3;8;5',
    'Manuel Akanji;CB;8;4;9;8;4',
    'Gregor Kobel;GK;9;1;9;8;1',
  ],
  'danimarka': [
    'Rasmus Højlund;FW;7;8;3;7;1',
    'Christian Eriksen;W;8;8;4;7;1',
    'Mikkel Damsgaard;W;7;8;3;7;1',
    'Andreas Christensen;CB;8;3;9;7;1',
    'Kasper Schmeichel;GK;8;1;8;7;1',
  ],
};

/// Kulüp / millî takım formaları: (ana, ikinci, desen).
const Map<String, (int, int, KitPattern)> _kits = {
  'real_madrid': (0xFFF4F4F6, 0xFFE6B53A, KitPattern.plain),
  'fc_barcelona': (0xFF1F4FD1, 0xFF8E1B2B, KitPattern.stripes),
  'manchester_city': (0xFF7CC4F2, 0xFFF4F4F6, KitPattern.plain),
  'liverpool': (0xFFD7262E, 0xFFF4F4F6, KitPattern.plain),
  'arsenal': (0xFFD7262E, 0xFFF4F4F6, KitPattern.plain),
  'bayern_munih': (0xFFD7262E, 0xFFF4F4F6, KitPattern.plain),
  'paris_saint_germain': (0xFF14204A, 0xFFD7262E, KitPattern.pinstripe),
  'inter': (0xFF1F4FD1, 0xFF0C0C0F, KitPattern.stripes),
  'ac_milan': (0xFFD7262E, 0xFF0C0C0F, KitPattern.stripes),
  'juventus': (0xFFF4F4F6, 0xFF0C0C0F, KitPattern.stripes),
  'borussia_dortmund': (0xFFFFE15A, 0xFF0C0C0F, KitPattern.plain),
  'atletico_madrid': (0xFFD7262E, 0xFFF4F4F6, KitPattern.stripes),
  'galatasaray': (0xFFFFB81C, 0xFFB01E2E, KitPattern.halves),
  'fenerbahce': (0xFFFFE15A, 0xFF14204A, KitPattern.stripes),
  'besiktas': (0xFFF4F4F6, 0xFF0C0C0F, KitPattern.halves),
  'trabzonspor': (0xFF8E1B2B, 0xFF3FA9F5, KitPattern.halves),
  'benfica': (0xFFD7262E, 0xFFF4F4F6, KitPattern.plain),
  'fc_porto': (0xFFF4F4F6, 0xFF1F4FD1, KitPattern.stripes),
  'ajax': (0xFFF4F4F6, 0xFFD7262E, KitPattern.sash),
  'chelsea': (0xFF1F4FD1, 0xFFF4F4F6, KitPattern.plain),
  'manchester_united': (0xFFD7262E, 0xFF0C0C0F, KitPattern.plain),
  'napoli': (0xFF3FA9F5, 0xFFF4F4F6, KitPattern.plain),
  'bayer_leverkusen': (0xFF0C0C0F, 0xFFD7262E, KitPattern.hoops),
  'arjantin': (0xFF9ED8FF, 0xFFF4F4F6, KitPattern.stripes),
  'fransa': (0xFF14204A, 0xFFD7262E, KitPattern.plain),
  'ispanya': (0xFFD7262E, 0xFFFFE15A, KitPattern.plain),
  'ingiltere': (0xFFF4F4F6, 0xFF14204A, KitPattern.plain),
  'brezilya': (0xFFFFE15A, 0xFF13A86B, KitPattern.plain),
  'almanya': (0xFFF4F4F6, 0xFF0C0C0F, KitPattern.plain),
  'portekiz': (0xFF8E1B2B, 0xFF13A86B, KitPattern.plain),
  'hollanda': (0xFFF08A24, 0xFF14204A, KitPattern.plain),
  'italya': (0xFF1F4FD1, 0xFFF4F4F6, KitPattern.plain),
  'belcika': (0xFFD7262E, 0xFF0C0C0F, KitPattern.plain),
  'hirvatistan': (0xFFF4F4F6, 0xFFD7262E, KitPattern.checker),
  'uruguay': (0xFF7CC4F2, 0xFF0C0C0F, KitPattern.plain),
  'turkiye': (0xFFD7262E, 0xFFF4F4F6, KitPattern.plain),
  'fas': (0xFFD7262E, 0xFF13A86B, KitPattern.plain),
  'japonya': (0xFF14204A, 0xFFF4F4F6, KitPattern.plain),
  'kolombiya': (0xFFFFE15A, 0xFF14204A, KitPattern.plain),
  'senegal': (0xFFF4F4F6, 0xFF13A86B, KitPattern.plain),
  'abd': (0xFFF4F4F6, 0xFF14204A, KitPattern.plain),
  'meksika': (0xFF0B5E36, 0xFFF4F4F6, KitPattern.plain),
  'guney_kore': (0xFFD7262E, 0xFF0C0C0F, KitPattern.plain),
  'isvicre': (0xFFD7262E, 0xFFF4F4F6, KitPattern.plain),
  'danimarka': (0xFFD7262E, 0xFFF4F4F6, KitPattern.plain),
};

/// Kategori kulüp/millî takım maçıyla mı oynanır?
bool isClubCategory(Category c) => c.id == 'football_clubs' || c.id == 'national_teams';

String _key(Item team) => team.id.split('.').last;

bool _looksRegistered = false;

/// Kadrodaki oyuncuların piksel yüzleri için ten rengini kaydeder.
void _registerLooks() {
  if (_looksRegistered) return;
  _looksRegistered = true;
  for (final list in _rosters.values) {
    for (final row in list) {
      final p = row.split(';');
      PlayerLook.registerSkin(p[0], int.parse(p[6]));
    }
  }
}

/// Takımın maç kadrosu (dizilişe göre 5 oyuncu); veri yoksa null.
List<Item>? clubSquad(Item team) {
  final rows = _rosters[_key(team)];
  if (rows == null) return null;
  _registerLooks();
  return [
    for (final row in rows)
      () {
        final p = row.split(';');
        return Item(
          id: '${team.id}.${p[0].toLowerCase().replaceAll(' ', '_')}',
          categoryId: 'club_squad',
          name: p[0],
          description: '',
          hint: '',
          role: p[1],
          tags: [p[1]],
          scores: {
            'quality': int.parse(p[2]),
            'attack': int.parse(p[3]),
            'defense': int.parse(p[4]),
            'form': int.parse(p[5]),
          },
        );
      }(),
  ];
}

/// Takımın forması (yoksa takım renginden düz forma).
Kit clubKit(Item team, Color fallback) {
  final k = _kits[_key(team)];
  if (k == null) return Kit.plain(fallback);
  final primary = Color(k.$1);
  return Kit(
    primary: primary,
    secondary: Color(k.$2),
    pattern: k.$3,
    number: primary.computeLuminance() > 0.45 ? const Color(0xFF15110A) : Colors.white,
  );
}

/// Kadro gücü (0..10): oyuncuların kalite ortalaması.
double clubPower(Item team) {
  final s = clubSquad(team);
  if (s == null) return (team.scores.values.fold(0, (a, b) => a + b) / team.scores.length).toDouble();
  return s.fold(0.0, (a, p) => a + (p.scores['quality'] ?? 5)) / s.length;
}

/// Testler için: kadrosu eksik takımlar.
@visibleForTesting
List<String> debugMissingRosters(List<Item> teams) => [
  for (final t in teams)
    if (_rosters[_key(t)] == null || _kits[_key(t)] == null) t.id,
];
