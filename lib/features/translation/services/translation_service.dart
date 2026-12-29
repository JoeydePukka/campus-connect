import '../../../core/errors/app_failure.dart';
import '../../../core/localization/app_language.dart';
import '../../../core/text/text_language.dart';
import '../../../shared/models/content.dart';
import '../domain/translation_repository.dart';
import '../models/translation.dart';

/// Validates requests before they cost anything. The server enforces its own
/// limits as well; these only save round trips.
class TranslationService {
  TranslationService(
    this._repository, {
    this.maxPerMinute = 20,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const maxCharacters = 2000;

  final TranslationRepository _repository;
  final int maxPerMinute;
  final DateTime Function() _clock;
  final _recent = <DateTime>[];

  /// Best knowledge of the source language without calling the server.
  AppLanguage? knownSource(UserContent content) =>
      content.language ?? detectByScript(content.text);

  /// Whether to offer Translate at all.
  bool canOffer(UserContent content, AppLanguage target) =>
      content.text.contains(RegExp(r'\p{L}', unicode: true)) &&
      knownSource(content) != target;

  Future<Translation> translate(UserContent content, AppLanguage target) async {
    if (content.text.runes.length > maxCharacters) {
      throw const AppFailure(FailureCode.tooLong);
    }
    final now = _clock();
    _recent.removeWhere((t) => now.difference(t).inSeconds >= 60);
    if (_recent.length >= maxPerMinute) {
      throw const AppFailure(FailureCode.rateLimited);
    }
    _recent.add(now);
    return _repository.get(
      TranslationRequest(
        content.ref,
        target,
        text: content.text,
        source: knownSource(content),
      ),
    );
  }
}
