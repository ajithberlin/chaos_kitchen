import 'package:flutter_test/flutter_test.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';
import 'package:chaos_kitchen/game/systems/match_balance.dart';
import 'package:chaos_kitchen/game/systems/order_pacing.dart';

void main() {
  test('every authored combination offers enough tickets for three stars', () {
    for (final level in ContentDatabase.instance!.levels.all) {
      for (final difficulty in GameDifficulty.values) {
        for (var chefs = 1; chefs <= 6; chefs++) {
          final config = MatchBalanceResolver.resolve(
              level: level, playerCount: chefs, difficulty: difficulty);
          var time = OrderPacing.firstTicketSeconds;
          var offered = 0;
          while (time <= level.duration - config.referencePrepSeconds) {
            offered++;
            time += OrderPacing.interval(level, config, time);
          }
          expect(offered, greaterThanOrEqualTo(config.dishTargets.last),
              reason:
                  '${level.id} ${difficulty.name} $chefs chefs must have enough potential orders');
        }
      }
    }
  });
}
