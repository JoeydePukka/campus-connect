import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backend/backend_providers.dart';
import '../domain/feed_repository.dart';

final feedRepositoryProvider = Provider(
  (ref) => ref.watch(backendProvider).feed,
);

final postsProvider = FutureProvider<List<Post>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(feedRepositoryProvider).fetchPosts();
});

final postProvider = FutureProvider.autoDispose.family<Post, String>((ref, id) {
  ref.watch(currentUserIdProvider);
  return ref.watch(feedRepositoryProvider).fetchPost(id);
});

final commentsProvider = FutureProvider.autoDispose
    .family<List<PostComment>, String>((ref, postId) {
      ref.watch(currentUserIdProvider);
      return ref.watch(feedRepositoryProvider).fetchComments(postId);
    });
