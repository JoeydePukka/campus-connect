import '../../../shared/models/content.dart';

/// Changing and deleting what the signed-in student wrote: posts, comments and
/// anonymous entries. The server works out the author itself, so nothing here
/// names a person.
abstract interface class AuthoringRepository {
  /// Replaces the text of exactly the version in [item]. Refused five minutes
  /// after posting, or when it was changed elsewhere meanwhile.
  Future<void> edit(ContentRef item, String text);

  /// A post or discussion goes with all its comments. A comment that has
  /// replies leaves an empty placeholder.
  Future<void> delete(ContentRef item);
}
