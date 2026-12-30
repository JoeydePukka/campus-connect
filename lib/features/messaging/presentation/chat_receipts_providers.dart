import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backend/backend_providers.dart';
import '../../../shared/live/live_updates.dart';
import '../domain/chat_receipts.dart';

/// Open chats by id. Loading one here is what "delivered" means to its sender,
/// so the app shell keeps this running on every page.
final chatSummariesProvider = StreamProvider<Map<String, ChatSummary>>((ref) {
  if (ref.watch(currentUserIdProvider) == null) return Stream.value(const {});
  ref.watch(resumeProvider);
  final repository = ref.watch(backendProvider).receipts;
  final confirmed = <String>{};

  Future<void> confirm(List<String> ids) async {
    try {
      await repository.confirmDelivery(ids);
    } catch (e) {
      // Tried again with the next change.
      confirmed.removeAll(ids);
      debugPrint('confirm delivery: ${e.runtimeType}');
    }
  }

  return repository.watchChats().map((chats) {
    final arrived = [
      for (final chat in chats)
        if (chat.unread > 0)
          if (chat.toConfirm case final id? when confirmed.add(id)) id,
    ];
    if (arrived.isNotEmpty) unawaited(confirm(arrived));
    return {for (final chat in chats) chat.chatId: chat};
  });
});
