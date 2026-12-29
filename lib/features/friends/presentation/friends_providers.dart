import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backend/backend_providers.dart';
import '../../../shared/live/live_updates.dart';
import '../../notifications/presentation/notifications_providers.dart';
import '../domain/friends_repository.dart';

final friendsRepositoryProvider = Provider(
  (ref) => ref.watch(backendProvider).friends,
);

final friendsProvider = FutureProvider<FriendsOverview>((ref) {
  ref.watch(currentUserIdProvider);
  ref.watch(latestContactNoticeProvider);
  ref.watch(resumeProvider);
  return ref.watch(friendsRepositoryProvider).fetchFriends();
});
