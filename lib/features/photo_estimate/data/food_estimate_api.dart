import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:opennutritracker/core/utils/env.dart';
import 'package:opennutritracker/features/add_meal/domain/meal_photo_interpreter.dart';
import 'package:opennutritracker/features/photo_estimate/domain/food_estimate.dart';

/// Why an estimate failed, as far as the user can do something about it.
enum FoodEstimateFailure {
  /// The app was built without the estimate project's URL or key.
  notConfigured,

  /// No connection, or the function took too long.
  network,

  /// The function rejected the app's key, or JWT verification is still on.
  unauthorized,

  /// The function has no Anthropic key, or Anthropic rejected it.
  anthropicKey,

  /// The Anthropic account has no credit left.
  billing,

  /// Anything else: the function or the model answered something unusable.
  failed,
}

class FoodEstimateException implements Exception {
  final FoodEstimateFailure failure;

  const FoodEstimateException(this.failure);

  @override
  String toString() => 'FoodEstimateException($failure)';
}

/// Calls the `estimate-food` Edge Function in the user's own Supabase
/// project. The Anthropic key lives only there; the app holds the project's
/// publishable key, which is meant to be shipped in apps.
class FoodEstimateApi {
  static const functionName = 'estimate-food';
  static const _timeout = Duration(seconds: 120);

  final _log = Logger('FoodEstimateApi');
  final http.Client _client;
  final String _baseUrl;
  final String _key;

  FoodEstimateApi({http.Client? client, String? baseUrl, String? key})
    : _client = client ?? http.Client(),
      _baseUrl = normaliseBaseUrl(baseUrl ?? Env.estimateSupabaseUrl),
      _key = (key ?? Env.estimateSupabaseKey).trim();

  /// Whether the build carries a usable URL and key. The `.env` template's
  /// placeholders count as missing.
  bool get isConfigured =>
      _baseUrl.startsWith('https://') &&
      _key.isNotEmpty &&
      _key != 'ESTIMATE_KEY';

  /// Accepts the project URL in the forms the dashboard shows it, including
  /// one copied with `/rest/v1/` on the end.
  static String normaliseBaseUrl(String url) {
    var result = url.trim();
    while (result.endsWith('/')) {
      result = result.substring(0, result.length - 1);
    }
    for (final suffix in ['/rest/v1', '/functions/v1']) {
      if (result.endsWith(suffix)) {
        result = result.substring(0, result.length - suffix.length);
      }
    }
    return result;
  }

  /// Returns null when the function says the input shows no food.
  Future<FoodEstimate?> estimate({
    MealPhoto? photo,
    required String description,
    required String language,
  }) async {
    if (!isConfigured) {
      throw const FoodEstimateException(FoodEstimateFailure.notConfigured);
    }
    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('$_baseUrl/functions/v1/$functionName'),
            headers: {
              'Content-Type': 'application/json',
              'apikey': _key,
              'Authorization': 'Bearer $_key',
            },
            body: jsonEncode({
              if (photo != null) 'image_base64': base64Encode(photo.bytes),
              if (photo != null) 'media_type': photo.mediaType,
              'description': description,
              'language': language,
            }),
          )
          .timeout(_timeout);
    } on TimeoutException {
      throw const FoodEstimateException(FoodEstimateFailure.network);
    } on SocketException {
      throw const FoodEstimateException(FoodEstimateFailure.network);
    } on http.ClientException {
      throw const FoodEstimateException(FoodEstimateFailure.network);
    }

    if (response.statusCode != 200) {
      _log.warning('estimate-food answered ${response.statusCode}');
      throw FoodEstimateException(
        failureFor(response.statusCode, response.body),
      );
    }
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) throw const FormatException('not an object');
      return FoodEstimate.fromJson(decoded['estimate']);
    } on FormatException catch (e) {
      _log.warning('Unusable estimate: ${e.message}');
      throw const FoodEstimateException(FoodEstimateFailure.failed);
    }
  }

  static FoodEstimateFailure failureFor(int status, String body) {
    String? code;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] is String) {
        code = decoded['error'] as String;
      }
    } catch (_) {}
    if (status == 401 || status == 403) return FoodEstimateFailure.unauthorized;
    if (status == 404) return FoodEstimateFailure.notConfigured;
    return switch (code) {
      'missing_anthropic_key' ||
      'anthropic_auth' => FoodEstimateFailure.anthropicKey,
      'anthropic_billing' => FoodEstimateFailure.billing,
      _ => FoodEstimateFailure.failed,
    };
  }
}
