import 'dart:async';

import '../../core/errors/app_failure.dart';
import '../../core/localization/app_language.dart';
import '../../core/text/latin_language.dart';
import '../../features/translation/domain/translation_provider.dart';
import '../../features/translation/models/translation.dart';
import 'translator_stub.dart'
    if (dart.library.js_interop) 'translator_web.dart';

/// Runs the engine. [from] and [to] are the codes of the language files.
typedef RunTranslator = Future<String> Function(
  String text,
  String from,
  String to,
);

/// Translates in the reader's browser with Mozilla's engine, so the text is
/// never sent anywhere. See docs/TRANSLATION.md.
class OnDeviceTranslationProvider implements TranslationProvider {
  OnDeviceTranslationProvider([this._run = runTranslator]);

  /// Whether this platform has the engine. The mobile apps do not yet.
  static const isSupported = translatorSupported;
  static const engine = 'bergamot/4.0';

  /// Long enough for the first download on a slow connection.
  static const _timeout = Duration(minutes: 10);

  final RunTranslator _run;

  @override
  Future<Translation> translate(TranslationRequest request) async {
    final source = request.source ?? detectLanguage(request.text);
    if (source == null) {
      throw const AppFailure(
        FailureCode.translationUnavailable,
        'language not recognised',
      );
    }
    if (source == request.target) return _result(request, source, request.text);
    try {
      final text = await _run(
        request.text,
        _code(source),
        _code(request.target),
      ).timeout(_timeout);
      if (text.trim().isEmpty) throw StateError('empty translation');
      return _result(request, source, text);
    } catch (error) {
      throw AppFailure(FailureCode.translationUnavailable, '$error');
    }
  }

  static String _code(AppLanguage language) => language.locale.languageCode;

  static Translation _result(
    TranslationRequest request,
    AppLanguage source,
    String text,
  ) => Translation(
    text: text,
    source: source,
    target: request.target,
    engine: engine,
  );
}
