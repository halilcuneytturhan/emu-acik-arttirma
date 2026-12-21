/// Değerlendirme sonuç modeli ve yerel kural değerlendirmesi.
///
/// Yerel değerlendirme yapay zekâ DEĞİLDİR; internet yokken açıkça
/// "Yerel kural değerlendirmesi" etiketiyle gösterilir. Fiyat, kalan para,
/// oyuncu adı, sıra veya bot/insan olmak puanı etkilemez.
library;

import 'judge_voice.dart';
import 'recipes.dart';
import '../l10n/lang.dart';
import 'dart:math';

import '../core/models.dart';
import 'lineup.dart';

enum JudgeSource { ai, local }

class TeamScore {
  TeamScore({
    required this.team,
    required this.criteria,
    required this.total,
    required this.strength,
    required this.weakness,
  });

  /// Oyuncu indeksi.
  final int team;

  /// Ölçüt anahtarı → 0..10.
  final Map<String, double> criteria;
  final double total;
  final String strength;
  final String weakness;

  Map<String, dynamic> toJson() => {
    'team': team,
    'criteria': criteria,
    'total': total,
    'strength': strength,
    'weakness': weakness,
  };
  factory TeamScore.fromJson(Map<String, dynamic> j) => TeamScore(
    team: j['team'] as int,
    criteria: (j['criteria'] as Map<String, dynamic>).map((k, v) => MapEntry(k, (v as num).toDouble())),
    total: (j['total'] as num).toDouble(),
    strength: j['strength'] as String? ?? '',
    weakness: j['weakness'] as String? ?? '',
  );
}

class Verdict {
  Verdict({
    required this.source,
    required this.teams,
    required this.winners,
    required this.summary,
    this.model,
    this.tieBrokenBy,
  });

  final JudgeSource source;
  final List<TeamScore> teams;

  /// Kazanan(lar); birden fazlaysa beraberlik.
  final List<int> winners;
  final String summary;
  final String? model;
  final String? tieBrokenBy;

  bool get isDraw => winners.length > 1;

  Map<String, dynamic> toJson() => {
    'source': source.name,
    'teams': teams.map((t) => t.toJson()).toList(),
    'winners': winners,
    'summary': summary,
    'model': model,
    'tieBrokenBy': tieBrokenBy,
  };
  factory Verdict.fromJson(Map<String, dynamic> j) => Verdict(
    source: JudgeSource.values.byName(j['source'] as String),
    teams: (j['teams'] as List).map((e) => TeamScore.fromJson(e as Map<String, dynamic>)).toList(),
    winners: (j['winners'] as List).cast<int>(),
    summary: j['summary'] as String,
    model: j['model'] as String?,
    tieBrokenBy: j['tieBrokenBy'] as String?,
  );
}

double round1(double v) => (v * 10).roundToDouble() / 10;

/// Ağırlıklı toplamı ölçüt puanlarından yeniden hesaplar (0..100).
double weightedTotal(Category c, Map<String, double> scores) {
  var t = 0.0;
  for (final cr in c.criteria) {
    t += (scores[cr.key] ?? 0).clamp(0, 10) * cr.weight * 10;
  }
  return round1(t);
}

/// Kazanan(lar): en yüksek toplam; eşitlikte ilan edilmiş ana ölçüt;
/// hâlâ eşitse beraberlik. Gizli rastlantı yok.
({List<int> winners, String? tieBrokenBy}) pickWinners(Category c, List<TeamScore> teams) {
  final best = teams.map((t) => t.total).reduce(max);
  var top = teams.where((t) => (t.total - best).abs() < 0.05).toList();
  if (top.length == 1) return (winners: [top.first.team], tieBrokenBy: null);
  final bestPrimary = top.map((t) => t.criteria[c.primary] ?? 0).reduce(max);
  top = top.where((t) => ((t.criteria[c.primary] ?? 0) - bestPrimary).abs() < 0.05).toList();
  return (winners: top.map((t) => t.team).toList()..sort(), tieBrokenBy: c.criterion(c.primary).label);
}

/// Takım-düzeyi hesaplanan ölçüt: rol/etiket çeşitliliği ve dengesizlik
/// cezası. 0..10.
double computedScore(Category c, List<Item> team) {
  if (team.isEmpty) return 0;
  if (isRecipe(c)) return recipeHarmony(c, team);
  final roles = team.map((i) => i.role ?? i.tags.firstOrNull ?? i.id).toSet();
  final diversity = roles.length / team.length; // 0.2..1
  final base = c.criteria.where((cr) => !cr.computed).toList();
  // Ölçüt ortalamalarının dengesi: en zayıf ölçüt ne kadar gerideyse ceza.
  final avgs = [for (final cr in base) team.map((i) => i.scores[cr.key] ?? 5).reduce((a, b) => a + b) / team.length];
  final spread = avgs.isEmpty ? 0 : avgs.reduce(max) - avgs.reduce(min);
  final v = 4 + 6 * diversity - spread * 0.5;
  return v.clamp(0, 10).toDouble();
}

class LocalEvaluator {
  const LocalEvaluator();

  /// [lineups]: oyuncuların kadro dizilişi ([resolveLineup]). Futbol
  /// kadrolarında mevkisi dışında oynayan oyuncu puanı düşürür.
  ///
  /// [plain]: liste modu. Diziliş ve uyum hesaba katılmaz; yalnız seçeneklerin
  /// kendi puanlarına bakılır ve takımları karşılaştıran uzun bir özet yazılır.
  Verdict evaluate(Category c, List<List<Item>> teams, {List<List<int>>? lineups, List<Formation>? formations, bool plain = false}) {
    final scores = <TeamScore>[];
    for (var t = 0; t < teams.length; t++) {
      final team = teams[t];
      final f = formations != null && t < formations.length ? formations[t] : Formation.diamond;
      final lineup = lineups != null && t < lineups.length ? lineups[t] : resolveLineup(c, team, null, f);
      final recipe = isRecipe(c);
      // Spor dışı kategorilerde uyum aranmaz: diziliş puanı etkilemez.
      final noChem = recipe || !hasChemistry(c);
      final fit = plain || noChem ? 1.0 : lineupFit(c, team, lineup, f);
      final chem = plain || noChem ? 10.0 : teamSynergy(c, team, lineup, f);
      final notes = recipe ? recipeNotes(c, team) : null;
      final m = <String, double>{};
      for (final cr in c.criteria) {
        if (cr.computed) {
          m[cr.key] = round1(computedScore(c, team));
        } else {
          // En güçlü üç seçeneğe biraz daha ağırlık: yıldız etkisi.
          final vals = team.map((i) => (i.scores[cr.key] ?? 5).toDouble()).toList()..sort((a, b) => b.compareTo(a));
          var sum = 0.0, wsum = 0.0;
          for (var k = 0; k < vals.length; k++) {
            final w = k < 3 ? 1.2 : 0.8;
            sum += vals[k] * w;
            wsum += w;
          }
          // Satılmayan seçenekler yüzünden takım eksik/boş kalabilir.
          m[cr.key] = wsum == 0 ? 0 : round1(sum / wsum);
        }
        // Mevki uyumu: yanlış yerdeki oyuncu takımı zayıflatır.
        if (fit < 1) m[cr.key] = round1(m[cr.key]! * (cr.computed ? 0.4 + 0.6 * fit : 0.7 + 0.3 * fit));
        // Kimya / ekosistem: uyumlu takım daha iyi işler.
        if (chem < 10) m[cr.key] = round1(m[cr.key]! * (0.88 + 0.012 * chem));
      }
      final voice = _voiceNotes(c, team, m);
      // Futbolda güncel form yoruma girer: en formdaki yıldız ve formsuz oyuncu.
      final form = c.criteria.any((cr) => cr.key == 'form') ? formNotes(team) : null;
      scores.add(
        TeamScore(
          team: t,
          criteria: m,
          total: weightedTotal(c, m),
          strength: notes?.strength ?? form?.strength ?? voice.strength,
          weakness: notes != null
              ? (notes.weakness ?? voice.weakness)
              : form?.weakness != null
              ? form!.weakness!
              : fit < 0.8
              ? (isPositional(c) ? L('Bazı oyuncular mevkisi dışında oynuyor.') : L('Bazı seçimler kendi yuvasında değil.'))
              : chem < 7
              ? (isPositional(c)
                    ? L('Takım kimyası zayıf: yan yana oynayanlar uyumsuz.')
                    : isPack(c)
                    ? L('Ekosistem dengesiz: yan yana aynı türden ya da aynı güçte hayvanlar var.')
                    : L('Uyum zayıf: yan yana duranlar birbirini tamamlamıyor.'))
              : voice.weakness,
        ),
      );
    }
    final w = pickWinners(c, scores);
    if (isRecipe(c)) {
      return Verdict(
        source: JudgeSource.local,
        teams: scores,
        winners: w.winners,
        tieBrokenBy: w.tieBrokenBy,
        summary: recipeSummary(c, teams, [for (final t in scores) t.total], w.winners),
      );
    }
    if (plain) {
      return Verdict(
        source: JudgeSource.local,
        teams: scores,
        winners: w.winners,
        tieBrokenBy: w.tieBrokenBy,
        summary: _plainSummary(c, teams, scores, w.winners),
      );
    }
    return Verdict(
      source: JudgeSource.local,
      teams: scores,
      winners: w.winners,
      tieBrokenBy: w.tieBrokenBy,
      summary: '${_story(c, teams, scores, w.winners)} ${c.criteria.any((cr) => cr.key == 'form')
          ? L('Puanlar oyuncuların seviyesi ve güncel formuyla cihazda hesaplandı.')
          : L('Puanlar kategorinin ilan edilmiş ölçütleriyle cihazda hesaplandı.')}',
    );
  }
}

/// Liste modu özeti: kazanan, farkı yaratan ölçüt, her takımın yıldızı.
String _plainSummary(Category c, List<List<Item>> teams, List<TeamScore> scores, List<int> winners) {
  if (scores.isEmpty) return L('Değerlendirilecek seçim yok.');
  final order = [...scores]..sort((a, b) => b.total.compareTo(a.total));
  final best = order.first;
  final out = <String>[];
  String star(int t) => _star(c, teams[t]);

  if (winners.length > 1) {
    out.add(Lf('Liste puanları başa baş: {0} oyuncu {1} puanla eşit.', {'0': winners.length, '1': best.total.toStringAsFixed(1)}));
  } else {
    final second = order.length > 1 ? order[1] : null;
    final gap = second == null ? 0.0 : best.total - second.total;
    out.add(gap < 2
        ? Lf('Kıl payı bir zafer: {0} puanlık liste rakibini yalnızca {1} puanla geçti.', {'0': best.total.toStringAsFixed(1), '1': gap.toStringAsFixed(1)})
        : second == null
        ? Lf('Kazanan liste {0} puanla öne çıktı.', {'0': best.total.toStringAsFixed(1)})
        : Lf('Kazanan liste {0} puanla rakibini {1} puan geride bıraktı.', {'0': best.total.toStringAsFixed(1), '1': gap.toStringAsFixed(1)}));
    if (second != null) {
      String? key;
      var diff = 0.0;
      for (final cr in c.criteria) {
        final d = (best.criteria[cr.key] ?? 0) - (second.criteria[cr.key] ?? 0);
        if (d > diff) {
          diff = d;
          key = cr.label;
        }
      }
      if (key != null) out.add(Lf('Farkı en çok {0} yarattı.', {'0': key}));
    }
  }
  for (final sc in order) {
    final s = star(sc.team);
    if (s.isNotEmpty) out.add(Lf('{0}. oyuncunun listesinde en parlak seçim {1}.', {'0': sc.team + 1, '1': s}));
  }
  out.addAll(_scenes(c, teams));
  out.add(L('Liste modunda sıralama ve uyum yoktur; yalnız seçeneklerin kendi puanları sayıldı (cihazda hesaplandı).'));
  return out.join(' ');
}

/// Ölçütlerin toplamında en güçlü seçenek.
String _star(Category c, List<Item> team) {
  if (team.isEmpty) return '';
  double val(Item i) => c.criteria.where((cr) => !cr.computed).fold(0.0, (s, cr) => s + (i.scores[cr.key] ?? 5));
  var top = team.first;
  for (final i in team) {
    if (val(i) > val(top)) top = i;
  }
  return top.name;
}

/// Güçlü ve zayıf yön: kategorinin diliyle, seçeneğin ve ölçütün adıyla.
({String strength, String weakness}) _voiceNotes(Category c, List<Item> team, Map<String, double> m) {
  if (team.isEmpty) return (strength: '', weakness: L('Hiç seçim yapılmadı.'));
  final v = voiceFor(c.id, c.group);
  int s(Item i, String k) => i.scores[k] ?? 5;
  final own = c.criteria.where((cr) => !cr.computed).toList()..sort((a, b) => m[b.key]!.compareTo(m[a.key]!));
  if (own.isEmpty) return (strength: '', weakness: '');
  final hi = own.first, lo = own.last;
  final best = team.reduce((a, b) => s(b, hi.key) > s(a, hi.key) ? b : a);
  final rest = [for (final i in team) if (i != best) i];
  final worst = (rest.isEmpty ? team : rest).reduce((a, b) => s(b, lo.key) < s(a, lo.key) ? b : a);
  final mix = c.criteria.where((cr) => cr.computed && m[cr.key]! < m[lo.key]! - 0.5).firstOrNull;
  return (
    strength: Lf(v.strength, {'0': best.name, '1': hi.label}),
    weakness: mix != null ? Lf(v.alike, {'1': mix.label}) : Lf(v.weakness, {'0': worst.name, '1': lo.label}),
  );
}

/// Kategorinin doğasına uygun iki durum: kim önde olurdu?
List<String> _scenes(Category c, List<List<Item>> teams) {
  final filled = [for (var t = 0; t < teams.length; t++) if (teams[t].isNotEmpty) t];
  if (filled.length < 2) return const [];
  final own = {for (final cr in c.criteria) if (!cr.computed) cr.key};
  String line(String label, Set<String> want) {
    final keys = own.intersection(want).isEmpty ? own : own.intersection(want);
    // Eksik liste güç kaybeder: ortalama değil toplam.
    double power(int t) => teams[t].fold(0.0, (s, i) => s + keys.fold(0.0, (p, k) => p + (i.scores[k] ?? 5)) / keys.length);
    final ranked = [...filled]..sort((a, b) => power(b).compareTo(power(a)));
    if (power(ranked[0]) - power(ranked[1]) < 0.5) return Lf('{0}: iki taraf da başa baş.', {'0': L(label)});
    final hero = teams[ranked[0]].reduce((a, b) => keys.fold(0, (p, k) => p + (b.scores[k] ?? 5)) > keys.fold(0, (p, k) => p + (a.scores[k] ?? 5)) ? b : a);
    return Lf('{0}: {1} sayesinde o taraf bir adım önde.', {'0': L(label), '1': hero.name});
  }

  return [for (final (label, keys) in voiceFor(c.id, c.group).scenes) line(label, keys)];
}

/// Kısa karşılaştırma: kazananı kim taşıdı, fark nereden geldi, iki durum.
String _story(Category c, List<List<Item>> teams, List<TeamScore> scores, List<int> winners) {
  final order = [...scores.where((s) => teams[s.team].isNotEmpty)]..sort((a, b) => b.total.compareTo(a.total));
  if (order.length < 2) return '';
  final a = order[0], b = order[1];
  final out = <String>[];
  if (winners.length > 1) {
    out.add(Lf('Sonuç başa baş: {0} ile {1} birbirini dengeledi.', {'0': _star(c, teams[a.team]), '1': _star(c, teams[b.team])}));
  } else {
    out.add(Lf('Kazanan tarafı {0} sırtladı.', {'0': _star(c, teams[a.team])}));
    final cr = c.criteria.reduce((x, y) => (a.criteria[y.key]! - b.criteria[y.key]!) * y.weight > (a.criteria[x.key]! - b.criteria[x.key]!) * x.weight ? y : x);
    out.add(a.total - b.total < 2
        ? Lf('Kıl payı bir sonuç: aradaki fark yalnızca {0} puan.', {'0': (a.total - b.total).toStringAsFixed(1)})
        : Lf('Farkı en çok {0} yarattı.', {'0': cr.label}));
    out.add(Lf('Diğer tarafta en parlak seçim {0}.', {'0': _star(c, teams[b.team])}));
  }
  return [...out, ..._scenes(c, teams)].join(' ');
}

String _short(String name) {
  final parts = name.split(' ');
  return parts.length > 1 ? parts.last : name;
}

/// Güncel forma göre yorum: en formdaki oyuncu övülür, formu düşük (≤5)
/// oyuncu varsa zayıf yön olarak söylenir.
({String strength, String? weakness}) formNotes(List<Item> team) {
  if (team.isEmpty) return (strength: L('Kadro boş.'), weakness: null);
  int f(Item i) => i.scores['form'] ?? 5;
  final byForm = [...team]..sort((a, b) => f(b).compareTo(f(a)));
  final top = byForm.first, low = byForm.last;
  final avg = team.map(f).reduce((a, b) => a + b) / team.length;
  final strength = f(top) >= 9
      ? Lf('{0} formunun zirvesinde; kadroyu sırtlıyor.', {'0': _short(top.name)})
      : avg >= 7.5
      ? Lf('Kadronun genel formu yüksek; {0} önde.', {'0': _short(top.name)})
      : Lf('{0} kadronun en formdaki ismi.', {'0': _short(top.name)});
  final weakness = f(low) <= 5
      ? Lf('{0} formsuz; son dönemde beklentinin altında.', {'0': _short(low.name)})
      : avg < 6.5
      ? L('Kadronun genel formu düşük.')
      : null;
  return (strength: strength, weakness: weakness);
}

/// NORMAL modda kazanma payı: yapay zekânın (ya da yerel hakemin) toplam
/// puanlarından yüzde; toplamı her zaman tam 100. Puan farkı büyüdükçe pay
/// açılır (2 puan fark ≈ %56-44, 10 puan ≈ %77-23).
Map<int, int> winShares(List<TeamScore> teams) {
  if (teams.isEmpty) return const {};
  final top = teams.map((t) => t.total).reduce(max);
  final w = {for (final t in teams) t.team: exp(0.12 * (t.total - top))};
  final sum = w.values.reduce((a, b) => a + b);
  final raw = {for (final e in w.entries) e.key: e.value / sum * 100};
  final out = {for (final e in raw.entries) e.key: e.value.floor()};
  // Yuvarlama artığı en büyük küsurlulara: toplam tam 100.
  var left = 100 - out.values.reduce((a, b) => a + b);
  final order = raw.keys.toList()..sort((a, b) => (raw[b]! - out[b]!).compareTo(raw[a]! - out[a]!));
  for (final k in order) {
    if (left <= 0) break;
    out[k] = out[k]! + 1;
    left--;
  }
  return out;
}
