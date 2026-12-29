import '../../../shared/models/content.dart';
import '../../photos/domain/photos.dart';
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

  String get alias => aliasName(aliasNumber);
}

String aliasName(int number) => 'USX$number';

abstract interface class AnonymousRepository {
  Future<List<AnonymousThread>> fetchThreads();
  Future<AnonymousThread> fetchThread(String threadId);
  Future<void> createThread(String body, {List<String> photos = const []});
  Future<List<AnonymousComment>> fetchComments(String threadId);

  /// The caller's own alias number in this thread, or null before joining.
  Future<int?> myAlias(String threadId);
  Future<void> addComment(
    String threadId,
    String body, {
    String? parentId,
    List<String> photos = const [],
  });
}
