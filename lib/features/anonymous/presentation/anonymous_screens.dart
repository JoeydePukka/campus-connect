import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/live/live_updates.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/composer.dart';
import '../../../shared/widgets/hold_menu.dart';
import '../../../shared/widgets/post_surface.dart';
import '../../alias_chats/presentation/alias_sheet.dart';
import '../../authoring/presentation/own_content_menu.dart';
import '../../photos/presentation/photo_grid.dart';
import '../../safety/presentation/safety_menu.dart';
import '../../translation/presentation/translatable_text.dart';
import '../../voting/presentation/vote_bar.dart';
import '../domain/anonymous_repository.dart';
import 'thread_view.dart';
import 'write_sheet.dart';
import '../../../shared/widgets/app_header.dart';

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

class AnonymousScreen extends ConsumerStatefulWidget {
  const AnonymousScreen({super.key});

  @override
  ConsumerState<AnonymousScreen> createState() => _AnonymousScreenState();
}

class _AnonymousScreenState extends ConsumerState<AnonymousScreen> {
  final _scroll = ScrollController();
  final _draft = ComposerDraft();
  bool _wide = true;

  @override
  void dispose() {
    _scroll.dispose();
    _draft.dispose();
    super.dispose();
  }

  Future<void> _write() async {
    final sent = await showWriteSheet(
      context,
      draft: _draft,
      onSend: (text, photos) async {
        await ref.read(_repositoryProvider).createThread(text, photos: photos);
        ref.invalidate(threadsProvider);
      },
    );
    // The new discussion is at the top.
    if (sent && mounted && _scroll.hasClients) {
      setState(() => _wide = true);
      _scroll.jumpTo(0);
      // A long list corrects its offset while laying out posts it had dropped.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
      });
    }
  }

  bool _onScroll(UserScrollNotification scroll) {
    final wide = switch (scroll.direction) {
      ScrollDirection.reverse => false,
      ScrollDirection.forward => true,
      ScrollDirection.idle => _wide,
    };
    if (scroll.metrics.axis == Axis.vertical && wide != _wide) {
      setState(() => _wide = wide);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final feed = ContentWidth(
      child: RefreshIndicator(
        onRefresh: () => ref.refresh(threadsProvider.future),
        child: AsyncBody(
          value: ref.watch(threadsProvider),
          onRetry: () => ref.invalidate(threadsProvider),
          builder: (threads) => ListView(
            controller: _scroll,
            // So that the button does not cover the end of the last one.
            padding:
                pagePadding(context) +
                const EdgeInsets.only(bottom: WriteButton.height),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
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
    );
    return Scaffold(
      appBar: AppHeader(section: AppSection.anonymous, title: l.anonymousTitle),
      body: Stack(
        children: [
          Positioned.fill(
            child: NotificationListener<UserScrollNotification>(
              onNotification: _onScroll,
              child: feed,
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              // Above the tab bar, whose height arrives as padding.
              padding: EdgeInsets.only(
                bottom: MediaQuery.paddingOf(context).bottom + 12,
              ),
              child: WriteButton(wide: _wide, onPressed: _write),
            ),
          ),
        ],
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
    final campus = CampusColors.of(context);
    final colors = campus.forDiscussion(thread.id);
    final isMine = thread.isMine;
    return HoldMenu(
      text: thread.content.text,
      onReply: onReply,
      child: PostSurface(
        colors: colors,
        header: Wrap(
          spacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            NameLink(
              aliasName(0),
              color: colors.foreground,
              bold: true,
              onTap: isMine
                  ? null
                  : () => showAliasSheet(
                      context,
                      ref,
                      threadId: thread.id,
                      aliasNumber: 0,
                      onAsked: () => ref.invalidate(_threadProvider(thread.id)),
                    ),
            ),
            Text(
              [
                if (isMine) l.you else l.originalPoster,
                writtenAt(context, thread.createdAt, thread.content),
              ].join(' · '),
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.foreground),
            ),
          ],
        ),
        content: [
          if (thread.content.text.isNotEmpty)
            TranslatableText(
              thread.content,
              offer: false,
              ink: colors.foreground,
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(fontWeight: FontWeight.w500),
              selectable: !HoldMenu.replacesSelection,
            ),
          PhotoGrid(thread.photos, inPost: true),
        ],
        actions: [
          if (showOpen)
            PostButton(
              colors: colors,
              accent: campus.persimmon,
              icon: Icons.chat_bubble_outline,
              label: formatNumber(context, thread.commentCount),
              description: l.commentCount(thread.commentCount),
              onPressed: () => context.go('/anonymous/${thread.id}'),
            ),
          if (onReply != null)
            PostButton(
              colors: colors,
              accent: campus.violet,
              icon: Icons.reply,
              label: l.reply,
              description: '${l.reply}, ${aliasName(0)}',
              onPressed: onReply,
            ),
          if (TranslateButton.isOffered(ref, thread.content))
            TranslateButton(thread.content, on: colors),
        ],
        menu: isMine
            ? OwnContentMenu(
                content: thread.content,
                style: postIconStyle(colors),
                onEdited: () {
                  ref.invalidate(threadsProvider);
                  ref.invalidate(_threadProvider(thread.id));
                },
                onDeleted: () {
                  ref.invalidate(threadsProvider);
                  if (!showOpen) context.go('/anonymous');
                },
              )
            : ReportFlag(thread.content.ref, on: colors),
        votes: VoteBar(
          item: thread.content.ref,
          votes: thread.votes,
          on: colors,
          onVoted: () {
            ref.invalidate(threadsProvider);
            ref.invalidate(_threadProvider(thread.id));
          },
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
    this.showComment,
  });
  final String threadId;
  final bool startWithReply;

  /// The comment a notification was about.
  final String? showComment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    void refresh() {
      ref.invalidate(_threadProvider(threadId));
      ref.invalidate(threadsProvider);
    }

    return Scaffold(
      appBar: AppHeader(section: AppSection.anonymous, title: l.anonymousTitle),
      body: ContentWidth(
        child: AsyncBody(
          value: ref.watch(_threadProvider(threadId)),
          onRetry: refresh,
          builder: (detail) => ThreadView(
            key: ValueKey(threadId),
            threadId: threadId,
            comments: detail.comments,
            myAlias: detail.myAlias,
            header: (reply) => _ThreadCard(detail.thread, onReply: reply),
            startWithReply: startWithReply,
            showComment: showComment,
            onChanged: refresh,
            onSend:
                (
                  text, {
                  required parentId,
                  required photos,
                  required sticker,
                  required key,
                }) async {
                  await ref
                      .read(_repositoryProvider)
                      .addComment(
                        threadId,
                        text,
                        parentId: parentId,
                        photos: photos,
                        sticker: sticker,
                        key: key,
                      );
                  refresh();
                },
          ),
        ),
      ),
    );
  }
}
