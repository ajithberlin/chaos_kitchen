import '../registry/recipe_def.dart';

/// A live customer order (GDD 4.3).
class Order {
  Order(this.recipe) : timeLeft = recipe.timeLimit;

  final Recipe recipe;
  double timeLeft;

  double get fraction =>
      recipe.timeLimit <= 0 ? 0 : (timeLeft / recipe.timeLimit).clamp(0.0, 1.0);
}

/// Result of serving a plate at the window (GDD 4.5).
enum ServeGrade { perfect, partial, wrong }

class ServeResult {
  ServeResult(this.grade, {this.order, this.timeFraction = 0});
  final ServeGrade grade;
  final Order? order;

  /// Remaining-time fraction of the matched order (for time bonus).
  final double timeFraction;
}
