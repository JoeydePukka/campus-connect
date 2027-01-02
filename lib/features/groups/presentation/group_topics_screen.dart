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
import 'group_sides.dart';
import 'groups_providers.dart';

/// The topics of a group: one subject each, with its comments. The older group
/// posts are topics too.
class GroupTopicsScreen extends ConsumerStatefulWidget {
  const GroupTopicsScreen(this.id, {super.key, this.side});
  final String id;
  final GroupSpace? side;

  @override
  ConsumerState<GroupTopicsScreen> createState() => _GroupTopicsScreenState();
}

class _GroupTopicsScreenState extends ConsumerState<GroupTopicsScreen> {
  late GroupSpace _space = widget.side ?? GroupSpace.official;
  String get _id => widget.id;
  GroupsRepository get _repository => ref.read(groupsRepositoryProvider);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppHeader(
        section: AppSection.messages,
        title: l.groupTopics,
        leading: BackButton(
          onPressed: () => context.go('/messages/group/$_id'),
        ),
      ),
      body: AsyncBody(
        value: ref.watch(groupProvider(_id)),
        onRetry: () => ref.invalidate(groupProvider(_id)),
        builder: (group) => group.role == null
            ? EmptyState(icon: Icons.search_off, text: l.notFound)
            : _inside(group),
      ),
    );
  }

  Widget _inside(Group group) {
    final l = AppLocalizations.of(context);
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
          child: GroupSides(
            _space,
            onChanged: (space) => setState(() => _space = space),
          ),
        ),
        Expanded(
          child: WithWriteButton(
            // A draft for one side must never end up on the other.
            key: ValueKey(key),
            label: anonymous ? l.groupPostAnonymous : l.groupNewTopic,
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
                      child: QuietText(
                        [
                          l.groupTopicsHint,
                          if (!anonymous)
                            l.groupOfficialNotice
                          else ...[
                            if (alias != null)
                              l.groupAliasToday(alias)
                            else
                              l.groupAliasLater,
                            l.groupAnonymousNotice,
                          ],
                        ].join(' '),
                      ),
                    ),
                    if (page.posts.isEmpty)
                      EmptyState(
                        icon: Icons.forum_outlined,
                        text: l.groupTopicsEmpty,
                      ),
                    for (final post in page.posts)
                      Padding(
                        key: ValueKey(post.id),
                        padding: const EdgeInsets.only(bottom: 12),
                        child: GroupPostCard(
                          post,
                          role: group.role,
                          onRemoved: refreshFeed,
                          onOpen: () => context.go(
                            '/messages/group/$_id/topics/${post.id}',
                          ),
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
