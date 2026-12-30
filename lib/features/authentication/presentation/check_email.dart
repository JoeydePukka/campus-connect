import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';

/// Pops up over the sign-in page. Students missed the single line it replaces.
Future<void> showCheckEmail(BuildContext context, String email) =>
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        content: CheckEmail(email),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.of(context).checkEmailDone),
          ),
        ],
      ),
    );

/// Where the link went, where to look for it, and a way to get another one.
class CheckEmail extends ConsumerStatefulWidget {
  const CheckEmail(this.email, {super.key});
  final String email;

  @override
  ConsumerState<CheckEmail> createState() => _CheckEmailState();
}

class _CheckEmailState extends ConsumerState<CheckEmail> {
  bool _busy = false;
  bool _sent = false;
  AppFailure? _failure;

  Future<void> _again() async {
    setState(() {
      _busy = true;
      _sent = false;
      _failure = null;
    });
    AppFailure? failure;
    try {
      await ref.read(authRepositoryProvider).resendConfirmation(widget.email);
    } catch (error) {
      failure = AppFailure.from(error);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failure = failure;
      _sent = failure == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final campus = CampusColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        CircleAvatar(
          radius: 40,
          backgroundColor: campus.violet.tint,
          child: Icon(
            Icons.mark_email_unread_outlined,
            size: 42,
            color: campus.violet.color,
          ),
        ),
        Semantics(
          header: true,
          child: Text(
            l.checkEmailTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium,
          ),
        ),
        Text(
          l.checkEmailBody,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge,
        ),
        Text(
          widget.email,
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: campus.lamplight.tint,
            borderRadius: AppShapes.speech(18),
          ),
          child: Text(
            l.checkEmailSpam,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (_sent || _failure != null)
          Semantics(
            liveRegion: true,
            child: Text(
              _failure?.message(l) ?? l.checkEmailSent,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _sent
                    ? theme.colorScheme.tertiary
                    : theme.colorScheme.error,
              ),
            ),
          ),
        TextButton(
          onPressed: _busy ? null : _again,
          child: Text(l.checkEmailAgain),
        ),
      ],
    );
  }
}
