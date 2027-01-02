import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backend/backend_providers.dart';
import '../../../backend/qr/qr_device_stub.dart'
    if (dart.library.js_interop) '../../../backend/qr/qr_device_web.dart';
import '../../../shared/live/live_updates.dart';
import '../../../shared/models/person.dart';
import '../../notifications/presentation/notifications_providers.dart';
import '../domain/groups_repository.dart';
import '../domain/qr.dart';

final groupsRepositoryProvider = Provider(
  (ref) => ref.watch(backendProvider).groups,
);

/// Read again for another account, and after returning to the app.
GroupsRepository _fresh(Ref ref) {
  ref.watch(currentUserIdProvider);
  ref.watch(resumeProvider);
  return ref.watch(groupsRepositoryProvider);
}

typedef GroupsOverview = ({List<Group> mine, List<Group> invitations});

final groupsProvider = FutureProvider<GroupsOverview>((ref) async {
  ref.watch(latestGroupInviteProvider);
  final repository = _fresh(ref);
  final (mine, invitations) = await (
    repository.mine(),
    repository.invitations(),
  ).wait;
  return (mine: mine, invitations: invitations);
});

final discoverProvider = FutureProvider.autoDispose.family<List<Group>, String>(
  (ref, search) => _fresh(ref).discover(search),
);

final groupProvider = FutureProvider.autoDispose.family<Group, String>((
  ref,
  id,
) {
  // An open page may be the one that an invitation is for.
  ref.watch(latestGroupInviteProvider);
  return _fresh(ref).details(id);
});

final mayCreateRestrictedProvider = FutureProvider.autoDispose<bool>(
  (ref) => _fresh(ref).mayCreateRestricted(),
);

final qrDeviceProvider = Provider<QrDevice>((ref) => createQrDevice());

final groupCodeProvider = FutureProvider.autoDispose.family<GroupCode, String>(
  (ref, id) => _fresh(ref).code(id),
);

/// The group that a scanned code opens.
final scannedGroupProvider = FutureProvider.autoDispose.family<Group, String>(
  (ref, code) => _fresh(ref).byCode(code),
);

final groupAliasProvider = FutureProvider.autoDispose.family<String?, String>(
  (ref, id) => _fresh(ref).myAlias(id),
);

typedef GroupPeople = ({List<GroupMember> members, List<Person> invited});

final groupPeopleProvider = FutureProvider.autoDispose
    .family<GroupPeople, String>((ref, id) async {
      final repository = _fresh(ref);
      final group = await ref.watch(groupProvider(id).future);
      return (
        members: await repository.members(id),
        invited: group.role?.manages ?? false
            ? await repository.invited(id)
            : const <Person>[],
      );
    });

typedef GroupFeedKey = (String group, GroupSpace space);
typedef GroupFeedPage = ({List<GroupPost> posts, bool more});

final groupFeedProvider = AsyncNotifierProvider.autoDispose
    .family<GroupFeed, GroupFeedPage, GroupFeedKey>(GroupFeed.new);

class GroupFeed extends AsyncNotifier<GroupFeedPage> {
  GroupFeed(this.key);
  final GroupFeedKey key;

  @override
  Future<GroupFeedPage> build() async {
    final posts = await _fresh(ref).posts(key.$1, key.$2);
    return (posts: posts, more: posts.length == GroupsRepository.pageSize);
  }

  Future<void> loadMore() async {
    final now = state.requireValue;
    final next = await ref
        .read(groupsRepositoryProvider)
        .posts(key.$1, key.$2, before: now.posts.last.id);
    if (!ref.mounted || state.value != now) return;
    state = AsyncData((
      posts: [...now.posts, ...next],
      more: next.length == GroupsRepository.pageSize,
    ));
  }
}

typedef GroupDiscussion = ({GroupPost post, List<GroupComment> comments});

final groupPostProvider = FutureProvider.autoDispose
    .family<GroupDiscussion, String>((ref, id) async {
      final repository = _fresh(ref);
      // One after the other: the first may give out today's names.
      final post = await repository.post(id);
      return (post: post, comments: await repository.comments(id));
    });
