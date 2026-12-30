import '../../../shared/models/content.dart';
import '../../../shared/models/person.dart';
import '../../photos/domain/photos.dart';
import '../../stickers/domain/stickers.dart';
import '../../voting/domain/votes.dart';

class Post {
  const Post({
    required this.id,
    required this.author,
    required this.content,
    required this.createdAt,
    required this.commentCount,
    this.votes = const Votes(),
    this.photos = const [],
  });

  final String id;
  final Person author;
  final UserContent content;
  final DateTime createdAt;
  final int commentCount;
  final Votes votes;
  final List<Photo> photos;
}

class PostComment {
  const PostComment({
    required this.id,
    required this.author,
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
  final Person author;
  final UserContent content;
  final DateTime createdAt;
  final Votes votes;
  final List<Photo> photos;
  final Sticker? sticker;

  /// The usernames in the text that the server took as mentions.
  final Set<String> mentions;
}

/// "@lin_92" as a word of its own; the second group is the token. Keep in step
/// with private.find_named_mentions, which decides whom it reaches. Written
/// without lookbehind, which older iPhones cannot read.
final usernameMention = RegExp(
  r'(^|[^A-Za-z0-9_])(@([a-z][a-z0-9_]{2,19}))(?![A-Za-z0-9_])',
  caseSensitive: false,
);

Set<String> usernamesIn(String text) => {
  for (final match in usernameMention.allMatches(text)) match[3]!.toLowerCase(),
};

abstract interface class FeedRepository {
  Future<List<Post>> fetchPosts();
  Future<Post> fetchPost(String postId);
  Future<void> createPost(String body, {List<String> photos = const []});
  Future<List<PostComment>> fetchComments(String postId);
  Future<void> addComment(
    String postId,
    String body, {
    String? parentId,
    List<String> photos = const [],
    String? sticker,
  });
}
