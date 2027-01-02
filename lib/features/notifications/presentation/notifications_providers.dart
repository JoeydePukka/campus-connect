import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backend/backend_providers.dart';
import '../../../shared/live/live_updates.dart';
import '../domain/notifications_repository.dart';

final notificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  if (ref.watch(currentUserIdProvider) == null) return Stream.value(const []);
  ref.watch(resumeProvider);
  return ref.watch(backendProvider).notifications.watchNotifications();
});

final unreadCountProvider = Provider<int>(
  (ref) =>
      ref.watch(notificationsProvider).value?.where((n) => !n.read).length ?? 0,
);

/// When the newest notification about a chat or friendship arrived. Lists of
/// those have no live feed of their own: they watch this and read again.
final latestContactNoticeProvider = Provider<DateTime?>((ref) {
  DateTime? latest;
  for (final n
      in ref.watch(notificationsProvider).value ?? const <AppNotification>[]) {
    final relevant = switch (n.kind) {
      NotificationKind.comment ||
      NotificationKind.reply ||
      NotificationKind.like ||
      NotificationKind.anonymousComment ||
      NotificationKind.anonymousReply ||
      NotificationKind.groupInvite ||
      NotificationKind.groupComment ||
      NotificationKind.groupReply ||
      NotificationKind.groupAnonymousComment ||
      NotificationKind.groupAnonymousReply ||
      NotificationKind.groupMessage ||
      NotificationKind.groupAnonymousMessage ||
      NotificationKind.friendPost => false,
      _ => true,
    };
    if (relevant && (latest == null || n.createdAt.isAfter(latest))) {
      latest = n.createdAt;
    }
  }
  return latest;
});

/// Changes when an invitation to a group arrives, so that lists of
/// them read again.
final latestGroupInviteProvider = Provider<DateTime?>(
  (ref) => ref
      .watch(notificationsProvider)
      .value
      ?.where((n) => n.kind == NotificationKind.groupInvite)
      .map((n) => n.createdAt)
      .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a),
);
