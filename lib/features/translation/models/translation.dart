import '../../../core/localization/app_language.dart';
import '../../../shared/models/content.dart';

class TranslationRequest {
  const TranslationRequest(
    this.content,
    this.target, {
    required this.text,
    this.source,
  });

  final ContentRef content;

  /// The original as the reader sees it. Only used on the reader's own device;
  /// the server loads the text itself. Never send this over the network.
  final String text;

  /// Null when not known yet.
  final AppLanguage? source;
  final AppLanguage target;

  @override
  bool operator ==(Object other) =>
      other is TranslationRequest &&
      other.content == content &&
      other.text == text &&
      other.target == target;

  @override
  int get hashCode => Object.hash(content, text, target);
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
