import 'package:opennutritracker/features/add_meal/domain/photo_dish.dart';

export 'package:opennutritracker/features/add_meal/domain/meal_interpreter_exception.dart';
export 'package:opennutritracker/features/add_meal/domain/photo_dish.dart';

/// Reads a recipe the user described in their own words ("Bolognese mit
/// 500 g Hack, zwei Zwiebeln, Tomaten aus der Dose, für 4 Personen") as a
/// list of ingredients with an amount each, to fill the recipe builder.
///
/// The text sibling of [MealDishPhotoInterpreter], with the same tool and
/// the same promise: **an implementation may not produce nutrition values.**
/// Amounts the user wrote are taken as written; amounts the model had to
/// guess are estimates, and the builder marks every one of them as such
/// until the user confirms or changes it.
abstract interface class DishDescriptionInterpreter {
  /// Interprets [description]. [name] and [servings] are what the user
  /// already typed into the builder, and help the model size the recipe.
  ///
  /// Raises [MealInterpreterException] for every ordinary failure.
  Future<PhotoDish> interpret(
    String description, {
    String? name,
    int? servings,
    String? localeCode,
  });
}

/// A description longer than this is cut before it is sent. A recipe with
/// its method written out fits comfortably; a pasted web page does not need
/// to.
const dishDescriptionMaxLength = 3000;

/// Bounds for a whole recipe rather than one plate: a pot of soup for eight
/// weighs several kilos, a single ingredient of it rarely more than five.
const dishDescriptionMaxGramsPerIngredient = 5000.0;
const dishDescriptionMaxGramsTotal = 15000.0;
