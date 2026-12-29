import '../../../shared/models/content.dart';

/// Deliberately has no user id: the server never sends one.
class AnonymousThread {
  const AnonymousThread({
    required this.id,
    required this.content,
    required this.createdAt,
    required this.commentCount,
  });

  final String id;
  final UserContent content;
  final DateTime createdAt;
  final int commentCount;
}

class AnonymousComment {
  const AnonymousComment({
    required this.id,
    required this.aliasNumber,
    required this.content,
    required this.createdAt,
    this.parentId,
  });

  final String id;
  final String? parentId;

  /// Meaningful only inside its own thread. 0 is the thread's author.
  final int aliasNumber;
  final UserContent content;
  final DateTime createdAt;

  String get alias => aliasName(aliasNumber);
}

String aliasName(int number) => 'USX$number';

abstract interface class AnonymousRepository {
  Future<List<AnonymousThread>> fetchThreads();
  Future<AnonymousThread> fetchThread(String threadId);
  Future<void> createThread(String body);
  Future<List<AnonymousComment>> fetchComments(String threadId);

  /// The caller's own alias number in this thread, or null before joining.
  Future<int?> myAlias(String threadId);
  Future<void> addComment(String threadId, String body, {String? parentId});
}
