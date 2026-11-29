import 'package:opennutritracker/features/add_meal/domain/dish_description_interpreter.dart';
import 'package:opennutritracker/features/add_meal/domain/meal_items_api.dart';

/// Reads a recipe description as ingredients with amounts, through the same
/// dish tool the photo path uses.
///
/// Shares [MealItemsApi] with every other read, so every provider and its
/// privacy handling applies unchanged; only the prompt differs from
/// `ModelMealDishPhotoInterpreter`, and the gram bounds are those of a whole
/// recipe rather than of one plate.
class ModelDishDescriptionInterpreter implements DishDescriptionInterpreter {
  final MealItemsApi _api;
  final BasicFoodNames? _basicFoodNames;

  ModelDishDescriptionInterpreter(this._api, {BasicFoodNames? basicFoodNames})
    : _basicFoodNames = basicFoodNames;

  static const _systemPrompt = '''
The user describes a recipe they cook, in their own words. List its
ingredients so the app can build the recipe. The app looks every ingredient
up in a food database; you never estimate nutrition.

Rules:
- Set "kind" to "dish" and give the recipe a short name in "dishName".
- List every ingredient the description names. When it only names the dish
  ("Pfannkuchen", "Spaghetti Bolognese"), list the ingredients that dish
  typically contains.
- Break anything made in the kitchen into what it is made of: a pizza dough
  becomes flour, yeast and oil; a tomato sauce becomes canned tomatoes,
  onion and oil; a batter becomes flour, milk and eggs. Only a product the
  user says they buy ready-made ("fertiger Pizzateig", "Pesto aus dem
  Glas") stays one ingredient, named as that product.
- Name every ingredient as a generic basic food in the user's language, the
  way a food table names it ("Weizenmehl", "Ei", "Tomate", "Olivenöl",
  "Hackfleisch gemischt"). No brands, no amounts in the name.
- Give each ingredient's weight in grams for the whole recipe, as a whole
  number, weighed raw as it goes into the pot. When the user wrote an amount,
  convert it to grams ("2 Zwiebeln" -> about 160, "1 Dose Tomaten" -> 400,
  "500 g Hack" -> 500). When they did not, estimate it for the number of
  servings they gave, or for four servings if they gave none.
- Leave out water, salt, pepper and spices that weigh almost nothing.
- Never return calories or any other nutrition value.
- If the text describes no food, return an empty list.''';

  @override
  Future<PhotoDish> interpret(
    String description, {
    String? name,
    int? servings,
    String? localeCode,
  }) async {
    final text = description.trim();
    if (text.isEmpty) {
      return const PhotoDish(
        name: null,
        kind: PhotoDishKind.dish,
        ingredients: [],
      );
    }
    final clipped = text.length > dishDescriptionMaxLength
        ? text.substring(0, dishDescriptionMaxLength)
        : text;
    final trimmedName = name?.trim();
    final content = [
      if (trimmedName != null && trimmedName.isNotEmpty)
        'Recipe name: $trimmedName',
      if (servings != null && servings > 0) 'Servings: $servings',
      'Description:',
      clipped,
    ].join('\n');

    final names = await readBasicFoodNames(_basicFoodNames, localeCode);
    final system = [
      _systemPrompt,
      if (localeCode != null) 'The user\'s app language is "$localeCode".',
    ].join('\n');
    final input = await _api.requestToolInput(
      content: MealTextContent(content),
      system: system + basicFoodNamesPrompt(names),
      tool: photoDishTool,
    );
    final dish = photoDishFromJson(
      input,
      maxGramsPerIngredient: dishDescriptionMaxGramsPerIngredient,
      maxGramsTotal: dishDescriptionMaxGramsTotal,
    );
    // A recipe is always a dish, whatever the model called it: the builder
    // has no "single food" path.
    return PhotoDish(
      name: dish.name,
      kind: PhotoDishKind.dish,
      ingredients: dish.ingredients,
    );
  }
}
