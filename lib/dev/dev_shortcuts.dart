import 'dart:math';

import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../arena/arena_duel.dart';
import '../core/catalog.dart';
import '../game/lineup.dart';
import '../match/football_match.dart';

/// Yalnızca yerel deneme derlemesinde (--dart-define=DEV_TOOLS=true) açık.
/// Mağaza derlemelerinde bu bayrak yok; kısa yol hiç çalışmaz.
const devTools = bool.fromEnvironment('DEV_TOOLS');

/// `?arena=<kategori id>` ile açılırsa açık artırmayı atlayıp rastgele
/// kadrolarla doğrudan arena düellosunu başlatır.
Future<void> maybeOpenDevArena(BuildContext context, Catalog catalog) async {
  if (!devTools) return;
  final id = Uri.base.queryParameters['arena'];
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
