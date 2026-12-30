import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../push/presentation/push_controller.dart';
import 'branded_page.dart';
import 'username_field.dart';

/// Once, for accounts from before usernames. The router keeps the person here
/// until the server confirms the claim. Signing out is the only way back.
class ChooseUsernameScreen extends ConsumerStatefulWidget {
  const ChooseUsernameScreen({super.key});

  @override
  ConsumerState<ChooseUsernameScreen> createState() =>
      _ChooseUsernameScreenState();
}

class _ChooseUsernameScreenState extends ConsumerState<ChooseUsernameScreen> {
  final _form = GlobalKey<FormState>();
  final _field = GlobalKey<UsernameFieldState>();
  final _username = TextEditingController();
  bool _busy = false;
  AppFailure? _failure;

  @override
  void dispose() {
    _username.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        final failure = AppFailure.from(error);
        setState(() => _failure = failure);
        if (failure.code == FailureCode.usernameTaken) {
          _field.currentState?.check();
        }
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await _run(
      () => ref.read(authRepositoryProvider).chooseUsername(_username.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return BrandedPage(
      children: [
        Text(l.chooseUsername, style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.sm),
        Text(l.chooseUsernameHelp),
        const SizedBox(height: AppSpacing.md),
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [
              UsernameField(
                key: _field,
                controller: _username,
                onSubmitted: _save,
              ),
              if (_failure case final failure?)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    failure.message(l),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              FilledButton(
                onPressed: _busy ? null : _save,
                child: Text(switch (_failure?.code) {
                  null ||
                  FailureCode.usernameTaken ||
                  FailureCode.usernameNotAllowed => l.continueLabel,
                  _ => l.retry,
                }),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _run(ref.read(pushProvider.notifier).signOut),
                child: Text(l.signOut),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
