import '../../../core/localization/app_language.dart';
import '../../../shared/models/person.dart';

/// What the server says about a username. [busy] means it did not look; the
/// server decides when the account is created in any case.
enum UsernameStatus { available, taken, invalid, busy }

/// Lowercase letters, digits and _, starting with a letter. The database checks
/// the same, and refuses a few more that look official or like an alias.
final usernamePattern = RegExp(r'^[a-z][a-z0-9_]{2,19}$');

abstract interface class AuthRepository {
  /// Emits the current user straight away, then on every change.
  Stream<SessionUser?> watchSession();

  Future<void> signIn({required String email, required String password});

  Future<UsernameStatus> checkUsername(String username);

  /// Throws `FailureCode.confirmEmail` when the address must be confirmed, and
  /// `usernameTaken` when someone else was faster; no account exists then.
  Future<void> signUp({
    required String email,
    required String password,
    required String displayName,
    required String username,
    required AppLanguage language,
  });

  /// For accounts with `mustChooseUsername`. Works once.
  Future<void> chooseUsername(String username);

  /// Confirms a new account with the code from the email, and signs in. Throws
  /// `codeWrong` for a wrong code and for one that is too old.
  Future<void> confirmEmail({required String email, required String code});

  /// Emails the code and link that confirm a new account once more.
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
