import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backend/backend_providers.dart';
import '../../../shared/live/live_updates.dart';
import '../../notifications/presentation/notifications_providers.dart';
import '../domain/alias_chats_repository.dart';

final aliasChatsRepositoryProvider = Provider(
  (ref) => ref.watch(backendProvider).aliasChats,
);

final aliasChatsProvider = FutureProvider<List<AliasChat>>((ref) {
  ref.watch(currentUserIdProvider);
  ref.watch(latestContactNoticeProvider);
  ref.watch(resumeProvider);
  return ref.watch(aliasChatsRepositoryProvider).fetchChats();
});

final aliasMessagesProvider = FutureProvider.autoDispose
    .family<List<AliasMessage>, String>((ref, chatId) {
      ref.watch(currentUserIdProvider);
      ref.watch(latestContactNoticeProvider);
      ref.watch(resumeProvider);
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
