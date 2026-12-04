import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';
import 'package:opennutritracker/features/add_meal/presentation/add_meal_type.dart';

/// The links behind the iOS meals widget's "+" buttons.
///
/// Each one is `opennutritracker://add-meal?meal=<name>&homeWidget`. The
/// `homeWidget` query item is what the home_widget plugin looks for before
/// it hands a URL to Dart; the meal names are the keys of
/// `CalorieWidgetMeals.toJson`. `MealsWidget.swift` builds the same URLs.
class MealWidgetLink {
  static const scheme = 'opennutritracker';
  static const addMealHost = 'add-meal';
  static const mealParameter = 'meal';

  static const _mealsByName = {
    'breakfast': AddMealType.breakfastType,
    'lunch': AddMealType.lunchType,
    'dinner': AddMealType.dinnerType,
    'snack': AddMealType.snackType,
  };

  /// The meal a widget link asks to add to, or null for any other URL
  /// (the widget body itself opens the app with no link of its own).
  static AddMealType? addMealTypeOf(Uri? uri) {
    if (uri == null) return null;
    if (uri.scheme != scheme || uri.host != addMealHost) return null;
    return _mealsByName[uri.queryParameters[mealParameter]];
  }

  /// The link for [type], as the widget writes it.
  static Uri forMeal(AddMealType type) {
    final name = _mealsByName.entries.firstWhere((e) => e.value == type).key;
    return Uri.parse('$scheme://$addMealHost?$mealParameter=$name&homeWidget');
  }

  /// The launch link is answered once per process: Main is rebuilt after a
  /// profile switch or leaving demo mode, and must not open Add Meal again.
  static bool _initialHandled = false;

  @visibleForTesting
  static void resetInitialHandled() => _initialHandled = false;

  /// Calls [onAddMeal] for the link that launched the app, and then for
  /// every link tapped while it runs. Cancel the returned subscription when
  /// the listener goes away.
  static Future<StreamSubscription<Uri?>?> listen(
    void Function(AddMealType type) onAddMeal,
  ) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return null;
    try {
      if (!_initialHandled) {
        _initialHandled = true;
        final initial = await HomeWidget.initiallyLaunchedFromHomeWidget();
        final initialType = addMealTypeOf(initial);
        if (initialType != null) onAddMeal(initialType);
      }
      return HomeWidget.widgetClicked.listen((uri) {
        final type = addMealTypeOf(uri);
        if (type != null) onAddMeal(type);
      });
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
