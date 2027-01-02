import 'package:material_ui/material_ui.dart';

import '../../core/text/text_language.dart';
import '../../core/theme/app_theme.dart';
import '../../features/messaging/domain/chat_receipts.dart';
import '../../l10n/generated/app_localizations.dart';
import 'common.dart';
import 'message_ticks.dart';

/// One chat in the list of chats, as a softly coloured card.
class ChatTile extends StatelessWidget {
  const ChatTile({
    super.key,
    required this.avatar,
    required this.title,
    required this.accent,
    required this.onTap,
    this.details = const [],
    this.summary,
    this.status,
    this.waitingForMe = false,
    this.selected = false,
    this.typing = false,
    this.muted = false,
  });

  final Widget avatar;
  final String title;
  final Accent accent;
  final VoidCallback onTap;

  /// Between the name and [status].
  final List<Widget> details;

  /// The last message, its time and what is unread, once there are messages.
  final ChatSummary? summary;
  final String? status;

  /// A request to answer: the one thing in the list that asks for something.
  final bool waitingForMe;

  /// Open beside the list, on wide screens.
  final bool selected;

  /// The other student is writing: shown in place of the last message.
  final bool typing;

  /// Brings no notifications.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    final colors = waitingForMe ? CampusColors.of(context).lamplight : accent;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Semantics(
        selected: selected,
        child: Material(
          color: colors.tint,
          shape: RoundedRectangleBorder(
            borderRadius: AppShapes.speech(20),
            side: selected || waitingForMe
                ? BorderSide(color: colors.color, width: 2)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                spacing: 12,
                children: [
                  avatar,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Row(
                          spacing: AppSpacing.sm,
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: ink,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (muted)
                              Icon(
                                Icons.notifications_off_outlined,
                                size: 16,
                                color: theme.colorScheme.onSurfaceVariant,
                                semanticLabel: AppLocalizations.of(context)
                                    .groupMuted,
                              ),
                            if (summary?.lastAt case final at?)
                              // Gives way to the name in very large text.
                              Flexible(
                                flex: 0,
                                child: Text(
                                  formatRecent(context, at),
                                  maxLines: 1,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: ink,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        ...details,
                        if (summary case final summary?
                            when typing || summary.lastText != null)
                          _LastMessage(summary, colors, typing: typing),
                        if (status case final status?)
                          Text(
                            status,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: waitingForMe ? colors.color : ink,
                              fontWeight: waitingForMe ? FontWeight.w700 : null,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (waitingForMe || summary?.lastAt == null)
                    Icon(
                      waitingForMe
                          ? Icons.mark_chat_unread_outlined
                          : Icons.chevron_right,
                      size: 22,
                      color: colors.color,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LastMessage extends StatelessWidget {
  const _LastMessage(this.summary, this.colors, {required this.typing});
  final ChatSummary summary;
  final Accent colors;
  final bool typing;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    final unread = summary.unread > 0;
    return Row(
      spacing: 6,
      children: [
        if (summary.lastMine && !typing)
          MessageTicks(
            summary.statusOf(summary.lastAt!),
            color: theme.colorScheme.onSurfaceVariant,
            readColor: ink,
            onRead: colors.tint,
          ),
        Expanded(
          child: Text(
            typing
                ? l.typing
                : contentPreview(
                    l,
                    summary.lastText!,
                    hasVoice: summary.lastVoice,
                  ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textDirection: typing ? null : contentDirection(summary.lastText!),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: ink,
              fontWeight: unread ? FontWeight.w700 : null,
              fontStyle: typing ? FontStyle.italic : null,
            ),
          ),
        ),
        if (unread)
          Badge(
            backgroundColor: ink,
            textColor: colors.tint,
            label: Text(
              // The server stops counting there.
              summary.unread > 99
                  ? '${formatNumber(context, 99)}+'
                  : formatNumber(context, summary.unread),
              semanticsLabel: l.unreadMessages(summary.unread),
            ),
          ),
      ],
    );
  }
}
