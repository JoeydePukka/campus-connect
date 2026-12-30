import '../../../shared/models/person.dart';
import '../../anonymous/domain/anonymous_repository.dart';

enum NotificationKind {
  comment('comment'),
  reply('reply'),
  like('like'),
  friendRequest('friend_request'),
  friendAccepted('friend_accepted'),
  chatRequest('chat_request'),
  chatAccepted('chat_accepted'),
  message('message'),
  friendPost('friend_post'),
  aliasRequest('alias_request'),
  aliasAccepted('alias_accepted'),
  aliasMessage('alias_message'),
  aliasClose('alias_close'),
  anonymousComment('anonymous_comment'),
  anonymousReply('anonymous_reply'),
  anonymousMention('anonymous_mention');

  const NotificationKind(this.wireName);
  final String wireName;

  /// Null for a kind this version of the app does not know.
  static NotificationKind? tryParse(String name) =>
      values.where((kind) => kind.wireName == name).firstOrNull;
}

/// Something another student did that concerns the reader. The alias and
/// anonymous kinds have no [actor], only an [aliasNumber]: a name would reveal who is behind it.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.createdAt,
    required this.read,
    this.actor,
    this.aliasNumber,
    this.postId,
    this.conversationId,
    this.aliasChatId,
    this.threadId,
    this.anonymousCommentId,
  });

  final String id;
  final NotificationKind kind;
  final Person? actor;
  final int? aliasNumber;
  final DateTime createdAt;
  final bool read;
  final String? postId;
  final String? conversationId;
  final String? aliasChatId;
  final String? threadId;

  /// The comment with the mention.
  final String? anonymousCommentId;

  String get name => actor?.name ?? aliasName(aliasNumber!);
}

abstract interface class NotificationsRepository {
  /// Newest first. Emits again whenever something changes.
  Stream<List<AppNotification>> watchNotifications();

  Future<void> markAllRead();
}
