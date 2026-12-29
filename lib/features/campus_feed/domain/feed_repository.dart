import '../../../shared/models/content.dart';
import '../../../shared/models/person.dart';

class Post {
  const Post({
    required this.id,
    required this.author,
    required this.content,
    required this.createdAt,
    required this.likeCount,
    required this.commentCount,
    required this.likedByMe,
  });

  final String id;
  final Person author;
  final UserContent content;
  final DateTime createdAt;
  final int likeCount;
  final int commentCount;
  final bool likedByMe;
}

class PostComment {
  const PostComment({
    required this.id,
    required this.author,
    required this.content,
    required this.createdAt,
    this.parentId,
  });

  final String id;
  final String? parentId;
  final Person author;
  final UserContent content;
  final DateTime createdAt;
}

abstract interface class FeedRepository {
  Future<List<Post>> fetchPosts();
  Future<Post> fetchPost(String postId);
  Future<void> createPost(String body);
  Future<void> setLiked(String postId, {required bool liked});
  Future<List<PostComment>> fetchComments(String postId);
  Future<void> addComment(String postId, String body, {String? parentId});
}
