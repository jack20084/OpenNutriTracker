import 'package:opennutritracker/features/home/presentation/widgets/mascot/mascot_context.dart';
import 'package:opennutritracker/features/home/presentation/widgets/mascot/mascot_look.dart';

/// One building block of the penguin's scene.
///
/// The [MascotDirector] starts from a plain look and runs every rule whose
/// [appliesTo] is true, in list order. Each rule changes the look a little
/// (adds a scarf, hands over a tea cup, ...). A rule further down the list
/// wins where two rules set the same thing, so put the more important
/// scene later.
///
/// To add an animation: draw it in `PenguinPainter`, give it a value in
/// `mascot_look.dart`, write a rule here and add it to [defaultMascotRules].
abstract class MascotRule {
  const MascotRule();

  /// Short stable name, handy in tests and logs.
  String get id;

  bool appliesTo(MascotContext context);

  MascotLook apply(MascotLook look, MascotContext context);
}

/// Hungry while the calorie ring is open, full once it is closed, stuffed
/// well past the goal.
class MoodFromRingRule extends MascotRule {
  const MoodFromRingRule();

  @override
  String get id => 'mood-from-ring';

  @override
  bool appliesTo(MascotContext context) => true;

  @override
  MascotLook apply(MascotLook look, MascotContext context) {
    final progress = context.kcalProgress;
    if (progress >= MascotContext.stuffedAt) {
      return look.copyWith(
        mood: MascotMood.stuffed,
        hunger: 0,
        message: MascotMessage.stuffed,
      );
    }
    if (context.ringClosed) {
      return look.copyWith(
        mood: MascotMood.full,
        hunger: 0,
        message: MascotMessage.full,
      );
    }
    final hunger = (1 - progress / MascotContext.ringClosedAt).clamp(0.0, 1.0);
    return look.copyWith(
      mood: MascotMood.hungry,
      hunger: hunger,
      message: MascotMessage.hungry,
    );
  }
}

/// Winter daytime: beanie and scarf, with snow falling.
class WinterDaytimeOutfitRule extends MascotRule {
  const WinterDaytimeOutfitRule();

  @override
  String get id => 'winter-daytime-outfit';

  @override
  bool appliesTo(MascotContext context) =>
      context.isWinter && context.isDaytime;

  @override
  MascotLook apply(MascotLook look, MascotContext context) => look
      .wearing(const [MascotAccessory.beanie, MascotAccessory.scarf])
      .withEffects(const [MascotEffect.snowfall]);
}

/// Winter evening: back inside, scarf still on, a cup of tea in hand.
class WinterEveningTeaRule extends MascotRule {
  const WinterEveningTeaRule();

  @override
  String get id => 'winter-evening-tea';

  @override
  bool appliesTo(MascotContext context) =>
      context.isWinter && context.isEvening;

  @override
  MascotLook apply(MascotLook look, MascotContext context) => look
      .wearing(const [MascotAccessory.scarf])
      .copyWith(prop: MascotProp.teaCup, message: MascotMessage.tea);
}

/// From 11:00, while no breakfast, lunch or dinner is logged: the stomach
/// rumbles and the penguin begs for food with a sign. Logging any main meal
/// ends it. Last in the list, so it wins over the tea.
class MissedBreakfastRule extends MascotRule {
  const MissedBreakfastRule();

  /// Hour from which a missing breakfast counts as missed.
  static const int fromHour = 11;

  @override
  String get id => 'missed-breakfast';

  @override
  bool appliesTo(MascotContext context) =>
      context.now.hour >= fromHour &&
      !context.hasBreakfast &&
      !context.hasLunch &&
      !context.hasDinner;

  @override
  MascotLook apply(MascotLook look, MascotContext context) => look
      .withEffects(const [MascotEffect.stomachGrowl])
      .copyWith(
        mood: MascotMood.hungry,
        hunger: 1,
        prop: MascotProp.begSign,
        message: MascotMessage.beg,
      );
}

/// The rules Home uses, in the order they run.
const List<MascotRule> defaultMascotRules = [
  MoodFromRingRule(),
  WinterDaytimeOutfitRule(),
  WinterEveningTeaRule(),
  MissedBreakfastRule(),
];

/// Turns a [MascotContext] into the [MascotLook] to draw.
class MascotDirector {
  final List<MascotRule> rules;

  const MascotDirector({this.rules = defaultMascotRules});

  MascotLook resolve(MascotContext context) {
    var look = const MascotLook(
      mood: MascotMood.hungry,
      message: MascotMessage.hungry,
    );
    for (final rule in rules) {
      if (rule.appliesTo(context)) {
        look = rule.apply(look, context);
      }
    }
    return look;
  }
}
