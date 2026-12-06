/// Everything the penguin's rules may look at: the time and the day's log.
///
/// Built by the dashboard from data Home already has. A new rule that needs
/// more facts (water, fasting, weekday, streaks...) adds a field here.
class MascotContext {
  /// Local time the scene is evaluated for.
  final DateTime now;

  /// Calories eaten as a share of the daily goal: 0.5 means half, 1.2 means
  /// 20 % over. Burned calories raise the goal, as on the calorie ring.
  final double kcalProgress;

  final bool hasBreakfast;
  final bool hasLunch;
  final bool hasDinner;
  final bool hasSnack;

  const MascotContext({
    required this.now,
    required this.kcalProgress,
    this.hasBreakfast = false,
    this.hasLunch = false,
    this.hasDinner = false,
    this.hasSnack = false,
  });

  /// Share of the goal from which the ring counts as closed.
  static const double ringClosedAt = 0.9;

  /// Share of the goal from which the penguin is stuffed rather than full.
  static const double stuffedAt = 1.1;

  bool get ringClosed => kcalProgress >= ringClosedAt;

  /// December to February (northern hemisphere).
  bool get isWinter =>
      now.month == DateTime.december ||
      now.month == DateTime.january ||
      now.month == DateTime.february;

  /// 07:00 to 17:59.
  bool get isDaytime => now.hour >= 7 && now.hour < 18;

  /// 18:00 to 23:59.
  bool get isEvening => now.hour >= 18;
}
