import 'package:envied/envied.dart';

part 'env.g.dart';

@Envied(path: '.env')
abstract class Env {
  @EnviedField(varName: 'SENTRY_DNS', obfuscate: true)
  static final String sentryDns = _Env.sentryDns;
  @EnviedField(varName: 'SUPABASE_PROJECT_URL', obfuscate: true)
  static final String supabaseProjectUrl = _Env.supabaseProjectUrl;
  @EnviedField(varName: 'SUPABASE_PROJECT_ANON_KEY', obfuscate: true)
  static final String supabaseProjectAnonKey = _Env.supabaseProjectAnonKey;

  /// Your own Supabase project for the photo estimate (separate from the
  /// food backend above). Empty or a placeholder hides the feature.
  @EnviedField(
    varName: 'ESTIMATE_SUPABASE_URL',
    obfuscate: true,
    defaultValue: '',
  )
  static final String estimateSupabaseUrl = _Env.estimateSupabaseUrl;
  @EnviedField(
    varName: 'ESTIMATE_SUPABASE_KEY',
    obfuscate: true,
    defaultValue: '',
  )
  static final String estimateSupabaseKey = _Env.estimateSupabaseKey;
}
