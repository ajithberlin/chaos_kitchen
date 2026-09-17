import 'package:flutter/material.dart';
import '../game/level/level_def.dart';
import '../game/registry/content_database.dart';
import '../game/systems/match_balance.dart';

Future<GameDifficulty?> showMatchSetup(
    BuildContext context, LevelDef level, int chefs) {
  var difficulty = GameDifficulty.normal;
  return showDialog<GameDifficulty>(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, setState) {
            final config = MatchBalanceResolver.resolve(
                level: level, playerCount: chefs, difficulty: difficulty);
            return AlertDialog(
              title: Text(level.name),
              content: SingleChildScrollView(
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(
                        '$chefs ${chefs == 1 ? 'chef' : 'chefs'} · ${level.duration.round()} seconds'),
                    const SizedBox(height: 16),
                    Wrap(spacing: 8, children: [
                      for (final choice in GameDifficulty.values)
                        ChoiceChip(
                            label: Text(choice.label),
                            selected: difficulty == choice,
                            onSelected: (_) =>
                                setState(() => difficulty = choice))
                    ]),
                    const SizedBox(height: 16),
                    Text('Serve ${config.dishTargets.first} dishes to clear',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text(
                        '★ ${config.dishTargets[0]}   ★★ ${config.dishTargets[1]}   ★★★ ${config.dishTargets[2]}'),
                    const SizedBox(height: 12),
                    Text(
                        '${config.initialPlates} shared plates · Wash to reuse'),
                    const SizedBox(height: 12),
                    Text(config.recipePool
                        .map((id) =>
                            ContentDatabase.instance!.recipes.byId(id).label)
                        .join(' · ')),
                  ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('CANCEL')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, difficulty),
                    child: const Text('START SHIFT'))
              ],
            );
          }));
}
