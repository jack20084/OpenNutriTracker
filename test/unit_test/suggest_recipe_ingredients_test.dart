import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/features/add_meal/data/basic_foods/basic_food_catalogue.dart';
import 'package:opennutritracker/core/utils/ai_credential_storage.dart';
import 'package:opennutritracker/features/add_meal/data/model_dish_description_interpreter.dart';
import 'package:opennutritracker/features/add_meal/domain/dish_description_interpreter.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_nutriments_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/meal_items_api.dart';
import 'package:opennutritracker/features/add_meal/domain/usecase/resolve_parsed_meals_usecase.dart';
import 'package:opennutritracker/features/add_meal/domain/usecase/resolve_photo_dish_usecase.dart';
import 'package:opennutritracker/features/add_meal/util/meal_text_parser.dart';
import 'package:opennutritracker/features/recipes/domain/usecase/suggest_recipe_ingredients_usecase.dart';

/// Records the one call the description interpreter makes and answers it.
class _FakeApi implements MealItemsApi {
  final Map<dynamic, dynamic> reply;
  MealContent? content;
  String? system;
  MealTool? tool;

  _FakeApi(this.reply);

  @override
  Future<Map<dynamic, dynamic>> requestToolInput({
    required MealContent content,
    required String system,
    required MealTool tool,
  }) async {
    this.content = content;
    this.system = system;
    this.tool = tool;
    return reply;
  }

  @override
  Future<MealTextParseResult> requestItems({
    required MealContent content,
    required String system,
  }) => throw UnimplementedError('the description path never lists foods');
}

class _FakeInterpreter implements DishDescriptionInterpreter {
  final PhotoDish? dish;
  final Object? throws;
  String? sawDescription;
  String? sawName;
  int? sawServings;

  _FakeInterpreter({this.dish, this.throws});

  @override
  Future<PhotoDish> interpret(
    String description, {
    String? name,
    int? servings,
    String? localeCode,
  }) async {
    sawDescription = description;
    sawName = name;
    sawServings = servings;
    if (throws != null) throw throws!;
    return dish!;
  }
}

class _NoResolver extends Fake implements ResolveParsedMealsUseCase {
  @override
  Future<List<ResolvedMealItem>> resolve(List<ParsedMealItem> items) async => [
    for (final item in items)
      ResolvedMealItem(
        parsed: item,
        candidates: const [],
        selectedIndex: 0,
        confidence: 0,
      ),
  ];
}

MealEntity _meal(String name) => MealEntity(
  code: name,
  name: name,
  url: null,
  mealQuantity: null,
  mealUnit: 'g',
  servingQuantity: null,
  servingUnit: 'g',
  servingSize: null,
  nutriments: MealNutrimentsEntity(
    energyKcal100: 100,
    carbohydrates100: 10,
    fat100: 5,
    proteins100: 3,
    sugars100: null,
    saturatedFat100: null,
    fiber100: null,
  ),
  source: MealSourceEntity.fdc,
);

const _selection = AiSelection(provider: AiProvider.anthropic, apiKey: 'k');

void main() {
  group('ModelDishDescriptionInterpreter', () {
    test('sends the description as text with the dish tool', () async {
      final api = _FakeApi({
        'kind': 'single',
        'dishName': 'Bolognese',
        'items': [
          {'query': 'Hackfleisch gemischt', 'grams': 500},
          {'query': 'Zwiebel', 'grams': 160},
        ],
      });

      final dish = await ModelDishDescriptionInterpreter(api).interpret(
        'Bolognese mit 500 g Hack und zwei Zwiebeln',
        name: 'Omas Bolognese',
        servings: 4,
        localeCode: 'de',
      );

      expect(api.tool, same(photoDishTool));
      final text = (api.content! as MealTextContent).text;
      expect(text, contains('Recipe name: Omas Bolognese'));
      expect(text, contains('Servings: 4'));
      expect(text, contains('500 g Hack'));
      expect(api.system, contains('"de"'));
      expect(api.system, contains('Never return calories'));
      expect(dish.kind, PhotoDishKind.dish, reason: 'a recipe is a dish');
      expect(dish.ingredients.map((i) => i.grams), [500, 160]);
    });

    test('a whole recipe may weigh more than one plate', () async {
      final api = _FakeApi({
        'items': [
          {'query': 'Kartoffel', 'grams': 2500},
          {'query': 'Möhre', 'grams': 1000},
        ],
      });

      final dish = await ModelDishDescriptionInterpreter(
        api,
      ).interpret('Eintopf für 10');

      expect(dish.ingredients.map((i) => i.grams), [2500, 1000]);
    });

    test('hands the model the basic foods and asks it to break a dough or '
        'sauce down', () async {
      final api = _FakeApi({'items': []});

      await ModelDishDescriptionInterpreter(
        api,
        basicFoodNames: (languageCode) async =>
            languageCode == 'de' ? ['Weizen Mehl, Type 405', 'Olivenöl'] : [],
      ).interpret('Pizza mit Zucchini', localeCode: 'de');

      expect(api.system, contains('Weizen Mehl, Type 405; Olivenöl'));
      expect(api.system, contains('pizza dough'));
    });

    test('a list that cannot be read is no reason to fail', () async {
      final api = _FakeApi({'items': []});

      await ModelDishDescriptionInterpreter(
        api,
        basicFoodNames: (_) async => throw StateError('no asset'),
      ).interpret('Pizza');

      expect(api.system, isNot(contains('Basic foods the app knows')));
    });

    test('an empty description makes no call', () async {
      final api = _FakeApi({'items': []});

      final dish = await ModelDishDescriptionInterpreter(api).interpret('   ');

      expect(dish.isEmpty, isTrue);
      expect(api.content, isNull);
    });

    test('a very long description is cut before it is sent', () async {
      final api = _FakeApi({'items': []});

      await ModelDishDescriptionInterpreter(
        api,
      ).interpret('a' * (dishDescriptionMaxLength + 500));

      final text = (api.content! as MealTextContent).text;
      expect(text.length, lessThan(dishDescriptionMaxLength + 50));
    });
  });

  group('SuggestRecipeIngredientsUseCase', () {
    SuggestRecipeIngredientsUseCase useCase(
      DishDescriptionInterpreter interpreter, {
      AiSelection? selection = _selection,
      List<MealEntity> basics = const [],
    }) => SuggestRecipeIngredientsUseCase(
      () async => selection,
      (_) => interpreter,
      ResolvePhotoDishUseCase(
        _NoResolver(),
        (query, _) async => basics.where((m) => m.name == query).toList(),
      ),
    );

    test('without a provider it is unavailable and asks nothing', () async {
      final interpreter = _FakeInterpreter();
      final subject = useCase(interpreter, selection: null);

      expect(await subject.isAvailable(), isFalse);
      expect(
        await subject.suggest('Pfannkuchen'),
        isA<RecipeSuggestionUnavailable>(),
      );
      expect(interpreter.sawDescription, isNull);
    });

    test('matches each ingredient to a food, unmatched by name', () async {
      final flour = _meal('Weizenmehl');
      final interpreter = _FakeInterpreter(
        dish: const PhotoDish(
          name: 'Pfannkuchen',
          kind: PhotoDishKind.dish,
          ingredients: [
            PhotoDishIngredient(query: 'Weizenmehl', grams: 250),
            PhotoDishIngredient(query: 'Zauberpulver', grams: 5),
          ],
        ),
      );

      final result = await useCase(
        interpreter,
        basics: [flour],
      ).suggest('Pfannkuchen mit 250 g Mehl', name: 'Pfannkuchen', servings: 2);

      expect(interpreter.sawName, 'Pfannkuchen');
      expect(interpreter.sawServings, 2);
      final draft = (result as RecipeSuggestion).draft;
      expect(draft.matched.single.meal, same(flour));
      expect(draft.matched.single.ingredient.grams, 250);
      expect(draft.unmatched, ['Zauberpulver']);
    });

    test('a failure the user can act on is reported as such', () async {
      final result = await useCase(
        _FakeInterpreter(
          throws: const MealInterpreterException(
            'rejected key',
            failure: MealInterpreterFailure.auth,
          ),
        ),
      ).suggest('Pfannkuchen');

      expect(
        (result as RecipeSuggestionFailed).failure,
        RecipeSuggestionFailure.auth,
      );
    });

    test('an unexpected error is a transient failure, not a crash', () async {
      final result = await useCase(
        _FakeInterpreter(throws: StateError('bug')),
      ).suggest('Pfannkuchen');

      expect(
        (result as RecipeSuggestionFailed).failure,
        RecipeSuggestionFailure.transient,
      );
    });
  });

  // The names the model is given have to come back to the entry they name,
  // or giving them is worse than not: the model would copy a name exactly
  // and land on its neighbour.
  test('every bundled name finds its own entry first', () {
    final foods = parseBasicFoods(
      File(BasicFoodCatalogue.assetPath).readAsStringSync(),
    );
    for (final languageCode in ['de', 'en']) {
      for (final food in foods) {
        final name = food.names[languageCode];
        if (name == null) continue;
        final found = searchBasicFoods(foods, name, languageCode: languageCode);
        expect(
          found.first.blsCode,
          food.blsCode,
          reason: '"$name" ($languageCode) found ${found.first.names}',
        );
      }
    }
  });
}
