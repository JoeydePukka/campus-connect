import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/text/text_language.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/models/content.dart';
import '../../../shared/models/person.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/post_surface.dart';
import '../../profile/presentation/person_picture.dart';
import '../../safety/presentation/safety_menu.dart';
import '../domain/groups_repository.dart';
import 'group_dialogs.dart';
import 'groups_providers.dart';

/// Words in their own direction, whatever the interface's is.
class GroupText extends StatelessWidget {
  const GroupText(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: contentDirection(text),
    child: SelectableText(text, style: style),
  );
}

/// A name and a picture on the official side, an alias and a mask on the other.
class GroupAuthor extends StatelessWidget {
  const GroupAuthor({
    super.key,
    required this.author,
    required this.alias,
    required this.mine,
    required this.at,
    this.on,
  });
  final Person? author;
  final String? alias;
  final bool mine;
  final DateTime at;
  final PostColors? on;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final ink = on?.foreground ?? theme.colorScheme.onSurface;
    return Row(
      spacing: AppSpacing.sm,
      children: [
        if (author case final person?)
          PersonPicture(person, radius: 16, on: on)
        else
          Icon(Icons.theater_comedy_outlined, color: ink),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                author?.name ?? alias ?? '',
                style: theme.textTheme.titleSmall?.copyWith(color: ink),
              ),
              Text(
                [
                  if (author?.username case final username?)
                    atUsername(username),
                  if (mine) l.you,
                  formatTimestamp(context, at),
                ].join(' · '),
                style: theme.textTheme.bodySmall?.copyWith(color: ink),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Report; delete for the author and for those who look after the group.
class GroupContentMenu extends ConsumerWidget {
  const GroupContentMenu({
    super.key,
    required this.item,
    required this.mine,
    required this.role,
    required this.onRemoved,
    this.on,
  });
  final ContentRef item;
  final bool mine;
  final GroupRole? role;
  final VoidCallback onRemoved;
  final PostColors? on;

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final isPost = item.type == ContentType.groupPost;
    if (await confirmGroupAction(
          context,
          title: isPost ? l.deletePostTitle : l.deleteCommentTitle,
          body: l.groupRemoveScope,
          action: l.delete,
        ) &&
        context.mounted &&
        await runAction(
          context,
          () => ref.read(groupsRepositoryProvider).remove(item),
        )) {
      onRemoved();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return PopupMenuButton<VoidCallback>(
      tooltip: l.more,
      icon: Icon(Icons.more_horiz, color: on?.foreground),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        if (!mine)
          PopupMenuItem(
            value: () => reportContent(context, ref, item),
            child: Text(l.report),
          ),
        if (mine || (role?.moderates ?? false))
          PopupMenuItem(
            value: () => _remove(context, ref),
            child: Text(l.delete),
          ),
      ],
    );
  }
}

class GroupPostCard extends StatelessWidget {
  const GroupPostCard(
    this.post, {
    super.key,
    required this.role,
    required this.onRemoved,
    this.onOpen,
  });
  final GroupPost post;
  final GroupRole? role;
  final VoidCallback onRemoved;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final campus = CampusColors.of(context);
    final colors = post.space == GroupSpace.official
        ? campus.forPost(post.id)
        : campus.forDiscussion(post.id);
    return PostSurface(
      colors: colors,
      header: GroupAuthor(
        author: post.author,
        alias: post.alias,
        mine: post.mine,
        at: post.createdAt,
        on: colors,
      ),
      content: [
        GroupText(
          post.content.text,
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(color: colors.foreground, fontWeight: FontWeight.w500),
        ),
      ],
      actions: [
        if (onOpen != null)
          PostButton(
            colors: colors,
            accent: campus.persimmon,
            icon: Icons.chat_bubble_outline,
            label: formatNumber(context, post.comments),
            description: l.commentCount(post.comments),
            onPressed: onOpen,
          ),
      ],
      menu: GroupContentMenu(
        item: post.content.ref,
        mine: post.mine,
        role: role,
        onRemoved: onRemoved,
        on: colors,
      ),
      votes: const SizedBox.shrink(),
    );
  }
}

/// What someone who is not in a group sees of it, and the button to join.
class GroupFromOutside extends StatelessWidget {
  const GroupFromOutside(this.group, {super.key, required this.onJoin});
  final Group group;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ContentWidth(
      child: ListView(
        padding: pagePadding(context),
        children: [
          Text(group.name, style: Theme.of(context).textTheme.headlineSmall),
          Text(
            [
              group.restricted ? l.groupRestricted : l.groupPublic,
              l.groupMemberCount(group.members),
            ].join(' · '),
          ),
          if (group.description.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: GroupText(group.description),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Text(l.groupJoinExplained),
          ),
          FilledButton(
            onPressed: onJoin,
            child: Text(group.invited ? l.accept : l.groupJoin),
          ),
        ],
      ),
    );
  }
}
