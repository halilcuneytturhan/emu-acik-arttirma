part of 'beast_match.dart';

/// Güç, element, büyü, efsanevi eşya ve masal kategorileri: kart, o güce
/// sahip bir savaşçı olur ve kahramanlarla aynı arenada dövüşür.
const _powerCats = {'superpowers', 'element_powers', 'daily_powers', 'flawed_powers', 'spells', 'legendary_items', 'tale_heroes'};
bool isPowerCategory(Category c) => _powerCats.contains(c.id);

/// Kart adındaki anahtar kelime: giysi, parıltı rengi, özel hareket ve tuş adı.
/// Üstteki kural önce bakılır.
const _powerRules = <(String, int, int, BeastPower, String)>[
  // Masal ve destan kahramanları
  ('nasreddin', 0xFF3F7A4E, 0xFFF2E6C8, BeastPower.charm, 'FIKRA'),
  ('keloglan', 0xFF9A5A34, 0xFFF4C95A, BeastPower.dive, 'KURNAZLIK'),
  ('dede_korkut', 0xFF5A4A86, 0xFFE8C46A, BeastPower.roar, 'DESTAN'),
  ('deli_dumrul', 0xFF8C2F2F, 0xFFF0B24A, BeastPower.wave, 'DEPREM'),
  ('koroglu', 0xFF2F5A8C, 0xFFF0C24A, BeastPower.ram, 'HÜCUM'),
  ('alpamis', 0xFF7A5A2A, 0xFF6AD0E0, BeastPower.wave, 'DEPREM'),
  ('ali_baba', 0xFF6A3F8C, 0xFFF4C430, BeastPower.grab, 'KAVRA'),
  ('alaaddin', 0xFF2F6FA0, 0xFFF4C430, BeastPower.beam, 'LAMBA CİNİ'),
  ('sinbad', 0xFF1F6F8C, 0xFFF2A65A, BeastPower.wave, 'DEV DALGA'),
  ('sehrazat', 0xFF8C2F6A, 0xFFF6D27A, BeastPower.charm, 'MASAL'),
  ('kirmizi_baslikli', 0xFFC0282E, 0xFFF6F0E0, BeastPower.dive, 'GÖK İNİŞİ'),
  ('pinokyo', 0xFFB87A3A, 0xFFE04A3A, BeastPower.ram, 'HÜCUM'),
  ('robin_hood', 0xFF3E7A34, 0xFFD8B45A, BeastPower.beam, 'OK YAĞMURU'),
  ('arthur|siegfried', 0xFF44609A, 0xFFF0D060, BeastPower.ram, 'HÜCUM'),
  ('herkul|gilgamis', 0xFFA8743A, 0xFFF6E2B0, BeastPower.wave, 'DEPREM'),
  ('odysseus', 0xFF2F7A8C, 0xFFF2E2B0, BeastPower.beam, 'OK YAĞMURU'),
  ('mulan', 0xFFB03A3A, 0xFF7ADCB0, BeastPower.dive, 'GÖK İNİŞİ'),
  ('hansel', 0xFF8A5A3A, 0xFFF6A0C0, BeastPower.poison, 'ŞEKERLEME'),
  ('pamuk_prenses', 0xFF3A5AB0, 0xFFF6D84A, BeastPower.poison, 'ZEHİRLİ ELMA'),
  ('cizmeli', 0xFF8C4A2A, 0xFFF4C430, BeastPower.dive, 'GÖK İNİŞİ'),
  ('battal|bamsi', 0xFF6A2F2F, 0xFFF0C24A, BeastPower.ram, 'HÜCUM'),
  ('hacivat', 0xFF2F8C5A, 0xFFF6C84A, BeastPower.charm, 'LAF OYUNU'),
  ('karagoz', 0xFF2F4A8C, 0xFFF06A3A, BeastPower.ram, 'HÜCUM'),
  ('peter_pan', 0xFF4A9A3A, 0xFFF6F08A, BeastPower.dive, 'GÖK İNİŞİ'),
  ('alice', 0xFF4A8AD0, 0xFFF6F6F6, BeastPower.charm, 'HARİKALAR'),
  ('kulkedisi', 0xFF7AA8E0, 0xFFFFF0B0, BeastPower.beam, 'IŞIN'),
  ('tom_sawyer', 0xFFB08A4A, 0xFF5AA0D0, BeastPower.grab, 'KAVRA'),
  // Efsanevi eşyalar
  ('cekici', 0xFF4A5A7A, 0xFF8AD8FF, BeastPower.wave, 'ŞİMŞEK'),
  ('mizragi_gungnir', 0xFF3A4A6A, 0xFFF0D060, BeastPower.beam, 'IŞIN'),
  ('poseidon', 0xFF1F6A8C, 0xFF5BC8FF, BeastPower.wave, 'DEV DALGA'),
  ('excalibur|zulfikar', 0xFF5A6A8A, 0xFFF4E08A, BeastPower.beam, 'IŞIN'),
  ('medusa', 0xFF3E7A4A, 0xFFB8F06A, BeastPower.charm, 'TAŞ BAKIŞ'),
  ('ariadne', 0xFF9A3A5A, 0xFFF6C8D0, BeastPower.grab, 'KAVRA'),
  ('aegis', 0xFF9A7A2A, 0xFFF6E6A0, BeastPower.wave, 'ŞOK DALGASI'),
  ('sandaletleri|hali|cizmeleri', 0xFF8A3A7A, 0xFFF6D060, BeastPower.dive, 'GÖK İNİŞİ'),
  ('pandora|sandigi|kese|fasulye', 0xFF5A4A2A, 0xFF9AE06A, BeastPower.poison, 'ZEHİRLİ SİS'),
  ('gokkusagi', 0xFF6A4ACF, 0xFFFF9AD0, BeastPower.beam, 'IŞIN'),
  ('gemisi', 0xFF7A5230, 0xFF5BC8FF, BeastPower.wave, 'DEV DALGA'),
  ('lamba|yuzugu|muhru|tasi|asa|asasi_kaduse', 0xFF4A3A8A, 0xFFF4C430, BeastPower.beam, 'BÜYÜ'),
  ('kase|iksiri|post|ayna', 0xFF8A6A2A, 0xFFFFF0A8, BeastPower.charm, 'BÜYÜ'),
  // Elementler ve elementli güçler
  ('soguk_ates', 0xFF2F5AA0, 0xFF6AD8FF, BeastPower.wave, 'ALEV'),
  ('lav', 0xFF6A2018, 0xFFFF6A1E, BeastPower.wave, 'LAV'),
  ('ates', 0xFFB8321E, 0xFFFF9A2A, BeastPower.beam, 'ALEV'),
  ('buzdolabi', 0xFF7AA8C0, 0xFFE8FAFF, BeastPower.roar, 'BUZ'),
  ('buz|dondurma|kar', 0xFF4A8AB8, 0xFFD0F6FF, BeastPower.roar, 'BUZ'),
  ('usumeme', 0xFFC0602A, 0xFFFFD08A, BeastPower.wave, 'ALEV'),
  ('buhar|sis|duman|toz|kum', 0xFF7A7488, 0xFFE0DCE8, BeastPower.poison, 'SİS'),
  ('su|su_', 0xFF1F5FA8, 0xFF5BC8FF, BeastPower.wave, 'DEV DALGA'),
  ('toprak|tas_deri', 0xFF7A5230, 0xFFD8B070, BeastPower.wave, 'DEPREM'),
  ('firtina|hava', 0xFF5A7AA0, 0xFFD8F0FF, BeastPower.roar, 'FIRTINA'),
  ('simsek|sarj|enerji', 0xFF3A4AA0, 0xFFFFE14A, BeastPower.beam, 'ŞİMŞEK'),
  ('metal|manyetizma', 0xFF5A6472, 0xFFFF6A5A, BeastPower.grab, 'KAVRA'),
  ('kristal', 0xFF7A3AA0, 0xFFF0A0FF, BeastPower.beam, 'IŞIN'),
  ('isik|lazer|x_isini', 0xFFB08A2A, 0xFFFFF6B0, BeastPower.beam, 'IŞIN'),
  ('golge|kara_buyu', 0xFF2A2440, 0xFFA070F0, BeastPower.grab, 'KAVRA'),
  ('bitki|ahsap', 0xFF3A6A2E, 0xFFA8E05A, BeastPower.grab, 'SARMAŞIK'),
  ('zehir|asit|radyasyon', 0xFF3A5A2A, 0xFF9AF03A, BeastPower.poison, 'ZEHİRLİ SİS'),
  ('kan', 0xFF6A1424, 0xFFFF4A5A, BeastPower.poison, 'ZEHİRLİ SİS'),
  ('ses|isitme|sessiz', 0xFF8A2F7A, 0xFFFFA0E0, BeastPower.roar, 'ÇIĞLIK'),
  ('plazma|kozmik', 0xFF3A2A8A, 0xFFE07AFF, BeastPower.beam, 'IŞIN'),
  // Süper güçler, büyüler ve günlük güçler
  ('zaman|yavaslatma|yaslanmama|gec_kalmama', 0xFF3A6A7A, 0xFFF0D88A, BeastPower.roar, 'ZAMANI DURDUR'),
  ('yercekimi', 0xFF3A2F6A, 0xFFB08AFF, BeastPower.wave, 'YERÇEKİMİ'),
  ('ucma', 0xFF2F7AC0, 0xFFF6F6FF, BeastPower.dive, 'GÖK İNİŞİ'),
  ('isinlanma|ulasim|duvardan', 0xFF5A3AB0, 0xFF7AF0E0, BeastPower.dive, 'IŞINLAN'),
  ('hiz|kosma|kuyruk|trafik|park', 0xFFC03A2A, 0xFFFFE14A, BeastPower.ram, 'HÜCUM'),
  ('super_guc|yenilmezlik|boyut', 0xFFB0442A, 0xFFF6C04A, BeastPower.wave, 'DEPREM'),
  ('kalkan', 0xFF2F6A9A, 0xFF8AE0FF, BeastPower.wave, 'ŞOK DALGASI'),
  ('gorunmez|gizlenme|gece_gorusu', 0xFF34405A, 0xFF9AB8E0, BeastPower.dive, 'PUSU'),
  ('zihin|hafiza|unutmamak|zeka|gelecegi|kehanet|dil|ikna|gercek|illuzyon|sans', 0xFF6A2F9A, 0xFFFF9AD0, BeastPower.charm, 'ZİHİN GÜCÜ'),
  ('uyku', 0xFF3A3A8A, 0xFFC0B0FF, BeastPower.charm, 'UYUT'),
  ('telekinezi|esneklik|kilit', 0xFF2F8A7A, 0xFFF6A0E0, BeastPower.grab, 'KAVRA'),
  ('hayvan|sekil|donusum|cagirma', 0xFF6A5A2A, 0xFFB8E06A, BeastPower.ram, 'HÜCUM'),
  ('kopya|klon', 0xFF2F8A9A, 0xFFF0F0A0, BeastPower.dive, 'KLON'),
  ('iyiles|saglikli|lanet', 0xFF2F8A5A, 0xFFFFF0B0, BeastPower.beam, 'IŞIN'),
  ('sivrisinek|kahve', 0xFF6A4226, 0xFFE8C090, BeastPower.poison, 'ZEHİRLİ SİS'),
  ('temizlik|bulasik|yemek', 0xFF2F9A9A, 0xFFE8FFFF, BeastPower.wave, 'KÖPÜK'),
];

/// Elde taşınan eşya: s kılıç, m mızrak, w asa, x çekiç, o yay, d kalkan.
const _powerProps = <String, String>{
  'excalibur': 's', 'zulfikar': 's', 'kral_arthur': 's', 'siegfried': 's', 'koroglu': 's', 'battal_gazi': 's', 'mulan': 's', 'cizmeli_kedi': 's',
  'deli_dumrul': 's', 'sinbad': 's', 'bamsi_beyrek_dede_korkut': 's', 'peter_pan': 's',
  'thor_un_cekici_mjolnir': 'x', 'herkul': 'x', 'gilgamis': 'x', 'aegis_kalkani': 'd',
  'odin_in_mizragi_gungnir': 'm', 'poseidon_un_uc_catalli_mizragi': 'm', 'alpamis': 'm',
  'sihirli_asa': 'w', 'hermes_in_asasi_kaduse': 'w', 'dede_korkut': 'w', 'robin_hood': 'o', 'odysseus': 'o',
};

/// Masal kahramanlarının başı: t sarık, r taç, h kukuleta; boşsa saçı görünür.
const _taleHeads = <String, String>{
  'nasreddin_hoca': 't', 'dede_korkut': 't', 'ali_baba': 't', 'alaaddin': 't', 'sinbad': 't', 'hacivat': 't', 'karagoz': 't', 'koroglu': 't',
  'kral_arthur': 'r c', 'pamuk_prenses': 'r', 'kulkedisi': 'r', 'sehrazat': 'h', 'kirmizi_baslikli_kiz': 'h c', 'robin_hood': 'h', 'peter_pan': 'h f',
  'siegfried': 'k', 'mulan': 'k', 'cizmeli_kedi': 'h c', 'battal_gazi': 'k c', 'herkul': 'b', 'gilgamis': 'b r', 'deli_dumrul': 'b', 'alpamis': 'k', 'bamsi_beyrek_dede_korkut': 'k',
};

HeroLook _powerLook(Category c, Item i) {
  final id = i.id.split('.').last, parts = id.split('_');
  // Kısa kelimeler tam eşleşir ("su", "kar", "kan" başka kelimenin içinde sayılmaz).
  bool has(String k) => k.length <= 4 && !k.contains('_') ? parts.contains(k) : id.contains(k);
  final rule = _powerRules.where((r) => r.$1.split('|').any(has)).firstOrNull;
  var seed = 7;
  for (final u in id.codeUnits) {
    seed = (seed * 31 + u) & 0xFFFFFF;
  }
  final hue = (seed % 360).toDouble();
  final main = rule == null ? HSLColor.fromAHSL(1, hue, .5, .4).toColor() : Color(rule.$2);
  final fx = rule == null ? HSLColor.fromAHSL(1, (hue + 150) % 360, .9, .68).toColor() : Color(rule.$3);
  final power = rule?.$4 ?? const [BeastPower.beam, BeastPower.wave, BeastPower.ram, BeastPower.charm][seed % 4];
  final special = rule?.$5 ?? const {BeastPower.beam: 'IŞIN', BeastPower.wave: 'ŞOK DALGASI', BeastPower.ram: 'HÜCUM', BeastPower.charm: 'ZİHİN GÜCÜ'}[power]!;
  final fly = id.contains('ucma') || id.contains('ucan') || id.contains('kanatli') ? ' f' : '';
  final f = switch (c.id) {
    'tale_heroes' => 'n ${_taleHeads[id] ?? ''}',
    'spells' => 'h c$fly',
    'legendary_items' => '${const ['k c', 'k', 'h c', 'k c'][seed % 4]}$fly',
    'daily_powers' => 'm${seed.isEven ? ' c' : ''}$fly',
    'flawed_powers' => '${const ['m', 'm c', 'k', 'h'][seed % 4]}$fly',
    _ => '${const ['m c', 'h', 'k', 'm', 'h c', 'k c'][seed % 6]}$fly',
  };
  final big = power == BeastPower.wave && c.id != 'daily_powers' && !f.contains('b') && seed % 3 == 0 ? ' b' : '';
  // Uzun adın parantezi ve "ama…" kısmı arenada söylenmez.
  final name = i.name.replaceAll(RegExp(r'\s*\(.*?\)'), '').split(RegExp(r',? (ama|but) ')).first;
  return HeroLook(name, power, main, fx, '$f$big', special: special, prop: _powerProps[id] ?? '', fx: fx);
}

/// Eldeki eşya: elden uzanır, vuruşta kolla birlikte savrulur.
void _paintProp(Canvas canvas, AthletePainter a, HeroLook h, Offset fwd) {
  final p = a.hand(1), el = a.w[Joint.el + 1], u = a.u;
  var dx = p.$1 - el.$1, dy = p.$2 - el.$2, dz = p.$3 - el.$3;
  final n = max(.01, sqrt(dx * dx + dy * dy + dz * dz));
  // Ön kolun doğrultusu ile yukarı arası.
  dx = dx / n * .7 + fwd.dx * .25;
  dy = dy / n * .7 + fwd.dy * .25;
  dz = dz / n * .5 + .6;
  Offset at(double k) => a.pt((p.$1 + dx * k, p.$2 + dy * k, p.$3 + dz * k));
  void bar(double from, double to, double w, Color c) {
    final x = at(from), y = at(to), s = Paint()..strokeCap = StrokeCap.round;
    canvas.drawLine(x, y, s..color = figureInk..strokeWidth = u * w + a.line * 2.4);
    canvas.drawLine(x, y, s..color = c..strokeWidth = u * w);
  }

  const wood = Color(0xFF7A4E2A), steel = Color(0xFFD5DEE8);
  switch (h.prop) {
    case 's':
      bar(-.35, .15, .05, wood);
      bar(.3, 2.3, .075, steel);
      final o = at(.25), t = (at(1) - at(0)), d = t.distance < .1 ? const Offset(1, 0) : Offset(-t.dy, t.dx) / t.distance;
      canvas.drawLine(o - d * u * .13, o + d * u * .13, Paint()..color = h.a..strokeWidth = u * .06..strokeCap = StrokeCap.round);
      canvas.drawLine(at(.4), at(2.2), Paint()..color = Colors.white70..strokeWidth = u * .02);
    case 'm':
      bar(-1.5, 2.2, .045, wood);
      bar(2.2, 2.9, .085, h.a);
    case 'w':
      bar(-1.4, 1.7, .05, wood);
      canvas.drawCircle(at(1.9), u * .14, Paint()..color = h.a.withValues(alpha: .35));
      canvas.drawCircle(at(1.9), u * .085, Paint()..color = h.a);
      canvas.drawCircle(at(1.9) - Offset(u, u) * .025, u * .03, Paint()..color = Colors.white);
    case 'x':
      bar(-.3, 1.1, .055, wood);
      final t = at(1.2), v = at(1) - at(0), d = v.distance < .1 ? const Offset(1, 0) : Offset(-v.dy, v.dx) / v.distance;
      final s = Paint()..strokeCap = StrokeCap.square;
      canvas.drawLine(t - d * u * .16, t + d * u * .16, s..color = figureInk..strokeWidth = u * .2 + a.line * 2);
      canvas.drawLine(t - d * u * .16, t + d * u * .16, s..color = const Color(0xFF9AA6B4)..strokeWidth = u * .2);
    case 'o':
      final top = at(1.3), bot = at(-1.3), mid = a.pt((p.$1 + fwd.dx * .7, p.$2 + fwd.dy * .7, p.$3));
      final bow = Path()..moveTo(top.dx, top.dy)..quadraticBezierTo(mid.dx, mid.dy, bot.dx, bot.dy);
      final s = Paint()..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
      canvas.drawPath(bow, s..color = figureInk..strokeWidth = u * .06 + a.line * 2);
      canvas.drawPath(bow, s..color = wood..strokeWidth = u * .06);
      canvas.drawLine(top, bot, Paint()..color = Colors.white70..strokeWidth = max(1, u * .012));
    case 'd':
      final o = a.pt((p.$1 + fwd.dx * .2, p.$2 + fwd.dy * .2, p.$3));
      canvas.drawCircle(o, u * .27 + a.line, Paint()..color = figureInk);
      canvas.drawCircle(o, u * .27, Paint()..color = h.a);
      canvas.drawCircle(o, u * .19, Paint()..color = h.c);
      canvas.drawCircle(o, u * .07, Paint()..color = h.a);
  }
}

/// Gücün parıltısı: ellerde ışık, gövdenin çevresinde yükselen zerreler.
void _paintAura(Canvas canvas, AthletePainter a, Beast b, Color fx, double time) {
  if (b.hp <= 0 || !JoySettings.effects) return;
  final cast = b.move == _Move.special && (b.act == _Act.windup || b.act == _Act.strike), full = b.power >= 1;
  final k = cast ? 1.7 : (full ? 1.2 : .8), u = a.u;
  for (final i in [0, 1]) {
    final o = a.pt(a.hand(i)), r = u * .1 * k * (1 + .12 * sin(time * 9 + i * 2));
    canvas.drawCircle(o, r * 1.9, Paint()..color = fx.withValues(alpha: .22));
    canvas.drawCircle(o, r, Paint()..color = fx.withValues(alpha: .6));
    canvas.drawCircle(o, r * .45, Paint()..color = Colors.white.withValues(alpha: .85));
  }
  final n = cast ? 12 : (full ? 9 : 5);
  for (var i = 0; i < n; i++) {
    final q = (time * .55 + i * .618) % 1, an = i * 2.4 + time * 1.3;
    final o = a.pt((b.pos.dx + cos(an) * 1.05, b.pos.dy + sin(an) * 1.05, .3 + q * 4.4)), s = u * .07 * (1 - q * .5);
    canvas.drawRect(Rect.fromCenter(center: o, width: s, height: s), Paint()..color = fx.withValues(alpha: (1 - q) * .9));
  }
}
