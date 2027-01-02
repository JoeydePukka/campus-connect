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
  anonymousMention('anonymous_mention'),
  groupInvite('group_invite'),
  groupComment('group_comment'),
  groupReply('group_reply'),
  groupAnonymousComment('group_anonymous_comment'),
  groupAnonymousReply('group_anonymous_reply'),
  groupMessage('group_message'),
  groupAnonymousMessage('group_anonymous_message');

  const NotificationKind(this.wireName);
  final String wireName;

  /// Null for a kind this version of the app does not know.
  static NotificationKind? tryParse(String name) =>
      values.where((kind) => kind.wireName == name).firstOrNull;
}

/// Something another student did that concerns the reader. The alias and
/// anonymous kinds have no [actor], only an [aliasNumber] or [groupAlias]: a name
/// would reveal who is behind it. Messages in a group name only the group.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.createdAt,
    required this.read,
    this.actor,
    this.aliasNumber,
    this.postId,
    this.commentId,
    this.conversationId,
    this.aliasChatId,
    this.threadId,
    this.anonymousCommentId,
    this.groupId,
    this.groupName,
    this.groupPostId,
    this.groupCommentId,
    this.groupAlias,
  });

  final String id;
  final NotificationKind kind;
  final Person? actor;
  final int? aliasNumber;
  final DateTime createdAt;
  final bool read;
  final String? postId;

  /// The named comment or reply it is about.
  final String? commentId;
  final String? conversationId;
  final String? aliasChatId;
  final String? threadId;

  /// The mention, or the latest answer. Null once that is deleted.
  final String? anonymousCommentId;

  final String? groupId;

  /// What the group was called at the time.
  final String? groupName;
  final String? groupPostId;

  /// The latest comment the entry stands for.
  final String? groupCommentId;

  /// The writer's name on that day, on a group's anonymous side.
  final String? groupAlias;

  String get name =>
      actor?.name ??
      groupAlias ??
      switch (aliasNumber) {
        final number? => aliasName(number),
        null => groupName!,
      };

  AppNotification asRead() => AppNotification(
    id: id,
    kind: kind,
    actor: actor,
    aliasNumber: aliasNumber,
    createdAt: createdAt,
    read: true,
    postId: postId,
    commentId: commentId,
    conversationId: conversationId,
    aliasChatId: aliasChatId,
    threadId: threadId,
    anonymousCommentId: anonymousCommentId,
    groupId: groupId,
    groupName: groupName,
    groupPostId: groupPostId,
    groupCommentId: groupCommentId,
    groupAlias: groupAlias,
  );
}

abstract interface class NotificationsRepository {
  /// Newest first. Emits again whenever something changes.
  Stream<List<AppNotification>> watchNotifications();

  Future<void> markAllRead();

  /// The reader's own notification with this id, which is then marked read. Null
  /// when it no longer exists or is not theirs.
  Future<AppNotification?> open(String id);
}
