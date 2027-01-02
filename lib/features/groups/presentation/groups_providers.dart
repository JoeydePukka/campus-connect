import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../../shared/live/live_updates.dart';
import '../../../shared/models/person.dart';
import '../../notifications/presentation/notifications_providers.dart';
import '../domain/group_chats.dart';
import '../domain/groups_repository.dart';

final groupsRepositoryProvider = Provider(
  (ref) => ref.watch(backendProvider).groups,
);

/// Read again for another account, and after returning to the app.
GroupsRepository _fresh(Ref ref) {
  ref.watch(currentUserIdProvider);
  ref.watch(resumeProvider);
  return ref.watch(groupsRepositoryProvider);
}

final groupChatsRepositoryProvider = Provider(
  (ref) => ref.watch(backendProvider).groupChats,
);

final groupInvitationsProvider = FutureProvider<List<Group>>((ref) {
  ref.watch(latestGroupInviteProvider);
  return _fresh(ref).invitations();
});

/// Says that something changed in a group's chat, never what.
final _signalsProvider = StreamProvider<Map<GroupSide, GroupSignal>>((ref) {
  if (ref.watch(currentUserIdProvider) == null) return Stream.value(const {});
  ref.watch(resumeProvider);
  return ref.watch(groupChatsRepositoryProvider).watchSignals();
});

/// The reader's groups, for the list of chats.
final groupChatsProvider = FutureProvider<List<GroupChat>>((ref) {
  if (ref.watch(currentUserIdProvider) == null) return const [];
  ref.watch(resumeProvider);
  // Many messages at once cause one new read, not one each.
  Timer? pause;
  ref.onDispose(() => pause?.cancel());
  ref.listen(_signalsProvider, (_, now) {
    if (now.hasValue) {
      pause ??= Timer(const Duration(milliseconds: 500), ref.invalidateSelf);
    }
  });
  return ref.watch(groupChatsRepositoryProvider).chats();
});

typedef GroupChatPage = ({List<GroupMessage> messages, bool more});

final groupMessagesProvider = AsyncNotifierProvider.autoDispose
    .family<GroupMessages, GroupChatPage, GroupSide>(GroupMessages.new);

/// One side of one group's chat. After a change it asks only for what is new,
/// which keeps a busy group cheap to follow.
class GroupMessages extends AsyncNotifier<GroupChatPage> {
  GroupMessages(this.side);
  final GroupSide side;
  bool _busy = false;
  bool _again = false;
  bool _whole = false;

  GroupChatsRepository get _repository =>
      ref.read(groupChatsRepositoryProvider);

  @override
  Future<GroupChatPage> build() {
    ref.watch(currentUserIdProvider);
    ref.listen(_signalsProvider.select((s) => s.value?[side]), (before, now) {
      if (now != null) {
        unawaited(
          sync(whole: before != null && before.removals != now.removals),
        );
      }
    });
    ref.listen(resumeProvider, (_, _) => unawaited(sync(whole: true)));
    return _load(0);
  }

  /// The latest messages, and older ones until there are [atLeast].
  Future<GroupChatPage> _load(int atLeast) async {
    const size = GroupChatsRepository.pageSize;
    var all = await _repository.messages(side.$1, side.$2);
    var more = all.length == size;
    while (more && all.length < atLeast) {
      final older = await _repository.messages(
        side.$1,
        side.$2,
        before: all.first.id,
      );
      all = [...older, ...all];
      more = older.length == size;
    }
    return (messages: all, more: more);
  }

  /// Fetches what is new, or with [whole] also notices what was removed. One at
  /// a time: a change that comes meanwhile is fetched afterwards.
  Future<void> sync({bool whole = false}) async {
    _whole |= whole;
    _again = true;
    if (_busy) return;
    _busy = true;
    try {
      while (_again && ref.mounted) {
        _again = false;
        // The first load may still be running, or have failed.
        final shown = (await future).messages;
        if (!ref.mounted) return;
        final all = _whole || shown.isEmpty;
        _whole = false;
        final next = all ? null : await _newer(shown.last.id);
        final page = next ?? await _load(shown.length);
        if (!ref.mounted) return;
        state = AsyncData(page);
      }
    } catch (error) {
      // Tried again with the next change or return to the app.
      debugPrint('group messages: ${error.runtimeType}');
    } finally {
      _busy = false;
    }
  }

  /// What is shown and what came after it. Null when the last one is gone.
  Future<GroupChatPage?> _newer(String last) async {
    try {
      final found = await _repository.messages(side.$1, side.$2, after: last);
      final now = state.requireValue;
      final known = {for (final m in now.messages) m.id};
      return (
        messages: [
          ...now.messages,
          for (final m in found)
            if (!known.contains(m.id)) m,
        ],
        more: now.more,
      );
    } on AppFailure catch (failure) {
      if (failure.code == FailureCode.gone) return null;
      rethrow;
    }
  }

  Future<void> loadOlder() async {
    final first = state.requireValue.messages.first.id;
    final List<GroupMessage> older;
    try {
      older = await _repository.messages(side.$1, side.$2, before: first);
    } on AppFailure catch (failure) {
      if (failure.code != FailureCode.gone) rethrow;
      return sync(whole: true);
    }
    final now = state.value;
    if (!ref.mounted || now?.messages.firstOrNull?.id != first) return;
    state = AsyncData((
      messages: [...older, ...now!.messages],
      more: older.length == GroupChatsRepository.pageSize,
    ));
  }
}

/// Whether to explain first what being anonymous does not hide. Stays false once
/// the reader has read it, until the app is opened again.
final newToAnonymousProvider = AsyncNotifierProvider<NewToAnonymous, bool>(
  NewToAnonymous.new,
);

class NewToAnonymous extends AsyncNotifier<bool> {
  @override
  Future<bool> build() {
    ref.watch(currentUserIdProvider);
    return ref.watch(groupChatsRepositoryProvider).newToAnonymous();
  }

  void understood() => state = const AsyncData(false);
}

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

typedef GroupFeedPage = ({List<GroupPost> posts, bool more});

final groupFeedProvider = AsyncNotifierProvider.autoDispose
    .family<GroupFeed, GroupFeedPage, GroupSide>(GroupFeed.new);

class GroupFeed extends AsyncNotifier<GroupFeedPage> {
  GroupFeed(this.key);
  final GroupSide key;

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
