import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/photo_dish.dart';
import 'package:opennutritracker/features/add_meal/domain/usecase/resolve_parsed_meals_usecase.dart';
import 'package:opennutritracker/features/add_meal/util/meal_text_parser.dart';
import 'package:opennutritracker/features/add_meal/util/resolver_relevance.dart';

/// One ingredient from the photo and the food it was matched to.
class PhotoDishMatch {
  final PhotoDishIngredient ingredient;

  /// The food whose nutrition the ingredient takes. Null when nothing in
  /// the databases matched with an energy value; the user adds it by hand.
  final MealEntity? meal;

  const PhotoDishMatch({required this.ingredient, required this.meal});
}

/// A photo read as a dish, with every ingredient matched to a food: what the
/// add screen turns into a recipe to review, or a single food to log.
class PhotoDishDraft {
  final String? name;
  final PhotoDishKind kind;
  final List<PhotoDishMatch> matches;

  const PhotoDishDraft({
    required this.name,
    required this.kind,
    required this.matches,
  });

  List<PhotoDishMatch> get matched =>
      matches.where((m) => m.meal != null).toList();

  /// Ingredients nothing matched, by the name the model gave them.
  List<String> get unmatched => [
    for (final m in matches)
      if (m.meal == null) m.ingredient.query,
  ];
}

/// Matches each ingredient of a [PhotoDish] to a food.
///
/// The bundled basic foods come first: the model is asked for generic names
/// ("Ei", "Weizenmehl"), which is exactly what that list holds, and it
/// answers offline. Anything it does not hold goes through the same
/// resolver the typed and counted-photo paths use.
///
/// Only a food with an energy value is taken. Open Food Facts text-search
/// hits carry no nutriments any more, so a well-matching one has its full
/// record fetched (at most [maxFullRecordLookups] per ingredient) instead of
/// being skipped.
///
/// And only a food whose name matches the ingredient well enough
/// ([minMatchScore]): skipping the good hits for lack of nutrition used to
/// leave "Heringe in Tomatensauce" as the answer to "Tomatensauce". An
/// ingredient nothing matches well stays unmatched, and the builder names
/// it so the user adds it.
class ResolvePhotoDishUseCase {
  static const maxFullRecordLookups = 3;

  /// Stricter than the review screen's [kResolutionConfidenceFloor], which
  /// flags a guess the user then sees in a row of its own. Here a match
  /// goes into a recipe among many, so a food that only shares a word
  /// ("Heringe in Tomatensauce" on "Tomatensauce", 0.5) is no match; a
  /// name with one extra word ("Bio Mozzarella", 0.67) still is.
  static const minMatchScore = 0.6;

  final ResolveParsedMealsUseCase _resolver;

  /// The bundled basic foods matching a query, in the user's language.
  final Future<List<MealEntity>> Function(String query, String? languageCode)
  _basicFoods;

  ResolvePhotoDishUseCase(this._resolver, this._basicFoods);

  Future<PhotoDishDraft> resolve(PhotoDish dish, {String? localeCode}) async {
    final matches = await Future.wait(
      dish.ingredients.map((ingredient) => _match(ingredient, localeCode)),
    );
    return PhotoDishDraft(name: dish.name, kind: dish.kind, matches: matches);
  }

  Future<PhotoDishMatch> _match(
    PhotoDishIngredient ingredient,
    String? localeCode,
  ) async {
    final basics = await _basicFoods(ingredient.query, localeCode);
    if (basics.isNotEmpty) {
      return PhotoDishMatch(ingredient: ingredient, meal: basics.first);
    }
    final resolved = await _resolver.resolve([
      ParsedMealItem(
        query: ingredient.query,
        quantity: ingredient.grams,
        unit: ingredient.grams == null ? null : 'g',
      ),
    ]);
    var lookups = 0;
    for (final meal in resolved.single.candidates) {
      if (scoreMealForResolution(meal, ingredient.query) < minMatchScore) {
        continue;
      }
      if (_hasEnergy(meal)) {
        return PhotoDishMatch(ingredient: ingredient, meal: meal);
      }
      if (meal.source == MealSourceEntity.off &&
          !meal.detailed &&
          lookups < maxFullRecordLookups) {
        lookups++;
        final full = await _resolver.fullRecord(meal);
        if (full != null && _hasEnergy(full)) {
          return PhotoDishMatch(ingredient: ingredient, meal: full);
        }
      }
    }
    return PhotoDishMatch(ingredient: ingredient, meal: null);
  }

  static bool _hasEnergy(MealEntity meal) =>
      meal.nutriments.energyKcal100 != null;
}
