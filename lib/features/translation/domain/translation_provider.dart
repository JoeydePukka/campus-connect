import '../models/translation.dart';

/// The one seam to replace when changing how the app reaches translations.
///
/// Implementations receive a content *reference*, never raw text. The server
/// loads the text itself under the reader's permissions, so nobody can
/// translate something they cannot read, or use us as a free translation API.
/// The engine (LibreTranslate, Azure...) is chosen on the server.
abstract interface class TranslationProvider {
  /// Throws `AppFailure` on any problem.
  Future<Translation> translate(TranslationRequest request);
}
