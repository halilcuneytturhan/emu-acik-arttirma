import 'dart:math';

import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../arena/arena_duel.dart';
import '../core/catalog.dart';
import '../game/lineup.dart';
import '../match/archery_match.dart';
import '../match/football_match.dart';
import '../match/motor_match.dart';
import '../match/quiz_match.dart';
import '../online/match_link.dart';

/// Yalnızca yerel deneme derlemesinde (--dart-define=DEV_TOOLS=true) açık.
/// Mağaza derlemelerinde bu bayrak yok; kısa yol hiç çalışmaz.
const devTools = bool.fromEnvironment('DEV_TOOLS');

/// `?arena=<kategori id>` ile açılırsa açık artırmayı atlayıp rastgele
/// kadrolarla doğrudan arena düellosunu başlatır.
Future<void> maybeOpenDevArena(BuildContext context, Catalog catalog) async {
  if (!devTools) return;
  final q = Uri.base.queryParameters;
  // `?quiz=` ya da `?archery=<kategori>&link=<kod>&host=1|0`: iki sekmede çevrimiçi deneme.
  // `?motor=<kategori>`: motor yarışı botlara karşı (link= ile çevrimiçi).
  if (q['motor'] != null && q['link'] == null) {
    final cat = catalog.category(q['motor']!.isEmpty ? 'motorsport_stars' : q['motor']!);
    if (cat == null) return;
    final items = [...cat.items]..shuffle(Random());
    MatchTeam t(String n, Color c, int from) =>
        MatchTeam(name: n, color: c, items: items.sublist(from, from + 5), formation: Formation.diamond, arena: true);
    await showMotorMatch(context, category: cat, me: t('Sen', EmuColors.players[0], 0), rival: t('Bot', EmuColors.players[1], 5));
    return;
  }
  final game = q['quiz'] != null ? 'quiz' : (q['archery'] != null ? 'archery' : (q['motor'] != null ? 'motor' : null));
  if (game != null && q['link'] != null) {
    final cat = catalog.category(q[game]!);
    if (cat == null) return;
    final items = [...cat.items]..shuffle(Random(q['link']!.hashCode));
    final host = q['host'] == '1';
    MatchTeam t(String n, Color c, int from) =>
        MatchTeam(name: n, color: c, items: items.sublist(from, from + 5), formation: Formation.diamond, arena: true);
    final a = t('Host', EmuColors.players[0], 0), b = t('Misafir', EmuColors.players[1], 5);
    final link = MatchLink(matchId: 'dev-${q['link']}', host: host);
    if (game == 'motor') {
      await showMotorMatch(context, category: cat, me: host ? a : b, rival: host ? b : a, link: link);
    } else if (game == 'archery') {
      await showArcheryMatch(context, category: cat, me: host ? a : b, rival: host ? b : a, link: link);
    } else {
      await showQuizMatch(context, category: cat, me: host ? a : b, rival: host ? b : a, link: link);
    }
    return;
  }
  final id = q['arena'];
  if (id == null) return;
  final cat = catalog.category(id.isEmpty ? 'strongest_animals' : id);
  if (cat == null) return;
  final items = [...cat.items]..shuffle(Random());
  MatchTeam team(String name, Color color, int from) => MatchTeam(
        name: name,
        color: color,
        items: items.sublist(from, from + 5),
        formation: Formation.diamond,
        arena: true,
      );
  await showArenaDuel(
    context,
    category: cat,
    me: team('Sen', EmuColors.players[0], 0),
    rival: team('Bot', EmuColors.players[1], 5),
  );
}
