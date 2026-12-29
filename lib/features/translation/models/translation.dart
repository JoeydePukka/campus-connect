import '../../../core/localization/app_language.dart';
import '../../../shared/models/content.dart';

class TranslationRequest {
  const TranslationRequest(this.content, this.target);

  final ContentRef content;
  final AppLanguage target;

  @override
  bool operator ==(Object other) =>
      other is TranslationRequest &&
      other.content == content &&
      other.target == target;

  @override
  int get hashCode => Object.hash(content, target);
}

class Translation {
  const Translation({
    required this.text,
    required this.source,
    required this.target,
    required this.engine,
  });

  /// Null when the engine detected a language outside the supported six.
  final AppLanguage? source;
  final AppLanguage target;
  final String text;

  /// Engine and model version, for example `libretranslate/1`.
  final String engine;

  bool get alreadyInTarget => source == target;
}
