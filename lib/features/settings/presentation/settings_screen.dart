import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/on_device/on_device_translation.dart';
import '../../../core/localization/app_language.dart';
import '../../../core/localization/preferences_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../admin/presentation/admin_screen.dart';
import '../../push/presentation/push_card.dart';
import '../../push/presentation/push_controller.dart';
import '../../../shared/widgets/app_header.dart';

/// Used in onboarding, on the sign-in screen and in Settings.
class LanguagePicker extends ConsumerWidget {
  const LanguagePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(languageProvider);
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final language in AppLanguage.values)
          ChoiceChip(
            label: Text(language.nativeName),
            selected: language == current,
            onSelected: (_) =>
                ref.read(languageProvider.notifier).select(language),
          ),
      ],
    );
  }
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppHeader(section: AppSection.profile, title: l.settingsTitle),
      body: ContentWidth(
        child: ListView(
          padding: pagePadding(context),
          children: [
            Text(l.language, style: text.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(l.chooseLanguageHint),
            const SizedBox(height: AppSpacing.md),
            const LanguagePicker(),
            const SizedBox(height: AppSpacing.lg),
            Text(l.appearance, style: text.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final (dark, label) in [
                  (true, l.themeDark),
                  (false, l.themeLight),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: ref.watch(darkModeProvider) == dark,
                    onSelected: (_) =>
                        ref.read(darkModeProvider.notifier).set(dark),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            const PushCard(),
            const SizedBox(height: AppSpacing.lg),
            Text(l.translationPrivacyTitle, style: text.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              OnDeviceTranslationProvider.isSupported
                  ? l.translationPrivacyOnDevice
                  : l.translationPrivacyBody,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(l.adminDisclosureTitle, style: text.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(l.adminDisclosure),
            const SizedBox(height: AppSpacing.lg),
            if (ref.watch(amAdminProvider).value ?? false) ...[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.tonalIcon(
                  onPressed: () => context.go('/admin'),
                  icon: const Icon(Icons.shield_outlined, size: 18),
                  label: Text(l.adminTitle),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
            Text(l.unofficialNotice, style: text.bodySmall),
            const SizedBox(height: AppSpacing.md),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                onPressed: () =>
                    runAction(context, ref.read(pushProvider.notifier).signOut),
                icon: const Icon(Icons.logout, size: 18),
                label: Text(l.signOut),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
