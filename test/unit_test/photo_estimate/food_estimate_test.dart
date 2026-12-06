import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:opennutritracker/features/photo_estimate/data/food_estimate_api.dart';
import 'package:opennutritracker/features/photo_estimate/domain/food_estimate.dart';

Map<String, Object?> _range(num low, num estimate, num high) => {
  'low': low,
  'estimate': estimate,
  'high': high,
};

Map<String, Object?> _croissant() => {
  'is_food': true,
  'name': 'Schokocroissant',
  'weight_g': _range(70, 85, 100),
  'energy_kcal': _range(320, 380, 450),
  'protein_g': _range(6, 7, 9),
  'carbs_g': _range(35, 40, 46),
  'fat_g': _range(17, 21, 25),
  'confidence': 'medium',
  'reasoning': 'Typische Größe vom Bäcker.',
};

void main() {
  group('FoodEstimate.fromJson', () {
    test('reads a full estimate', () {
      final estimate = FoodEstimate.fromJson(_croissant())!;
      expect(estimate.name, 'Schokocroissant');
      expect(estimate.weightGrams.estimate, 85);
      expect(estimate.energyKcal.low, 320);
      expect(estimate.confidence, EstimateConfidence.medium);
    });

    test('returns null when no food was seen', () {
      expect(FoodEstimate.fromJson({'is_food': false}), isNull);
    });

    test('sorts a swapped range', () {
      final json = _croissant()..['energy_kcal'] = _range(450, 380, 320);
      final kcal = FoodEstimate.fromJson(json)!.energyKcal;
      expect([kcal.low, kcal.estimate, kcal.high], [320, 380, 450]);
    });

    test('rejects a missing or negative value', () {
      final missing = _croissant()..remove('fat_g');
      expect(() => FoodEstimate.fromJson(missing), throwsFormatException);
      final negative = _croissant()..['protein_g'] = _range(-1, 7, 9);
      expect(() => FoodEstimate.fromJson(negative), throwsFormatException);
    });

    test('rejects a zero weight', () {
      final json = _croissant()..['weight_g'] = _range(0, 0, 0);
      expect(() => FoodEstimate.fromJson(json), throwsFormatException);
    });
  });

  group('toMealEntity', () {
    test('stores per-100 g values and the portion as one serving', () {
      final meal = FoodEstimate.fromJson(
        _croissant(),
      )!.toMealEntity(code: 'abc', localImagePath: 'meal_images/abc.webp');
      expect(meal.code, 'abc');
      expect(meal.name, 'Schokocroissant');
      expect(meal.mealQuantity, '85');
      expect(meal.mealUnit, 'g');
      expect(meal.servingQuantity, 85);
      // 380 kcal / 85 g * 100 = 447.06
      expect(meal.nutriments.energyKcal100, 447.1);
      expect(meal.nutriments.fat100, 24.7);
      expect(meal.localImagePath, 'meal_images/abc.webp');
    });
  });

  group('FoodEstimateApi', () {
    test('accepts the URL with /rest/v1/ on the end', () {
      expect(
        FoodEstimateApi.normaliseBaseUrl('https://x.supabase.co/rest/v1/'),
        'https://x.supabase.co',
      );
    });

    test('is not configured with the .env placeholders', () {
      final api = FoodEstimateApi(baseUrl: 'ESTIMATE_URL', key: 'ESTIMATE_KEY');
      expect(api.isConfigured, isFalse);
    });

    test('posts to the function with the key and parses the answer', () async {
      late http.Request sent;
      final api = FoodEstimateApi(
        baseUrl: 'https://x.supabase.co',
        key: 'sb_publishable_test',
        client: MockClient((request) async {
          sent = request;
          return http.Response(
            jsonEncode({'estimate': _croissant()}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      final estimate = await api.estimate(
        description: 'Schokocroissant vom Bäcker',
        language: 'de',
      );
      expect(
        sent.url.toString(),
        'https://x.supabase.co/functions/v1/estimate-food',
      );
      expect(sent.headers['apikey'], 'sb_publishable_test');
      expect(
        jsonDecode(sent.body)['description'],
        'Schokocroissant vom Bäcker',
      );
      expect(estimate!.name, 'Schokocroissant');
    });

    test('maps function errors to failures', () {
      expect(
        FoodEstimateApi.failureFor(401, ''),
        FoodEstimateFailure.unauthorized,
      );
      expect(
        FoodEstimateApi.failureFor(500, '{"error":"missing_anthropic_key"}'),
        FoodEstimateFailure.anthropicKey,
      );
      expect(
        FoodEstimateApi.failureFor(502, '{"error":"anthropic_billing"}'),
        FoodEstimateFailure.billing,
      );
      expect(
        FoodEstimateApi.failureFor(502, 'nonsense'),
        FoodEstimateFailure.failed,
      );
    });
  });
}
