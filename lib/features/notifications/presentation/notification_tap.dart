import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../domain/notifications_repository.dart';
import 'notifications_screen.dart';

/// Where a notification leads, from the list and from the phone alike.
String notificationPath(AppNotification item) {
  String at(String path, String? comment) =>
      comment == null ? path : '$path?comment=${Uri.encodeComponent(comment)}';
  return switch (item.kind) {
    NotificationKind.comment ||
    NotificationKind.reply => at('/home/post/${item.postId}', item.commentId),
    NotificationKind.like ||
    NotificationKind.friendPost => '/home/post/${item.postId}',
    NotificationKind.friendRequest ||
    NotificationKind.friendAccepted => '/profile/friends',
    NotificationKind.chatRequest ||
    NotificationKind.chatAccepted ||
    NotificationKind.message => '/messages/${item.conversationId}',
    NotificationKind.aliasRequest ||
    NotificationKind.aliasAccepted ||
    NotificationKind.aliasMessage ||
    NotificationKind.aliasClose => '/messages/alias/${item.aliasChatId}',
    NotificationKind.anonymousComment ||
    NotificationKind.anonymousReply ||
    NotificationKind.anonymousMention => at(
      '/anonymous/${item.threadId}',
      item.anonymousCommentId,
    ),
    NotificationKind.groupInvite => '/messages/group/${item.groupId}',
    NotificationKind.groupMessage =>
      '/messages/group/${item.groupId}?side=official',
    NotificationKind.groupAnonymousMessage =>
      '/messages/group/${item.groupId}?side=anonymous',
    NotificationKind.groupComment ||
    NotificationKind.groupReply ||
    NotificationKind.groupAnonymousComment ||
    NotificationKind.groupAnonymousReply => at(
      '/messages/group/${item.groupId}/topics/${item.groupPostId}',
      item.groupCommentId,
    ),
  };
}

/// Opened by a tap on a phone notification, which knows only its own [id].
/// Looks up where that leads and goes there. One that is gone, or belongs to
/// another student, leads to the list instead.
class NotificationTap extends ConsumerStatefulWidget {
  const NotificationTap(this.id, {super.key});
  final String id;

  @override
  ConsumerState<NotificationTap> createState() => _NotificationTapState();
}

class _NotificationTapState extends ConsumerState<NotificationTap> {
  /// The reader went elsewhere before the answer came.
  bool _left = false;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  Future<void> _follow() async {
    var path = '/home/notifications';
    try {
      final item = await ref
          .read(backendProvider)
          .notifications
          .open(widget.id)
          .timeout(const Duration(seconds: 10));
      if (item != null) path = notificationPath(item);
    } catch (error) {
      debugPrint('notification tap: ${error.runtimeType}');
    }
    if (!mounted) return;
    // Another section keeps this page alive behind it. Never pull anyone back.
    final now = GoRouter.of(context).routerDelegate.currentConfiguration.uri;
    if (now.queryParameters['open'] != widget.id) {
      setState(() => _left = true);
      return;
    }
    // Takes this page's place in the browser's history: going back must not
    // follow the notification again.
    Router.neglect(context, () => context.go(path));
  }

  @override
  Widget build(BuildContext context) =>
      // The list marks everything read, so not before it can be seen.
      _left && TickerMode.valuesOf(context).enabled
      ? const NotificationsScreen()
      : const Scaffold(body: Center(child: CircularProgressIndicator()));
}
