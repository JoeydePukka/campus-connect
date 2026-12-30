import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../push/presentation/push_controller.dart';
import 'branded_page.dart';

/// Where an emailed reset link leads. The router keeps the person here until
/// they save a password or sign out.
class NewPasswordScreen extends ConsumerStatefulWidget {
  const NewPasswordScreen({super.key});

  @override
  ConsumerState<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends ConsumerState<NewPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _busy = false;
  AppFailure? _failure;

  @override
  void dispose() {
    _password.dispose();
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
      if (mounted) setState(() => _failure = AppFailure.from(error));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await _run(
      () => ref.read(authRepositoryProvider).setNewPassword(_password.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return BrandedPage(
      children: [
        Text(l.newPasswordTitle, style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.md),
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                TextFormField(
                  controller: _password,
                  obscureText: true,
                  autofillHints: const [AutofillHints.newPassword],
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(labelText: l.newPassword),
                  validator: (v) =>
                      (v ?? '').length < 8 ? l.passwordTooShort : null,
                ),
                TextFormField(
                  obscureText: true,
                  autofillHints: const [AutofillHints.newPassword],
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(labelText: l.repeatPassword),
                  validator: (v) =>
                      v != _password.text ? l.passwordsDiffer : null,
                  onFieldSubmitted: (_) => _save(),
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
                  child: Text(l.savePassword),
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
        ),
      ],
    );
  }
}
