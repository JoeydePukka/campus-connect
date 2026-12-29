import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/live/live_updates.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/composer.dart';
import '../../../shared/widgets/discussion.dart';
import '../../../shared/widgets/hold_menu.dart';
import '../../alias_chats/presentation/alias_sheet.dart';
import '../../authoring/presentation/own_content_menu.dart';
import '../../photos/presentation/photo_grid.dart';
import '../../safety/presentation/safety_menu.dart';
import '../../translation/presentation/translatable_text.dart';
import '../../voting/presentation/vote_bar.dart';
import '../domain/anonymous_repository.dart';

final _repositoryProvider = Provider(
  (ref) => ref.watch(backendProvider).anonymous,
);

final threadsProvider = FutureProvider<List<AnonymousThread>>((ref) {
  ref.watch(currentUserIdProvider);
  ref.watch(liveProvider(LiveArea.anonymous));
  return ref.watch(_repositoryProvider).fetchThreads();
});

typedef _ThreadDetail = ({
  AnonymousThread thread,
  List<AnonymousComment> comments,
  int? myAlias,
});

final _threadProvider = FutureProvider.autoDispose
    .family<_ThreadDetail, String>((ref, id) async {
      ref.watch(currentUserIdProvider);
      ref.watch(liveProvider(LiveArea.anonymous));
      final repository = ref.watch(_repositoryProvider);
      final (thread, comments, alias) = await (
        repository.fetchThread(id),
        repository.fetchComments(id),
        repository.myAlias(id),
      ).wait;
      return (thread: thread, comments: comments, myAlias: alias);
    });

class AnonymousScreen extends ConsumerWidget {
  const AnonymousScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.anonymousTitle)),
      body: ContentWidth(
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(threadsProvider.future),
          child: AsyncBody(
            value: ref.watch(threadsProvider),
            onRetry: () => ref.invalidate(threadsProvider),
            builder: (threads) => ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                Composer(
                  hint: l.anonymousHint,
                  sendLabel: l.publish,
                  maxLength: 2000,
                  photos: ComposerPhotos.anonymous,
                  onSend: (text, photos) async {
                    await ref
                        .read(_repositoryProvider)
                        .createThread(text, photos: photos);
                    ref.invalidate(threadsProvider);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    l.anonymousNotice,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (threads.isEmpty)
                  EmptyState(
                    icon: Icons.theater_comedy_outlined,
                    text: l.emptyAnonymous,
                  ),
                for (final thread in threads)
                  Padding(
                    key: ValueKey(thread.id),
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _ThreadCard(
                      thread,
                      showOpen: true,
                      onReply: () =>
                          context.go('/anonymous/${thread.id}?reply=1'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ThreadCard extends ConsumerWidget {
  const _ThreadCard(this.thread, {this.onReply, this.showOpen = false});
  final VoidCallback? onReply;
  final AnonymousThread thread;
  final bool showOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isMine = thread.isMine;
    return HoldMenu(
      text: thread.content.text,
      onReply: onReply,
      child: Card(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: AppSpacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        NameLink(
                          aliasName(0),
                          onTap: isMine
                              ? null
                              : () => showAliasSheet(
                                  context,
                                  ref,
                                  threadId: thread.id,
                                  aliasNumber: 0,
                                  onAsked: () => ref.invalidate(
                                    _threadProvider(thread.id),
                                  ),
                                ),
                        ),
                        Text(
                          [
                            if (isMine) l.you else l.originalPoster,
                            writtenAt(
                              context,
                              thread.createdAt,
                              thread.content,
                            ),
                          ].join(' · '),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isMine)
                    OwnContentMenu(
                      content: thread.content,
                      onEdited: () {
                        ref.invalidate(threadsProvider);
                        ref.invalidate(_threadProvider(thread.id));
                      },
                      onDeleted: () {
                        ref.invalidate(threadsProvider);
                        if (!showOpen) context.go('/anonymous');
                      },
                    )
                  else
                    SafetyMenu(content: thread.content.ref),
                ],
              ),
              TranslatableText(
                thread.content,
                selectable: !HoldMenu.replacesSelection,
              ),
              PhotoGrid(thread.photos),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  VoteBar(
                    item: thread.content.ref,
                    votes: thread.votes,
                    onVoted: () {
                      ref.invalidate(threadsProvider);
                      ref.invalidate(_threadProvider(thread.id));
                    },
                  ),
                  if (onReply case final reply?)
                    ReplyButton(name: aliasName(0), onPressed: reply),
                  if (showOpen)
                    TextButton.icon(
                      onPressed: () => context.go('/anonymous/${thread.id}'),
                      icon: const Icon(Icons.chat_bubble_outline, size: 18),
                      label: Text(l.commentCount(thread.commentCount)),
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

class AnonymousThreadScreen extends ConsumerWidget {
  const AnonymousThreadScreen(
    this.threadId, {
    super.key,
    this.startWithReply = false,
  });
  final String threadId;
  final bool startWithReply;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    void refresh() {
      ref.invalidate(_threadProvider(threadId));
      ref.invalidate(threadsProvider);
    }

    return Scaffold(
      appBar: AppBar(title: Text(l.anonymousTitle)),
      body: ContentWidth(
        child: AsyncBody(
          value: ref.watch(_threadProvider(threadId)),
          onRetry: refresh,
          builder: (detail) => DiscussionView(
            header: (reply) => _ThreadCard(detail.thread, onReply: reply),
            author: aliasName(0),
            startWithReply: startWithReply,
            entries: [
              for (final c in detail.comments)
                DiscussionEntry(
                  id: c.id,
                  parentId: c.parentId,
                  deleted: c.deleted,
                  name: c.alias,
                  onNameTap: c.aliasNumber == detail.myAlias
                      ? null
                      : () => showAliasSheet(
                          context,
                          ref,
                          threadId: threadId,
                          aliasNumber: c.aliasNumber,
                          onAsked: refresh,
                        ),
                  badge: c.aliasNumber == detail.myAlias
                      ? l.you
                      : c.aliasNumber == 0
                      ? l.originalPoster
                      : null,
                  content: c.content,
                  createdAt: c.createdAt,
                  votes: c.votes,
                  photos: c.photos,
                  onVoted: refresh,
                  menu: c.aliasNumber == detail.myAlias
                      ? OwnContentMenu(
                          content: c.content,
                          onEdited: refresh,
                          onDeleted: refresh,
                        )
                      : SafetyMenu(content: c.content.ref),
                ),
            ],
            photos: ComposerPhotos.anonymous,
            onSend: (text, parentId, photos) async {
              await ref
                  .read(_repositoryProvider)
                  .addComment(
                    threadId,
                    text,
                    parentId: parentId,
                    photos: photos,
                  );
              refresh();
            },
          ),
        ),
      ),
    );
  }
}
