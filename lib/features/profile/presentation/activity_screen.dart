import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../campus_feed/domain/feed_repository.dart';
import '../domain/profile_repository.dart';
import '../../../shared/widgets/app_header.dart';

// Each provider watches the signed-in id, so nothing from one account is kept
// for the next. The anonymous list is dropped as soon as the page is left.
final myPostsProvider = FutureProvider.autoDispose<List<Post>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(backendProvider).profiles.fetchMyPosts();
});

final myCommentsProvider = FutureProvider.autoDispose<List<MyComment>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(backendProvider).profiles.fetchMyComments();
});

final myAnonymousActivityProvider =
    FutureProvider.autoDispose<List<MyAnonymousActivity>>((ref) {
      ref.watch(currentUserIdProvider);
      return ref.watch(backendProvider).profiles.fetchMyAnonymousActivity();
    });

String _preview(String text, [int max = 140]) {
  final flat = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  final chars = flat.characters;
  return chars.length <= max ? flat : '${chars.take(max)}…';
}

class ActivityScreen extends ConsumerWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppHeader(
        section: AppSection.profile,
        title: l.activityTitle,
        leading: BackButton(onPressed: () => context.go('/profile')),
      ),
      body: ContentWidth(
        child: ListView(
          padding: pagePadding(context),
          children: [
            _Section<Post>(
              title: l.activityPosts,
              icon: Icons.article_outlined,
              value: ref.watch(myPostsProvider),
              onRetry: () => ref.invalidate(myPostsProvider),
              emptyText: l.activityPostsEmpty,
              itemBuilder: (context, p) => _ActivityTile(
                text: contentPreview(l, p.content.text),
                subtitle: [
                  formatTimestamp(context, p.createdAt),
                  l.voteScore(formatNumber(context, p.votes.score)),
                  l.commentCount(p.commentCount),
                ].join(' · '),
                onTap: () => context.go('/home/post/${p.id}'),
              ),
            ),
            _Section<MyComment>(
              title: l.activityComments,
              icon: Icons.chat_bubble_outline,
              value: ref.watch(myCommentsProvider),
              onRetry: () => ref.invalidate(myCommentsProvider),
              emptyText: l.activityCommentsEmpty,
              itemBuilder: (context, c) => _ActivityTile(
                text: contentPreview(
                  l,
                  c.content.text,
                  hasSticker: c.hasSticker,
                ),
                subtitle: [
                  formatTimestamp(context, c.createdAt),
                  l.activityOnPost(
                    c.postPreview == null
                        ? l.activityContextUnavailable
                        : _preview(contentPreview(l, c.postPreview!), 60),
                  ),
                ].join(' · '),
                onTap: () => context.go('/home/post/${c.postId}'),
              ),
            ),
            _Section<MyAnonymousActivity>(
              title: l.activityAnonymous,
              icon: Icons.lock_outline,
              note: l.activityAnonymousPrivate,
              value: ref.watch(myAnonymousActivityProvider),
              onRetry: () => ref.invalidate(myAnonymousActivityProvider),
              emptyText: l.activityAnonymousEmpty,
              itemBuilder: (context, a) => _ActivityTile(
                label: a.kind == AnonymousActivityKind.thread
                    ? l.activityAnonymousThread
                    : l.activityAnonymousComment,
                text: contentPreview(
                  l,
                  a.content.text,
                  hasSticker: a.hasSticker,
                ),
                subtitle: [
                  formatTimestamp(context, a.createdAt),
                  if (a.kind == AnonymousActivityKind.comment)
                    l.activityInDiscussion(
                      _preview(contentPreview(l, a.threadPreview), 60),
                    ),
                ].join(' · '),
                onTap: () => context.go('/anonymous/${a.threadId}'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section<T> extends StatelessWidget {
  const _Section({
    required this.title,
    required this.icon,
    required this.value,
    required this.onRetry,
    required this.emptyText,
    required this.itemBuilder,
    this.note,
  });

  final String title;
  final IconData icon;
  final String? note;
  final AsyncValue<List<T>> value;
  final VoidCallback onRetry;
  final String emptyText;
  final Widget Function(BuildContext, T) itemBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = value.value;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.sm,
        children: [
          Row(
            spacing: AppSpacing.sm,
            children: [
              Icon(icon, size: 20, color: theme.colorScheme.primary),
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
            ],
          ),
          if (note != null)
            Text(
              note!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          if (items == null && value.hasError)
            ErrorState(error: value.error!, onRetry: onRetry)
          else if (items == null)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: CircularProgressIndicator(),
              ),
            )
          else if (items.isEmpty)
            Text(
              emptyText,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else
            for (final item in items) itemBuilder(context, item),
        ],
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({
    required this.text,
    required this.subtitle,
    required this.onTap,
    this.label,
  });

  final String? label;
  final String text;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (label != null)
              Text(
                label!,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            Text(_preview(text), maxLines: 3, overflow: TextOverflow.ellipsis),
          ],
        ),
        subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}
