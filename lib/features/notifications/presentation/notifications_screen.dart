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
import 'notification_tap.dart';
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
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  /// Opening the page marks everything read, but what was new stays
  /// highlighted until the reader leaves.
  final _new = <String>{};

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

class _NotificationTile extends StatelessWidget {
  const _NotificationTile(this.item, {required this.isNew});
  final AppNotification item;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final name = item.name;
    final (icon, text) = switch (item.kind) {
      NotificationKind.comment => (
        Icons.chat_bubble_outline,
        l.notifyComment(name),
      ),
      NotificationKind.reply => (Icons.reply, l.notifyReply(name)),
      NotificationKind.like => (Icons.arrow_upward, l.notifyLike(name)),
      NotificationKind.friendRequest => (
        Icons.person_add_alt,
        l.friendRequestFrom(name),
      ),
      NotificationKind.friendAccepted => (
        Icons.group_outlined,
        l.notifyFriendAccepted(name),
      ),
      NotificationKind.chatRequest => (
        Icons.chat_outlined,
        l.conversationRequest(name),
      ),
      NotificationKind.chatAccepted => (
        Icons.chat_outlined,
        l.notifyChatAccepted(name),
      ),
      NotificationKind.message => (Icons.mail_outline, l.notifyMessage(name)),
      NotificationKind.friendPost => (
        Icons.article_outlined,
        l.notifyFriendPost(name),
      ),
      NotificationKind.aliasRequest => (
        Icons.chat_outlined,
        l.conversationRequest(name),
      ),
      NotificationKind.aliasAccepted => (
        Icons.chat_outlined,
        l.notifyChatAccepted(name),
      ),
      NotificationKind.aliasMessage => (
        Icons.mail_outline,
        l.notifyMessage(name),
      ),
      NotificationKind.aliasClose => (
        Icons.group_add_outlined,
        l.closeFriendRequest(name),
      ),
      NotificationKind.anonymousComment => (
        Icons.chat_bubble_outline,
        l.notifyComment(name),
      ),
      NotificationKind.anonymousReply => (Icons.reply, l.notifyReply(name)),
      NotificationKind.anonymousMention => (
        Icons.alternate_email,
        l.notifyMention(name),
      ),
      NotificationKind.groupInvite => (
        Icons.group_add_outlined,
        l.notifyGroupInvite(name, item.groupName!),
      ),
      NotificationKind.groupComment ||
      NotificationKind.groupAnonymousComment => (
        Icons.chat_bubble_outline,
        l.notifyGroupComment(name, item.groupName!),
      ),
      NotificationKind.groupReply || NotificationKind.groupAnonymousReply => (
        Icons.reply,
        l.notifyGroupReply(name, item.groupName!),
      ),
      NotificationKind.groupMessage => (
        Icons.groups_outlined,
        l.notifyGroupMessage(name),
      ),
      NotificationKind.groupAnonymousMessage => (
        Icons.theater_comedy_outlined,
        l.notifyGroupAnonymousMessage(name),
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
        onTap: () => context.go(notificationPath(item)),
      ),
    );
  }
}
