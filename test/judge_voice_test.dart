import 'dart:convert';
import 'dart:io';

import 'package:emu_acik_artirma/core/models.dart';
import 'package:emu_acik_artirma/game/evaluator.dart';
import 'package:emu_acik_artirma/game/judge_voice.dart';
import 'package:emu_acik_artirma/l10n/en_strings.dart';
import 'package:flutter_test/flutter_test.dart';

/// Hakem her kategoride o kategorinin diliyle konuşur: yemekte maç, garajda
/// raunt geçmez.
void main() {
  final cats = [
    for (final c in jsonDecode(File('assets/data/catalog.json').readAsStringSync())['categories'] as List) Category.fromJson(c as Map<String, dynamic>),
  ];

  test('konu eşlemesi eksiksiz ve sunucuyla aynı', () {
    expect(judgeTopics.keys.toSet(), {for (final c in cats) c.id});
    final ts = File('supabase/functions/judge/voice.ts').readAsStringSync();
    final server = {for (final m in RegExp(r'^  (\w+): "(\w+)",$', multiLine: true).allMatches(ts)) m[1]!: m[2]!};
    expect(server, judgeTopics);
    for (final e in judgeVoices.entries) {
      for (final (label, _) in e.value.scenes) {
        expect(ts, contains("'$label'"), reason: '${e.key} senaryosu sunucuda yok');
        expect(enStrings, contains(label));
      }
      for (final s in [e.value.strength, e.value.weakness, e.value.alike]) {
        expect(enStrings, contains(s));
      }
    }
  });

  test('yerel yorum her kategoride seçimlerin adını ve kategorinin dilini kullanır', () {
    final sporty = RegExp(r'maç|gol|forvet|nakavt|raunt|ringde|dövüş|derbi', caseSensitive: false);
    for (final c in cats) {
      final teams = [c.items.take(5).toList(), c.items.skip(5).take(5).toList()];
      for (final plain in [false, true]) {
        final v = const LocalEvaluator().evaluate(c, teams, plain: plain);
        for (final t in v.teams) {
          expect(t.strength, isNotEmpty, reason: c.id);
          expect(t.strength + t.weakness, isNot(contains('{')), reason: c.id);
        }
        // Tariflerin ayrı şef jürisi özeti var.
        if (c.id.startsWith('recipe_')) continue;
        expect(teams.any((t) => t.any((i) => v.summary.contains(i.name))), isTrue, reason: '${c.id}: özet genel kalmış');
        for (final (label, _) in voiceFor(c.id, c.group).scenes) {
          expect(v.summary, contains(label), reason: c.id);
        }
        if (c.group != 'Futbol ve Spor') {
          var text = '${v.summary} ${v.teams.map((t) => '${t.strength} ${t.weakness}').join(' ')}';
          for (final i in c.items) {
            text = text.replaceAll(i.name, '');
          }
          for (final cr in c.criteria) {
            text = text.replaceAll(cr.label, '');
          }
          expect(sporty.firstMatch(text)?[0], isNull, reason: '${c.id}: $text');
        }
      }
    }
  });

  test('boş takımda bile çökmez', () {
    final c = cats.first;
    final v = const LocalEvaluator().evaluate(c, [c.items.take(5).toList(), const []]);
    expect(v.winners, [0]);
    expect(v.teams[1].weakness, 'Hiç seçim yapılmadı.');
  });
}
