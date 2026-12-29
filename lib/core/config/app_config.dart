/// Which backend this build talks to.
enum BackendMode { supabase, fixtures, unconfigured }

/// Build-time configuration, supplied with `--dart-define-from-file`.
///
/// Only the Supabase *publishable* key belongs here. Translation provider keys
/// and the service-role key live on the server and must never be added.
class AppConfig {
  const AppConfig({
    this.supabaseUrl = const String.fromEnvironment('SUPABASE_URL'),
    this.supabaseKey = const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
    this.useFixtures = const bool.fromEnvironment('DEV_FIXTURES'),
  });

  final String supabaseUrl;
  final String supabaseKey;
  final bool useFixtures;

  static const appName = 'Campus Connect';
  static const campusCode = 'USX';

  /// Fixtures must be asked for. A build with no configuration shows a setup
  /// screen instead of silently pretending to work.
  BackendMode get mode {
    if (useFixtures) return BackendMode.fixtures;
    if (supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty) {
      return BackendMode.supabase;
    }
    return BackendMode.unconfigured;
  }
}
