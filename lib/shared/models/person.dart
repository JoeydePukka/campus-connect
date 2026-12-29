import '../../core/localization/app_language.dart';

/// What other students can see about someone.
class Person {
  const Person({required this.id, required this.name});
  final String id;
  final String name;
}

class SessionUser extends Person {
  const SessionUser({
    required super.id,
    required super.name,
    this.preferredLanguage,
    this.mustSetPassword = false,
  });
  final AppLanguage? preferredLanguage;

  /// Signed in through a password reset link and has not chosen one yet.
  final bool mustSetPassword;
}
