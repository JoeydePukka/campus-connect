import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backend/backend_providers.dart';
import '../../../shared/live/live_updates.dart';
import '../../notifications/presentation/notifications_providers.dart';
import '../domain/messaging_repository.dart';

final messagingRepositoryProvider = Provider(
  (ref) => ref.watch(backendProvider).messaging,
);

final conversationsProvider = FutureProvider<List<Conversation>>((ref) {
  ref.watch(currentUserIdProvider);
  ref.watch(latestContactNoticeProvider);
  ref.watch(resumeProvider);
  return ref.watch(messagingRepositoryProvider).fetchConversations();
});

final messagesProvider = StreamProvider.autoDispose
    .family<List<ChatMessage>, String>((ref, conversationId) {
      ref.watch(currentUserIdProvider);
      ref.watch(resumeProvider);
      return ref
          .watch(messagingRepositoryProvider)
          .watchMessages(conversationId);
    });
