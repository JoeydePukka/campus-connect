// The design with sample data only, for reviewing colours. Not part of the app.
//
//   flutter run -d chrome -t tool/design_preview.dart
//
// Add ?board to the address for the colour board. Appearance and language are
// changed in Settings, as in the app.
import 'package:campus_connect/app.dart';
import 'package:campus_connect/backend/backend_providers.dart';
import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/config/app_config.dart';
import 'package:campus_connect/core/localization/preferences_controller.dart';
import 'package:campus_connect/core/theme/app_theme.dart';
import 'package:campus_connect/shared/models/person.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Uri.base.queryParameters.containsKey('board')) {
    return runApp(const _Board());
  }
  // Discussions by someone else, so that they show the flag.
  final store = FixtureBackend(
    signedInAs: const SessionUser(id: 'dev-lin', name: 'Lin'),
  );
  final backend = store.asBackend();
  for (final text in [
    'Has anyone read "Little Beginnings"? I just finished it.',
    'Night noodles or barbecue after exams?',
    'Where do you go when the library is full?',
  ]) {
    await backend.anonymous.createThread(text);
  }
  await backend.auth.signIn(email: '', password: '');
  runApp(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(useFixtures: true)),
        backendProvider.overrideWithValue(backend),
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
      ],
      child: const CampusConnectApp(),
    ),
  );
}

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

/// Drawn from the theme itself, so it cannot show other colours than the app.
class _Board extends StatelessWidget {
  const _Board();

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: SingleChildScrollView(
      child: Column(
        children: [
          for (final theme in [AppTheme.light(), AppTheme.dark()])
            Theme(
              data: theme,
              child: Material(
                color: theme.colorScheme.surface,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Builder(builder: _side),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _side(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    final campus = CampusColors.of(context);
    final dark = theme.brightness == Brightness.dark;

    Widget swatch(String name, Color background, Color ink) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: background,
          borderRadius: AppShapes.speech(18),
          border: Border.all(color: s.outlineVariant),
        ),
        child: Text(
          '$name\n#${background.toARGB32().toRadixString(16).substring(2).toUpperCase()}'
          '\n${_contrast(ink, background).toStringAsFixed(1)}:1',
          style: theme.textTheme.bodySmall?.copyWith(
            color: ink,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
    Widget section(String title, List<Widget> swatches) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        Text(title, style: theme.textTheme.titleLarge),
        Row(spacing: AppSpacing.sm, children: swatches),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        Text(
          dark ? 'Dark theme' : 'Light theme',
          style: theme.textTheme.headlineMedium,
        ),
        for (final (name, set) in [
          if (dark)
            ('Posts, Home and Anonymous', campus.home)
          else ...[
            ('Posts on Home', campus.home),
            ('Posts in Anonymous', campus.anonymous),
          ],
        ])
          section(name, [
            for (final hue in PostHue.values)
              swatch(
                hue.name,
                set[hue.index].background,
                set[hue.index].foreground,
              ),
          ]),
        section('Accents on their tints', [
          for (final (name, a) in [
            ('persimmon', campus.persimmon),
            ('violet', campus.violet),
            ('blue', campus.blue),
            ('jade', campus.jade),
            ('lamplight', campus.lamplight),
            ('plum', campus.plum),
          ])
            swatch(name, a.tint, a.color),
        ]),
        section('Neutrals', [
          swatch('page', s.surface, s.onSurface),
          swatch('card', s.surfaceContainerLow, s.onSurface),
          swatch('raised', s.surfaceContainerHigh, s.onSurface),
          swatch('quiet words', s.surface, s.onSurfaceVariant),
          swatch('main button', s.primary, s.onPrimary),
        ]),
      ],
    );
  }
}
