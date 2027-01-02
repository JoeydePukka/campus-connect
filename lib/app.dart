import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'backend/backend_providers.dart';
import 'core/config/app_config.dart';
import 'core/localization/app_language.dart';
import 'core/localization/preferences_controller.dart';
import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/admin/presentation/presence.dart';
import 'features/push/presentation/push_controller.dart';
import 'l10n/generated/app_localizations.dart';
import 'shared/live/app_update.dart';
import 'shared/widgets/common.dart';

final _supportedLocales = [for (final l in AppLanguage.values) l.locale];
const _delegates = <LocalizationsDelegate<dynamic>>[
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

class CampusConnectApp extends ConsumerWidget {
  const CampusConnectApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Kept running on every page, so that it notices a session ending.
    ref.listen(pushProvider, (_, _) {});
    ref.listen(presenceProvider, (_, _) {});
    final fixtures = ref.watch(appConfigProvider).mode == BackendMode.fixtures;
    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(darkModeProvider) ? ThemeMode.dark : ThemeMode.light,
      locale: ref.watch(languageProvider).locale,
      supportedLocales: _supportedLocales,
      localizationsDelegates: _delegates,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) {
        final app = _UpdateNotice(child: child!);
        return fixtures ? _DevelopmentBanner(child: app) : app;
      },
    );
  }
}

/// Offers a newer version above the app. The app below keeps its place in the
/// tree, so nothing the reader is typing is lost when this appears.
class _UpdateNotice extends ConsumerWidget {
  const _UpdateNotice({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ready = ref.watch(appUpdateProvider);
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        if (ready)
          Material(
            color: scheme.primaryContainer,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: AppSpacing.md,
                  end: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l.updateReady,
                        style: TextStyle(color: scheme.onPrimaryContainer),
                      ),
                    ),
                    TextButton(
                      onPressed: ref.read(appUpdateSourceProvider).restart,
                      style: TextButton.styleFrom(
                        foregroundColor: scheme.onPrimaryContainer,
                      ),
                      child: Text(l.updateNow),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(
          key: const ValueKey('app'),
          child: MediaQuery.removePadding(
            context: context,
            removeTop: ready,
            child: child,
          ),
        ),
      ],
    );
  }
}

class _DevelopmentBanner extends StatelessWidget {
  const _DevelopmentBanner({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Material(
          color: scheme.tertiary,
          child: SafeArea(
            bottom: false,
            child: SizedBox(
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Text(
                  AppLocalizations.of(context).devBanner,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onTertiary, fontSize: 12),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: child,
          ),
        ),
      ],
    );
  }
}

/// Shown when a build has neither a backend nor fixtures.
class UnconfiguredApp extends StatelessWidget {
  const UnconfiguredApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: AppConfig.appName,
    theme: AppTheme.dark(),
    supportedLocales: _supportedLocales,
    localizationsDelegates: _delegates,
    home: Builder(
      builder: (context) {
        final l = AppLocalizations.of(context);
        return Scaffold(
          appBar: AppBar(title: Text(l.notConfiguredTitle)),
          body: EmptyState(
            icon: Icons.settings_ethernet,
            text: l.notConfiguredBody,
          ),
        );
      },
    ),
  );
}
