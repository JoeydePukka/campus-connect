import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// One chat in the list of chats, as a softly coloured card.
class ChatTile extends StatelessWidget {
  const ChatTile({
    super.key,
    required this.avatar,
    required this.title,
    required this.accent,
    required this.onTap,
    this.details = const [],
    this.status,
    this.waitingForMe = false,
    this.selected = false,
  });

  final Widget avatar;
  final String title;
  final Accent accent;
  final VoidCallback onTap;

  /// Between the name and [status].
  final List<Widget> details;
  final String? status;

  /// A request to answer: the one thing in the list that asks for something.
  final bool waitingForMe;

  /// Open beside the list, on wide screens.
  final bool selected;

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
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        ...details,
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
