/// Maç yayını grafikleri: skor şeritleri, sıralama ve sonuç tabloları. Her spor
/// kendi yayınının diliyle çizilir: futbol Premier Lig, basketbol NBA, tenis
/// Grand Slam, dövüş UFC, motor Formula 1, yüzme ve atletizm olimpiyat. Düzenler
/// özgündür; lig logosu, yazı tipi ve adı kullanılmaz. Ortak kural: düz zemin,
/// keskin köşe.
/// Gölge, cam, geçiş, "canlı" ışığı ve süs çizgisi kullanılmaz.
library;

import 'dart:math' show min;

import 'package:flutter/material.dart';

import '../l10n/lang.dart';
import 'football_match.dart' show MatchTeam, teamCode;

/// Yayın renkleri.
abstract final class Tv {
  static const plum = Color(0xFF2B0A3D); // zemin
  static const deep = Color(0xFF1B0528); // saat ve ikinci satır
  static const lift = Color(0xFF43185A); // vurgulu satır
  static const line = Color(0x26FFFFFF); // ince ayraç
  static const paper = Colors.white; // skor kutusu
  static const soft = Color(0xFFCDBBD6); // ikinci yazı
  static const mint = Color(0xFF5CF2B0); // kazanan, sen, süre biterken

  /// Rakamlar aynı genişlikte: saat akarken yazı titremez.
  static TextStyle text(double size, {Color color = Colors.white, FontWeight weight = FontWeight.w800}) => TextStyle(
    fontFamily: 'Inter',
    fontSize: size,
    height: 1.1,
    letterSpacing: 0,
    fontWeight: weight,
    color: color,
    decoration: TextDecoration.none,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// Koyu takım rengi mor zeminde kaybolmasın.
  static Color team(Color c) => c.computeLuminance() < 0.06 ? Color.lerp(c, Colors.white, 0.35)! : c;
}

/// Kalan saniye: 1:05.
String tvClock(int s) => '${s ~/ 60}:${'${s % 60}'.padLeft(2, '0')}';

/// Skor değişince kutu bir an takım renginde yanar, rakam alttan gelir.
class _Digit extends StatelessWidget {
  const _Digit(this.value, this.flash, this.size);
  final String value;
  final Color flash;
  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ValueKey(value),
    tween: Tween(begin: 1, end: 0),
    duration: const Duration(milliseconds: 900),
    curve: Curves.easeInOutCubic,
    builder: (_, k, _) => Container(
      constraints: BoxConstraints(minWidth: size * 1.55),
      height: size * 1.9,
      alignment: Alignment.center,
      padding: EdgeInsets.symmetric(horizontal: size * 0.3),
      color: value == '0' ? Tv.paper : Color.lerp(Tv.paper, flash, k),
      child: Text(value, style: Tv.text(size, color: Tv.plum, weight: FontWeight.w900)),
    ),
  );
}

/// İki takımlı skor şeridi: saat | kod | skor skor | kod.
class TvScore extends StatelessWidget {
  const TvScore({super.key, required this.me, required this.rival, required this.a, required this.b, required this.clock, this.note, this.serve, this.hot = false, this.names, this.crests});
  final MatchTeam me, rival;
  final String a, b, clock;

  /// Şeridin altındaki satır: golcü, set, raunt.
  final String? note;

  /// Servis ya da sıra kimde (0 sen, 1 rakip).
  final int? serve;

  /// Son saniyeler: saat yeşil yanar.
  final bool hot;

  /// Bireysel sporda kod yerine sporcu adları.
  final (String, String)? names;

  /// Kulüp arması yerinde karakterler.
  final (Widget, Widget)? crests;

  @override
  Widget build(BuildContext context) {
    Widget side(MatchTeam t, int i) {
      final bar = Container(width: 5, height: 34, color: Tv.team(t.color));
      final own = i == 0 ? names?.$1 : names?.$2;
      final turn = Container(width: 6, height: 6, color: serve == i ? Tv.mint : Colors.transparent);
      final label = Container(
        constraints: const BoxConstraints(minWidth: 46, maxWidth: 104),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        child: Text(own ?? teamCode(t.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: Tv.text(own == null ? 16 : 13)),
      );
      final crest = crests == null ? null : SizedBox(width: 30, height: 30, child: Center(child: i == 0 ? crests!.$1 : crests!.$2));
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (i == 0) bar,
          if (i == 0 && crest != null) ...[const SizedBox(width: 5), crest],
          if (serve != null && i == 0) ...[const SizedBox(width: 6), turn],
          IntrinsicWidth(child: label),
          if (serve != null && i == 1) ...[turn, const SizedBox(width: 6)],
          if (i == 1 && crest != null) ...[crest, const SizedBox(width: 5)],
          if (i == 1) bar,
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 34,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                constraints: const BoxConstraints(minWidth: 52),
                height: 34,
                color: hot ? Tv.mint : Tv.deep,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.center,
                child: Text(clock, maxLines: 1, style: Tv.text(14, color: hot ? Tv.deep : Colors.white, weight: FontWeight.w700)),
              ),
              Container(height: 34, color: Tv.plum, child: side(me, 0)),
              _Digit(a, Tv.team(me.color), 18),
              Container(width: 1, height: 34, color: const Color(0xFFD9CEDF)),
              _Digit(b, Tv.team(rival.color), 18),
              Container(height: 34, color: Tv.plum, child: side(rival, 1)),
            ],
          ),
        ),
        if (note != null)
          Container(
            color: Tv.deep,
            constraints: const BoxConstraints(maxWidth: 260),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Text(note!, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tv.text(11.5, weight: FontWeight.w600)),
          ),
      ],
    );
  }
}

/// Yarış şeridi: sıra | sporcu ve güç çubuğu | kalan yol, süre.
class TvRace extends StatelessWidget {
  const TvRace({super.key, required this.color, required this.name, required this.position, required this.value, required this.clock, this.note = '', this.power, this.powerColor = Tv.mint, this.base = Tv.plum});
  final Color color, base;
  final String name, value, clock, note;
  final int position;
  final double? power;
  final Color powerColor;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 40,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 40, height: 40, color: Tv.paper, alignment: Alignment.center, child: Text('$position', style: Tv.text(20, color: base, weight: FontWeight.w900))),
        Container(width: 5, height: 40, color: Tv.team(color)),
        Container(
          height: 40,
          width: 128,
          color: base,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tv.text(13)),
              const SizedBox(height: 4),
              if (power != null)
                Container(
                  height: 4,
                  color: Tv.line,
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(widthFactor: power!.clamp(0.0, 1.0), child: Container(color: powerColor)),
                )
              else
                Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tv.text(9.5, color: Tv.soft, weight: FontWeight.w600)),
            ],
          ),
        ),
        Container(
          height: 40,
          color: Color.lerp(base, Colors.black, 0.4),
          constraints: const BoxConstraints(minWidth: 70),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(value, maxLines: 1, style: Tv.text(14)),
              const SizedBox(height: 2),
              Text(clock, maxLines: 1, style: Tv.text(10.5, color: Tv.soft, weight: FontWeight.w600)),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Skor şeridinin altındaki canlı sıralama ve kadro etiketi.
class TvChip extends StatelessWidget {
  const TvChip({super.key, required this.color, required this.name, this.position, this.me = false, this.ball = false, this.base = Tv.plum});
  final Color color, base;
  final String name;
  final int? position;
  final bool me, ball;

  @override
  Widget build(BuildContext context) => Container(
    height: 16,
    margin: const EdgeInsets.all(1),
    color: me ? Tv.paper : base,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (position != null)
          Container(width: 14, height: 16, color: me ? Tv.mint : Tv.deep, alignment: Alignment.center, child: Text('$position', style: Tv.text(9, color: me ? Tv.deep : Colors.white))),
        Container(width: 3, height: 16, color: Tv.team(color)),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: Text(name, style: Tv.text(9, color: me ? base : Colors.white, weight: FontWeight.w700))),
        if (ball) Container(width: 6, height: 6, margin: const EdgeInsets.only(right: 5), decoration: const BoxDecoration(color: Color(0xFFFF8A3D), shape: BoxShape.circle)),
      ],
    ),
  );
}

/// Maç sonu tabelası: takım adları iki yanda, skor ortada; altında istatistik
/// satırları. Satırda büyük olan değer beyaz kutuda durur.
class TvFullTime extends StatelessWidget {
  const TvFullTime({super.key, required this.title, required this.me, required this.rival, required this.a, required this.b, this.sub, this.goals = const [], this.stats = const []});
  final String title;
  final MatchTeam me, rival;
  final int a, b;
  final String? sub;

  /// (takım, "Ad 12'")
  final List<(int, String)> goals;

  /// (ad, sen, rakip, birim)
  final List<(String, num, num, String)> stats;

  @override
  Widget build(BuildContext context) {
    Widget name(MatchTeam t, bool left) => Expanded(
      child: Container(
        height: 58,
        color: Tv.plum,
        child: Row(
          children: [
            if (left) Container(width: 6, color: Tv.team(t.color)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(t.name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: left ? TextAlign.end : TextAlign.start, style: Tv.text(15)),
              ),
            ),
            if (!left) Container(width: 6, color: Tv.team(t.color)),
          ],
        ),
      ),
    );
    Widget score(int v) => SizedBox(width: 40, child: Text('$v', textAlign: TextAlign.center, style: Tv.text(30, color: Tv.plum, weight: FontWeight.w900)));
    Widget cell(num v, num other, String unit) => Container(
      width: 58,
      height: 30,
      color: v > other ? Tv.paper : Colors.transparent,
      alignment: Alignment.center,
      child: Text('$v$unit', style: Tv.text(14, color: v > other ? Tv.plum : Colors.white)),
    );
    Widget scorers(int team) => Expanded(
      child: Column(
        crossAxisAlignment: team == 0 ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [for (final (t, s) in goals) if (t == team) Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tv.text(12, color: Tv.soft, weight: FontWeight.w600).copyWith(height: 1.45))],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 30,
          color: Tv.deep,
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: Tv.text(12.5)),
                if (sub != null) ...[const SizedBox(width: 10), Text(sub!, style: Tv.text(12.5, color: Tv.soft, weight: FontWeight.w600))],
              ],
            ),
          ),
        ),
        Row(
          children: [
            name(me, true),
            Container(height: 58, color: Tv.paper, child: Row(children: [score(a), Container(width: 1, height: 58, color: const Color(0xFFD9CEDF)), score(b)])),
            name(rival, false),
          ],
        ),
        if (goals.isNotEmpty)
          Container(
            color: Tv.deep,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [scorers(0), const SizedBox(width: 82), scorers(1)]),
          ),
        for (final (i, (label, x, y, unit)) in stats.indexed)
          Container(
            height: 34,
            margin: EdgeInsets.only(top: i == 0 ? 10 : 0),
            decoration: BoxDecoration(color: Tv.plum, border: i == 0 ? null : const Border(top: BorderSide(color: Tv.line))),
            child: Row(
              children: [
                const SizedBox(width: 2),
                cell(x, y, unit),
                Expanded(child: Text(L(label), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tv.text(12.5, weight: FontWeight.w600))),
                cell(y, x, unit),
                const SizedBox(width: 2),
              ],
            ),
          ),
      ],
    );
  }
}

/// Lig tablosu satırı: sıra, ad, sayılar; ince ayraçlı, kutusuz.
class TvTableRow extends StatelessWidget {
  const TvTableRow({super.key, required this.rank, required this.name, required this.cells, this.widths, this.head = false, this.me = false, this.mark});
  final String rank, name;
  final List<String> cells;

  /// Sayı sütunlarının genişliği (başlığı uzun olan geniş); yoksa hepsi 44.
  final List<double>? widths;
  final bool head, me;

  /// Soldaki şerit (ilk üç).
  final Color? mark;

  @override
  Widget build(BuildContext context) {
    final style = head ? Tv.text(11.5, color: Tv.soft, weight: FontWeight.w700) : Tv.text(14, color: me ? Tv.plum : Colors.white, weight: FontWeight.w700);
    return Container(
      height: head ? 30 : 42,
      decoration: BoxDecoration(
        color: me ? Tv.paper : (head ? Tv.deep : Tv.plum),
        border: const Border(bottom: BorderSide(color: Tv.line)),
      ),
      child: Row(
        children: [
          Container(width: 4, color: mark ?? Colors.transparent),
          SizedBox(width: 38, child: Text(rank, textAlign: TextAlign.center, style: style)),
          Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
          for (final (i, c) in cells.indexed)
            SizedBox(width: widths?[i] ?? 44, child: Text(c, maxLines: 1, softWrap: false, textAlign: TextAlign.center, style: i == cells.length - 1 && !head ? style.copyWith(fontWeight: FontWeight.w900, fontSize: 15) : style)),
          const SizedBox(width: 6),
        ],
      ),
    );
  }
}

Color _on(Color c) => c.computeLuminance() > 0.42 ? const Color(0xFF0B0B0D) : Colors.white;

/// Basketbol, NBA yayını gibi: kulüp renginde dolu iki blok, içinde kod ve
/// büyük sayı; sağda siyah saat.
class TvHoops extends StatelessWidget {
  const TvHoops({super.key, required this.me, required this.rival, required this.a, required this.b, required this.clock, this.hot = false});
  final MatchTeam me, rival;
  final int a, b;
  final String clock;
  final bool hot;

  @override
  Widget build(BuildContext context) {
    Widget team(MatchTeam t, int v, bool lead) {
      final ink = _on(t.color);
      return Container(
        height: 40,
        width: 104,
        color: t.color,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Row(
              children: [
                Text(teamCode(t.name), style: Tv.text(16, color: ink)),
                Expanded(child: Text('$v', maxLines: 1, softWrap: false, textAlign: TextAlign.end, style: Tv.text(v > 99 ? 22 : 26, color: ink, weight: FontWeight.w900))),
              ],
            ),
            if (lead) Positioned(left: 0, bottom: 3, child: Container(width: 34, height: 3, color: ink)),
          ],
        ),
      );
    }

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(1.5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          team(me, a, a > b),
          const SizedBox(width: 1.5),
          team(rival, b, b > a),
          Container(
            width: 62,
            height: 40,
            color: const Color(0xFF0B0B0D),
            alignment: Alignment.center,
            child: Text(clock, style: Tv.text(18, color: hot ? const Color(0xFFFF4B3E) : Colors.white)),
          ),
        ],
      ),
    );
  }
}

/// Üst üste iki satır: tenis (Grand Slam) ve okçuluk. Ad solda, servis topu
/// yanında, sayı sağdaki kutuda.
class TvStack extends StatelessWidget {
  const TvStack({super.key, required this.colors, required this.names, required this.scores, required this.turn, required this.head, required this.headRight, this.base = const Color(0xFF0C3B2E), this.accent = const Color(0xFFD9F03F), this.hot = false});
  final (Color, Color) colors;
  final (String, String) names;
  final (int, int) scores;
  final int? turn;
  final String head, headRight;
  final Color base, accent;
  final bool hot;

  @override
  Widget build(BuildContext context) {
    Widget row(Color c, String n, int v, bool on, bool lead) => SizedBox(
      height: 22,
      child: Row(
        children: [
          Container(width: 5, color: Tv.team(c)),
          const SizedBox(width: 9),
          Expanded(child: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tv.text(13.5, weight: lead ? FontWeight.w800 : FontWeight.w600))),
          if (on) Container(width: 8, height: 8, margin: const EdgeInsets.only(right: 9), decoration: BoxDecoration(color: accent, shape: BoxShape.circle)),
          Container(width: 38, height: 22, color: lead ? accent : Colors.white, alignment: Alignment.center, child: Text('$v', style: Tv.text(15, color: const Color(0xFF0B1512), weight: FontWeight.w900))),
        ],
      ),
    );
    return Container(
      width: 224,
      color: base,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 16,
            color: Color.lerp(base, Colors.black, 0.45),
            padding: const EdgeInsets.symmetric(horizontal: 9),
            child: Row(
              children: [
                Expanded(child: Text(head, maxLines: 1, style: Tv.text(9.5, weight: FontWeight.w700))),
                Text(headRight, style: Tv.text(10.5, color: hot ? accent : Colors.white)),
              ],
            ),
          ),
          row(colors.$1, names.$1, scores.$1, turn == 0, scores.$1 > scores.$2),
          Container(height: 1, color: Tv.line),
          row(colors.$2, names.$2, scores.$2, turn == 1, scores.$2 > scores.$1),
        ],
      ),
    );
  }
}

/// Dövüş, UFC yayını gibi: siyah zemin, eğik kesim, ortada raunt ve saat;
/// adların altında can (kalın) ve nefes (ince) çubuğu.
class TvFight extends StatelessWidget {
  const TvFight({super.key, required this.colors, required this.names, required this.points, required this.health, required this.stamina, required this.round, required this.rounds, required this.clock, this.hot = false});
  final (Color, Color) colors;
  final (String, String) names;
  final (int, int) points;
  final (double, double) health, stamina;
  final int round, rounds;
  final String clock;
  final bool hot;

  static const _black = Color(0xFF0A0A0C), _red = Color(0xFFD20A11);

  @override
  Widget build(BuildContext context) {
    Widget side(bool left) {
      final c = Tv.team(left ? colors.$1 : colors.$2), hp = left ? health.$1 : health.$2, st = left ? stamina.$1 : stamina.$2;
      Widget bar(double v, Color col, double h) => Container(
        width: 142,
        height: h,
        color: const Color(0xFF2A2A2F),
        alignment: left ? Alignment.centerRight : Alignment.centerLeft,
        child: FractionallySizedBox(widthFactor: v.clamp(0.0, 1.0), child: Container(color: col)),
      );
      return ClipPath(
        clipper: _Slant(left),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 142,
              height: 28,
              color: _black,
              child: Row(
                textDirection: left ? TextDirection.ltr : TextDirection.rtl,
                children: [
                  Container(width: 14, color: c),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      left ? names.$1 : names.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: left ? TextAlign.start : TextAlign.end,
                      style: Tv.text(13, weight: FontWeight.w900).copyWith(fontStyle: FontStyle.italic),
                    ),
                  ),
                  const SizedBox(width: 4),
                  SizedBox(width: 26, child: Text('${left ? points.$1 : points.$2}', textAlign: TextAlign.center, style: Tv.text(14, color: const Color(0xFFB9B9C0)))),
                ],
              ),
            ),
            bar(hp, hp < 0.3 ? _red : Colors.white, 8),
            const SizedBox(height: 1),
            bar(st, const Color(0xFFE8B23A), 3),
          ],
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        side(true),
        Container(
          width: 58,
          height: 40,
          color: _black,
          child: Column(
            children: [
              Expanded(child: Center(child: Text(clock, style: Tv.text(17, color: hot ? _red : Colors.white, weight: FontWeight.w900).copyWith(fontStyle: FontStyle.italic)))),
              Container(
                height: 13,
                width: 58,
                color: _red,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 1; i <= rounds; i++) Container(width: min(12.0, 54 / rounds - 3), height: 4, margin: const EdgeInsets.symmetric(horizontal: 1.5), color: i <= round ? Colors.white : const Color(0x55000000)),
                  ],
                ),
              ),
            ],
          ),
        ),
        side(false),
      ],
    );
  }
}

/// Dış kenarı eğik kesim.
class _Slant extends CustomClipper<Path> {
  const _Slant(this.left);
  final bool left;
  @override
  Path getClip(Size s) => left
      ? (Path()..addPolygon([Offset.zero, Offset(s.width, 0), Offset(s.width, s.height), Offset(14, s.height)], true))
      : (Path()..addPolygon([Offset.zero, Offset(s.width, 0), Offset(s.width - 14, s.height), Offset(0, s.height)], true));
  @override
  bool shouldReclip(_Slant old) => old.left != left;
}

/// Yarış kulesi, Formula 1 yayını gibi: solda yukarıdan aşağı sıra, takım
/// çizgisi ve üç harfli sürücü kodu. Üstünde tur sayacı.
class TvTower extends StatelessWidget {
  const TvTower({super.key, required this.lap, required this.laps, required this.rows});
  final int lap, laps;

  /// (renk, ad, sen, sağdaki not)
  final List<(Color, String, bool, String)> rows;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 92,
        height: 22,
        color: const Color(0xFFE10600),
        alignment: Alignment.center,
        child: Text.rich(
          TextSpan(text: '${L('TUR')} ', style: Tv.text(10.5, weight: FontWeight.w700), children: [TextSpan(text: '$lap', style: Tv.text(13, weight: FontWeight.w900)), TextSpan(text: '/$laps')]),
          maxLines: 1,
        ),
      ),
      for (final (i, (c, n, me, note)) in rows.indexed)
        Container(
          width: 92,
          height: 19,
          margin: const EdgeInsets.only(top: 1),
          color: me ? Colors.white : const Color(0xE615151E),
          child: Row(
            children: [
              SizedBox(width: 20, child: Text('${i + 1}', textAlign: TextAlign.center, style: Tv.text(11, color: me ? const Color(0xFF15151E) : Colors.white))),
              Container(width: 3, height: 12, color: me ? c : Tv.team(c)),
              const SizedBox(width: 6),
              Text(teamCode(n), style: Tv.text(12, color: me ? const Color(0xFF15151E) : Colors.white)),
              Expanded(child: Text(note, textAlign: TextAlign.end, maxLines: 1, style: Tv.text(9, color: me ? const Color(0xFF15151E) : const Color(0xFFB9B9C0), weight: FontWeight.w600))),
              const SizedBox(width: 5),
            ],
          ),
        ),
    ],
  );
}
