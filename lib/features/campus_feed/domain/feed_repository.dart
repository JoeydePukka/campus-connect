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
}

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
