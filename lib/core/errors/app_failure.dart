import '../../l10n/generated/app_localizations.dart';

enum FailureCode {
  network,
  credentials,
  permission,
  gone,
  rateLimited,
  translationUnavailable,
  tooLong,
  confirmEmail,
  samePassword,
  linkExpired,
  codeWrong,
  pushUnavailable,
  photoUnreadable,
  photoFull,
  photoGone,
  microphone,
  voiceEmpty,
  voiceGone,
  voiceUnplayable,
  voiceFull,
  stickersFull,
  stickerGone,
  editExpired,
  editConflict,
  tooManyMentions,
  underReview,
  usernameTaken,
  usernameNotAllowed,
  unknown,
}

/// The only error type the UI needs to understand.
class AppFailure implements Exception {
  const AppFailure(this.code, [this.debugDetail]);

  final FailureCode code;

  /// For logs only. Never show this to users.
  final String? debugDetail;

  static AppFailure from(Object error) =>
      error is AppFailure ? error : AppFailure(FailureCode.unknown, '$error');

  String message(AppLocalizations l) => switch (code) {
    FailureCode.network => l.errorNetwork,
    FailureCode.credentials => l.errorCredentials,
    FailureCode.permission => l.errorPermission,
    FailureCode.gone => l.errorGone,
    FailureCode.rateLimited => l.errorRateLimited,
    FailureCode.translationUnavailable => l.errorTranslation,
    FailureCode.tooLong => l.errorTooLong,
    FailureCode.confirmEmail => l.confirmEmail,
    FailureCode.samePassword => l.samePassword,
    FailureCode.linkExpired => l.linkExpired,
    FailureCode.codeWrong => l.codeWrong,
    FailureCode.pushUnavailable => l.errorPushUnavailable,
    FailureCode.photoUnreadable => l.errorPhotoUnreadable,
    FailureCode.photoFull => l.errorPhotoFull,
    FailureCode.photoGone => l.errorPhotoGone,
    FailureCode.microphone => l.errorMicrophone,
    FailureCode.voiceEmpty => l.errorVoiceEmpty,
    FailureCode.voiceGone => l.errorVoiceGone,
    FailureCode.voiceUnplayable => l.errorVoiceUnplayable,
    FailureCode.voiceFull => l.errorVoiceFull,
    FailureCode.stickersFull => l.errorStickersFull,
    FailureCode.stickerGone => l.errorStickerGone,
    FailureCode.editExpired => l.errorEditExpired,
    FailureCode.editConflict => l.errorEditConflict,
    FailureCode.tooManyMentions => l.errorTooManyMentions,
    FailureCode.underReview => l.errorUnderReview,
    FailureCode.usernameTaken => l.usernameTaken,
    FailureCode.usernameNotAllowed => l.usernameNotAllowed,
    FailureCode.unknown => l.errorUnknown,
  };

  @override
  String toString() => 'AppFailure(${code.name}, $debugDetail)';
}
