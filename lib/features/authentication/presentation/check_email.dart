import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';

/// Pops up over the sign-in page. Students missed the single line it replaces.
///
/// With [send], it asks for a new email at once. Signing up sends one by itself,
/// signing in does not.
Future<void> showCheckEmail(
  BuildContext context,
  String email, {
  bool send = false,
}) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    scrollable: true,
    content: CheckEmail(
      email,
      send: send,
      onConfirmed: () => Navigator.pop(context),
    ),
    actionsAlignment: MainAxisAlignment.center,
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(AppLocalizations.of(context).checkEmailDone),
      ),
    ],
  ),
);

/// Where the email went, where to look for it, a place for its code, and a way
/// to get another one. The code matters: Gmail does not let people open links in
/// its spam folder, which is where many of these emails go.
class CheckEmail extends ConsumerStatefulWidget {
  const CheckEmail(
    this.email, {
    this.send = false,
    this.onConfirmed,
    super.key,
  });
  final String email;

  /// Asks for a new email as soon as this opens.
  final bool send;

  /// Called once signed in, if this is still on the screen.
  final VoidCallback? onConfirmed;

  @override
  ConsumerState<CheckEmail> createState() => _CheckEmailState();
}

class _CheckEmailState extends ConsumerState<CheckEmail> {
  final _code = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  AppFailure? _failure;

  @override
  void initState() {
    super.initState();
    if (widget.send) _again();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_busy) return;
    final code = _code.text;
    if (code.length < 6) {
      return setState(() {
        _sent = false;
        _failure = const AppFailure(FailureCode.codeWrong);
      });
    }
    setState(() {
      _busy = true;
      _sent = false;
      _failure = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .confirmEmail(email: widget.email, code: code);
      if (mounted) widget.onConfirmed?.call();
    } catch (error) {
      if (mounted) setState(() => _failure = AppFailure.from(error));
    }
    if (mounted) setState(() => _busy = false);
  }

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
        TextField(
          controller: _code,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [_Digits()],
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          style: theme.textTheme.headlineSmall,
          // The usual field has the colour of the pop-up and would be missed.
          decoration: InputDecoration(
            labelText: l.checkEmailCode,
            fillColor: theme.colorScheme.surface,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: theme.colorScheme.primary,
                width: 2,
              ),
            ),
          ),
          onSubmitted: (_) => _confirm(),
        ),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _busy ? null : _confirm,
            child: Text(l.checkEmailConfirm),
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

/// Keeps digits only, so a code can be pasted with spaces around it. Arabic and
/// Persian keyboards have digits of their own.
class _Digits extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = StringBuffer();
    for (final c in newValue.text.runes) {
      for (final zero in const [0x30, 0x660, 0x6F0]) {
        if (c >= zero && c <= zero + 9) digits.write(c - zero);
      }
    }
    final text = digits.toString();
    if (text == newValue.text) return newValue;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
