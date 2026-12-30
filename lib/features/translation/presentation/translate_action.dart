import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/preferences_controller.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/models/content.dart';
import '../models/translation.dart';
import 'translation_controller.dart';

/// What a message's menu offers next: translate, or switch between the two
/// texts. Null when there is nothing to offer.
({String label, VoidCallback run})? translateAction(
  WidgetRef ref,
  AppLocalizations l,
  UserContent content,
) {
  final target = ref.read(languageProvider);
  final provider = translationControllerProvider(content.ref);
  // Read only when chosen: the menu may outlive this build.
  TranslationController controller() => ref.read(provider.notifier);
  return switch (ref.read(provider)) {
    ShowingTranslation(translation: Translation(alreadyInTarget: false)) => (
      label: l.showOriginal,
      run: () => controller().showOriginal(),
    ),
    ShowingOriginal(ready: _?) => (
      label: l.seeTranslation,
      run: () => controller().showTranslation(),
    ),
    _ when ref.read(translationServiceProvider).canOffer(content, target) => (
      label: l.translateTo(target.nameIn(l)),
      run: () => controller().translate(content),
    ),
    _ => null,
  };
}
