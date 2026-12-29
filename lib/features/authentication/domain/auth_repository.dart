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

  Future<void> signOut();
  Future<void> savePreferredLanguage(AppLanguage language);
}
