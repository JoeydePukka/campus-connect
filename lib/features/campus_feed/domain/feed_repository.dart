import '../../../shared/models/content.dart';
import '../../../shared/models/person.dart';
import '../../voting/domain/votes.dart';

class Post {
  const Post({
    required this.id,
    required this.author,
    required this.content,
    required this.createdAt,
    required this.commentCount,
    this.votes = const Votes(),
  });

  final String id;
  final Person author;
  final UserContent content;
  final DateTime createdAt;
  final int commentCount;
  final Votes votes;
}

class PostComment {
  const PostComment({
    required this.id,
    required this.author,
    required this.content,
    required this.createdAt,
    this.parentId,
    this.votes = const Votes(),
  });

  final String id;
  final String? parentId;
  final Person author;
  final UserContent content;
  final DateTime createdAt;
  final Votes votes;
}

abstract interface class FeedRepository {
  Future<List<Post>> fetchPosts();
  Future<Post> fetchPost(String postId);
  Future<void> createPost(String body);
  Future<List<PostComment>> fetchComments(String postId);
  Future<void> addComment(String postId, String body, {String? parentId});
}
