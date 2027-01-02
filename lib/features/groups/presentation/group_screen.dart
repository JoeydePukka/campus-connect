import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/app_header.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/composer.dart';
import '../../../shared/widgets/write_sheet.dart';
import '../domain/groups_repository.dart';
import 'group_content.dart';
import 'group_dialogs.dart';
import 'groups_providers.dart';

/// One group: its two sides for members, an invitation to join for others.
class GroupScreen extends ConsumerStatefulWidget {
  const GroupScreen(this.id, {super.key});
  final String id;

  @override
  ConsumerState<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends ConsumerState<GroupScreen> {
  GroupSpace _space = GroupSpace.official;
  String get _id => widget.id;
  GroupsRepository get _repository => ref.read(groupsRepositoryProvider);

  void _refresh() {
    ref.invalidate(groupProvider(_id));
    ref.invalidate(groupsProvider);
    ref.invalidate(discoverProvider);
  }

  Future<void> _end({
    required String title,
    required String body,
    required String action,
    required Future<void> Function() run,
  }) async {
    if (await confirmGroupAction(
          context,
          title: title,
          body: body,
          action: action,
        ) &&
        mounted &&
        await runAction(context, run) &&
        mounted) {
      context.go('/groups');
      _refresh();
    }
  }

  Widget _menu(Group group) {
    final l = AppLocalizations.of(context);
    return PopupMenuButton<VoidCallback>(
      tooltip: l.more,
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        if (group.role!.manages)
          PopupMenuItem(
            value: () async {
              if (await showGroupForm(context, ref, group: group) != null) {
                _refresh();
              }
            },
            child: Text(l.groupEdit),
          ),
        PopupMenuItem(
          value: () => _end(
            title: l.groupLeaveTitle(group.name),
            body: l.groupLeaveBody,
            action: l.groupLeave,
            run: () => _repository.leave(_id),
          ),
          child: Text(l.groupLeave),
        ),
        if (group.role == GroupRole.owner)
          PopupMenuItem(
            value: () => _end(
              title: l.groupDeleteTitle(group.name),
              body: l.groupDeleteBody,
              action: l.delete,
              run: () => _repository.delete(_id),
            ),
            child: Text(l.groupDelete),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final value = ref.watch(groupProvider(_id));
    final group = value.value;
    return Scaffold(
      appBar: AppHeader(
        section: AppSection.groups,
        title: group?.name ?? l.navGroups,
        leading: BackButton(onPressed: () => context.go('/groups')),
        actions: [
          if (group?.role != null) ...[
            IconButton(
              tooltip: l.groupMembers,
              onPressed: () => context.go('/groups/$_id/members'),
              icon: const Icon(Icons.people_outline),
            ),
            _menu(group!),
          ],
        ],
      ),
      body: AsyncBody(
        value: value,
        onRetry: _refresh,
        builder: (group) =>
            group.role == null ? _outside(group) : _inside(group),
      ),
    );
  }

  Widget _outside(Group group) {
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
            onPressed: () async {
              if (await runAction(context, () => _repository.join(_id))) {
                _refresh();
              }
            },
            child: Text(group.invited ? l.accept : l.groupJoin),
          ),
        ],
      ),
    );
  }

  Widget _inside(Group group) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final key = (_id, _space);
    final anonymous = _space == GroupSpace.anonymous;
    final username = ref.watch(sessionProvider).value?.username;
    final alias = anonymous ? ref.watch(groupAliasProvider(_id)).value : null;

    void refreshFeed() {
      ref.invalidate(groupFeedProvider(key));
      ref.invalidate(groupAliasProvider(_id));
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: SegmentedButton<GroupSpace>(
            // Full width, so a font that loads late cannot cut the names off.
            expandedInsets: EdgeInsets.zero,
            segments: [
              ButtonSegment(
                value: GroupSpace.official,
                icon: const Icon(Icons.badge_outlined),
                label: Text(l.groupOfficial, maxLines: 1),
              ),
              ButtonSegment(
                value: GroupSpace.anonymous,
                icon: const Icon(Icons.theater_comedy_outlined),
                label: Text(l.navAnonymous, maxLines: 1),
              ),
            ],
            selected: {_space},
            showSelectedIcon: false,
            onSelectionChanged: (chosen) =>
                setState(() => _space = chosen.single),
          ),
        ),
        Expanded(
          child: WithWriteButton(
            // A draft for one side must never end up on the other.
            key: ValueKey(key),
            label: anonymous ? l.groupPostAnonymous : l.newPost,
            hint: anonymous
                ? l.groupHintAnonymous
                : l.groupHintOfficial(
                    username == null ? l.you : atUsername(username),
                  ),
            photos: ComposerPhotos.none,
            onSend: (text, _) async {
              await _repository.addPost(_id, key.$2, text);
              refreshFeed();
            },
            builder: (scroll) => RefreshIndicator(
              onRefresh: () async {
                refreshFeed();
                await ref.read(groupFeedProvider(key).future);
              },
              child: AsyncBody(
                value: ref.watch(groupFeedProvider(key)),
                onRetry: refreshFeed,
                builder: (page) => ListView(
                  controller: scroll,
                  padding:
                      pagePadding(context) +
                      const EdgeInsets.only(bottom: WriteButton.height),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        anonymous
                            ? [
                                if (alias != null)
                                  l.groupAliasToday(alias)
                                else
                                  l.groupAliasLater,
                                l.groupAnonymousNotice,
                              ].join(' ')
                            : l.groupOfficialNotice,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (page.posts.isEmpty)
                      EmptyState(icon: Icons.forum_outlined, text: l.emptyFeed),
                    for (final post in page.posts)
                      Padding(
                        key: ValueKey(post.id),
                        padding: const EdgeInsets.only(bottom: 12),
                        child: GroupPostCard(
                          post,
                          role: group.role,
                          onRemoved: refreshFeed,
                          onOpen: () =>
                              context.go('/groups/$_id/post/${post.id}'),
                        ),
                      ),
                    if (page.more)
                      OutlinedButton(
                        onPressed: () => runAction(
                          context,
                          ref.read(groupFeedProvider(key).notifier).loadMore,
                        ),
                        child: Text(l.groupOlder),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
