import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/features/home/presentation/widgets/mascot/mascot_context.dart';
import 'package:opennutritracker/features/home/presentation/widgets/mascot/mascot_look.dart';
import 'package:opennutritracker/features/home/presentation/widgets/mascot/mascot_rules.dart';

void main() {
  const director = MascotDirector();

  MascotLook resolve(
    DateTime now, {
    double progress = 0.5,
    bool breakfast = true,
    bool lunch = false,
    bool dinner = false,
  }) {
    return director.resolve(
      MascotContext(
        now: now,
        kcalProgress: progress,
        hasBreakfast: breakfast,
        hasLunch: lunch,
        hasDinner: dinner,
      ),
    );
  }

  // A summer morning, so no seasonal rule applies.
  final summerMorning = DateTime(2026, 7, 1, 9);

  group('mood from the calorie ring', () {
    test('hungry while the ring is open, hungrier when emptier', () {
      final empty = resolve(summerMorning, progress: 0);
      final half = resolve(summerMorning, progress: 0.45);
      expect(empty.mood, MascotMood.hungry);
      expect(half.mood, MascotMood.hungry);
      expect(empty.hunger, greaterThan(half.hunger));
      expect(empty.message, MascotMessage.hungry);
    });

    test('full once the ring is closed', () {
      final look = resolve(summerMorning, progress: 0.95);
      expect(look.mood, MascotMood.full);
      expect(look.message, MascotMessage.full);
    });

    test('stuffed well past the goal', () {
      expect(resolve(summerMorning, progress: 1.3).mood, MascotMood.stuffed);
    });
  });

  group('winter', () {
    test('beanie, scarf and snow during the day', () {
      final look = resolve(DateTime(2026, 12, 6, 10));
      expect(look.accessories, {MascotAccessory.beanie, MascotAccessory.scarf});
      expect(look.shows(MascotEffect.snowfall), isTrue);
      expect(look.prop, MascotProp.none);
    });

    test('tea in the evening, beanie off', () {
      final look = resolve(DateTime(2027, 1, 15, 20), lunch: true);
      expect(look.prop, MascotProp.teaCup);
      expect(look.has(MascotAccessory.beanie), isFalse);
      expect(look.has(MascotAccessory.scarf), isTrue);
      expect(look.message, MascotMessage.tea);
    });

    test('no winter outfit in summer', () {
      final look = resolve(DateTime(2026, 7, 1, 20));
      expect(look.accessories, isEmpty);
      expect(look.prop, MascotProp.none);
    });
  });

  group('missed breakfast', () {
    test('begs with a rumbling stomach from 11:00 without breakfast', () {
      final look = resolve(
        DateTime(2026, 7, 1, 11),
        progress: 0,
        breakfast: false,
      );
      expect(look.prop, MascotProp.begSign);
      expect(look.shows(MascotEffect.stomachGrowl), isTrue);
      expect(look.message, MascotMessage.beg);
    });

    test('not before 11:00', () {
      final look = resolve(
        DateTime(2026, 7, 1, 10, 59),
        progress: 0,
        breakfast: false,
      );
      expect(look.prop, MascotProp.none);
    });

    test('logging breakfast or lunch ends it', () {
      final at = DateTime(2026, 7, 1, 12);
      expect(resolve(at, breakfast: true).prop, MascotProp.none);
      expect(resolve(at, breakfast: false, lunch: true).prop, MascotProp.none);
    });

    test('wins over the winter tea', () {
      final look = resolve(
        DateTime(2026, 12, 6, 19),
        progress: 0,
        breakfast: false,
      );
      expect(look.prop, MascotProp.begSign);
    });
  });

  test('a custom rule list is honoured', () {
    const onlyMood = MascotDirector(rules: [MoodFromRingRule()]);
    final look = onlyMood.resolve(
      MascotContext(now: DateTime(2026, 12, 6, 12), kcalProgress: 1),
    );
    expect(look.accessories, isEmpty);
    expect(look.prop, MascotProp.none);
    expect(look.mood, MascotMood.full);
  });
}
