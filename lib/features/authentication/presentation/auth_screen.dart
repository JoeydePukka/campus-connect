import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/config/app_config.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/localization/preferences_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../settings/presentation/settings_screen.dart';
import 'check_email.dart';
import 'username_field.dart';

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
  final _username = TextEditingController();
  final _usernameField = GlobalKey<UsernameFieldState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  var _mode = _Mode.signIn;
  bool _busy = false;
  bool _linkSent = false;
  AppFailure? _failure;

  /// The address of an account that still has to be confirmed.
  String? _toConfirm;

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
    _toConfirm = null;
  });

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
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
      _toConfirm = null;
    });
    final auth = ref.read(authRepositoryProvider);
    try {
      switch (_mode) {
        case _Mode.create:
          await auth.signUp(
            email: _email.text.trim(),
            password: _password.text,
            displayName: _name.text.trim(),
            username: _username.text,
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
      final failure = AppFailure.from(error);
      if (failure.code == FailureCode.confirmEmail) {
        // The account exists now, so go on to the sign-in page. The same
        // happens when someone signs in before opening the link.
        final email = _email.text.trim();
        setState(() {
          _busy = false;
          _mode = _Mode.signIn;
          _toConfirm = email;
        });
        await showCheckEmail(context, email);
        return;
      }
      setState(() => _failure = failure);
      if (failure.code == FailureCode.usernameTaken) {
        _usernameField.currentState?.check();
      }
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
        if (_toConfirm case final email?) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: CheckEmail(email),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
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
                if (creating)
                  UsernameField(key: _usernameField, controller: _username),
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
                      style: TextStyle(color: scheme.error),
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
