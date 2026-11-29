import 'package:logging/logging.dart';
import 'package:opennutritracker/core/utils/ai_credential_storage.dart';
import 'package:opennutritracker/features/add_meal/domain/dish_description_interpreter.dart';
import 'package:opennutritracker/features/add_meal/domain/usecase/resolve_photo_dish_usecase.dart';

/// What asking for ingredients from a description produced.
sealed class RecipeSuggestionResult {
  const RecipeSuggestionResult();
}

/// The model answered and every ingredient was looked up. A draft with no
/// matches is an answer too: nothing in the description was food, or
/// nothing it named is in the databases.
final class RecipeSuggestion extends RecipeSuggestionResult {
  final PhotoDishDraft draft;

  const RecipeSuggestion(this.draft);
}

/// No AI provider set up, or the user switched the feature off since the
/// builder opened.
final class RecipeSuggestionUnavailable extends RecipeSuggestionResult {
  const RecipeSuggestionUnavailable();
}

/// Why a suggestion failed, in the flavours the user can act on.
enum RecipeSuggestionFailure {
  auth,
  billing,
  unsupported,
  insecureDestination,
  timeout,

  /// Network, rate limit, provider error, an unreadable reply. Worth
  /// another attempt.
  transient,
}

final class RecipeSuggestionFailed extends RecipeSuggestionResult {
  final RecipeSuggestionFailure failure;

  const RecipeSuggestionFailed(this.failure);
}

/// Turns the recipe description the user typed into ingredients to add to
/// the recipe builder: the model names the ingredients and their amounts,
/// the food databases (bundled basic foods first) supply the nutrition.
///
/// Unlike the meal-text path there is nothing to fall back to: the
/// deterministic parser reads "2 eggs, 1 toast", not a recipe written as
/// prose. So a failure is reported, and the builder stays as it was.
class SuggestRecipeIngredientsUseCase {
  static final _log = Logger('SuggestRecipeIngredientsUseCase');

  final Future<AiSelection?> Function() _readSelection;

  /// Builds an interpreter around the selection. A factory rather than an
  /// instance because the credential is read per call.
  final DishDescriptionInterpreter Function(AiSelection selection)
  _interpreterFactory;

  final ResolvePhotoDishUseCase _resolver;

  SuggestRecipeIngredientsUseCase(
    this._readSelection,
    this._interpreterFactory,
    this._resolver,
  );

  /// Whether a suggestion can be asked for at all, so the builder only
  /// offers the button when it would do something.
  Future<bool> isAvailable() async {
    try {
      return await _readSelection() != null;
    } catch (e, stackTrace) {
      _log.warning('Could not read the AI selection', e, stackTrace);
      return false;
    }
  }

  Future<RecipeSuggestionResult> suggest(
    String description, {
    String? name,
    int? servings,
    String? localeCode,
  }) async {
    final AiSelection? selection;
    try {
      selection = await _readSelection();
    } catch (e, stackTrace) {
      _log.warning('Could not read the AI selection', e, stackTrace);
      return const RecipeSuggestionUnavailable();
    }
    if (selection == null) return const RecipeSuggestionUnavailable();

    final PhotoDish dish;
    try {
      dish = await _interpreterFactory(selection).interpret(
        description,
        name: name,
        servings: servings,
        localeCode: localeCode,
      );
    } on MealInterpreterException catch (e) {
      // Logged without the description: what the user typed stays off the
      // log, as on every other AI path.
      _log.info('Description interpreter failed: ${e.reason}');
      return RecipeSuggestionFailed(switch (e.failure) {
        MealInterpreterFailure.auth => RecipeSuggestionFailure.auth,
        MealInterpreterFailure.billing => RecipeSuggestionFailure.billing,
        MealInterpreterFailure.unsupported =>
          RecipeSuggestionFailure.unsupported,
        MealInterpreterFailure.insecureDestination =>
          RecipeSuggestionFailure.insecureDestination,
        MealInterpreterFailure.timeout => RecipeSuggestionFailure.timeout,
        MealInterpreterFailure.rejected ||
        MealInterpreterFailure.transient => RecipeSuggestionFailure.transient,
      });
    } catch (e, stackTrace) {
      _log.severe('Description interpreter failed unexpectedly', e, stackTrace);
      return const RecipeSuggestionFailed(RecipeSuggestionFailure.transient);
    }

    try {
      return RecipeSuggestion(
        await _resolver.resolve(dish, localeCode: localeCode),
      );
    } catch (e, stackTrace) {
      _log.warning('Could not look the ingredients up', e, stackTrace);
      return const RecipeSuggestionFailed(RecipeSuggestionFailure.transient);
    }
  }
}
