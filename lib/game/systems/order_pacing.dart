import 'dart:math';
import '../level/level_def.dart';
import 'match_balance.dart';

/// Arrival opportunity budget; kitchen throughput still requires playtesting.
class OrderPacing {
  static const firstTicketSeconds = 1.25;

  static double interval(
      LevelDef level, ResolvedMatchConfig config, double elapsed) {
    final window = max(
        1.0, level.duration - firstTicketSeconds - config.referencePrepSeconds);
    final planned =
        (config.dishTargets.last * 1.20 * max(1.0, config.intervalMultiplier))
            .ceil();
    final mean = window / max(1, planned - 1);
    final t = ((elapsed - firstTicketSeconds) / window).clamp(0.0, 1.0);
    final rush =
        level.isBoss && elapsed >= level.bossRushTime ? config.rushRate : 1.0;
    return max(2.0, mean * (1.15 - .30 * t) * config.intervalMultiplier / rush);
  }
}
