import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/app_header.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/composer.dart';
import '../domain/groups_repository.dart';
import 'group_content.dart';
import 'groups_providers.dart';

/// A post in a group and its comments, in the order they were written.
class GroupPostScreen extends ConsumerStatefulWidget {
  const GroupPostScreen(this.group, this.post, {super.key, this.showComment});
  final String group;
  final String post;

  /// The comment a notification was about: scrolled to, and marked for a moment.
  final String? showComment;

  @override
  ConsumerState<GroupPostScreen> createState() => _GroupPostScreenState();
}

class _GroupPostScreenState extends ConsumerState<GroupPostScreen> {
  final _focus = FocusNode();
  GroupComment? _replyTo;

  final _shown = GlobalKey();
  late String? _toShow = widget.showComment;
  String? _marked;
  Timer? _mark;

  @override
  void didUpdateWidget(GroupPostScreen old) {
    super.didUpdateWidget(old);
    if (widget.showComment == old.showComment) return;
    _toShow = widget.showComment;
    // This page was open behind another tab and may not have the comment yet.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  /// Once, when the comment is there.
  void _show() {
    final comment = _shown.currentContext;
    if (!mounted || _toShow == null || comment == null) return;
    setState(() {
      _marked = _toShow;
      _toShow = null;
    });
    Scrollable.ensureVisible(comment, alignment: 0.3);
    _mark?.cancel();
    _mark = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _marked = null);
    });
  }

  @override
  void dispose() {
    _mark?.cancel();
    _focus.dispose();
    super.dispose();
  }

  void _refresh() {
    ref.invalidate(groupPostProvider(widget.post));
    ref.invalidate(groupFeedProvider);
    ref.invalidate(groupAliasProvider(widget.group));
  }

  /// On the side this one is on.
  void _toTopics() {
    final space = ref.read(groupPostProvider(widget.post)).value?.post.space;
    context.go(
      '/messages/group/${widget.group}/topics'
      '${space == null ? '' : '?side=${space.name}'}',
    );
  }

  static String _name(GroupComment c) => c.author?.name ?? c.alias ?? '';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final role = ref.watch(groupProvider(widget.group)).value?.role;
    return Scaffold(
      appBar: AppHeader(
        section: AppSection.messages,
        title: l.groupTopic,
        leading: BackButton(onPressed: () => _toTopics()),
      ),
      body: ContentWidth(
        child: AsyncBody(
          value: ref.watch(groupPostProvider(widget.post)),
          onRetry: _refresh,
          builder: (detail) {
            final byId = {for (final c in detail.comments) c.id: c};
            if (byId.containsKey(_toShow)) {
              WidgetsBinding.instance.addPostFrameCallback((_) => _show());
            }
            final wanted = _toShow ?? _marked;
            return WithComposer(
              // Not a lazy list: a comment far down has to exist to be shown.
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    GroupPostCard(
                      detail.post,
                      role: role,
                      onRemoved: () {
                        ref.invalidate(groupFeedProvider);
                        _toTopics();
                      },
                    ),
                    if (detail.comments.isEmpty)
                      EmptyState(
                        icon: Icons.chat_bubble_outline,
                        text: l.emptyComments,
                      ),
                    for (final comment in detail.comments)
                      _Comment(
                        comment,
                        key: comment.id == wanted
                            ? _shown
                            : ValueKey(comment.id),
                        marked: comment.id == _marked,
                        parent: byId[comment.parentId],
                        role: role,
                        onRemoved: _refresh,
                        onReply: () {
                          setState(() => _replyTo = comment);
                          _focus.requestFocus();
                        },
                      ),
                  ],
                ),
              ),
              composer: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Composer(
                  pill: true,
                  focusNode: _focus,
                  hint: detail.post.space == GroupSpace.anonymous
                      ? l.groupCommentAnonymous
                      : l.commentHint,
                  sendLabel: l.send,
                  replyingTo: _replyTo == null ? null : _name(_replyTo!),
                  onCancelReply: () => setState(() => _replyTo = null),
                  onSend: (text, _, _) async {
                    await ref
                        .read(groupsRepositoryProvider)
                        .addComment(widget.post, text, parentId: _replyTo?.id);
                    if (!mounted) return;
                    setState(() => _replyTo = null);
                    _refresh();
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Comment extends StatelessWidget {
  const _Comment(
    this.comment, {
    super.key,
    required this.parent,
    required this.role,
    required this.onRemoved,
    required this.onReply,
    required this.marked,
  });
  final bool marked;
  final GroupComment comment;
  final GroupComment? parent;
  final GroupRole? role;
  final VoidCallback onRemoved;
  final VoidCallback onReply;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Card(
      margin: const EdgeInsets.only(top: AppSpacing.sm),
      color: marked ? theme.colorScheme.secondaryContainer : null,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 8),
        child: comment.removed
            ? Text(l.deletedComment, style: quiet)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: GroupAuthor(
                          author: comment.author,
                          alias: comment.alias,
                          mine: comment.mine,
                          at: comment.createdAt,
                        ),
                      ),
                      IconButton(
                        tooltip: l.reply,
                        onPressed: onReply,
                        icon: const Icon(Icons.reply, size: 20),
                      ),
                      GroupContentMenu(
                        item: comment.content.ref,
                        mine: comment.mine,
                        role: role,
                        onRemoved: onRemoved,
                      ),
                    ],
                  ),
                  if (parent case final parent?)
                    Text(
                      parent.removed
                          ? l.deletedComment
                          : l.replyingTo(_GroupPostScreenState._name(parent)),
                      style: quiet,
                    ),
                  GroupText(
                    comment.content.text,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
      ),
    );
  }
}
