import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_failure.dart';
import '../../core/responsive/breakpoints.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/generated/app_localizations.dart';

/// Loading, error with retry, and data, handled the same way everywhere.
class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({
    super.key,
    required this.value,
    required this.onRetry,
    required this.builder,
  });

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) => switch (value) {
    // Deleted while open: the last copy must not stay on screen.
    AsyncValue(error: AppFailure(code: FailureCode.gone) && final error) =>
      ErrorState(error: error, onRetry: onRetry),
    AsyncValue(hasValue: true, :final value) => builder(value as T),
    AsyncValue(:final error?) => ErrorState(error: error, onRetry: onRetry),
    _ => const Center(
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: CircularProgressIndicator(),
      ),
    ),
  };
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.error, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _Centered(
      icon: Icons.cloud_off_outlined,
      text: AppFailure.from(error).message(l),
      action: onRetry == null
          ? null
          : FilledButton.tonal(onPressed: onRetry, child: Text(l.retry)),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => _Centered(icon: icon, text: text);
}

class _Centered extends StatelessWidget {
  const _Centered({required this.icon, required this.text, this.action});
  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.xl,
          AppSpacing.xl,
          // Clear of the floating tab bar.
          AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.md,
          children: [
            Icon(icon, size: 40, color: theme.colorScheme.onSurfaceVariant),
            Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}

/// Keeps reading width comfortable on wide screens.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: Breakpoints.contentMaxWidth),
      child: child,
    ),
  );
}

/// Around a page that scrolls. Leaves room to scroll past the floating tab bar.
EdgeInsets pagePadding(BuildContext context) =>
    const EdgeInsets.all(AppSpacing.md) +
    EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom);

/// Kept left to right, so that the @ stays in front in Arabic too.
String atUsername(String username) => '\u2066@$username\u2069';

/// A student's name or alias. With [onTap] it looks and behaves like a link.
class NameLink extends StatelessWidget {
  const NameLink(
    this.name, {
    super.key,
    this.onTap,
    this.color,
    this.bold = false,
  });

  /// On coloured posts, where thin letters are harder to read.
  final bool bold;
  final String name;

  /// Instead of the usual one.
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.titleSmall?.copyWith(
      fontWeight: bold ? FontWeight.w700 : null,
    );
    if (onTap == null) {
      return Text(
        name,
        style: style?.copyWith(color: this.color),
        overflow: TextOverflow.ellipsis,
      );
    }
    final color = this.color ?? theme.colorScheme.primary;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.xs,
            children: [
              Flexible(
                child: Text(
                  name,
                  style: style?.copyWith(color: color),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(Icons.person_add_alt, size: 16, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

class PersonAvatar extends StatelessWidget {
  const PersonAvatar(this.name, {super.key, this.radius = 20, this.on});
  final String name;
  final double radius;

  /// The coloured post it stands on, if any.
  final PostColors? on;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: radius,
        backgroundColor: on?.foreground ?? scheme.primaryContainer,
        foregroundColor: on?.background ?? scheme.onPrimaryContainer,
        child: Text(
          name.characters.first.toUpperCase(),
          // Beside a name the usual size fits; larger circles need a larger one.
          style: radius > 24 ? TextStyle(fontSize: radius * 0.8) : null,
          textScaler: radius > 24 ? TextScaler.noScaling : null,
        ),
      ),
    );
  }
}

String formatTimestamp(BuildContext context, DateTime time) {
  final locale = Localizations.localeOf(context).toString();
  final now = DateTime.now();
  final today =
      time.year == now.year && time.month == now.month && time.day == now.day;
  final format = today
      ? DateFormat.jm(locale)
      : DateFormat.MMMd(locale).add_jm();
  // Arabic dates default to Arabic-Indic digits but counts do not. Use the same
  // digits everywhere.
  format.useNativeDigits = false;
  return format.format(time);
}

String formatClock(BuildContext context, DateTime time) => (DateFormat.jm(
  Localizations.localeOf(context).toString(),
)..useNativeDigits = false).format(time);

/// The time today, otherwise the day.
String formatRecent(BuildContext context, DateTime time) =>
    DateUtils.isSameDay(time, DateTime.now())
    ? formatClock(context, time)
    : formatDay(context, time);

/// "Today", "Yesterday" or the date.
String formatDay(BuildContext context, DateTime time) {
  final l = AppLocalizations.of(context);
  final now = DateTime.now();
  // Built from the date, because days are not always 24 hours long.
  bool isDay(int ago) {
    final day = DateTime(now.year, now.month, now.day - ago);
    return time.year == day.year &&
        time.month == day.month &&
        time.day == day.day;
  }

  if (isDay(0)) return l.dayToday;
  if (isDay(1)) return l.dayYesterday;
  final locale = Localizations.localeOf(context).toString();
  final format = time.year == now.year
      ? DateFormat.MMMEd(locale)
      : DateFormat.yMMMd(locale);
  return (format..useNativeDigits = false).format(time);
}

String formatNumber(BuildContext context, int value) =>
    NumberFormat.compact(locale: Localizations.localeOf(context).toString())
        .format(value);

/// Runs a user action and shows its failure, if any. Returns whether it worked.
Future<bool> runAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final l = AppLocalizations.of(context);
  try {
    await action();
    return true;
  } catch (error) {
    final failure = AppFailure.from(error);
    debugPrint('$failure');
    // What asked for it may have been closed meanwhile.
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(failure.message(l))));
    }
    return false;
  }
}

/// Something written, in one line, where only its words are shown. Without any
/// it is a sticker, a voice message or a photo.
String contentPreview(
  AppLocalizations l,
  String text, {
  bool hasSticker = false,
  bool hasVoice = false,
}) => text.isEmpty
    ? '[${hasSticker
          ? l.sticker
          : hasVoice
          ? l.voiceMessage
          : l.photo}]'
    : text.replaceAll(RegExp(r'\s+'), ' ');
