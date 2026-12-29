import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backend/backend_providers.dart';
import '../../notifications/domain/notifications_repository.dart';
import '../../notifications/presentation/notifications_providers.dart';
import '../domain/alias_chats_repository.dart';

final aliasChatsRepositoryProvider = Provider(
  (ref) => ref.watch(backendProvider).aliasChats,
);

/// Alias chats have no live feed of their own, because their rows are private.
/// A new notification about one is the signal to read again.
final _latestNoticeProvider = Provider<DateTime?>((ref) {
  DateTime? latest;
  for (final n
      in ref.watch(notificationsProvider).value ?? const <AppNotification>[]) {
    final relevant =
        n.aliasChatId != null || n.kind == NotificationKind.friendAccepted;
    if (!relevant) continue;
    if (latest == null || n.createdAt.isAfter(latest)) latest = n.createdAt;
  }
  return latest;
});

final aliasChatsProvider = FutureProvider<List<AliasChat>>((ref) {
  ref.watch(currentUserIdProvider);
  ref.watch(_latestNoticeProvider);
  return ref.watch(aliasChatsRepositoryProvider).fetchChats();
});

final aliasMessagesProvider = FutureProvider.autoDispose
    .family<List<AliasMessage>, String>((ref, chatId) {
      ref.watch(currentUserIdProvider);
      ref.watch(_latestNoticeProvider);
      return ref.watch(aliasChatsRepositoryProvider).fetchMessages(chatId);
    });

/// The reader's own alias in a discussion, or null before taking part.
final myAliasProvider = FutureProvider.autoDispose.family<int?, String>((
  ref,
  threadId,
) {
  ref.watch(currentUserIdProvider);
  return ref.watch(backendProvider).anonymous.myAlias(threadId);
});
