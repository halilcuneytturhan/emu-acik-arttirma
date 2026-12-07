/// Değerlendirme sonuç modeli ve yerel kural değerlendirmesi.
///
/// Yerel değerlendirme yapay zekâ DEĞİLDİR; internet yokken açıkça
/// "Yerel kural değerlendirmesi" etiketiyle gösterilir. Fiyat, kalan para,
/// oyuncu adı, sıra veya bot/insan olmak puanı etkilemez.
library;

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
        criteria: (j['criteria'] as Map<String, dynamic>)
            .map((k, v) => MapEntry(k, (v as num).toDouble())),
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
        teams: (j['teams'] as List)
            .map((e) => TeamScore.fromJson(e as Map<String, dynamic>))
            .toList(),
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
({List<int> winners, String? tieBrokenBy}) pickWinners(
    Category c, List<TeamScore> teams) {
  final best = teams.map((t) => t.total).reduce(max);
  var top = teams.where((t) => (t.total - best).abs() < 0.05).toList();
  if (top.length == 1) return (winners: [top.first.team], tieBrokenBy: null);
  final bestPrimary =
      top.map((t) => t.criteria[c.primary] ?? 0).reduce(max);
  top = top
      .where((t) => ((t.criteria[c.primary] ?? 0) - bestPrimary).abs() < 0.05)
      .toList();
  return (
    winners: top.map((t) => t.team).toList()..sort(),
    tieBrokenBy: c.criterion(c.primary).label,
  );
}

/// Takım-düzeyi hesaplanan ölçüt: rol/etiket çeşitliliği ve dengesizlik
/// cezası. 0..10.
double computedScore(Category c, List<Item> team) {
  if (team.isEmpty) return 0;
  final roles = team.map((i) => i.role ?? i.tags.firstOrNull ?? i.id).toSet();
  final diversity = roles.length / team.length; // 0.2..1
  final base = c.criteria.where((cr) => !cr.computed).toList();
  // Ölçüt ortalamalarının dengesi: en zayıf ölçüt ne kadar gerideyse ceza.
  final avgs = [
    for (final cr in base)
      team.map((i) => i.scores[cr.key] ?? 5).reduce((a, b) => a + b) /
          team.length,
  ];
  final spread = avgs.isEmpty ? 0 : avgs.reduce(max) - avgs.reduce(min);
  final v = 4 + 6 * diversity - spread * 0.5;
  return v.clamp(0, 10).toDouble();
}

class LocalEvaluator {
  const LocalEvaluator();

  /// [lineups]: oyuncuların kadro dizilişi ([resolveLineup]). Futbol
  /// kadrolarında mevkisi dışında oynayan oyuncu puanı düşürür.
  Verdict evaluate(Category c, List<List<Item>> teams, {List<List<int>>? lineups, List<Formation>? formations}) {
    final scores = <TeamScore>[];
    for (var t = 0; t < teams.length; t++) {
      final team = teams[t];
      final f = formations != null && t < formations.length ? formations[t] : Formation.diamond;
      final lineup = lineups != null && t < lineups.length ? lineups[t] : resolveLineup(c, team, null, f);
      final fit = lineupFit(c, team, lineup, f);
      final chem = teamSynergy(c, team, lineup, f);
      final m = <String, double>{};
      for (final cr in c.criteria) {
        if (cr.computed) {
          m[cr.key] = round1(computedScore(c, team));
        } else {
          // En güçlü üç seçeneğe biraz daha ağırlık: yıldız etkisi.
          final vals = team.map((i) => (i.scores[cr.key] ?? 5).toDouble()).toList()
            ..sort((a, b) => b.compareTo(a));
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
      final sorted = c.criteria.toList()
        ..sort((a, b) => (m[b.key]!).compareTo(m[a.key]!));
      scores.add(TeamScore(
        team: t,
        criteria: m,
        total: weightedTotal(c, m),
        strength: '${sorted.first.label} öne çıkıyor.',
        weakness: fit < 0.8
            ? (isPositional(c) ? 'Bazı oyuncular mevkisi dışında oynuyor.' : 'Bazı seçimler kendi yuvasında değil.')
            : chem < 7
            ? (isPositional(c)
                ? 'Takım kimyası zayıf: yan yana oynayanlar uyumsuz.'
                : isPack(c)
                ? 'Ekosistem dengesiz: yan yana aynı türden ya da aynı güçte hayvanlar var.'
                : 'Uyum zayıf: yan yana duranlar birbirini tamamlamıyor.')
            : '${sorted.last.label} görece zayıf.',
      ));
    }
    final w = pickWinners(c, scores);
    return Verdict(
      source: JudgeSource.local,
      teams: scores,
      winners: w.winners,
      tieBrokenBy: w.tieBrokenBy,
      summary: 'Puanlar kategorinin ilan edilmiş ölçütleriyle cihazda hesaplandı.',
    );
  }
}
