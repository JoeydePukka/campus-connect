import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/discussion.dart';
import '../../authoring/presentation/own_content_menu.dart';
import '../../friends/presentation/person_sheet.dart';
import '../../safety/presentation/safety_menu.dart';
import 'feed_providers.dart';
import 'post_card.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_header.dart';

class PostScreen extends ConsumerWidget {
  const PostScreen(
    this.postId, {
    super.key,
    this.startWithReply = false,
    this.showComment,
  });
  final String postId;
  final bool startWithReply;

  /// The comment a notification was about.
  final String? showComment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserIdProvider);
    final comments = ref.watch(commentsProvider(postId));
    void refresh() {
      ref.invalidate(commentsProvider(postId));
      ref.invalidate(postProvider(postId));
      ref.invalidate(postsProvider);
    }

    return Scaffold(
      appBar: AppHeader(
        section: AppSection.home,
        title: AppLocalizations.of(context).commentsTitle,
      ),
      body: ContentWidth(
        child: AsyncBody(
          value: ref.watch(postProvider(postId)),
          onRetry: refresh,
          builder: (post) => AsyncBody(
            value: comments,
            onRetry: refresh,
            builder: (comments) => DiscussionView(
              key: ValueKey(postId),
              header: (reply) => PostCard(post, onReply: reply),
              author: post.author.name,
              startWithReply: startWithReply,
              showComment: showComment,
              entries: [
                for (final c in comments)
                  DiscussionEntry(
                    id: c.id,
                    parentId: c.parentId,
                    deleted: c.deleted,
                    name: c.author.name,
                    username: c.author.username,
                    onNameTap: c.author.id == me
                        ? null
                        : () => showPersonSheet(
                            context,
                            ref,
                            c.author,
                            onBlocked: refresh,
                          ),
                    content: c.content,
                    createdAt: c.createdAt,
                    votes: c.votes,
                    photos: c.photos,
                    sticker: c.sticker,
                    onVoted: refresh,
                    menu: c.author.id == me
                        ? OwnContentMenu(
                            content: c.content,
                            onEdited: refresh,
                            onDeleted: refresh,
                          )
                        : SafetyMenu(
                            content: c.content.ref,
                            author: c.author,
                            onBlocked: refresh,
                          ),
                  ),
              ],
              onSend: (text, parentId, photos, sticker) async {
                await ref
                    .read(feedRepositoryProvider)
                    .addComment(
                      postId,
                      text,
                      parentId: parentId,
                      photos: photos,
                      sticker: sticker,
                    );
                refresh();
              },
            ),
          ),
        ),
      ),
    );
  }
}
