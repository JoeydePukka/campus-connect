import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../domain/groups_repository.dart';

/// Switches between the two sides of a group. Every group has both.
class GroupSides extends StatelessWidget {
  const GroupSides(
    this.space, {
    super.key,
    required this.onChanged,
    this.unread,
  });
  final GroupSpace space;
  final ValueChanged<GroupSpace> onChanged;

  /// On the side that is not showing.
  final int Function(GroupSpace space)? unread;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final violet = CampusColors.of(context).violet;
    Widget icon(GroupSpace side, IconData icon) {
      final count = side == space ? 0 : unread?.call(side) ?? 0;
      return Badge(
        isLabelVisible: count > 0,
        label: Text(
          count > 99
              ? '${formatNumber(context, 99)}+'
              : formatNumber(context, count),
          semanticsLabel: l.unreadMessages(count),
        ),
        child: Icon(icon),
      );
    }

    return SegmentedButton<GroupSpace>(
      // Full width, so a font that loads late cannot cut the names off.
      expandedInsets: EdgeInsets.zero,
      style: space == GroupSpace.anonymous
          // Strong, so that nobody mistakes the side they write on.
          ? SegmentedButton.styleFrom(
              selectedBackgroundColor: violet.color,
              selectedForegroundColor: violet.tint,
            )
          : null,
      segments: [
        ButtonSegment(
          value: GroupSpace.official,
          icon: icon(GroupSpace.official, Icons.badge_outlined),
          label: Text(l.groupOfficial, maxLines: 1),
        ),
        ButtonSegment(
          value: GroupSpace.anonymous,
          icon: icon(GroupSpace.anonymous, Icons.theater_comedy_outlined),
          label: Text(l.navAnonymous, maxLines: 1),
        ),
      ],
      selected: {space},
      showSelectedIcon: false,
      onSelectionChanged: (chosen) => onChanged(chosen.single),
    );
  }
}

class GroupPicture extends StatelessWidget {
  const GroupPicture({super.key, required this.restricted});
  final bool restricted;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final accent = CampusColors.of(context).plum;
    return CircleAvatar(
      backgroundColor: Theme.of(context).colorScheme.surface,
      foregroundColor: accent.color,
      child: Icon(
        restricted ? Icons.lock_outline : Icons.groups_outlined,
        semanticLabel: restricted ? l.groupRestricted : l.groupPublic,
      ),
    );
  }
}

/// A line of quiet text, such as what a side of a group means.
class QuietText extends StatelessWidget {
  const QuietText(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
