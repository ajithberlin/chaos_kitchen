import '../components/order.dart';

/// Score + combo system (GDD 4.6). Pure Dart.
///
/// Perfect serve: (base + timeBonus) * comboMultiplier.
///   timeBonus = 50% of base scaled by remaining order time.
/// Combo: +1 per perfect serve; multiplier = 1 + 0.1 * combo, capped at 2.0.
/// The combo decays to zero if no perfect serve happens within 6 seconds.
class Scoring {
  Scoring({this.wrongPenaltyValue = wrongPenalty});
  final int wrongPenaltyValue;
  int score = 0;
  int combo = 0;

  /// Seconds since the last perfect serve.
  double _sincePerfect = 0;

  static const double comboWindow = 6.0;
  static const double maxMultiplier = 2.0;
  static const int wrongPenalty = 10;

  double get multiplier =>
      (1.0 + 0.1 * combo).clamp(1.0, maxMultiplier).toDouble();

  bool get comboHot => combo > 0;

  void update(double dt) {
    if (combo > 0) {
      _sincePerfect += dt;
      if (_sincePerfect >= comboWindow) {
        combo = 0;
        _sincePerfect = 0;
      }
    }
  }

  /// Returns the points actually awarded.
  int applyServe(ServeResult result, int baseScore) {
    switch (result.grade) {
      case ServeGrade.perfect:
        final timeBonus = (baseScore * 0.5 * result.timeFraction).round();
        final points = ((baseScore + timeBonus) * multiplier).round();
        score += points;
        combo += 1;
        _sincePerfect = 0;
        return points;
      case ServeGrade.partial:
        return 0;
      case ServeGrade.wrong:
        score = score - wrongPenaltyValue;
        if (score < 0) score = 0;
        combo = 0;
        _sincePerfect = 0;
        return -wrongPenaltyValue;
    }
  }

  /// Order timeout / mistake penalty: resets the combo.
  void fail(int penalty) {
    score = score - penalty;
    if (score < 0) score = 0;
    combo = 0;
    _sincePerfect = 0;
  }
}
