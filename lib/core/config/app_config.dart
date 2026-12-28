/// Compile-time client configuration for the live Supabase backend.
///
/// Pass values with `--dart-define-from-file=.env` (or `--dart-define`).
/// Only the Supabase URL and publishable/anon key belong here; never the
/// service_role/secret key. When either value is empty, the app runs in the
/// offline mock preview mode used by widget tests.
class AppConfig {
  AppConfig._();

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  static bool get useSupabase =>
      supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;

  /// Deep link allow-listed in Supabase Auth → URL Configuration → Redirect URLs.
  static const String oauthRedirectUrl = 'com.rentell.app://login-callback';
}
