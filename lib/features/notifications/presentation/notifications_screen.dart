import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../push/presentation/push_card.dart';
import '../../profile/presentation/person_picture.dart';
import '../domain/notifications_repository.dart';
import 'notifications_providers.dart';
import '../../../shared/widgets/app_header.dart';

/// Bell with the number of unread notifications.
class NotificationsButton extends ConsumerWidget {
  const NotificationsButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadCountProvider);
    final colors = CampusColors.of(context);
    return IconButton(
      tooltip: AppLocalizations.of(context).notificationsTitle,
      onPressed: () => context.go('/home/notifications'),
      style: IconButton.styleFrom(
        foregroundColor: colors.bell.color,
        backgroundColor: colors.bell.tint,
        minimumSize: const Size.square(38),
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
      icon: Badge(
        backgroundColor: colors.badge,
        textColor: Colors.white,
        isLabelVisible: unread > 0,
        label: Text(formatNumber(context, unread)),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key, this.openMention = false});

  /// Goes straight to the newest unread mention, after a tap on the phone
  /// notification about it. That one says nothing about where it leads.
  final bool openMention;

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  /// Opening the page marks everything read, but what was new stays
  /// highlighted until the reader leaves.
  final _new = <String>{};
  late bool _openMention = widget.openMention;

  @override
  void didUpdateWidget(NotificationsScreen old) {
    super.didUpdateWidget(old);
    if (widget.openMention && !old.openMention) {
      _openMention = true;
      _open(ref.read(notificationsProvider).value ?? const []);
    }
  }

  void _open(List<AppNotification> items) {
    final mention = items
        .where(
          (n) =>
              n.kind == NotificationKind.anonymousMention &&
              (!n.read || _new.contains(n.id)),
        )
        .firstOrNull;
    if (mention == null) return;
    _openMention = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.go(_mentionPath(mention));
    });
  }

  @override
  void initState() {
    super.initState();
    ref.listenManual(notificationsProvider, (_, next) {
      final unread = [
        for (final n in next.value ?? const <AppNotification>[])
          if (!n.read) n.id,
      ];
      if (unread.isEmpty) return;
      _new.addAll(unread);
      _markRead();
      if (_openMention) _open(next.value!);
    }, fireImmediately: true);
  }

  Future<void> _markRead() async {
    try {
      await ref.read(backendProvider).notifications.markAllRead();
    } catch (error) {
      // Not worth interrupting the reader: they stay unread until next time.
      debugPrint('markAllRead: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppHeader(
        section: AppSection.home,
        title: l.notificationsTitle,
        leading: BackButton(onPressed: () => context.go('/home')),
      ),
      body: ContentWidth(
        child: AsyncBody(
          value: ref.watch(notificationsProvider),
          onRetry: () => ref.invalidate(notificationsProvider),
          builder: (items) => ListView.separated(
            padding: pagePadding(context),
            itemCount: items.isEmpty ? 2 : items.length + 1,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, i) {
              if (i == 0) return const PushCard(asInvitation: true);
              if (items.isEmpty) {
                return EmptyState(
                  icon: Icons.notifications_none,
                  text: l.notificationsEmpty,
                );
              }
              final item = items[i - 1];
              return _NotificationTile(item, isNew: _new.contains(item.id));
            },
          ),
        ),
      ),
    );
  }
}

String _mentionPath(AppNotification item) =>
    '/anonymous/${item.threadId}?comment=${item.anonymousCommentId}';

class _NotificationTile extends StatelessWidget {
  const _NotificationTile(this.item, {required this.isNew});
  final AppNotification item;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final name = item.name;
    final (icon, text, target) = switch (item.kind) {
      NotificationKind.comment => (
        Icons.chat_bubble_outline,
        l.notifyComment(name),
        '/home/post/${item.postId}',
      ),
      NotificationKind.reply => (
        Icons.reply,
        l.notifyReply(name),
        '/home/post/${item.postId}',
      ),
      NotificationKind.like => (
        Icons.arrow_upward,
        l.notifyLike(name),
        '/home/post/${item.postId}',
      ),
      NotificationKind.friendRequest => (
        Icons.person_add_alt,
        l.friendRequestFrom(name),
        '/profile/friends',
      ),
      NotificationKind.friendAccepted => (
        Icons.group_outlined,
        l.notifyFriendAccepted(name),
        '/profile/friends',
      ),
      NotificationKind.chatRequest => (
        Icons.chat_outlined,
        l.conversationRequest(name),
        '/messages/${item.conversationId}',
      ),
      NotificationKind.chatAccepted => (
        Icons.chat_outlined,
        l.notifyChatAccepted(name),
        '/messages/${item.conversationId}',
      ),
      NotificationKind.message => (
        Icons.mail_outline,
        l.notifyMessage(name),
        '/messages/${item.conversationId}',
      ),
      NotificationKind.friendPost => (
        Icons.article_outlined,
        l.notifyFriendPost(name),
        '/home/post/${item.postId}',
      ),
      NotificationKind.aliasRequest => (
        Icons.chat_outlined,
        l.conversationRequest(name),
        '/messages/alias/${item.aliasChatId}',
      ),
      NotificationKind.aliasAccepted => (
        Icons.chat_outlined,
        l.notifyChatAccepted(name),
        '/messages/alias/${item.aliasChatId}',
      ),
      NotificationKind.aliasMessage => (
        Icons.mail_outline,
        l.notifyMessage(name),
        '/messages/alias/${item.aliasChatId}',
      ),
      NotificationKind.aliasClose => (
        Icons.group_add_outlined,
        l.closeFriendRequest(name),
        '/messages/alias/${item.aliasChatId}',
      ),
      NotificationKind.anonymousComment => (
        Icons.chat_bubble_outline,
        l.notifyComment(name),
        '/anonymous/${item.threadId}',
      ),
      NotificationKind.anonymousReply => (
        Icons.reply,
        l.notifyReply(name),
        '/anonymous/${item.threadId}',
      ),
      NotificationKind.anonymousMention => (
        Icons.alternate_email,
        l.notifyMention(name),
        _mentionPath(item),
      ),
    };
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: switch (item.actor) {
          final actor? => PersonPicture(actor),
          null => PersonAvatar(name),
        },
        title: Text(
          text,
          style: isNew ? const TextStyle(fontWeight: FontWeight.bold) : null,
        ),
        subtitle: Text(
          [
            if (item.actor?.username case final username?) atUsername(username),
            formatTimestamp(context, item.createdAt),
          ].join(' · '),
        ),
        trailing: Icon(
          icon,
          color: isNew ? Theme.of(context).colorScheme.primary : null,
        ),
        onTap: () => context.go(target),
      ),
    );
  }
}
