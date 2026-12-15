/// Build-time config from `--dart-define-from-file=env.json`.
/// Only the Supabase publishable (or legacy anon) key belongs here — never a secret key.
class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  static const googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty && googleWebClientId.isNotEmpty;
}
