import '../../../core/localization/app_language.dart';
import '../../../shared/models/person.dart';

abstract interface class AuthRepository {
  /// Emits the current user straight away, then on every change.
  Stream<SessionUser?> watchSession();

  Future<void> signIn({required String email, required String password});

  /// Throws `FailureCode.confirmEmail` when the address must be confirmed.
  Future<void> signUp({
    required String email,
    required String password,
    required String displayName,
    required AppLanguage language,
  });

  /// Emails the link that confirms a new account once more.
  Future<void> resendConfirmation(String email);

  /// True when the app was opened with an emailed link that no longer works.
  bool get openedExpiredLink;

  /// Emails a link that signs the person in to choose a new password. Succeeds
  /// for unknown addresses too, so it does not reveal who has an account.
  Future<void> requestPasswordReset(String email);

  Future<void> setNewPassword(String password);

  Future<void> signOut();
  Future<void> savePreferredLanguage(AppLanguage language);
}
