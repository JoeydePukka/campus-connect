import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/composer.dart';
import '../../../shared/widgets/write_sheet.dart';
import '../../notifications/presentation/notifications_screen.dart';
import '../../search/presentation/search_screen.dart';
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
        leading: const SearchButton('/home'),
        actions: const [NotificationsButton()],
      ),
      body: WithWriteButton(
        label: l.newPost,
        hint: l.composerHint,
        photos: ComposerPhotos.named,
        onSend: (text, photos) async {
          await ref
              .read(feedRepositoryProvider)
              .createPost(text, photos: photos);
          ref.invalidate(postsProvider);
        },
        builder: (scroll) => RefreshIndicator(
          onRefresh: () => ref.refresh(postsProvider.future),
          child: AsyncBody(
            value: ref.watch(postsProvider),
            onRetry: () => ref.invalidate(postsProvider),
            builder: (posts) => ListView.separated(
              controller: scroll,
              // So that the button does not cover the end of the last one.
              padding:
                  pagePadding(context) +
                  const EdgeInsets.only(bottom: WriteButton.height),
              itemCount: posts.isEmpty ? 1 : posts.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                if (posts.isEmpty) {
                  return EmptyState(
                    icon: Icons.forum_outlined,
                    text: l.emptyFeed,
                  );
                }
                final post = posts[i];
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
