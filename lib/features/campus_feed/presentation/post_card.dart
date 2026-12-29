import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../friends/presentation/friends_providers.dart';
import '../../messaging/presentation/messaging_providers.dart';
import '../../safety/presentation/safety_menu.dart';
import '../../translation/presentation/translatable_text.dart';
import '../domain/feed_repository.dart';
import 'feed_providers.dart';

class PostCard extends ConsumerWidget {
  const PostCard(this.post, {super.key, this.onOpen});

  final Post post;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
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
                      Text(
                        post.author.name,
                        style: theme.textTheme.titleSmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        formatTimestamp(context, post.createdAt),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                SafetyMenu(
                  content: post.content.ref,
                  author: post.author,
                  onBlocked: () => ref.invalidate(postsProvider),
                  onMessage: () => _message(context, ref),
                  onAddFriend: () => _addFriend(context, ref),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: TranslatableText(post.content),
            ),
            Wrap(
              children: [
                TextButton.icon(
                  onPressed: () => _toggleLike(context, ref),
                  icon: Icon(
                    post.likedByMe ? Icons.favorite : Icons.favorite_border,
                    size: 18,
                    semanticLabel: post.likedByMe ? l.unlike : l.like,
                  ),
                  label: Text(formatNumber(context, post.likeCount)),
                ),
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
    );
  }

  Future<void> _toggleLike(BuildContext context, WidgetRef ref) async {
    final repository = ref.read(feedRepositoryProvider);
    if (await runAction(
      context,
      () => repository.setLiked(post.id, liked: !post.likedByMe),
    )) {
      ref.invalidate(postsProvider);
      ref.invalidate(postProvider(post.id));
    }
  }

  Future<void> _addFriend(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final friends = ref.read(friendsRepositoryProvider);
    if (await runAction(context, () => friends.sendRequest(post.author.id))) {
      ref.invalidate(friendsProvider);
      messenger.showSnackBar(
        SnackBar(content: Text(l.friendRequestSent(post.author.name))),
      );
    }
  }

  Future<void> _message(BuildContext context, WidgetRef ref) async {
    final messaging = ref.read(backendProvider).messaging;
    String? id;
    await runAction(context, () async {
      id = await messaging.requestConversation(post.author.id);
    });
    if (id == null || !context.mounted) return;
    ref.invalidate(conversationsProvider);
    context.go('/messages/$id');
  }
}
