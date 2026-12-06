import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_nutriments_entity.dart';

/// A value with the range it may plausibly lie in, for the whole portion.
class EstimateRange {
  final double low;
  final double estimate;
  final double high;

  const EstimateRange(this.low, this.estimate, this.high);

  /// Reads `{low, estimate, high}`, or null when a value is missing or not a
  /// finite, non-negative number. The three are sorted, so a model that
  /// swapped two of them still yields `low <= estimate <= high`.
  static EstimateRange? fromJson(Object? json, {required double max}) {
    if (json is! Map) return null;
    double? read(String key) {
      final value = json[key];
      if (value is! num) return null;
      final d = value.toDouble();
      if (!d.isFinite || d < 0 || d > max) return null;
      return d;
    }

    final low = read('low');
    final estimate = read('estimate');
    final high = read('high');
    if (low == null || estimate == null || high == null) return null;
    final sorted = [low, estimate, high]..sort();
    return EstimateRange(sorted[0], sorted[1], sorted[2]);
  }
}

enum EstimateConfidence { low, medium, high }

/// What the estimate function answered for one photo or description.
///
/// Every number is for the whole portion. Nothing here is logged on its own:
/// the user reviews it in the custom-meal form before it is saved.
class FoodEstimate {
  final String name;
  final EstimateRange weightGrams;
  final EstimateRange energyKcal;
  final EstimateRange proteinGrams;
  final EstimateRange carbsGrams;
  final EstimateRange fatGrams;
  final EstimateConfidence confidence;
  final String reasoning;

  const FoodEstimate({
    required this.name,
    required this.weightGrams,
    required this.energyKcal,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    required this.confidence,
    required this.reasoning,
  });

  /// Parses the function's `estimate` object.
  ///
  /// Returns null when the input showed no food, and throws
  /// [FormatException] when the answer cannot be used.
  static FoodEstimate? fromJson(Object? json) {
    if (json is! Map) throw const FormatException('estimate is not an object');
    if (json['is_food'] == false) return null;

    final weight = EstimateRange.fromJson(json['weight_g'], max: 5000);
    final kcal = EstimateRange.fromJson(json['energy_kcal'], max: 20000);
    final protein = EstimateRange.fromJson(json['protein_g'], max: 2000);
    final carbs = EstimateRange.fromJson(json['carbs_g'], max: 2000);
    final fat = EstimateRange.fromJson(json['fat_g'], max: 2000);
    if (weight == null ||
        kcal == null ||
        protein == null ||
        carbs == null ||
        fat == null) {
      throw const FormatException('estimate is missing a value');
    }
    if (weight.estimate < 1) {
      throw const FormatException('estimated weight is zero');
    }
    final name = json['name'];
    final reasoning = json['reasoning'];
    return FoodEstimate(
      name: name is String ? name.trim() : '',
      weightGrams: weight,
      energyKcal: kcal,
      proteinGrams: protein,
      carbsGrams: carbs,
      fatGrams: fat,
      confidence: switch (json['confidence']) {
        'high' => EstimateConfidence.high,
        'medium' => EstimateConfidence.medium,
        _ => EstimateConfidence.low,
      },
      reasoning: reasoning is String ? reasoning.trim() : '',
    );
  }

  /// A per-100 g value from a whole-portion value, rounded to one decimal.
  double _per100(double portionValue, double grams) =>
      (portionValue / grams * 100 * 10).roundToDouble() / 10;

  /// A new custom meal holding the estimate, for the custom-meal form.
  ///
  /// One serving is the estimated portion, and the nutrition is stored per
  /// 100 g as the app does for every food. [grams] lets the user's corrected
  /// weight replace the estimate; the per-100 g values are derived from the
  /// estimated totals and the estimated weight, so they describe the food,
  /// not the portion.
  MealEntity toMealEntity({
    String? code,
    double? grams,
    String? localImagePath,
  }) {
    final base = MealEntity.empty();
    final estimatedGrams = weightGrams.estimate;
    final portion = grams ?? estimatedGrams;
    return MealEntity(
      code: code ?? base.code,
      name: name.isEmpty ? null : name,
      url: null,
      mealQuantity: _round(portion),
      mealUnit: 'g',
      servingQuantity: portion,
      servingUnit: 'g',
      servingSize: '',
      nutriments: MealNutrimentsEntity(
        energyKcal100: _per100(energyKcal.estimate, estimatedGrams),
        carbohydrates100: _per100(carbsGrams.estimate, estimatedGrams),
        fat100: _per100(fatGrams.estimate, estimatedGrams),
        proteins100: _per100(proteinGrams.estimate, estimatedGrams),
        sugars100: null,
        saturatedFat100: null,
        fiber100: null,
      ),
      source: MealSourceEntity.custom,
      localImagePath: localImagePath,
    );
  }

  static String _round(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(1);
}
