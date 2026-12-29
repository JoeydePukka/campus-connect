import '../../../shared/models/person.dart';

enum NotificationKind {
  comment('comment'),
  reply('reply'),
  like('like'),
  friendRequest('friend_request'),
  friendAccepted('friend_accepted'),
  chatRequest('chat_request'),
  chatAccepted('chat_accepted'),
  message('message');

  const NotificationKind(this.wireName);
  final String wireName;

  /// Null for a kind this version of the app does not know.
  static NotificationKind? tryParse(String name) =>
      values.where((kind) => kind.wireName == name).firstOrNull;
}

/// Something another student did that concerns the reader. Anonymous
/// discussions never cause one, because it would connect a name to an alias.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.actor,
    required this.createdAt,
    required this.read,
    this.postId,
    this.conversationId,
  });

  final String id;
  final NotificationKind kind;
  final Person actor;
  final DateTime createdAt;
  final bool read;
  final String? postId;
  final String? conversationId;
}

abstract interface class NotificationsRepository {
  /// Newest first. Emits again whenever something changes.
  Stream<List<AppNotification>> watchNotifications();

  Future<void> markAllRead();
}
