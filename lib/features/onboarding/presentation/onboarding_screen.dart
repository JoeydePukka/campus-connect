import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/preferences_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../authentication/presentation/branded_page.dart';
import '../../settings/presentation/settings_screen.dart';

/// First launch: pick a language before anything else.
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return BrandedPage(
      children: [
        Text(l.chooseLanguage, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: AppSpacing.xs),
        Text(l.chooseLanguageHint),
        const SizedBox(height: AppSpacing.md),
        const LanguagePicker(),
        const SizedBox(height: AppSpacing.lg),
        FilledButton(
          onPressed: () async {
            // Continuing accepts the suggested language.
            await ref
                .read(languageProvider.notifier)
                .select(ref.read(languageProvider));
            if (!context.mounted) return;
            // The page that was asked for, such as a group from a QR code.
            final from = GoRouterState.of(context).uri.queryParameters['from'];
            context.go(
              Uri(
                path: '/sign-in',
                queryParameters: from == null ? null : {'from': from},
              ).toString(),
            );
          },
          child: Text(l.continueLabel),
        ),
      ],
    );
  }
}
