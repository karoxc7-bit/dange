import 'supabase_secrets.dart' as secrets;

/// Supabase client config.
///
/// Priority:
/// 1. `--dart-define=SUPABASE_URL` / `SUPABASE_ANON_KEY`
/// 2. Local `supabase_secrets.dart` (gitignored)
///
/// Never put the **service_role** key in the app.
class SupabaseConfig {
  const SupabaseConfig._();

  static String get url {
    const fromEnv = String.fromEnvironment('SUPABASE_URL');
    if (fromEnv.isNotEmpty) return fromEnv.replaceAll(RegExp(r'/+$'), '');
    return secrets.kSupabaseUrl
        .replaceAll(RegExp(r'/rest/v1/?$'), '')
        .replaceAll(RegExp(r'/+$'), '');
  }

  /// Publishable / anon key only.
  static String get anonKey {
    const fromEnv = String.fromEnvironment('SUPABASE_ANON_KEY');
    if (fromEnv.isNotEmpty) return fromEnv;
    return secrets.kSupabasePublishableKey;
  }

  static bool get isConfigured =>
      url.isNotEmpty &&
      anonKey.isNotEmpty &&
      url.startsWith('https://') &&
      !url.contains('YOUR_PROJECT') &&
      anonKey.length > 20 &&
      !anonKey.contains('...');
}
