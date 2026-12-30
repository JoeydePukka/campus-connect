import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/discussion.dart';
import '../../../shared/widgets/hold_menu.dart';
import '../../authoring/presentation/own_content_menu.dart';
import '../../friends/presentation/person_sheet.dart';
import '../../photos/presentation/photo_grid.dart';
import '../../safety/presentation/safety_menu.dart';
import '../../translation/presentation/translatable_text.dart';
import '../../voting/presentation/vote_bar.dart';
import '../domain/feed_repository.dart';
import 'feed_providers.dart';

class PostCard extends ConsumerWidget {
  const PostCard(this.post, {super.key, this.onOpen, this.onReply});

  final Post post;
  final VoidCallback? onOpen;
  final VoidCallback? onReply;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isMine = post.author.id == ref.watch(currentUserIdProvider);
    return HoldMenu(
      text: post.content.text,
      onReply: onReply,
      child: Card(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                spacing: AppSpacing.sm,
                children: [
                  PersonAvatar(post.author.name),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        NameLink(
                          post.author.name,
                          onTap: isMine
                              ? null
                              : () =>
                                    showPersonSheet(context, ref, post.author),
                        ),
                        Text(
                          writtenAt(context, post.createdAt, post.content),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isMine)
                    OwnContentMenu(
                      content: post.content,
                      onEdited: () {
                        ref.invalidate(postsProvider);
                        ref.invalidate(postProvider(post.id));
                      },
                      onDeleted: () {
                        ref.invalidate(postsProvider);
                        // On the post's own page there is nothing left to show.
                        if (onOpen == null) context.go('/home');
                      },
                    )
                  else
                    SafetyMenu(
                      content: post.content.ref,
                      author: post.author,
                      onBlocked: () => ref.invalidate(postsProvider),
                      onMessage: () => messagePerson(context, ref, post.author),
                      onAddFriend: () => addFriend(context, ref, post.author),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: TranslatableText(
                  post.content,
                  selectable: !HoldMenu.replacesSelection,
                ),
              ),
              PhotoGrid(post.photos),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  VoteBar(
                    item: post.content.ref,
                    votes: post.votes,
                    onVoted: () {
                      ref.invalidate(postsProvider);
                      ref.invalidate(postProvider(post.id));
                    },
                  ),
                  if (onReply case final reply?)
                    ReplyButton(name: post.author.name, onPressed: reply),
                  if (onOpen != null)
                    TextButton.icon(
                      onPressed: onOpen,
                      icon: const Icon(Icons.chat_bubble_outline, size: 18),
                      label: Text(l.commentCount(post.commentCount)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
