import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/hold_menu.dart';
import '../../../shared/widgets/post_surface.dart';
import '../../authoring/presentation/own_content_menu.dart';
import '../../friends/presentation/person_sheet.dart';
import '../../photos/presentation/photo_grid.dart';
import '../../profile/presentation/person_picture.dart';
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
    final campus = CampusColors.of(context);
    final colors = campus.forPost(post.id);
    final isMine = post.author.id == ref.watch(currentUserIdProvider);
    void blocked() => ref.invalidate(postsProvider);
    return HoldMenu(
      text: post.content.text,
      onReply: onReply,
      child: PostSurface(
        colors: colors,
        header: Row(
          spacing: 10,
          children: [
            PersonPicture(post.author, radius: 18, on: colors),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NameLink(
                    post.author.name,
                    color: colors.foreground,
                    bold: true,
                    onTap: isMine
                        ? null
                        : () => showPersonSheet(
                            context,
                            ref,
                            post.author,
                            onBlocked: blocked,
                          ),
                  ),
                  Text(
                    [
                      if (post.author.username case final username?)
                        atUsername(username),
                      writtenAt(context, post.createdAt, post.content),
                    ].join(' · '),
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colors.foreground),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: [
          if (post.content.text.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            TranslatableText(
              post.content,
              offer: false,
              ink: colors.foreground,
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(fontWeight: FontWeight.w500),
              selectable: !HoldMenu.replacesSelection,
            ),
          ],
          PhotoGrid(post.photos, inPost: true),
        ],
        actions: [
          if (onOpen != null)
            PostButton(
              colors: colors,
              accent: campus.persimmon,
              icon: Icons.chat_bubble_outline,
              label: formatNumber(context, post.commentCount),
              description: l.commentCount(post.commentCount),
              onPressed: onOpen,
            ),
          if (onReply != null)
            PostButton(
              colors: colors,
              accent: campus.violet,
              icon: Icons.reply,
              label: l.reply,
              description: '${l.reply}, ${post.author.name}',
              onPressed: onReply,
            ),
          if (TranslateButton.isOffered(ref, post.content))
            TranslateButton(post.content, on: colors),
        ],
        menu: isMine
            ? OwnContentMenu(
                content: post.content,
                style: postIconStyle(colors),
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
            : ReportFlag(post.content.ref, on: colors),
        votes: VoteBar(
          item: post.content.ref,
          votes: post.votes,
          on: colors,
          onVoted: () {
            ref.invalidate(postsProvider);
            ref.invalidate(postProvider(post.id));
          },
        ),
      ),
    );
  }
}
