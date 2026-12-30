import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/auth_repository.dart';

/// Says while typing whether the username is free. The server still decides.
class UsernameField extends ConsumerStatefulWidget {
  const UsernameField({super.key, required this.controller, this.onSubmitted});
  final TextEditingController controller;
  final VoidCallback? onSubmitted;

  @override
  ConsumerState<UsernameField> createState() => UsernameFieldState();
}

class UsernameFieldState extends ConsumerState<UsernameField> {
  Timer? _pause;

  /// The answer for [_asked]. Null while waiting for it.
  UsernameStatus? _status;
  String _asked = '';

  String get _name => widget.controller.text;

  @override
  void dispose() {
    _pause?.cancel();
    super.dispose();
  }

  void _changed(String name) {
    _pause?.cancel();
    setState(() {
      _asked = name;
      _status = null;
    });
    if (usernamePattern.hasMatch(name)) {
      _pause = Timer(const Duration(milliseconds: 500), check);
    }
  }

  /// Asks the server now. Also after it refused the username.
  Future<void> check() async {
    _pause?.cancel();
    final name = _name;
    setState(() {
      _asked = name;
      _status = null;
    });
    UsernameStatus status;
    try {
      status = await ref.read(authRepositoryProvider).checkUsername(name);
    } catch (_) {
      status = UsernameStatus.busy;
    }
    // Something else may have been typed meanwhile.
    if (mounted && name == _name) setState(() => _status = status);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final complete = usernamePattern.hasMatch(_asked);
    final status = complete ? _status : null;
    final refused = switch (status) {
      UsernameStatus.taken => l.usernameTaken,
      UsernameStatus.invalid => l.usernameNotAllowed,
      _ => null,
    };
    final (hint, icon) = switch (status) {
      _ when !complete => (l.usernameHelp, null),
      null => (
        l.usernameChecking,
        const Padding(
          padding: EdgeInsets.all(14),
          child: SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
      UsernameStatus.available => (
        l.usernameAvailable,
        Icon(Icons.check_circle_outline, color: scheme.tertiary),
      ),
      UsernameStatus.busy => (l.usernameUnchecked, null),
      _ => (null, Icon(Icons.error_outline, color: scheme.error)),
    };
    return TextFormField(
      controller: widget.controller,
      maxLength: 20,
      autocorrect: false,
      enableSuggestions: false,
      autofillHints: const [AutofillHints.newUsername],
      keyboardType: TextInputType.visiblePassword,
      // Usernames read left to right in any language.
      textDirection: TextDirection.ltr,
      inputFormatters: [
        FilteringTextInputFormatter.deny(RegExp(r'[\s@]')),
        const _Lowercase(),
      ],
      decoration: InputDecoration(
        labelText: l.username,
        prefixText: '@',
        helper: hint == null
            ? null
            : Semantics(liveRegion: complete, child: Text(hint)),
        errorText: refused,
        errorMaxLines: 4,
        suffixIcon: icon,
      ),
      onChanged: _changed,
      onFieldSubmitted: (_) => widget.onSubmitted?.call(),
      validator: (v) => (v ?? '').isEmpty
          ? l.fieldRequired
          : usernamePattern.hasMatch(v!)
          ? refused
          : l.usernameHelp,
    );
  }
}

class _Lowercase extends TextInputFormatter {
  const _Lowercase();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue _, TextEditingValue now) =>
      now.copyWith(
        // Only A to Z, so that the length and the cursor stay right.
        text: now.text.replaceAllMapped(
          RegExp('[A-Z]'),
          (m) => m[0]!.toLowerCase(),
        ),
      );
}
