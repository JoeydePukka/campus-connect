import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/config/app_config.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/localization/preferences_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../settings/presentation/settings_screen.dart';

/// Name, campus and tagline above a single column of content.
class BrandedPage extends StatelessWidget {
  const BrandedPage({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${AppConfig.appName} · ${AppConfig.campusCode}',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    l.tagline,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  ...children,
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    l.unofficialNotice,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _Mode { signIn, create, forgot }

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  var _mode = _Mode.signIn;
  bool _busy = false;
  bool _linkSent = false;
  AppFailure? _failure;

  @override
  void initState() {
    super.initState();
    if (ref.read(authRepositoryProvider).openedExpiredLink) {
      _failure = const AppFailure(FailureCode.linkExpired);
    }
  }

  void _show(_Mode mode) => setState(() {
    _mode = mode;
    _failure = null;
    _linkSent = false;
  });

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _failure = null;
      _linkSent = false;
    });
    final auth = ref.read(authRepositoryProvider);
    try {
      switch (_mode) {
        case _Mode.create:
          await auth.signUp(
            email: _email.text.trim(),
            password: _password.text,
            displayName: _name.text.trim(),
            language: ref.read(languageProvider),
          );
        case _Mode.signIn:
          await auth.signIn(
            email: _email.text.trim(),
            password: _password.text,
          );
        case _Mode.forgot:
          await auth.requestPasswordReset(_email.text.trim());
          if (mounted) setState(() => _linkSent = true);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _failure = AppFailure.from(error);
        // The account exists now. Leaving "Create account" on screen invited
        // more taps, and their error hid the message about the email.
        if (_failure!.code == FailureCode.confirmEmail) _mode = _Mode.signIn;
      });
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final creating = _mode == _Mode.create;
    final forgot = _mode == _Mode.forgot;
    return BrandedPage(
      children: [
        const LanguagePicker(),
        const SizedBox(height: AppSpacing.lg),
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                if (forgot) Text(l.forgotPasswordHelp),
                if (creating)
                  TextFormField(
                    controller: _name,
                    maxLength: 40,
                    decoration: InputDecoration(labelText: l.displayName),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? l.fieldRequired : null,
                  ),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  // Addresses and passwords read left to right in any language.
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(labelText: l.email),
                  onFieldSubmitted: forgot ? (_) => _submit() : null,
                  validator: (v) =>
                      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                          .hasMatch((v ?? '').trim())
                      ? null
                      : l.invalidEmail,
                ),
                if (!forgot)
                  TextFormField(
                    controller: _password,
                    obscureText: true,
                    autofillHints: [
                      creating
                          ? AutofillHints.newPassword
                          : AutofillHints.password,
                    ],
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(labelText: l.password),
                    validator: (v) =>
                        (v ?? '').length < 8 ? l.passwordTooShort : null,
                    onFieldSubmitted: (_) => _submit(),
                  ),
                if (_linkSent)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      l.resetLinkSent,
                      style: TextStyle(color: scheme.tertiary),
                    ),
                  ),
                if (_failure case final failure?)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      failure.message(l),
                      style: TextStyle(
                        color: failure.code == FailureCode.confirmEmail
                            ? scheme.tertiary
                            : scheme.error,
                      ),
                    ),
                  ),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(switch (_mode) {
                    _Mode.signIn => l.signIn,
                    _Mode.create => l.signUp,
                    _Mode.forgot => l.sendResetLink,
                  }),
                ),
                if (_mode == _Mode.signIn)
                  TextButton(
                    onPressed: () => _show(_Mode.forgot),
                    child: Text(l.forgotPassword),
                  ),
                TextButton(
                  onPressed: () => _show(
                    _mode == _Mode.signIn ? _Mode.create : _Mode.signIn,
                  ),
                  child: Text(switch (_mode) {
                    _Mode.signIn => l.needAccount,
                    _Mode.create => l.haveAccount,
                    _Mode.forgot => l.backToSignIn,
                  }),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
