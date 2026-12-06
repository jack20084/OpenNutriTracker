import 'package:flutter/foundation.dart';
import 'package:opennutritracker/core/data/data_source/config_data_source.dart';
import 'package:opennutritracker/core/utils/locator.dart';

/// Whether Home shows the animated penguin instead of the calorie ring.
///
/// Off by default. Held in a [ValueNotifier] so the dashboard and Settings
/// stay in sync without threading the flag through the Home and Settings
/// blocs. Persisted per device in [ConfigDataSource].
class HomeMascotSetting {
  HomeMascotSetting._();

  static final ValueNotifier<bool> enabled = ValueNotifier<bool>(false);

  static Future<void>? _loading;

  /// Reads the stored value once. Safe to call from every build.
  static Future<void> ensureLoaded() {
    return _loading ??= _load();
  }

  static Future<void> _load() async {
    if (!locator.isRegistered<ConfigDataSource>()) return;
    try {
      enabled.value = await locator<ConfigDataSource>().getShowHomeMascot();
    } catch (_) {
      // Keep the calorie ring if the config can't be read.
    }
  }

  static Future<void> set(bool value) async {
    _loading ??= Future<void>.value();
    enabled.value = value;
    if (!locator.isRegistered<ConfigDataSource>()) return;
    await locator<ConfigDataSource>().setShowHomeMascot(value);
  }

  @visibleForTesting
  static void reset() {
    _loading = null;
    enabled.value = false;
  }
}
