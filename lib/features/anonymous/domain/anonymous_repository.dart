import '../../../shared/models/content.dart';
import '../../photos/domain/photos.dart';
import '../../stickers/domain/stickers.dart';
import '../../voting/domain/votes.dart';

/// Deliberately has no user id: the server never sends one.
class AnonymousThread {
  const AnonymousThread({
    required this.id,
    required this.content,
    required this.createdAt,
    required this.commentCount,
    this.isMine = false,
    this.votes = const Votes(),
    this.photos = const [],
  });

  final String id;
  final UserContent content;
  final DateTime createdAt;
  final int commentCount;

  /// Whether the reader started it. Nothing says who else did.
  final bool isMine;
  final Votes votes;
  final List<Photo> photos;
}

class AnonymousComment {
  const AnonymousComment({
    required this.id,
    required this.aliasNumber,
    required this.content,
    required this.createdAt,
    this.parentId,
    this.deleted = false,
    this.votes = const Votes(),
    this.photos = const [],
    this.sticker,
    this.mentions = const {},
  });

  final String id;
  final String? parentId;

  /// Only a placeholder that keeps its replies in place.
  final bool deleted;

  /// Meaningful only inside its own thread. 0 is the thread's author.
  final int aliasNumber;
  final UserContent content;
  final DateTime createdAt;
  final Votes votes;
  final List<Photo> photos;
  final Sticker? sticker;

  /// Aliases the server recognised in the text and notified.
  final Set<int> mentions;

  String get alias => aliasName(aliasNumber);
}

String aliasName(int number) => 'USX$number';

/// "@USX2" as a word of its own; the second group is the token. Keep in step
/// with private.find_mentions, which decides whom it reaches. Written without
/// lookbehind, which older iPhones cannot read.
final mentionPattern = RegExp(
  r'(^|[^A-Za-z0-9_])(@USX(0|[1-9][0-9]{0,4}))(?![A-Za-z0-9_])',
  caseSensitive: false,
);

Set<int> mentionsIn(String text) => {
  for (final match in mentionPattern.allMatches(text)) int.parse(match[3]!),
};

/// The server refuses more in one comment.
const maxMentions = 5;

/// Oldest first by the server's time, each comment once. Equal times are
/// settled by id, so the order never depends on how comments arrived.
List<AnonymousComment> arrangeComments(Iterable<AnonymousComment> comments) =>
    {for (final c in comments) c.id: c}.values.toList()..sort((a, b) {
      final byTime = a.createdAt.compareTo(b.createdAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });

abstract interface class AnonymousRepository {
  Future<List<AnonymousThread>> fetchThreads();
  Future<AnonymousThread> fetchThread(String threadId);
  Future<void> createThread(String body, {List<String> photos = const []});
  Future<List<AnonymousComment>> fetchComments(String threadId);

  /// The caller's own alias number in this thread, or null before joining.
  Future<int?> myAlias(String threadId);

  /// [key] is a random UUID. Sending the same one again does not comment twice.
  Future<void> addComment(
    String threadId,
    String body, {
    String? parentId,
    List<String> photos = const [],
    String? sticker,
    String? key,
  });
}
