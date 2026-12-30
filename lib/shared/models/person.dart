import '../../core/localization/app_language.dart';

/// What other students can see about someone.
class Person {
  const Person({
    required this.id,
    required this.name,
    this.username,
    this.avatar,
  });
  final String id;

  /// Chosen freely and not unique. Never use it to tell accounts apart.
  final String name;

  /// Unique and permanent, without the @. Null until it is
  /// claimed.
  final String? username;

  /// Which profile picture to show, if there is one.
  final String? avatar;
}

class SessionUser extends Person {
  const SessionUser({
    required super.id,
    required super.name,
    super.username,
    super.avatar,
    this.preferredLanguage,
    this.mustSetPassword = false,
    this.mustChooseUsername = false,
  });
  final AppLanguage? preferredLanguage;

  /// Signed in through a password reset link and has not chosen one yet.
  final bool mustSetPassword;

  /// The account has no username yet. Nothing else can be done before that.
  final bool mustChooseUsername;
}
