import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/on_device/on_device_translation.dart';
import '../../../core/localization/preferences_controller.dart';
import '../../../core/text/text_language.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/models/content.dart';
import '../../../shared/widgets/hold_menu.dart';
import '../../../shared/widgets/post_surface.dart';
import 'translation_controller.dart';

/// User-written text with its translation controls. Use this wherever user
/// content appears.
class TranslatableText extends ConsumerWidget {
  const TranslatableText(
    this.content, {
    super.key,
    this.style,
    this.selectable = true,
    this.offer = true,
    this.format,
    this.ink,
  });

  final UserContent content;
  final TextStyle? style;

  /// Off inside a [HoldMenu] that takes over holding.
  final bool selectable;

  /// Whether Translate itself is shown. Chats keep it in the message's menu.
  final bool offer;

  /// Marks up parts of whichever text is shown, without changing its words.
  final TextSpan Function(String text)? format;

  /// For the words and the controls, on a coloured post.
  final Color? ink;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final target = ref.watch(languageProvider);
    final service = ref.watch(translationServiceProvider);
    final view = ref.watch(translationControllerProvider(content.ref));
    final controller = ref.read(
      translationControllerProvider(content.ref).notifier,
    );

    final translated = switch (view) {
      ShowingTranslation(:final translation)
          when !translation.alreadyInTarget =>
        translation,
      _ => null,
    };

    final List<Widget> controls = switch (view) {
      ShowingOriginal(ready: null) => [
        if (offer && service.canOffer(content, target))
          _Action(
            l.translateTo(target.nameIn(l)),
            icon: Icons.translate,
            onPressed: () => controller.translate(content),
          ),
      ],
      ShowingOriginal() => [
        _Label(l.originalLabel, ink: ink),
        _Action(
          l.seeTranslation,
          ink: ink,
          onPressed: controller.showTranslation,
        ),
      ],
      Translating() => [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: SizedBox.square(
            dimension: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: ink),
          ),
        ),
        _Label(
          OnDeviceTranslationProvider.isSupported
              ? l.translatingOnDevice
              : l.translating,
          ink: ink,
        ),
      ],
      ShowingTranslation(:final translation) when translation.alreadyInTarget =>
        [_Label(l.alreadyInLanguage(target.nameIn(l)), ink: ink)],
      ShowingTranslation(:final translation) => [
        _Label(switch (translation.source) {
          final source? => l.translatedFrom(source.nameIn(l)),
          null => l.translatedLabel,
        }, ink: ink),
        _Action(l.showOriginal, ink: ink, onPressed: controller.showOriginal),
      ],
      TranslationFailed(:final failure) => [
        _Label(failure.message(l), isError: true, ink: ink),
        _Action(
          l.retry,
          ink: ink,
          icon: Icons.refresh,
          onPressed: () => controller.translate(content),
        ),
      ],
    };

    final text = translated?.text ?? content.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // The text follows its own direction, not the interface's.
        Directionality(
          textDirection: contentDirection(text),
          child: switch ((
            format?.call(text),
            (style ?? Theme.of(context).textTheme.bodyLarge)?.copyWith(
              color: ink,
            ),
          )) {
            (final span?, final style) when selectable => SelectableText.rich(
              span,
              style: style,
            ),
            (final span?, final style) => Text.rich(span, style: style),
            (_, final style) when selectable => SelectableText(
              text,
              style: style,
            ),
            (_, final style) => Text(text, style: style),
          },
        ),
        if (controls.isNotEmpty)
          Semantics(
            liveRegion: true,
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              children: controls,
            ),
          ),
      ],
    );
  }
}

/// Translate as a button of its own. Goes with a [TranslatableText] that does
/// not offer it, and disappears once that shows something else.
class TranslateButton extends ConsumerWidget {
  const TranslateButton(this.content, {super.key, required this.on});
  final UserContent content;
  final PostColors on;

  static bool isOffered(WidgetRef ref, UserContent content) =>
      switch (ref.watch(translationControllerProvider(content.ref))) {
        ShowingOriginal(ready: null) =>
          ref
              .watch(translationServiceProvider)
              .canOffer(content, ref.watch(languageProvider)),
        _ => false,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return PostButton(
      colors: on,
      accent: CampusColors.of(context).blue,
      icon: Icons.translate,
      label: l.translate,
      description: l.translateTo(ref.watch(languageProvider).nameIn(l)),
      onPressed: () => ref
          .read(translationControllerProvider(content.ref).notifier)
          .translate(content),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text, {this.isError = false, this.ink});
  final Color? ink;
  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodySmall?.copyWith(
        color:
            ink ??
            (isError
                ? theme.colorScheme.error
                : theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action(this.label, {required this.onPressed, this.icon, this.ink});
  final Color? ink;
  final String label;
  final IconData? icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final style = TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      foregroundColor: ink ?? Theme.of(context).colorScheme.secondary,
    );
    return icon == null
        ? TextButton(style: style, onPressed: onPressed, child: Text(label))
        : TextButton.icon(
            style: style,
            onPressed: onPressed,
            icon: Icon(icon, size: 16),
            label: Text(label),
          );
  }
}
