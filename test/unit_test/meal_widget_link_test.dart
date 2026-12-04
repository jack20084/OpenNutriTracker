import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/core/utils/widget/calorie_widget_snapshot.dart';
import 'package:opennutritracker/core/utils/widget/meal_widget_link.dart';
import 'package:opennutritracker/features/add_meal/presentation/add_meal_type.dart';

void main() {
  group('MealWidgetLink', () {
    test('reads the meal of each widget link', () {
      expect(
        MealWidgetLink.addMealTypeOf(
          Uri.parse('opennutritracker://add-meal?meal=breakfast&homeWidget'),
        ),
        AddMealType.breakfastType,
      );
      expect(
        MealWidgetLink.addMealTypeOf(
          Uri.parse('opennutritracker://add-meal?meal=snack&homeWidget'),
        ),
        AddMealType.snackType,
      );
    });

    test('round-trips every meal type', () {
      for (final type in AddMealType.values) {
        expect(
          MealWidgetLink.addMealTypeOf(MealWidgetLink.forMeal(type)),
          type,
        );
      }
    });

    test('keeps the query item home_widget needs', () {
      final uri = MealWidgetLink.forMeal(AddMealType.lunchType);
      expect(uri.queryParameters.containsKey('homeWidget'), isTrue);
    });

    test('ignores other links', () {
      expect(MealWidgetLink.addMealTypeOf(null), isNull);
      expect(
        MealWidgetLink.addMealTypeOf(
          Uri.parse('opennutritracker://add-meal?meal=brunch&homeWidget'),
        ),
        isNull,
      );
      expect(
        MealWidgetLink.addMealTypeOf(
          Uri.parse('opennutritracker://diary?meal=lunch&homeWidget'),
        ),
        isNull,
      );
      expect(
        MealWidgetLink.addMealTypeOf(
          Uri.parse('https://add-meal?meal=lunch&homeWidget'),
        ),
        isNull,
      );
    });
  });

  group('CalorieWidgetSnapshot meals', () {
    const meals = CalorieWidgetMeals(
      breakfast: CalorieWidgetMeal(kcal: 420, targetKcal: 500),
      lunch: CalorieWidgetMeal(kcal: 0, targetKcal: 700),
      dinner: CalorieWidgetMeal(kcal: 610, targetKcal: 600),
      snack: CalorieWidgetMeal(kcal: 0, targetKcal: 0),
    );

    test('writes each meal under the name its link carries', () {
      final snapshot = CalorieWidgetSnapshot.fromHome(
        consumedKcal: 1030,
        goalKcal: 2000,
        offsetMinutes: 0,
        meals: meals,
        now: DateTime(2026, 12, 4, 12),
      );
      final json = jsonDecode(jsonEncode(snapshot.toJson())) as Map;
      expect(json['meals'], {
        'breakfast': {'kcal': 420, 'target': 500},
        'lunch': {'kcal': 0, 'target': 700},
        'dinner': {'kcal': 610, 'target': 600},
        'snack': {'kcal': 0, 'target': 0},
      });
      for (final name in (json['meals'] as Map).keys) {
        expect(
          MealWidgetLink.addMealTypeOf(
            Uri.parse('opennutritracker://add-meal?meal=$name&homeWidget'),
          ),
          isNotNull,
          reason: name as String,
        );
      }
    });

    test('drops the meals without a goal', () {
      final snapshot = CalorieWidgetSnapshot.fromHome(
        consumedKcal: 1030,
        goalKcal: 0,
        offsetMinutes: 0,
        meals: meals,
        now: DateTime(2026, 12, 4, 12),
      );
      expect(snapshot.meals, isNull);
      expect(snapshot.toJson().containsKey('meals'), isFalse);
    });
  });
}
