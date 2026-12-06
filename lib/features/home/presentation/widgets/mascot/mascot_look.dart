/// What the Home penguin looks like at one moment: its mood plus everything
/// it wears, holds or has going on around it.
///
/// A [MascotLook] is pure data. Rules in `mascot_rules.dart` build it, and
/// `penguin_painter.dart` draws it. Adding a new animation means adding a
/// value here (an accessory, a prop or an effect), drawing it in the
/// painter, and writing a rule that switches it on.
library;

/// How full the penguin feels, derived from the day's calorie ring.
enum MascotMood {
  /// The ring is still open: droopy eyes, thin belly.
  hungry,

  /// The ring is closed: happy closed eyes, rosy cheeks.
  full,

  /// Well past the goal: round belly, a bit dazed.
  stuffed,
}

/// Things the penguin wears. Several can be worn at once.
enum MascotAccessory { beanie, scarf }

/// The one thing the penguin holds in its flippers, if any.
enum MascotProp { none, teaCup, begSign }

/// Animated extras around or on the penguin. Several can run at once.
enum MascotEffect { snowfall, stomachGrowl }

/// The short line shown in the speech bubble under the penguin.
enum MascotMessage { hungry, full, stuffed, tea, beg }

class MascotLook {
  final MascotMood mood;

  /// 0 (barely hungry) to 1 (starving). Only read while [mood] is
  /// [MascotMood.hungry]; it steers how droopy the eyes are.
  final double hunger;
  final Set<MascotAccessory> accessories;
  final MascotProp prop;
  final Set<MascotEffect> effects;
  final MascotMessage message;

  const MascotLook({
    required this.mood,
    this.hunger = 0,
    this.accessories = const {},
    this.prop = MascotProp.none,
    this.effects = const {},
    required this.message,
  });

  MascotLook copyWith({
    MascotMood? mood,
    double? hunger,
    Set<MascotAccessory>? accessories,
    MascotProp? prop,
    Set<MascotEffect>? effects,
    MascotMessage? message,
  }) {
    return MascotLook(
      mood: mood ?? this.mood,
      hunger: hunger ?? this.hunger,
      accessories: accessories ?? this.accessories,
      prop: prop ?? this.prop,
      effects: effects ?? this.effects,
      message: message ?? this.message,
    );
  }

  /// Returns a copy that also wears [items].
  MascotLook wearing(Iterable<MascotAccessory> items) =>
      copyWith(accessories: {...accessories, ...items});

  /// Returns a copy that also shows [items].
  MascotLook withEffects(Iterable<MascotEffect> items) =>
      copyWith(effects: {...effects, ...items});

  bool has(MascotAccessory accessory) => accessories.contains(accessory);

  bool shows(MascotEffect effect) => effects.contains(effect);

  @override
  bool operator ==(Object other) =>
      other is MascotLook &&
      other.mood == mood &&
      other.hunger == hunger &&
      other.prop == prop &&
      other.message == message &&
      _sameSet(other.accessories, accessories) &&
      _sameSet(other.effects, effects);

  @override
  int get hashCode => Object.hash(
    mood,
    hunger,
    prop,
    message,
    Object.hashAllUnordered(accessories),
    Object.hashAllUnordered(effects),
  );

  static bool _sameSet<T>(Set<T> a, Set<T> b) =>
      a.length == b.length && a.containsAll(b);

  @override
  String toString() =>
      'MascotLook($mood, hunger: ${hunger.toStringAsFixed(2)}, '
      'accessories: $accessories, prop: $prop, effects: $effects, '
      'message: $message)';
}
