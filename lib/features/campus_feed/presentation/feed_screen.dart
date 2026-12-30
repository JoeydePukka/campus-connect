import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/composer.dart';
import '../../notifications/presentation/notifications_screen.dart';
import 'feed_providers.dart';
import 'post_card.dart';
import '../../../shared/widgets/app_header.dart';

class FeedScreen extends ConsumerWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppHeader(
        section: AppSection.home,
        title: '${AppConfig.appName} · ${AppConfig.campusCode}',
        actions: const [NotificationsButton()],
      ),
      body: ContentWidth(
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(postsProvider.future),
          child: AsyncBody(
            value: ref.watch(postsProvider),
            onRetry: () => ref.invalidate(postsProvider),
            builder: (posts) => ListView.separated(
              padding: pagePadding(context),
              itemCount: posts.isEmpty ? 2 : posts.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Composer(
                    hint: l.composerHint,
                    sendLabel: l.publish,
                    maxLength: 2000,
                    photos: ComposerPhotos.named,
                    onSend: (text, photos, _) async {
                      await ref
                          .read(feedRepositoryProvider)
                          .createPost(text, photos: photos);
                      ref.invalidate(postsProvider);
                    },
                  );
                }
                if (posts.isEmpty) {
                  return EmptyState(
                    icon: Icons.forum_outlined,
                    text: l.emptyFeed,
                  );
                }
                final post = posts[i - 1];
                return PostCard(
                  key: ValueKey(post.id),
                  post,
                  onOpen: () => context.go('/home/post/${post.id}'),
                  onReply: () => context.go('/home/post/${post.id}?reply=1'),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
