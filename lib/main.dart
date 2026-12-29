import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'backend/backend_providers.dart';
import 'backend/fixtures/fixture_backend.dart';
import 'backend/supabase/supabase_backend.dart';
import 'core/config/app_config.dart';
import 'core/localization/preferences_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const config = AppConfig();
  if (config.mode == BackendMode.unconfigured) {
    runApp(const UnconfiguredApp());
    return;
  }
  final backend = switch (config.mode) {
    BackendMode.fixtures => FixtureBackend.create(),
    _ => await connectSupabase(
      url: config.supabaseUrl,
      publishableKey: config.supabaseKey,
    ),
  };
  final preferences = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      // Failures are shown with a Retry button instead of retried silently.
      retry: (_, _) => null,
      overrides: [
        appConfigProvider.overrideWithValue(config),
        backendProvider.overrideWithValue(backend),
        sharedPreferencesProvider.overrideWithValue(preferences),
      ],
      child: const CampusConnectApp(),
    ),
  );
}
